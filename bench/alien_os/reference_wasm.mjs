// Time the same SDK recovery batch as reference.aln; no JS inside the batch.
import { readFileSync } from 'node:fs';
import { hrtime } from 'node:process';

const [file, arg] = process.argv.slice(2);
const n = Number(arg);
if (process.argv.length !== 4 || arg.length > 4300 || !/^[0-9]+$/.test(arg) ||
    !Number.isInteger(n) || n < 1 || n > 10000) {
  throw new Error('usage: reference_wasm.mjs MODULE.wasm N');
}
const { instance } = await WebAssembly.instantiate(readFileSync(file), {});
const recover = instance.exports.recover_batch;
if (recover(8n) !== 8n) throw new Error('warmup checksum mismatch');
const start = hrtime.bigint();
const digest = recover(BigInt(n));
const elapsed = hrtime.bigint() - start;
if (digest !== BigInt(n)) throw new Error('Wasm checksum mismatch');
console.log(`${elapsed} ${digest}`);
