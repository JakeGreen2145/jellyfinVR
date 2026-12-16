// Only override the layout for this launch. Never change the user's saved layout.
export function useHeadsetLayout(search, userAgent) {
    const override = new URLSearchParams(search).get('vr');
    if (override !== null) return override === '1';
    return /OculusBrowser|PicoBrowser|Wolvic|Quest Browser/i.test(userAgent);
}

// The SDK distinguishes anamorphic (half) packing from full-resolution pairs.
export function eyeGeometry(format, eye, width, height) {
    const horizontal = format === 'HalfSideBySide' || format === 'FullSideBySide';
    const vertical = format === 'HalfTopAndBottom' || format === 'FullTopAndBottom';
    const offset = eye === 'right' ? 0.5 : 0;
    let aspect = width / height;
    if (format === 'FullSideBySide') aspect /= 2;
    if (format === 'FullTopAndBottom') aspect *= 2;
    return {
        crop: [ horizontal ? offset : 0, vertical ? offset : 0, horizontal ? 0.5 : 1, vertical ? 0.5 : 1 ],
        size: [ Math.min(1.6, aspect), Math.min(1, 1.6 / aspect) ]
    };
}

function createRenderer(gl) {
    const program = gl.createProgram();
    function attach(type, source) {
        const shader = gl.createShader(type);
        gl.shaderSource(shader, source);
        gl.compileShader(shader);
        gl.attachShader(program, shader);
        gl.deleteShader(shader);
    }
    attach(gl.VERTEX_SHADER, `
        attribute vec2 corner;
        uniform mat4 projection, view;
        uniform vec2 size;
        uniform vec4 crop;
        varying vec2 uv;
        void main() {
            uv = crop.xy + (corner * vec2(0.5, -0.5) + 0.5) * crop.zw;
            gl_Position = projection * view * vec4(corner * size, -2.3, 1.0);
        }`);
    attach(gl.FRAGMENT_SHADER, `
        precision mediump float;
        varying vec2 uv;
        uniform sampler2D videoFrame;
        void main() { gl_FragColor = texture2D(videoFrame, uv); }`);
    gl.linkProgram(program);
    if (!gl.getProgramParameter(program, gl.LINK_STATUS)) {
        gl.deleteProgram(program);
        throw new Error('Cannot link theater shaders');
    }
    gl.useProgram(program);
    const corner = gl.getAttribLocation(program, 'corner');
    const projection = gl.getUniformLocation(program, 'projection');
    const view = gl.getUniformLocation(program, 'view');
    const size = gl.getUniformLocation(program, 'size');
    const crop = gl.getUniformLocation(program, 'crop');
    const buffer = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, buffer);
    gl.bufferData(gl.ARRAY_BUFFER, new Float32Array([ -1, -1, 1, -1, -1, 1, 1, 1 ]), gl.STATIC_DRAW);
    gl.vertexAttribPointer(corner, 2, gl.FLOAT, false, 0, 0);
    gl.enableVertexAttribArray(corner);
    const texture = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, texture);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_MIN_FILTER, gl.LINEAR);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_S, gl.CLAMP_TO_EDGE);
    gl.texParameteri(gl.TEXTURE_2D, gl.TEXTURE_WRAP_T, gl.CLAMP_TO_EDGE);
    let lastTime;
    return {
        draw(layer, views, video, format) {
            gl.bindFramebuffer(gl.FRAMEBUFFER, layer.framebuffer);
            gl.clear(gl.COLOR_BUFFER_BIT);
            if (video.readyState < 2 || !video.videoWidth || !video.videoHeight) return;
            if (lastTime !== video.currentTime) {
                gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA, gl.RGBA, gl.UNSIGNED_BYTE, video);
                lastTime = video.currentTime;
            }
            for (const camera of views) {
                const rect = layer.getViewport(camera);
                const geometry = eyeGeometry(format, camera.eye, video.videoWidth, video.videoHeight);
                gl.viewport(rect.x, rect.y, rect.width, rect.height);
                gl.uniformMatrix4fv(projection, false, camera.projectionMatrix);
                gl.uniformMatrix4fv(view, false, camera.transform.inverse.matrix);
                gl.uniform2fv(size, geometry.size);
                gl.uniform4fv(crop, geometry.crop);
                gl.drawArrays(gl.TRIANGLE_STRIP, 0, 4);
            }
        },
        dispose() {
            gl.deleteTexture(texture);
            gl.deleteBuffer(buffer);
            gl.deleteProgram(program);
        }
    };
}

export function attachTheater(button, actions) {
    // WebXR is optional. Leave the standard player untouched on other browsers.
    // eslint-disable-next-line compat/compat
    const xr = navigator.xr;
    if (!xr?.isSessionSupported || !window.XRWebGLLayer) return () => undefined;

    let disposed = false;
    let session;
    let renderer;
    function close() {
        if (session) session.end().catch(() => undefined);
    }
    function reset() {
        renderer?.dispose();
        renderer = null;
        session = null;
        button.disabled = false;
    }
    async function enter() {
        const video = document.querySelector('video.htmlvideoplayer');
        if (!video || !actions.isLocal()) {
            actions.onError();
            return;
        }
        if (button.disabled) return;
        button.disabled = true;
        try {
            const active = await xr.requestSession('immersive-vr');
            if (disposed) {
                await active.end();
                return;
            }
            session = active;
            active.addEventListener('end', reset, { once: true });
            active.addEventListener('select', actions.playPause);
            active.addEventListener('squeeze', close);
            const local = await active.requestReferenceSpace('local');
            if (session !== active) return;
            const gl = document.createElement('canvas').getContext('webgl', { xrCompatible: true, alpha: false });
            if (!gl) throw new Error('WebGL unavailable');
            // eslint-disable-next-line compat/compat
            const layer = new window.XRWebGLLayer(active, gl);
            active.updateRenderState({ baseLayer: layer });
            renderer = createRenderer(gl);
            let space;
            function frame(time, xrFrame) {
                if (active !== session) return;
                if (!video.isConnected || video.ended || gl.isContextLost()) {
                    close();
                    return;
                }
                try {
                    if (!space) {
                        const start = xrFrame.getViewerPose(local);
                        if (start) space = local.getOffsetReferenceSpace(start.transform);
                    }
                    const pose = space && xrFrame.getViewerPose(space);
                    if (pose) renderer.draw(layer, pose.views, video, actions.format());
                    active.requestAnimationFrame(frame);
                } catch {
                    close();
                    actions.onError();
                }
            }
            active.requestAnimationFrame(frame);
        } catch {
            if (session) close();
            else reset();
            if (!disposed) actions.onError();
        }
    }
    xr.isSessionSupported('immersive-vr').then(supported => {
        if (supported && !disposed) {
            button.classList.remove('hide');
            button.addEventListener('click', enter);
        }
    }).catch(() => undefined);

    return () => {
        disposed = true;
        button.removeEventListener('click', enter);
        button.classList.add('hide');
        close();
    };
}
