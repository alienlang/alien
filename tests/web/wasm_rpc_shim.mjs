// tests/web/wasm_rpc_shim.mjs -- Thin Node Wasm32 bridge runner for tests/web/wasm_rpc_e2e.aln.
import { readFileSync } from 'node:fs';
import { createAlienRpcWasmClient } from '../../lib/web/wasm_bridge.mjs';

const cli = await createAlienRpcWasmClient(readFileSync(process.argv[2]));
const out = [];
for (const c of JSON.parse(readFileSync(0, 'utf8'))) {
  const t0 = performance.now();
  try {
    if (c.op === 'http_batch') out.push({ ok: true, vals: await Promise.all(c.vals.map((v) => cli.callHttpUnaryI61(c.url, BigInt(v), c.hash))) });
    else if (c.op === 'http_one') out.push({ ok: true, val: await cli.callHttpUnaryI61(c.url, BigInt(c.v), c.hash) });
    else if (c.op === 'encode_i61') { cli.encodeI61(BigInt(c.v)); out.push({ ok: true }); }
    else if (c.op === 'decode_i61') out.push({ ok: true, val: cli.decodeI61Text(new Uint8Array(c.bytes)) });
    else if (c.op === 'ka_batch') {
      const pool = await cli.createHttpKeepAlivePool(c.url, c.hash, c.vals.length, c.timeout || 5000);
      try { out.push({ ok: true, vals: await Promise.all(c.vals.map((v, i) => pool.callSlot(i, BigInt(v)))) }); }
      finally { pool.close(); }
    } else if (c.op === 'ka_seq') {
      const pool = await cli.createHttpKeepAlivePool(c.url, c.hash, c.slots, c.timeout || 5000);
      const steps = [];
      try {
        for (const s of c.steps) {
          const s0 = performance.now();
          try { steps.push({ ok: true, val: await pool.callSlot(s.slot, BigInt(s.v)), ms: performance.now() - s0 }); }
          catch (e) { steps.push({ ok: false, name: e.name || '', err: String(e.message || e), ms: performance.now() - s0 }); }
        }
      } finally { pool.close(); }
      out.push({ ok: true, steps });
    }
  } catch (e) { out.push({ ok: false, name: e.name || '', err: String(e.message || e), ms: performance.now() - t0 }); }
}
cli.close();
process.stdout.write(JSON.stringify(out));
