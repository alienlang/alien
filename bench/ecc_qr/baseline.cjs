// V8 baseline: node-qrcode encodes matrices; ZXing decodes them and handles RS.
'use strict';
const fs = require('node:fs');
const QR = require('qrcode');
const z = require('@zxing/library');
const QRDecoder = require('@zxing/library/cjs/core/qrcode/decoder/Decoder').default;
const [root, prefix, blockArg] = process.argv.slice(2);
const blocks = Number(blockArg);
const msg = fs.readFileSync(`${root}/rs.msg`);
const noisy = fs.readFileSync(`${root}/rs.noisy`);
const payload = fs.readFileSync(`${root}/qr.msg`);
const clean = fs.readFileSync(`${root}/qr.clean`);
const field = z.GenericGF.QR_CODE_FIELD_256;

function rsEncode() {
    const codec = new z.ReedSolomonEncoder(field);
    const word = new Int32Array(255);
    const out = Buffer.allocUnsafe(blocks * 255);
    for (let i = 0; i < blocks; i++) {
        word.set(msg.subarray(i * 223, (i + 1) * 223));
        codec.encode(word, 32);
        out.set(word, i * 255);
    }
    return out;
}
function rsDecode() {
    const codec = new z.ReedSolomonDecoder(field);
    const word = new Int32Array(255);
    const out = Buffer.allocUnsafe(blocks * 223);
    for (let i = 0; i < blocks; i++) {
        word.set(noisy.subarray(i * 255, (i + 1) * 255));
        codec.decode(word, 32);
        out.set(word.subarray(0, 223), i * 223);
    }
    return out;
}
function qrEncode() {
    const out = Buffer.allocUnsafe(clean.length);
    for (let i = 0, p = 0; i < 200; i++) {
        const group = Math.floor(i / 40);
        const {modules} = QR.create([{data: payload.subarray(i * 7, (i + 1) * 7), mode: 'byte'}], {
            version: i % 40 + 1,
            errorCorrectionLevel: 'LMQH'[(i + group) % 4],
            maskPattern: (i * 3 + group) % 8,
        });
        out.set(modules.data, p);
        p += modules.data.length;
    }
    return out;
}
function qrDecode() {
    const codec = new QRDecoder();
    const out = Buffer.allocUnsafe(payload.length);
    for (let i = 0, p = 0; i < 200; i++) {
        const n = 21 + (i % 40) * 4;
        const matrix = new z.BitMatrix(n, n);
        for (let y = 0; y < n; y++) {
            for (let x = 0; x < n; x++) if (clean[p++]) matrix.set(x, y);
        }
        const text = codec.decodeBitMatrix(matrix).getText();
        if (out.write(text, i * 7, 7, 'ascii') !== 7) throw new Error('QR payload length');
    }
    return out;
}
const ns = process.hrtime.bigint;
const t0 = ns(), rse = rsEncode(), t1 = ns(), rsd = rsDecode(), t2 = ns();
const qre = qrEncode(), t3 = ns(), qrd = qrDecode(), t4 = ns();
for (const [name, result] of Object.entries({'rs.enc': rse, 'rs.dec': rsd, 'qr.enc': qre, 'qr.dec': qrd})) {
    fs.writeFileSync(`${prefix}.${name}`, result);
}
console.log([t1 - t0, t2 - t1, t3 - t2, t4 - t3].join(' '));
