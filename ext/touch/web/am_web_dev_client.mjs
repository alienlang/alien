// am_web_dev_client.mjs: DEV-ONLY `alien-dev-v1` hot-reload WebSocket client & Dev Wasm API.
// Supports legacy `[rev:u32 LE][ambc]`, JSON `diag_err`, AMDV v1, and authenticated AMDV v2.

const LOOPBACK = /^(localhost|127\.0\.0\.1|\[::1\])$/;
const AMDV_MAGIC = 0x56444D41, AMDV_HDR = 17, AMDV_MAX = 4 * 1024 * 1024;
const K_FULL = 1, K_DELTA = 2, K_DIAG = 3, K_REPLAY = 4, K_PING = 5, K_HELLO = 6, K_AUTH = 7;
const TAG_LEN = 32, HELLO_LEN = 44, AUTH_LEN = 72, HANDSHAKE_MS = 5000;
export const RELOAD_FLAG_DIFF = 1, RELOAD_FLAG_AUTO_MIGRATE = 2;
const LIVE_FLAGS = RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE;
const HUD_ATTR = "data-alien-dev-hud", HUD_SEL = '[data-alien-dev-hud="1"]';

const K256 = Uint32Array.of(
  0x428a2f98,0x71374491,0xb5c0fbcf,0xe9b5dba5,0x3956c25b,0x59f111f1,0x923f82a4,0xab1c5ed5,
  0xd807aa98,0x12835b01,0x243185be,0x550c7dc3,0x72be5d74,0x80deb1fe,0x9bdc06a7,0xc19bf174,
  0xe49b69c1,0xefbe4786,0x0fc19dc6,0x240ca1cc,0x2de92c6f,0x4a7484aa,0x5cb0a9dc,0x76f988da,
  0x983e5152,0xa831c66d,0xb00327c8,0xbf597fc7,0xc6e00bf3,0xd5a79147,0x06ca6351,0x14292967,
  0x27b70a85,0x2e1b2138,0x4d2c6dfc,0x53380d13,0x650a7354,0x766a0abb,0x81c2c92e,0x92722c85,
  0xa2bfe8a1,0xa81a664b,0xc24b8b70,0xc76c51a3,0xd192e819,0xd6990624,0xf40e3585,0x106aa070,
  0x19a4c116,0x1e376c08,0x2748774c,0x34b0bcb5,0x391c0cb3,0x4ed8aa4a,0x5b9cca4f,0x682e6ff3,
  0x748f82ee,0x78a5636f,0x84c87814,0x8cc70208,0x90befffa,0xa4506ceb,0xbef9a3f7,0xc67178f2);
const rotr = (x, n) => (x >>> n) | (x << (32 - n));

// Synchronous SHA-256 keeps WebSocket frame ordering deterministic (no async microtask reorder).
export function sha256(data) {
  const n = data.length, total = ((n + 72) >> 6) << 6, m = new Uint8Array(total), dv = new DataView(m.buffer);
  m.set(data); m[n] = 0x80;
  dv.setUint32(total - 8, Math.floor(n / 0x20000000)); dv.setUint32(total - 4, (n * 8) >>> 0);
  const h = Uint32Array.of(0x6a09e667,0xbb67ae85,0x3c6ef372,0xa54ff53a,0x510e527f,0x9b05688c,0x1f83d9ab,0x5be0cd19);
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
    h[0]+=a; h[1]+=b; h[2]+=c; h[3]+=d; h[4]+=e; h[5]+=f; h[6]+=g; h[7]+=k;
  }
  const out = new Uint8Array(32), ov = new DataView(out.buffer);
  for (let i = 0; i < 8; i++) ov.setUint32(i * 4, h[i]);
  return out;
}

export function hmacSha256(key, msg) {
  const k = key.length > 64 ? sha256(key) : key;
  const inner = new Uint8Array(64 + msg.length), outer = new Uint8Array(96);
  inner.set(k); outer.set(k);
  for (let i = 0; i < 64; i++) { inner[i] ^= 0x36; outer[i] ^= 0x5c; }
  inner.set(msg, 64); outer.set(sha256(inner), 64);
  return sha256(outer);
}

const le64 = (v) => { const b = new Uint8Array(8); new DataView(b.buffer).setBigUint64(0, BigInt(v), true); return b; };
const join = (...ps) => { const out = new Uint8Array(ps.reduce((n, p) => n + p.length, 0)); let o = 0; for (const p of ps) { out.set(p, o); o += p.length; } return out; };
const ascii = (t) => Uint8Array.from(t, (ch) => ch.charCodeAt(0));
// Constant-time byte comparison for HMAC authentication tags.
const tagEq = (a, b) => { let d = a.length ^ b.length; for (let i = 0; i < a.length && i < b.length; i++) d |= a[i] ^ b[i]; return d === 0; };

export const amdvAuthMac = (key, nh, nc, sid, resume) => hmacSha256(key, join(ascii("AMDV2 auth"), nh, nc, sid, le64(resume)));
export const amdvConnKey = (key, nh, nc) => hmacSha256(key, join(ascii("AMDV2 conn"), nh, nc));
export const amdvFrameTag = (kc, ctr, hdr, payload) => hmacSha256(kc, join(le64(ctr), hdr, sha256(payload)));
export const parseAmdvKey = (hex) => (typeof hex === "string" && /^[0-9a-fA-F]{64}$/.test(hex)
  ? Uint8Array.from({ length: 32 }, (_, i) => parseInt(hex.slice(2 * i, 2 * i + 2), 16)) : null);

export function showDevErrorHud(win, msg) {
  const doc = win?.document;
  if (!doc?.body || typeof doc.createElement !== "function") return null;
  let el = typeof doc.querySelector === "function" ? doc.querySelector(HUD_SEL) : null;
  if (!el) {
    el = doc.createElement("div");
    el.setAttribute?.(HUD_ATTR, "1"); el.setAttribute?.("role", "status");
    if (el.style) Object.assign(el.style, {
      position:"fixed", top:"10px", left:"12px", right:"12px", zIndex:"2147483647",
      padding:"10px 14px", borderRadius:"10px", background:"rgba(136,20,28,0.92)",
      color:"#ffffff", border:"1px solid rgba(255,138,128,0.85)",
      font:"13px/1.35 ui-monospace,SFMono-Regular,Menlo,monospace",
      boxShadow:"0 6px 20px rgba(0,0,0,0.35)", pointerEvents:"none",
      whiteSpace:"pre-wrap", wordBreak:"break-word",
    });
    doc.body.appendChild(el);
  }
  el.textContent = "AlienTouch Error: " + String(msg ?? "");
  return el;
}

export function clearDevErrorHud(win, el = null) {
  const rm = (n) => n && (typeof n.remove === "function" ? n.remove() : n.parentNode?.removeChild?.(n));
  rm(el);
  if (typeof win?.document?.querySelector === "function") rm(win.document.querySelector(HUD_SEL));
}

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

export const hotReload = (host, bc) => devTurn(host, "am_wasm_hot_reload", bc, [0]);
export const hotReloadLive = (host, bc, flags = LIVE_FLAGS) => devTurn(host, "am_wasm_hot_reload_live", bc, [0, flags]);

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

const tapeCall = (host, name) => (typeof host.x?.[name] !== "function" || host.state !== "READY" ? -1
  : host.busy ? -21 : host.guard(() => host.call(name)));
export const startGestureTape = (host) => tapeCall(host, "am_wasm_tape_start");
export const stopGestureTape = (host) => tapeCall(host, "am_wasm_tape_stop");
export const gestureTapeCount = (host) => { const n = tapeCall(host, "am_wasm_tape_count"); return n < 0 ? 0 : n >>> 0; };

export function applyDeltaAmdp(host, base, amdp) {
  if (typeof host.x?.am_wasm_apply_delta !== "function" || host.state !== "READY" || host.busy) return null;
  const r = host.guard(() => {
    const both = new Uint8Array(base.length + amdp.length);
    both.set(base); both.set(amdp, base.length);
    if (!host.write(1, both) || host.call("am_wasm_apply_delta", base.length, amdp.length) !== 0) return null;
    return host.span(host.out());
  });
  return r instanceof Uint8Array ? r : null;
}

export function dispatchReplay(host, bc, flags = LIVE_FLAGS) {
  if (gestureTapeCount(host) > 0) return hotReloadReplayTape(host, bc, flags);
  host.devReplayFailedTurn = -1;
  return typeof host.x?.am_wasm_hot_reload_live === "function" ? hotReloadLive(host, bc, flags) : hotReload(host, bc);
}

const DEV_API = { startGestureTape, stopGestureTape, gestureTapeCount, hotReloadReplayTape, hotReloadLive, applyDeltaAmdp };
export function installDevApi(host) {
  for (const [k, f] of Object.entries(DEV_API)) host[k] = (...a) => f(host, ...a);
  return host;
}

export function connectDevClient({ host, win = globalThis.window, WS = win?.WebSocket, cfg, bc, amdvKey } = {}) {
  const loc = win?.location;
  if (!loc || !LOOPBACK.test(loc.hostname) || new URLSearchParams(loc.search).get("dev") !== "1") return null;
  if (cfg === undefined) { try { cfg = JSON.parse(win.document.getElementById("aw-dev-cfg")?.textContent || "null"); } catch { cfg = null; } }
  const path = cfg?.path ?? "/__alien_dev/ws";
  if (!cfg || typeof path !== "string" || !path.startsWith("/") || path.startsWith("//")) return null;
  if (typeof host?.x?.am_wasm_hot_reload !== "function" || typeof WS !== "function") return null;
  const keyHex = amdvKey ?? cfg.amdvKey, key = keyHex === undefined ? null : parseAmdvKey(keyHex);
  const rng = win?.crypto ?? globalThis.crypto;
  if (keyHex !== undefined && (!key || typeof rng?.getRandomValues !== "function")) return null;
  installDevApi(host);
  const url = (loc.protocol === "https:" ? "wss://" : "ws://") + loc.host + path;
  const st = { socketId:0, sessionId:null, highestSeenRev:0, lastAppliedRev:0, highestSeenAmdvSeq:0n, lastAppliedAmdvSeq:0n, pending:null, queue:[], closed:false, applied:[], diagError:null, lastBc:bc ? new Uint8Array(bc) : null, amdvSid:null, conn:null, dropped:0 };
  let ws = null, retry = 250, hudEl = null, qHead = 0, retryPending = false, draining = false;

  const showHud = (msg) => { st.diagError = String(msg ?? ""); const n = showDevErrorHud(win, st.diagError); if (n) hudEl = n; };
  const clearHud = () => { st.diagError = null; clearDevErrorHud(win, hudEl); hudEl = null; };
  const clearQueue = () => { st.queue.length = 0; qHead = 0; };
  const compactQueue = () => {
    if (qHead >= st.queue.length) clearQueue();
    else if (qHead * 2 >= st.queue.length) { st.queue = st.queue.slice(qHead); qHead = 0; }
  };
  const scheduleApply = () => {
    if (retryPending || st.closed) return;
    retryPending = true;
    win.setTimeout(() => { retryPending = false; apply(); }, 0);
  };
  const enqueue = (c) => { if (c.kind === K_FULL || c.kind === K_REPLAY) clearQueue(); st.queue.push(c); apply(); };
  const apply = () => {
    if (draining) return;
    draining = true;
    try {
      while (!st.closed) {
        const fromQ = qHead < st.queue.length;
        const c = fromQ ? st.queue[qHead] : st.pending;
        if (!c) break;
        const done = () => {
          if (fromQ && st.queue[qHead] === c) st.queue[qHead++] = undefined;
          else if (!fromQ && st.pending === c) st.pending = null;
        };
        if (c.sessionId !== st.sessionId) { done(); continue; }
        if (c.amdv && c.kind === K_DIAG) {
          done(); showHud(c.msg); host.onDevError?.({ type:"diag_err", seq:c.seqOut, msg:c.msg }); continue;
        }
        if (host.busy) { scheduleApply(); break; }
        if (c.amdv) { if (c.seq <= st.lastAppliedAmdvSeq) { done(); continue; } }
        else if (c.rev !== st.highestSeenRev || c.rev <= st.lastAppliedRev) { st.pending = null; continue; }
        if (c.amdp) {
          c.bc = st.lastBc && applyDeltaAmdp(host, st.lastBc, c.amdp);
          if (!c.bc) { done(); showHud(`delta ${c.amdv ? c.seq : c.rev} does not apply to the running AMBC`); continue; }
          delete c.amdp;
        }
        const rc = c.kind === K_REPLAY ? dispatchReplay(host, c.bc) : c.kind === K_DELTA ? hotReloadLive(host, c.bc) : hotReload(host, c.bc);
        if (rc === -21) { scheduleApply(); break; }
        if (c.amdv) st.lastAppliedAmdvSeq = c.seq; else st.lastAppliedRev = c.rev;
        done();
        st.applied.push({ rev: c.amdv ? c.seq : c.rev, rc });
        if (rc >= 0) { st.lastBc = c.bc; clearHud(); }
        else if (c.kind === K_REPLAY && host.devReplayFailedTurn >= 0) showHud(`gesture replay trapped at turn ${host.devReplayFailedTurn} (rc=${rc})`);
      }
    } finally {
      compactQueue();
      draining = false;
    }
  };
  const onAmdv = (kind, seqBig, payload) => {
    const seqOut = seqBig <= BigInt(Number.MAX_SAFE_INTEGER) ? Number(seqBig) : seqBig;
    if (kind === K_DIAG) {
      if (key && seqBig > st.highestSeenAmdvSeq) st.highestSeenAmdvSeq = seqBig;
      st.pending = null;
      enqueue({ sessionId:st.sessionId, amdv:true, seq:seqBig, seqOut, kind, msg:new TextDecoder().decode(payload) });
    } else if (kind === K_FULL || kind === K_REPLAY || kind === K_DELTA) {
      if (!st.sessionId) st.sessionId = "amdv";
      if (seqBig <= st.highestSeenAmdvSeq) return;
      st.highestSeenAmdvSeq = seqBig;
      const body = payload.slice();
      enqueue(kind === K_DELTA ? { sessionId:st.sessionId, amdv:true, seq:seqBig, kind, amdp:body }
        : { sessionId:st.sessionId, amdv:true, seq:seqBig, kind, bc:body });
    }
  };
  const drop = (id) => { if (id === st.socketId && !st.closed && st.dropped !== id) { st.dropped = id; win.setTimeout(open, retry); retry = Math.min(retry * 2, 4000); } };
  const kill = (id) => { st.conn = { dead:true }; ws.close(); drop(id); };
  const onHello = (id, b) => {
    const dv = new DataView(b.buffer, b.byteOffset, b.length);
    if (b.length !== AMDV_HDR + HELLO_LEN || dv.getUint32(0, true) !== AMDV_MAGIC || b[4] !== K_HELLO ||
        dv.getUint32(13, true) !== HELLO_LEN || dv.getUint32(AMDV_HDR, true) !== 2) { kill(id); return; }
    const sid = b.slice(21, 29), nh = b.subarray(29, 61), nc = rng.getRandomValues(new Uint8Array(32));
    const fresh = !st.amdvSid || st.highestSeenAmdvSeq < 0n;
    const prev = fresh ? new Uint8Array(8) : st.amdvSid, resume = fresh ? 0n : st.highestSeenAmdvSeq;
    const auth = new Uint8Array(AMDV_HDR + AUTH_LEN), av = new DataView(auth.buffer);
    av.setUint32(0, AMDV_MAGIC, true); auth[4] = K_AUTH; av.setBigUint64(5, resume, true); av.setUint32(13, AUTH_LEN, true);
    auth.set(nc, AMDV_HDR); auth.set(prev, AMDV_HDR + 32); auth.set(amdvAuthMac(key, nh, nc, prev, resume), AMDV_HDR + 40);
    st.conn = { kc: amdvConnKey(key, nh, nc), ctr: 0n, sid, verified: false, dead: false };
    ws.send(auth);
  };
  const onTagged = (id, b) => {
    const conn = st.conn, dv = new DataView(b.buffer, b.byteOffset, b.length);
    const plen = b.length >= AMDV_HDR ? dv.getUint32(13, true) : -1;
    const ok = plen >= 0 && plen <= AMDV_MAX && b.length === AMDV_HDR + plen + TAG_LEN &&
      dv.getUint32(0, true) === AMDV_MAGIC && b[4] >= K_FULL && b[4] <= K_PING &&
      tagEq(b.subarray(AMDV_HDR + plen), amdvFrameTag(conn.kc, conn.ctr, b.subarray(0, AMDV_HDR), b.subarray(AMDV_HDR, AMDV_HDR + plen)));
    if (!ok) { kill(id); return; }
    conn.ctr++;
    // Wait for first verified tagged frame before resetting backoff or trusting server sid.
    if (!conn.verified) {
      conn.verified = true; retry = 250;
      if (!st.amdvSid || !tagEq(conn.sid, st.amdvSid)) {
        Object.assign(st, { sessionId:"amdv2:" + Array.from(conn.sid, (x) => x.toString(16).padStart(2, "0")).join(""), amdvSid:conn.sid, highestSeenAmdvSeq:-1n, lastAppliedAmdvSeq:-1n, pending:null });
        clearQueue();
      }
    }
    if (b[4] !== K_PING) onAmdv(b[4], dv.getBigUint64(5, true), b.subarray(AMDV_HDR, AMDV_HDR + plen));
  };
  const onMsg = (id, ev) => {
    if (id !== st.socketId) return;
    if (key) {
      if (typeof ev.data === "string" || st.conn?.dead) return;
      const b = ev.data instanceof Uint8Array ? ev.data : new Uint8Array(ev.data);
      st.conn ? onTagged(id, b) : onHello(id, b);
      return;
    }
    if (typeof ev.data === "string") {
      let m; try { m = JSON.parse(ev.data); } catch { return; }
      if (m?.type === "hello" && m.protocol === "alien-dev-v1" && typeof m.sessionId === "string" && m.sessionId !== st.sessionId) {
        Object.assign(st, { sessionId:m.sessionId, highestSeenRev:0, lastAppliedRev:0, highestSeenAmdvSeq:0n, lastAppliedAmdvSeq:0n, pending:null });
        clearQueue();
      } else if (m?.type === "diag_err") {
        const msg = String(m.msg ?? m.message ?? "");
        st.pending = null; showHud(msg); host.onDevError?.({ type:"diag_err", seq:Number(m.seq ?? 0), msg });
      } else if (m?.type === "error" && st.sessionId && m.rev >>> 0 > st.highestSeenRev) {
        st.highestSeenRev = m.rev >>> 0; st.pending = null;
        if (typeof (m.msg ?? m.message) === "string") showHud(m.msg ?? m.message);
        host.onDevError?.(m);
      }
      return;
    }
    const b = ev.data instanceof Uint8Array ? ev.data : new Uint8Array(ev.data);
    if (b.length >= AMDV_HDR) {
      const dv = new DataView(b.buffer, b.byteOffset, AMDV_HDR);
      if (dv.getUint32(0, true) === AMDV_MAGIC) {
        const plen = dv.getUint32(13, true);
        if (plen <= AMDV_MAX && AMDV_HDR + plen <= b.length) onAmdv(b[4], dv.getBigUint64(5, true), b.subarray(AMDV_HDR, AMDV_HDR + plen));
        return;
      }
    }
    if (!st.sessionId || b.length < 4) return;
    const rev = new DataView(b.buffer, b.byteOffset, 4).getUint32(0, true);
    if (rev <= st.highestSeenRev) return;
    st.highestSeenRev = rev; st.pending = { sessionId:st.sessionId, amdv:false, rev, bc:b.slice(4) };
    apply();
  };
  const open = () => {
    if (st.closed) return;
    const id = ++st.socketId; st.conn = null;
    ws = new WS(url, "alien-dev-v1"); ws.binaryType = "arraybuffer";
    ws.onmessage = (ev) => onMsg(id, ev);
    ws.onopen = () => { if (!key) retry = 250; };
    ws.onclose = () => drop(id);
    // Fail-closed: terminate unauthenticated AMDV v2 sockets after HANDSHAKE_MS.
    if (key) win.setTimeout(() => { if (id === st.socketId && !st.closed && !st.conn?.verified && !st.conn?.dead) kill(id); }, HANDSHAKE_MS);
  };
  open();
  return { state: st, url, close() { st.closed = true; clearHud(); ws?.close(); } };
}
