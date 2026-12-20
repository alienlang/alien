// examples/alien_os/desktop/web/desktop_wireless_bridge.mjs -- Lazy-loaded AlienOS Wireless Lab Bridge.
// Zero cold-boot impact on /desktop/: fetches and instantiates wireless_lab.wasm (0 Wasm imports)
// strictly on demand when the user opens or invokes the Wireless Inspector / Attack Lab panel.

import { domEl, fetchVerifiedWasm } from './desktop_core.mjs';

const SCRATCH_CAP = 4096;

export const WIRELESS_SCENARIOS = Object.freeze([
  { id: 0, label: 'Wi-Fi WPA3-SAE / OWE (v3)' },
  { id: 1, label: 'BLE 5.x LESC & GATT (v3)' },
  { id: 2, label: 'IEEE 802.15.4 + 6LoWPAN' },
  { id: 3, label: 'LTE/5G WWAN MBIM NTB32' },
  { id: 5, label: 'v4 BLE 4-Slot + Vault Bond' },
  { id: 6, label: 'v4 Wi-Fi AKM24 / FT-SAE / OWE4' },
  { id: 7, label: 'v4 Wi-Fi <-> WWAN Failover' },
]);

export class AlienWirelessBridge {
  constructor(opts = {}) {
    this.wasmUrl = opts.wasmUrl || './wireless_lab.wasm';
    this.expectedCid = typeof opts.expectedCid === 'string' ? opts.expectedCid : (opts.manifest?.assets_sha256?.['wireless_lab.wasm'] || '');
    this.fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn : ((u) => globalThis.fetch(u));
    this.fetchCount = 0; this.loaded = false; this._loadingPromise = null;
    this.wasmBytesLen = 0; this.exports = null; this.scratchPtr = 0; this._dec = new TextDecoder();
  }

  async ensureLoaded() {
    if (this.loaded && this.exports) return this.exports;
    if (this._loadingPromise) return this._loadingPromise;
    this._loadingPromise = (async () => {
      this.fetchCount += 1;
      const { bytes, mod } = await fetchVerifiedWasm({
        url: this.wasmUrl, expectedCid: this.expectedCid, requirePin: Boolean(this.expectedCid),
        allowOmittedOk: true, fetchFn: this.fetchFn, label: this.wasmUrl, requireZeroImports: true,
      });
      const inst = await WebAssembly.instantiate(mod, {});
      const ptr = inst.exports.alien_wasm_alloc(SCRATCH_CAP) >>> 0;
      if (ptr === 0 || ptr + SCRATCH_CAP > inst.exports.memory.buffer.byteLength) throw new Error(`Invalid Wasm scratch allocation: ptr=${ptr}`);
      this.exports = inst.exports; this.wasmBytesLen = bytes.byteLength; this.scratchPtr = ptr;
      this.exports.wl_lab_init(); this.loaded = true;
      return this.exports;
    })();
    try { return await this._loadingPromise; } catch (err) { this._loadingPromise = null; throw err; }
  }

  _readLastReport() {
    const rawN = this.exports.wl_lab_last_report(this.scratchPtr, BigInt(SCRATCH_CAP)), n = Number(rawN);
    const mem = new Uint8Array(this.exports.memory.buffer);
    if (!Number.isSafeInteger(n) || n < 0 || n > SCRATCH_CAP || this.scratchPtr + n > mem.byteLength) throw new Error(`Invalid Wasm report length: ${rawN}`);
    const text = this._dec.decode(mem.subarray(this.scratchPtr, this.scratchPtr + n));
    try { return JSON.parse(text); } catch { return { raw: text }; }
  }

  async runScenario(id, reqRfkill = 0) {
    await this.ensureLoaded();
    const ok = Number(this.exports.wl_lab_run_scenario(BigInt(id), BigInt(reqRfkill))) === 1;
    return { ok, rfkillLatched: Number(this.exports.wl_lab_rfkill_is_latched()) === 1, report: this._readLastReport() };
  }

  async latchRfkill() {
    await this.ensureLoaded();
    const ok = Number(this.exports.wl_lab_rfkill_latch()) === 1;
    return { ok, rfkillLatched: Number(this.exports.wl_lab_rfkill_is_latched()) === 1, report: this._readLastReport() };
  }

  isRfkillLatched() { return Boolean(this.loaded && this.exports && Number(this.exports.wl_lab_rfkill_is_latched()) === 1); }
}

export function mountWirelessLabPanel(container, bridge, opts = {}) {
  const doc = container.ownerDocument;
  const fenced = () => (typeof opts.isFenced === 'function' ? Boolean(opts.isFenced()) : false);
  const notify = () => { if (typeof opts.onUpdate === 'function') opts.onUpdate(); };
  const status = domEl(doc, 'div', { text: 'Wireless Lab idle (lazy-loads 0-import wireless_lab.wasm on click)' });
  const out = domEl(doc, 'pre', { text: '{ "loaded": false }' });

  const runAction = (fn, fmtStatus) => async () => {
    if (fenced()) return;
    try {
      const res = await fn();
      if (fenced()) return;
      status.textContent = fmtStatus(res);
      out.textContent = JSON.stringify(res.report, null, 2);
    } catch (err) {
      if (!fenced()) { status.textContent = `Load error (click to retry): ${err.message}`; out.textContent = JSON.stringify({ error: String(err) }, null, 2); }
    } finally { notify(); }
  };

  const btnRow = domEl(doc, 'div', null,
    ...WIRELESS_SCENARIOS.map((s) => domEl(doc, 'button', {
      type: 'button', text: s.label,
      on: { click: runAction(() => bridge.runScenario(s.id, 0), (r) => `${s.label}: ${r.ok ? 'PASS' : 'REJECT'} | RFKILL=${r.rfkillLatched ? 'DEAD' : 'CLEAR'}`) },
    })),
    domEl(doc, 'button', {
      type: 'button', text: 'Latch One-Way RFKILL',
      on: { click: runAction(() => bridge.latchRfkill(), (r) => `RFKILL: ${r.rfkillLatched ? 'GATE_DEAD (sticky until reboot)' : 'CLEAR'}`) },
    }));

  const wrap = domEl(doc, 'div', null, status, btnRow, out);
  container.appendChild(wrap);
  return wrap;
}
