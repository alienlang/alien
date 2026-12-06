// am_web_dev_client.mjs: DEV-ONLY `alien-dev-v1` hot-reload WebSocket client
// (§7.2). Never shipped in static GitHub Pages builds. Binary frames are
// `[rev:u32 LE][ambc bytes]`; the client never sends application messages.

const LOOPBACK = /^(localhost|127\.0\.0\.1|\[::1\])$/;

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
  const st = { socketId: 0, sessionId: null, highestSeenRev: 0, lastAppliedRev: 0, pending: null, closed: false, applied: [] };
  let ws = null, retry = 250;

  const apply = () => {
    const c = st.pending;
    if (!c || st.closed) return;
    if (host.busy) { win.setTimeout(apply, 0); return; }
    if (c.sessionId !== st.sessionId || c.rev !== st.highestSeenRev || c.rev <= st.lastAppliedRev) { st.pending = null; return; }
    const rc = hotReload(host, c.bc);
    if (rc === -21) { win.setTimeout(apply, 0); return; }
    st.lastAppliedRev = c.rev;
    st.pending = null;
    st.applied.push({ rev: c.rev, rc });
  };
  const onMsg = (id, ev) => {
    if (id !== st.socketId) return; // superseded socket
    if (typeof ev.data === "string") {
      let m;
      try { m = JSON.parse(ev.data); } catch { return; }
      if (m?.type === "hello" && m.protocol === "alien-dev-v1" && typeof m.sessionId === "string") {
        if (m.sessionId !== st.sessionId) Object.assign(st, { sessionId: m.sessionId, highestSeenRev: 0, lastAppliedRev: 0, pending: null });
      } else if (m?.type === "error" && st.sessionId && m.rev >>> 0 > st.highestSeenRev) {
        st.highestSeenRev = m.rev >>> 0;
        st.pending = null;
        host.onDevError?.(m);
      }
      return;
    }
    const b = new Uint8Array(ev.data);
    if (!st.sessionId || b.length < 4) return;
    const rev = new DataView(b.buffer, b.byteOffset, 4).getUint32(0, true);
    if (rev <= st.highestSeenRev) return;
    st.highestSeenRev = rev;
    st.pending = { sessionId: st.sessionId, rev, bc: b.slice(4) };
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
  return { state: st, url, close() { st.closed = true; ws?.close(); } };
}
