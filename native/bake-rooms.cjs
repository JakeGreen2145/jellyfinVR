const ort = require('onnxruntime-node'),
    fs = require('fs'),
    { execFileSync } = require('child_process');
const ff = process.env.FFMPEG || 'ffmpeg';
// Pad both sides cyclically so the seam is inside the model input.
const W = 1008,
    H = 504,
    P = 112,
    S = W + 2 * P;
async function main() {
    const model = await ort.InferenceSession.create(
        '.tools/geometry/depth.onnx',
        { intraOpNumThreads: 6 },
    );
    for (const key of [
        'cinema_hall',
        'wooden_lounge',
        'lakeside_night',
        'lebombo',
    ]) {
        const file = '.tools/' + key + '.jpg';
        const read = (size, codec, fmt) =>
            execFileSync(
                ff,
                [
                    '-loglevel',
                    'error',
                    '-i',
                    file,
                    '-vf',
                    'scale=' + size + ':flags=lanczos',
                    '-pix_fmt',
                    fmt,
                    '-c:v',
                    codec,
                    '-q:v',
                    '2',
                    '-f',
                    'image2pipe',
                    '-',
                ],
                { maxBuffer: 40e6 },
            );
        const raw = read('1008:504', 'rawvideo', 'rgb24'),
            input = new Float32Array(3 * S * H);
        for (let y = 0; y < H; y++)
            for (let x = 0; x < S; x++)
                for (let c = 0; c < 3; c++)
                    input[(c * H + y) * S + x] =
                        (raw[(((x - P + W) % W) + y * W) * 3 + c] / 255 -
                            [0.485, 0.456, 0.406][c]) /
                        [0.229, 0.224, 0.225][c];
        const { predicted_depth } = await model.run({
            pixel_values: new ort.Tensor('float32', input, [1, 3, H, S]),
        });
        // Trim outliers, then smooth and quantize relative inverse depth.
        const depth = predicted_depth.data,
            sorted = depth.slice().sort(),
            low = sorted[Math.floor(sorted.length * 0.03)],
            high = sorted[Math.floor(sorted.length * 0.98)];
        const buf = Buffer.alloc(512 * 256);
        for (let v = 0; v < 256; v++)
            for (let u = 0; u < 512; u++) {
                let z = 0,
                    n = 0;
                for (let dy = -2; dy <= 2; dy++)
                    for (let dx = -2; dx <= 2; dx++) {
                        const x = Math.round(((u + 0.5) * W) / 512) + dx + P,
                            y = Math.max(
                                0,
                                Math.min(
                                    H - 1,
                                    Math.round(((v + 0.5) * H) / 256) + dy,
                                ),
                            );
                        z += depth[y * S + x];
                        n++;
                    }
                buf[v * 512 + u] = Math.round(
                    255 *
                        Math.min(1, Math.max(0, (z / n - low) / (high - low))),
                );
            }
        const yaw = {
            cinema_hall: -116,
            wooden_lounge: -172,
            lakeside_night: 6,
        }[key];
        if (yaw !== undefined)
            execFileSync(ff, [
                '-loglevel',
                'error',
                '-y',
                '-i',
                file,
                '-vf',
                `v360=input=equirect:output=flat:yaw=${yaw}:pitch=-10:h_fov=96:v_fov=56:w=960:h=540`,
                '-q:v',
                '2',
                'rooms/' + key + '.jpg',
            ]);
        const jpeg = read('6144:3072', 'mjpeg', 'yuvj420p');
        fs.writeFileSync('rooms/' + key + '.room', Buffer.concat([buf, jpeg]));
        console.log(key, low, high, jpeg.length);
    }
}
main();
