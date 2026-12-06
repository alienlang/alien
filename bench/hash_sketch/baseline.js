// Node baseline: OpenSSL SHA, pinned WebAssembly xxHash, JavaScript packed sketches.
'use strict';
const fs = require('node:fs');
const { createHash } = require('node:crypto');
const path = require('node:path');
const half = 500_000;
const mul = 0xc6a4a7935bd1e995n;
const mask = (1n << 64n) - 1n;

function murmur(key) {
  let k = (BigInt(key) * mul) & mask;
  k = ((k ^ (k >> 47n)) * mul) & mask;
  let h = ((2026n ^ (8n * mul) ^ k) * mul) & mask;
  h = ((h ^ (h >> 47n)) * mul) & mask;
  h ^= h >> 47n;
  return [Number(h & 0xffffffffn), Number(h >> 32n)];
}

function bloom(v, lo, hi, add) {
  const m = 9585088;
  let i = lo % m;
  const step = ((hi | 1) >>> 0) % m;
  for (let j = 0; j < 7; ++j) {
    const bit = 1 << (i & 31);
    if (add) v[i >>> 5] |= bit;
    else if (!(v[i >>> 5] & bit)) return 0;
    i += step;
    if (i >= m) i -= m;
  }
  return 1;
}

function cms(v, lo, hi, add) {
  let least = 0xffffffff;
  for (let r = 0; r < 3; ++r) {
    let x = Math.imul(lo ^ (lo >>> 16), 2246822507);
    x = Math.imul(x ^ (x >>> 13), 3266489909);
    const i = r * 272 + Math.floor((((x ^ (x >>> 16)) >>> 0) * 272) / 4294967296);
    if (add) ++v[i];
    else if (v[i] < least) least = v[i];
    lo = (lo + (hi | 1)) >>> 0;
  }
  return least;
}

function hll(v, lo, hi) {
  const i = hi >>> 18, top = (hi << 14) | (lo >>> 18);
  const rank = top ? Math.clz32(top) + 1 : Math.clz32((lo << 14) | (1 << 13)) + 33;
  if (rank > v[i]) v[i] = rank;
}

function sketch(work) {
  const [n, width, visit, merge] = {
    bloom: [299534, 4, bloom, (a, b) => a | b],
    cms: [816, 8, cms, (a, b) => a + b],
    hll: [1 << 14, 1, hll, Math.max],
  }[work];
  const start = process.hrtime.bigint();
  const a = new Uint32Array(n), b = new Uint32Array(n);
  for (let i = 0; i < 2 * half; ++i) {
    const [lo, hi] = murmur(i);
    visit(i < half ? a : b, lo, hi, true);
  }
  for (let i = 0; i < n; ++i) a[i] = merge(a[i], b[i]);
  let total = 0;
  if (work === 'hll') {
    let sum = 0;
    for (let i = 0; i < n; ++i) sum += 1 / 2 ** a[i];
    total = Math.trunc((0.7213 / (1 + 1.079 / n)) * (n * n) / sum);
  } else {
    for (let i = half; i < 3 * half; ++i) {
      const [lo, hi] = murmur(i);
      total += visit(a, lo, hi, false);
    }
  }
  const elapsed = process.hrtime.bigint() - start;
  const out = Buffer.alloc(n * width + 8);
  for (let i = 0; i < n; ++i) out.writeUIntLE(a[i], i * width, Math.min(4, width));
  out.writeBigUInt64LE(BigInt(total), n * width);
  return [out, elapsed];
}

async function hash(work, input) {
  if (work === 'sha256') {
    const start = process.hrtime.bigint();
    const out = createHash('sha256').update(input).digest();
    return [out, process.hrtime.bigint() - start];
  }
  const dir = path.resolve(process.env.HASH_SKETCH_NODE_MODULE || 'node_modules/xxhash-wasm');
  if (require(path.join(dir, 'package.json')).version !== '1.1.0') throw Error('expected xxhash-wasm 1.1.0');
  const xx = await require(dir)();
  const width = work === 'xxh32' ? 4 : 8;
  const out = Buffer.alloc(width);
  const start = process.hrtime.bigint();
  if (work === 'xxh32') out.writeUInt32LE(xx.h32Raw(input));
  else if (work === 'xxh64') out.writeBigUInt64LE(xx.h64Raw(input));
  else throw Error('unknown hash workload');
  return [out, process.hrtime.bigint() - start];
}

async function main() {
  const [work, input, output] = process.argv.slice(2);
  const [out, elapsed] = ['bloom', 'cms', 'hll'].includes(work) ? sketch(work) : await hash(work, fs.readFileSync(input));
  fs.writeFileSync(output, out);
  console.log(String(elapsed));
}
main().catch(e => { console.error(e); process.exitCode = 1; });
