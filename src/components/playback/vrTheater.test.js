import { afterEach, describe, expect, it, vi } from 'vitest';

import { attachTheater, eyeGeometry, useHeadsetLayout } from './vrTheater';

describe('VR theater', () => {
    afterEach(() => {
        vi.unstubAllGlobals();
        document.body.textContent = '';
    });

    it('honors explicit layout overrides without changing other browsers', () => {
        expect(useHeadsetLayout('', 'OculusBrowser/30')).toBe(true);
        expect(useHeadsetLayout('?vr=0', 'Wolvic')).toBe(false);
        expect(useHeadsetLayout('?vr=1', 'Chrome')).toBe(true);
        expect(useHeadsetLayout('', 'Chrome')).toBe(false);
    });

    it('preserves the per-eye aspect ratio and crops the proper half', () => {
        const mono = eyeGeometry(undefined, 'left', 1920, 1080);
        expect(mono.crop).toEqual([ 0, 0, 1, 1 ]);
        expect(eyeGeometry('FullSideBySide', 'right', 3840, 1080)).toEqual({
            crop: [ 0.5, 0, 0.5, 1 ], size: mono.size
        });
        expect(eyeGeometry('HalfSideBySide', 'left', 1920, 1080)).toEqual({
            crop: [ 0, 0, 0.5, 1 ], size: mono.size
        });
        expect(eyeGeometry('FullTopAndBottom', 'left', 1920, 2160)).toEqual({
            crop: [ 0, 0, 1, 0.5 ], size: mono.size
        });
        expect(eyeGeometry('HalfTopAndBottom', 'right', 1920, 1080)).toEqual({
            crop: [ 0, 0.5, 1, 0.5 ], size: mono.size
        });
    });

    function setup() {
        document.body.innerHTML = '<button class="hide"></button><video class="htmlvideoplayer"></video>';
        const button = document.querySelector('button');
        const xr = {
            isSessionSupported: vi.fn().mockResolvedValue(true),
            requestSession: vi.fn()
        };
        vi.stubGlobal('navigator', { xr });
        vi.stubGlobal('XRWebGLLayer', class {});
        const actions = { isLocal: () => true, onError: vi.fn(), playPause: vi.fn() };
        const detach = attachTheater(button, actions);
        return { button, xr, actions, detach };
    }

    it('ignores delayed capability checks after navigation', async () => {
        const { button, detach, xr } = setup();
        detach();
        await Promise.resolve();
        button.click();
        expect(button.classList.contains('hide')).toBe(true);
        expect(xr.requestSession).not.toHaveBeenCalled();
    });

    it('lets the user retry when access is denied', async () => {
        const { button, xr, actions, detach } = setup();
        xr.requestSession.mockRejectedValue(new Error('denied'));
        await Promise.resolve();
        button.click();
        await vi.waitFor(() => expect(actions.onError).toHaveBeenCalledOnce());
        expect(button.disabled).toBe(false);
        detach();
    });

    it('ends a session granted after leaving the player', async () => {
        const { button, xr, detach } = setup();
        const end = vi.fn().mockResolvedValue(undefined);
        xr.requestSession.mockResolvedValue({ end });
        await Promise.resolve();
        button.click();
        detach();
        await vi.waitFor(() => expect(end).toHaveBeenCalledOnce());
    });

    it('routes controller actions to the existing player and releases the session', async () => {
        const { button, xr, actions, detach } = setup();
        const session = new EventTarget();
        session.requestReferenceSpace = vi.fn().mockResolvedValue({});
        session.updateRenderState = vi.fn();
        session.requestAnimationFrame = vi.fn();
        session.end = vi.fn(async () => session.dispatchEvent(new Event('end')));
        xr.requestSession.mockResolvedValue(session);
        const gl = new Proxy({ getProgramParameter: () => true }, {
            get(target, name) {
                if (!(name in target)) target[name] = vi.fn();
                return target[name];
            }
        });
        vi.spyOn(HTMLCanvasElement.prototype, 'getContext').mockReturnValue(gl);
        await Promise.resolve();
        button.click();
        await vi.waitFor(() => expect(session.requestAnimationFrame).toHaveBeenCalledOnce());
        expect(button.disabled).toBe(true);
        session.dispatchEvent(new Event('select'));
        expect(actions.playPause).toHaveBeenCalledOnce();
        session.dispatchEvent(new Event('squeeze'));
        expect(session.end).toHaveBeenCalledOnce();
        expect(gl.deleteTexture).toHaveBeenCalledOnce();
        expect(button.disabled).toBe(false);
        detach();
    });
});
