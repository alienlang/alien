// Node baseline: @dqbd/tiktoken's Rust-to-Wasm BPE, with Node worker threads for batches.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const {once} = require('node:events');
const {Worker, isMainThread, parentPort, workerData} = require('node:worker_threads');
const {Tiktoken} = require('@dqbd/tiktoken/lite');
const pattern = String.raw`'(?i:[sdmt]|ll|ve|re)|[^\r\n\p{L}\p{N}]?+\p{L}++|\p{N}{1,3}+| ?[^\s\p{L}\p{N}]++[\r\n]*+|\s++$|\s*[\r\n]|\s+(?!\S)|\s`;

function model(directory) {
    return new Tiktoken(fs.readFileSync(path.join(directory, 'cl100k.tiktoken'), 'utf8'), {}, pattern);
}

function docs(directory) {
    const raw = fs.readFileSync(path.join(directory, 'corpus.bin'));
    const rows = [];
    for (let i = 0; i < raw.length;) {
        const size = raw.readUInt32LE(i);
        rows.push(raw.toString('utf8', i + 4, i + 4 + size));
        i += size + 4;
    }
    return rows;
}

function speed(bytes, start) {
    return (bytes * 1000 / Number(process.hrtime.bigint() - start)).toFixed(6);
}

function decode(directory, first, action) {
    const enc = model(directory);
    const base = enc.encode_ordinary(first);
    const ids = new Uint32Array(1000000);
    for (let i = 0; i < ids.length; i++) ids[i] = base[i % base.length];
    const start = process.hrtime.bigint();
    const out = enc.decode(ids);
    const throughput = speed(out.length, start);
    if (action === 'verify-decode') fs.writeFileSync(path.join(directory, 'node-decode-1.ids'), out);
    else console.log(throughput);
    enc.free();
}

async function main() {
    const [, , directory, threads, action] = process.argv;
    const cores = Number(threads);
    const rows = docs(directory);
    if (action.includes('decode')) return decode(directory, rows[0], action);
    const verify = action === 'verify';
    let out, throughput;
    if (cores === 1) {
        const enc = model(directory);
        const t = process.hrtime.bigint();
        out = rows.map(s => enc.encode_ordinary(s));
        throughput = speed(4194304, t);
        enc.free();
    } else {
        const workers = Array.from({length: cores}, (_, k) => new Worker(__filename, {workerData: {
            directory, rows: rows.filter((_, i) => i % cores === k)
        }}));
        await Promise.all(workers.map(w => once(w, 'message')));
        const start = process.hrtime.bigint();
        const responses = workers.map(w => once(w, 'message'));
        workers.forEach(w => w.postMessage(true));
        const chunks = await Promise.all(responses);
        out = rows.map((_, i) => chunks[i % cores][0][Math.floor(i / cores)]);
        throughput = speed(4194304, start);
        await Promise.all(workers.map(w => w.terminate()));
    }
    if (verify) {
        const fd = fs.openSync(path.join(directory, `node-${cores}.ids`), 'w');
        for (const v of out) {
            const bytes = Buffer.allocUnsafe(v.length * 4);
            for (let i = 0; i < v.length; i++) bytes.writeUInt32LE(v[i], i * 4);
            fs.writeSync(fd, bytes);
        }
        fs.closeSync(fd);
    } else console.log(throughput);
}

if (isMainThread) {
    main().catch(err => { console.error(err); process.exit(1); });
} else {
    const enc = model(workerData.directory);
    parentPort.once('message', () => {
        const arrays = workerData.rows.map(s => enc.encode_ordinary(s));
        parentPort.postMessage(arrays, arrays.map(a => a.buffer));
        enc.free();
    });
    parentPort.postMessage('ready');
}
