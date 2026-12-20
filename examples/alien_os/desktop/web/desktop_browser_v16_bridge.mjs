// examples/alien_os/desktop/web/desktop_browser_v16_bridge.mjs -- Opt-in, strictly lazy-loaded
// AlienBrowser V16 sandboxed HTML5/CSS/AML render engine bridge for AlienBrowser (dom=5 / SUB).
// Cold boot performs ZERO fetches of alien_browser_v16.wasm. Enforces SHA-256 pin, 0 Wasm imports,
// alien:// TabPolicy, and isolated <canvas> RGBA rendering (zero host DOM HTML sinks).

import { domEl, HEX64_RE, fetchVerifiedWasm, wasmAllocCopy, wasmReadResize } from './desktop_core.mjs';

const TE = new TextEncoder(), TD = new TextDecoder(), SCHEME_RE = /^([a-zA-Z][a-zA-Z0-9+.-]*):/;

export const V16_LAB_URL = 'alien://os/html5-lab';

export const V16_PRESETS = Object.freeze([
  {
    id: 'grid-dashboard', url: 'alien://os/html5-lab#grid-dashboard', label: 'Grid Dashboard', patchQuery: 'AlienOS Live Telemetry',
    aml: '(aml 1 (head (title "AlienOS Grid Dashboard") (caps none) (theme (style root (bg #0d1117) (fg #e6edf3) (pad 14px) (gap 10px)) (style card (bg #161b22) (fg #e6edf3) (pad 10px) (radius 6px) (border 1px #30363d)) (style ok (bg #13261d) (fg #7ee787) (pad 8px) (radius 6px) (border 1px #2ea043)))) (state (n i64 5)) (update (on (Refresh) (set n (+ n 1)))) (view (page :style root (h1 "AlienBrowser V16 Grid Dashboard") (p "Sandboxed Wasm32 layout + RGBA compositor (0 host imports)") (grid :cols 3 :gap 8px (box :style card (h3 "Domains") (p "10 AOSD1")) (box :style ok (h3 "TCB Strip") (p "40px OK")) (box :style card (h3 "Proofs") (p "0 sorry"))))))',
  },
  {
    id: 'css-cards', url: 'alien://os/html5-lab#css-cards', label: 'CSS Cards & Tokens', patchQuery: 'Theme Tokens Verified',
    aml: '(aml 1 (head (title "CSS Cards & Theme Tokens") (caps none) (theme (token surface #161b22) (token accent #58a6ff) (style root (bg #0d1117) (fg #f0f6fc) (pad 14px) (gap 8px)) (style hero (bg #162236) (fg #a5d6ff) (pad 12px) (radius 8px) (border 1px #388bfd)) (style pill (bg #1f1932) (fg #d2a8ff) (pad 8px) (radius 6px) (border 1px #8957e5)))) (view (page :style root (h1 "CSS Theme Tokens & Styled Cards") (box :style hero (h3 "Zero Host DOM Injection") (p "Every pixel rasterized inside isolated Wasm32 memory.")) (box :style pill (h3 "Strict TabPolicy") (p "alien:// offline pages only; zero external network fetches.")))))',
  },
  {
    id: 'dom-canvas-lab', url: 'alien://os/html5-lab#dom-canvas-lab', label: 'Interactive DOM Test', patchQuery: 'AMLP1 Live Patch OK',
    aml: '(aml 1 (head (title "Interactive DOM & AMLP1 Patch") (caps none) (theme (style root (bg #0e1116) (fg #e6edf3) (pad 14px) (gap 8px)) (style panel (bg #161b22) (fg #e6edf3) (pad 10px) (radius 6px) (border 1px #30363d)) (style btn (bg #238636) (fg #ffffff) (pad 8px) (radius 6px)))) (state (clicks i64 1)) (update (on (Inc) (set clicks (+ clicks 1)))) (view (page :style root (h1 "Interactive DOM + AMLP1 Patch") (box :style panel (p (bind-text (cat "Patch Epoch: " (int->str clicks)))) (btn :style btn :on-tap (Inc) "Apply AMLP1 Patch")))))',
  },
]);

export function validateV16LabUrl(rawUrl) {
  const s = String(rawUrl || '').trim();
  if (!s || s.length > 96 || /[\x00-\x20\x7f]/.test(s)) return { ok: false, code: 'ERR_POLICY', reason: 'TabPolicy: malformed V16 lab URL' };
  const m = SCHEME_RE.exec(s);
  if (!m) return { ok: false, code: 'ERR_POLICY', reason: 'TabPolicy: missing scheme (alien:// required)' };
  const scheme = m[1].toLowerCase();
  if (scheme !== 'alien') return { ok: false, code: 'ERR_POLICY', reason: `TabPolicy blocked ${scheme}: scheme (offline only)` };
  const norm = s.toLowerCase();
  if (norm === V16_LAB_URL) return { ok: true, url: V16_LAB_URL, presetId: V16_PRESETS[0].id };
  const found = V16_PRESETS.find((p) => p.url === norm);
  return found ? { ok: true, url: found.url, presetId: found.id } : { ok: false, code: 'ERR_POLICY', reason: `TabPolicy: unknown V16 page ${norm.slice(0, 32)}` };
}

export class AlienBrowserV16Bridge {
  constructor(opts = {}) {
    this.manifest = opts.manifest || null;
    this.fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn : globalThis.fetch;
    this.loaded = false; this.loading = false; this.fetchCount = 0; this.wasmBytesLen = 0; this.verifiedCid = '';
    this.activePresetId = V16_PRESETS[0].id; this.lastAudit = null; this.lastPatch = null; this.lastError = '';
    this.instance = null; this.e = null;
  }

  setManifest(manifest) { if (manifest && typeof manifest === 'object') this.manifest = manifest; }

  getState() {
    return {
      loaded: this.loaded, loading: this.loading, fetchCount: this.fetchCount, wasmBytesLen: this.wasmBytesLen,
      verifiedCid: this.verifiedCid, activePresetId: this.activePresetId, lastAudit: this.lastAudit, lastPatch: this.lastPatch, lastError: this.lastError,
    };
  }

  _allocStr(str) { const b = TE.encode(str); return { p: wasmAllocCopy(this.e, b), len: b.length, allocLen: b.length || 1 }; }
  _callJsonOut(fn, initCap = 8192) { return JSON.parse(TD.decode(wasmReadResize(this.e, fn, initCap, 6))); }

  async loadEngine(opts = {}) {
    if (this.loaded && this.instance) return { ok: true, cached: true, cid: this.verifiedCid, bytes: this.wasmBytesLen };
    if (this.loading) return { ok: false, code: 'ERR_BUSY', error: 'V16 engine load in progress' };
    this.loading = true; this.lastError = '';
    try {
      const spec = (opts.manifest || this.manifest)?.browser_v16;
      if (!spec || typeof spec !== 'object' || spec.file !== 'alien_browser_v16.wasm' || typeof spec.cid !== 'string' || !HEX64_RE.test(spec.cid)) {
        throw new Error('ERR_CORRUPT: desktop_manifest.json missing valid browser_v16 pin');
      }
      const fetchFn = typeof opts.fetchFn === 'function' ? opts.fetchFn : this.fetchFn;
      if (typeof fetchFn !== 'function') throw new Error('ERR_STATE: fetch is required to lazy-load alien_browser_v16.wasm');
      this.fetchCount++;
      const { bytes, cid, mod } = await fetchVerifiedWasm({
        url: './alien_browser_v16.wasm', expectedCid: spec.cid, fetchFn, label: 'alien_browser_v16.wasm', requireZeroImports: true,
      });
      const inst = await WebAssembly.instantiate(mod, {});
      if (typeof inst.exports.alien_lib_init === 'function') inst.exports.alien_lib_init();
      this.instance = inst; this.e = inst.exports; this.wasmBytesLen = bytes.length; this.verifiedCid = cid; this.loaded = true;
      return { ok: true, cached: false, cid, bytes: bytes.length };
    } catch (err) {
      this.lastError = String(err?.message || err);
      this.loaded = false; this.instance = null; this.e = null;
      return { ok: false, code: 'ERR_CORRUPT', error: this.lastError };
    } finally { this.loading = false; }
  }

  renderPreset(presetId, w = 480, h = 280, canvasEl = null) {
    if (!this.loaded || !this.e) return { ok: false, code: 'ERR_STATE', error: 'AlienBrowser V16 engine not loaded (click Load first)' };
    const preset = V16_PRESETS.find((p) => p.id === presetId) || V16_PRESETS[0], urlCheck = validateV16LabUrl(preset.url);
    if (!urlCheck.ok) return urlCheck;
    const cw = Math.max(160, Math.min(1280, Number.isFinite(w) ? Math.floor(w) : 480));
    const ch = Math.max(120, Math.min(720, Number.isFinite(h) ? Math.floor(h) : 280)), needBytes = cw * ch * 4;
    let src = null, q = null, outPtr = 0;
    try {
      src = this._allocStr(preset.aml); q = this._allocStr(preset.patchQuery);
      const audit = this._callJsonOut((op, cap) => this.e.slim_audit_aml_json(src.p, BigInt(src.len), op, BigInt(cap)));
      const patch = this._callJsonOut((op, cap) => this.e.slim_patch_and_a11y_json(src.p, BigInt(src.len), q.p, BigInt(q.len), op, BigInt(cap)));
      outPtr = this.e.alien_wasm_alloc(needBytes);
      if (outPtr <= 0) throw new Error('ERR_NOMEM: RGBA output buffer allocation failed');
      const written = Number(this.e.slim_render_rgba(src.p, BigInt(src.len), BigInt(cw), BigInt(ch), outPtr, BigInt(needBytes)));
      if (written !== needBytes) throw new Error(`ERR_RENDER: slim_render_rgba returned ${written} (expected ${needBytes})`);
      const rgba = new Uint8Array(this.e.memory.buffer, outPtr, needBytes).slice();
      if (typeof canvasEl?.getContext === 'function') {
        if (canvasEl.width !== cw) canvasEl.width = cw;
        if (canvasEl.height !== ch) canvasEl.height = ch;
        const ctx = canvasEl.getContext('2d');
        if (ctx) { const img = ctx.createImageData(cw, ch); img.data.set(rgba); ctx.putImageData(img, 0, 0); }
      }
      this.activePresetId = preset.id; this.lastAudit = audit; this.lastPatch = patch; this.lastError = '';
      return { ok: true, url: preset.url, presetId: preset.id, w: cw, h: ch, rgbaLen: rgba.length, rgba, audit, patch };
    } catch (err) {
      this.lastError = String(err?.message || err);
      return { ok: false, code: 'ERR_RENDER', error: this.lastError };
    } finally {
      if (outPtr > 0) this.e.alien_wasm_free(outPtr, needBytes);
      if (q?.p) this.e.alien_wasm_free(q.p, q.allocLen);
      if (src?.p) this.e.alien_wasm_free(src.p, src.allocLen);
    }
  }
}

export function mountBrowserV16Panel(containerEl, shim, bridge, opts = {}) {
  if (!containerEl || typeof document === 'undefined') return null;
  while (containerEl.firstChild) containerEl.removeChild(containerEl.firstChild);
  const doc = containerEl.ownerDocument || document, onClose = typeof opts.onClose === 'function' ? opts.onClose : null;
  const fenced = () => shim.locked || shim.halted || shim.framedRo;
  const trusted = (fn) => (ev) => { if (ev.isTrusted !== true) { shim.input.droppedUntrusted++; return; } fn(ev); };

  const statusEl = domEl(doc, 'div', { id: 'v16-engine-status', cls: 'lab-summary-banner', 'aria-live': 'polite', text: 'Cold state: 0 B fetched (alien_browser_v16.wasm is strictly opt-in).' });
  const canvas = domEl(doc, 'canvas', { id: 'v16-render-canvas', cls: 'v16-render-canvas', width: 480, height: 280, 'aria-label': 'AlienBrowser V16 Sandboxed RGBA Output' });
  const metaEl = domEl(doc, 'div', { id: 'v16-render-meta', cls: 'lab-scenario-detail', text: 'TabPolicy: alien:// offline only | Zero host DOM injection | Output painted to isolated <canvas>.' });

  const renderSelected = (presetId) => {
    const res = bridge.renderPreset(presetId, 480, 280, canvas);
    if (!res.ok) { statusEl.textContent = `V16 Render Error: ${res.error}`; statusEl.className = 'lab-summary-banner lab-summary-warn'; return res; }
    const a = res.audit || {}, p = res.patch || {};
    statusEl.textContent = `Rendered ${res.url} (${res.w}x${res.h} RGBA) | SHA-256:${bridge.verifiedCid.slice(0, 12)}`;
    statusEl.className = 'lab-summary-banner lab-summary-pass';
    metaEl.textContent = `Audit ok=${a.ok} | Risk Tier ${a.risk_tier ?? 0} | .amlb v2: ${a.amlb_v2_bytes ?? 0} B | AMLP1: ${p.amlp1_bytes ?? 0} B | A11y nodes: ${p.a11y_nodes ?? 0}`;
    return res;
  };

  const presetBar = domEl(doc, 'div', 'v16-preset-bar', ...V16_PRESETS.map((preset) => domEl(doc, 'button', {
    type: 'button', id: `btn-v16-preset-${preset.id}`, cls: 'lab-btn lab-btn-attack', text: preset.label, disabled: true,
    on: { click: trusted(() => { if (!fenced()) renderSelected(preset.id); }) },
  })));

  const loadBtn = domEl(doc, 'button', {
    id: 'btn-v16-load', type: 'button', cls: 'lab-btn lab-btn-primary', text: 'Load AlienBrowser V16 Wasm Engine',
    on: {
      click: trusted(async () => {
        if (fenced()) { statusEl.textContent = 'V16 Load Refused (fail-closed): desktop is locked, halted, or framed read-only.'; statusEl.className = 'lab-summary-banner lab-summary-warn'; return; }
        statusEl.textContent = 'Fetching & SHA-256 verifying alien_browser_v16.wasm...';
        const lr = await bridge.loadEngine({ manifest: shim.manifest });
        if (fenced()) return;
        if (!lr.ok) { statusEl.textContent = `V16 Load Failed (fail-closed): ${lr.error}`; statusEl.className = 'lab-summary-banner lab-summary-warn'; return; }
        loadBtn.textContent = `V16 Loaded (${(lr.bytes / 1024).toFixed(0)} KiB raw, 0 imports)`;
        for (const child of presetBar.children) child.disabled = false;
        renderSelected(bridge.activePresetId);
      }),
    },
  });

  const hdr = domEl(doc, 'div', 'lab-panel-header',
    domEl(doc, 'strong', { cls: 'lab-panel-title', text: 'AlienBrowser V16 Engine (alien://os/html5-lab)' }),
    domEl(doc, 'button', { type: 'button', cls: 'lab-close-btn', 'aria-label': 'Close AlienBrowser V16 Lab', text: 'Close',
      on: { click: trusted(() => { containerEl.hidden = true; if (onClose) onClose(); }) } }));
  for (const n of [hdr, statusEl, loadBtn, presetBar, canvas, metaEl]) containerEl.appendChild(n);
  return { renderSelected, canvas, statusEl, metaEl };
}
