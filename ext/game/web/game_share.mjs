// ext/game/web/game_share.mjs -- Single shared Pure-Alien Wasm32 web core loader, strict AGDL v1
// fallback validator, URL share codecs (?agmp=, ?replay=), AlienAudio, and FramePacer telemetry.

const WC_EXPORTS = [
  'alien_wasm_alloc', 'ag_wc_rb_slot', 'ag_wc_rb_target', 'ag_wc_fnv1a',
  'ag_wc_agdl_rec_bytes', 'ag_wc_validate_agdl', 'ag_wc_cue_freq', 'ag_wc_cue_dur',
  'ag_wc_cue_svfg', 'ag_wc_cue_svfk', 'ag_wc_cue_rel', 'ag_wc_cue_gain',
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
    return (bufPtr > 0 && bufPtr + bufCap <= memLen) ? { ex, bufPtr, bufCap } : null;
  })().catch(() => null);
  try { return await Promise.race([work, deadline]); }
  finally { if (tid) clearTimeout(tid); }
}

export const webCore = await loadWebCoreWith();

const AGDL_SIZES = new Uint8Array([0, 8, 28, 24, 28, 32, 0, 20, 28, 36, 20, 12, 20]);
const AGDL_MASKS = new Int16Array([-1, 0, 6174, 2062, 62, 126, 14, 12, 6174, 6206, 14, 2, 0]);

export function agdlRecBytes(hdr) {
  if (webCore) return webCore.ex.ag_wc_agdl_rec_bytes(hdr | 0);
  const op = hdr & 255;
  if (op === 6) { const b = (hdr >>> 16) & 65535; return b > 128 ? 0 : 24 + ((b + 3) & ~3); }
  return op < AGDL_SIZES.length ? AGDL_SIZES[op] : 0;
}

export function validateAgdlStrictBytes(bytes, dv) {
  if (!bytes || !dv) return false;
  const n = bytes.byteLength;
  if (n < 40 || n > 131072 || (n & 3) !== 0 || dv.byteLength < n) return false;
  if (webCore && n <= webCore.bufCap) {
    new Uint8Array(webCore.ex.memory.buffer, webCore.bufPtr, n).set(bytes);
    return webCore.ex.ag_wc_validate_agdl(webCore.bufPtr, n) === 1;
  }
  if (dv.getUint32(0, true) !== 0x4c444741 || dv.getUint16(4, true) !== 1 || dv.getUint16(6, true) !== 0) return false;
  const cc = dv.getUint32(8, true), total = dv.getUint32(12, true), vw = dv.getUint32(16, true), vh = dv.getUint32(20, true), alpha = dv.getUint32(24, true);
  if (cc > 4096 || total !== n || vw < 1 || vw > 8192 || vh < 1 || vh > 8192 || alpha > 65535) return false;
  let off = 40, stars = 0;
  for (let i = 0; i < cc; i++) {
    if (off + 4 > total) return false;
    const hdr = dv.getUint32(off, true), op = hdr & 255, rec = agdlRecBytes(hdr), mask = op < AGDL_MASKS.length ? AGDL_MASKS[op] : -1;
    if (rec <= 0 || mask < 0 || off + rec > total) return false;
    if (op === 7 && (stars += (hdr >>> 16) & 65535) > 2048) return false;
    for (let k = 1; k <= 6; k++) {
      if ((mask & (1 << k)) === 0) continue;
      const v = dv.getFloat32(off + (k << 2), true);
      if (!Number.isFinite(v) || ((mask & (1 << (k + 8))) !== 0 && v < 0)) return false;
    }
    off += rec;
  }
  return off === total;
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
  constructor(windowSize = 120) {
    this.cap = Math.max(16, Math.min(240, windowSize | 0));
    this.ring = new Float32Array(this.cap);
    this.len = 0; this.idx = 0; this.dropped = 0; this.lastTs = null;
  }
  tick(tsMs) {
    if (!Number.isFinite(tsMs)) return 0;
    if (this.lastTs === null) { this.lastTs = tsMs; return 0; }
    const raw = tsMs - this.lastTs;
    if (raw <= 0) return 0;
    const dt = Math.max(0.1, Math.min(250, raw));
    this.lastTs = tsMs; this.record(dt); return dt;
  }
  record(dtMs) {
    if (!Number.isFinite(dtMs) || dtMs <= 0) return;
    const c = Math.max(0.1, Math.min(10000, dtMs));
    this.ring[this.idx] = c; this.idx = (this.idx + 1) % this.cap;
    if (this.len < this.cap) this.len++;
    if (c > 22.0 && this.dropped < 0x7fffffff) this.dropped++;
  }
  stats() {
    if (this.len === 0) return { fps: 60, p50: 16.7, p95: 16.7, p99: 16.7, dropped: 0, samples: 0 };
    const s = Array.from(this.ring.subarray(0, this.len)).sort((a, b) => a - b);
    const q = (p) => s[Math.min(s.length - 1, Math.floor(p * (s.length - 1)))];
    const p50 = q(0.50), p95 = q(0.95), p99 = q(0.99);
    return { fps: p50 > 0 ? Math.min(120, Math.round(1000 / p50)) : 60, p50: +p50.toFixed(1), p95: +p95.toFixed(1), p99: +p99.toFixed(1), dropped: this.dropped, samples: this.len };
  }
  formatBadge() { const st = this.stats(); return `${st.fps} FPS | p95 ${st.p95.toFixed(1)}ms | p99 ${st.p99.toFixed(1)}ms`; }
}

const toB64Url = (bytes) => {
  let bin = ''; for (let i = 0; i < bytes.length; i++) bin += String.fromCharCode(bytes[i]);
  return btoa(bin).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
};
const fromB64Url = (str) => {
  if (typeof str !== 'string' || !str.length || str.length > 8192) return null;
  const p = str.replace(/-/g, '+').replace(/_/g, '/');
  try {
    const bin = atob(p + '='.repeat((4 - (p.length % 4)) % 4)), out = new Uint8Array(bin.length);
    for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
    return out;
  } catch (_) { return null; }
};
const checkedUrl = (base) => {
  const u = new URL(base, 'https://alienlang.github.io/alien/games/');
  if (u.protocol !== 'https:' && u.protocol !== 'http:') throw new Error('Unsupported URL scheme');
  return u;
};

export function encodeAgmpShareUrl(baseUrl, source) {
  const full = new TextEncoder().encode(String(source || '')), u = checkedUrl(baseUrl);
  u.searchParams.set('agmp', toB64Url(full.byteLength > 4096 ? full.subarray(0, 4096) : full));
  return u.toString();
}
export function decodeAgmpFromLocation(search) {
  try {
    const raw = new URLSearchParams(search || '').get('agmp'), b = raw ? fromB64Url(raw) : null;
    return b && b.byteLength > 0 && b.byteLength <= 4096 ? new TextDecoder().decode(b) : null;
  } catch (_) { return null; }
}
export function encodeReplayShareUrl(baseUrl, seed, compactInputs) {
  const list = Array.isArray(compactInputs) ? compactInputs : [], cap = Math.min(list.length, 300);
  const buf = new Uint8Array(8 + cap * 10), dv = new DataView(buf.buffer);
  dv.setUint32(0, seed >>> 0, true); dv.setUint32(4, cap >>> 0, true);
  for (let i = 0, o = 8; i < cap; i++, o += 10) {
    const r = list[i] || [], dt = Number.isFinite(r[4]) ? r[4] : 16667;
    dv.setUint16(o, (r[0] || 0) & 0xffff, true); dv.setUint16(o + 2, (r[1] || 0) & 0xffff, true);
    dv.setInt16(o + 4, Math.max(-32768, Math.min(32767, Math.round(r[2] || 0))), true);
    dv.setInt16(o + 6, Math.max(-32768, Math.min(32767, Math.round(r[3] || 0))), true);
    dv.setUint16(o + 8, Math.max(0, Math.min(65535, Math.round(dt / 10))), true);
  }
  const u = checkedUrl(baseUrl); u.searchParams.set('replay', toB64Url(buf)); return u.toString();
}
export function decodeReplayFromLocation(search) {
  try {
    const raw = new URLSearchParams(search || '').get('replay'), b = raw ? fromB64Url(raw) : null;
    if (!b || b.byteLength < 8) return null;
    const dv = new DataView(b.buffer, b.byteOffset, b.byteLength);
    const seed = (dv.getUint32(0, true) >>> 0) || 2049, n = dv.getUint32(4, true);
    if (n > 300 || b.byteLength !== 8 + n * 10) return null;
    const inputs = [];
    for (let i = 0, o = 8; i < n; i++, o += 10) {
      inputs.push({ keysDown: dv.getUint16(o, true), keysPressed: dv.getUint16(o + 2, true),
        ptrX: dv.getInt16(o + 4, true), ptrY: dv.getInt16(o + 6, true),
        dtUs: Math.max(1000, Math.min(50000, dv.getUint16(o + 8, true) * 10)) });
    }
    return { seed, inputs };
  } catch (_) { return null; }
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
