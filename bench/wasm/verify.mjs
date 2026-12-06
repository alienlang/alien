// Replays the optimization regression manifest from exp_wasm_test.aln against V8.
import assert from 'node:assert/strict';
import { readFileSync } from 'node:fs';

const [path] = process.argv.slice(2);
if (!path) throw new Error('usage: node verify.mjs PERF_FIXTURES_OUTPUT');
const rows = JSON.parse(readFileSync(path, 'utf8')).split('\n');
assert.ok(rows.length > 0 && rows.every(row => row.startsWith('X ')), 'expected nonempty execution manifest');
const bits = new DataView(new ArrayBuffer(8));

function arg(text) {
  const [type, a, b] = text.split(':');
  if (type === 'i32') return Number(a);
  if (type === 'f32') {
    bits.setUint32(0, Number(a));
    return bits.getFloat32(0);
  }
  if (type === 'f64') {
    bits.setUint32(0, Number(a));
    bits.setUint32(4, Number(b));
    return bits.getFloat64(0);
  }
  throw new Error(`unexpected argument type: ${type}`);
}

function show(type, x) {
  if (type === 'i32') return `i32:${x}`;
  if (type === 'f32') {
    bits.setFloat32(0, x);
    return `f32:0x${bits.getUint32(0).toString(16).padStart(8, '0')}`;
  }
  if (type === 'f64') {
    bits.setFloat64(0, x);
    return `f64:0x${bits.getBigUint64(0).toString(16).padStart(16, '0')}`;
  }
  throw new Error(`unexpected result type: ${type}`);
}

for (const row of rows) {
  const [input, expected] = row.split(' => ');
  const [, label, hex, name, arity, ...args] = input.trim().split(/\s+/u);
  assert.equal(args.length, Number(arity), label);
  const fn = new WebAssembly.Instance(new WebAssembly.Module(Buffer.from(hex, 'hex'))).exports[name];
  assert.equal(typeof fn, 'function', label);
  const call = () => fn(...args.map(arg));
  if (expected === 'wasm: trap: out of bounds memory access') {
    assert.throws(call, { name: 'RuntimeError', message: /out of bounds/iu }, label);
  } else {
    assert.equal(show(expected.split(':')[0], call()), expected, label);
  }
}
console.log(`V8 agreed on all ${rows.length} optimization fixtures`);
