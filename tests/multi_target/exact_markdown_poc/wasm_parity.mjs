// Wasm32 parity runner for exact_md_alien.wasm (executed in Node v24 and Bun).
// Usage: node wasm_parity.mjs <exact_md_alien.wasm> <expected-dir> <docs-dir> [expected-docs]
//   <expected-dir> holds corpus.jsonl and <doc>.md.json written by `rust_diff_harness --dump-expected`
//   (the Rust exact_markdown::wire::style output), <docs-dir> holds the docs.mjs documents.
// Every corpus case and every document is checked byte for byte. A document is reported as KNOWN_LIMIT
// (never PASS) only when its source plus its expected JSON exceed the 4 MiB wasm32 FFI exchange arena and
// alien_wasm_alloc returns 0; any other allocation failure, rc=0, or mismatch is a FAIL. Exit 1 on any FAIL,
// or when the document count differs from [expected-docs]. The corpus shares one instance; each document gets a
// fresh instance because alien_wasm_free does not coalesce adjacent free blocks (reported as KNOWN_ISSUE below).
import { readFileSync, readdirSync } from 'node:fs';
import { join } from 'node:path';

const [wasmPath, expDir, docsDir, wantDocsArg] = process.argv.slice(2);
if (!wasmPath || !expDir || !docsDir) {
  console.error('Usage: wasm_parity.mjs <exact_md_alien.wasm> <expected-dir> <docs-dir> [expected-docs]');
  process.exit(2);
}
const ARENA_BYTES = 4 * 1024 * 1024;
const runtime = typeof Bun !== 'undefined' ? `bun ${Bun.version}` : `node ${process.version}`;

const bytes = readFileSync(wasmPath);
if (!WebAssembly.validate(bytes)) {
  console.error('[FAIL] WebAssembly.validate rejected', wasmPath);
  process.exit(1);
}
let exp, mem, alloc, free, styleWire;
// (Re)instantiate the module so the 4 MiB FFI exchange arena starts empty.
async function fresh() {
  const { instance } = await WebAssembly.instantiate(bytes, {});
  exp = instance.exports;
  ({ memory: mem, alien_wasm_alloc: alloc, alien_wasm_free: free, exact_md_style_wire: styleWire } = exp);
  if (!mem || !alloc || !free || !styleWire || !exp.alien_last_error) {
    console.error('[FAIL] missing exports (memory, alien_wasm_alloc, alien_wasm_free, exact_md_style_wire, alien_last_error)');
    process.exit(1);
  }
}
await fresh();

class ArenaFull extends Error {}

function lastError() {
  const p = exp.alien_last_error();
  if (!p) return '';
  const view = new Uint8Array(mem.buffer); // re-created after every call: memory.grow detaches old views
  let e = p;
  while (e < view.length && view[e] !== 0) e++;
  return new TextDecoder().decode(view.subarray(p, e));
}

// Call exact_md_style_wire with an exact-size output buffer (size query with a NULL buffer first).
function callWasm(srcBytes, rev, label) {
  const n = srcBytes.length;
  const srcPtr = n > 0 ? alloc(n) : 0;
  if (n > 0 && srcPtr === 0) throw new ArenaFull(`alloc(src=${n}) returned 0`);
  try {
    if (n > 0) new Uint8Array(mem.buffer, srcPtr, n).set(srcBytes);
    const has = rev ? 1 : 0;
    const rs = BigInt(rev ? rev[0] : 0);
    const re = BigInt(rev ? rev[1] : 0);
    const q = Number(styleWire(srcPtr, BigInt(n), has, rs, re, 0, 0n));
    if (q >= 0) throw new Error(`size query returned ${q} (last_error=${JSON.stringify(lastError())})`);
    const need = -q;
    const outPtr = alloc(need);
    if (outPtr === 0) throw new ArenaFull(`alloc(out=${need}) returned 0 with src=${n}`);
    try {
      const w = Number(styleWire(srcPtr, BigInt(n), has, rs, re, outPtr, BigInt(need)));
      if (w !== need) throw new Error(`${label}: wrote ${w}, expected ${need} (last_error=${JSON.stringify(lastError())})`);
      return new TextDecoder().decode(new Uint8Array(mem.buffer, outPtr, w).slice());
    } finally {
      free(outPtr, need);
    }
  } finally {
    if (n > 0) free(srcPtr, n);
  }
}

const enc = new TextEncoder();
let pass = 0;
let fail = 0;
const limits = [];

// 1. Corpus (40 cases incl. reveals, astral UTF-16, malformed markdown).
const corpus = readFileSync(join(expDir, 'corpus.jsonl'), 'utf8').split('\n').filter((l) => l.length > 0).map((l) => JSON.parse(l));
if (corpus.length === 0) {
  console.error('[FAIL] corpus.jsonl is empty');
  process.exit(1);
}
if (process.env.EXACT_GC_STRESS) exp.alien_wasm_gc_stress(1);
for (const c of corpus) {
  try {
    const act = callWasm(enc.encode(c.src), c.rev, c.name);
    if (act === c.exp) pass++;
    else {
      fail++;
      console.error(`[FAIL] corpus ${c.name}: mismatch\n  expected: ${c.exp}\n  actual:   ${act}`);
    }
  } catch (e) {
    fail++;
    console.error(`[FAIL] corpus ${c.name}: ${e.message}`);
  }
}
const corpusPass = pass;
if (process.env.EXACT_GC_STRESS) {
  if (exp.alien_wasm_gc_stress_count() === 0n) throw Error("GC stress did not run");
  exp.alien_wasm_gc_stress(0);
}

// 2. docs.mjs documents.
const docs = readdirSync(docsDir).filter((f) => f.endsWith('.md')).sort();
for (const f of docs) {
  const src = readFileSync(join(docsDir, f));
  const want = readFileSync(join(expDir, `${f}.json`), 'utf8');
  try {
    const act = callWasm(src, null, f);
    if (act === want) pass++;
    else {
      fail++;
      console.error(`[FAIL] doc ${f}: mismatch (expected ${want.length} B, got ${act.length} B)`);
    }
  } catch (e) {
    const outBytes = Buffer.byteLength(want, 'utf8');
    if (e instanceof ArenaFull && src.length + outBytes > ARENA_BYTES) {
      limits.push(`${f} (src=${src.length} B + out=${outBytes} B = ${src.length + outBytes} B > ${ARENA_BYTES} B arena)`);
    } else {
      fail++;
      console.error(`[FAIL] doc ${f}: ${e.message}`);
    }
  }
}

// 3. Allocator reuse probe: free(1 MB) + free(2 MB) adjacent blocks, then alloc(3 MB) in a fresh instance.
const issues = [];
{
  await fresh();
  const a = alloc(1000000);
  const b = alloc(2000000);
  free(b, 2000000);
  free(a, 1000000);
  if (a !== 0 && b !== 0 && alloc(3000000) === 0) {
    issues.push('alien_wasm_free does not coalesce adjacent free blocks (alloc 1 MB + 2 MB, free both, alloc 3 MB -> 0)');
  }
  await fresh();
}

// 4. Fail-closed contract on wasm32 (invalid UTF-8 must return 0 and set alien_last_error).
{
  const bad = new Uint8Array([0x61, 0xff, 0x62]);
  const p = alloc(bad.length);
  new Uint8Array(mem.buffer, p, bad.length).set(bad);
  const rc = Number(styleWire(p, BigInt(bad.length), 0, 0n, 0n, 0, 0n));
  free(p, bad.length);
  const err = lastError();
  if (rc !== 0 || err === '') {
    fail++;
    console.error(`[FAIL] invalid UTF-8 not rejected on wasm32: rc=${rc} last_error=${JSON.stringify(err)}`);
  }
  // The instance must still work after a fail-closed call.
  if (callWasm(enc.encode(corpus[2].src), corpus[2].rev, 'recovery') !== corpus[2].exp) {
    fail++;
    console.error('[FAIL] wasm32 instance did not recover after a fail-closed call');
  }
}

const wantDocs = wantDocsArg === undefined ? null : Number(wantDocsArg);
if (wantDocs !== null && docs.length !== wantDocs) {
  fail++;
  console.error(`[FAIL] expected ${wantDocs} documents in ${docsDir}, found ${docs.length}`);
}
for (const l of limits) console.log(`[KNOWN_LIMIT] wasm32 4 MiB FFI exchange arena: ${l}`);
for (const i of issues) console.log(`[KNOWN_ISSUE] wasm32 backend: ${i}`);
console.log(
  `WASM_PARITY ${runtime}: corpus=${corpusPass}/${corpus.length} docs=${pass - corpusPass}/${docs.length} known_limit=${limits.length} known_issue=${issues.length} fail=${fail}`,
);
process.exit(fail || limits.length || issues.length ? 1 : 0);
