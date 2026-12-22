// examples/alien_os/wireless_lab/web/wireless_lab.mjs -- Thin loader & browser harness for wireless_lab.wasm (v3 + v4).
const SCRATCH = 4096, dec = new TextDecoder();
export async function loadWirelessLab(bytes) {
  const mod = await WebAssembly.compile(bytes), imps = WebAssembly.Module.imports(mod);
  if (imps.length !== 0) throw new Error(`Expected 0 Wasm imports, got ${imps.length}`);
  const { exports: ex } = await WebAssembly.instantiate(mod, {}), ptr = ex.alien_wasm_alloc(SCRATCH) >>> 0;
  if (ptr === 0 || ptr + SCRATCH > ex.memory.buffer.byteLength) throw new Error(`Invalid Wasm scratch allocation: ptr=${ptr}`);
  ex.wl_lab_init();
  const isLatched = () => Number(ex.wl_lab_rfkill_is_latched()) === 1;
  const lastReport = () => { const rn = ex.wl_lab_last_report(ptr, BigInt(SCRATCH)), n = Number(rn), mem = new Uint8Array(ex.memory.buffer);
    if (!Number.isSafeInteger(n) || n < 0 || n > SCRATCH || ptr + n > mem.byteLength) throw new Error(`Invalid report length from Wasm: ${rn}`); const raw = dec.decode(mem.subarray(ptr, ptr + n));
    try { return JSON.parse(raw); } catch { return { raw }; } };
  const runOp = (ok) => ({ ok: Number(ok), latched: isLatched(), report: lastReport() });
  return { init: () => Number(ex.wl_lab_init()), isLatched, lastReport, runScenario: (id, rf = 0) => runOp(ex.wl_lab_run_scenario(BigInt(id), BigInt(rf))), pullRfkill: () => runOp(ex.wl_lab_rfkill_latch()) };
}
if (typeof document !== 'undefined') {
  const byId = (id) => document.getElementById(id), [outEl, statusEl, rfEl] = ['out', 'status', 'rf-pill'].map(byId); let lab = null;
  const show = (st, p) => { if (lab && rfEl) { const d = lab.isLatched(); rfEl.textContent = d ? 'RFKILL: GATE_DEAD (STICKY UNTIL REBOOT)' : 'RFKILL: CLEAR (ACTIVE)';
    rfEl.className = d ? 'pill dead' : 'pill'; } if (statusEl) statusEl.textContent = st;
    if (outEl) outEl.textContent = JSON.stringify(p, null, 2); };
  (async () => { try { const r = await fetch('./wireless_lab.wasm'); if (!r.ok) throw new Error(`HTTP ${r.status} loading wireless_lab.wasm`); const b = await r.arrayBuffer(); lab = await loadWirelessLab(b);
    show(`Ready (${(b.byteLength / 1024).toFixed(1)} KiB, 0 Wasm imports, 8 v3+v4 scenarios)`, lab.lastReport()); } catch (e) { lab = null; show(`Load error: ${e.message}`, { error: String(e) }); } })();
  document.querySelectorAll('button[data-scen]').forEach((b) => b.addEventListener('click', () => { if (!lab) return; const id = Number(b.dataset.scen), r = lab.runScenario(id, 0);
    show(`Scenario ${id}: ${r.ok === 1 ? 'PASS' : 'REJECT'}`, r.report); }));
  byId('btn-rfkill')?.addEventListener('click', () => { if (lab) show('One-way terminal RFKILL latched (irreversible until reload)', lab.pullRfkill().report); });
}
