// am_web_dev_client.mjs: DEV-ONLY `alien-dev-v1` hot-reload WebSocket client
// (§7.2). Never shipped in static GitHub Pages builds. Supports legacy
// `[rev:u32 LE][ambc bytes]`, JSON `diag_err`, and `AMDV` v1 binary frames
// from the same-origin dev server, and, when given the push hub's session key
// (`amdvKey`), only authenticated AMDV v2 frames (HELLO/AUTH handshake, one
// HMAC-SHA256 tag per frame), so a process that takes over the port after the
// real server stops cannot inject code or gesture replays.
// It also owns the Dev Wasm API (live reload, AMDP deltas, AmDevTape gesture
// replay) and installs it on the AlienWebHost instance it connects, so the
// size-budgeted release host module carries none of it.

const LOOPBACK = /^(localhost|127\.0\.0\.1|\[::1\])$/;
const AMDV_MAGIC = 0x56444D41;
const AMDV_HDR_BYTES = 17;
const AMDV_MAX_PAYLOAD = 4 * 1024 * 1024;
const AMDV_KIND_FULL_AMBC = 1;
const AMDV_KIND_DELTA_AMDP = 2;
const AMDV_KIND_DIAG_ERR = 3;
const AMDV_KIND_REPLAY_AMBC = 4;
const AMDV_KIND_PING = 5;
const AMDV_KIND_HELLO = 6;
const AMDV_KIND_AUTH = 7;
const AMDV_TAG_BYTES = 32;
const AMDV_HELLO_BYTES = 44;
const AMDV_AUTH_BYTES = 72;
// Keyed mode: a peer must prove the key (tag its first frame) this long after the socket opens. The hub
// itself drops a client that has not authenticated within 2 s or caught up within 3 s.
const AMDV_HANDSHAKE_MS = 5000;
// ext/touch/core/am_runtime.h AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE.
export const RELOAD_FLAG_DIFF = 1;
export const RELOAD_FLAG_AUTO_MIGRATE = 2;
const LIVE_FLAGS = RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE;
const HUD_ATTR = "data-alien-dev-hud";
const HUD_SEL = '[data-alien-dev-hud="1"]';

const K256 = Uint32Array.of(
  0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
  0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
  0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
  0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
  0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
  0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
  0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
  0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2);
const rotr = (x, n) => (x >>> n) | (x << (32 - n));

// Synchronous SHA-256 (FIPS 180-4). An AMDV v2 tag is checked before its frame is used, and
// WebCrypto's async digest would let a later frame overtake an earlier one.
export function sha256(data) {
  const n = data.length, total = ((n + 72) >> 6) << 6, m = new Uint8Array(total), dv = new DataView(m.buffer);
  m.set(data); m[n] = 0x80;
  dv.setUint32(total - 8, Math.floor(n / 0x20000000)); dv.setUint32(total - 4, (n * 8) >>> 0);
  const h = Uint32Array.of(0x6a09e667, 0xbb67ae85, 0x3c6ef372, 0xa54ff53a, 0x510e527f, 0x9b05688c, 0x1f83d9ab, 0x5be0cd19);
  const w = new Uint32Array(64);
  for (let o = 0; o < total; o += 64) {
    for (let i = 0; i < 16; i++) w[i] = dv.getUint32(o + i * 4);
    for (let i = 16; i < 64; i++) {
      const x = w[i - 15], y = w[i - 2];
      w[i] = w[i - 16] + (rotr(x, 7) ^ rotr(x, 18) ^ (x >>> 3)) + w[i - 7] + (rotr(y, 17) ^ rotr(y, 19) ^ (y >>> 10));
    }
    let [a, b, c, d, e, f, g, k] = h;
    for (let i = 0; i < 64; i++) {
      const t1 = (k + (rotr(e, 6) ^ rotr(e, 11) ^ rotr(e, 25)) + ((e & f) ^ (~e & g)) + K256[i] + w[i]) | 0;
      const t2 = ((rotr(a, 2) ^ rotr(a, 13) ^ rotr(a, 22)) + ((a & b) ^ (a & c) ^ (b & c))) | 0;
      k = g; g = f; f = e; e = (d + t1) | 0; d = c; c = b; b = a; a = (t1 + t2) | 0;
    }
    h[0] += a; h[1] += b; h[2] += c; h[3] += d; h[4] += e; h[5] += f; h[6] += g; h[7] += k;
  }
  const out = new Uint8Array(32), ov = new DataView(out.buffer);
  for (let i = 0; i < 8; i++) ov.setUint32(i * 4, h[i]);
  return out;
}

// HMAC-SHA256 (RFC 2104).
export function hmacSha256(key, msg) {
  const k = key.length > 64 ? sha256(key) : key;
  const inner = new Uint8Array(64 + msg.length), outer = new Uint8Array(96);
  inner.set(k); outer.set(k);
  for (let i = 0; i < 64; i++) { inner[i] ^= 0x36; outer[i] ^= 0x5c; }
  inner.set(msg, 64);
  outer.set(sha256(inner), 64);
  return sha256(outer);
}

const le64 = (v) => { const b = new Uint8Array(8); new DataView(b.buffer).setBigUint64(0, BigInt(v), true); return b; };
const join = (...parts) => {
  const out = new Uint8Array(parts.reduce((n, p) => n + p.length, 0));
  let o = 0;
  for (const p of parts) { out.set(p, o); o += p.length; }
  return out;
};
const ascii = (t) => Uint8Array.from(t, (ch) => ch.charCodeAt(0));
// Constant-time equality, so a tag check leaks no matching prefix.
const tagEq = (a, b) => { let d = a.length ^ b.length; for (let i = 0; i < a.length && i < b.length; i++) d |= a[i] ^ b[i]; return d === 0; };

// AMDV v2 (examples/touch/touch_dev_posix.c push-hub): the AUTH proof, the per-connection frame key
// and the tag after each frame, all HMAC-SHA256 under the hub's 32-byte session key.
export const amdvAuthMac = (key, nonceH, nonceC, sid, resume) => hmacSha256(key, join(ascii("AMDV2 auth"), nonceH, nonceC, sid, le64(resume)));
export const amdvConnKey = (key, nonceH, nonceC) => hmacSha256(key, join(ascii("AMDV2 conn"), nonceH, nonceC));
export const amdvFrameTag = (kc, ctr, hdr, payload) => hmacSha256(kc, join(le64(ctr), hdr, sha256(payload)));

// 64 hex digits -> the 32-byte session key, else null.
export function parseAmdvKey(hex) {
  if (typeof hex !== "string" || !/^[0-9a-fA-F]{64}$/.test(hex)) return null;
  return Uint8Array.from({ length: 32 }, (_, i) => parseInt(hex.slice(2 * i, 2 * i + 2), 16));
}

// Renders or updates a non-destructive diagnostic banner without clearing mounted UI.
export function showDevErrorHud(win, msg) {
  const doc = win?.document;
  if (!doc?.body || typeof doc.createElement !== "function") return null;
  let el = typeof doc.querySelector === "function" ? doc.querySelector(HUD_SEL) : null;
  if (!el) {
    el = doc.createElement("div");
    el.setAttribute?.(HUD_ATTR, "1");
    el.setAttribute?.("role", "status");
    if (el.style) {
      Object.assign(el.style, {
        position: "fixed", top: "10px", left: "12px", right: "12px", zIndex: "2147483647",
        padding: "10px 14px", borderRadius: "10px", background: "rgba(136,20,28,0.92)",
        color: "#ffffff", border: "1px solid rgba(255,138,128,0.85)",
        font: "13px/1.35 ui-monospace,SFMono-Regular,Menlo,monospace",
        boxShadow: "0 6px 20px rgba(0,0,0,0.35)", pointerEvents: "none",
        whiteSpace: "pre-wrap", wordBreak: "break-word",
      });
    }
    doc.body.appendChild(el);
  }
  el.textContent = "AlienTouch Error: " + String(msg ?? "");
  return el;
}

// Removes the non-destructive diagnostic banner if present.
export function clearDevErrorHud(win, el = null) {
  const removeNode = (node) => {
    if (!node) return;
    if (typeof node.remove === "function") node.remove();
    else node.parentNode?.removeChild?.(node);
  };
  removeNode(el);
  const doc = win?.document;
  if (typeof doc?.querySelector === "function") removeNode(doc.querySelector(HUD_SEL));
}

// Stages `bc` in the BC buffer and runs one Dev-only reload export through the host's full
// 4-phase transaction. `wrap` runs around the export call alone, so a caller can read the out record
// the export wrote before a measure round, commit or queued turn reuses it. Returns the core status,
// -1 when unavailable, or AM_ERR_BUSY (-21) mid-turn.
function devTurn(host, name, bc, args, wrap = (call) => call()) {
  if (typeof host.x?.[name] !== "function" || host.state !== "READY") return -1;
  if (host.busy) return -21;
  const rc = host.guard(() => {
    host.busy = true;
    try {
      if (!host.write(0, bc)) return -1;
      const r = host.pump(wrap(() => host.call(name, bc.length, ...args)));
      if (r === 2) host.transact(null);
      return r;
    } finally { host.busy = false; }
  });
  host.drain();
  return rc;
}

// Full-reset reload through am_wasm_hot_reload.
export function hotReload(host, bc) {
  return devTurn(host, "am_wasm_hot_reload", bc, [0]);
}

// Differential, State-preserving reload through am_wasm_hot_reload_live (AM_RELOAD_FLAG_*).
export function hotReloadLive(host, bc, flags = LIVE_FLAGS) {
  return devTurn(host, "am_wasm_hot_reload_live", bc, [0, flags]);
}

// Replays the recorded gesture tape through `bc`'s update(). On a trap the core rolls back and
// host.devReplayFailedTurn names the failing recorded turn. It is -1 when the replay succeeded or no
// recorded turn ran: the export is missing, the host is not READY or is busy, the BC buffer cannot
// stage `bc`, or the core refused the call, which leaves its out record as the previous call wrote it.
// The core writes meta1 = failed turn + 1 only for a failed replay, and the measure round, commit and
// queued turns that follow in the same call rewrite it, so the slot is cleared right before the export
// and read right after it.
export function hotReloadReplayTape(host, bc, flags = LIVE_FLAGS) {
  const out = () => (host.mem && host.outPtr !== undefined ? new DataView(host.mem.buffer, host.outPtr, 32) : null);
  let failed = -1;
  const rc = devTurn(host, "am_wasm_tape_replay_reload", bc, [flags], (call) => {
    out()?.setUint32(28, 0, true);
    const r = call();
    if (r < 0) failed = (out()?.getUint32(28, true) ?? 0) - 1;
    return r;
  });
  host.devReplayFailedTurn = failed;
  return rc;
}

// Calls one argument-free tape export outside any turn.
function tapeCall(host, name) {
  if (typeof host.x?.[name] !== "function" || host.state !== "READY") return -1;
  if (host.busy) return -21;
  return host.guard(() => host.call(name));
}

// Checkpoints the committed State and records each committed gesture turn (up to 64).
export function startGestureTape(host) { return tapeCall(host, "am_wasm_tape_start"); }

// Stops recording; the tape stays replayable.
export function stopGestureTape(host) { return tapeCall(host, "am_wasm_tape_stop"); }

// Number of recorded gesture turns (0 when unavailable or mid-turn).
export function gestureTapeCount(host) {
  const n = tapeCall(host, "am_wasm_tape_count");
  return n < 0 ? 0 : n >>> 0;
}

// Rebuilds the full target AMBC from `base` + an AMDP v1 delta (verified against both
// SHA-256 digests by the core). Returns the new AMBC bytes or null.
export function applyDeltaAmdp(host, base, amdp) {
  if (typeof host.x?.am_wasm_apply_delta !== "function" || host.state !== "READY" || host.busy) return null;
  const r = host.guard(() => {
    const both = new Uint8Array(base.length + amdp.length);
    both.set(base);
    both.set(amdp, base.length);
    if (!host.write(1, both) || host.call("am_wasm_apply_delta", base.length, amdp.length) !== 0) return null;
    return host.span(host.out());
  });
  return r instanceof Uint8Array ? r : null;
}

// AMDV_KIND_REPLAY_AMBC: replay the gesture tape when it holds turns, else a live reload
// (or a full reload on cores without am_wasm_hot_reload_live), which replays nothing.
export function dispatchReplay(host, bc, flags = LIVE_FLAGS) {
  if (gestureTapeCount(host) > 0) return hotReloadReplayTape(host, bc, flags);
  host.devReplayFailedTurn = -1;
  return typeof host.x?.am_wasm_hot_reload_live === "function" ? hotReloadLive(host, bc, flags) : hotReload(host, bc);
}

const DEV_API = { startGestureTape, stopGestureTape, gestureTapeCount, hotReloadReplayTape, hotReloadLive, applyDeltaAmdp };

// Exposes the Dev API as host methods (host.startGestureTape(), host.hotReloadLive(bc), ...).
export function installDevApi(host) {
  for (const [k, f] of Object.entries(DEV_API)) host[k] = (...a) => f(host, ...a);
  return host;
}

/**
 * Connects to the loopback dev server when every gate holds: loopback hostname,
 * `?dev=1`, a `<script id="aw-dev-cfg" type="application/json">` with a same-origin
 * relative `path`, and a Dev Wasm instance exporting am_wasm_hot_reload.
 * `bc` (optional) is the AMBC the host booted, the base for the first AMDV
 * DELTA_AMDP frame. `amdvKey` (or `cfg.amdvKey`, 64 hex digits) is the push hub's
 * session key: with it the client answers the hub's HELLO, verifies the tag of
 * every frame, closes the socket on a bad one or when no frame verifies within
 * 5 s, and ignores every unauthenticated message (a HELLO changes no resume
 * state); a malformed key returns null. Installs the Dev API on `host` (see
 * installDevApi). Returns a controller or null when any gate fails.
 */
export function connectDevClient({ host, win = globalThis.window, WS = win?.WebSocket, cfg, bc, amdvKey } = {}) {
  const loc = win?.location;
  if (!loc || !LOOPBACK.test(loc.hostname) || new URLSearchParams(loc.search).get("dev") !== "1") return null;
  if (cfg === undefined) {
    try { cfg = JSON.parse(win.document.getElementById("aw-dev-cfg")?.textContent || "null"); } catch { cfg = null; }
  }
  const path = cfg?.path ?? "/__alien_dev/ws";
  if (!cfg || typeof path !== "string" || !path.startsWith("/") || path.startsWith("//")) return null;
  if (typeof host?.x?.am_wasm_hot_reload !== "function" || typeof WS !== "function") return null;
  const keyHex = amdvKey ?? cfg.amdvKey;
  const key = keyHex === undefined ? null : parseAmdvKey(keyHex);
  const rng = win?.crypto ?? globalThis.crypto;
  if (keyHex !== undefined && (!key || typeof rng?.getRandomValues !== "function")) return null;
  installDevApi(host);
  const url = (loc.protocol === "https:" ? "wss://" : "ws://") + loc.host + path;
  const st = { socketId: 0, sessionId: null, highestSeenRev: 0, lastAppliedRev: 0, highestSeenAmdvSeq: 0n, lastAppliedAmdvSeq: 0n, pending: null, queue: [], closed: false, applied: [], diagError: null, lastBc: bc ? new Uint8Array(bc) : null, amdvSid: null, conn: null, dropped: 0 };
  let ws = null, retry = 250, hudEl = null;

  const showHud = (msg) => {
    st.diagError = String(msg ?? "");
    const next = showDevErrorHud(win, st.diagError);
    if (next) hudEl = next;
  };
  const clearHud = () => {
    st.diagError = null;
    clearDevErrorHud(win, hudEl);
    hudEl = null;
  };

  // Legacy rev frames keep one latest-wins slot. AMDV frames run in arrival order: a full image
  // (FULL_AMBC / REPLAY_AMBC) supersedes what is queued before it, but deltas never coalesce, since each
  // patches the image its predecessor produced, and a DIAG_ERR waits its turn so the HUD shows the newest event.
  const enqueue = (c) => {
    if (c.kind === AMDV_KIND_FULL_AMBC || c.kind === AMDV_KIND_REPLAY_AMBC) st.queue.length = 0;
    st.queue.push(c);
    apply();
  };
  const apply = () => {
    const c = st.queue[0] ?? st.pending;
    if (!c || st.closed) return;
    const done = () => { if (st.queue[0] === c) st.queue.shift(); else st.pending = null; };
    if (c.sessionId !== st.sessionId) { done(); apply(); return; }
    if (c.amdv && c.kind === AMDV_KIND_DIAG_ERR) { done(); showHud(c.msg); host.onDevError?.({ type: "diag_err", seq: c.seqOut, msg: c.msg }); apply(); return; }
    if (host.busy) { win.setTimeout(apply, 0); return; }
    if (c.amdv) {
      if (c.seq <= st.lastAppliedAmdvSeq) { done(); apply(); return; }
    } else if (c.rev !== st.highestSeenRev || c.rev <= st.lastAppliedRev) { st.pending = null; return; }
    if (c.amdp) {
      c.bc = st.lastBc && applyDeltaAmdp(host, st.lastBc, c.amdp);
      if (!c.bc) { done(); showHud(`delta ${c.amdv ? c.seq : c.rev} does not apply to the running AMBC`); apply(); return; }
      delete c.amdp;
    }
    const rc = c.kind === AMDV_KIND_REPLAY_AMBC ? dispatchReplay(host, c.bc)
      : c.kind === AMDV_KIND_DELTA_AMDP ? hotReloadLive(host, c.bc) : hotReload(host, c.bc);
    if (rc === -21) { win.setTimeout(apply, 0); return; }
    if (c.amdv) st.lastAppliedAmdvSeq = c.seq;
    else st.lastAppliedRev = c.rev;
    done();
    st.applied.push({ rev: c.amdv ? c.seq : c.rev, rc });
    if (rc >= 0) { st.lastBc = c.bc; clearHud(); }
    else if (c.kind === AMDV_KIND_REPLAY_AMBC && host.devReplayFailedTurn >= 0) showHud(`gesture replay trapped at turn ${host.devReplayFailedTurn} (rc=${rc})`);
    apply();
  };
  // One AMDV frame (already authenticated in keyed mode): queue code and diagnostics in order.
  const onAmdv = (kind, seqBig, payload) => {
    const seqOut = seqBig <= BigInt(Number.MAX_SAFE_INTEGER) ? Number(seqBig) : seqBig;
    if (kind === AMDV_KIND_DIAG_ERR) {
      // The hub numbers every non-PING frame, so in keyed mode a diagnostic is a resume point too, as in
      // AlienDevPushClient: a reconnect never replays it.
      if (key && seqBig > st.highestSeenAmdvSeq) st.highestSeenAmdvSeq = seqBig;
      st.pending = null;
      enqueue({ sessionId: st.sessionId, amdv: true, seq: seqBig, seqOut, kind, msg: new TextDecoder().decode(payload) });
    } else if (kind === AMDV_KIND_FULL_AMBC || kind === AMDV_KIND_REPLAY_AMBC || kind === AMDV_KIND_DELTA_AMDP) {
      if (!st.sessionId) st.sessionId = "amdv";
      if (seqBig <= st.highestSeenAmdvSeq) return;
      st.highestSeenAmdvSeq = seqBig;
      const body = payload.slice();
      enqueue(kind === AMDV_KIND_DELTA_AMDP ? { sessionId: st.sessionId, amdv: true, seq: seqBig, kind, amdp: body }
        : { sessionId: st.sessionId, amdv: true, seq: seqBig, kind, bc: body });
    }
  };
  // Schedules the next socket once per socket: when it closes, or at once when keyed mode kills it.
  const drop = (id) => {
    if (id !== st.socketId || st.closed || st.dropped === id) return;
    st.dropped = id;
    win.setTimeout(open, retry);
    retry = Math.min(retry * 2, 4000);
  };
  // Keyed mode: a socket that failed is dead at once. Nothing it still delivers is read, not even a HELLO
  // buffered behind a bad frame, and its reconnect does not wait for the close to complete.
  const kill = (id) => {
    st.conn = { dead: true };
    ws.close();
    drop(id);
  };
  // Keyed mode, first frame on a socket: answer HELLO with AUTH. The resume point is the newest seq seen in
  // the hub session named by amdvSid; with nothing seen yet the client asks as a fresh one, so it still gets
  // the epoch-0 image. HELLO is unauthenticated, so its session id only waits in st.conn until a frame tag
  // proves the key (onTagged): a listener without the key cannot reset the resume state or drop queued deltas.
  const onHello = (id, b) => {
    const dv = new DataView(b.buffer, b.byteOffset, b.length);
    if (b.length !== AMDV_HDR_BYTES + AMDV_HELLO_BYTES || dv.getUint32(0, true) !== AMDV_MAGIC || b[4] !== AMDV_KIND_HELLO ||
        dv.getUint32(13, true) !== AMDV_HELLO_BYTES || dv.getUint32(AMDV_HDR_BYTES, true) !== 2) { kill(id); return; }
    const sid = b.slice(21, 29), nonceH = b.subarray(29, 61), nonceC = rng.getRandomValues(new Uint8Array(32));
    const fresh = !st.amdvSid || st.highestSeenAmdvSeq < 0n;
    const prev = fresh ? new Uint8Array(8) : st.amdvSid, resume = fresh ? 0n : st.highestSeenAmdvSeq;
    const auth = new Uint8Array(AMDV_HDR_BYTES + AMDV_AUTH_BYTES), av = new DataView(auth.buffer);
    av.setUint32(0, AMDV_MAGIC, true); auth[4] = AMDV_KIND_AUTH; av.setBigUint64(5, resume, true); av.setUint32(13, AMDV_AUTH_BYTES, true);
    auth.set(nonceC, AMDV_HDR_BYTES); auth.set(prev, AMDV_HDR_BYTES + 32); auth.set(amdvAuthMac(key, nonceH, nonceC, prev, resume), AMDV_HDR_BYTES + 40);
    st.conn = { kc: amdvConnKey(key, nonceH, nonceC), ctr: 0n, sid, verified: false, dead: false };
    ws.send(auth);
  };
  // Keyed mode, later frames: header + payload + tag under this connection's key and frame counter. The first
  // valid tag proves the peer holds the key. Only then does a new hub session id replace the old one (resetting
  // the watermarks below its image, and the queue) and the reconnect backoff start over.
  const onTagged = (id, b) => {
    const conn = st.conn, dv = new DataView(b.buffer, b.byteOffset, b.length);
    const plen = b.length >= AMDV_HDR_BYTES ? dv.getUint32(13, true) : -1;
    const ok = plen >= 0 && plen <= AMDV_MAX_PAYLOAD && b.length === AMDV_HDR_BYTES + plen + AMDV_TAG_BYTES &&
      dv.getUint32(0, true) === AMDV_MAGIC && b[4] >= AMDV_KIND_FULL_AMBC && b[4] <= AMDV_KIND_PING &&
      tagEq(b.subarray(AMDV_HDR_BYTES + plen), amdvFrameTag(conn.kc, conn.ctr, b.subarray(0, AMDV_HDR_BYTES), b.subarray(AMDV_HDR_BYTES, AMDV_HDR_BYTES + plen)));
    if (!ok) { kill(id); return; }
    conn.ctr++;
    if (!conn.verified) {
      conn.verified = true;
      retry = 250;
      if (!st.amdvSid || !tagEq(conn.sid, st.amdvSid)) {
        Object.assign(st, { sessionId: "amdv2:" + Array.from(conn.sid, (x) => x.toString(16).padStart(2, "0")).join(""), amdvSid: conn.sid, highestSeenAmdvSeq: -1n, lastAppliedAmdvSeq: -1n, pending: null, queue: [] });
      }
    }
    if (b[4] !== AMDV_KIND_PING) onAmdv(b[4], dv.getBigUint64(5, true), b.subarray(AMDV_HDR_BYTES, AMDV_HDR_BYTES + plen));
  };
  const onMsg = (id, ev) => {
    if (id !== st.socketId) return; // superseded socket
    if (key) {
      if (typeof ev.data === "string" || st.conn?.dead) return;
      const b = ev.data instanceof Uint8Array ? ev.data : new Uint8Array(ev.data);
      if (st.conn) onTagged(id, b); else onHello(id, b);
      return;
    }
    if (typeof ev.data === "string") {
      let m;
      try { m = JSON.parse(ev.data); } catch { return; }
      if (m?.type === "hello" && m.protocol === "alien-dev-v1" && typeof m.sessionId === "string") {
        if (m.sessionId !== st.sessionId) {
          Object.assign(st, { sessionId: m.sessionId, highestSeenRev: 0, lastAppliedRev: 0, highestSeenAmdvSeq: 0n, lastAppliedAmdvSeq: 0n, pending: null, queue: [] });
        }
      } else if (m?.type === "diag_err") {
        const seq = Number(m.seq ?? 0);
        const msg = String(m.msg ?? m.message ?? "");
        st.pending = null;
        showHud(msg);
        host.onDevError?.({ type: "diag_err", seq, msg });
      } else if (m?.type === "error" && st.sessionId && m.rev >>> 0 > st.highestSeenRev) {
        st.highestSeenRev = m.rev >>> 0;
        st.pending = null;
        if (typeof (m.msg ?? m.message) === "string") showHud(m.msg ?? m.message);
        host.onDevError?.(m);
      }
      return;
    }
    const b = ev.data instanceof Uint8Array ? ev.data : new Uint8Array(ev.data);
    if (b.length >= AMDV_HDR_BYTES) {
      const dv = new DataView(b.buffer, b.byteOffset, AMDV_HDR_BYTES);
      if (dv.getUint32(0, true) === AMDV_MAGIC) {
        const plen = dv.getUint32(13, true);
        if (plen > AMDV_MAX_PAYLOAD || AMDV_HDR_BYTES + plen > b.length) return;
        onAmdv(b[4], dv.getBigUint64(5, true), b.subarray(AMDV_HDR_BYTES, AMDV_HDR_BYTES + plen));
        return;
      }
    }
    if (!st.sessionId || b.length < 4) return;
    const rev = new DataView(b.buffer, b.byteOffset, 4).getUint32(0, true);
    if (rev <= st.highestSeenRev) return;
    st.highestSeenRev = rev;
    st.pending = { sessionId: st.sessionId, amdv: false, rev, bc: b.slice(4) };
    apply();
  };
  const open = () => {
    if (st.closed) return;
    const id = ++st.socketId;
    st.conn = null;
    ws = new WS(url, "alien-dev-v1");
    ws.binaryType = "arraybuffer";
    ws.onmessage = (ev) => onMsg(id, ev);
    // Keyed mode restarts the backoff only once the peer proves the key (onTagged), so auth failures and
    // rogue listeners back off; the legacy same-origin server has nothing to prove, so its open counts.
    ws.onopen = () => { if (!key) retry = 250; };
    ws.onclose = () => drop(id);
    // Keyed mode: a peer that never sends HELLO or never tags a frame loses the socket after AMDV_HANDSHAKE_MS,
    // so it cannot hold the client off the real hub.
    if (key) win.setTimeout(() => { if (id === st.socketId && !st.closed && !st.conn?.verified && !st.conn?.dead) kill(id); }, AMDV_HANDSHAKE_MS);
  };
  open();
  return { state: st, url, close() { st.closed = true; clearHud(); ws?.close(); } };
}
