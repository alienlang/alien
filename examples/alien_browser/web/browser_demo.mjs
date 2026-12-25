// examples/alien_browser/web/browser_demo.mjs
// Zero-server AlienBrowser shell: DOM/Canvas/OPFS/Fetch/WebAudio boundary around zero-import Wasm32
// (cold alien_browser_web.wasm + alien_browser_shell.wasm, lazy imgdec/js/media modules).
// Built-in pages, chrome views, unified tab/history/omnibox/find/drawer/form/subresource state machines,
// routing, geometry and DevTools view logic live in browser_shell_ui.aln and browser_shell_core.aln.

import * as G from "./browser_v18_guards.mjs?v=18.4";
import * as H from "./browser_wasm_host.mjs?v=18.4";

export * from "./browser_v18_guards.mjs?v=18.4";
export * from "./browser_wasm_host.mjs?v=18.4";

const { sh, RECYCLE_BYTES } = H, TE = new TextEncoder(), TD = new TextDecoder();
const MAX_DOC_BYTES = 4194304, MAX_PDF_BYTES = 4194304, MAX_WAV_BYTES = 8388608, MAX_AML_BYTES = 2097152;
const AML_MAX_SCROLL = 2400, ASSET_VER = "18.4", HOME_URL = "aml://home", MAX_TABS = 12;
const WAL_STORAGE_KEY = "alien_browser_adml_wal_v1", WAL_SALT = "ABRWAL11", V14_KEY = "alien_browser_alienfs_v14";
const SUB_CSS_BYTES = 524288, SUB_IMG_BYTES = 8388608, DIRECT_TIMEOUT_MS = 7000, PROXY_TIMEOUT_MS = 5500;

const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);
const capStr = (s, max) => { const t = String(s || ""); return t.length > max ? t.slice(0, max) : t; };
const amlProbe = (src) => {
  const t = String(src || "");
  if (t.length <= 65536) return t;
  const m = t.match(/^(?:\s+|;[^\n]*\n)*/);
  const off = m ? m[0].length : 0;
  return t.slice(off, off + 64);
};
const bytesFromBase64 = (b64) => Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
const resolveHref = (href, base) => { try { return new URL(href, base).href; } catch { return href; } };
const docKind = (url = "", src = "", type = "") =>
  sh("chrome", { op: "docKind", url: String(url), src: amlProbe(src), type: capStr(type, 256) }) || {};
export const isPdfBytes = (b) => !!b && TD.decode(b.subarray(0, 5)) === "%PDF-";
export const isPdfUrlOrType = (url, type) => Boolean(docKind(url, "", type).pdfUrl);
// Page script for aml://html-js-demo, run by the lazy JS module inside the page sandbox.
const JS_DEMO_SCRIPT = `var n=0,out=document.getElementById("out");setTimeout(function(){var cfg=JSON.parse('{"tier":"4-tier-lazy","sandbox":"0-imports"}');out.classList.add("ready");out.textContent="Ready: "+JSON.stringify(cfg).split(",").join(", ");},0);document.getElementById("a").addEventListener("click",function(){n=n+1;out.classList.toggle("active");out.dataset.clicks=String(n);out.textContent="clicks="+out.dataset.clicks+" active="+out.classList.contains("active");console.log("js-dom toggle n="+n);});document.getElementById("b").addEventListener("click",function(){var chips=document.querySelectorAll(".chip");out.textContent="querySelectorAll(.chip) matched "+chips.length+" elements";});document.getElementById("c").addEventListener("click",function(){n=0;out.classList.remove("active");out.dataset.clicks="0";out.textContent="Reset complete";});console.log("html-js-demo ready");`;
const prefersDark = () => {
  const f = typeof document !== "undefined" && document.documentElement?.dataset?.theme;
  return f === "dark" || f === "light" ? f === "dark" : typeof window !== "undefined" && !!window.matchMedia?.("(prefers-color-scheme: dark)").matches;
};

// Pure-Alien shell helpers: run in the given media module when it is loaded, else in the cold shell module.
export function urlBarWithWasm(mw, rawUrl, via = "", title = "") {
  const fn = "browser_media_url_bar_json";
  const r = H.viaShell(mw, fn).callStrJson(fn, [rawUrl, via, title].map((x) => String(x || ""))) || { normalized: "", lock_state: "local", lock_title: "", tab_title: "New Tab", is_builtin_history: true };
  if (r.normalized.startsWith("aml:")) r.normalized = r.normalized.toLowerCase(); // Alien folds ASCII only
  return r;
}
export const homeHtml = () => sh("home", { dark: prefersDark() });
export function errorPageWithWasm(mw, url, heading, detail, code = "") {
  const fn = "browser_media_error_page", dark = prefersDark(), a = [url, heading, detail, code].map((x) => String(x || ""));
  return (mw?.e?.[fn] && mw.callStrText(fn, a, [dark ? 1 : 0], 4096, 65536)) || sh("coldError", { dark, url: a[0], heading: a[1], detail: a[2], code: a[3] });
}
export function streamPrepWithWasm(mw, raw, type, mode) {
  const fn = "browser_media_stream_prep", t = String(type || "");
  if (mode === 1 && !/^text\/plain/i.test(t)) return String(raw || "");
  const out = H.viaShell(mw, fn).callStrText(fn, [raw || "", t], [mode], 4096, 33554432);
  if (out === null && mode === 1) throw new Error("plain text could not be escaped"); // Never hand unescaped text to the HTML renderer.
  return out ?? (mode ? "0" : "");
}
export function planFetchWithWasm(mw, rawUrl) {
  const fn = "browser_media_plan_fetch_json", url = String(rawUrl || ""), p = mw?.e?.[fn] ? mw.callStrJson(fn, [url]) : null;
  return p?.ok ? p : sh("plan", { url });
}
export const applyLibraryWithFallback = (mw, stObj, incObj, delObj, maxBlob = 0) =>
  H.viaShell(mw, "browser_media_library_apply_json").callStrJson("browser_media_library_apply_json", [stObj, incObj, delObj].map((x) => (x ? H.wire(x) : "")), [256n, BigInt(maxBlob)]);
export const buildDevtoolsReportWithWasm = (mw, input) =>
  H.viaShell(mw, "browser_media_devtools_report_json").callStrJson("browser_media_devtools_report_json", [H.wire(input)]);
export function rekeyFormValsForGen(formVals, parseGen, mw = null) {
  if (!formVals || !Number.isInteger(parseGen) || parseGen < 0) return {};
  const fn = "browser_media_form_rekey_json", ks = Object.keys(formVals); // Only keys cross the boundary.
  const r = H.viaShell(mw, fn).callStrJson(fn, [H.wire(Object.fromEntries(ks.map((k, i) => [k, i])))], [BigInt(parseGen)]);
  return Object.fromEntries(Object.entries(r || {}).map(([k, i]) => [k, formVals[ks[i]]]));
}
export const anet5CspConnectAllowed = (targetUrl, baseOrigin = "", cspConnect = "'self'", mw = null) =>
  Boolean(mw?.e?.browser_media_csp_connect_ok && typeof targetUrl === "string" && targetUrl && mw.callStrRc("browser_media_csp_connect_ok", [targetUrl, String(baseOrigin || ""), String(cspConnect || "'self'")]) === 1);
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
const ANET5_BYOB_OK = (() => {
  if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") return false;
  try { const rd = new ReadableStream({ type: "bytes", start(c) { c.close(); } }).getReader({ mode: "byob" }); rd.releaseLock(); return true; } catch { return false; }
})();
async function* bodyChunks(body, limit, byob) {
  let reader, buf = null, got = 0, empty = 0, ended = false;
  try { reader = body.getReader(byob ? { mode: "byob" } : undefined); } catch { byob = false; reader = body.getReader(); }
  try {
    while (got < limit) {
      if (byob && !buf?.byteLength) buf = new ArrayBuffer(65536);
      const r = byob ? await reader.read(new Uint8Array(buf, 0, Math.min(limit - got, buf.byteLength))) : await reader.read();
      if (byob && r.value?.buffer) buf = r.value.buffer;
      if (r.done) { ended = true; return; }
      if (r.value?.byteLength) { empty = 0; got += r.value.byteLength; yield r.value; }
      else if (++empty >= 32) return;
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
    const add = (p) => { hasNonWs ||= /\S/.test(p); acc += p; };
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
  mw?.e?.browser_media_jina_compile ? mw.callStrText("browser_media_jina_compile", [String(raw || ""), String(pageUrl || "")], [prefersDark() ? 1 : 0], 65536, 4194304) : null;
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
  return wrap(streamPrepWithWasm(mw, raw, "text/plain", 1), meta);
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
export const imagePxBudget = (total) => sh("subOp", { act: "scale", imgTotal: total })?.maxPx ?? 16384;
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

// Browser shell: thin DOM/Canvas/Fetch/Audio/OPFS effect runner over alien_browser_shell.wasm
async function boot() {
  const $ = (id) => document.getElementById(id);
  const lsGet = (k) => { try { return localStorage.getItem(k); } catch { return null; } };
  const lsSet = (k, v) => { try { localStorage.setItem(k, v); } catch {} };
  const on = (el, map, opts) => { for (const [ev, fn] of Object.entries(map)) el.addEventListener(ev, fn, opts); };
  const build = ([tag, cls, text, attrs = [], kids = []]) => {
    const el = document.createElement(tag);
    if (cls) el.className = cls;
    if (text != null) el.textContent = text;
    for (let i = 0; i < attrs.length; i += 2) el.setAttribute(attrs[i], attrs[i + 1]);
    el.append(...kids.map(build));
    return el;
  };
  const E = Object.fromEntries([...document.querySelectorAll("[id]")].map((el) => [el.id.replace(/-(.)/g, (_, c) => c.toUpperCase()), el]));
  const {
    viewport, view: canvas, urlInput, omniDrop, progress, scroller, hoverPill: pill, bootMsg, btnReader, btnTheme,
    libraryDrawer: drawerLibrary, drawerMarkup, drawerDevtools: drawerDev, markup, markupKind, tabs: tabsEl, findbar, findInput, fieldInput, fieldArea, subPill, audioPlay,
  } = E;
  const ctx = canvas.getContext("2d", { alpha: false }), progBar = progress.querySelector(".bar");
  const ui = (ops) => {
    for (const [id, k, v] of ops || []) {
      const el = id === "$body" ? document.body : id === "$doc" ? document : id === "$bar" ? progBar : $(id), name = k.slice(1);
      if (!el) continue;
      if (k[0] === "@") { if (v === null) el.removeAttribute(name); else el.setAttribute(name, v); }
      else if (k[0] === ".") el.classList.toggle(name, v);
      else if (k[0] === "%") el.style[name] = v;
      else if (k === "kids") el.replaceChildren(...v.map(build));
      else if (k === "patch") {
        const [tid, u, t] = v;
        const tab = el.querySelector(`.tab[data-id="${tid}"]`);
        if (tab) {
          if (tab.title !== u) tab.title = u;
          const sp = tab.querySelector(".tab-title");
          if (sp && sp.textContent !== t) sp.textContent = t;
        }
      } else if (el[k] !== v) el[k] = v;
    }
  };
  const press = (el, onFlag) => el.setAttribute("aria-pressed", String(!!onFlag));
  const fontFiles = ["sans", "bold", "mono"].map((f) => `./fonts/${f}.ttf?v=${ASSET_VER}`);
  const getBuf = (u, ms = 30000) => timedFetch(u, null, ms, {}, (r) => (r.ok ? r.arrayBuffer() : null), false).catch(() => null);
  const wasmUrl = (name) => `./${name}.wasm?v=${ASSET_VER}`;
  const loadCold = async (name, exps) => H.tryCompileAndValidateWebWasm(await getBuf(wasmUrl(name)), exps);
  const early = window.__alienV18Boot || window.__alienV17Boot || window.__alienV16Boot || {};
  const [earlyWeb, sansBuf, shellOk] = await Promise.all([
    early.wasm, early.sans || getBuf(fontFiles[0]), H.bootShellWasm((await early.shell) || await getBuf(wasmUrl("alien_browser_shell")), true),
  ]);
  let wasmProfile = "lean-web", cold = null;
  if (earlyWeb?.module && earlyWeb.instance && WebAssembly.Module.imports(earlyWeb.module).length === 0 &&
      H.REQUIRED_WEB_EXPORTS.every((k) => typeof earlyWeb.instance.exports[k] === "function")) cold = { mod: earlyWeb.module, inst: earlyWeb.instance };
  cold ||= await loadCold("alien_browser_web", H.REQUIRED_WEB_EXPORTS);
  if (!cold) { wasmProfile = "full"; cold = await loadCold("alien_browser", ["alien_wasm_alloc", "alien_wasm_free", "browser_render_web_rgba", "browser_os_status_json"]); }
  if (!cold || !shellOk) { bootMsg.textContent = `Could not load ${cold ? "./alien_browser_shell.wasm" : "./alien_browser_web.wasm or ./alien_browser.wasm"}`; return; }
  const fontBytes = [sansBuf ? new Uint8Array(sansBuf) : null, null, null];
  const loadFontSlot = (w, fn, slot, bytes) => (w.e[fn] && bytes ? w.withStrings([bytes], ([p, len]) => Number(w.e[fn](BigInt(slot), p.v, len))) : -1);
  let fontsLoaded = 0, mediaWasm = null, imgdecWasm = null, jsWasm = null;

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
    doc: null, scrollY: 0, contentH: 0, stateN: 0, cssW: 1, cssH: 1, dprQ4: 16, phys: { w: 1, h: 1 }, nav: null, navSeq: 0,
    frames: [], lastFrameMs: 0, urlAudit: null, paintQueued: false, hoverQueued: null, formVals: {}, sub: null, subTimer: 0, field: null, fieldTimer: 0,
    renderedSrc: null, find: { q: "", matches: [], idx: 0, timer: 0 }, sel: { dragging: false, x0: 0, y0: 0, x1: 0, y1: 0, text: "", rects: [], suppressClick: false, raf: 0 },
    audio: { ctx: null, src: null, buf: null, playing: false }, audioGen: 0, hasFrame: false, focusIdx: -1,
    library: { bookmarks: [], history: [], walBytes: 0, walValid: true, corruptSource: false },
  };
  let ST = { tabs: { seq: 0, active: 0, max: MAX_TABS, tabs: [] }, omni: { hits: [], idx: -1, query: "" }, findOpen: false, drawers: { markup: false, devtools: false, library: false }, zoom: 1.0 };
  let docSeq = 0, omniTimer = 0, liveTimer = 0, focusedNonTextCtl = null, lastRenderedDoc = null, lastTabSync = { id: 0, url: "", title: "" };
  const docs = new Map(), tabUrls = new Map();
  const snapshotDoc = () => S.doc && {
    doc: { ...S.doc, formVals: { ...S.formVals }, formValsSrc: S.doc.src },
    url: capStr(S.doc.url, 256), title: capStr(S.doc.title, 128), scrollY: S.scrollY, stateN: S.stateN, streaming: !!S.doc.streaming,
  };
  const stageDoc = (bag, doc) => { if (!doc) return 0; const id = ++docSeq; bag.push([id, doc]); return id; };
  const stageSnap = (bag, sn) => sn && { ...sn, doc: stageDoc(bag, sn.doc) };
  const syncDocs = (staged) => {
    const live = new Set(), liveTabs = new Set();
    for (const tb of ST.tabs.tabs || []) {
      liveTabs.add(tb.id);
      if (tb.doc > 0) live.add(tb.doc);
      for (const e of [...(tb.back || []), ...(tb.fwd || [])]) if (e.doc > 0) live.add(e.doc);
    }
    for (const [id, d] of staged) if (live.has(id)) docs.set(id, d);
    for (const id of docs.keys()) if (!live.has(id)) docs.delete(id);
    for (const tid of tabUrls.keys()) if (!liveTabs.has(tid)) tabUrls.delete(tid);
  };
  const sendCur = (type, extra = {}, domEv = null) => {
    const bag = [];
    return send(type, { ...extra, cur: stageSnap(bag, snapshotDoc()) }, domEv, bag);
  };
  const runPageKeyOrScroll = (ev) => {
    if (sendKey(ev)?.changed) { ev?.preventDefault(); repaint(); return; }
    const to = sh("pageKey", { key: ev?.key || "", shift: !!ev?.shiftKey, scrollY: S.scrollY, cssH: S.cssH, contentH: S.contentH });
    if (to) { if (to[1]) ev?.preventDefault(); scrollTo(to[0]); }
  };
  const FX = {
    dropDocs: (ids) => { for (const id of ids) docs.delete(id); },
    leaveTab: (commit) => { cancelNav(); closeField(commit); abortSubresources(); closeAudio(); },
    scrollTab: () => tabsEl.querySelector(".tab.active")?.scrollIntoView?.({ block: "nearest", inline: "nearest" }),
    cancelNav, scrollTo, resize, pill: showSubPill, runFind,
    restore: (id, sy, sn) => { const d = docs.get(id); if (d) show(d, sy || 0, sn || 0); },
    nav: (url, push) => navigate(url, { push }),
    navFresh: (url, tid = 0, did = 0) => {
      const fullUrl = (did > 0 && docs.get(did)?.url) || (tid > 0 && tabUrls.get(tid)) || url;
      S.doc = null; S.hasFrame = false;
      navigate(fullUrl, { push: false });
    },
    reshow: () => { if (S.doc) show(S.doc, S.scrollY, S.stateN); },
    focus: (id, sel) => { const el = $(id); el?.focus({ preventScroll: true }); if (sel) el?.select?.(); },
    blur: (id) => $(id)?.blur(),
    setVal: (id, v) => { const el = $(id); if (el) el.value = v; },
    copySel: () => {
      const d = () => showSubPill("Copied", 1400);
      if (navigator.clipboard?.writeText) navigator.clipboard.writeText(S.sel.text).then(d, d); else d();
    },
    findInit: () => { if (findInput.value.trim()) runFind(true); },
    findClear: () => { clearTimeout(S.find.timer); S.find = { q: "", matches: [], idx: 0, timer: 0 }; redrawOverlay(); },
    findStep: (d) => applyFindHud(d, true, true),
    onDrawer: (t) => {
      if (t === "devtools") updateDevtools();
      else if (t === "library") renderLibraryDrawer();
      else if (t === "markup") { syncMarkup(true); markup.focus({ preventScroll: true }); }
    },
    activateKey: runPageKeyOrScroll, v13Key: runPageKeyOrScroll,
    tabKey: (dir, ev) => {
      const kr = sendKey(ev);
      if (kr?.ok && kr.changed) { ev.preventDefault(); S.v13FocusedId = kr.focused_id || ""; repaint(); }
      else if (focusNextControl(dir)) ev.preventDefault();
    },
    fieldTab: (dir, ev) => { closeField(true); if (focusNextControl(dir)) ev.preventDefault(); },
    fieldSubmit: () => {
      const f = S.field; if (!f) return;
      const { ok, val } = readFieldVal(f, true);
      if (!ok) closeField(false);
      else if (!submitForm(f.ctl, val, f.kind === "password")) repaint();
    },
    fieldEsc: () => { closeField(true); viewport.focus({ preventScroll: true }); },
  };
  function send(type, payload = {}, domEv = null, staged = []) {
    const r = sh("step", { state: ST, ev: { type, ...payload } });
    if (!r) { console.warn("shell step rejected:", type); showSubPill("Shell step unavailable", 1600); return false; }
    ST = r.state; syncDocs(staged);
    if (r.prevent) domEv?.preventDefault();
    ui(r.ui);
    for (const [op, ...args] of r.fx || []) FX[op]?.(...args, domEv);
    return Boolean(r.prevent || r.fx?.length || r.ui?.length);
  }
  window.__alienShellStats = () => ({ docs: docs.size, tabs: ST.tabs.tabs.length, active: ST.tabs.active, findOpen: ST.findOpen, zoom: ST.zoom, frameInteractive: S.frameInteractive, walValid: S.library.walValid, corruptSource: !!S.library.corruptSource, scrollY: S.scrollY, url: S.doc?.url || "" });

  // ----- chrome UI & painting -----
  const syncScrollHeight = () => { E.scrollSpacer.style.height = `${Math.round(Math.max(S.cssH, S.contentH) * ST.zoom)}px`; };
  const setContentH = (h) => { S.contentH = Math.max(S.cssH, h | 0); syncScrollHeight(); };
  const isHtmlOrPdfDoc = () => Boolean(S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf"));
  const canInput = () => !isHtmlOrPdfDoc() || G.canDispatchPageInput(S);
  const resetFocus = () => { S.focusIdx = -1; S.v13FocusedId = ""; focusedNonTextCtl = null; closeField(false); };
  const showBootMsg = (text) => ui([["boot-msg", "hidden", false], ["boot-msg", "textContent", text]]);
  const setLoading = (onFlag) => {
    ui(sh("chrome", { op: "loading", on: !!onFlag }));
    if (!onFlag) setTimeout(() => { progress.classList.remove("done"); if (!document.body.classList.contains("loading")) progBar.style.width = "0%"; }, 450);
  };
  const setUrlBar = (url, via = "") => ui(sh("chrome", { op: "urlBar", url: String(url || ""), via: String(via || ""), focused: document.activeElement === urlInput }));
  const updateStarButton = () => ui(sh("chrome", { op: "star", url: S.doc?.url || "", bookmarks: S.library.bookmarks })?.ops);
  function blit(srcWasm = W) {
    ctx.putImageData(srcWasm.frameImage(S.phys.w, S.phys.h), 0, 0);
    S.hasFrame = true; S.lastFrameWasm = srcWasm; S.lastFrameDoc = S.doc; bootMsg.hidden = true;
    const f = S.find, fresh = ST.findOpen && (f.contentRev === undefined || S.presentedContentRev === undefined || f.contentRev === S.presentedContentRev);
    let visActive = -1;
    const visMatches = fresh ? f.matches.filter((m, i) => {
      const ok = m.fixed || (m.y - S.scrollY + m.h > 0 && m.y - S.scrollY < S.cssH);
      if (ok && i === f.idx) visActive = 0; // updated below
      return ok;
    }) : [];
    if (visActive === 0) visActive = visMatches.indexOf(f.matches[f.idx]);
    const boxes = isHtmlOrPdfDoc() && (S.sel.rects.length || visMatches.length)
      ? sh("overlay", { sel: S.sel.rects, matches: visMatches, activeIdx: visActive, scrollY: S.scrollY, cssW: S.cssW, cssH: S.cssH, ...S.phys })
      : null;
    if (!boxes?.length) return;
    ctx.save(); ctx.lineWidth = Math.max(1, Math.round((S.phys.w / S.cssW) * 1.5)); ctx.strokeStyle = "rgba(230, 110, 0, 0.95)";
    for (const [x, y, w, h, k] of boxes) {
      ctx.fillStyle = ["rgba(26, 115, 232, 0.28)", "rgba(255, 214, 0, 0.30)", "rgba(255, 140, 0, 0.40)"][k]; ctx.fillRect(x, y, w, h);
      if (k === 2) ctx.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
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
      loadMediaWasm().then(() => { if (S.doc === d) renderDoc(); }).catch((e) => { const m = String(e?.message || "Media module load failed"); if (S.doc === d) showBootMsg(`PDF error: ${m}`); showSubPill(m, 2200); });
      return null;
    }
    const info = host.callStrJson(lean ? "browser_media_load_pdf_json" : "browser_web_load_pdf_json", [d.url, d.pdfBytes.subarray(0, MAX_PDF_BYTES)], [S.cssW, S.cssH, dark]);
    if (info?.ok) { d.title = info.title || d.title || "PDF Document"; d.meta = info; S.contentH = Math.max(S.cssH, info.content_h | 0); }
    if (!lean) return paintWeb(true);
    if (!info?.ok || !info.html) return { n: -1, error: info?.error || "PDF decode failed" };
    const r = renderHtmlBuf("about:pdf", H.boundedUtf8(info.html, MAX_DOC_BYTES), dark); syncWebMeta(null); return r;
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
    return Object.assign(TW.withStrings([src], (s) => TW.call("browser_render_aml_hidpi_rgba", [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, prefersDark() ? 1 : 0, 0], TW.frame, frameBytes(), true)), { srcWasm: TW });
  }
  const withFn = (fn) => [W, mediaWasm].find((w) => w?.e?.[fn]) || null;
  function repaint() {
    if (!S.doc) return;
    const t0 = performance.now(), r = isHtmlOrPdfDoc() ? paintWeb(true) : paintAml();
    if (isHtmlOrPdfDoc() && r.n === -1 && !r.error) return renderDoc();
    finishFrame(r, t0);
  }
  function finishFrame(r, t0) {
    const ms = performance.now() - t0;
    if (r.n === frameBytes()) {
      const paint = () => blit(r.srcWasm || W); let committed = true; S.blitInFlight = true;
      try {
        if (isHtmlOrPdfDoc()) {
          const wm = W.callJson("browser_web_meta_json", []);
          const meta = wm ? { ok: !!wm.ok, frame_id: wm.frame_id, frame_complete: wm.frame_complete, content_rev: wm.content_rev } : null;
          const af = sh("chrome", { op: "adoptFrame", meta, atomic: typeof W.e.browser_web_prepare_commit_frame === "function", prev: S.presentedFrameId | 0 });
          if (af?.updateRev) S.presentedContentRev = af.contentRev;
          if (!af) {
            S.presentedFrameId = 0; S.frameInteractive = false; committed = false;
          } else {
            S.presentedFrameId = af.fid; S.frameInteractive = af.ok;
            if (af.ok) committed = G.atomicHostCommitFrame(W, S.presentedFrameId, paint);
            else paint();
          }
        } else paint();
      } finally { S.blitInFlight = false; }
      if (!committed) { S.presentedFrameId = 0; S.frameInteractive = false; }
      canvas.style.visibility = committed ? "visible" : "hidden";
      S.lastFrameMs = ms; S.frames.push(ms); if (S.frames.length > 120) S.frames.shift();
      const rawUrl = S.doc?.url || "", rawTitle = S.doc?.title || "";
      ui(sh("chrome", { op: "frame", ms, title: capStr(rawTitle, 128) }));
      if (S.doc) {
        const aid = ST.tabs.active;
        if (lastTabSync.id !== aid || lastTabSync.url !== rawUrl || lastTabSync.title !== rawTitle) {
          lastTabSync = { id: aid, url: rawUrl, title: rawTitle };
          send("label", { url: capStr(rawUrl, 256), title: capStr(rawTitle, 128) });
        }
      }
    } else { S.frameInteractive = false; if (r.error) showBootMsg(`Render error: ${r.error}`); }
    updateDevtools();
  }
  const requestPaint = () => { if (!S.paintQueued) { S.paintQueued = true; requestAnimationFrame(() => { S.paintQueued = false; repaint(); }); } };
  const clampY = (y) => Math.round(clamp(y, 0, Math.max(0, S.contentH - S.cssH)));
  const setScrollY = (y) => { const ny = clampY(y); if (ny !== S.scrollY) { S.scrollY = ny; positionField(); requestPaint(); } return ny; };
  function scrollTo(y) { const top = Math.round(clampY(y) * ST.zoom); if (Math.round(scroller.scrollTop) !== top) scroller.scrollTop = top; setScrollY(y); }
  function resize() {
    const view = sh("viewport", { w: scroller.clientWidth || viewport.clientWidth, h: viewport.clientHeight, zoom: ST.zoom, dpr: window.devicePixelRatio || 1 });
    if (!view) return;
    const { rawW, rawH, ...dims } = view, { cssW, cssH, dprQ4, phys } = dims, width = `${rawW}px`, height = `${rawH}px`;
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
  const tabTitle = (d) => (!d ? "New Tab" : urlBarWithWasm(mediaWasm, d.url, "", d.title).tab_title);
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
  const refreshPanels = () => { startSubresources(); if (ST.findOpen) runFind(false); if (!drawerMarkup.hidden) syncMarkup(true); };
  function show(doc, scrollY = 0, stateN = 0) {
    abortSubresources(); closeAudio(); clearSelection(false); resetFocus(); press(btnReader, doc.readerOn);
    doc.loadGen = (doc.loadGen || 0) + 1;
    Object.assign(S, { doc, formVals: { ...doc.formVals }, scrollY, stateN, contentH: S.cssH });
    syncScrollHeight();
    scroller.scrollTop = Math.round(scrollY * ST.zoom);
    setUrlBar(doc.url, doc.via);
    if (!isHtmlOrPdfDoc()) ui(sh("chrome", { op: "frame", ms: S.lastFrameMs || 0, title: capStr(doc.title, 128) }));
    try { W.e.browser_web_clear_subresources?.(); } catch {}
    renderDoc(); restoreFormVals(); updateStarButton();
    if (scrollY) scrollTo(scrollY);
    refreshPanels();
    const qs = new URLSearchParams(location.search); qs.delete("proxy");
    if (doc.url === HOME_URL || doc.via === "local-pdf") qs.delete("url"); else qs.set("url", doc.url);
    history.replaceState(null, "", qs.toString() ? `?${qs}` : location.pathname);
  }
  async function navigate(raw, { push = true } = {}) {
    const url = urlBarWithWasm(mediaWasm, raw).normalized; if (!url) return;
    S.nav?.abort();
    const ctl = new AbortController(), seq = ++S.navSeq, prev = snapshotDoc(), biKind = sh("builtin", { url }), t0 = performance.now();
    S.nav = ctl; S.hostRealmEpoch = (S.hostRealmEpoch || 0) + 1; let pushed = false;
    const current = () => seq === S.navSeq && !ctl.signal.aborted;
    const commit = (doc) => {
      if (!current()) return;
      const bag = [], cur = !pushed && push ? stageSnap(bag, prev) : null;
      const ok = send("commit", {
        push: push && !pushed && !!prev, cur, doc: stageDoc(bag, doc),
        url: capStr(doc.url, 256), title: capStr(doc.title, 128), streaming: !!doc.streaming,
      }, null, bag);
      if (!ok) return;
      tabUrls.set(ST.tabs.active, doc.url);
      lastTabSync = { id: ST.tabs.active, url: doc.url || "", title: doc.title || "" };
      pushed = true;
      show(doc);
      if (doc.via !== "error" && doc.via !== "blocked" && !doc.streaming) recordHistory(doc.url, tabTitle(doc));
    };
    const replace = (doc) => {
      const bag = [];
      const ok = send("replace", {
        doc: stageDoc(bag, doc), url: capStr(doc.url, 256), title: capStr(doc.title, 128), streaming: !!doc.streaming,
      }, null, bag);
      if (!ok) return false;
      resetFieldForNewHtml(S, doc.kind === "html" ? doc.src : null, closeField);
      S.doc = doc;
      tabUrls.set(ST.tabs.active, doc.url);
      lastTabSync = { id: ST.tabs.active, url: doc.url || "", title: doc.title || "" };
      setUrlBar(doc.url, doc.via);
      renderDoc();
      return true;
    };
    const commitPdf = (u, pdfBytes, via) => commit({ kind: "pdf", url: u, pdfBytes, title: u.split("/").pop() || "PDF", via, fetchMs: performance.now() - t0 });
    pill.classList.remove("show"); setUrlBar(url, biKind ? "builtin" : "loading");
    if (biKind) {
      setLoading(false); S.nav = null; S.urlAudit = { ok: true, canonical: url, origin: url.startsWith("about:") ? "about:" : "aml://", builtin: true };
      const res = await resolveBuiltinDoc(url, biKind);
      if (!current()) return;
      commit(res.doc);
      if (res.wav) decodeAndLoadWav(res.wav, "440 Hz C-Major Chime (about:audio)").catch(() => {});
      return;
    }
    const audit = S.urlAudit = W.callStrJson("browser_audit_url_json", [url]);
    if (!audit?.ok) { setLoading(false); S.nav = null; commit(errDoc(url, "blocked", audit?.error)); return; }
    const canonical = audit.canonical || url, fetchPdf = (u) => fetchBoundedWithFallback(u, ctl.signal, MAX_PDF_BYTES, DIRECT_TIMEOUT_MS, PROXY_TIMEOUT_MS, mediaWasm, "PDF exceeds 4 MiB limit");
    setLoading(true);
    try {
      if (isPdfUrlOrType(canonical, "")) { const { bytes, via } = await fetchPdf(canonical); commitPdf(canonical, bytes, via); return; }
      const onPartial = ({ html, via, themed, effectiveUrl, received, total }) => {
        if (!current()) return;
        const finalUrl = effectiveUrl || canonical;
        const st = sh("chrome", { op: "stream", received, total, url: String(finalUrl), head: html.startsWith("%PDF-") ? "%PDF-" : amlProbe(html) });
        ui(st?.ops);
        if (!st?.skip) (pushed ? replace : commit)({ kind: "html", url: finalUrl, src: html, title: "", via, themed, streaming: true });
      };
      const { html, via, themed, effectiveUrl, csp } = await fetchUrlHtml(canonical, ctl.signal, onPartial, loadShellWasm, () => mediaWasm);
      if (!current()) return;
      const finalUrl = effectiveUrl || canonical;
      if (html.startsWith("%PDF-")) { commitPdf(finalUrl, (await fetchPdf(finalUrl).catch(() => null))?.bytes || TE.encode(html), via); return; }
      const doc = { kind: docKind(finalUrl, html).amlDoc ? "aml" : "html", url: finalUrl, src: html, title: "", via, themed, headerCsp: csp || "", fetchMs: performance.now() - t0 };
      if (!pushed) { commit(doc); return; }
      const keepY = S.scrollY;
      if (!replace(doc)) return;
      recordHistory(doc.url, tabTitle(doc));
      if (keepY) scrollTo(keepY);
      refreshPanels();
    } catch (err) { commit(errDoc(canonical, "network", String(err?.message || err))); }
    finally { if (seq === S.navSeq) { setLoading(false); S.nav = null; } }
  }
  function cancelNav() { S.navSeq++; S.nav?.abort(); S.nav = null; setLoading(false); }

  // ----- pointer, keyboard & omnibox -----
  const localPoint = (ev) => { const r = canvas.getBoundingClientRect(); return G.localDevPointFromRect(ev.clientX, ev.clientY, r, canvas.width, canvas.height, ST.zoom, [r, scroller.getBoundingClientRect()]); };
  const followLink = (navUrl, newTab = false) => {
    const bag = [], cur = newTab ? stageSnap(bag, snapshotDoc()) : null;
    const target = navUrl ? resolveHref(navUrl, S.doc.url) : "";
    return send("follow", { navUrl: String(navUrl || ""), baseUrl: String(S.doc?.url || ""), target, newTab, cur }, null, bag);
  };
  const clearSelection = (repaintNow = true) => { if (S.sel.text || S.sel.rects.length) { S.sel.text = ""; S.sel.rects = []; if (repaintNow) redrawOverlay(); } };
  async function click(pt, inNewTab = false) {
    const d = S.doc; if (!d || !pt.inside) return;
    if (!isHtmlOrPdfDoc()) {
      const r = withFn("browser_aml_hidpi_click_json")?.callStrJson("browser_aml_hidpi_click_json", [H.boundedUtf8(d.src, MAX_AML_BYTES)], [S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, pt.x, pt.y]);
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
    ui(sh("chrome", { op: "hover", href: r?.href ? resolveHref(r.href, S.doc.url) : "", info: !!info, cursor: r?.cursor || "", interactive: !!r?.interactive }));
  }
  function updateDragSelect() {
    S.sel.raf = 0; if (!isHtmlOrPdfDoc() || !W.e.browser_web_select_text_json) return;
    const r = W.callJson("browser_web_select_text_json", [S.sel.x0, S.sel.y0, S.sel.x1, S.sel.y1]);
    S.sel.text = r?.text || ""; S.sel.rects = r?.rects || []; redrawOverlay();
  }
  scroller.addEventListener("scroll", () => setScrollY(scroller.scrollTop / ST.zoom), { passive: true });
  const endDrag = () => { S.sel.dragging = false; };
  on(canvas, {
    pointerdown: (ev) => {
      if (ev.pointerType !== "mouse" || ev.button !== 0 || !G.canDispatchPageInput(S) || !isHtmlOrPdfDoc()) return;
      const p = localPoint(ev), y = p.y + S.scrollY;
      Object.assign(S.sel, { dragging: true, suppressClick: false, x0: p.x, y0: y, x1: p.x, y1: y });
    },
    pointerup: endDrag, pointercancel: endDrag,
    click: (ev) => { if (S.sel.suppressClick) { S.sel.suppressClick = false; return; } if (canInput()) { clearSelection(true); click(localPoint(ev), ev.ctrlKey || ev.metaKey); } },
    auxclick: (ev) => { if (ev.button === 1 && canInput()) { ev.preventDefault(); click(localPoint(ev), true); } },
    pointermove: (ev) => {
      if (ev.pointerType !== "mouse" || !canInput()) return;
      const p = localPoint(ev), py = p.y + S.scrollY;
      if (!S.sel.dragging) { if (!S.hoverQueued) requestAnimationFrame(() => { const q = S.hoverQueued; S.hoverQueued = null; hover(q.x, q.y); }); S.hoverQueued = p; }
      else if (Math.hypot(p.x - S.sel.x0, py - S.sel.y0) > 6) { Object.assign(S.sel, { suppressClick: true, x1: p.x, y1: py }); S.sel.raf ||= requestAnimationFrame(updateDragSelect); }
    },
    pointerleave: () => { endDrag(); ui(sh("chrome", { op: "hover", href: "", info: true, cursor: "default" })); },
  });
  async function openDroppedPdf(file) {
    const bytes = file.size > MAX_PDF_BYTES ? null : new Uint8Array(await file.arrayBuffer());
    if (!bytes || bytes.length > MAX_PDF_BYTES) { showSubPill("PDF exceeds 4 MiB limit", 2000); return; }
    if (!isPdfBytes(bytes) && !isPdfUrlOrType(file.name, "")) { showSubPill("Drop a .pdf file to open zero-cap", 1800); return; }
    cancelNav();
    const doc = { kind: "pdf", url: `file://${file.name}`, pdfBytes: bytes, title: file.name, via: "local-pdf" };
    const bag = [], cur = stageSnap(bag, snapshotDoc());
    const ok = send("commit", { push: true, cur, doc: stageDoc(bag, doc), url: capStr(doc.url, 256), title: capStr(doc.title, 128), streaming: false }, null, bag);
    if (!ok) return;
    tabUrls.set(ST.tabs.active, doc.url);
    lastTabSync = { id: ST.tabs.active, url: doc.url, title: doc.title };
    show(doc);
  }
  const sendKey = (ev) => (W.e.browser_web_key_json && S.doc?.kind === "html" ? W.callStrJson("browser_web_key_json", [ev.key], [ev.shiftKey ? 1n : 0n]) : null);
  on(viewport, {
    dragover: (ev) => { if (Array.from(ev.dataTransfer?.types || []).includes("Files")) { ev.preventDefault(); viewport.classList.add("drop-active"); } },
    dragleave: (ev) => { if (!viewport.contains(ev.relatedTarget)) viewport.classList.remove("drop-active"); },
    drop: (ev) => {
      ev.preventDefault();
      viewport.classList.remove("drop-active");
      const f = ev.dataTransfer?.files?.[0];
      if (f) openDroppedPdf(f).catch(() => showSubPill("Could not read dropped PDF", 1800));
    },
    keydown: (ev) => {
      if (ev.target === fieldInput || ev.target === fieldArea || !canInput()) return;
      send("pageKey", {
        key: ev.key, shift: ev.shiftKey, mod: ev.ctrlKey || ev.metaKey, alt: ev.altKey,
        focusedNonText: !!focusedNonTextCtl, hasV13Focus: !!S.v13FocusedId,
        scrollY: S.scrollY, cssH: S.cssH, contentH: S.contentH,
      }, ev);
    },
  });
  function focusNextControl(dir) {
    if (!isHtmlOrPdfDoc() || !W.e.browser_web_focus_next_json) return false;
    const reply = W.callJson("browser_web_focus_next_json", [S.focusIdx, dir]); focusedNonTextCtl = null;
    const step = sh("formOp", { act: "focusStep", prevIdx: S.focusIdx, dir, reply, scrollY: S.scrollY, cssH: S.cssH });
    if (!step?.ok) { if (step?.reset) { S.focusIdx = -1; closeField(true); } return false; }
    S.focusIdx = step.nextIdx; if (step.scrollTo != null) scrollTo(step.scrollTo);
    if (step.mode === "open") { openField(reply, reply.kind); return true; }
    focusedNonTextCtl = reply; closeField(true); repaint(); showSubPill(step.pill, 1600); return true;
  }
  document.addEventListener("keydown", (ev) => {
    const mod = ev.ctrlKey || ev.metaKey; if (!mod && !ev.altKey) return;
    sendCur("hotkey", { key: ev.key, mod, alt: ev.altKey, editing: /^(?:INPUT|TEXTAREA)$/.test(ev.target?.tagName), selection: !!S.sel.text }, ev);
  });
  const closeOmniDrop = () => { clearTimeout(omniTimer); send("omniClose"); };
  async function runOmniboxSearch() {
    const q = urlInput.value.trim(); if (!q) { closeOmniDrop(); return; }
    const native = W.e.browser_omnibox_search_json, host = native ? W : await mediaOrNull();
    if (!host || urlInput.value.trim() !== q) { closeOmniDrop(); return; }
    const corpus = H.shText("omniCorpus", {
      docs: !!native,
      bookmarks: S.library.bookmarks,
      history: S.library.history,
      tabs: ST.tabs.tabs.map((t) => [docs.get(t.doc)?.url || tabUrls.get(t.id) || t.url || "", t.title || ""]),
    });
    const hits = host.callStrJson(native ? "browser_omnibox_search_json" : "browser_media_omnibox_host_json", [corpus, H.boundedUtf8(q, 256)]);
    send("omniResults", { query: q, hits: Array.isArray(hits) ? hits : [] });
  }
  E.urlForm.addEventListener("submit", (ev) => {
    ev.preventDefault();
    clearTimeout(omniTimer);
    send("omniSubmit", { input: urlInput.value, hasDoc: !!S.doc, docUrl: S.doc?.url || "" });
  });
  omniDrop.addEventListener("click", (ev) => {
    const row = ev.target.closest(".omni-item");
    if (row) {
      ev.preventDefault();
      clearTimeout(omniTimer);
      send("omniPick", { index: [...omniDrop.children].indexOf(row) });
    }
  });
  on(urlInput, {
    focus: () => setTimeout(() => urlInput.select(), 0), input: () => { closeOmniDrop(); omniTimer = setTimeout(runOmniboxSearch, 35); },
    keydown: (ev) => send("omniKey", { key: ev.key, hasDoc: !!S.doc, docUrl: S.doc?.url || "" }, ev),
    blur: (ev) => { if (!omniDrop.contains(ev.relatedTarget)) { setTimeout(closeOmniDrop, 180); if (S.doc && !urlInput.value.trim()) urlInput.value = S.doc.url; } },
  });
  const tabIdAt = (ev) => Number(ev.target.closest(".tab")?.dataset.id || 0);
  on(tabsEl, {
    click: (ev) => { const id = tabIdAt(ev); if (id) sendCur(ev.target.closest(".tab-close") ? "close" : "switch", { id }); },
    auxclick: (ev) => { const id = ev.button === 1 ? tabIdAt(ev) : 0; if (id) { ev.preventDefault(); send("close", { id }); } },
  });
  const resetJsDocState = (d) => Object.assign(d, { jsState: {}, jsFetchCache: {}, jsLastApplyJson: null, jsClickKeys: [], jsBooted: false, jsBooting: false });

  // ----- Reader Mode, Persistent Library & Retheme -----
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
    const { src, title, themed, url, base } = d, info = sh("chrome", { op: "readerHud", r, origTitle: title }) || { title, hud: "Reader Mode" };
    Object.assign(resetJsDocState(d), { loadGen: (d.loadGen || 0) + 1, readerOn: true, readerOrig: { src, title, themed, url, base, scrollY: S.scrollY }, src: r.html, title: info.title, themed: true, base: "about:reader" });
    press(btnReader, true); S.scrollY = scroller.scrollTop = 0; renderDoc(); showSubPill(info.hud, 2000);
  }
  let persistPromise = null, alienFsQueue = Promise.resolve(), alienFsHydrated = false, readerAiModPromise = null;
  const ensureAlienFsPersist = () => (persistPromise ||= Promise.all([import(`./browser_persist_alienfs.mjs?v=${ASSET_VER}`), loadShellWasm()]).then(([m, mw]) => m.createAlienFsPersist("alien_browser_state", mw)).catch(() => null));
  const parseJsonPayload = (u8) => { try { return u8 ? JSON.parse(TD.decode(u8)) : null; } catch { return null; } };
  const importLegacyWal = (b64) => withFn("browser_storage_import_wal")?.callStrJson("browser_storage_import_wal", [bytesFromBase64(b64), WAL_SALT]);
  const hasPersistedLibraryFlag = () => lsGet(V14_KEY) === "1" || !!lsGet(WAL_STORAGE_KEY);
  const bytesToBase64 = (u8) => { let bin = ""; for (let i = 0; i < u8.length; i += 0x8000) bin += String.fromCharCode(...u8.subarray(i, i + 0x8000)); return btoa(bin); };
  const checkLibAction = (action) => { const r = sh("chrome", { op: "libAction", action }); if (r?.pill && !r.ok) showSubPill(r.pill, 1800); return r?.ok !== false; };
  const isValidLib = (o, needHist = false) => Array.isArray(o?.bookmarks) && (!needHist || Array.isArray(o?.history));
  const setLib = (m, walBytes = S.library.walBytes, walValid = S.library.walValid, corruptSource = S.library.corruptSource) => {
    if (m?.ok) S.library = { bookmarks: m.bookmarks, history: m.history, walBytes, walValid: !!walValid, corruptSource: !!corruptSource };
    return !!m?.ok;
  };
  const markCorruptLib = () => { S.library.walValid = false; S.library.corruptSource = true; };
  const keepCorruptHist = (delta) => { markCorruptLib(); setLib(applyLib(null, null, delta), S.library.walBytes, false, true); return "saved"; };
  const applyLib = (base, inc, delta, maxB = 0) => applyLibraryWithFallback(mediaWasm, Array.isArray(base?.bookmarks) ? base : S.library, inc, delta, maxB);
  async function hydrateAlienFs() {
    if (alienFsHydrated) return;
    const legacy = lsGet(WAL_STORAGE_KEY), be = hasPersistedLibraryFlag() && await ensureAlienFsPersist();
    try {
      const fr = be ? await be.load() : null;
      if (fr?.payload) {
        const parsed = parseJsonPayload(fr.payload);
        if (isValidLib(parsed)) setLib(applyLib(S.library, parsed, null), fr.payload.byteLength, be.durable, false);
        else markCorruptLib();
      } else if (be && legacy) {
        const leg = importLegacyWal(legacy), mig = isValidLib(leg, true) ? applyLib(S.library, leg, null, 262112) : null;
        if (!mig?.ok) { markCorruptLib(); return; }
        const res = await be.update((ex) => {
          const exObj = ex ? parseJsonPayload(ex) : null;
          if (ex && !isValidLib(exObj)) { markCorruptLib(); return null; }
          setLib(exObj ? applyLib(S.library, exObj, null) : mig);
          return exObj ? null : TE.encode(mig.blob_json);
        });
        if (res) { S.library.walBytes = mig.blob_bytes; S.library.walValid = !!res.durable; S.library.corruptSource = false; if (res.durable) lsSet(V14_KEY, "1"); }
      }
    } catch { markCorruptLib(); } finally { alienFsHydrated = true; updateStarButton(); }
  }
  function loadLibraryFromWal() {
    if (!W.e.browser_storage_export_wal) { alienFsQueue = hydrateAlienFs(); return; }
    const rawB64 = lsGet(WAL_STORAGE_KEY); if (!rawB64) return;
    let ok = false;
    try { const m = importLegacyWal(rawB64); ok = isValidLib(m, true) && setLib(applyLib(S.library, m, null), bytesFromBase64(rawB64).length, true, false); } catch {}
    if (!ok) markCorruptLib();
  }
  function saveNativeWal(delta) {
    const write = () => {
      try {
        const cur = localStorage.getItem(WAL_STORAGE_KEY), curObj = cur ? importLegacyWal(cur) : null;
        if (cur && !isValidLib(curObj, true) && delta?.histAdd) return keepCorruptHist(delta);
        const res = applyLib(curObj, null, delta);
        if (!res?.ok || !checkLibAction(res.action)) return false;
        const wal = W.callStrRaw("browser_storage_export_wal", [res.blob_json, WAL_SALT], [], W.json, 16384, 2097152);
        if (wal?.length) { localStorage.setItem(WAL_STORAGE_KEY, bytesToBase64(wal)); setLib(res, wal.length, true, false); }
        return res.action;
      } catch { S.library.walValid = false; return "saved"; }
    };
    return navigator.locks?.request ? navigator.locks.request(WAL_STORAGE_KEY, write).catch(() => "saved") : write();
  }
  async function saveAlienFs(delta) {
    await hydrateAlienFs();
    if (S.library.corruptSource && delta?.histAdd) return keepCorruptHist(delta);
    const be = await mediaOrNull() ? await ensureAlienFsPersist() : null;
    if (!be) { S.library.walValid = false; return false; }
    let applied = null;
    const res = await be.update((latest) => {
      const latestObj = latest ? parseJsonPayload(latest) : null;
      if (latest && !isValidLib(latestObj) && delta?.histAdd) { keepCorruptHist(delta); return null; }
      applied = applyLib(latestObj, null, delta, 262112);
      if (!applied?.ok) throw new RangeError(applied?.error || "ERR_QUOTA: 256 KiB ceiling exceeded");
      if (!checkLibAction(applied.action)) return null;
      setLib(applied);
      return TE.encode(applied.blob_json);
    });
    if (!res) return false;
    S.library.walBytes = applied.blob_bytes; S.library.walValid = !!res.durable; S.library.corruptSource = false;
    if (res.durable) lsSet(V14_KEY, "1"); else showSubPill("Storage unavailable: library is session-only", 2200);
    updateStarButton(); return applied.action;
  }
  function saveLibraryToWal(delta) {
    if (S.library.corruptSource && delta?.histAdd) return Promise.resolve(keepCorruptHist(delta));
    if (sh("chrome", { op: "libPlan", delta, bookmarks: S.library.bookmarks, history: S.library.history, hasFlag: hasPersistedLibraryFlag() })?.skipPersist) {
      setLib(applyLib(null, null, delta)); return Promise.resolve("saved");
    }
    return (alienFsQueue = alienFsQueue.then(() => (W.e.browser_storage_export_wal ? saveNativeWal(delta) : saveAlienFs(delta))).catch(() => { S.library.walValid = false; return false; }));
  }
  const recordHistory = (url, title) => saveLibraryToWal({ histAdd: [url, title || url] }).then(() => { if (!drawerLibrary.hidden) renderLibraryDrawer(); });
  const renderLibraryDrawer = () => ui(sh("library", S.library));
  drawerLibrary.addEventListener("click", async (ev) => {
    const url = ev.target.closest(".lib-item")?.querySelector(".lib-link").dataset.url;
    if (ev.target.closest(".lib-link")) navigate(url);
    else if (ev.target.closest(".lib-del") && sh("chrome", { op: "star", url, bookmarks: S.library.bookmarks })?.on) { await saveLibraryToWal({ remove: url }); updateStarButton(); renderLibraryDrawer(); }
  });
  async function rethemeCurrentDoc() {
    const d = S.doc, plan = sh("chrome", { op: "retheme", hasDoc: !!d, live: !!d?.live, readerOn: !!d?.readerOn, kind: d?.kind || "", hasErrMeta: !!d?.errMeta, url: d?.url || "" });
    if (!plan || plan === "none") return;
    const keepY = S.scrollY, repaintKeep = (src) => { if (src) d.src = src; S.scrollY = keepY; renderDoc(); };
    if (plan === "reader") { const cur = stillCurrent(d), r = await extractReaderHtml(d.readerOrig.src, d.readerOrig.title); if (cur() && d.readerOn && r?.ok && r.html) repaintKeep(r.html); }
    else if (plan === "pdf") repaintKeep();
    else if (plan === "errMeta") repaintKeep(errorPageWithWasm(mediaWasm, ...d.errMeta));
    else if (plan === "builtin") { const { doc } = await resolveBuiltinDoc(d.url, sh("builtin", { url: d.url }), false); if (S.doc === d && doc.kind !== "pdf" && doc.via !== "error") { d.kind = doc.kind; repaintKeep(doc.src); } }
  }

  // ----- Pure-Alien WAV/FLAC audio player -----
  function stopAudio() {
    const s = S.audio.src;
    S.audio.src = null; S.audio.playing = false; audioPlay.textContent = "\u25b6";
    if (s) { try { s.onended = null; s.stop(); s.disconnect(); } catch {} }
  }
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
    const nav0 = S.navSeq, gen0 = ++S.audioGen; stopAudio(); a.ctx ||= new AC();
    if (a.ctx.state === "suspended") { try { await a.ctx.resume(); } catch { return; } }
    if (S.navSeq !== nav0 || S.audioGen !== gen0 || !a.buf || !a.ctx) return;
    stopAudio();
    const abuf = a.ctx.createBuffer(a.buf.channels.length, a.buf.frames, a.buf.rate), src = a.ctx.createBufferSource();
    a.buf.channels.forEach((chBuf, c) => abuf.copyToChannel(chBuf, c));
    src.buffer = abuf; src.connect(a.ctx.destination); src.onended = () => { if (a.src === src) stopAudio(); };
    a.src = src; a.playing = true; audioPlay.textContent = "\u23f8"; src.start(0);
  }

  // ----- async external CSS + images -----
  function showSubPill(text, hideMs = 0) {
    clearTimeout(showSubPill.t); subPill.classList.toggle("show", !!text);
    if (text) subPill.textContent = text;
    if (text && hideMs) showSubPill.t = setTimeout(() => subPill.classList.remove("show"), hideMs);
  }
  const abortSubresources = () => { S.sub?.ctl.abort(); S.sub = null; clearTimeout(S.subTimer); S.subTimer = 0; showSubPill(""); };
  async function transcodeToPng(bytes, type, imgTotal) {
    if (typeof createImageBitmap !== "function") return null;
    const bmp = await createImageBitmap(new Blob([bytes], { type: type || "application/octet-stream" }));
    try {
      const sz = sh("subOp", { act: "scale", bw: bmp.width, bh: bmp.height, imgTotal });
      if (!sz?.w || !sz?.h) return null;
      const cv = Object.assign(document.createElement("canvas"), { width: sz.w, height: sz.h });
      cv.getContext("2d").drawImage(bmp, 0, 0, sz.w, sz.h);
      const blob = await new Promise((res) => cv.toBlob(res, "image/png"));
      return blob ? new Uint8Array(await blob.arrayBuffer()) : null;
    } finally { bmp.close?.(); }
  }
  const putDecoded = (st, iw, url, bytes, isDataUri) => { const dec = H.decodeImageViaImgdecWasm(iw, bytes, isDataUri); return !!dec && st.live() && H.putImageRgbaOnWasm(W, url, dec.w, dec.h, dec.rgba) === 0; };
  function startSubresources() {
    abortSubresources(); const d = S.doc; if (!d) return;
    const list = (/^https?:/i.test(d.base || d.url) && W.callJson("browser_web_subresources_json", [])) || {}, domRev = () => Number(W.e.browser_web_dom_tree_rev?.() || 0);
    const hasInline = W.e.browser_web_has_inline_media ? Number(W.e.browser_web_has_inline_media()) === 1 : !!list.has_inline_media;
    const plan = sh("subOp", { act: "plan", kind: d.kind, streaming: !!d.streaming, via: d.via || "", url: d.base || d.url || "", ...list, hasInline });
    if (!plan?.active) return;
    const ctl = new AbortController(), inst = W, rev = domRev();
    const st = S.sub = {
      ctl, doc: d, cssTotal: plan.cssTotal, cssOk: 0, imgTotal: plan.imgTotal, imgOk: 0, cssNext: 0, cssRes: new Array(plan.cssTotal),
      live: () => S.sub === st && !ctl.signal.aborted && S.doc === d && W === inst, sameDom: () => st.live() && domRev() === rev,
      fetch: (url, maxBytes) => fetchBoundedWithFallback(url, ctl.signal, maxBytes, 4000, 6000, mediaWasm),
    };
    const prog = () => sh("subOp", { act: "progress", cssOk: st.cssOk, cssTotal: st.cssTotal, imgOk: st.imgOk, imgTotal: st.imgTotal }) || "";
    const note = () => { if (st.live()) showSubPill(prog()); };
    const subRepaint = () => { if (S.doc?.kind !== "html") return; repaint(); if (syncWebMeta(S.doc)) syncScrollHeight(); if (ST.findOpen && S.find.q) runFind(false); };
    const sched = () => { S.subTimer ||= setTimeout(() => { S.subTimer = 0; if (st.live()) subRepaint(); }, 140); };
    const loadCss = async (url, i) => {
      const res = await st.fetch(url, SUB_CSS_BYTES).catch(() => null);
      if (!st.live()) return;
      st.cssRes[i] = res && { url, text: TD.decode(res.bytes) };
      for (; st.cssRes[st.cssNext] !== undefined; st.cssNext++) {
        const r = st.cssRes[st.cssNext];
        if (r && W.callStrRc("browser_web_add_css", [r.url, H.boundedUtf8(r.text, SUB_CSS_BYTES)]) === 0) { st.cssOk++; sched(); }
      }
    };
    const loadImg = async (url) => {
      const { bytes, type } = await st.fetch(url, SUB_IMG_BYTES); if (!st.live()) return;
      if (wasmProfile === "full") {
        const add = (b) => W.callStrRc("browser_web_add_image", [url, b]) === 0;
        const ok = add(bytes) || (streamPrepWithWasm(mediaWasm, bytes.subarray(0, 4096), type, 2) !== "1" && !!(await transcodeToPng(bytes, type, st.imgTotal).catch(() => null).then((p) => p && st.live() && add(p))));
        if (ok) { st.imgOk++; sched(); }
      } else { const iw = await loadImgdecWasm(); if (iw && st.live() && putDecoded(st, iw, url, bytes, false)) { st.imgOk++; sched(); } }
    };
    const loadInline = async () => {
      const iw = await loadImgdecWasm(); if (!iw || !st.sameDom()) return;
      const items = H.extractInlineMediaViaImgdecWasm(iw, st.doc.src || "", 24); st.imgTotal += items.length - 1;
      for (const it of items) { if (!st.sameDom()) break; if (it?.key && it.payload && putDecoded(st, iw, it.key, TE.encode(it.payload), H.isInlineMediaDataUri(it))) { st.imgOk++; sched(); } }
    };
    const loadAudio = async (url) => { const { bytes } = await st.fetch(url, MAX_WAV_BYTES); if (st.live()) await decodeAndLoadWav(bytes, url.split("/").pop() || "WAV Audio"); };
    showSubPill(plan.pill);
    const jobs = [...plan.css.map((u, i) => () => loadCss(u, i)), ...plan.imgs.map((u) => () => loadImg(u)), ...(plan.hasInline ? [loadInline] : [])].map((job) => () => job().finally(note));
    runPool([...jobs, ...plan.audios.map((u) => () => loadAudio(u))], 4, ctl.signal).then(() => {
      if (!st.live()) return;
      if (S.subTimer) { clearTimeout(S.subTimer); S.subTimer = 0; subRepaint(); }
      showSubPill(prog(), 1600);
    });
  }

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
    const res = sh("formOp", { act: "open", info, kind, zoom: ST.zoom, cssW: S.cssW, cssH: S.cssH, scrollY: S.scrollY });
    if (!res) return;
    const el = res.area ? fieldArea : fieldInput;
    ui(res.ops);
    S.pwdShadow = res.pwd ? { value: "", ctl: info.ctl, docUrl: S.doc?.url || "" } : null;
    S.field = { ctl: info.ctl, kind, info, el };
    el.focus({ preventScroll: true });
    el.setSelectionRange(el.value.length, el.value.length);
    if (!res.pwd) setInput(info.ctl, el.value, false);
    requestPaint();
  }
  function positionField() {
    if (S.field) ui(sh("fieldBox", { info: S.field.info, kind: S.field.kind, zoom: ST.zoom, cssW: S.cssW, cssH: S.cssH, scrollY: S.scrollY }));
  }
  // Password text lives only in this shadow, which is valid for one control on one page and is consumed on read.
  const pwdShadowFor = (f) => (S.pwdShadow && S.pwdShadow.ctl === f.ctl && S.pwdShadow.docUrl === (S.doc?.url || "") ? S.pwdShadow : null);
  const readFieldVal = (f, commit) => {
    if (f.kind === "password") {
      const s = pwdShadowFor(f);
      S.pwdShadow = null;
      f.el.value = "";
      return { ok: commit && !!s, val: s?.value || "" };
    }
    const val = f.el.value;
    if (commit) S.formVals[f.ctl] = val; else f.el.value = "";
    return { ok: commit, val };
  };
  function closeField(commit) {
    const f = S.field; if (!f) return;
    S.field = null; clearTimeout(S.fieldTimer); E.fieldPill.hidden = true;
    const { ok, val } = readFieldVal(f, commit);
    if (ok) { setInput(f.ctl, val, false); requestPaint(); }
  }
  for (const el of [fieldInput, fieldArea]) on(el, {
    input: (ev) => {
      const f = S.field; if (!f) return;
      if (f.kind === "password") {
        const s = pwdShadowFor(f);
        if (!s || ev.isTrusted !== true || !/^(?:insertText|deleteContentBackward|deleteContentForward)$/.test(ev.inputType)) { f.el.value = S.pwdShadow?.value || ""; return; }
        s.value = f.el.value;
      } else S.formVals[f.ctl] = f.el.value;
      clearTimeout(S.fieldTimer);
      S.fieldTimer = setTimeout(() => { if (S.field === f) { setInput(f.ctl, f.kind === "password" ? (S.pwdShadow?.value || "") : f.el.value, false); repaint(); } }, 90);
    },
    keydown: (ev) => { if (S.field) send("fieldKey", { key: ev.key, shift: ev.shiftKey, mod: ev.ctrlKey || ev.metaKey, alt: ev.altKey, kind: S.field.kind }, ev); },
    blur: () => setTimeout(() => { if (S.field?.el === el && document.activeElement !== el) closeField(true); }, 0),
  });

  // ----- find in page, live markup & DevTools -----
  function applyFindHud(delta = 0, doScroll = false, checkStale = false) {
    const f = S.find, before = S.scrollY, stale = checkStale && Boolean(f.q && f.contentRev !== undefined && S.presentedContentRev !== undefined && f.contentRev !== S.presentedContentRev);
    const hud = sh("findOp", { act: "hud", idx: f.idx, delta, matches: f.matches, q: f.q, more: f.truncated, aml: f.amlCount, doScroll, scrollY: S.scrollY, cssH: S.cssH, stale });
    if (hud?.rerun) { runFind(true); return; }
    if (hud) { f.idx = hud.idx; ui(hud.ops); if (hud.scrollTo != null) scrollTo(hud.scrollTo); }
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
  findbar.addEventListener("submit", (ev) => ev.preventDefault());
  on(findInput, {
    input: () => { clearTimeout(S.find.timer); S.find.timer = setTimeout(() => { S.find.idx = 0; runFind(true); }, 60); },
    keydown: (ev) => send("findKey", { key: ev.key, shift: ev.shiftKey, input: findInput.value, q: S.find.q }, ev),
  });
  const syncMarkup = (force) => {
    const d = S.doc; if (!d) return;
    if (force || document.activeElement !== markup) markup.value = d.kind === "pdf" ? `<!-- Binary PDF (${d.pdfBytes.length} bytes) rendered zero-cap in alien_browser.wasm -->` : (d.src || "");
    markupKind.textContent = d.kind.toUpperCase();
  };
  on(markup, {
    input: () => {
      clearTimeout(liveTimer);
      liveTimer = setTimeout(() => {
        const src = markup.value, kind = docKind("", src).amlSrc ? "aml" : "html", { url = HOME_URL, base, title = "" } = S.doc || {};
        if (S.doc?.kind !== kind) S.stateN = 0;
        resetFieldForNewHtml(S, kind === "html" ? src : null, closeField);
        S.doc = { kind, url, base, src, title, live: true }; markupKind.textContent = kind.toUpperCase(); renderDoc(); scrollTo(S.scrollY);
      }, 80);
    },
    keydown: (ev) => { if (ev.key === "Tab" && !ev.shiftKey) { ev.preventDefault(); markup.setRangeText("  ", markup.selectionStart, markup.selectionEnd, "end"); markup.dispatchEvent(new Event("input")); } },
  });
  const getOsStatus = () => (S.osStatusLive ||= (mediaWasm || withFn("browser_os_status_json"))?.callJson("browser_os_status_json", [])) || (S.webStatus ||= W.callJson("browser_web_status_json", [])) || { ok: true, version: "18.0", wasm_tier: "4-tier-lazy" };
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
    const view = sh("devtoolsView", {
      rep, kind: d.kind, url: d.url || "", via: d.via || "", live: !!d.live, fetchMs: d.fetchMs || 0,
      meta, aml, os, cssW: S.cssW, cssH: S.cssH, physW: S.phys.w, physH: S.phys.h, dprQ4: S.dprQ4,
      urlAudit: S.urlAudit, fontsLoaded, formVals: S.formVals,
    });
    if (view) { ui(view.ops); E.dtJson.textContent = JSON.stringify(view.json, null, 2); }
  }

  // ----- toolbar & theme event wiring -----
  async function summarizePage() {
    const d = S.doc; if (!d?.src) { showSubPill("Open a page first to summarize", 1600); return; }
    const current = stillCurrent(d);
    try {
      const [ai, mw] = await Promise.all([readerAiModPromise ||= import(`./browser_reader_ai.mjs?v=${ASSET_VER}`), loadShellWasm()]);
      if (!current()) return;
      const r = ai.summarizeReaderText(d.src, { maxBullets: 3, title: d.title || "", wasm: mw });
      showSubPill(`AI Summary (${r.wasmTier}/${r.sentences} sents): ${(r.bullets?.[0] || "No summary sentences found").slice(0, 120)}`, 5000); press(E.btnReaderAi, true);
    } catch (err) { if (current()) showSubPill(`Reader AI error: ${err?.message || err}`, 2200); }
  }
  async function toggleBookmark() {
    if (!S.doc?.url) return;
    const act = await saveLibraryToWal({ toggle: [S.doc.url, tabTitle(S.doc)] }), msg = sh("chrome", { op: "libAction", action: act || "" });
    if (msg?.ok && msg.pill) showSubPill(msg.pill, 1400);
    updateStarButton(); renderLibraryDrawer();
  }
  const drawerBtn = (target) => () => send("drawer", { target, narrow: window.innerWidth <= 720 });
  for (const [el, fn] of [
    [E.btnBack, () => sendCur("back")], [E.btnFwd, () => sendCur("fwd")],
    [E.btnReload, () => send("reload", { loading: document.body.classList.contains("loading"), hasDoc: !!S.doc, live: !!S.doc?.live, url: S.doc?.url || "" })],
    [btnReader, toggleReaderMode], [E.btnHomeBrand, () => navigate(HOME_URL)], [E.btnNewtab, () => sendCur("new", { url: HOME_URL })],
    [E.btnFind, () => send("findToggle")], [E.findPrev, () => applyFindHud(-1, true, true)], [E.findNext, () => applyFindHud(1, true, true)], [E.findClose, () => send("findClose")],
    [audioPlay, toggleAudioPlay], [E.audioClose, closeAudio], [E.btnDevtools, drawerBtn("devtools")], [E.shieldBadge, drawerBtn("devtools")],
    [E.btnStar, toggleBookmark], [E.btnReaderAi, summarizePage], [E.btnLibrary, drawerBtn("library")], [E.btnMarkup, drawerBtn("markup")],
    [btnTheme, () => { document.documentElement.dataset.theme = prefersDark() ? "light" : "dark"; retheme(); }],
  ]) el.addEventListener("click", fn);
  const retheme = () => { press(btnTheme, prefersDark()); void rethemeCurrentDoc(); };
  press(btnTheme, prefersDark());
  window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => { if (!document.documentElement.dataset.theme) retheme(); });

  loadLibraryFromWal();
  const initUrl = new URLSearchParams(location.search).get("url") || HOME_URL;
  send("init", { url: initUrl, max: MAX_TABS });
  await navigate(initUrl, { push: false }); viewport.focus({ preventScroll: true });
}
if (typeof document !== "undefined") {
  boot().catch((e) => {
    const el = document.getElementById("boot-msg");
    if (el) el.textContent = `Boot error: ${e?.message || e}`;
    console.error(e);
  });
}
