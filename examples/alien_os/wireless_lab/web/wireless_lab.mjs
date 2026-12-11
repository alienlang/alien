// examples/alien_os/wireless_lab/web/wireless_lab.mjs -- Reusable loader & browser harness for wireless_lab.wasm (v3 + v4).

const SCRATCH_CAP = 4096;
const dec = new TextDecoder();

export async function loadWirelessLab(bytes) {
  const mod = await WebAssembly.compile(bytes);
  const imports = WebAssembly.Module.imports(mod);
  if (imports.length !== 0) {
    throw new Error(`Expected 0 Wasm imports, got ${imports.length}`);
  }
  const inst = await WebAssembly.instantiate(mod, {});
  const ex = inst.exports;
  const scratchPtr = ex.alien_wasm_alloc(SCRATCH_CAP) >>> 0;
  if (scratchPtr === 0 || scratchPtr + SCRATCH_CAP > ex.memory.buffer.byteLength) {
    throw new Error(`Invalid Wasm scratch buffer allocation: ptr=${scratchPtr}`);
  }
  ex.wl_lab_init();

  function readReport() {
    const rawN = ex.wl_lab_last_report(scratchPtr, BigInt(SCRATCH_CAP));
    const n = Number(rawN);
    const mem = new Uint8Array(ex.memory.buffer);
    if (!Number.isSafeInteger(n) || n < 0 || n > SCRATCH_CAP || scratchPtr + n > mem.byteLength) {
      throw new Error(`Invalid report length from Wasm: ${rawN}`);
    }
    const raw = dec.decode(mem.subarray(scratchPtr, scratchPtr + n));
    try {
      return JSON.parse(raw);
    } catch {
      return { raw };
    }
  }

  return {
    init() { return Number(ex.wl_lab_init()); },
    isLatched() { return Number(ex.wl_lab_rfkill_is_latched()) === 1; },
    runScenario(id, reqRfkill = 0) {
      const ok = Number(ex.wl_lab_run_scenario(BigInt(id), BigInt(reqRfkill)));
      return { ok, latched: Number(ex.wl_lab_rfkill_is_latched()) === 1, report: readReport() };
    },
    pullRfkill() {
      const ok = Number(ex.wl_lab_rfkill_latch());
      return { ok, latched: Number(ex.wl_lab_rfkill_is_latched()) === 1, report: readReport() };
    },
    lastReport() { return readReport(); },
  };
}

if (typeof document !== 'undefined') {
  const outEl = document.getElementById('out');
  const statusEl = document.getElementById('status');
  const rfPillEl = document.getElementById('rf-pill');
  let lab = null;

  const syncPill = () => {
    if (!lab || !rfPillEl) return;
    if (lab.isLatched()) {
      rfPillEl.textContent = 'RFKILL: GATE_DEAD (STICKY UNTIL REBOOT)';
      rfPillEl.className = 'pill dead';
    } else {
      rfPillEl.textContent = 'RFKILL: CLEAR (ACTIVE)';
      rfPillEl.className = 'pill';
    }
  };

  (async () => {
    try {
      const resp = await fetch('./wireless_lab.wasm');
      if (!resp.ok) throw new Error(`HTTP ${resp.status} loading wireless_lab.wasm`);
      const bytes = await resp.arrayBuffer();
      lab = await loadWirelessLab(bytes);
      syncPill();
      if (statusEl) {
        statusEl.textContent = `Ready (${(bytes.byteLength / 1024).toFixed(1)} KiB, 0 Wasm imports, 8 v3+v4 scenarios)`;
      }
      if (outEl) outEl.textContent = JSON.stringify(lab.lastReport(), null, 2);
    } catch (err) {
      if (statusEl) statusEl.textContent = `Load error: ${err.message}`;
      if (outEl) outEl.textContent = JSON.stringify({ error: String(err) }, null, 2);
    }
  })();

  document.querySelectorAll('button[data-scen]').forEach((btn) => {
    btn.addEventListener('click', () => {
      if (!lab) return;
      const id = Number(btn.dataset.scen);
      const r = lab.runScenario(id, 0);
      syncPill();
      if (statusEl) statusEl.textContent = `Scenario ${id}: ${r.ok === 1 ? 'PASS' : 'REJECT'}`;
      if (outEl) outEl.textContent = JSON.stringify(r.report, null, 2);
    });
  });

  document.getElementById('btn-rfkill')?.addEventListener('click', () => {
    if (!lab) return;
    const r = lab.pullRfkill();
    syncPill();
    if (statusEl) statusEl.textContent = 'One-way terminal RFKILL latched (irreversible until reload)';
    if (outEl) outEl.textContent = JSON.stringify(r.report, null, 2);
  });
}
