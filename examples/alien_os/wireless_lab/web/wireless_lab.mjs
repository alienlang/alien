// examples/alien_os/wireless_lab/web/wireless_lab.mjs -- Zero-dependency browser/Node Wasm32 runner.

export async function loadWirelessLab(wasmBytes) {
  const { instance } = await WebAssembly.instantiate(wasmBytes, {});
  const ex = instance.exports;
  if (typeof ex.alien_wasm_alloc !== 'function') {
    throw new Error('alien_wasm_alloc export missing');
  }
  const scratchPtr = Number(ex.alien_wasm_alloc(4096)) >>> 0;
  if (!scratchPtr) {
    throw new Error('alien_wasm_alloc(4096) returned null');
  }
  ex.wl_lab_init();
  const mem = ex.memory;

  function readReport() {
    const n = Number(ex.wl_lab_last_report(scratchPtr, 4096n));
    const view = new Uint8Array(mem.buffer, scratchPtr, n);
    return JSON.parse(new TextDecoder().decode(view));
  }

  return {
    init() {
      return Number(ex.wl_lab_init());
    },
    runScenario(id, reqRfkill = 0) {
      const ok = Number(ex.wl_lab_run_scenario(BigInt(id), BigInt(reqRfkill)));
      return { ok, latched: Number(ex.wl_lab_rfkill_is_latched()) === 1, report: readReport() };
    },
    pullRfkill() {
      const ok = Number(ex.wl_lab_rfkill_latch());
      return { ok, latched: Number(ex.wl_lab_rfkill_is_latched()) === 1, report: readReport() };
    },
    isLatched() {
      return Number(ex.wl_lab_rfkill_is_latched()) === 1;
    },
  };
}

if (typeof window !== 'undefined' && typeof document !== 'undefined') {
  const out = document.getElementById('out');
  const pill = document.getElementById('rf-pill');
  fetch('./alien_os_wireless_lab.wasm')
    .then((r) => {
      if (!r.ok) throw new Error('HTTP ' + r.status);
      return r.arrayBuffer();
    })
    .then((buf) => loadWirelessLab(buf))
    .then((lab) => {
      function render(res) {
        if (res.latched) {
          pill.textContent = 'RFKILL: GATE_DEAD (LATCHED)';
          pill.classList.add('dead');
        }
        out.textContent = JSON.stringify(res.report, null, 2);
      }
      document.querySelectorAll('button[data-scen]').forEach((btn) => {
        btn.addEventListener('click', () => render(lab.runScenario(Number(btn.dataset.scen))));
      });
      document.getElementById('btn-rfkill').addEventListener('click', () => render(lab.pullRfkill()));
      render(lab.runScenario(0));
    })
    .catch((err) => {
      out.textContent = 'Failed to load Wasm32 lab: ' + err.message;
    });
}
