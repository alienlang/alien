// Node/V8 baseline: same input module, repeated export calls and u32 checksum as the Alien worker.
import { readFileSync } from 'node:fs';
const [name, file, input, repeats] = process.argv.slice(2);
const n = Number(input), reps = Number(repeats);
const bytes = readFileSync(file);
const start = process.hrtime.bigint();
const fn = new WebAssembly.Instance(new WebAssembly.Module(bytes)).exports[name];
let sum = 0;
for (let i = 0; i < reps; ++i) sum = (sum + fn(n)) >>> 0;
const elapsed = process.hrtime.bigint() - start;
console.log(`${sum} ${elapsed}`);
