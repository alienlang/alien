// examples/alien_os/desktop/web/desktop_browser_v16_bridge.mjs -- Lazy SHA-256-pinned AlienBrowser V16 Wasm bridge.
import { boundedUrl, fetchVerifiedWasm, HEX64_RE, ui, viewer, wasmAllocCopy, wasmReadResize } from './desktop_core.mjs';

const TE = new TextEncoder(), TD = new TextDecoder();
export const V16_LAB_URL = 'alien://os/html5-lab';
export const V16_PRESETS = Object.freeze([
  { id: 'grid-dashboard', url: 'alien://os/html5-lab#grid-dashboard', label: 'Grid Dashboard' },
  { id: 'css-cards', url: 'alien://os/html5-lab#css-cards', label: 'CSS Cards & Tokens' },
  { id: 'dom-canvas-lab', url: 'alien://os/html5-lab#dom-canvas-lab', label: 'Interactive DOM Test' },
]);
export const validateV16LabUrl = (raw) => ui('v16_url', boundedUrl(raw, 96));

export class AlienBrowserV16Bridge {
  constructor(o = {}) {
    Object.assign(this, { manifest: o.manifest || null, kernel: o.kernel || null, fetchFn: typeof o.fetchFn === 'function' ? o.fetchFn : globalThis.fetch, loaded: false, loading: false, fetchCount: 0, wasmBytesLen: 0, verifiedCid: '',
    activePresetId: V16_PRESETS[0].id, lastAudit: null, lastPatch: null, lastError: '', instance: null, e: null }); }
  setManifest(m) { if (m && typeof m === 'object') this.manifest = m; }
  getState() { const { loaded, loading, fetchCount, wasmBytesLen, verifiedCid, activePresetId, lastAudit, lastPatch, lastError } = this;
    return { loaded, loading, fetchCount, wasmBytesLen, verifiedCid, activePresetId, lastAudit, lastPatch, lastError }; }
  _alloc(s) { const b = TE.encode(s); return { p: wasmAllocCopy(this.e, b), len: b.length, allocLen: b.length || 1 }; } _json(fn) { return JSON.parse(TD.decode(wasmReadResize(this.e, fn, 8192, 6))); }
  async loadEngine(o = {}) {
    if (this.loaded && this.instance) return { ok: true, cached: true, cid: this.verifiedCid, bytes: this.wasmBytesLen }; if (this.loading) return { ok: false, code: 'ERR_BUSY', error: 'V16 engine load in progress' };
    this.loading = true; this.lastError = '';
    try {
      const sp = (o.manifest || this.manifest)?.browser_v16;
      if (!sp || typeof sp !== 'object' || sp.file !== 'alien_browser_v16.wasm' || typeof sp.cid !== 'string' || !HEX64_RE.test(sp.cid)) throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid browser_v16 pin');
      const fetchFn = typeof o.fetchFn === 'function' ? o.fetchFn : this.fetchFn; if (typeof fetchFn !== 'function') throw new Error('ERR_STATE: fetch is required to lazy-load alien_browser_v16.wasm');
      this.fetchCount++; const { bytes, cid, mod } = await fetchVerifiedWasm({ url: './alien_browser_v16.wasm', expectedCid: sp.cid, fetchFn, label: 'alien_browser_v16.wasm', requireZeroImports: true });
      const inst = await WebAssembly.instantiate(mod, {}); inst.exports.alien_lib_init?.(); Object.assign(this, { instance: inst, e: inst.exports, wasmBytesLen: bytes.length, verifiedCid: cid, loaded: true });
      return { ok: true, cached: false, cid, bytes: bytes.length };
    } catch (e) { this.lastError = String(e?.message || e); this.loaded = false; this.instance = this.e = null; return { ok: false, code: 'ERR_CORRUPT', error: this.lastError }; } finally { this.loading = false; }
  }
  renderPreset(id, w = 480, h = 280, canvasEl = null) {
    if (!this.loaded || !this.e) return { ok: false, code: 'ERR_STATE', error: 'AlienBrowser V16 engine not loaded (click Load first)' };
    const pMeta = V16_PRESETS.find((x) => x.id === id) || V16_PRESETS[0], uc = validateV16LabUrl(pMeta.url); if (!uc.ok) return uc;
    let p = null; try { p = this.kernel?.execHostCtrl({ op: 'host_ui_v16_preset', id: pMeta.id }); } catch (e) { this.lastError = String(e?.message || e); return { ok: false, code: 'ERR_TRAP', error: this.lastError }; }
    if (!p?.ok || typeof p.aml !== 'string') return { ok: false, code: 'ERR_STATE', error: 'desktop kernel V16 preset unavailable' };
    const cw = Math.max(160, Math.min(1280, Number.isFinite(w) ? Math.floor(w) : 480)), ch = Math.max(120, Math.min(720, Number.isFinite(h) ? Math.floor(h) : 280)), nb = cw * ch * 4; let src = null, q = null, op = 0;
    try {
      src = this._alloc(p.aml); q = this._alloc(p.patchQuery);
      const audit = this._json((o, c) => this.e.slim_audit_aml_json(src.p, BigInt(src.len), o, BigInt(c))), patch = this._json((o, c) => this.e.slim_patch_and_a11y_json(src.p, BigInt(src.len), q.p, BigInt(q.len), o, BigInt(c)));
      op = this.e.alien_wasm_alloc(nb); if (op <= 0) throw new Error('ERR_NOMEM: RGBA output buffer allocation failed');
      const wr = Number(this.e.slim_render_rgba(src.p, BigInt(src.len), BigInt(cw), BigInt(ch), op, BigInt(nb))); if (wr !== nb) throw new Error(`ERR_RENDER: slim_render_rgba returned ${wr} (expected ${nb})`);
      const rgba = new Uint8Array(this.e.memory.buffer, op, nb).slice();
      if (typeof canvasEl?.getContext === 'function') { if (canvasEl.width !== cw) canvasEl.width = cw; if (canvasEl.height !== ch) canvasEl.height = ch; const ctx = canvasEl.getContext('2d');
        if (ctx) { const im = ctx.createImageData(cw, ch); im.data.set(rgba); ctx.putImageData(im, 0, 0); } }
      Object.assign(this, { activePresetId: p.id, lastAudit: audit, lastPatch: patch, lastError: '' }); return { ok: true, url: p.url, presetId: p.id, w: cw, h: ch, rgbaLen: rgba.length, rgba, audit, patch };
    } catch (e) { this.lastError = String(e?.message || e); return { ok: false, code: 'ERR_RENDER', error: this.lastError }; } finally { if (op > 0) this.e.alien_wasm_free(op, nb); if (q?.p) this.e.alien_wasm_free(q.p, q.allocLen);
    if (src?.p) this.e.alien_wasm_free(src.p, src.allocLen); }
  }
}

export function mountBrowserV16Panel(el, shim, bridge, opts = {}) {
  if (!el || typeof document === 'undefined') return null;
  const fenced = () => shim.locked || shim.halted || shim.framedRo, say = (t, k = '') => { $.status.textContent = t; $.status.className = `lab-summary-banner${k && ` lab-summary-${k}`}`; };
  const renderSelected = (id) => { const r = bridge.renderPreset(id, 480, 280, $.canvas); if (!r.ok) { say(`V16 Render Error: ${r.error}`, 'warn'); return r; }
    const [st, meta] = ui('v16_text', { url: r.url, w: r.w, h: r.h, cid: bridge.verifiedCid, audit: r.audit, patch: r.patch }); say(st, 'pass'); $.meta.textContent = meta; return r; };
  const $ = viewer(el.ownerDocument || document, {
    close: () => { el.hidden = true; opts.onClose?.(); }, preset: (id) => { if (!fenced()) renderSelected(id); },
    load: async () => { if (fenced()) return say('V16 Load Refused (fail-closed): desktop is locked, halted, or framed read-only.', 'warn'); say('Fetching & SHA-256 verifying alien_browser_v16.wasm...');
      const lr = await bridge.loadEngine({ manifest: shim.manifest }); if (fenced()) return; if (!lr.ok) return say(`V16 Load Failed (fail-closed): ${lr.error}`, 'warn');
      $.load.textContent = `V16 Loaded (${(lr.bytes / 1024).toFixed(0)} KiB raw, 0 imports)`; for (const c of $.bar.children) c.disabled = false; renderSelected(bridge.activePresetId); },
  }, { trusted: (ev) => ev.isTrusted === true || (shim.input.droppedUntrusted++, false) }).show(el, ui('v16', V16_PRESETS));
  return { renderSelected, canvas: $.canvas, statusEl: $.status, metaEl: $.meta };
}
