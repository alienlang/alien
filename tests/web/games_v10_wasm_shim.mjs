// tests/web/games_v10_wasm_shim.mjs -- Thin Node/Bun Wasm32 runner for tests/game/test_games_v10_wasm_simd.aln.
import fs from 'node:fs';

if (process.argv[2] === '--bun-only' && (typeof Bun !== 'object' || typeof Bun.version !== 'string')) process.exit(3);
const out = [];
for (const c of JSON.parse(fs.readFileSync(0, 'utf8'))) {
  const mod = new WebAssembly.Module(fs.readFileSync(c.path));
  const imps = WebAssembly.Module.imports(mod).length;
  const inst = new WebAssembly.Instance(mod, {});
  inst.exports.alien_lib_init();
  const vals = [];
  for (const call of c.calls) {
    try {
      vals.push({ ok: true, v: Number(inst.exports[call.fn](...(call.args || []))) });
    } catch (e) {
      vals.push({ ok: false, trap: e instanceof WebAssembly.RuntimeError, err: String(e?.message || e) });
    }
  }
  out.push({ imps, vals });
}
process.stdout.write(JSON.stringify({ bun: typeof Bun === 'object' ? Bun.version : '', out }));
