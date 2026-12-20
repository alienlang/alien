// examples/alien_os/wireless_lab/web/wireless_lab.mjs -- Reusable loader & browser harness for wireless_lab.wasm (v3 + v4).

const SCRATCH_CAP = 4096, dec = new TextDecoder();

export async function loadWirelessLab(bytes) {
  const mod = await WebAssembly.compile(bytes);
  const imports = WebAssembly.Module.imports(mod);
  if (imports.length !== 0) throw new Error(`Expected 0 Wasm imports, got ${imports.length}`);
  const { exports: ex } = await WebAssembly.instantiate(mod, {});
  const scratchPtr = ex.alien_wasm_alloc(SCRATCH_CAP) >>> 0;
  if (scratchPtr === 0 || scratchPtr + SCRATCH_CAP > ex.memory.buffer.byteLength) {
    throw new Error(`Invalid Wasm scratch buffer allocation: ptr=${scratchPtr}`);
  }
  ex.wl_lab_init();

  const isLatched = () => Number(ex.wl_lab_rfkill_is_latched()) === 1;
  function readReport() {
    const rawN = ex.wl_lab_last_report(scratchPtr, BigInt(SCRATCH_CAP)), n = Number(rawN), mem = new Uint8Array(ex.memory.buffer);
    if (!Number.isSafeInteger(n) || n < 0 || n > SCRATCH_CAP || scratchPtr + n > mem.byteLength) {
      throw new Error(`Invalid report length from Wasm: ${rawN}`);
    }
    const raw = dec.decode(mem.subarray(scratchPtr, scratchPtr + n));
    try { return JSON.parse(raw); } catch { return { raw }; }
  }
  const runOp = (ok) => ({ ok: Number(ok), latched: isLatched(), report: readReport() });
  return {
    init: () => Number(ex.wl_lab_init()), isLatched, lastReport: readReport,
    runScenario: (id, reqRfkill = 0) => runOp(ex.wl_lab_run_scenario(BigInt(id), BigInt(reqRfkill))),
    pullRfkill: () => runOp(ex.wl_lab_rfkill_latch()),
  };
}

if (typeof document !== 'undefined') {
  const byId = (id) => document.getElementById(id);
  const outEl = byId('out'), statusEl = byId('status'), rfPillEl = byId('rf-pill');
  let lab = null;

  const show = (status, payload) => {
    if (lab && rfPillEl) {
      const dead = lab.isLatched();
      rfPillEl.textContent = dead ? 'RFKILL: GATE_DEAD (STICKY UNTIL REBOOT)' : 'RFKILL: CLEAR (ACTIVE)';
      rfPillEl.className = dead ? 'pill dead' : 'pill';
    }
    if (statusEl) statusEl.textContent = status;
    if (outEl) outEl.textContent = JSON.stringify(payload, null, 2);
  };

  (async () => {
    try {
      const resp = await fetch('./wireless_lab.wasm');
      if (!resp.ok) throw new Error(`HTTP ${resp.status} loading wireless_lab.wasm`);
      const bytes = await resp.arrayBuffer();
      const loaded = await loadWirelessLab(bytes);
      const report = loaded.lastReport();
      lab = loaded;
      show(`Ready (${(bytes.byteLength / 1024).toFixed(1)} KiB, 0 Wasm imports, 8 v3+v4 scenarios)`, report);
    } catch (err) { lab = null; show(`Load error: ${err.message}`, { error: String(err) }); }
  })();

  document.querySelectorAll('button[data-scen]').forEach((btn) => btn.addEventListener('click', () => {
    if (!lab) return;
    const id = Number(btn.dataset.scen), r = lab.runScenario(id, 0);
    show(`Scenario ${id}: ${r.ok === 1 ? 'PASS' : 'REJECT'}`, r.report);
  }));

  byId('btn-rfkill')?.addEventListener('click', () => {
    if (lab) show('One-way terminal RFKILL latched (irreversible until reload)', lab.pullRfkill().report);
  });
}
