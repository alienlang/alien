// examples/alien_os/desktop/web/desktop_wireless_bridge.mjs -- Lazy-loaded AlienOS Wireless Lab Bridge.
import { fetchVerifiedWasm, ui, viewer } from './desktop_core.mjs';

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
  const fenced = () => Boolean(opts.isFenced?.()), show = (t, o) => { if (!fenced()) { V.refs.status.textContent = t; V.refs.out.textContent = JSON.stringify(o, null, 2); } };
  const run = async (fn, fmt) => { if (fenced()) return; try { const r = await fn(); show(fmt(r), r.report); } catch (e) { show(`Load error (click to retry): ${e.message}`, { error: String(e) }); } finally { opts.onUpdate?.(); } };
  const V = viewer(container.ownerDocument, { latch: () => run(() => bridge.latchRfkill(), (r) => `RFKILL: ${r.rfkillLatched ? 'GATE_DEAD (sticky until reboot)' : 'CLEAR'}`),
    run: (id, label) => run(() => bridge.runScenario(id, 0), (r) => `${label}: ${r.ok ? 'PASS' : 'REJECT'} | RFKILL=${r.rfkillLatched ? 'DEAD' : 'CLEAR'}`) });
  V.show(container, ui('wireless_lab', WIRELESS_SCENARIOS)); return { status: V.refs.status, out: V.refs.out };
}
