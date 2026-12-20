// Thin Node/Bun Wasm32 runner shim for tests/multi_target/exact_markdown_poc/wasm_parity.aln.
import { readFileSync } from 'node:fs';
const bytes = readFileSync(process.argv[2]);
const runtime = typeof Bun !== 'undefined' ? `bun ${Bun.version}` : `node ${process.version}`;
if (!WebAssembly.validate(bytes)) { process.stdout.write(JSON.stringify({ runtime, invalid: true })); process.exit(0); }
let exp, mem, alloc, free, styleWire;
async function fresh() {
  exp = (await WebAssembly.instantiate(bytes, {})).instance.exports;
  ({ memory: mem, alien_wasm_alloc: alloc, alien_wasm_free: free, exact_md_style_wire: styleWire } = exp);
}
await fresh();
const missing = !(mem && alloc && free && styleWire && exp.alien_last_error);
const lastErr = () => { const p = exp.alien_last_error(); if (!p) return ''; const v = new Uint8Array(mem.buffer); let e = p; while (e < v.length && v[e] !== 0) e++; return new TextDecoder().decode(v.subarray(p, e)); };
function callWasm(src, rev) {
  const n = src.length, sp = n > 0 ? alloc(n) : 0;
  if (n > 0 && sp === 0) return { ok: false, arena: true, err: `alloc(src=${n})=0` };
  try {
    if (n > 0) new Uint8Array(mem.buffer, sp, n).set(src);
    const q = Number(styleWire(sp, BigInt(n), rev ? 1 : 0, BigInt(rev ? rev[0] : 0), BigInt(rev ? rev[1] : 0), 0, 0n));
    if (q >= 0) return { ok: false, arena: false, err: `size query=${q} (${lastErr()})` };
    const need = -q, op = alloc(need);
    if (op === 0) return { ok: false, arena: true, err: `alloc(out=${need})=0` };
    try {
      const w = Number(styleWire(sp, BigInt(n), rev ? 1 : 0, BigInt(rev ? rev[0] : 0), BigInt(rev ? rev[1] : 0), op, BigInt(need)));
      if (w !== need) return { ok: false, arena: false, err: `wrote ${w}!=${need} (${lastErr()})` };
      return { ok: true, out: new TextDecoder().decode(new Uint8Array(mem.buffer, op, w).slice()) };
    } finally { free(op, need); }
  } finally { if (n > 0) free(sp, n); }
}
const results = [];
if (!missing) for (const c of JSON.parse(readFileSync(0, 'utf8'))) {
  if (c.op === 'gc') { const n = c.on ? 0 : Number(exp.alien_wasm_gc_stress_count()); exp.alien_wasm_gc_stress(c.on ? 1 : 0); results.push({ ok: true, count: n }); }
  else if (c.op === 'call') results.push(callWasm(new TextEncoder().encode(c.src), c.rev));
  else if (c.op === 'file') results.push(callWasm(readFileSync(c.path), null));
  else if (c.op === 'coalesce') { await fresh(); const a = alloc(1000000), b = alloc(2000000); free(b, 2000000); free(a, 1000000); const c3 = a && b ? alloc(3000000) : 1; await fresh(); results.push({ ok: true, coalesced: c3 !== 0 }); }
  else if (c.op === 'bad_utf8') { const p = alloc(3); new Uint8Array(mem.buffer, p, 3).set([0x61, 0xff, 0x62]); const rc = Number(styleWire(p, 3n, 0, 0n, 0n, 0, 0n)); free(p, 3); const err = lastErr(); const rec = callWasm(new TextEncoder().encode(c.recSrc), c.recRev); results.push({ ok: true, rc, err, rec }); }
}
process.stdout.write(JSON.stringify({ runtime, missing, results }));
