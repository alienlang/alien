// examples/alien_os/desktop/web/desktop_wireless_bridge.mjs -- Lazy-loaded AlienOS Wireless Lab Bridge.
import { domEl, fetchVerifiedWasm } from './desktop_core.mjs';

const CAP = 4096;
export const WIRELESS_SCENARIOS = Object.freeze([[0, 'Wi-Fi WPA3-SAE / OWE (v3)'], [1, 'BLE 5.x LESC & GATT (v3)'], [2, 'IEEE 802.15.4 + 6LoWPAN'], [3, 'LTE/5G WWAN MBIM NTB32'], [5, 'v4 BLE 4-Slot + Vault Bond'], [6,
  'v4 Wi-Fi AKM24 / FT-SAE / OWE4'], [7, 'v4 Wi-Fi <-> WWAN Failover']].map(([id, label]) => ({ id, label })));

export class AlienWirelessBridge {
  constructor(opts = {}) { Object.assign(this, { wasmUrl: opts.wasmUrl || './wireless_lab.wasm', expectedCid: typeof opts.expectedCid === 'string' ? opts.expectedCid : (opts.manifest?.assets_sha256?.['wireless_lab.wasm'] || ''),
    fetchFn: typeof opts.fetchFn === 'function' ? opts.fetchFn : ((u) => globalThis.fetch(u)), fetchCount: 0, loaded: false, _loadingPromise: null, wasmBytesLen: 0, exports: null, scratchPtr: 0, _dec: new TextDecoder() }); }
  async ensureLoaded() {
    if (this.loaded && this.exports) return this.exports; if (this._loadingPromise) return this._loadingPromise;
    this._loadingPromise = (async () => {
      this.fetchCount++;
      const { bytes, mod } = await fetchVerifiedWasm({ url: this.wasmUrl, expectedCid: this.expectedCid, requirePin: Boolean(this.expectedCid), allowOmittedOk: true, fetchFn: this.fetchFn, label: this.wasmUrl, requireZeroImports: true });
      const inst = await WebAssembly.instantiate(mod, {}), ptr = inst.exports.alien_wasm_alloc(CAP) >>> 0; if (ptr === 0 || ptr + CAP > inst.exports.memory.buffer.byteLength) throw new Error(`Invalid Wasm scratch allocation: ptr=${ptr}`);
      Object.assign(this, { exports: inst.exports, wasmBytesLen: bytes.byteLength, scratchPtr: ptr, loaded: true }); this.exports.wl_lab_init(); return this.exports;
    })();
    try { return await this._loadingPromise; } catch (e) { this._loadingPromise = null; throw e; }
  }
  async _op(fn) {
    await this.ensureLoaded(); const ok = Number(fn()) === 1, rn = this.exports.wl_lab_last_report(this.scratchPtr, BigInt(CAP)), n = Number(rn), mem = new Uint8Array(this.exports.memory.buffer);
    if (!Number.isSafeInteger(n) || n < 0 || n > CAP || this.scratchPtr + n > mem.byteLength) throw new Error(`Invalid Wasm report length: ${rn}`);
    const t = this._dec.decode(mem.subarray(this.scratchPtr, this.scratchPtr + n)); let report; try { report = JSON.parse(t); } catch { report = { raw: t }; }
    return { ok, rfkillLatched: Number(this.exports.wl_lab_rfkill_is_latched()) === 1, report };
  }
  runScenario(id, req = 0) { return this._op(() => this.exports.wl_lab_run_scenario(BigInt(id), BigInt(req))); }
  latchRfkill() { return this._op(() => this.exports.wl_lab_rfkill_latch()); }
  isRfkillLatched() { return Boolean(this.loaded && this.exports && Number(this.exports.wl_lab_rfkill_is_latched()) === 1); }
}

export function mountWirelessLabPanel(container, bridge, opts = {}) {
  const doc = container.ownerDocument, fenced = () => Boolean(opts.isFenced?.()), status = domEl(doc, 'div', { text: 'Wireless Lab idle (lazy-loads 0-import wireless_lab.wasm on click)' }), out = domEl(doc, 'pre',
    { text: '{ "loaded": false }' });
  const run = (fn, fmt) => async () => { if (fenced()) return;
    try { const r = await fn();
      if (!fenced()) { status.textContent = fmt(r); out.textContent = JSON.stringify(r.report, null, 2); } } catch (e) { if (!fenced()) { status.textContent = `Load error (click to retry): ${e.message}`;
        out.textContent = JSON.stringify({ error: String(e) }, null, 2); } } finally { opts.onUpdate?.(); } };
  const wrap = domEl(doc, 'div', null, status, domEl(doc, 'div', null,
    ...WIRELESS_SCENARIOS.map((s) => domEl(doc, 'button', { type: 'button', text: s.label,
      on: { click: run(() => bridge.runScenario(s.id, 0), (r) => `${s.label}: ${r.ok ? 'PASS' : 'REJECT'} | RFKILL=${r.rfkillLatched ? 'DEAD' : 'CLEAR'}`) } })),
    domEl(doc, 'button', { type: 'button', text: 'Latch One-Way RFKILL', on: { click: run(() => bridge.latchRfkill(), (r) => `RFKILL: ${r.rfkillLatched ? 'GATE_DEAD (sticky until reboot)' : 'CLEAR'}`) } })), out);
  container.appendChild(wrap); return wrap;
}
