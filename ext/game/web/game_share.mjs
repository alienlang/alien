// ext/game/web/game_share.mjs -- Loader of the shared Pure-Alien Wasm32 web core, which every AlienGame needs, and
// thin browser shells over its AGDL v1 validator, share-link codecs (?agmp=, ?replay=) and frame pacer.

const WC_EXPORTS = [
  'alien_wasm_alloc', 'ag_wc_rb_slot', 'ag_wc_rb_target', 'ag_wc_fnv1a',
  'ag_wc_agdl_rec_bytes', 'ag_wc_validate_agdl', 'ag_wc_cue_freq', 'ag_wc_cue_dur',
  'ag_wc_cue_svfg', 'ag_wc_cue_svfk', 'ag_wc_cue_rel', 'ag_wc_cue_gain', 'ag_wc_canvas_next', 'ag_wc_agin', 'ag_wc_fp_stats', 'ag_wc_syn_tick',
];

const WC_MAX_BYTES = 262144;
// Monotonic clock: wall-clock jumps (NTP, manual edits) must never extend or skip the load deadline.
const nowMs = () => (typeof performance !== 'undefined' && typeof performance.now === 'function') ? performance.now() : Date.now();

function stopReader(rd) {
  if (!rd) return;
  try { rd.cancel?.().catch?.(() => {}); } catch (_) {}
  try { rd.releaseLock?.(); } catch (_) {}
}

async function readBoundedBytes(r, maxBytes, pastDeadline = () => false, onReader = () => {}) {
  const clStr = r.headers?.get?.('content-length')?.trim();
  const cl = (clStr && /^\d+$/.test(clStr)) ? parseInt(clStr, 10) : NaN;
  if (Number.isFinite(cl) && cl > maxBytes) return null;
  if (r.body && typeof r.body.getReader === 'function') {
    const rd = r.body.getReader(), chunks = [];
    let total = 0;
    onReader(rd);
    try {
      for (;;) {
        if (pastDeadline()) { stopReader(rd); return null; }
        const { done, value } = await rd.read();
        if (pastDeadline()) { stopReader(rd); return null; }
        if (done) break;
        if (!value || !value.byteLength) continue;
        total += value.byteLength;
        if (total > maxBytes) { stopReader(rd); return null; }
        chunks.push(value);
      }
    } finally { onReader(null); try { rd.releaseLock?.(); } catch (_) {} }
    const out = new Uint8Array(total);
    let off = 0;
    for (const c of chunks) { out.set(c, off); off += c.byteLength; }
    return out;
  }
  if (!Number.isFinite(cl) || cl < 64 || cl > maxBytes || pastDeadline()) return null;
  const ab = await r.arrayBuffer();
  return (!pastDeadline() && ab.byteLength <= maxBytes) ? new Uint8Array(ab) : null;
}

export async function loadWebCoreWith({ fetchFn = null, timeoutMs = 2000, compileFn = WebAssembly.compile, instantiateFn = WebAssembly.instantiate, allowNodeFs = true } = {}) {
  const ac = typeof AbortController === 'function' ? new AbortController() : null;
  const deadlineAt = nowMs() + timeoutMs;
  let tid = 0, expired = false, activeReader = null;
  const pastDeadline = () => expired || nowMs() >= deadlineAt;
  // On expiry, cancel and release the active body reader immediately without waiting for read() or cancel().
  const deadline = new Promise((resolve) => {
    tid = setTimeout(() => {
      expired = true; ac?.abort();
      const rd = activeReader; activeReader = null; stopReader(rd);
      resolve(null);
    }, timeoutMs);
  });
  const work = (async () => {
    let bytes = null;
    if (allowNodeFs && !fetchFn && typeof process !== 'undefined' && process.versions?.node) {
      if (process.env.ALIEN_DISABLE_WEB_CORE === '1') return null;
      const { readFileSync } = await import('node:fs');
      if (pastDeadline()) return null;
      for (const rel of ['./alien_games_web_core.wasm', '../../../build/games/alien_games_web_core.wasm']) {
        try { bytes = new Uint8Array(readFileSync(new URL(rel, import.meta.url))); break; } catch (_) {}
      }
    } else {
      const fn = fetchFn || (typeof fetch === 'function' ? fetch : null);
      if (fn) {
        const r = await fn(new URL('./alien_games_web_core.wasm', import.meta.url), ac ? { signal: ac.signal } : undefined);
        if (pastDeadline()) return null;
        if (r && r.ok) bytes = await readBoundedBytes(r, WC_MAX_BYTES, pastDeadline, (rd) => { activeReader = rd; });
        if (pastDeadline()) return null;
      }
    }
    if (pastDeadline() || !bytes || bytes.byteLength < 64 || bytes.byteLength > WC_MAX_BYTES) return null;
    const mod = await compileFn(bytes);
    if (pastDeadline()) return null;
    if (WebAssembly.Module.imports(mod).length !== 0) return null;
    const expMap = new Map(WebAssembly.Module.exports(mod).map((e) => [e.name, e.kind]));
    if (expMap.get('memory') !== 'memory') return null;
    for (const k of WC_EXPORTS) if (expMap.get(k) !== 'function') return null;
    if (pastDeadline()) return null;
    const inst = await instantiateFn(mod, {});
    if (pastDeadline()) return null;
    const ex = inst.exports || inst;
    if (!(ex.memory instanceof WebAssembly.Memory)) return null;
    if (typeof ex.alien_lib_init === 'function') ex.alien_lib_init();
    const bufCap = WC_MAX_BYTES, bufPtr = ex.alien_wasm_alloc(bufCap) >>> 0;
    const memLen = ex.memory.buffer.byteLength;
    return (bufPtr > 0 && !(bufPtr & 7) && bufPtr + bufCap <= memLen) ? { ex, bufPtr, bufCap, mod } : null;
  })().catch(() => null);
  try { return await Promise.race([work, deadline]); }
  finally { if (tid) clearTimeout(tid); }
}

// No kernel has a JS twin: give a slow first load a longer second try before failing closed.
export const webCore = (await loadWebCoreWith()) ?? (await loadWebCoreWith({ timeoutMs: 15000 }));
const OUT = 65536; // output offset of the share-link codecs in the staging buffer
const TE = new TextEncoder(), TD = new TextDecoder();

function core() {
  if (!webCore) throw new Error('AlienGames requires a current alien_games_web_core.wasm');
  return webCore;
}
function stage(bytes) {
  const { ex, bufPtr } = core();
  new Uint8Array(ex.memory.buffer, bufPtr, bytes.byteLength).set(bytes);
  return webCore;
}

export function agdlRecBytes(hdr) { return core().ex.ag_wc_agdl_rec_bytes(hdr | 0); }

const asBytes = (b) => (ArrayBuffer.isView(b) ? new Uint8Array(b.buffer, b.byteOffset, b.byteLength) : b instanceof ArrayBuffer ? new Uint8Array(b) : null);
export function validateAgdlStrictBytes(input) {
  const bytes = asBytes(input), n = bytes?.byteLength;
  if (!(n >= 40 && n <= 131072)) return false;
  const { ex, bufPtr } = stage(bytes);
  return ex.ag_wc_validate_agdl(bufPtr, n) === 1;
}

export function rgbaCss(u) {
  return `rgba(${(u >>> 24) & 255},${(u >>> 16) & 255},${(u >>> 8) & 255},${((u & 255) / 255).toFixed(3)})`;
}

const SFX_OSC = {
  1: ['sine', 520, 880, 0.07], 2: ['square', 260, 180, 0.05], 3: ['sawtooth', 240, 640, 0.14],
  4: ['sine', 440, 1046, 0.16], 5: ['triangle', 392, 1175, 0.28], 6: ['sawtooth', 220, 72, 0.26],
};

export class AlienAudio {
  constructor() { this.ctx = null; this.muted = false; }
  unlock() {
    const AC = globalThis.AudioContext || globalThis.webkitAudioContext;
    if (this.muted || !AC) return;
    if (!this.ctx) this.ctx = new AC();
    if (this.ctx.state === 'suspended') this.ctx.resume().catch(() => {});
  }
  trigger(sfxId, pitch = 1, gain = 0.5, pan = 0) {
    if (this.muted || !this.ctx || this.ctx.state !== 'running') return;
    if (!Number.isFinite(pitch) || !Number.isFinite(gain) || !Number.isFinite(pan)) return;
    const now = this.ctx.currentTime, osc = this.ctx.createOscillator(), amp = this.ctx.createGain();
    const g = Math.min(0.35, Math.max(0.01, gain * 0.25)), p = Math.min(3, Math.max(0.25, pitch));
    const [type, b0, b1, dur] = SFX_OSC[sfxId] || ['triangle', 330, 220, 0.08];
    osc.type = type;
    osc.frequency.setValueAtTime(b0 * p, now);
    osc.frequency.exponentialRampToValueAtTime(Math.max(40, b1 * p), now + dur);
    amp.gain.setValueAtTime(g, now);
    amp.gain.exponentialRampToValueAtTime(0.0008, now + dur);
    if (typeof this.ctx.createStereoPanner === 'function') {
      const pn = this.ctx.createStereoPanner();
      pn.pan.setValueAtTime(Math.max(-1, Math.min(1, pan)), now);
      osc.connect(amp).connect(pn).connect(this.ctx.destination);
    } else osc.connect(amp).connect(this.ctx.destination);
    osc.start(now); osc.stop(now + dur + 0.01);
  }
}

export class FramePacer {
  constructor(windowSize = 120) { this.st = new Float64Array(250); this._run('ag_wc_fp_init', windowSize); }
  // Stage the 2000 state bytes for one kernel call, so a pacer never owns core memory.
  _run(name, ...args) {
    const { ex, bufPtr } = core(), st = new Float64Array(ex.memory.buffer, bufPtr, 250);
    st.set(this.st);
    const rc = ex[name](bufPtr, ...args);
    this.st.set(st); return rc;
  }
  tick(tsMs) { return Number.isFinite(tsMs) ? this._run('ag_wc_fp_tick', tsMs) : 0; }
  record(dtMs) { if (Number.isFinite(dtMs)) this._run('ag_wc_fp_record', dtMs); }
  stats() {
    this._run('ag_wc_fp_stats');
    const [fps, p50, p95, p99, dropped, samples] = this.st.subarray(244);
    return { fps, p50, p95, p99, dropped, samples };
  }
  formatBadge() { const st = this.stats(); return `${st.fps} FPS | p95 ${st.p95.toFixed(1)}ms | p99 ${st.p99.toFixed(1)}ms`; }
}

// Set query parameter key of base to the n characters of base64url text the core left at OUT.
function shareUrl(base, key, n) {
  const u = new URL(base, 'https://alienlang.github.io/alien/games/');
  if (u.protocol !== 'https:' && u.protocol !== 'http:') throw new Error('Unsupported URL scheme');
  u.searchParams.set(key, TD.decode(new Uint8Array(webCore.ex.memory.buffer, webCore.bufPtr + OUT, n)));
  return u.toString();
}
// Run a share-link decoder on query parameter key and return its count, or -1.
function decodeParam(search, key, fn) {
  const raw = new URLSearchParams(search || '').get(key);
  if (!raw || raw.length > 8192) return -1;
  const text = TE.encode(raw), { ex, bufPtr } = stage(text);
  return ex[fn](bufPtr, text.byteLength);
}

export function encodeAgmpShareUrl(baseUrl, source) {
  const src = TE.encode(String(source || '')).subarray(0, 4096), { ex, bufPtr } = stage(src);
  return shareUrl(baseUrl, 'agmp', ex.ag_wc_b64_encode(bufPtr, src.byteLength));
}
export function decodeAgmpFromLocation(search) {
  const n = decodeParam(search, 'agmp', 'ag_wc_b64_decode');
  return n > 0 && n <= 4096 ? TD.decode(new Uint8Array(webCore.ex.memory.buffer, webCore.bufPtr + OUT, n)) : null;
}
export function encodeReplayShareUrl(baseUrl, seed, compactInputs) {
  const { ex, bufPtr } = core(), rows = Array.isArray(compactInputs) ? compactInputs.slice(0, 300) : [];
  for (let i = 0; i < rows.length; i++) { // forEach would skip holes and keep the bytes staged before
    const r = rows[i];
    ex.ag_wc_replay_row(bufPtr, i, r?.[0], r?.[1], r?.[2] || 0, r?.[3] || 0, Number.isFinite(r?.[4]) ? r[4] : 16667);
  }
  return shareUrl(baseUrl, 'replay', ex.ag_wc_replay_encode(bufPtr, seed, rows.length));
}
export function decodeReplayFromLocation(search) {
  const n = decodeParam(search, 'replay', 'ag_wc_replay_decode'), inputs = [];
  if (n < 0) return null;
  const w = new Int32Array(webCore.ex.memory.buffer, webCore.bufPtr, 2 + n * 5);
  for (let i = 2; i < w.length; i += 5) inputs.push({ keysDown: w[i], keysPressed: w[i + 1], ptrX: w[i + 2], ptrY: w[i + 3], dtUs: w[i + 4] });
  return { seed: w[0] >>> 0, inputs };
}
export function pollGamepadMask() {
  try {
    const pads = navigator?.getGamepads?.(); if (!pads) return 0;
    let mask = 0;
    for (let i = 0; i < Math.min(pads.length | 0, 16); i++) {
      const p = pads[i]; if (!p?.connected) continue;
      const ax0 = p.axes?.[0] || 0, ax1 = p.axes?.[1] || 0, b = p.buttons || [];
      if (ax1 < -0.35 || b[12]?.pressed) mask |= 1;
      if (ax1 > 0.35 || b[13]?.pressed) mask |= 2;
      if (ax0 < -0.35 || b[14]?.pressed) mask |= 4;
      if (ax0 > 0.35 || b[15]?.pressed) mask |= 8;
      if (b[0]?.pressed || b[1]?.pressed || b[2]?.pressed || b[7]?.pressed) mask |= 16;
    }
    return mask;
  } catch (_) { return 0; }
}
export function prefersReducedMotion() {
  try { return !!window?.matchMedia?.('(prefers-reduced-motion: reduce)')?.matches; } catch (_) { return false; }
}
