// examples/alien_browser/web/browser_demo.mjs
// Zero-server AlienBrowser shell: DOM/Canvas/OPFS/Fetch/WebAudio boundary around zero-import Wasm32
// (cold alien_browser_web.wasm + alien_browser_shell.wasm, lazy imgdec/js/media modules).
// Built-in pages, chrome views, routing, geometry and planning live in browser_shell_ui.aln and browser_shell_core.aln.

import * as G from "./browser_v18_guards.mjs?v=18.3";
import * as H from "./browser_wasm_host.mjs?v=18.3";

export * from "./browser_v18_guards.mjs?v=18.3";
export * from "./browser_wasm_host.mjs?v=18.3";

const { sh, RECYCLE_BYTES } = H, TE = new TextEncoder(), TD = new TextDecoder();
const MAX_DOC_BYTES = 4194304, MAX_PDF_BYTES = 4194304, MAX_WAV_BYTES = 8388608, MAX_AML_BYTES = 2097152;
const AML_MAX_SCROLL = 2400, LIVE_DEBOUNCE_MS = 80, ASSET_VER = "18.3", HOME_URL = "aml://home";
const WAL_STORAGE_KEY = "alien_browser_adml_wal_v1", WAL_SALT = "ABRWAL11", V14_KEY = "alien_browser_alienfs_v14";
const ZOOM_MIN = 0.75, ZOOM_MAX = 2.0, ZOOM_STEP = 0.1, MAX_TABS = 12;
const SUB_MAX_CSS = 6, SUB_MAX_IMGS = 16, SUB_CONCURRENCY = 4, SUB_DIRECT_MS = 4000, SUB_PROXY_MS = 6000;
const SUB_CSS_BYTES = 524288, SUB_IMG_BYTES = 8388608, SUB_IMG_MAX_SIDE = 1024;
const SUB_PAINT_MS = 140, INPUT_PAINT_MS = 90, FIND_DEBOUNCE_MS = 60, DIRECT_TIMEOUT_MS = 7000, PROXY_TIMEOUT_MS = 5500;

const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);
const bytesFromBase64 = (b64) => Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
const isAmlSource = (src) => /^\s*(;[^\n]*\n\s*)*\(/.test(src);
const isAmlDoc = (url, src) => /\.aml(?:\?|#|$)/i.test(url) && isAmlSource(src);
const resolveHref = (href, base) => { try { return new URL(href, base).href; } catch { return href; } };
export const isPdfBytes = (b) => !!b && TD.decode(b.subarray(0, 5)) === "%PDF-";
export const isPdfUrlOrType = (url, type) => /application\/pdf/i.test(type || "") || /\.pdf(?:\?|#|$)/i.test(url || "");
// Page script for aml://html-js-demo, run by the lazy JS module inside the page sandbox.
const JS_DEMO_SCRIPT = `var n=0,out=document.getElementById("out");setTimeout(function(){var cfg=JSON.parse('{"tier":"4-tier-lazy","sandbox":"0-imports"}');out.classList.add("ready");out.textContent="Ready: "+JSON.stringify(cfg).split(",").join(", ");},0);document.getElementById("a").addEventListener("click",function(){n=n+1;out.classList.toggle("active");out.dataset.clicks=String(n);out.textContent="clicks="+out.dataset.clicks+" active="+out.classList.contains("active");console.log("js-dom toggle n="+n);});document.getElementById("b").addEventListener("click",function(){var chips=document.querySelectorAll(".chip");out.textContent="querySelectorAll(.chip) matched "+chips.length+" elements";});document.getElementById("c").addEventListener("click",function(){n=0;out.classList.remove("active");out.dataset.clicks="0";out.textContent="Reset complete";});console.log("html-js-demo ready");`;
const prefersDark = () => {
  const forced = typeof document !== "undefined" && document.documentElement?.dataset?.theme;
  return forced === "dark" || forced === "light" ? forced === "dark" : typeof window !== "undefined" && !!window.matchMedia?.("(prefers-color-scheme: dark)").matches;
};

// Pure-Alien shell helpers: run in the given media module when it is loaded, else in the cold shell module.
export function urlBarWithWasm(mw, rawUrl, via = "", title = "") {
  const fn = "browser_media_url_bar_json", args = [rawUrl, via, title].map((x) => String(x || ""));
  const r = H.viaShell(mw, fn).callStrJson(fn, args) || { normalized: "", lock_state: "local", lock_title: "", tab_title: "New Tab", is_builtin_history: true };
  if (r.normalized.startsWith("aml:")) r.normalized = r.normalized.toLowerCase(); // Alien folds ASCII only
  return r;
}
export const homeHtml = () => sh("home", { dark: prefersDark() });
export function errorPageWithWasm(mw, url, heading, detail, code = "") {
  const fn = "browser_media_error_page", dark = prefersDark(), args = [url, heading, detail, code].map((x) => String(x || ""));
  return (mw?.e?.[fn] && mw.callStrText(fn, args, [dark ? 1 : 0], 4096, 65536)) || sh("coldError", { dark, url: args[0], heading: args[1], detail: args[2], code: args[3] });
}
export function streamPrepWithWasm(mw, raw, type, mode) {
  const fn = "browser_media_stream_prep", t = String(type || "");
  if (mode === 1 && !/^text\/plain/i.test(t)) return String(raw || "");
  const out = H.viaShell(mw, fn).callStrText(fn, [raw || "", t], [mode], 4096, 33554432);
  if (out === null && mode === 1) throw new Error("plain text could not be escaped"); // Never hand unescaped text to the HTML renderer.
  return out ?? (mode ? "0" : "");
}
export function planFetchWithWasm(mw, rawUrl) {
  const fn = "browser_media_plan_fetch_json", url = String(rawUrl || ""), plan = mw?.e?.[fn] ? mw.callStrJson(fn, [url]) : null;
  return plan?.ok ? plan : sh("plan", { url });
}
export function applyLibraryWithFallback(mw, stObj, incObj, delObj, maxBlob = 0) {
  const fn = "browser_media_library_apply_json";
  return H.viaShell(mw, fn).callStrJson(fn, [stObj, incObj, delObj].map((x) => (x ? H.wire(x) : "")), [256n, BigInt(maxBlob)]);
}
export function buildDevtoolsReportWithWasm(mw, input) {
  const fn = "browser_media_devtools_report_json";
  return H.viaShell(mw, fn).callStrJson(fn, [H.wire(input)]);
}
export function rekeyFormValsForGen(formVals, parseGen, mw = null) {
  if (!formVals || !Number.isInteger(parseGen) || parseGen < 0) return {};
  const fn = "browser_media_form_rekey_json", ks = Object.keys(formVals); // Only keys cross the boundary.
  const r = H.viaShell(mw, fn).callStrJson(fn, [H.wire(Object.fromEntries(ks.map((k, i) => [k, i])))], [BigInt(parseGen)]);
  return Object.fromEntries(Object.entries(r || {}).map(([k, i]) => [k, formVals[ks[i]]]));
}
export const anet5CspConnectAllowed = (targetUrl, baseOrigin = "", cspConnect = "'self'", mw = null) =>
  Boolean(mw?.e?.browser_media_csp_connect_ok && targetUrl && typeof targetUrl === "string" && mw.callStrRc("browser_media_csp_connect_ok", [targetUrl, String(baseOrigin || ""), String(cspConnect || "'self'")]) === 1);
const combinePageCspWithWasm = (headerCsp, html, mw) =>
  (mw?.e?.browser_media_combine_csp && mw.callStrText("browser_media_combine_csp", [String(headerCsp || ""), String(html || "")], [], 4096, 65536)) || String(headerCsp || "").trim() || "'self'";

// Network: bounded fetch, progressive BYOB streaming and the proxy race
async function timedFetch(url, parent, ms, opts, onResp, omitCreds = true) {
  const ctl = new AbortController(), onAbort = () => ctl.abort();
  if (parent?.aborted) ctl.abort(); else parent?.addEventListener("abort", onAbort, { once: true });
  const timer = setTimeout(onAbort, ms);
  try { return await onResp(await fetch(url, { ...(omitCreds ? { redirect: "follow", ...opts, credentials: "omit" } : opts), signal: ctl.signal })); }
  finally { clearTimeout(timer); parent?.removeEventListener("abort", onAbort); }
}

const ANET5_BYOB_VIEW_MAX = 65536, ANET5_BYOB_EMPTY_LIMIT = 32;
const ANET5_BYOB_OK = (() => {
  if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") return false;
  try { const rd = new ReadableStream({ type: "bytes", start(c) { c.close(); } }).getReader({ mode: "byob" }); rd.releaseLock(); return true; } catch { return false; }
})();

// Yield body chunks up to about `limit` bytes, cancelling when the consumer stops early. A BYOB chunk is valid until the next pull.
async function* bodyChunks(body, limit, byob) {
  let reader, buf = null, got = 0, empty = 0, ended = false;
  try { reader = body.getReader(byob ? { mode: "byob" } : undefined); } catch { byob = false; reader = body.getReader(); }
  try {
    while (got < limit) {
      if (byob && !buf?.byteLength) buf = new ArrayBuffer(ANET5_BYOB_VIEW_MAX);
      const r = byob ? await reader.read(new Uint8Array(buf, 0, Math.min(limit - got, buf.byteLength))) : await reader.read();
      if (byob && r.value?.buffer) buf = r.value.buffer;
      if (r.done) { ended = true; return; }
      if (r.value?.byteLength) { empty = 0; got += r.value.byteLength; yield r.value; }
      else if (++empty >= ANET5_BYOB_EMPTY_LIMIT) return;
      else await new Promise((res) => setTimeout(res, 0));
    }
  } finally {
    if (!ended) { try { await reader.cancel(); } catch {} }
    try { reader.releaseLock(); } catch {}
  }
}

function fetchTextStream(url, signal, ms, opts = {}, onChunk = null, wrapPlain = true, metaOut = null, readyMw = null) {
  return timedFetch(url, signal, ms, opts, async (resp) => {
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    if (metaOut) metaOut.csp = resp.headers.get("content-security-policy") || "";
    const type = resp.headers.get("content-type") || "", total = parseInt(resp.headers.get("content-length") || "0", 10) || 0;
    const fmt = (t) => (wrapPlain ? streamPrepWithWasm(readyMw, t, type, 1) : t), dec = new TextDecoder();
    let acc = "", received = 0, lastEmit = 0, emitCount = 0, hasNonWs = false;
    const add = (piece) => { hasNonWs ||= /\S/.test(piece); acc += piece; };
    if (typeof resp.body?.getReader !== "function") add(await resp.text());
    else for await (const chunk of bodyChunks(resp.body, MAX_DOC_BYTES, ANET5_BYOB_OK)) {
      received += chunk.byteLength; add(dec.decode(chunk, { stream: true }));
      const now = performance.now(), minGap = clamp(acc.length >> 7, 120, 600);
      if (onChunk && emitCount < 6 && hasNonWs && (acc.length >= 1024 || (emitCount === 0 && acc.length >= 320)) && (emitCount === 0 || now - lastEmit >= minGap)) {
        emitCount++; lastEmit = now; onChunk(fmt(acc), received, total);
      }
    }
    add(dec.decode());
    if (!hasNonWs) throw new Error("empty response");
    return fmt(acc);
  });
}
export async function readBoundedBytes(resp, maxBytes) {
  const chunks = []; let received = 0, off = 0;
  if (typeof resp.body?.getReader !== "function") {
    chunks.push(new Uint8Array(await resp.arrayBuffer())); received = chunks[0].length;
    if (received > maxBytes) throw new Error("bad size");
  } else for await (const chunk of bodyChunks(resp.body, Infinity, false)) {
    if ((received += chunk.byteLength) > maxBytes) throw new Error("too large");
    chunks.push(chunk);
  }
  if (!received) throw new Error("bad size");
  if (chunks.length === 1) return chunks[0];
  const out = new Uint8Array(received);
  for (const chunk of chunks) { out.set(chunk, off); off += chunk.byteLength; }
  return out;
}

const jinaCompileWithWasm = (raw, pageUrl, mw) =>
  mw?.e?.browser_media_jina_compile
    ? mw.callStrText("browser_media_jina_compile", [String(raw || ""), String(pageUrl || "")], [prefersDark() ? 1 : 0], 65536, 4194304)
    : null;

async function runAttempt(a, u, signal, onPartial, getMediaWasm = null, readyMw = null) {
  let mwReady = readyMw;
  const pageUrl = a.pageUrl || u.href, jina = a.kind === "jina", meta = { csp: "" };
  const wrap = (html, extra) => ({ html, via: a.via, themed: jina, effectiveUrl: a.downgradedUrl || null, ...extra });
  const mwP = jina && getMediaWasm ? getMediaWasm().then((w) => (mwReady = w)).catch(() => null) : null;
  const onChunk = onPartial ? (partial, received, total) => {
    const html = jina ? jinaCompileWithWasm(partial, pageUrl, mwReady) : streamPrepWithWasm(mwReady, partial, "", 0);
    if (html || !jina) onPartial(wrap(html, { received, total }));
  } : null;
  const raw = await fetchTextStream(a.url, signal, a.ms, a.opts || (a.cors ? { mode: "cors" } : {}), onChunk, !jina && !/\.aml(?:\?|#|$)/i.test(pageUrl), meta, mwReady);
  if (!jina) return wrap(raw, meta);
  const mw = await mwP;
  if (!mw) throw new Error("media wasm unavailable for Jina validation");
  const html = jinaCompileWithWasm(raw, pageUrl, mw);
  if (html) return wrap(html, meta);
  if (mw.e.browser_media_is_jina_error && mw.callStrRc("browser_media_is_jina_error", [String(raw || "")]) === 1) throw new Error("upstream TLS/connection error");
  return wrap(`<!doctype html><html><body><pre>${raw.replace(/&/g, "&amp;").replace(/</g, "&lt;")}</pre></body></html>`, meta);
}

const throwIfAborted = (signal) => { if (signal?.aborted) throw new DOMException("aborted", "AbortError"); };
async function fetchBoundedWithFallback(rawUrl, signal, maxBytes, directMs, proxyMs, mw = null, sizeErr = "too large") {
  let lastErr = null;
  for (const t of [{ via: "direct", url: rawUrl, ms: directMs, opts: { mode: "cors" } }, { via: "proxy:allorigins", url: planFetchWithWasm(mw, rawUrl).rawProxyUrl, ms: proxyMs, opts: {} }]) {
    throwIfAborted(signal);
    try {
      return await timedFetch(t.url, signal, t.ms, t.opts, async (resp) => {
        if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
        if ((parseInt(resp.headers.get("content-length") || "0", 10) || 0) > maxBytes) throw new Error(sizeErr);
        return { bytes: await readBoundedBytes(resp, maxBytes), via: t.via, type: (resp.headers.get("content-type") || "").toLowerCase() };
      });
    } catch (err) { if (signal?.aborted) throw err; lastErr = err; }
  }
  throw lastErr;
}

export async function fetchUrlHtml(rawUrl, signal, onPartial = null, getMediaWasm = null, getReadyMediaWasm = null) {
  const u = new URL(rawUrl), ready0 = getReadyMediaWasm?.() || null;
  let lastErr = null;
  for (const a of planFetchWithWasm(ready0, u.href).direct) {
    throwIfAborted(signal);
    try { return await runAttempt(a, u, signal, onPartial, getMediaWasm, ready0); } catch (err) { if (signal?.aborted) throw err; lastErr = err; }
  }
  const ready1 = getReadyMediaWasm?.() || null;
  return raceProxyAttempts(planFetchWithWasm(ready1, u.href).proxies, (a, sig, emit) => runAttempt(a, u, sig, emit, getMediaWasm, ready1), onPartial, signal, lastErr);
}

export function raceProxyAttempts(attempts, start, onPartial, signal, lastErr = null) {
  let claimed = null, settled = false, remaining = attempts.length, held = null;
  const ctls = attempts.map(() => new AbortController());
  return new Promise((resolve, reject) => {
    const finish = (fn, v) => { if (settled) return; settled = true; ctls.forEach((c) => c.abort()); signal?.removeEventListener("abort", onParentAbort); fn(v); };
    const onParentAbort = () => finish(reject, new DOMException("aborted", "AbortError"));
    if (signal) { if (signal.aborted) { onParentAbort(); return; } signal.addEventListener("abort", onParentAbort, { once: true }); }
    if (!remaining) return finish(reject, lastErr || new Error("network error"));
    attempts.forEach((a, idx) => {
      const emit = onPartial ? (info) => { if (!settled && (claimed ??= idx) === idx) onPartial(info); } : null;
      start(a, ctls[idx].signal, emit).then((res) => {
        if (claimed === null || claimed === idx) finish(resolve, res); else if (!settled) held ||= { res };
      }, (err) => {
        if (settled) return;
        if (claimed === idx) { claimed = null; if (held) return finish(resolve, held.res); }
        if (!--remaining) finish(reject, err || new Error("network error"));
      });
    });
  });
}

export async function runPool(jobs, n, signal) {
  let next = 0;
  await Promise.all(Array.from({ length: Math.max(0, Math.min(n, jobs.length)) }, async () => { while (next < jobs.length && !signal?.aborted) { try { await jobs[next++](); } catch {} } }));
}
export const imagePxBudget = (total) => Math.max(16384, Math.min(1048576, Math.floor(4194304 / Math.max(1, total))));
export const hasLiveFrame = (hasFrame, doc, wasm) => Boolean(hasFrame && doc && wasm?.frame?.ptr > 0);
export const resolveFollowHref = (navUrl, baseUrl) => {
  if (!navUrl) return null;
  const target = resolveHref(navUrl, baseUrl);
  return /^aml:/i.test(target) && !String(baseUrl || "").toLowerCase().startsWith("aml:") ? null : target;
};
export function resetFieldForNewHtml(state, nextSrc, closeFieldFn) {
  if (state.renderedSrc === nextSrc) return false;
  if (state.field) closeFieldFn(false);
  state.formVals = {}; state.renderedSrc = nextSrc; return true;
}
export const isUnknownControlReply = (reply) => Boolean(reply && reply.ok === false && reply.error === "unknown control");

// ---------------------------------------------------------------------------
// Browser shell
// ---------------------------------------------------------------------------

async function boot() {
  const $ = (id) => document.getElementById(id);
  const lsGet = (k) => { try { return localStorage.getItem(k); } catch { return null; } };
  const lsSet = (k, v) => { try { localStorage.setItem(k, v); } catch {} };
  const on = (el, map, opts) => { for (const [ev, fn] of Object.entries(map)) el.addEventListener(ev, fn, opts); };
  // View nodes from the shell module are [tag, class, text, [name, value, ...], children]. Text never becomes markup.
  const build = ([tag, cls, text, attrs = [], kids = []]) => {
    const el = document.createElement(tag);
    if (cls) el.className = cls;
    if (text != null) el.textContent = text;
    for (let i = 0; i < attrs.length; i += 2) el.setAttribute(attrs[i], attrs[i + 1]);
    el.append(...kids.map(build));
    return el;
  };
  // Apply [id, key, value] updates: "@attr", ".class" toggle, "%style", "kids", else a property.
  const ui = (ops) => {
    for (const [id, k, v] of ops || []) {
      const el = $(id), name = k.slice(1);
      if (k[0] === "@") { if (v === null) el.removeAttribute(name); else el.setAttribute(name, v); }
      else if (k[0] === ".") el.classList.toggle(name, v);
      else if (k[0] === "%") el.style[name] = v;
      else if (k === "kids") el.replaceChildren(...v.map(build));
      else if (el[k] !== v) el[k] = v;
    }
  };
  const press = (el, onFlag) => el.setAttribute("aria-pressed", String(!!onFlag));
  const E = Object.fromEntries([...document.querySelectorAll("[id]")].map((el) => [el.id.replace(/-(.)/g, (_, c) => c.toUpperCase()), el]));
  const {
    viewport, view: canvas, urlInput, omniDrop, urlLock: lock, speedBadge: badge, progress, scroller, hoverPill: pill, bootMsg, btnReload, btnReader, btnStar, btnTheme,
    libraryDrawer: drawerLibrary, drawerMarkup, drawerDevtools: drawerDev, markup, markupKind, tabs: tabsEl, findbar, findInput, fieldPill, fieldInput, fieldArea, subPill, audioPlay,
  } = E;
  const ctx = canvas.getContext("2d", { alpha: false }), progBar = progress.querySelector(".bar");
  const fontFiles = ["sans", "bold", "mono"].map((f) => `./fonts/${f}.ttf?v=${ASSET_VER}`);
  const getBuf = (u, ms = 30000) => timedFetch(u, null, ms, {}, (r) => (r.ok ? r.arrayBuffer() : null), false).catch(() => null);
  const wasmUrl = (name) => `./${name}.wasm?v=${ASSET_VER}`;
  const loadCold = async (name, exps) => H.tryCompileAndValidateWebWasm(await getBuf(wasmUrl(name)), exps);
  const bootShell = async () => H.bootShellWasm((await early.shell) || await getBuf(wasmUrl("alien_browser_shell")));

  const early = window.__alienV18Boot || window.__alienV17Boot || window.__alienV16Boot || {};
  const [earlyWeb, sansBuf, shellOk] = await Promise.all([early.wasm, early.sans || getBuf(fontFiles[0]), bootShell()]);
  let wasmProfile = "lean-web", cold = null;
  if (earlyWeb?.module && earlyWeb.instance && WebAssembly.Module.imports(earlyWeb.module).length === 0 &&
      H.REQUIRED_WEB_EXPORTS.every((k) => typeof earlyWeb.instance.exports[k] === "function")) cold = { mod: earlyWeb.module, inst: earlyWeb.instance };
  cold ||= await loadCold("alien_browser_web", H.REQUIRED_WEB_EXPORTS);
  if (!cold) { wasmProfile = "full"; cold = await loadCold("alien_browser", ["alien_wasm_alloc", "alien_wasm_free", "browser_render_web_rgba", "browser_os_status_json"]); }
  if (!cold || !shellOk) { bootMsg.textContent = `Could not load ${cold ? "./alien_browser_shell.wasm" : "./alien_browser_web.wasm or ./alien_browser.wasm"}`; return; }
  const fontBytes = [sansBuf ? new Uint8Array(sansBuf) : null, null, null];
  const loadFontSlot = (w, fn, slot, bytes) => (w.e[fn] && bytes ? w.withStrings([bytes], ([p, len]) => Number(w.e[fn](BigInt(slot), p.v, len))) : -1);
  let fontsLoaded = 0, mediaWasm = null, imgdecWasm = null, jsWasm = null;

  // Load a module on first use, once, and replace it after an out-of-memory trap or excessive growth.
  function makeLazyWasm(name, label, maxMem, validate, setRef, optional = false) {
    let inst = null, pending = null;
    const drop = () => { inst = pending = null; setRef(null); };
    return async () => {
      if (inst && inst.memoryBytes() < maxMem) return inst;
      if (inst) drop();
      return (pending ||= (async () => {
        showSubPill(`Loading ${label}...`, 2000);
        const cand = await validate(await getBuf(wasmUrl(name)));
        if (!cand) throw new Error(`Could not load or validate ${wasmUrl(name)}`);
        const w = new H.AlienWasm(cand.inst.exports);
        w.onFatal = () => { if (inst === w) drop(); };
        setRef(inst = w); return w;
      })().catch((err) => { pending = null; if (optional) return null; throw err; }));
    };
  }
  const loadShellWasm = makeLazyWasm("alien_browser_media", "alien_browser_media.wasm", RECYCLE_BYTES, H.tryCompileAndValidateMediaWasm,
    (w) => { mediaWasm = w; if (w) loadFontSlot(w, "browser_media_load_font", 0, fontBytes[0]); });
  const loadMediaWasm = () => (wasmProfile === "full" ? Promise.resolve(null) : loadShellWasm());
  const mediaOrNull = async () => mediaWasm || loadShellWasm().catch(() => null);
  const loadImgdecWasm = makeLazyWasm("alien_browser_imgdec", "64 MiB alien_browser_imgdec.wasm", 50331648,
    async (b) => (G.validateWasmMemoryCeiling(b, 1024, true)
      ? H.tryCompileAndValidateWebWasm(b, ["alien_wasm_alloc", "alien_wasm_free", "browser_imgdec_decode_image_rgba", "browser_imgdec_decode_data_uri_rgba", "browser_imgdec_inline_media_json"]) : null),
    (w) => { imgdecWasm = w; }, true);
  const loadJsWasm = makeLazyWasm("alien_browser_js", "alien_browser_js.wasm", RECYCLE_BYTES, H.tryCompileAndValidateJsWasm, (w) => { jsWasm = w; });

  function applyJsPayload(d, payloadObj, extra = {}, payload = JSON.stringify(payloadObj)) {
    const applied = W.e.browser_web_apply_js_state_json ? W.callStrJson("browser_web_apply_js_state_json", [payload]) : null;
    if (!applied?.ok) return null;
    Object.assign(d, { jsState: payloadObj.state || {}, jsLastApplyJson: payload, ...extra });
    if (Array.isArray(payloadObj.click_keys)) d.jsClickKeys = payloadObj.click_keys.slice();
    setContentH(applied.content_h); repaint(); updateDevtools();
    return applied;
  }

  // Fetch what a page script requested, after the media module filters URLs through the page CSP.
  async function fetchForPage(d, urls) {
    const mw = await loadShellWasm().catch(() => null), fetched = {};
    const filt = mw?.e?.browser_media_filter_csp_urls_json
      ? mw.callStrJson("browser_media_filter_csp_urls_json", [JSON.stringify(urls.slice(0, 8)), d.base || d.url || "", d.headerCsp || "", d.src || ""]) : null;
    for (const [rawUrl, resolvedUrl] of (filt?.ok && filt.urls) || []) {
      try { fetched[rawUrl] = fetched[resolvedUrl] = (await fetchTextStream(resolvedUrl, null, DIRECT_TIMEOUT_MS, { redirect: "error" }, null, false, null, mw)).slice(0, 65536); } catch {}
    }
    return fetched;
  }
  async function runLazyJsForDoc(d, clickKey = "", evSpec = "") {
    if (!d || d.kind !== "html" || !W.e.browser_web_apply_js_state_json) return null;
    const current = G.watchLoad(S, d); if (!current()) return null;
    try {
      const JW = await loadJsWasm();
      if (!current() || !JW?.e?.browser_js_exec_page_json) return null;
      const htmlStr = d.src || "", htmlBytes = H.boundedUtf8(htmlStr, MAX_DOC_BYTES), stateJson = JSON.stringify(d.jsState || {});
      if (!d.effectiveCsp) {
        d.effectiveCsp = htmlStr.toLowerCase().includes("content-security-policy") ? combinePageCspWithWasm(d.headerCsp || "", htmlStr, await loadShellWasm().catch(() => null)) : (d.headerCsp || "'self'");
        if (!current()) return null;
      }
      // Forward the Alien event envelope unchanged across the two isolated memories.
      const execJs = () => JW.callStrJson("browser_js_exec_page_json",
        [htmlBytes, d.base || d.url || "", stateJson, clickKey, evSpec, JSON.stringify(d.jsFetchCache || {}), d.effectiveCsp], [], true, true);
      let reply = execJs();
      if (reply?.value?.ok && reply.value.pending_fetches?.length) {
        const fetched = await fetchForPage(d, reply.value.pending_fetches);
        if (!current()) return null;
        if (Object.keys(fetched).length) { d.jsFetchCache = { ...(d.jsFetchCache || {}), ...fetched }; if (clickKey || evSpec || !d.jsBooted) reply = execJs(); }
      }
      return reply?.value?.ok && current() && applyJsPayload(d, reply.value, { jsBooted: true }, reply.wire) ? reply.value : null;
    } catch (err) { console.warn("lazy JS execution skipped:", err); return null; }
  }

  async function startWasm() {
    const inst = cold.inst || await WebAssembly.instantiate(cold.mod, {}); cold.inst = null;
    const w = new H.AlienWasm(inst.exports);
    fontsLoaded = [0, 1, 2].filter((slot) => loadFontSlot(w, "browser_load_font", slot, fontBytes[slot] || fontBytes[0]) === 0).length;
    w.onFatal = () => scheduleRecycle(true);
    return w;
  }
  let W = await startWasm(), recycling = null, recycledFor = null;
  setTimeout(async () => {
    const bufs = await Promise.all([getBuf(fontFiles[1]), getBuf(fontFiles[2])]);
    const up = bufs.filter((b, i) => { if (b) fontBytes[i + 1] = new Uint8Array(b); return b && loadFontSlot(W, "browser_load_font", i + 1, fontBytes[i + 1]) === 0; }).length;
    if (up && S.doc) repaint();
    if (up) window.__alienV18FidelityTs = window.__alienV17FidelityTs = window.__alienV16FidelityTs = performance.now();
  }, 0);
  function scheduleRecycle(force) {
    if (recycling || (!force && W.memoryBytes() < RECYCLE_BYTES) || (recycledFor && recycledFor === S.doc)) return;
    recycledFor = S.doc;
    recycling = startWasm().then((w) => { W = w; if (S.doc) { renderDoc(); restoreFormVals(); startSubresources(); } }).catch((e) => console.error(e)).finally(() => { recycling = null; });
  }

  const S = {
    doc: null, scrollY: 0, contentH: 0, stateN: 0, cssW: 1, cssH: 1, dprQ4: 16, phys: { w: 1, h: 1 }, back: [], fwd: [], nav: null, navSeq: 0,
    frames: [], lastFrameMs: 0, urlAudit: null, paintQueued: false, hoverQueued: null, formVals: {}, sub: null, subTimer: 0, field: null, fieldTimer: 0,
    renderedSrc: null, find: { open: false, q: "", matches: [], idx: 0, timer: 0 }, sel: { dragging: false, x0: 0, y0: 0, x1: 0, y1: 0, text: "", rects: [], suppressClick: false, raf: 0 },
    audio: { ctx: null, src: null, buf: null, playing: false }, audioGen: 0, hasFrame: false, zoom: 1.0, focusIdx: -1,
    library: { bookmarks: [], history: [], walBytes: 0, walValid: true },
  };
  const tabs = []; let active = null, tabSeq = 0, focusedNonTextCtl = null, lastRenderedDoc = null;

  // ----- chrome UI & painting -----

  const setProgress = (pct) => { progBar.style.width = `${clamp(pct, 0, 100)}%`; };
  const updateNavButtons = () => ui([["btn-back", "disabled", !S.back.length], ["btn-fwd", "disabled", !S.fwd.length]]);
  const syncScrollHeight = () => { E.scrollSpacer.style.height = `${Math.round(Math.max(S.cssH, S.contentH) * S.zoom)}px`; };
  const setContentH = (h) => { S.contentH = Math.max(S.cssH, h | 0); syncScrollHeight(); };
  const isHtmlOrPdfDoc = () => Boolean(S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf"));
  const canInput = () => !isHtmlOrPdfDoc() || G.canDispatchPageInput(S);
  const resetFocus = () => { S.focusIdx = -1; focusedNonTextCtl = null; closeField(false); };
  const showBootMsg = (text) => { bootMsg.hidden = false; bootMsg.textContent = text; };
  const setCursor = (c) => ui([["viewport", "%cursor", c], ["viewport", ".pointer", c === "pointer"], ["viewport", ".text", c === "text"]]);

  function setLoading(onFlag) {
    const label = onFlag ? "Stop" : "Reload";
    document.body.classList.toggle("loading", onFlag);
    ui([["btn-reload", "title", label], ["btn-reload", "@aria-label", label], ["progress", ".done", !onFlag]]);
    setProgress(onFlag ? 12 : 100);
    if (!onFlag) setTimeout(() => { progress.classList.remove("done"); if (!document.body.classList.contains("loading")) setProgress(0); }, 450);
  }
  function setUrlBar(url, via = "") {
    if (document.activeElement !== urlInput) urlInput.value = G.stripChromeBidi(url);
    const info = urlBarWithWasm(mediaWasm, url, via);
    lock.className = "lock " + info.lock_state; lock.title = info.lock_title;
  }
  function noteFrame(ms) {
    S.lastFrameMs = ms; S.frames.push(ms); if (S.frames.length > 120) S.frames.shift();
    badge.textContent = `${ms < 10 ? ms.toFixed(1) : Math.round(ms)} ms \u00b7 Wasm32`; badge.classList.toggle("fast", ms < 16);
  }
  function blit(srcWasm = W) {
    ctx.putImageData(srcWasm.frameImage(S.phys.w, S.phys.h), 0, 0);
    S.hasFrame = true; S.lastFrameWasm = srcWasm; S.lastFrameDoc = S.doc; drawOverlays(); bootMsg.hidden = true;
  }
  function drawOverlays() {
    const f = S.find, fresh = f.open && (f.contentRev === undefined || S.presentedContentRev === undefined || f.contentRev === S.presentedContentRev);
    const seen = (m) => { const top = m.fixed === true ? m.y : m.y - S.scrollY; return top + m.h > 0 && top < S.cssH && m.x + m.w > 0 && m.x < S.cssW; };
    const sel = S.sel.rects.filter(seen), matches = fresh ? f.matches.map((m, i) => (i === f.idx ? { ...m, active: true } : m)).filter(seen) : [];
    if (!isHtmlOrPdfDoc() || !(sel.length || matches.length)) return;
    ctx.save();
    ctx.lineWidth = Math.max(1, Math.round((S.phys.w / S.cssW) * 1.5)); ctx.strokeStyle = "rgba(230, 110, 0, 0.95)";
    for (const [x, y, w, h, kind] of sh("overlay", { sel, matches, scrollY: S.scrollY, cssW: S.cssW, cssH: S.cssH, ...S.phys }) || []) {
      ctx.fillStyle = ["rgba(26, 115, 232, 0.28)", "rgba(255, 214, 0, 0.30)", "rgba(255, 140, 0, 0.40)"][kind]; ctx.fillRect(x, y, w, h);
      if (kind === 2) ctx.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
    }
    ctx.restore();
  }
  const redrawOverlay = () => { const fw = S.lastFrameWasm || W; if (S.lastFrameDoc === S.doc && hasLiveFrame(S.hasFrame, S.doc, fw)) blit(fw); };
  const frameBytes = () => S.phys.w * S.phys.h * 4;
  const paintWeb = (retry) => W.call("browser_web_scroll_rgba", [S.scrollY, S.cssW, S.cssH, S.dprQ4], W.frame, frameBytes(), retry);
  const renderHtmlBuf = (base, htmlBytes, dark) => {
    const r = W.withStrings([base, htmlBytes], (u, h) => W.call("browser_render_web_rgba", [...u, ...h, S.cssW, S.cssH, S.dprQ4, S.scrollY, dark], W.frame, frameBytes(), false));
    return r.n <= -2 ? paintWeb(false) : r;
  };
  function syncWebMeta(d, updateFrame = false) {
    const meta = W.callJson("browser_web_meta_json", []);
    if (!meta?.ok) return null;
    S.contentH = Math.max(S.cssH, meta.content_h | 0);
    if (updateFrame) { S.presentedFrameId = meta.frame_id | 0; S.presentedContentRev = meta.content_rev | 0; S.frameInteractive = meta.frame_complete !== false; }
    if (d) { if (meta.title) d.title = meta.title; d.meta = meta; }
    return meta;
  }

  function renderPdf(d) {
    const dark = prefersDark() ? 1 : 0, lean = wasmProfile === "lean-web", host = lean ? mediaWasm : W;
    if (!host) {
      S.hasFrame = false; showBootMsg("Loading alien_browser_media.wasm...");
      loadMediaWasm().then(() => { if (S.doc === d) renderDoc(); }).catch((err) => {
        const msg = String(err?.message || "Media module load failed");
        if (S.doc === d) showBootMsg(`PDF error: ${msg}`);
        showSubPill(msg, 2200);
      });
      return null;
    }
    const info = host.callStrJson(lean ? "browser_media_load_pdf_json" : "browser_web_load_pdf_json", [d.url, d.pdfBytes.subarray(0, MAX_PDF_BYTES)], [S.cssW, S.cssH, dark]);
    if (info?.ok) { d.title = info.title || d.title || "PDF Document"; d.meta = info; S.contentH = Math.max(S.cssH, info.content_h | 0); }
    if (!lean) return paintWeb(true);
    if (!info?.ok || !info.html) return { n: -1, error: info?.error || "PDF decode failed" };
    const r = renderHtmlBuf("about:pdf", H.boundedUtf8(info.html, MAX_DOC_BYTES), dark); syncWebMeta(null);
    return r;
  }
  function renderHtml(d) {
    const base = d.base || d.url, dark = (d.themed || base.startsWith("aml:") || base.startsWith("about:")) && prefersDark() ? 1 : 0, html = H.boundedUtf8(d.src, MAX_DOC_BYTES);
    const r = renderHtmlBuf(base, html, dark); syncWebMeta(d, true);
    if (wasmProfile !== "lean-web") return r;
    if (d.jsBooted && d.jsLastApplyJson) {
      const applied = W.callStrJson("browser_web_apply_js_state_json", [d.jsLastApplyJson]);
      if (applied?.ok) { S.contentH = Math.max(S.cssH, applied.content_h | 0); return paintWeb(false); }
    } else if (!d.jsBooted && !d.streaming) {
      if (W.callStrRc("browser_web_has_scripts", [html]) !== 1) d.jsBooted = true;
      else if (!d.jsBooting) { d.jsBooting = true; runLazyJsForDoc(d).finally(() => { d.jsBooting = false; }); }
    }
    return r;
  }
  function renderDoc() {
    const d = S.doc; if (!d) return;
    if (d !== lastRenderedDoc) { lastRenderedDoc = d; resetFocus(); } else closeField(false);
    S.renderedSrc = d.kind === "html" ? d.src : null;
    const t0 = performance.now(), r = d.kind === "pdf" ? renderPdf(d) : d.kind === "html" ? renderHtml(d) : paintAml();
    if (r) { syncScrollHeight(); finishFrame(r, t0); scheduleRecycle(false); }
  }
  function paintAml() {
    const d = S.doc, src = H.boundedUtf8(d.src, MAX_AML_BYTES), TW = withFn("browser_render_aml_hidpi_rgba");
    S.contentH = S.cssH + AML_MAX_SCROLL;
    if (!TW) { loadMediaWasm().then(() => { if (S.doc === d) repaint(); }).catch(() => {}); return { n: 0, error: null }; }
    const r = TW.withStrings([src], (s) =>
      TW.call("browser_render_aml_hidpi_rgba", [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, prefersDark() ? 1 : 0, 0], TW.frame, frameBytes(), true));
    return Object.assign(r, { srcWasm: TW });
  }
  // The full module carries the AML and search exports itself. The lean one borrows them from the media module.
  const withFn = (fn) => [W, mediaWasm].find((w) => w?.e?.[fn]) || null;
  function repaint() {
    if (!S.doc) return;
    const t0 = performance.now(), r = isHtmlOrPdfDoc() ? paintWeb(true) : paintAml();
    if (isHtmlOrPdfDoc() && r.n === -1 && !r.error) return renderDoc();
    finishFrame(r, t0);
  }
  // Adopt the frame identity the module just painted. Only a complete, validly numbered frame accepts input.
  function adoptFrame() {
    const m = W.callJson("browser_web_meta_json", []), atomic = typeof W.e.browser_web_prepare_commit_frame === "function";
    const next = G.validFrameId(S.presentedFrameId) && S.presentedFrameId < 2147483647 ? S.presentedFrameId + 1 : 1, fid = atomic ? m?.frame_id : next;
    const ok = Boolean(m?.ok && G.validFrameId(fid) && (atomic ? m.frame_complete === true : m.frame_complete !== false));
    if (ok || (m?.ok && !atomic)) S.presentedContentRev = Number.isSafeInteger(m.content_rev) && m.content_rev >= 0 ? m.content_rev : 0;
    S.presentedFrameId = ok ? fid : 0; S.frameInteractive = ok;
    return ok;
  }
  function finishFrame(r, t0) {
    const ms = performance.now() - t0;
    if (r.n === frameBytes()) {
      const paint = () => blit(r.srcWasm || W); let committed = true; S.blitInFlight = true;
      try { if (isHtmlOrPdfDoc() && adoptFrame()) committed = G.atomicHostCommitFrame(W, S.presentedFrameId, paint); else paint(); } finally { S.blitInFlight = false; }
      if (!committed) { S.presentedFrameId = 0; S.frameInteractive = false; }
      canvas.style.visibility = committed ? "visible" : "hidden";
      noteFrame(ms);
    } else { S.frameInteractive = false; if (r.error) showBootMsg(`Render error: ${r.error}`); }
    const safeTitle = G.stripChromeBidi(S.doc?.title || "");
    document.title = safeTitle ? `${safeTitle} - AlienBrowser` : "AlienBrowser";
    updateTabLabel(); updateStarButton(); updateDevtools();
  }
  const requestPaint = () => { if (!S.paintQueued) { S.paintQueued = true; requestAnimationFrame(() => { S.paintQueued = false; repaint(); }); } };
  const setScrollY = (y) => {
    const ny = Math.round(clamp(y, 0, Math.max(0, S.contentH - S.cssH)));
    if (ny !== S.scrollY) { S.scrollY = ny; positionField(); requestPaint(); }
    return ny;
  };
  function scrollTo(y) {
    const targetTop = Math.round(Math.round(clamp(y, 0, Math.max(0, S.contentH - S.cssH))) * S.zoom);
    if (Math.round(scroller.scrollTop) !== targetTop) scroller.scrollTop = targetTop;
    setScrollY(y);
  }
  const scrollToMatch = (y, h) => { if (y < S.scrollY + 8 || y + h > S.scrollY + S.cssH - 8) scrollTo(y - Math.floor(S.cssH / 3)); };
  const setZoom = (nextZoom) => {
    const z = Math.round(clamp(nextZoom, ZOOM_MIN, ZOOM_MAX) * 100) / 100;
    if (z !== S.zoom) { S.zoom = z; resize(); showSubPill(`Zoom: ${Math.round(S.zoom * 100)}%`, 1400); }
  };
  function resize() {
    const view = sh("viewport", { w: scroller.clientWidth || viewport.clientWidth, h: viewport.clientHeight, zoom: S.zoom, dpr: window.devicePixelRatio || 1 });
    if (!view) return;
    const { rawW, rawH, ...dims } = view;
    const { cssW, cssH, dprQ4, phys } = dims, width = `${rawW}px`, height = `${rawH}px`;
    if (cssW === S.cssW && cssH === S.cssH && dprQ4 === S.dprQ4 && canvas.width === phys.w && canvas.style.width === width && canvas.style.height === height) return;
    Object.assign(S, dims, { hasFrame: false }); Object.assign(canvas, { width: phys.w, height: phys.h }); Object.assign(canvas.style, { width, height });
    if (S.doc?.kind === "pdf") { renderDoc(); scrollTo(S.scrollY); }
    else if (S.doc?.kind === "html") { repaint(); syncWebMeta(null); syncScrollHeight(); scrollTo(S.scrollY); }
    else if (S.doc) requestPaint();
    positionField();
  }
  new ResizeObserver(resize).observe(viewport);
  const watchDpr = () => window.matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`).addEventListener("change", () => { watchDpr(); resize(); }, { once: true });
  watchDpr(); resize();

  // ----- navigation -----

  const snapshot = () => (S.doc ? { ...S.doc, scrollY: S.scrollY, stateN: S.stateN, formVals: { ...S.formVals }, formValsSrc: S.doc.src } : null);
  // Describe a failure page. The shell module owns the wording for each kind.
  function errDoc(url, kind, code = "") {
    const { heading, detail, code: shown, via, title, base } = sh("errDoc", { url, kind, code }) || { via: "error" };
    return { kind: "html", url, title, base, via, themed: true, errMeta: [url, heading, detail, shown], src: errorPageWithWasm(mediaWasm, url, heading, detail, shown) };
  }
  async function resolveBuiltinDoc(url, kind, loadAudio = true) {
    if (kind === "home" || kind === "html-js-demo") return { doc: { kind: "html", url, src: kind === "home" ? homeHtml() : sh("jsDemo", { dark: prefersDark(), script: JS_DEMO_SCRIPT }), title: "", via: "builtin" } };
    if (kind === "not-found") return { doc: errDoc(url, kind) };
    const mw = await loadShellWasm().catch(() => null), r = mw?.callStrJson("browser_media_builtin_resolve_json", [url], [prefersDark() ? 1 : 0]);
    const pdfBytes = r?.need_pdf ? mw.callRawBytes("browser_media_sample_pdf", [], mw.json, 4096, 65536) : null;
    if (!r?.ok || (r.need_pdf && !pdfBytes)) return { doc: errDoc(url, "media") };
    if (pdfBytes) return { doc: { kind: "pdf", url, pdfBytes, title: r.title, via: "builtin" } };
    return { doc: { kind: r.kind, url, src: r.src, title: r.title || "", via: "builtin", themed: !!r.themed }, wav: r.need_wav && loadAudio ? mw.callRawBytes("browser_media_demo_wav", [], mw.json, 65536, 131072) : null };
  }
  const refreshPanels = () => { startSubresources(); if (S.find.open) runFind(false); if (!drawerMarkup.hidden) syncMarkup(true); };
  function show(doc, scrollY = 0, stateN = 0) {
    abortSubresources(); closeAudio(); clearSelection(false); resetFocus(); press(btnReader, doc.readerOn);
    doc.loadGen = (doc.loadGen || 0) + 1;
    Object.assign(S, { doc, formVals: { ...doc.formVals }, scrollY, stateN, contentH: S.cssH });
    syncScrollHeight(); scroller.scrollTop = Math.round(scrollY * S.zoom); setUrlBar(doc.url, doc.via);
    try { W.e.browser_web_clear_subresources?.(); } catch {}
    renderDoc(); restoreFormVals(); updateStarButton();
    if (scrollY) scrollTo(scrollY);
    refreshPanels();
    const qs = new URLSearchParams(location.search); qs.delete("proxy");
    if (doc.url === HOME_URL || doc.via === "local-pdf") qs.delete("url"); else qs.set("url", doc.url);
    history.replaceState(null, "", qs.toString() ? `?${qs}` : location.pathname);
  }
  const pushHistory = (prev) => { if (prev) { S.back.push(prev); S.fwd = []; } updateNavButtons(); };
  async function navigate(raw, { push = true } = {}) {
    const url = urlBarWithWasm(mediaWasm, raw).normalized; if (!url) return;
    S.nav?.abort();
    const ctl = new AbortController(), seq = ++S.navSeq, prev = snapshot(), biKind = sh("builtin", { url }), t0 = performance.now();
    S.nav = ctl; S.hostRealmEpoch = (S.hostRealmEpoch || 0) + 1; let pushed = false;
    const current = () => seq === S.navSeq && !ctl.signal.aborted;
    const commit = (doc) => {
      if (!current()) return;
      if (!pushed) { pushHistory(push && prev); pushed = true; }
      show(doc);
      if (doc.via !== "error" && doc.via !== "blocked" && !doc.streaming) recordHistory(doc.url, tabTitle(doc));
    };
    // Swap in later content of the page already shown, keeping history and scroll state.
    const replace = (doc) => { resetFieldForNewHtml(S, doc.kind === "html" ? doc.src : null, closeField); S.doc = doc; setUrlBar(doc.url, doc.via); renderDoc(); };
    const commitPdf = (u, pdfBytes, via) => commit({ kind: "pdf", url: u, pdfBytes, title: u.split("/").pop() || "PDF", via, fetchMs: performance.now() - t0 });
    pill.classList.remove("show"); setUrlBar(url, biKind ? "builtin" : "loading");
    if (biKind) {
      setLoading(false); S.nav = null;
      S.urlAudit = { ok: true, canonical: url, origin: url.startsWith("about:") ? "about:" : "aml://", builtin: true };
      const res = await resolveBuiltinDoc(url, biKind);
      if (!current()) return;
      commit(res.doc);
      if (res.wav) decodeAndLoadWav(res.wav, "440 Hz C-Major Chime (about:audio)").catch(() => {});
      return;
    }
    const audit = S.urlAudit = W.callStrJson("browser_audit_url_json", [url]);
    if (!audit?.ok) { setLoading(false); S.nav = null; commit(errDoc(url, "blocked", audit?.error)); return; }
    const canonical = audit.canonical || url;
    const fetchPdf = (u) => fetchBoundedWithFallback(u, ctl.signal, MAX_PDF_BYTES, DIRECT_TIMEOUT_MS, PROXY_TIMEOUT_MS, mediaWasm, "PDF exceeds 4 MiB limit");
    setLoading(true);
    try {
      if (isPdfUrlOrType(canonical, "")) { const { bytes, via } = await fetchPdf(canonical); commitPdf(canonical, bytes, via); return; }
      const onPartial = ({ html, via, themed, effectiveUrl, received, total }) => {
        if (!current()) return;
        setProgress(18 + (total > 0 ? Math.min(72, Math.round((received / total) * 72)) : Math.min(68, Math.round(Math.log2(1 + received / 1024) * 11))));
        badge.textContent = `${Math.max(1, Math.round(received / 1024))} KB\u2026`;
        const finalUrl = effectiveUrl || canonical;
        if (html.startsWith("%PDF-") || isAmlDoc(finalUrl, html)) return;
        (pushed ? replace : commit)({ kind: "html", url: finalUrl, src: html, title: "", via, themed, streaming: true });
      };
      const { html, via, themed, effectiveUrl, csp } = await fetchUrlHtml(canonical, ctl.signal, onPartial, loadShellWasm, () => mediaWasm);
      if (!current()) return;
      const finalUrl = effectiveUrl || canonical;
      if (html.startsWith("%PDF-")) { commitPdf(finalUrl, (await fetchPdf(finalUrl).catch(() => null))?.bytes || TE.encode(html), via); return; }
      const doc = { kind: isAmlDoc(finalUrl, html) ? "aml" : "html", url: finalUrl, src: html, title: "", via, themed, headerCsp: csp || "", fetchMs: performance.now() - t0 };
      if (!pushed) { commit(doc); return; }
      const keepY = S.scrollY; replace(doc); recordHistory(doc.url, tabTitle(doc));
      if (keepY) scrollTo(keepY);
      refreshPanels();
    } catch (err) { commit(errDoc(canonical, "network", String(err?.message || err))); }
    finally { if (seq === S.navSeq) { setLoading(false); S.nav = null; } }
  }
  const cancelNav = () => { S.navSeq++; S.nav?.abort(); S.nav = null; setLoading(false); };
  const stepHistory = (from, to) => {
    if (!from.length) return;
    cancelNav(); const cur = snapshot(); if (cur) to.push(cur);
    const e = from.pop(); updateNavButtons(); show(e, e.scrollY || 0, e.stateN || 0);
  };
  const goBack = () => stepHistory(S.back, S.fwd), goForward = () => stepHistory(S.fwd, S.back);
  const reload = () => {
    if (document.body.classList.contains("loading")) { cancelNav(); return; }
    if (S.doc && !S.doc.live && /^(?:https?:|aml:\/\/|about:)/.test(S.doc.url || "")) navigate(S.doc.url, { push: false });
    else if (S.doc) show(S.doc, S.scrollY, S.stateN);
  };

  // ----- pointer, keyboard & omnibox -----

  const localPoint = (ev) => {
    const r = canvas.getBoundingClientRect();
    return G.localDevPointFromRect(ev.clientX, ev.clientY, r, canvas.width, canvas.height, S.zoom, [r, scroller.getBoundingClientRect()]);
  };
  function followLink(navUrl, inNewTab = false) {
    if (!navUrl) return false;
    if (navUrl.startsWith("#")) { scrollTo(0); return true; }
    const target = resolveFollowHref(navUrl, S.doc.url);
    if (!target) return false;
    if (inNewTab && tabs.length < MAX_TABS) newTab(target); else navigate(target);
    return true;
  }
  const clearSelection = (repaintNow = true) => { if (S.sel.text || S.sel.rects.length) { S.sel.text = ""; S.sel.rects = []; if (repaintNow) redrawOverlay(); } };

  async function click(pt, inNewTab = false) {
    const d = S.doc; if (!d || !pt.inside) return;
    if (!isHtmlOrPdfDoc()) {
      const TW = withFn("browser_aml_hidpi_click_json");
      const r = TW?.callStrJson("browser_aml_hidpi_click_json", [H.boundedUtf8(d.src, MAX_AML_BYTES)], [S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, pt.x, pt.y]);
      if (r?.ok && !followLink(r.nav_url) && r.state_n !== S.stateN) { S.stateN = r.state_n; repaint(); }
      return;
    }
    if (S.frameInteractive === false) return;
    const r = S.presentedFrameId > 0 && W.e.browser_web_click_dev_json
      ? W.callJson("browser_web_click_dev_json", [S.presentedFrameId, pt.ix, pt.iy], false)
      : W.callJson("browser_web_click_json", [pt.x, pt.y, S.scrollY], false);
    if (!r?.ok) return;
    if (r.needs_js && r.hit_id && wasmProfile === "lean-web") {
      const tok = { deadlineMs: performance.now() + 100, navSeq: S.navSeq | 0, inc: S.hostRealmEpoch || 1, consumed: false };
      const applied = await runLazyJsForDoc(d, r.hit_id, "click");
      if (S.doc !== d || !applied?.ok || applied.default_prevented || !G.v17CheckClickToken(tok, performance.now(), S.navSeq | 0, S.hostRealmEpoch || 1)) return;
    }
    if (followLink(r.nav_url, inNewTab) || handleControlClick(r) || !r.changed) return;
    if (r.title) d.title = r.title;
    setContentH(r.content_h);
    const maxY = Math.max(0, S.contentH - S.cssH); if (S.scrollY > maxY) S.scrollY = scroller.scrollTop = maxY;
    repaint();
  }
  function hover(x, y) {
    const info = W.e.browser_web_hover_info_json;
    const r = !isHtmlOrPdfDoc() ? null : info ? W.callJson("browser_web_hover_info_json", [x, y + S.scrollY]) : W.callJson("browser_web_hover_json", [x, y, S.scrollY]);
    const href = r?.href ? resolveHref(r.href, S.doc.url) : "";
    setCursor((info ? r?.cursor : (r?.interactive || href) && "pointer") || "default");
    if (href) pill.textContent = G.stripChromeBidi(href);
    pill.classList.toggle("show", !!href);
  }
  function updateDragSelect() {
    S.sel.raf = 0; if (!isHtmlOrPdfDoc() || !W.e.browser_web_select_text_json) return;
    const r = W.callJson("browser_web_select_text_json", [S.sel.x0, S.sel.y0, S.sel.x1, S.sel.y1]);
    S.sel.text = r?.text || ""; S.sel.rects = r?.rects || []; redrawOverlay();
  }
  scroller.addEventListener("scroll", () => setScrollY(scroller.scrollTop / S.zoom), { passive: true });
  const endDrag = () => { S.sel.dragging = false; };
  on(canvas, {
    pointerdown: (ev) => {
      if (ev.pointerType !== "mouse" || ev.button !== 0 || !G.canDispatchPageInput(S) || !isHtmlOrPdfDoc()) return;
      const p = localPoint(ev), y = p.y + S.scrollY;
      Object.assign(S.sel, { dragging: true, suppressClick: false, x0: p.x, y0: y, x1: p.x, y1: y });
    },
    pointerup: endDrag, pointercancel: endDrag,
    click: (ev) => {
      if (S.sel.suppressClick) { S.sel.suppressClick = false; return; }
      if (canInput()) { clearSelection(true); click(localPoint(ev), ev.ctrlKey || ev.metaKey); }
    },
    auxclick: (ev) => { if (ev.button === 1 && canInput()) { ev.preventDefault(); click(localPoint(ev), true); } },
    pointermove: (ev) => {
      if (ev.pointerType !== "mouse" || !canInput()) return;
      const p = localPoint(ev), py = p.y + S.scrollY;
      if (!S.sel.dragging) {
        if (!S.hoverQueued) requestAnimationFrame(() => { const q = S.hoverQueued; S.hoverQueued = null; hover(q.x, q.y); });
        S.hoverQueued = p;
      } else if (Math.hypot(p.x - S.sel.x0, py - S.sel.y0) > 6) {
        Object.assign(S.sel, { suppressClick: true, x1: p.x, y1: py }); S.sel.raf ||= requestAnimationFrame(updateDragSelect);
      }
    },
    pointerleave: () => { endDrag(); pill.classList.remove("show"); setCursor("default"); },
  });
  async function openDroppedPdf(file) {
    const bytes = file.size > MAX_PDF_BYTES ? null : new Uint8Array(await file.arrayBuffer());
    if (!bytes || bytes.length > MAX_PDF_BYTES) { showSubPill("PDF exceeds 4 MiB limit", 2000); return; }
    if (!isPdfBytes(bytes) && !/\.pdf$/i.test(file.name)) { showSubPill("Drop a .pdf file to open zero-cap", 1800); return; }
    cancelNav(); pushHistory(snapshot());
    show({ kind: "pdf", url: `file://${file.name}`, pdfBytes: bytes, title: file.name, via: "local-pdf" });
  }
  // Offer a key to the focused page control. Returns the module's reply.
  const sendKey = (ev) => (W.e.browser_web_key_json && S.doc?.kind === "html" ? W.callStrJson("browser_web_key_json", [ev.key], [ev.shiftKey ? 1n : 0n]) : null);
  on(viewport, {
    dragover: (ev) => { if (Array.from(ev.dataTransfer?.types || []).includes("Files")) { ev.preventDefault(); viewport.classList.add("drop-active"); } },
    dragleave: (ev) => { if (!viewport.contains(ev.relatedTarget)) viewport.classList.remove("drop-active"); },
    drop: (ev) => {
      ev.preventDefault(); viewport.classList.remove("drop-active");
      const file = ev.dataTransfer?.files?.[0]; if (file) openDroppedPdf(file).catch(() => showSubPill("Could not read dropped PDF", 1800));
    },
    keydown: (ev) => {
      if (ev.target === fieldInput || ev.target === fieldArea || !canInput()) return;
      if (!ev.ctrlKey && !ev.metaKey && !ev.altKey) {
        if ((ev.key === "Enter" || ev.key === " ") && focusedNonTextCtl) { ev.preventDefault(); if (sendKey(ev)?.changed) repaint(); return; }
        if (ev.key === "Tab") {
          const kr = sendKey(ev);
          if (kr?.ok && kr.changed) { ev.preventDefault(); S.v13FocusedId = kr.focused_id || ""; repaint(); return; }
          if (focusNextControl(ev.shiftKey ? -1 : 1)) { ev.preventDefault(); return; }
        }
        if (S.v13FocusedId && (ev.key === "Enter" || ev.key === "Backspace" || ev.key.length === 1) && sendKey(ev)?.changed) { ev.preventDefault(); repaint(); return; }
      }
      const to = sh("pageKey", { key: ev.key, shift: ev.shiftKey, scrollY: S.scrollY, cssH: S.cssH, contentH: S.contentH });
      if (to) { if (to[1]) ev.preventDefault(); scrollTo(to[0]); }
    },
  });
  function focusNextControl(dir) {
    if (!isHtmlOrPdfDoc() || !W.e.browser_web_focus_next_json) return false;
    const prevIdx = S.focusIdx, r = W.callJson("browser_web_focus_next_json", [prevIdx, dir]);
    focusedNonTextCtl = null;
    if (!r?.ok || r.action !== "focus" || !r.ctl) return false;
    const nextIdx = r.index | 0, total = r.count | 0;
    if (total > 0 && prevIdx >= 0 && (dir > 0 ? nextIdx <= prevIdx : nextIdx >= prevIdx)) { S.focusIdx = -1; closeField(true); return false; }
    S.focusIdx = nextIdx; scrollToMatch(r.y | 0, Math.max(24, r.h | 0));
    if (sh("control", { kind: r.kind, info: r })?.act === "open") { openField(r, r.kind); return true; }
    focusedNonTextCtl = r; closeField(true); repaint(); showSubPill(`Focus: ${r.name || r.ctl || r.kind} (${nextIdx + 1}/${total}) - Enter/Space to activate`, 1600);
    return true;
  }
  const copySelection = () => { const done = () => showSubPill("Copied", 1400); if (navigator.clipboard?.writeText) navigator.clipboard.writeText(S.sel.text).then(done, done); else done(); };
  const HOTKEYS = {
    copy: copySelection, address: () => { urlInput.focus(); urlInput.select(); }, find: () => openFind(), newTab: () => newTab(), closeTab: () => closeTab(active), back: goBack, forward: goForward,
    zoomIn: () => setZoom(S.zoom + ZOOM_STEP), zoomOut: () => setZoom(S.zoom - ZOOM_STEP), zoomReset: () => setZoom(1.0),
  };
  document.addEventListener("keydown", (ev) => {
    const mod = ev.ctrlKey || ev.metaKey; if (!mod && !ev.altKey) return;
    const cmd = sh("hotkey", { key: ev.key, mod, alt: ev.altKey, editing: /^(?:INPUT|TEXTAREA)$/.test(ev.target?.tagName), selection: !!S.sel.text, tabs: tabs.length });
    if (cmd) { ev.preventDefault(); HOTKEYS[cmd](); }
  });

  const omniState = { hits: [], idx: -1, timer: 0, query: "" };
  const setOmni = (patch) => { Object.assign(omniState, patch); ui(sh("omni", omniState)); };
  const closeOmniDrop = () => { clearTimeout(omniState.timer); setOmni({ hits: [], idx: -1, query: "" }); };
  const goFromOmni = (url) => { closeOmniDrop(); navigate(url); urlInput.blur(); viewport.focus({ preventScroll: true }); };
  async function runOmniboxSearch() {
    const q = urlInput.value.trim(); if (!q) { closeOmniDrop(); return; }
    const native = W.e.browser_omnibox_search_json, host = native ? W : await mediaOrNull();
    if (!host || urlInput.value.trim() !== q) { closeOmniDrop(); return; }
    const corpus = H.shText("omniCorpus", { docs: !!native, bookmarks: S.library.bookmarks, history: S.library.history, tabs: tabs.map((t) => [t.doc?.url || "", t.doc?.title || ""]) });
    const hits = host.callStrJson(native ? "browser_omnibox_search_json" : "browser_media_omnibox_host_json", [corpus, H.boundedUtf8(q, 256)]);
    setOmni({ query: q, hits: Array.isArray(hits) ? hits.slice(0, 8) : [], idx: -1 });
  }
  E.urlForm.addEventListener("submit", (ev) => {
    ev.preventDefault();
    const hit = omniState.query === urlInput.value.trim() ? omniState.hits[omniState.idx] : null;
    goFromOmni(hit ? hit.url : urlInput.value);
  });
  omniDrop.addEventListener("click", (ev) => {
    const row = ev.target.closest(".omni-item"); if (!row) return;
    const url = omniState.hits[[...omniDrop.children].indexOf(row)]?.url || "";
    ev.preventDefault(); urlInput.value = url; goFromOmni(url);
  });
  on(urlInput, {
    focus: () => setTimeout(() => urlInput.select(), 0), input: () => { closeOmniDrop(); omniState.timer = setTimeout(runOmniboxSearch, 35); },
    keydown: (ev) => {
      const n = omniState.hits.length, step = { ArrowDown: 1, ArrowUp: n - 1 }[ev.key];
      if (n && step !== undefined) { ev.preventDefault(); setOmni({ idx: (omniState.idx + step) % n }); }
      else if (ev.key === "Escape" && n) { ev.preventDefault(); closeOmniDrop(); }
      else if (ev.key === "Escape" && S.doc) { urlInput.value = S.doc.url; urlInput.blur(); }
    },
    blur: (ev) => { if (!omniDrop.contains(ev.relatedTarget)) { setTimeout(closeOmniDrop, 180); if (S.doc && !urlInput.value.trim()) urlInput.value = S.doc.url; } },
  });
  // Open or close a side drawer. Narrow windows show one at a time.
  const DRAWERS = [[drawerMarkup, E.btnMarkup], [drawerDev, E.btnDevtools], [drawerLibrary, E.btnLibrary]];
  const toggleDrawer = (drawer) => {
    const open = drawer.hidden;
    for (const [el, btn] of DRAWERS) if (el === drawer || (open && window.innerWidth <= 720 && !el.hidden)) { el.hidden = el !== drawer || !open; press(btn, !el.hidden); }
    return open;
  };
  const resetJsDocState = (d) => Object.assign(d, { jsState: {}, jsFetchCache: {}, jsLastApplyJson: null, jsClickKeys: [], jsBooted: false, jsBooting: false });

  // ----- Reader Mode, Reader AI & Persistent Library -----

  // A result belongs to one document, navigation and load generation.
  const stillCurrent = (d, seq = S.navSeq, live = G.watchLoad(S, d)) => () => S.navSeq === seq && live();
  async function extractReaderHtml(src, title) {
    if (W.e.browser_web_reader_mode_json) return W.callJson("browser_web_reader_mode_json", []);
    return (await mediaOrNull())?.callStrJson("browser_media_reader_mode_json", [H.boundedUtf8(src, 2097152), H.boundedUtf8(title || "Reader", 1024)], [S.cssW, prefersDark() ? 1 : 0]) || null;
  }
  async function toggleReaderMode() {
    resetFocus(); const d = S.doc;
    if (d?.kind !== "html") { showSubPill("Reader Mode is available on HTML pages", 1600); return; }
    if (d.readerOn) {
      const { scrollY, ...orig } = d.readerOrig;
      Object.assign(resetJsDocState(d), orig, { readerOn: false, readerOrig: null, loadGen: (d.loadGen || 0) + 1 });
      press(btnReader, false); renderDoc(); scrollTo(scrollY); startSubresources(); showSubPill("Original page restored", 1400); return;
    }
    const current = stillCurrent(d), r = await extractReaderHtml(d.src, d.title);
    if (!current()) return;
    if (!r?.ok || !r.html) { showSubPill("Reader Mode unavailable on this page", 1800); return; }
    abortSubresources();
    try { jsWasm?.e?.browser_js_realm_reset_v15?.(); W.e.browser_web_clear_subresources?.(); } catch {}
    const { src, title, themed, url, base } = d;
    Object.assign(resetJsDocState(d), {
      loadGen: (d.loadGen || 0) + 1, readerOn: true, readerOrig: { src, title, themed, url, base, scrollY: S.scrollY },
      src: r.html, title: r.title ? `${r.title} (Reader)` : title, themed: true, base: "about:reader",
    });
    press(btnReader, true); S.scrollY = scroller.scrollTop = 0; renderDoc();
    const mins = r.est_read_min ?? Math.ceil((r.est_read_sec || 0) / 60);
    showSubPill(r.hud_text || `Reader Mode \u00b7 ${r.word_count ?? r.words ?? 0} words${mins > 0 ? ` \u00b7 ~${mins} min read` : ""}`, 2000);
  }

  let persistPromise = null, alienFsQueue = Promise.resolve(), alienFsHydrated = false, readerAiModPromise = null;
  const ensureAlienFsPersist = () => (persistPromise ||= Promise.all([import(`./browser_persist_alienfs.mjs?v=${ASSET_VER}`), loadShellWasm()])
    .then(([m, mw]) => m.createAlienFsPersist("alien_browser_state", mw)).catch(() => null));
  const parseJsonPayload = (u8) => { try { return u8 ? JSON.parse(TD.decode(u8)) : null; } catch { return null; } };
  const importLegacyWal = (b64) => withFn("browser_storage_import_wal")?.callStrJson("browser_storage_import_wal", [bytesFromBase64(b64), WAL_SALT]);
  const hasPersistedLibraryFlag = () => lsGet(V14_KEY) === "1" || !!lsGet(WAL_STORAGE_KEY);
  const isExternal = (u) => !urlBarWithWasm(mediaWasm, u).is_builtin_history;
  const bytesToBase64 = (u8) => { let bin = ""; for (let i = 0; i < u8.length; i += 0x8000) bin += String.fromCharCode(...u8.subarray(i, i + 0x8000)); return btoa(bin); };
  const checkLibAction = (a) => {
    if (a === "full") showSubPill("Bookmark limit (256) reached", 1800); else if (a === "too_long") showSubPill("URL too long for ADML v1 WAL (>4000 B)", 1800);
    return a !== "full" && a !== "too_long";
  };
  const setLib = (m, walBytes = S.library.walBytes, walValid = S.library.walValid) => { if (m?.ok) S.library = { bookmarks: m.bookmarks, history: m.history, walBytes, walValid: !!walValid }; return !!m?.ok; };
  // Merge a stored library under the live one, or apply `delta` on top of the stored one.
  const mergeLib = (obj, maxB = 0) => (Array.isArray(obj?.bookmarks) ? applyLibraryWithFallback(mediaWasm, S.library, obj, null, maxB) : null);
  const deltaLib = (disk, delta, maxB = 0) => applyLibraryWithFallback(mediaWasm, Array.isArray(disk?.bookmarks) ? disk : S.library, null, delta, maxB);

  async function hydrateAlienFs() {
    if (alienFsHydrated) return;
    const legacy = lsGet(WAL_STORAGE_KEY), be = hasPersistedLibraryFlag() && await ensureAlienFsPersist();
    try {
      const fr = be ? await be.load() : null;
      if (fr?.payload) setLib(mergeLib(parseJsonPayload(fr.payload)), fr.payload.byteLength, be.durable);
      else if (be && legacy) {
        const mig = mergeLib(importLegacyWal(legacy), 262112);
        const res = mig?.ok ? await be.update((ex) => { setLib(ex ? mergeLib(parseJsonPayload(ex)) : mig); return ex ? null : TE.encode(mig.blob_json); }) : null;
        if (res) { S.library.walBytes = mig.blob_bytes; S.library.walValid = !!res.durable; if (res.durable) lsSet(V14_KEY, "1"); }
      }
    } catch { S.library.walValid = false; } finally { alienFsHydrated = true; updateStarButton(); }
  }
  function loadLibraryFromWal() {
    if (!W.e.browser_storage_export_wal) { alienFsQueue = hydrateAlienFs(); return; }
    const rawB64 = lsGet(WAL_STORAGE_KEY); if (!rawB64) return;
    let ok = false;
    try { const m = importLegacyWal(rawB64); ok = setLib(Array.isArray(m?.history) ? mergeLib(m) : null, bytesFromBase64(rawB64).length); } catch {}
    S.library.walValid = ok;
  }
  // Full profile: checksummed ADML WAL in localStorage, serialized across tabs by a Web Lock.
  function saveNativeWal(delta) {
    const write = () => {
      try {
        const cur = localStorage.getItem(WAL_STORAGE_KEY), res = deltaLib(cur ? importLegacyWal(cur) : null, delta);
        if (!res?.ok || !checkLibAction(res.action)) return false;
        const wal = W.callStrRaw("browser_storage_export_wal", [res.blob_json, WAL_SALT], [], W.json, 16384, 2097152);
        if (wal?.length) { localStorage.setItem(WAL_STORAGE_KEY, bytesToBase64(wal)); setLib(res, wal.length, true); }
        return res.action;
      } catch { S.library.walValid = false; return "saved"; }
    };
    return navigator.locks?.request ? navigator.locks.request(WAL_STORAGE_KEY, write).catch(() => "saved") : write();
  }
  async function saveAlienFs(delta) {
    await hydrateAlienFs();
    const be = await mediaOrNull() ? await ensureAlienFsPersist() : null;
    if (!be) { S.library.walValid = false; return false; }
    let applied = null;
    const res = await be.update((latest) => {
      applied = deltaLib(parseJsonPayload(latest), delta, 262112);
      if (!applied?.ok) throw new RangeError(applied?.error || "ERR_QUOTA: 256 KiB ceiling exceeded");
      if (!checkLibAction(applied.action)) return null;
      setLib(applied); return TE.encode(applied.blob_json);
    });
    if (!res) return false;
    S.library.walBytes = applied.blob_bytes; S.library.walValid = !!res.durable;
    if (res.durable) lsSet(V14_KEY, "1"); else showSubPill("Storage unavailable: library is session-only", 2200);
    updateStarButton(); return applied.action;
  }
  function saveLibraryToWal(delta) {
    // Nothing worth persisting yet: keep built-in page visits in memory and leave storage untouched.
    if (delta.histAdd && !S.library.bookmarks.length && !hasPersistedLibraryFlag() && ![delta.histAdd, ...S.library.history].some((h) => isExternal(h[0]))) {
      setLib(deltaLib(null, delta)); return Promise.resolve("saved");
    }
    const p = alienFsQueue.then(() => (W.e.browser_storage_export_wal ? saveNativeWal(delta) : saveAlienFs(delta))).catch(() => { S.library.walValid = false; return false; });
    alienFsQueue = p; return p;
  }
  const isBookmarked = (url) => !!url && S.library.bookmarks.some((b) => b[0] === url);
  const updateStarButton = () => {
    const onFlag = isBookmarked(S.doc?.url);
    press(btnStar, onFlag); btnStar.title = onFlag ? "Remove bookmark (ADML v1 WAL)" : "Bookmark this page (ADML v1 WAL)";
  };
  const recordHistory = (url, title) => saveLibraryToWal({ histAdd: [url, title || url] }).then(() => { if (!drawerLibrary.hidden) renderLibraryDrawer(); });
  const renderLibraryDrawer = () => ui(sh("library", S.library));
  drawerLibrary.addEventListener("click", async (ev) => {
    const url = ev.target.closest(".lib-item")?.querySelector(".lib-link").dataset.url;
    if (ev.target.closest(".lib-link")) navigate(url);
    else if (ev.target.closest(".lib-del") && isBookmarked(url)) { await saveLibraryToWal({ remove: url }); updateStarButton(); renderLibraryDrawer(); }
  });
  async function rethemeCurrentDoc() {
    const d = S.doc; if (!d || d.live) return;
    const keepY = S.scrollY, repaintKeep = (src) => { if (src) d.src = src; S.scrollY = keepY; renderDoc(); };
    const kind = sh("builtin", { url: d.url || "" });
    if (d.readerOn) {
      const current = stillCurrent(d), r = await extractReaderHtml(d.readerOrig.src, d.readerOrig.title);
      if (current() && d.readerOn && r?.ok && r.html) repaintKeep(r.html);
    } else if (d.kind === "pdf") repaintKeep();
    else if (d.errMeta) repaintKeep(errorPageWithWasm(mediaWasm, ...d.errMeta));
    else if (kind && kind !== "not-found") {
      const { doc } = await resolveBuiltinDoc(d.url, kind, false);
      if (S.doc === d && doc.kind !== "pdf" && doc.via !== "error") { d.kind = doc.kind; repaintKeep(doc.src); }
    }
  }

  // ----- Pure-Alien WAV/FLAC audio player & tabs -----

  const stopAudio = () => {
    const src = S.audio.src; S.audio.src = null; S.audio.playing = false; audioPlay.textContent = "\u25b6";
    if (src) { try { src.onended = null; src.stop(); src.disconnect(); } catch {} }
  };
  function closeAudio() {
    S.audioGen++; stopAudio(); S.audio.ctx?.close().catch(() => {}); S.audio.ctx = S.audio.buf = null;
    for (const w of [W, mediaWasm]) if (w?.pcm?.ptr) { w.e.alien_wasm_free(w.pcm.ptr, w.pcm.cap); w.pcm = { ptr: 0, cap: 0 }; }
    E.audioPill.hidden = true;
  }
  async function decodeAndLoadWav(wavBytes, label) {
    if (!wavBytes?.length || wavBytes.length > MAX_WAV_BYTES) return false;
    const doc = S.doc, gen = S.audioGen, current = () => S.doc === doc && S.audioGen === gen, host = await loadShellWasm().catch(() => null);
    const fail = (msg) => { if (current()) showSubPill(msg, 1800); return false; };
    if (!current()) return false;
    if (!host) return fail("Could not load alien_browser_media.wasm");
    const info = host.callStrJson("browser_media_decode_audio_json", [wavBytes]);
    if (!info?.ok || !info.frames || !info.rate || !info.channels) return fail(info?.error || "WAV/FLAC decode rejected");
    const ch = info.channels, f32Bytes = host.callStrRaw("browser_media_decode_audio_f32_planar", [wavBytes], [], host.pcm, info.frames * ch * 4, 33554432);
    if (!f32Bytes || f32Bytes.length < 4 * ch || !current()) return fail("WAV PCM decode failed");
    stopAudio();
    const frames = Math.floor(f32Bytes.length / (4 * ch)), all = new Float32Array(f32Bytes.buffer, f32Bytes.byteOffset, frames * ch);
    S.audio.buf = { rate: info.rate, channels: Array.from({ length: ch }, (_, c) => all.subarray(c * frames, (c + 1) * frames)), frames };
    ui([["audio-title", "textContent", label], ["audio-time", "textContent", info.dur_text || "0:00"], ["audio-spec", "textContent", info.spec_text || ""], ["audio-pill", "hidden", false]]);
    return true;
  }
  async function toggleAudioPlay(ev) {
    const a = S.audio; if (ev?.isTrusted === false || !a.buf) return;
    if (a.playing) { stopAudio(); return; }
    const AC = window.AudioContext || window.webkitAudioContext; if (!AC) { showSubPill("WebAudio unavailable", 1600); return; }
    const nav0 = S.navSeq, gen0 = ++S.audioGen; stopAudio();
    a.ctx ||= new AC();
    if (a.ctx.state === "suspended") { try { await a.ctx.resume(); } catch { return; } }
    if (S.navSeq !== nav0 || S.audioGen !== gen0 || !a.buf || !a.ctx) return;
    stopAudio();
    const abuf = a.ctx.createBuffer(a.buf.channels.length, a.buf.frames, a.buf.rate), src = a.ctx.createBufferSource();
    a.buf.channels.forEach((chBuf, c) => abuf.copyToChannel(chBuf, c));
    src.buffer = abuf; src.connect(a.ctx.destination); src.onended = () => { if (a.src === src) stopAudio(); };
    a.src = src; a.playing = true; audioPlay.textContent = "\u23f8"; src.start(0);
  }

  const makeTab = () => ({ id: ++tabSeq, doc: null, back: [], fwd: [], title: "New Tab" });
  const tabTitle = (d) => (!d ? "New Tab" : urlBarWithWasm(mediaWasm, d.url, "", d.title).tab_title);
  const saveActiveTab = () => { const snap = snapshot(); if (snap) active.doc = snap; Object.assign(active, { back: S.back, fwd: S.fwd, title: tabTitle(snap || active.doc) }); };
  function renderTabs() {
    const row = (t) => { const d = t === active ? S.doc : t.doc; return [t.id, d ? d.url : "New Tab", t === active ? tabTitle(d) : t.title]; };
    ui(sh("tabs", { tabs: tabs.map(row), active: active ? active.id : 0, max: MAX_TABS }));
    tabsEl.querySelector(".tab.active")?.scrollIntoView?.({ block: "nearest", inline: "nearest" });
  }
  let labelled = {};
  function updateTabLabel() {
    const el = tabsEl.querySelector(".tab.active"), d = S.doc; if (!el || !d || (labelled.el === el && labelled.url === d.url && labelled.title === d.title)) return;
    labelled = { el, url: d.url, title: d.title }; el.firstChild.textContent = G.stripChromeBidi(tabTitle(d)); el.title = G.stripChromeBidi(d.url);
  }
  const leaveTab = () => { cancelNav(); closeField(true); abortSubresources(); closeAudio(); if (active) saveActiveTab(); };
  function enterTab(t, url) {
    active = t; S.back = t.back; S.fwd = t.fwd; updateNavButtons(); renderTabs();
    if (url === undefined && t.doc && !t.doc.streaming) show(t.doc, t.doc.scrollY || 0, t.doc.stateN || 0);
    else { S.doc = null; S.hasFrame = false; navigate(url || (t.doc ? t.doc.url : HOME_URL), { push: false }); }
  }
  const newTab = (url = HOME_URL) => { if (tabs.length < MAX_TABS) { leaveTab(); const t = makeTab(); tabs.push(t); enterTab(t, url); } };
  const switchTab = (t) => { if (t && t !== active) { leaveTab(); enterTab(t); } };
  function closeTab(t) {
    const i = tabs.indexOf(t); if (i < 0) return;
    tabs.splice(i, 1);
    if (t !== active) { renderTabs(); return; }
    active = null; closeField(false); leaveTab();
    if (!tabs.length) newTab(HOME_URL); else enterTab(tabs[Math.min(i, tabs.length - 1)]);
  }
  const tabAt = (ev) => tabs.find((t) => String(t.id) === ev.target.closest(".tab")?.dataset.id);
  on(tabsEl, {
    click: (ev) => (ev.target.closest(".tab-close") ? closeTab : switchTab)(tabAt(ev)),
    auxclick: (ev) => { if (ev.button === 1 && tabAt(ev)) { ev.preventDefault(); closeTab(tabAt(ev)); } },
  });

  // ----- async external CSS + images (never blocks first paint) -----

  function showSubPill(text, hideMs = 0) {
    clearTimeout(showSubPill.t); subPill.classList.toggle("show", !!text);
    if (text) subPill.textContent = text;
    if (text && hideMs) showSubPill.t = setTimeout(() => subPill.classList.remove("show"), hideMs);
  }
  const subProgress = (st) => [st.cssTotal && `${st.cssOk}/${st.cssTotal} css`, st.imgTotal && `${st.imgOk}/${st.imgTotal} imgs`].filter(Boolean).join(" \u00b7 ");
  const abortSubresources = () => { S.sub?.ctl.abort(); S.sub = null; clearTimeout(S.subTimer); S.subTimer = 0; showSubPill(""); };
  async function transcodeToPng(bytes, type, maxPx) {
    if (typeof createImageBitmap !== "function") return null;
    const bmp = await createImageBitmap(new Blob([bytes], { type: type || "application/octet-stream" }));
    try {
      const k = Math.min(1, SUB_IMG_MAX_SIDE / Math.max(bmp.width, bmp.height), Math.sqrt(maxPx / Math.max(1, bmp.width * bmp.height)));
      const cv = Object.assign(document.createElement("canvas"), { width: Math.max(1, Math.round(bmp.width * k)), height: Math.max(1, Math.round(bmp.height * k)) });
      cv.getContext("2d").drawImage(bmp, 0, 0, cv.width, cv.height);
      const blob = await new Promise((res) => cv.toBlob(res, "image/png"));
      return blob ? new Uint8Array(await blob.arrayBuffer()) : null;
    } finally { bmp.close?.(); }
  }
  // Apply stylesheets in document order as the prefix completes.
  function flushCss(st) {
    for (; st.cssRes[st.cssNext] !== undefined; st.cssNext++) {
      const res = st.cssRes[st.cssNext];
      if (res && W.callStrRc("browser_web_add_css", [res.url, H.boundedUtf8(res.text, SUB_CSS_BYTES)]) === 0) { st.cssOk++; scheduleSubPaint(st); }
    }
  }
  // Decode in the 64 MiB sandbox and hand RGBA to the page. Returns true when the page accepted the bitmap.
  const putDecoded = (st, iw, url, bytes, isDataUri) => {
    const dec = H.decodeImageViaImgdecWasm(iw, bytes, isDataUri);
    return !!dec && st.live() && H.putImageRgbaOnWasm(W, url, dec.w, dec.h, dec.rgba) === 0;
  };
  async function loadFullImg(st, url, bytes, type) {
    const add = (b) => W.callStrRc("browser_web_add_image", [url, b]) === 0;
    if (add(bytes)) return true;
    if (streamPrepWithWasm(mediaWasm, bytes.subarray(0, 4096), type, 2) === "1") return false;
    const png = await transcodeToPng(bytes, type, imagePxBudget(st.imgTotal)).catch(() => null);
    return !!png && st.live() && add(png);
  }
  async function loadImg(st, url) {
    const { bytes, type } = await st.fetch(url, SUB_IMG_BYTES); if (!st.live()) return;
    const iw = wasmProfile === "full" ? null : await loadImgdecWasm();
    if (wasmProfile === "full" ? await loadFullImg(st, url, bytes, type) : iw && st.live() && putDecoded(st, iw, url, bytes, false)) { st.imgOk++; scheduleSubPaint(st); }
  }
  async function loadInlineMedia(st) {
    const iw = await loadImgdecWasm(); if (!iw || !st.sameDom()) return;
    const items = H.extractInlineMediaViaImgdecWasm(iw, st.doc.src || "", 24); st.imgTotal += items.length - 1;
    for (const it of items) {
      if (!st.sameDom()) break;
      if (it?.key && it.payload && putDecoded(st, iw, it.key, TE.encode(it.payload), H.isInlineMediaDataUri(it))) { st.imgOk++; scheduleSubPaint(st); }
    }
  }
  function startSubresources() {
    abortSubresources(); const d = S.doc;
    if (!d || d.kind !== "html" || d.streaming || d.via === "error" || d.via === "blocked") return;
    const list = (/^https?:/i.test(d.base || d.url) && W.callJson("browser_web_subresources_json", [])) || {}, domRev = () => Number(W.e.browser_web_dom_tree_rev?.() || 0);
    const css = (list.stylesheets || []).slice(0, SUB_MAX_CSS), imgs = (list.images || []).slice(0, SUB_MAX_IMGS), audios = (list.audios || []).slice(0, 1);
    const hasInline = W.e.browser_web_has_inline_media ? Number(W.e.browser_web_has_inline_media()) === 1 : !!list.has_inline_media;
    if (!css.length && !imgs.length && !audios.length && !hasInline) return;
    const ctl = new AbortController(), inst = W, rev = domRev();
    const st = S.sub = {
      ctl, doc: d, cssTotal: css.length, cssOk: 0, imgTotal: imgs.length + (hasInline ? 1 : 0), imgOk: 0, cssNext: 0, cssRes: new Array(css.length),
      live: () => S.sub === st && !ctl.signal.aborted && S.doc === d && W === inst, sameDom: () => st.live() && domRev() === rev,
      fetch: (url, maxBytes) => fetchBoundedWithFallback(url, ctl.signal, maxBytes, SUB_DIRECT_MS, SUB_PROXY_MS, mediaWasm),
    };
    const note = () => { if (st.live()) showSubPill(subProgress(st)); };
    const loadCss = async (url, i) => {
      const res = await st.fetch(url, SUB_CSS_BYTES).catch(() => null);
      if (st.live()) { st.cssRes[i] = res && { url, text: TD.decode(res.bytes) }; flushCss(st); }
    };
    const loadAudio = async (url) => { const { bytes } = await st.fetch(url, MAX_WAV_BYTES); if (st.live()) await decodeAndLoadWav(bytes, url.split("/").pop() || "WAV Audio"); };
    note();
    const jobs = [...css.map((u, i) => () => loadCss(u, i)), ...imgs.map((u) => () => loadImg(st, u)), ...(hasInline ? [() => loadInlineMedia(st)] : [])].map((job) => () => job().finally(note));
    runPool([...jobs, ...audios.map((u) => () => loadAudio(u))], SUB_CONCURRENCY, ctl.signal).then(() => {
      if (!st.live()) return;
      if (S.subTimer) { clearTimeout(S.subTimer); S.subTimer = 0; subRepaint(); }
      showSubPill(subProgress(st), 1600);
    });
  }
  const scheduleSubPaint = (st) => { S.subTimer ||= setTimeout(() => { S.subTimer = 0; if (st.live()) subRepaint(); }, SUB_PAINT_MS); };
  const subRepaint = () => { if (S.doc?.kind !== "html") return; repaint(); if (syncWebMeta(S.doc)) syncScrollHeight(); if (S.find.open && S.find.q) runFind(false); };

  // ----- form inputs -----

  function setInput(ctl, value, submit) {
    const r = W.callStrJson("browser_web_set_input_json", [ctl, value], [submit ? 1 : 0]);
    if (isUnknownControlReply(r)) { if (S.field?.ctl === ctl) closeField(false); delete S.formVals[ctl]; }
    return r;
  }
  function restoreFormVals() {
    const d = S.doc; if (d?.kind !== "html" || !Object.keys(S.formVals).length) return;
    if (d.formValsSrc !== undefined && d.formValsSrc !== d.src) { S.formVals = {}; return; }
    if (typeof d.meta?.parse_gen === "number") S.formVals = rekeyFormValsForGen(S.formVals, d.meta.parse_gen, mediaWasm);
    const ent = Object.entries(S.formVals);
    for (const [ctl, v] of ent) setInput(ctl, v, false);
    if (ent.length) repaint();
  }
  function submitForm(ctl, value, isPwdSubmit = false) {
    const r = setInput(ctl, value, true);
    if (r?.ok && r.action === "navigate" && r.url) {
      if (isPwdSubmit && S.doc && !G.v17SameOriginHttpsBarrier(S.doc.url, r.url, true)) { showSubPill("Blocked insecure or cross-origin credential submit", 1800); return false; }
      closeField(false); navigate(r.url); return true;
    }
    showSubPill(r?.error || "Form submission blocked", 1800); return false;
  }
  // Find the tab-order index of a clicked control by walking the module's focus ring.
  function syncFocusIdx(ctlId) {
    if (!W.e.browser_web_focus_next_json) return;
    for (let idx = -1, step = 0; step < 64; step++) {
      const nxt = W.callJson("browser_web_focus_next_json", [idx, 1]), ni = nxt?.index | 0;
      if (!nxt?.ok || nxt.action !== "focus") break;
      if (nxt.ctl === ctlId) { S.focusIdx = ni; return; }
      if ((ni <= idx && step > 0) || (nxt.count > 0 && step + 1 >= nxt.count)) break;
      idx = ni;
    }
  }
  function handleControlClick(r) {
    const info = r.info || {}, { act, value } = sh("control", { ...r, info }) || {};
    if (!info.ctl) return false;
    syncFocusIdx(info.ctl);
    if (act === "open") openField(info, r.kind);
    else if (act === "submit") { closeField(true); submitForm(info.ctl, ""); }
    else if (act) S.formVals[info.ctl] = value;
    if (act === "set") { setInput(info.ctl, value, false); repaint(); }
    return !!act && act !== "note";
  }
  function openField(info, kind) {
    closeField(true);
    const area = kind === "textarea", pwd = kind === "password", el = area ? fieldArea : fieldInput;
    fieldInput.hidden = area; fieldArea.hidden = !area; fieldInput.type = pwd ? "password" : "text";
    el.value = pwd ? "" : (info.value || ""); el.placeholder = info.placeholder || "";
    S.pwdShadow = pwd ? { value: "", ctl: info.ctl, docUrl: S.doc?.url || "" } : null;
    S.field = { ctl: info.ctl, kind, info, el }; fieldPill.hidden = false; positionField(); el.focus({ preventScroll: true });
    el.setSelectionRange(el.value.length, el.value.length);
    if (!pwd) setInput(info.ctl, el.value, false);
    requestPaint();
  }
  function positionField() { if (S.field) ui(sh("fieldBox", { info: S.field.info, kind: S.field.kind, zoom: S.zoom, cssW: S.cssW, cssH: S.cssH, scrollY: S.scrollY })); }
  // Password text lives only in this shadow, which is valid for one control on one page and is consumed on read.
  const pwdShadowFor = (f) => (S.pwdShadow && S.pwdShadow.ctl === f.ctl && S.pwdShadow.docUrl === (S.doc?.url || "") ? S.pwdShadow : null);
  const readFieldVal = (f, commit) => {
    if (f.kind === "password") { const shadow = pwdShadowFor(f); S.pwdShadow = null; f.el.value = ""; return { ok: commit && !!shadow, val: shadow?.value || "" }; }
    const val = f.el.value;
    if (commit) S.formVals[f.ctl] = val; else f.el.value = "";
    return { ok: commit, val };
  };
  function closeField(commit) {
    const f = S.field; if (!f) return;
    S.field = null; clearTimeout(S.fieldTimer); fieldPill.hidden = true;
    const { ok, val } = readFieldVal(f, commit);
    if (ok) { setInput(f.ctl, val, false); requestPaint(); }
  }
  for (const el of [fieldInput, fieldArea]) on(el, {
    input: (ev) => {
      const f = S.field; if (!f) return;
      if (f.kind === "password") {
        const shadow = pwdShadowFor(f);
        if (!shadow || ev.isTrusted !== true || !/^(?:insertText|deleteContentBackward|deleteContentForward)$/.test(ev.inputType)) { f.el.value = S.pwdShadow?.value || ""; return; }
        shadow.value = f.el.value;
      } else S.formVals[f.ctl] = f.el.value;
      clearTimeout(S.fieldTimer);
      S.fieldTimer = setTimeout(() => { if (S.field === f) { setInput(f.ctl, f.kind === "password" ? (S.pwdShadow?.value || "") : f.el.value, false); repaint(); } }, INPUT_PAINT_MS);
    },
    keydown: (ev) => {
      const f = S.field, mod = ev.ctrlKey || ev.metaKey; if (!f) return;
      if (ev.key === "Tab" && !mod && !ev.altKey) { closeField(true); if (focusNextControl(ev.shiftKey ? -1 : 1)) ev.preventDefault(); }
      else if (ev.key === "Enter" && (f.kind !== "textarea" || mod)) {
        ev.preventDefault();
        const { ok, val } = readFieldVal(f, true);
        if (!ok) closeField(false); else if (!submitForm(f.ctl, val, f.kind === "password")) repaint();
      } else if (ev.key === "Escape") { ev.preventDefault(); closeField(true); viewport.focus({ preventScroll: true }); }
    },
    blur: () => setTimeout(() => { if (S.field?.el === el && document.activeElement !== el) closeField(true); }, 0),
  });

  // ----- find in page, live markup & DevTools -----

  function applyFindHud(delta = 0, doScroll = false) {
    const f = S.find, before = S.scrollY, hud = sh("findHud", { idx: f.idx, delta, n: f.matches.length, q: f.q, more: f.truncated, aml: f.amlCount });
    if (hud) { f.idx = hud.idx; ui(hud.ops); }
    const m = f.matches[f.idx];
    if (doScroll && m && m.fixed !== true) scrollToMatch(m.y, m.h);
    if (S.scrollY === before) redrawOverlay();
  }
  function runFind(jump) {
    const f = S.find, q = findInput.value.trim(), qBytes = H.boundedUtf8(q, 128);
    Object.assign(f, { q, matches: [], truncated: false, amlCount: undefined });
    if (q && isHtmlOrPdfDoc()) {
      const r = W.callStrJson(W.e.browser_web_find_v12_json ? "browser_web_find_v12_json" : "browser_web_find_json", [qBytes]);
      Object.assign(f, { matches: (r?.ok && r.matches) || [], truncated: !!r?.truncated, contentRev: r?.content_rev ?? S.presentedContentRev });
    } else if (q && S.doc?.kind === "aml") {
      const r = withFn("browser_find_in_page_json")?.callStrJson("browser_find_in_page_json", [H.boundedUtf8(S.doc.src, MAX_AML_BYTES), qBytes]);
      f.amlCount = r?.ok ? r.match_count | 0 : 0;
    }
    if (f.idx >= f.matches.length) f.idx = 0;
    applyFindHud(0, jump);
  }
  const gotoMatch = (delta) => {
    const f = S.find;
    if (f.q && f.contentRev !== undefined && S.presentedContentRev !== undefined && f.contentRev !== S.presentedContentRev) runFind(true);
    else if (f.matches.length) applyFindHud(delta, true);
  };
  const setFindOpen = (open) => { S.find.open = open; findbar.hidden = !open; press(E.btnFind, open); };
  const openFind = () => { setFindOpen(true); findInput.focus({ preventScroll: true }); findInput.select(); if (findInput.value.trim()) runFind(true); };
  const closeFind = () => {
    clearTimeout(S.find.timer); S.find = { q: "", matches: [], idx: 0, timer: 0 };
    setFindOpen(false); applyFindHud(); viewport.focus({ preventScroll: true });
  };
  findbar.addEventListener("submit", (ev) => ev.preventDefault());
  on(findInput, {
    input: () => { clearTimeout(S.find.timer); S.find.timer = setTimeout(() => { S.find.idx = 0; runFind(true); }, FIND_DEBOUNCE_MS); },
    keydown: (ev) => {
      if (ev.key !== "Enter" && ev.key !== "Escape") return;
      ev.preventDefault();
      if (ev.key === "Escape") closeFind(); else if (S.find.q !== findInput.value.trim()) runFind(true); else gotoMatch(ev.shiftKey ? -1 : 1);
    },
  });
  const syncMarkup = (force) => {
    const d = S.doc; if (!d) return;
    if (force || document.activeElement !== markup) markup.value = d.kind === "pdf" ? `<!-- Binary PDF (${d.pdfBytes.length} bytes) rendered zero-cap in alien_browser.wasm -->` : (d.src || "");
    markupKind.textContent = d.kind.toUpperCase();
  };
  let liveTimer = 0;
  function applyLiveMarkup() {
    const src = markup.value, kind = isAmlSource(src) ? "aml" : "html", { url = HOME_URL, base, title = "" } = S.doc || {};
    if (S.doc?.kind !== kind) S.stateN = 0;
    resetFieldForNewHtml(S, kind === "html" ? src : null, closeField);
    S.doc = { kind, url, base, src, title, live: true };
    markupKind.textContent = kind.toUpperCase(); renderDoc(); scrollTo(S.scrollY);
  }
  on(markup, {
    input: () => { clearTimeout(liveTimer); liveTimer = setTimeout(applyLiveMarkup, LIVE_DEBOUNCE_MS); },
    keydown: (ev) => { if (ev.key === "Tab" && !ev.shiftKey) { ev.preventDefault(); markup.setRangeText("  ", markup.selectionStart, markup.selectionEnd, "end"); markup.dispatchEvent(new Event("input")); } },
  });
  const getOsStatus = () => {
    S.osStatusLive ||= (mediaWasm || withFn("browser_os_status_json"))?.callJson("browser_os_status_json", []);
    return S.osStatusLive || (S.webStatus ||= W.callJson("browser_web_status_json", [])) || { ok: true, version: "18.0", wasm_tier: "4-tier-lazy" };
  };
  E.dtReplForm.addEventListener("submit", async (ev) => {
    ev.preventDefault(); const expr = E.dtReplInput.value.trim(), d = S.doc, pre = E.dtConsole;
    if (!expr || d?.kind !== "html" || d.streaming) return;
    const current = G.watchLoad(S, d);
    try {
      const JW = await loadJsWasm(); if (!current()) return;
      const r = JW.callStrJson("browser_js_eval_repl_json", [H.boundedUtf8(d.src, MAX_DOC_BYTES), d.base || d.url || "", JSON.stringify(d.jsState || {}), expr]);
      if (!r || !current()) return;
      const state = r.state || d.jsState || {}, line = `${expr} => ${r.value ?? ""}`;
      pre.textContent = pre.textContent === "(no console output)" ? line : `${pre.textContent}\n${line}`;
      if (r.ok && !W.e.browser_web_apply_js_state_json) d.jsState = state;
      else if (r.ok) applyJsPayload(d, { state, logs: r.logs || [], scripts_ran: 1, click_keys: d.jsClickKeys || [], default_prevented: false });
      E.dtReplInput.value = ""; updateDevtools();
    } catch (err) { showSubPill(`JS REPL error: ${err.message || err}`, 2000); }
  });
  function updateDevtools() {
    const d = S.doc; if (!d || drawerDev.hidden) return;
    const os = getOsStatus(), htmlPdf = isHtmlOrPdfDoc(), meta = htmlPdf ? (W.callJson("browser_web_meta_json", []) || {}) : null;
    const src = htmlPdf ? null : H.boundedUtf8(d.src, MAX_AML_BYTES), auditor = withFn("browser_audit_aml_json");
    const aml = htmlPdf ? null : auditor ? (auditor.callStrJson("browser_audit_aml_json", [src]) || { ok: false }) : { ok: false, error: "Loading AML Studio..." };
    const rep = buildDevtoolsReportWithWasm(mediaWasm, {
      kind: d.kind, os, imgdec_on: !!imgdecWasm, js_on: !!jsWasm, media_on: !!mediaWasm,
      last_frame_ms: S.lastFrameMs, frames: S.frames, meta, aml_rep: aml, state_n: S.stateN, src_bytes: src ? src.length : 0,
    });
    if (!rep?.ok) return;
    ui([
      ["dt-shield", "kids", rep.chips.map((c) => ["span", "dt-chip", c])],
      ["dt-cards", "kids", rep.cards.map(([k, v]) => ["div", "dt-card", null, [], [["b", null, v, ["title", v]], ["span", null, k]]])],
      ["dt-console", "textContent", rep.console_text], ["tier-pill", "textContent", rep.tier_text], ["tier-pill", "className", rep.tier_ok ? "pill ok" : "pill err"],
    ]);
    const vp = { css: `${S.cssW}x${S.cssH}`, physical: `${S.phys.w}x${S.phys.h}`, dpr: S.dprQ4 / 16 }, dt = meta?.devtools || {};
    E.dtJson.textContent = JSON.stringify(htmlPdf ? {
      url: meta.url, title: meta.title, kind: d.kind, fetched_via: d.via || (/^(?:aml|about):/.test(d.url) ? "built-in" : d.live ? "live-edit" : "-"),
      fetch_ms: d.fetchMs ? +d.fetchMs.toFixed(1) : undefined, url_audit: S.urlAudit, security: dt.security || {}, alienos: os,
      fonts_loaded: meta.fonts_loaded, viewport: vp, frames_host: rep.frames_host, source_bytes: dt.source_bytes, ignored_tags: meta.ignored_tags,
      subresources: { stylesheets: meta.cssCount, images_decoded: meta.imgsLoaded, images_laid_out: meta.imgCount, form_controls: meta.controlCount, form_values: S.formVals },
    } : {
      audit: { ok: aml.ok, no_auto_fetch: aml.no_auto_fetch, cap_mask: aml.cap_mask, error: aml.error },
      alienos: os, fonts_loaded: fontsLoaded, viewport: vp, frames_host: rep.frames_host,
    }, null, 2);
  }

  // ----- toolbar & theme event wiring -----

  async function summarizePage() {
    const d = S.doc; if (!d?.src) { showSubPill("Open a page first to summarize", 1600); return; }
    const current = stillCurrent(d);
    try {
      const [ai, mw] = await Promise.all([readerAiModPromise ||= import(`./browser_reader_ai.mjs?v=${ASSET_VER}`), loadShellWasm()]);
      if (!current()) return;
      const r = ai.summarizeReaderText(d.src, { maxBullets: 3, title: d.title || "", wasm: mw });
      showSubPill(`AI Summary (${r.wasmTier}/${r.sentences} sents): ${(r.bullets?.[0] || "No summary sentences found").slice(0, 120)}`, 5000);
      press(E.btnReaderAi, true);
    } catch (err) { if (current()) showSubPill(`Reader AI error: ${err?.message || err}`, 2200); }
  }
  async function toggleBookmark() {
    if (!S.doc?.url) return;
    const r = await saveLibraryToWal({ toggle: [S.doc.url, tabTitle(S.doc)] });
    if (r === "added" || r === "removed") showSubPill(r === "added" ? "Bookmarked (ADML v1 WAL)" : "Bookmark removed", 1400);
    updateStarButton(); renderLibraryDrawer();
  }
  const onOpenDev = () => { if (toggleDrawer(drawerDev)) updateDevtools(); };
  for (const [el, fn] of [
    [E.btnBack, goBack], [E.btnFwd, goForward], [btnReload, reload], [btnReader, toggleReaderMode], [E.btnHomeBrand, () => navigate(HOME_URL)], [E.btnNewtab, () => newTab()],
    [E.btnFind, () => (S.find.open ? closeFind() : openFind())], [E.findPrev, () => gotoMatch(-1)], [E.findNext, () => gotoMatch(1)], [E.findClose, closeFind],
    [audioPlay, toggleAudioPlay], [E.audioClose, closeAudio], [E.btnDevtools, onOpenDev], [E.shieldBadge, onOpenDev], [btnStar, toggleBookmark], [E.btnReaderAi, summarizePage],
    [E.btnLibrary, () => { if (toggleDrawer(drawerLibrary)) renderLibraryDrawer(); }],
    [E.btnMarkup, () => { if (toggleDrawer(drawerMarkup)) { syncMarkup(true); markup.focus({ preventScroll: true }); } }],
    [btnTheme, () => { document.documentElement.dataset.theme = prefersDark() ? "light" : "dark"; retheme(); }],
  ]) el.addEventListener("click", fn);
  const retheme = () => { press(btnTheme, prefersDark()); void rethemeCurrentDoc(); };
  press(btnTheme, prefersDark());
  window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => { if (!document.documentElement.dataset.theme) retheme(); });

  loadLibraryFromWal(); active = makeTab(); tabs.push(active); S.back = active.back; S.fwd = active.fwd;
  renderTabs(); updateNavButtons(); await navigate(new URLSearchParams(location.search).get("url") || HOME_URL, { push: false }); viewport.focus({ preventScroll: true });
}
if (typeof document !== "undefined") boot().catch((e) => { const el = document.getElementById("boot-msg"); if (el) el.textContent = `Boot error: ${e?.message || e}`; console.error(e); });
