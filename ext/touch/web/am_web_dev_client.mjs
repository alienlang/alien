// am_web_dev_client.mjs: DEV-ONLY `alien-dev-v1` hot-reload WebSocket client
// (§7.2). Never shipped in static GitHub Pages builds. Supports legacy
// `[rev:u32 LE][ambc bytes]`, JSON `diag_err`, and `AMDV` v1 binary frames.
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
// ext/touch/core/am_runtime.h AM_RELOAD_FLAG_DIFF | AM_RELOAD_FLAG_AUTO_MIGRATE.
export const RELOAD_FLAG_DIFF = 1;
export const RELOAD_FLAG_AUTO_MIGRATE = 2;
const LIVE_FLAGS = RELOAD_FLAG_DIFF | RELOAD_FLAG_AUTO_MIGRATE;
const HUD_ATTR = "data-alien-dev-hud";
const HUD_SEL = '[data-alien-dev-hud="1"]';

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
 * DELTA_AMDP frame. Installs the Dev API on `host` (see installDevApi).
 * Returns a controller or null when any gate fails.
 */
export function connectDevClient({ host, win = globalThis.window, WS = win?.WebSocket, cfg, bc } = {}) {
  const loc = win?.location;
  if (!loc || !LOOPBACK.test(loc.hostname) || new URLSearchParams(loc.search).get("dev") !== "1") return null;
  if (cfg === undefined) {
    try { cfg = JSON.parse(win.document.getElementById("aw-dev-cfg")?.textContent || "null"); } catch { cfg = null; }
  }
  const path = cfg?.path ?? "/__alien_dev/ws";
  if (!cfg || typeof path !== "string" || !path.startsWith("/") || path.startsWith("//")) return null;
  if (typeof host?.x?.am_wasm_hot_reload !== "function" || typeof WS !== "function") return null;
  installDevApi(host);
  const url = (loc.protocol === "https:" ? "wss://" : "ws://") + loc.host + path;
  const st = { socketId: 0, sessionId: null, highestSeenRev: 0, lastAppliedRev: 0, highestSeenAmdvSeq: 0n, lastAppliedAmdvSeq: 0n, pending: null, closed: false, applied: [], diagError: null, lastBc: bc ? new Uint8Array(bc) : null };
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

  const apply = () => {
    const c = st.pending;
    if (!c || st.closed) return;
    if (host.busy) { win.setTimeout(apply, 0); return; }
    if (c.sessionId !== st.sessionId) { st.pending = null; return; }
    if (c.amdv) {
      if (c.seq !== st.highestSeenAmdvSeq || c.seq <= st.lastAppliedAmdvSeq) { st.pending = null; return; }
    } else {
      if (c.rev !== st.highestSeenRev || c.rev <= st.lastAppliedRev) { st.pending = null; return; }
    }
    if (c.amdp) {
      c.bc = st.lastBc && applyDeltaAmdp(host, st.lastBc, c.amdp);
      if (!c.bc) { st.pending = null; showHud(`delta ${c.amdv ? c.seq : c.rev} does not apply to the running AMBC`); return; }
      delete c.amdp;
    }
    const rc = c.kind === AMDV_KIND_REPLAY_AMBC ? dispatchReplay(host, c.bc)
      : c.kind === AMDV_KIND_DELTA_AMDP ? hotReloadLive(host, c.bc) : hotReload(host, c.bc);
    if (rc === -21) { win.setTimeout(apply, 0); return; }
    if (c.amdv) st.lastAppliedAmdvSeq = c.seq;
    else st.lastAppliedRev = c.rev;
    st.pending = null;
    st.applied.push({ rev: c.amdv ? c.seq : c.rev, rc });
    if (rc >= 0) { st.lastBc = c.bc; clearHud(); }
    else if (c.kind === AMDV_KIND_REPLAY_AMBC && host.devReplayFailedTurn >= 0) showHud(`gesture replay trapped at turn ${host.devReplayFailedTurn} (rc=${rc})`);
  };
  const onMsg = (id, ev) => {
    if (id !== st.socketId) return; // superseded socket
    if (typeof ev.data === "string") {
      let m;
      try { m = JSON.parse(ev.data); } catch { return; }
      if (m?.type === "hello" && m.protocol === "alien-dev-v1" && typeof m.sessionId === "string") {
        if (m.sessionId !== st.sessionId) {
          Object.assign(st, { sessionId: m.sessionId, highestSeenRev: 0, lastAppliedRev: 0, highestSeenAmdvSeq: 0n, lastAppliedAmdvSeq: 0n, pending: null });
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
        const kind = b[4];
        const seqBig = dv.getBigUint64(5, true);
        const seqOut = seqBig <= BigInt(Number.MAX_SAFE_INTEGER) ? Number(seqBig) : seqBig;
        const plen = dv.getUint32(13, true);
        if (plen > AMDV_MAX_PAYLOAD || AMDV_HDR_BYTES + plen > b.length) return;
        const payload = b.subarray(AMDV_HDR_BYTES, AMDV_HDR_BYTES + plen);
        if (kind === AMDV_KIND_DIAG_ERR) {
          const msg = new TextDecoder().decode(payload);
          st.pending = null;
          showHud(msg);
          host.onDevError?.({ type: "diag_err", seq: seqOut, msg });
        } else if (kind === AMDV_KIND_FULL_AMBC || kind === AMDV_KIND_REPLAY_AMBC || kind === AMDV_KIND_DELTA_AMDP) {
          if (!st.sessionId) st.sessionId = "amdv";
          if (seqBig <= st.highestSeenAmdvSeq) return;
          st.highestSeenAmdvSeq = seqBig;
          const body = payload.slice();
          st.pending = kind === AMDV_KIND_DELTA_AMDP ? { sessionId: st.sessionId, amdv: true, seq: seqBig, kind, amdp: body }
            : { sessionId: st.sessionId, amdv: true, seq: seqBig, kind, bc: body };
          apply();
        }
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
    ws = new WS(url, "alien-dev-v1");
    ws.binaryType = "arraybuffer";
    ws.onmessage = (ev) => onMsg(id, ev);
    ws.onopen = () => { retry = 250; };
    ws.onclose = () => { if (id === st.socketId && !st.closed) { win.setTimeout(open, retry); retry = Math.min(retry * 2, 4000); } };
  };
  open();
  return { state: st, url, close() { st.closed = true; clearHud(); ws?.close(); } };
}
