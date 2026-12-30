// ext/game/web/game_share.mjs -- Loader of the shared Pure-Alien Wasm32 web core, which every AlienGame needs, and
// thin browser shells over its AGDL v1 validator, share-link codecs (?agmp=, ?replay=) and frame pacer.

const WC_EXPORTS = [
  'alien_wasm_alloc', 'ag_wc_rb_slot', 'ag_wc_rb_target', 'ag_wc_fnv1a',
  'ag_wc_agdl_rec_bytes', 'ag_wc_validate_agdl', 'ag_wc_cue_freq', 'ag_wc_cue_dur',
  'ag_wc_cue_svfg', 'ag_wc_cue_svfk', 'ag_wc_cue_rel', 'ag_wc_cue_gain', 'ag_wc_canvas_next', 'ag_wc_agin', 'ag_wc_fp_stats', 'ag_wc_syn_tick',
  'ag_wc_fnv1a_more', 'ag_wc_next_sound', 'ag_wc_osc', 'ag_wc_pad', 'ag_wc_rbs_input', 'ag_wc_syn_plan_cue',
];

const WC_MAX_BYTES = 262144;
// Monotonic clock: wall-clock jumps (NTP, manual edits) must never extend or skip the load deadline.
const nowMs = () => (typeof performance !== 'undefined' && typeof performance.now === 'function') ? performance.now() : Date.now();

function stopReader(rd) {
  if (!rd) return;
  try { rd.cancel?.().catch?.(() => {}); } catch (_) {}
  try { rd.releaseLock?.(); } catch (_) {}
}

// Body of response r, or null when it is too long or its length is unknown. inTime() throws once the load is late.
async function readBoundedBytes(r, maxBytes, inTime, onReader) {
  const clStr = r.headers?.get?.('content-length')?.trim(), cl = /^\d+$/.test(clStr ?? '') ? parseInt(clStr, 10) : NaN;
  if (cl > maxBytes) return null;
  if (typeof r.body?.getReader !== 'function') return cl >= 64 ? new Uint8Array(inTime(await r.arrayBuffer())) : null;
  const rd = r.body.getReader(), out = new Uint8Array(maxBytes);
  let total = 0;
  onReader(rd);
  try {
    for (;;) {
      const { done, value } = inTime(await rd.read());
      if (done) break;
      if (!value?.byteLength) continue;
      if (total + value.byteLength > maxBytes) throw new RangeError('web core too long');
      out.set(value, total); total += value.byteLength;
    }
    rd.releaseLock?.();
  } catch (err) { stopReader(rd); throw err; } finally { onReader(null); }
  return out.slice(0, total);
}

export async function loadWebCoreWith({ fetchFn = null, timeoutMs = 2000, compileFn = WebAssembly.compile, instantiateFn = WebAssembly.instantiate, allowNodeFs = true } = {}) {
  const ac = typeof AbortController === 'function' ? new AbortController() : null;
  const deadlineAt = nowMs() + timeoutMs;
  let tid = 0, expired = false, activeReader = null;
  // Pass v on, or end the load when the deadline has passed.
  const inTime = (v) => { if (expired || nowMs() >= deadlineAt) throw new Error('web core load timed out'); return v; };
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
      const { readFileSync } = inTime(await import('node:fs'));
      for (const rel of ['./alien_games_web_core.wasm', '../../../build/games/alien_games_web_core.wasm']) {
        try { bytes = new Uint8Array(readFileSync(new URL(rel, import.meta.url))); break; } catch (_) {}
      }
    } else {
      const fn = fetchFn || (typeof fetch === 'function' ? fetch : null);
      const r = inTime(await fn?.(new URL('./alien_games_web_core.wasm', import.meta.url), ac ? { signal: ac.signal } : undefined));
      if (r?.ok) bytes = await readBoundedBytes(r, WC_MAX_BYTES, inTime, (rd) => { activeReader = rd; });
    }
    if (!inTime(bytes) || bytes.byteLength < 64 || bytes.byteLength > WC_MAX_BYTES) return null;
    const mod = await compileFn(bytes);
    if (WebAssembly.Module.imports(mod).length !== 0) return null;
    const kinds = new Map(WebAssembly.Module.exports(mod).map((e) => [e.name, e.kind]));
    if (kinds.get('memory') !== 'memory' || WC_EXPORTS.some((k) => kinds.get(k) !== 'function')) return null;
    const inst = inTime(await instantiateFn(inTime(mod), {})), ex = inst.exports || inst;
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

const WAVES = ['sine', 'square', 'sawtooth', 'triangle']; // as numbered by ag_wc_osc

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
    if (![pitch, gain, pan].every(Number.isFinite)) return;
    const { ex, bufPtr } = core(), id = /^[1-6]$/.test(sfxId) ? Number(sfxId) : 0; // a Wasm i32 would turn 1.5 or true into 1
    const wave = ex.ag_wc_osc(bufPtr, id, pitch, gain, pan);
    const [f0, f1, dur, vol, side] = new Float64Array(ex.memory.buffer, bufPtr, 5);
    const now = this.ctx.currentTime, osc = this.ctx.createOscillator(), amp = this.ctx.createGain();
    osc.type = WAVES[wave];
    osc.frequency.setValueAtTime(f0, now); osc.frequency.exponentialRampToValueAtTime(f1, now + dur);
    amp.gain.setValueAtTime(vol, now); amp.gain.exponentialRampToValueAtTime(0.0008, now + dur);
    if (typeof this.ctx.createStereoPanner === 'function') {
      const pn = this.ctx.createStereoPanner();
      pn.pan.setValueAtTime(side, now);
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
    const pads = navigator?.getGamepads?.(), { ex } = core();
    let mask = 0;
    for (let i = 0; i < Math.min(pads?.length | 0, 16); i++) {
      const p = pads[i]; if (!p?.connected) continue;
      let held = 0;
      for (let k = 0; k < 16; k++) if (p.buttons?.[k]?.pressed) held |= 1 << k;
      mask |= ex.ag_wc_pad(p.axes?.[0] || 0, p.axes?.[1] || 0, held);
    }
    return mask;
  } catch (_) { return 0; }
}
export function prefersReducedMotion() {
  try { return !!window?.matchMedia?.('(prefers-reduced-motion: reduce)')?.matches; } catch (_) { return false; }
}
