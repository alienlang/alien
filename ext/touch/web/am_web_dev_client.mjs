// am_web_dev_client.mjs: DEV-ONLY `alien-dev-v1` hot-reload WebSocket client
// (§7.2). Never shipped in static GitHub Pages builds. Supports legacy
// `[rev:u32 LE][ambc bytes]`, JSON `diag_err`, and `AMDV` v1 binary frames.

const LOOPBACK = /^(localhost|127\.0\.0\.1|\[::1\])$/;
const AMDV_MAGIC = 0x56444D41;
const AMDV_HDR_BYTES = 17;
const AMDV_MAX_PAYLOAD = 4 * 1024 * 1024;
const AMDV_KIND_FULL_AMBC = 1;
const AMDV_KIND_DIAG_ERR = 3;
const AMDV_KIND_REPLAY_AMBC = 4;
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

// Applies a candidate through the Dev-only am_wasm_hot_reload export with the host's full 4-phase
// transaction. Returns the core status, -1 when unavailable, or AM_ERR_BUSY (-21) mid-turn.
export function hotReload(host, bc) {
  if (typeof host.x?.am_wasm_hot_reload !== "function" || host.state !== "READY") return -1;
  if (host.busy) return -21;
  const rc = host.guard(() => {
    host.busy = true;
    try {
      if (!host.write(0, bc)) return -1;
      const r = host.pump(host.call("am_wasm_hot_reload", bc.length, 0));
      if (r === 2) host.transact(null);
      return r;
    } finally { host.busy = false; }
  });
  host.drain();
  return rc;
}

/**
 * Connects to the loopback dev server when every gate holds: loopback hostname,
 * `?dev=1`, a `<script id="aw-dev-cfg" type="application/json">` with a same-origin
 * relative `path`, and a Dev Wasm instance exporting am_wasm_hot_reload.
 * Returns a controller or null when any gate fails.
 */
export function connectDevClient({ host, win = globalThis.window, WS = win?.WebSocket, cfg } = {}) {
  const loc = win?.location;
  if (!loc || !LOOPBACK.test(loc.hostname) || new URLSearchParams(loc.search).get("dev") !== "1") return null;
  if (cfg === undefined) {
    try { cfg = JSON.parse(win.document.getElementById("aw-dev-cfg")?.textContent || "null"); } catch { cfg = null; }
  }
  const path = cfg?.path ?? "/__alien_dev/ws";
  if (!cfg || typeof path !== "string" || !path.startsWith("/") || path.startsWith("//")) return null;
  if (typeof host?.x?.am_wasm_hot_reload !== "function" || typeof WS !== "function") return null;
  const url = (loc.protocol === "https:" ? "wss://" : "ws://") + loc.host + path;
  const st = { socketId: 0, sessionId: null, highestSeenRev: 0, lastAppliedRev: 0, highestSeenAmdvSeq: 0n, lastAppliedAmdvSeq: 0n, pending: null, closed: false, applied: [], diagError: null };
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
    const rc = hotReload(host, c.bc);
    if (rc === -21) { win.setTimeout(apply, 0); return; }
    if (c.amdv) st.lastAppliedAmdvSeq = c.seq;
    else st.lastAppliedRev = c.rev;
    st.pending = null;
    st.applied.push({ rev: c.amdv ? c.seq : c.rev, rc });
    if (rc >= 0) clearHud();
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
        } else if (kind === AMDV_KIND_FULL_AMBC || kind === AMDV_KIND_REPLAY_AMBC) {
          if (!st.sessionId) st.sessionId = "amdv";
          if (seqBig <= st.highestSeenAmdvSeq) return;
          st.highestSeenAmdvSeq = seqBig;
          st.pending = { sessionId: st.sessionId, amdv: true, seq: seqBig, bc: payload.slice() };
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
