// examples/alien_os/web_net_bridge.mjs -- Browser JS Fetch + BYOB host bridge for T3-Wasm.
// Trusted host bridge connecting AlienOS T3-Wasm KernelPort to browser Fetch API (zero guest DOM/fetch access).
const LOCKED_INIT = Object.freeze({ credentials: "omit", redirect: "error", mode: "cors", cache: "no-store", referrerPolicy: "no-referrer", keepalive: false });
export const BRIDGE_ACTIVE = 1, BRIDGE_ABORTING = 2, BRIDGE_RETIRED = 3;
const defaultNav = () => (typeof navigator !== "undefined" ? navigator : null), errInd = (code) => ({ ok: false, result: "NetErrIndeterminate", code });
const fail = (code, reason) => (reason === undefined ? { ok: false, code } : { ok: false, code, reason }), viewSlice = (v) => v.buffer.slice(v.byteOffset, v.byteOffset + v.byteLength);
const isActive = (r, s) => r.state === BRIDGE_ACTIVE && !s.aborted, isUInt = (v) => typeof v === "number" && Number.isSafeInteger(v) && v >= 0;
const cancelQuiet = async (s) => { if (typeof s?.cancel === "function") { try { await s.cancel(); } catch (_) {} } }, cancelFail = async (s, code) => (await cancelQuiet(s), fail(code));
const normOrigin = (s) => { const r = String(s || ""); if (!r) return ""; try { return new URL(r).origin; } catch (_) { return r; } };
const abortRec = (r) => { r.state = BRIDGE_ABORTING; try { r.controller.abort(); } catch (_) {} };
function hdrEntries(h) {
  if (h == null) return []; if (typeof h === "string") return null;
  let raw; try { raw = Array.isArray(h) ? h : typeof h.entries === "function" ? Array.from(h.entries()) : typeof h[Symbol.iterator] === "function" ? Array.from(h) : typeof h === "object" ? Object.entries(h) : null; } catch (_) { return null; }
  if (!raw) return null;
  const out = []; for (const it of raw) { if (!it || typeof it !== "object" || typeof it[Symbol.iterator] !== "function") return null; const p = Array.isArray(it) ? it : Array.from(it); if (p.length !== 2) return null; out.push(p); }
  return out;
}
export function checkByobSupport() { if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") return false;
  try { new ReadableStream({ type: "bytes", pull(c) { c.close(); } }).getReader({ mode: "byob" }).releaseLock(); return true; } catch (_) { return false; } }
export function buildCspConnectSrc(grants, mock = false) { if (mock) return "'none'"; const out = [];
  for (const g of grants) { if (g.hostPattern === "*") return "https:"; out.push(`https://${g.hostPattern}${g.port && g.port !== 443 ? `:${g.port}` : ""}`); } return out.length ? out.join(" ") : "'none'"; }
export const isServiceWorkerClean = (nav) => Boolean(nav && typeof nav === "object" && (!("serviceWorker" in nav) || (nav.serviceWorker !== null && typeof nav.serviceWorker === "object" && nav.serviceWorker.controller === null)));
export function buildBrowserEnv(url, nav = defaultNav()) { let h = ""; try { h = new URL(url).href; } catch (_) {} return { byobSupported: checkByobSupport(), swControllerNull: isServiceWorkerClean(nav), urlRoundtripHref: h }; }
export function checkBrowserEnvSync(url, nav = defaultNav()) { if (!isServiceWorkerClean(nav)) return fail("ERR_STATE", "service_worker_controller_present"); let h = "";
  try { h = new URL(url).href; } catch (_) { return fail("ERR_ARG", "invalid_url"); } return h === url ? { ok: true } : fail("ERR_STATE", "canonical_url_mismatch"); }
function buildLockedRequest(url, method, headers, body, hasBody, signal) {
  const init = { ...LOCKED_INIT, method, headers, signal };
  if (hasBody) { if (body instanceof ArrayBuffer) init.body = body; else if (ArrayBuffer.isView(body)) init.body = viewSlice(body); else if (body == null || body === "") init.body = new ArrayBuffer(0); else return fail("ERR_ARG"); }
  try { return { ok: true, request: new Request(url, init) }; } catch (_) { return fail("ERR_ARG"); }
}
const awaitAbort = (p, sig) => { const w = Promise.resolve(p); if (sig.aborted) { w.catch(() => {}); return Promise.resolve(); } let onA;
  const ap = new Promise((r) => { onA = () => { w.catch(() => {}); r(); }; sig.addEventListener("abort", onA, { once: true }); }); return Promise.race([w, ap]).finally(() => sig.removeEventListener("abort", onA)); };
const yieldAbort = (sig) => (sig.aborted ? Promise.resolve() : new Promise((r) => { const onA = () => { clearTimeout(t); r(); }; sig.addEventListener("abort", onA, { once: true });
  const t = setTimeout(() => { sig.removeEventListener("abort", onA); r(); }, 0); }));

export function createNetBridge(cb = {}, opts = {}) {
  const byobEnabled = checkByobSupport(), bridges = new Map(), allowCollector = Boolean(opts?.allowUnboundedTestCollector === true);
  const settleBridge = (id) => { const r = bridges.get(id); if (!r || r.state === BRIDGE_RETIRED) return; r.state = BRIDGE_RETIRED; bridges.delete(id); cb.onSettle?.(id); };
  const abortBridge = (id) => { const r = bridges.get(id); if (!r || r.state !== BRIDGE_ACTIVE) return; r.abortRequested = true; abortRec(r); };
  const abortFail = async (id, s, code, notify = false) => { abortBridge(id); await cancelQuiet(s); if (notify) cb.onError?.(id, code); return errInd(code); };
  const waitPlan = async (id, rec, sig, waitCb) => { let v = cb.onByobPlan(id);
    while (v === 0 && isActive(rec, sig)) { await (waitCb ? awaitAbort(waitCb(id), sig) : yieldAbort(sig)); if (!isActive(rec, sig)) break; v = cb.onByobPlan(id);
      if (v === 0 && waitCb && isActive(rec, sig)) { await yieldAbort(sig); if (!isActive(rec, sig)) break; v = cb.onByobPlan(id); } } return v; };
  async function executeFetchCmd(cmd, maxRespBytes, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    if (!cmd || typeof cmd.bridgeId !== "number" || !Number.isSafeInteger(cmd.bridgeId)) return errInd("ERR_ARG");
    if (bridges.has(cmd.bridgeId)) return errInd("ERR_EXIST");
    const ctrl = new AbortController(), id = cmd.bridgeId, rec = { bridgeId: id, controller: ctrl, state: BRIDGE_ACTIVE, abortRequested: false, delivered: 0, maxRespBytes }; bridges.set(id, rec);
    const failEarly = (c) => (cb.onError?.(id, c), errInd(c)), push = (u8, done) => cb.onChunk(id, u8, done);
    let resp = null, reader = null;
    try {
      if (!isUInt(maxRespBytes)) return failEarly("ERR_ARG");
      if (!byobEnabled) return failEarly("ERR_NOSYS");
      const env = checkBrowserEnvSync(cmd.url, nav); if (!env.ok) return failEarly(env.code);
      const rq = buildLockedRequest(cmd.url, cmd.method, cmd.headers || [], cmd.body, cmd.hasBody, ctrl.signal); if (!rq.ok) return failEarly(rq.code);
      if (!isActive(rec, ctrl.signal) || (cb.isBridgeActive && !cb.isBridgeActive(id))) return errInd("cancelled");
      try { resp = await fetchImpl(rq.request); } catch (_) { if (rec.state !== BRIDGE_ACTIVE) return errInd("cancelled"); cb.onFetchRejected?.(id); return errInd("fetch_rejected"); }
      if (rec.state !== BRIDGE_ACTIVE) return (await cancelQuiet(resp.body), errInd("cancelled"));
      const st = resp.status, br = cb.onHeadBegin?.(id, st); if (br && br.ok === false) return await abortFail(id, resp.body, br.code || "fetch_rejected");
      let pb = 16, fc = 0; const hdrs = [];
      for (const [k, v] of resp.headers.entries()) {
        if (++fc > 128 || (pb += 8 + k.length + v.length) > 65536) return await abortFail(id, resp.body, "head_too_large", true);
        const fr = cb.onHeadField?.(id, k, v); if (fr && fr.ok === false) return await abortFail(id, resp.body, fr.code || "head_too_large"); hdrs.push([k, v]);
      }
      const head = { status: st, headers: hdrs, contentLength: -1 }, cr0 = cb.onHeadCommit?.(id, -1); if (cr0 && cr0.ok === false) return await abortFail(id, resp.body, cr0.code || "ERR_STATE");
      cb.onHead?.(id, head);
      const hasPlan = typeof cb.onByobPlan === "function", hasChunk = typeof cb.onChunk === "function";
      if (cmd.method === "HEAD" || st === 204 || st === 304) return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) };
      if (!allowCollector && (!hasPlan || !hasChunk)) return await abortFail(id, resp.body, "read_failed", true);
      if (!resp.body) { if (hasChunk) { const cr = push(new Uint8Array(0), true);
        if (cr && cr.ok === false) return (abortBridge(id), errInd(cr.code || "read_failed")); } return { ok: true, result: "NetOk", code: "eof", head, bytes: new Uint8Array(0) }; }
      try { reader = resp.body.getReader({ mode: "byob" }); } catch (_) { return await abortFail(id, resp.body, "read_failed", true); }
      const chunks = hasChunk ? null : [], waitCb = cb.onWaitBackpressure || cb.waitForCredit, guestMax = typeof cmd.guestMaxRespBytes === "number" && cmd.guestMaxRespBytes >= 0 ? cmd.guestMaxRespBytes : maxRespBytes;
      while (rec.state === BRIDGE_ACTIVE) {
        const rem = rec.maxRespBytes - rec.delivered, probe = rem <= 0, maxV = probe ? 1 : Math.min(65536, rem); let vLen = maxV;
        if (hasPlan) { vLen = await waitPlan(id, rec, ctrl.signal, waitCb); if (vLen < 0) { abortBridge(id); break; } if (!isActive(rec, ctrl.signal)) break; if (vLen > maxV) vLen = maxV; }
        const { value, done } = await reader.read(new Uint8Array(new ArrayBuffer(vLen)));
        if (rec.state !== BRIDGE_ACTIVE) return (await cancelQuiet(reader), errInd("cancelled"));
        const empty = !value || !value.byteLength;
        if (probe) {
          if (empty) {
            if (hasChunk) { const cr = push(new Uint8Array(0), Boolean(done)); if (cr && cr.ok === false) return done ? (abortBridge(id), errInd(cr.code || "read_failed")) : await abortFail(id, reader, cr.code || "read_failed"); }
            if (done) return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] }; await yieldAbort(ctrl.signal); continue;
          }
          let ec = "response_too_large";
          if (hasChunk && rec.maxRespBytes >= guestMax) { const cr = push(new Uint8Array(value.buffer, value.byteOffset, value.byteLength), Boolean(done)); if (cr && cr.ok === false && cr.code) ec = cr.code; }
          else cb.onError?.(id, "response_too_large"); return await abortFail(id, reader, ec);
        }
        if (!empty) {
          if (value.byteLength > rem || value.byteLength > vLen) return await abortFail(id, reader, "response_too_large", true);
          const copy = new Uint8Array(value.buffer, value.byteOffset, value.byteLength); rec.delivered += copy.byteLength;
          if (hasChunk) { const cr = push(copy, Boolean(done)); if (cr && cr.ok === false) return await abortFail(id, reader, cr.code || "read_failed"); } else chunks.push(copy);
        } else if (hasChunk) { const cr = push(new Uint8Array(0), Boolean(done)); if (cr && cr.ok === false) return await abortFail(id, reader, cr.code || "read_failed"); if (!done) await yieldAbort(ctrl.signal); }
        if (done) return { ok: true, result: "NetOk", code: "eof", head, chunks: chunks || [] };
      }
      await cancelQuiet(reader); return errInd("cancelled");
    } catch (_) { abortBridge(id); await cancelQuiet(reader || resp?.body); try { cb.onError?.(id, "read_failed"); } catch (_) {} return errInd("read_failed"); }
    finally { if (reader) { try { reader.releaseLock(); } catch (_) {} } if (bridges.get(id) === rec) settleBridge(id); }
  }
  return { byobEnabled, bridges, buildBrowserEnv, executeFetchCmd, abortBridge, settleBridge };
}

export function createWasmNetHost(ex, opts = {}) {
  if (!(ex?.memory instanceof WebAssembly.Memory) || typeof ex.net_wasm_bridge_active !== "function") throw new TypeError("createWasmNetHost requires net_wasm.wasm exports with memory and net_wasm_bridge_active");
  const TE = new TextEncoder(), TD = new TextDecoder(), { alien_wasm_alloc: alloc, alien_wasm_free: free } = ex, pending = new Map(); let booted = false;
  const toBytes = (b) => (b instanceof ArrayBuffer ? new Uint8Array(b.slice(0)) : ArrayBuffer.isView(b) ? new Uint8Array(viewSlice(b)) : b == null ? new Uint8Array(0) : TE.encode(String(b)));
  const allocTracked = (ps, b) => { const u8 = toBytes(b); if (!u8.byteLength) return [0, 0n]; const ptr = alloc(u8.byteLength); if (!ptr) throw new Error("alien_wasm_alloc failed"); ps.push([ptr, u8.byteLength]);
    new Uint8Array(ex.memory.buffer, ptr, u8.byteLength).set(u8); return [ptr, BigInt(u8.byteLength)]; };
  const withPtrs = (fn) => { const ps = []; try { return fn(ps); } finally { for (let i = ps.length - 1; i >= 0; i--) free(ps[i][0], ps[i][1]); } };
  const callRaw = (inv, initCap = 4096) => { let cap = Math.max(64, initCap), out = alloc(cap); if (!out) throw new Error("alien_wasm_alloc failed");
    try { let rc = Number(inv(out, BigInt(cap)));
      if (rc <= -1000) { const need = -(rc + 1000); free(out, cap); out = cap = 0; out = alloc(need); if (!out) throw new Error("alien_wasm_alloc resize failed"); cap = need;
        rc = Number(inv(out, BigInt(cap))); } return { rc, bytes: rc > 0 ? new Uint8Array(ex.memory.buffer, out, rc).slice() : new Uint8Array(0) }; } finally { if (out && cap > 0) free(out, cap); } };
  const callJson = (inv, cap = 4096) => { const { rc, bytes } = callRaw(inv, cap); if (rc < 0) throw new Error(`net_wasm call failed rc=${rc}`); return JSON.parse(TD.decode(bytes)); };
  const callBi = (fn, ...a) => callJson((p, c) => fn(...a.map(BigInt), p, c));
  const bridge = createNetBridge({
    isBridgeActive: (id) => Number(ex.net_wasm_bridge_active(BigInt(id))) === 1, onHeadBegin: (id, st) => callBi(ex.net_wasm_b9_head_begin, id, st), onHeadCommit: (id, l) => callBi(ex.net_wasm_b9_head_commit, id, l),
    onHeadField: (id, k, v) => withPtrs((ps) => callJson((p, c) => ex.net_wasm_b9_head_field(BigInt(id), ...allocTracked(ps, k), ...allocTracked(ps, v), p, c))),
    onByobPlan: (id) => { const v = Number(ex.net_wasm_b9_byob_plan(BigInt(id))); if (v === 0) opts.onBackpressure?.(id); return v; },
    onChunk: (id, u8, d) => withPtrs((ps) => callJson((p, c) => ex.net_wasm_b9_byob_chunk(BigInt(id), ...allocTracked(ps, u8), BigInt(d ? 1 : 0), 0n, p, c))),
    onFetchRejected: (id) => callBi(ex.net_wasm_b9_fetch_rejected, id), onSettle: (id) => { ex.net_wasm_settle(BigInt(id)); opts.onSettle?.(id); },
    onError: (id, code) => (code === "read_failed" ? callJson((p, c) => ex.net_wasm_b9_byob_chunk(BigInt(id), 0, 0n, 0n, 1n, p, c)) : ex.net_wasm_abort(BigInt(id))),
    onWaitBackpressure: opts.onWaitBackpressure,
  }, opts);
  const boot = (bid = 1, ms = 1000, byob = bridge.byobEnabled) => { if (!booted && typeof ex.alien_lib_init === "function") { const irc = Number(ex.alien_lib_init());
    if (irc !== 0) throw new Error(`alien_lib_init failed rc=${irc}`); } const rc = Number(ex.net_wasm_boot(BigInt(bid), BigInt(ms), BigInt(byob ? 1 : 0)));
    if (rc === 0) booted = true; return rc; };
  const b1Dispatch = (d, dg, sl, url, m = "GET", body = null, nav = defaultNav()) => { const env = buildBrowserEnv(url, nav), hb = body != null, snap = hb ? toBytes(body) : new Uint8Array(0);
    return withPtrs((ps) => { const r = callJson((p, c) => ex.net_wasm_b1_dispatch(BigInt(d), BigInt(dg), BigInt(sl), ...allocTracked(ps, url), ...allocTracked(ps, m), ...(hb ? allocTracked(ps, snap) : [0, 0n]), BigInt(hb ? 1 : 0),
      BigInt(env.swControllerNull ? 1 : 0), ...allocTracked(ps, env.urlRoundtripHref), p, c));
      if (r.ok && r.bridgeId > 0) { pending.set(r.bridgeId, { ...r, hasBody: Boolean(r.hasBody), keepalive: Boolean(r.keepalive), body: snap, consumed: false, aborted: false }); if (hb) r.body = snap.slice(); } return r; }); };
  const executeFetchCmd = async (cmd, maxB, fetchImpl = globalThis.fetch, nav = defaultNav()) => { const p = typeof cmd?.bridgeId === "number" ? pending.get(cmd.bridgeId) : null;
    if (!p || p.consumed || p.aborted) return errInd("cancelled"); p.consumed = true; pending.delete(cmd.bridgeId);
    if (Number(ex.net_wasm_bridge_active(BigInt(p.bridgeId))) !== 1) return (ex.net_wasm_settle(BigInt(p.bridgeId)), errInd("cancelled"));
    return bridge.executeFetchCmd({ ...p, body: p.hasBody ? p.body.slice() : undefined, guestMaxRespBytes: p.maxRespBytes }, typeof maxB === "number" && maxB >= 0 && maxB < p.maxRespBytes ? maxB : p.maxRespBytes, fetchImpl, nav); };
  const recv = (d, dg, h, hg, maxB = 65536) => { const { rc, bytes } = callRaw((p, c) => ex.net_wasm_recv(BigInt(d), BigInt(dg), BigInt(h), BigInt(hg), BigInt(maxB), p, c), Math.min(65536, Math.max(64, maxB)));
    return rc > 0 ? { ok: true, eof: false, code: "", bytes } : rc === 0 ? { ok: true, eof: false, code: "pending", bytes } : rc === -8 ? { ok: true, eof: true, code: "eof", bytes } : { ok: false, eof: false,
      code: rc === -7 ? "ERR_RECV" : rc === -5 ? "ERR_NOT_BOOTED" : "ERR_ARG", bytes }; };
  const abortPend = (bid) => { const p = pending.get(bid); if (!p) return false; p.aborted = true; pending.delete(bid); ex.net_wasm_settle(BigInt(bid)); return true; };
  const close = (d, dg, h, hg) => { const r = callBi(ex.net_wasm_close, d, dg, h, hg); if (r.abortBridgeId > 0 && !abortPend(r.abortBridgeId)) bridge.abortBridge(r.abortBridgeId); return r; };
  const quarantine = (reason = "host_quarantine") => withPtrs((ps) => { const buf = typeof reason === "string" ? (() => { const u = new Uint8Array(256);
    return u.subarray(0, TE.encodeInto(reason, u).written); })() : toBytes(reason).subarray(0, 256);
    const rc = Number(ex.net_wasm_quarantine(...allocTracked(ps, buf))); if (rc === 0) { for (const bid of [...pending.keys()]) abortPend(bid); for (const bid of [...bridge.bridges.keys()]) bridge.abortBridge(bid); } return rc; });
  return { activeBridgeCount: () => bridge.bridges.size, boot, setNow: (ms) => Number(ex.net_wasm_set_now(BigInt(ms))), b1Dispatch, executeFetchCmd, recv, close, quarantine, poll: (d, dg, h, hg) => callBi(ex.net_wasm_poll, d, dg, h, hg),
    stats: (d, dg) => callBi(ex.net_wasm_stats, d, dg) };
}

const V2_METH = new Set(["GET", "HEAD", "POST"]), V2_CT = new Set(["application/x-www-form-urlencoded", "multipart/form-data", "text/plain"]), V2_REDIR = new Set([301, 302, 303, 307, 308]);
const V2_UNSAFE = /[^\x20-\x7e]|["():<>?@[\\\]\{\}]/, V2_CRLF = /[\r\n\x00]/, V2_LANG = /^[0-9A-Za-z *,\-.;=]*$/;
const V2_RESTR = new Set(["origin", "cookie", "cookie2", "authorization", "proxy-authorization", "host", "connection", "keep-alive", "transfer-encoding", "te", "upgrade", "referer", "set-cookie", "set-cookie2"]);
const checkedHdrs = (m, h, mErr) => (typeof m !== "string" || !V2_METH.has(m) ? fail("ERR_ARG", mErr) : hdrEntries(h) || fail("ERR_ARG", "invalid_headers"));
export function checkV2RestrictedHeaders(method, headers = []) {
  const es = checkedHdrs(method, headers, "method_not_allowed"); if (!Array.isArray(es)) return es;
  for (const [k, v] of es) { const rk = String(k), rv = v == null ? "" : String(v); if (V2_CRLF.test(rk) || V2_CRLF.test(rv)) return fail("ERR_ARG", "crlf_header"); const n = rk.trim().toLowerCase();
    if (!n || V2_RESTR.has(n) || n.startsWith("proxy-") || n.startsWith("sec-")) return fail("ERR_RIGHTS", "restricted_header"); }
  return { ok: true };
}
export function checkV2NoPreflight(method, headers = []) {
  const es = checkedHdrs(method, headers, "method_not_safelisted"); if (!Array.isArray(es)) return es;
  let agg = 0;
  for (const [k, v] of es) {
    const n = String(k).trim().toLowerCase(), val = String(v).trim(); if (!n || val.length > 128) return fail("ERR_ARG", "header_too_large");
    if (n === "accept") { if (V2_UNSAFE.test(val)) return fail("ERR_ARG", "unsafe_accept_header"); }
    else if (n === "accept-language" || n === "content-language") { if (!V2_LANG.test(val)) return fail("ERR_ARG", "unsafe_lang_header"); }
    else if (n === "content-type") { if (V2_UNSAFE.test(val)) return fail("ERR_ARG", "unsafe_content_type"); const s = val.indexOf(";");
      if (!V2_CT.has((s < 0 ? val : val.slice(0, s)).trim().toLowerCase())) return fail("ERR_ARG", "content_type_not_safelisted"); }
    else return fail("ERR_ARG", "header_not_safelisted");
    if ((agg += val.length) > 1024) return fail("ERR_ARG", "header_agg_exceeds_1024");
  }
  return { ok: true, aggBytes: agg };
}
export const checkV2ResponseAcaoAnd3xx = (st, tp, tabO, hostO, acao) => (tp === "opaqueredirect" || tp === "opaque" || tp === "error" || V2_REDIR.has(st) || st < 100 || st > 599 ? fail("fetch_rejected") : st >= 300 &&
  st <= 399 ? fail("ERR_PROTO") : tabO !== hostO && (!(typeof acao === "string" && acao.length > 0) || (acao !== "*" && acao !== tabO)) ? fail("ERR_PERM") : { ok: true });
async function readV2Body(resp, maxB, rec, ctrl) {
  if (!resp || resp.body == null) return { ok: true, bytes: new Uint8Array(0) };
  let reader, byob = false; try { reader = resp.body.getReader({ mode: "byob" }); byob = true; } catch (_) { if (typeof resp.body.getReader === "function") reader = resp.body.getReader(); else return fail("read_failed"); }
  const chunks = []; let total = 0;
  try {
    while (true) {
      if (!isActive(rec, ctrl.signal)) return await cancelFail(reader, "cancelled");
      const st = byob ? await reader.read(new Uint8Array(new ArrayBuffer(Math.max(1, Math.min(65536, maxB - total + 1))))) : await reader.read();
      if (!isActive(rec, ctrl.signal)) return await cancelFail(reader, "cancelled"); if (st.done) break;
      const v = st.value, u8 = v instanceof ArrayBuffer ? new Uint8Array(v) : ArrayBuffer.isView(v) ? new Uint8Array(v.buffer, v.byteOffset, v.byteLength) : null;
      if (!u8) return await cancelFail(reader, "read_failed"); if (!u8.byteLength) { await yieldAbort(ctrl.signal); continue; }
      if (total + u8.byteLength > maxB) return await cancelFail(reader, "ERR_LIMIT"); chunks.push(u8.slice()); total += u8.byteLength;
    }
  } catch (_) { return await cancelFail(reader, !isActive(rec, ctrl.signal) ? "cancelled" : "read_failed"); }
  finally { try { reader.releaseLock(); } catch (_) {} }
  const out = new Uint8Array(total); let off = 0; for (const c of chunks) { out.set(c, off); off += c.byteLength; } return { ok: true, bytes: out };
}
export function createV2TabFetchBridge(hb, wasmDeliverFn, opts = {}) {
  if (!hb || typeof hb !== "object") throw new TypeError("createV2TabFetchBridge requires hostBinding");
  if (typeof wasmDeliverFn !== "function") throw new TypeError("createV2TabFetchBridge requires wasmDeliverFn (wasm_ipc_deliver_gen_prov)");
  const admitFn = opts.wasmAdmitFn || hb.wasmAdmitFn, authSlot = String(hb.authSlot || ""), authGen = Number(hb.authGen || 0), tabSlot = String(hb.tabSlot || ""), tabGen = Number(hb.tabGen || 0), navTokenStr = String(hb.navTokenStr || "");
  const hostOrigin = normOrigin(hb.hostOrigin), tabOrigin = normOrigin(hb.tabOrigin), allowHost = Boolean(hb.allowHostOrigin === true), active = new Map();
  const keyOf = (id) => `${authSlot}#${authGen}#${tabSlot}#${tabGen}#${id}`;
  const cancelTicket = (id) => { const r = active.get(keyOf(id)); if (!r || r.state !== BRIDGE_ACTIVE) return false; abortRec(r); return true; };
  const teardownTabGen = () => { for (const r of active.values()) abortRec(r); active.clear(); };
  async function executeV2Ticket(req, fetchImpl = globalThis.fetch, nav = defaultNav()) {
    const dispatchId = Number(req?.dispatchId); if (!Number.isSafeInteger(dispatchId) || dispatchId < 1 || dispatchId > 4503599627370495) return fail("ERR_ARG");
    if (!checkByobSupport()) return fail("ERR_NOSYS");
    const rawUrl = String(req?.url || ""); let u; try { u = new URL(rawUrl); } catch (_) { return fail("ERR_ARG"); }
    if (u.protocol !== "https:" || u.username || u.password || u.hash) return fail("ERR_RIGHTS");
    const env = checkBrowserEnvSync(rawUrl, nav); if (!env.ok) return fail(env.code); if (u.origin === hostOrigin && !allowHost) return fail("ERR_PERM");
    const method = String(req.method || "GET"), hdrs = req.headers || [], maxB = isUInt(req.maxRespBytes) && req.maxRespBytes > 0 ? Math.min(req.maxRespBytes, 2097152) : 2097152;
    const pre = checkV2RestrictedHeaders(method, hdrs); if (!pre.ok) return fail(pre.code);
    const key = keyOf(dispatchId); if (active.has(key)) return fail("ERR_EXIST");
    const ctrl = new AbortController(), rq = buildLockedRequest(u.href, method, hdrs, req.body, method === "POST" && req.body != null, ctrl.signal); if (!rq.ok) return fail(rq.code);
    const r = rq.request, norm = checkV2RestrictedHeaders(r.method, r.headers); if (!norm.ok) return fail(norm.code);
    if (u.origin !== hostOrigin) { const np = checkV2NoPreflight(r.method, r.headers); if (!np.ok) return fail(np.code); }
    if (typeof admitFn !== "function") return fail("ERR_NOSYS");
    const adm = admitFn({ authSlot, authGen, tabSlot, tabGen, navTokenStr, tabOrigin, dispatchId, url: u.href, method: r.method, headers: Array.from(r.headers.entries()) });
    if (!adm || adm.ok !== true) return fail(adm?.code || "ERR_PERM");
    const rec = { key, dispatchId, controller: ctrl, state: BRIDGE_ACTIVE }; active.set(key, rec);
    try {
      let resp; try { resp = await fetchImpl(r); } catch (_) { return fail(rec.state !== BRIDGE_ACTIVE ? "cancelled" : "fetch_rejected"); }
      if (!isActive(rec, ctrl.signal)) return await cancelFail(resp?.body, "cancelled");
      const acao = resp.headers ? resp.headers.get("access-control-allow-origin") : null, rc = checkV2ResponseAcaoAnd3xx(resp.status, resp.type || "cors", tabOrigin, hostOrigin, acao);
      if (!rc.ok) return await cancelFail(resp?.body, rc.code);
      const bs = (method === "HEAD" || resp.status === 204) ? (await cancelQuiet(resp?.body), { ok: true, bytes: new Uint8Array(0) }) : await readV2Body(resp, maxB, rec, ctrl);
      if (!bs.ok) return fail(bs.code); if (!isActive(rec, ctrl.signal)) return fail("cancelled");
      const acaoExposed = typeof acao === "string" && acao.length > 0,
        cm = wasmDeliverFn({ authSlot, authGen, tabSlot, tabGen, navTokenStr, dispatchId, status: resp.status, acaoExposed, acaoVal: acaoExposed ? acao : "", bodyBytes: bs.bytes });
      return (!cm || cm.ok !== true) ? fail(cm?.code || "ERR_PERM") : { ok: true, code: "delivered", status: resp.status, bodyBytes: bs.bytes };
    } finally { rec.state = BRIDGE_RETIRED; if (active.get(key) === rec) active.delete(key); opts.onSettle?.(dispatchId); }
  }
  return { activeCount: () => active.size, executeV2Ticket, cancelTicket, teardownTabGen };
}
