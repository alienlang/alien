// examples/alien_browser/web/browser_demo.mjs
// Zero-server AlienBrowser shell: minimal browser chrome around a full-bleed HiDPI <canvas> painted by
// zero-import Wasm32 (cold alien_browser_web.wasm + lazy imgdec/js/media modules).

import * as G from "./browser_v18_guards.mjs";
import * as H from "./browser_wasm_host.mjs";

export {
  stripChromeBidi, canDispatchPageInput, validateWasmMemoryCeiling, atomicHostCommitFrame,
  localDevPointFromRect, v17SameOriginHttpsBarrier, v17CheckClickToken,
} from "./browser_v18_guards.mjs";
export {
  AlienWasm, REQUIRED_WEB_EXPORTS, REQUIRED_MEDIA_EXPORTS, REQUIRED_JS_EXPORTS,
  tryCompileAndValidateWebWasm, tryCompileAndValidateMediaWasm, tryCompileAndValidateJsWasm,
  putImageRgbaOnWasm, isInlineMediaDataUri,
  decodeImageViaImgdecWasm, extractInlineMediaViaImgdecWasm, decodeImageViaMediaWasm,
} from "./browser_wasm_host.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder();

const MAX_DOC_BYTES = 4 * 1024 * 1024;
const MAX_PDF_BYTES = 4 * 1024 * 1024;
const MAX_WAV_BYTES = 8 * 1024 * 1024;
const MAX_AML_BYTES = 2 * 1024 * 1024;
const AML_MAX_SCROLL = 2400;
const LIVE_DEBOUNCE_MS = 80;
const ASSET_VER = "18.1";
const WAL_STORAGE_KEY = "alien_browser_adml_wal_v1";
const WAL_SALT = "ABRWAL11";
const ZOOM_MIN = 0.75, ZOOM_MAX = 2.0, ZOOM_STEP = 0.1;
const MAX_TABS = 12;
const SUB_MAX_CSS = 6, SUB_MAX_IMGS = 16, SUB_CONCURRENCY = 4;
const SUB_DIRECT_MS = 4000, SUB_PROXY_MS = 6000;
const SUB_CSS_BYTES = 512 * 1024, SUB_IMG_BYTES = 8 * 1024 * 1024, SUB_IMG_MAX_SIDE = 1024;
const SUB_PAINT_MS = 140, INPUT_PAINT_MS = 90, FIND_DEBOUNCE_MS = 60;
const DIRECT_TIMEOUT_MS = 7000, PROXY_TIMEOUT_MS = 5500;
const HOME_URL = "aml://home";
const RECYCLE_BYTES = 192 * 1024 * 1024;
const RAW_PROXY_FALLBACK = (u) => `https://api.allorigins.win/raw?url=${encodeURIComponent(u)}`;

// ---------------------------------------------------------------------------
// Pure helpers
// ---------------------------------------------------------------------------

const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);

function effDprQ4(vw, vh, dprQ4) {
  const w = clamp(vw | 0, 1, 5120), h = clamp(vh | 0, 1, 3200);
  let dq = clamp(dprQ4 | 0, 8, 64);
  while (dq >= 8 && (Math.ceil((w * dq) / 16) > 2560 || Math.ceil((h * dq) / 16) > 1600)) dq--;
  return Math.max(8, dq);
}

function physDims(vw, vh, dprQ4) {
  const w = clamp(vw | 0, 1, 5120), h = clamp(vh | 0, 1, 3200), dq = effDprQ4(w, h, dprQ4);
  return { w: clamp(Math.ceil((w * dq) / 16), 1, 2560), h: clamp(Math.ceil((h * dq) / 16), 1, 1600) };
}

const escapeHtml = (s) =>
  String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);

const bytesFromBase64 = (b64) => Uint8Array.from(atob(b64), (c) => c.charCodeAt(0));
const isAmlSource = (src) => /^\s*(;[^\n]*\n\s*)*\(/.test(src);

function prefersDark() {
  const forced = typeof document !== "undefined" && document.documentElement?.dataset?.theme;
  if (forced === "dark" || forced === "light") return forced === "dark";
  return typeof window !== "undefined" && !!window.matchMedia?.("(prefers-color-scheme: dark)").matches;
}

function normalizeUrl(raw) {
  const s = String(raw || "").trim();
  if (!s) return null;
  if (/^aml:/i.test(s)) return "aml://" + s.slice(4).replace(/^\/+/, "").toLowerCase();
  if (!/^[^\s/:]+:\d+(\/|$)/.test(s) && /^[a-z][a-z0-9+.-]*:/i.test(s)) return s;
  if (/\s/.test(s) || (!/[.:]/.test(s) && s !== "localhost")) {
    return `https://lite.duckduckgo.com/lite/?q=${encodeURIComponent(s)}`;
  }
  return "https://" + s.replace(/^\/+/, "");
}

function resolveHref(href, base) {
  try { return new URL(href, base).href; } catch { return href; }
}

export const isPdfBytes = (b) =>
  !!(b && b.length >= 5 && b[0] === 0x25 && b[1] === 0x50 && b[2] === 0x44 && b[3] === 0x46 && b[4] === 0x2d);

export const isPdfUrlOrType = (url, type) =>
  /application\/pdf/i.test(type || "") || /\.pdf(?:\?|#|$)/i.test(url || "");

// ---------------------------------------------------------------------------
// Built-in cold pages (instant, zero network, zero lazy Wasm) + Pure-Alien error page
// ---------------------------------------------------------------------------

function themeColors() {
  return prefersDark()
    ? { bg: "#071117", fg: "#e8faf6", muted: "#86b4ae", card: "#0d1e27", cardAlt: "#102632", border: "#193644",
        accent: "#2dd4bf", btn: "#0f766e", btnBdr: "#5eead4", heroGrad: "linear-gradient(135deg,#0a2a35,#0e4d50,#0c3547)",
        heroBdr: "#14b8a6", heroSub: "#99f6e4", heroInputBg: "#050d12", heroInputFg: "#f0fdfa",
        cTeal: "#2dd4bf", cGreen: "#34d399", cCyan: "#22d3ee", cAmber: "#fbbf24" }
    : { bg: "#f4fbfa", fg: "#0c2026", muted: "#3f6368", card: "#ffffff", cardAlt: "#edf7f5", border: "#c5dfd9",
        accent: "#0f766e", btn: "#0f766e", btnBdr: "#5eead4", heroGrad: "linear-gradient(135deg,#0f766e,#0e7490,#115e59)",
        heroBdr: "#0d9488", heroSub: "#ccfbf1", heroInputBg: "#ffffff", heroInputFg: "#0c2026",
        cTeal: "#0f766e", cGreen: "#047857", cCyan: "#0e7490", cAmber: "#9a3412" };
}

export function homeHtml() {
  const c = themeColors();
  const tile = (href, name, note, strip) =>
    `<a class="tile${strip ? " demo" : ""}"${strip ? ` style="border-left:3px solid ${strip}"` : ""} href="${href}"><b>${name}</b><span>${note}</span></a>`;
  const stat = (val, lbl, col) => `<div class="stat" style="border-left:3px solid ${col}"><b>${val}</b><span>${lbl}</span></div>`;
  return `<!doctype html><html lang="en"><head><meta charset="utf-8"><title>AlienBrowser</title><style>
body{margin:0;background:${c.bg};color:${c.fg};font-family:sans-serif;font-size:16px;line-height:1.5;}
main{max-width:780px;margin:0 auto;padding:28px 24px 56px;}
.hero{background:${c.heroGrad};border:1px solid ${c.heroBdr};border-radius:14px;padding:24px 24px 22px;margin-bottom:18px;}
.kicker{display:inline-block;font-family:monospace;font-size:12px;font-weight:bold;color:#ccfbf1;background:#072630;border:1px solid #2dd4bf;border-radius:999px;padding:3px 10px;margin-bottom:10px;}
.hero h1{font-size:34px;line-height:1.15;margin:0 0 8px;font-weight:bold;color:#fff;}
.hero p.lead{color:${c.heroSub};font-size:16px;margin:0 0 18px;}
.search{margin:0;}.search input,.search select{padding:10px 12px;border:1px solid #2dd4bf;border-radius:10px;background:${c.heroInputBg};color:${c.heroInputFg};font-size:15px;margin-right:8px;}
.search input{width:320px;}.search select{width:150px;}
.search button{background:${c.btn};color:#fff;border:1px solid ${c.btnBdr};border-radius:10px;padding:10px 20px;font-size:15px;font-weight:bold;}
.stats{display:grid;grid-template-columns:repeat(auto-fit,minmax(140px,1fr));gap:10px;margin:0 0 24px;}
.stat{padding:12px 14px;background:${c.card};border:1px solid ${c.border};border-radius:10px;}
.stat b{display:block;font-family:monospace;font-size:18px;color:${c.fg};margin-bottom:2px;}.stat span{display:block;font-size:12px;color:${c.muted};}
h2{font-size:15px;text-transform:uppercase;letter-spacing:0.8px;color:${c.muted};margin:24px 0 10px;font-family:monospace;}
.grid2{display:grid;grid-template-columns:repeat(2,1fr);gap:12px;}.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(210px,1fr));gap:12px;}.grid4{display:grid;grid-template-columns:repeat(4,1fr);gap:10px;}
.tile{display:block;padding:14px 16px;background:${c.card};border:1px solid ${c.border};border-radius:10px;color:${c.fg};text-decoration:none;}
.tile b{display:block;color:${c.accent};font-size:15px;margin-bottom:3px;}.tile span{display:block;color:${c.muted};font-size:13px;}
.cell{padding:13px 10px;border-radius:10px;color:#fff;text-align:center;font-weight:bold;font-family:monospace;font-size:14px;}
details{padding:14px 16px;background:${c.card};border:1px solid ${c.border};border-radius:10px;margin:18px 0 0;}
summary{font-weight:bold;color:${c.accent};cursor:pointer;font-size:15px;}
.lab-stage{position:relative;padding:14px 16px;background:${c.cardAlt};border:1px solid ${c.border};border-radius:10px;margin:12px 0 0;}
.lab-badge{position:absolute;top:10px;right:12px;z-index:5;background:#0f766e;color:#fff;padding:3px 10px;border-radius:999px;font-size:12px;font-weight:bold;font-family:monospace;}
textarea{width:100%;padding:8px 10px;border:1px solid ${c.border};border-radius:8px;background:${c.bg};color:${c.fg};font-family:monospace;font-size:13px;margin-top:6px;}
code{font-family:monospace;font-size:13px;color:${c.accent};}footer{color:${c.muted};font-size:13px;margin-top:28px;text-align:center;}
</style></head><body><main>
<div class="hero"><div class="kicker">(( )) ALIEN BROWSER</div><h1>Native speed, verified by math.</h1>
<p class="lead">Memory-safe HTML5, CSS5, BiDi &amp; ES6 engine compiled to sub-400 KiB zero-import WebAssembly.</p>
<form class="search" action="https://lite.duckduckgo.com/lite/"><input name="q" id="home-q" placeholder="Search the web or enter any URL"><select name="kl" id="home-preset"><option value="">Web Search</option><option value="us-en">DuckDuckGo US</option><option value="wt-wt">Global</option></select><button type="submit">Search</button></form></div>
<div class="stats">${stat("308.3 KiB", "Cold Wasm32", c.cTeal)}${stat("0 Imports", "Zero-Cap Sandbox", c.cGreen)}${stat("850 Proofs", "Lean 4 Verified", c.cCyan)}${stat("21x Faster", "Cold Launch", c.cAmber)}</div>
<h2>Interactive Demos</h2><div class="grid2">
${tile("aml://html-js-demo", "Interactive JS-DOM", "Lazy JS engine, Promise, RegExp, live DOM updates", c.cTeal)}
${tile("aml://aml-demo", "Native AML Reactive", "Pure S-expression UI with zero ambient authority", c.cGreen)}
${tile("about:audio", "Zero-Trust Audio", "Pure-Alien WAV PCM decoding inside Wasm32", c.cCyan)}
${tile("about:pdf", "Zero-Cap PDF Viewer", "Lazy media codec parsing untrusted PDFs safely", c.cAmber)}
</div><h2>Explore the Web</h2><div class="grid">
${tile("https://example.com/", "example.com", "Classic minimal web standard")}
${tile("http://info.cern.ch/hypertext/WWW/TheProject.html", "info.cern.ch", "The first website (1991)")}
${tile("https://en.wikipedia.org/wiki/WebAssembly", "Wikipedia: WebAssembly", "Direct REST HTML5 article")}
${tile("https://news.ycombinator.com/", "Hacker News", "Fast classic table layout")}
${tile("https://text.npr.org/", "text.npr.org", "Clean text-first news edition")}
${tile("https://httpbin.org/html", "httpbin.org/html", "Direct CORS HTML5 page")}
</div><h2>Rendering Pipeline</h2><div class="grid4">
<div class="cell" style="background:#0f766e">Parse</div><div class="cell" style="background:#0e7490">Style</div><div class="cell" style="background:#1d4ed8">Layout</div><div class="cell" style="background:#6d28d9">Paint</div>
</div><details><summary>Engine Architecture &amp; Live Controls</summary>
<p>Capability-isolated microkernel tabs with <code>850</code> public (<code>871</code> total) Lean 4.36.0 proofs, <code>1,729</code> security checks, <code>25.0M</code> fuzz trials, <code>180</code> corpus pages, crash-atomic AlienFS OPFS A/B persistence, and 4-tier lazy WebAssembly (cold boot loads only <code>alien_browser_web.wasm</code> with a dedicated 64 MiB <code>alien_browser_imgdec.wasm</code> decode sandbox).</p>
<div class="lab-stage"><div class="lab-badge">Verified</div><p><b>Pure CSS Controls</b> (no scripts loaded)</p>
<p>Cold Diet: <progress value="98" max="100"></progress> &nbsp; Shield: <meter value="99" min="0" max="100" low="30" high="70" optimum="98"></meter></p>
<textarea id="v13-notes" name="notes">AlienBrowser V18 script-free start page (308.3 KiB cold Wasm32, 0 KB ImgDec/JS/Media Wasm loaded).</textarea></div>
</details><footer>Type any address above, drag-and-drop a <code>.pdf</code>, or open <code>&lt;/&gt;</code> to edit live.</footer></main></body></html>`;
}

function htmlJsDemo() {
  const c = themeColors();
  return `<!doctype html><html><head><title>Interactive JS-DOM Demo</title><style>
body{margin:0;padding:36px 24px;background:${c.bg};color:${c.fg};font-family:sans-serif;font-size:16px;line-height:1.5;}
main{max-width:700px;margin:0 auto;}h1{font-size:32px;margin:0 0 10px;}p{color:${c.muted};}
.row{display:flex;gap:10px;flex-wrap:wrap;margin:18px 0;}
button{background:${c.btn};color:#fff;border:1px solid ${c.btnBdr};border-radius:10px;padding:10px 16px;font-size:15px;font-weight:bold;}
#out{padding:16px;border:1px solid ${c.border};border-left:3px solid ${c.accent};border-radius:10px;background:${c.card};font-family:monospace;font-size:14px;color:${c.fg};}
.ready{background:#d1fae5!important;border-left:4px solid #059669!important;}
.chips{display:grid;grid-template-columns:repeat(4,1fr);gap:8px;margin:14px 0;}
.chip{display:block;padding:6px;text-align:center;border-radius:999px;border:1px solid ${c.border};background:${c.card};font-family:monospace;font-size:11px;color:${c.accent};}
.active{background:#0f766e;color:#fff;border-color:#2dd4bf;}code{font-family:monospace;color:${c.accent};}a{color:${c.accent};}
</style></head><body><main><h1>Interactive JS-DOM Demo</h1>
<p>Triggers lazy <code>alien_browser_js.wasm</code> (0 imports) on demand for <code>classList</code>, <code>dataset</code>, <code>querySelectorAll</code>, <code>JSON</code>, <code>setTimeout</code>, and CSP-gated <code>fetch()</code>.</p>
<div class="row"><button id="a">Toggle classList + dataset</button><button id="b">Count .chip elements</button><button id="c">Reset</button></div>
<div id="out" data-clicks="0">Booting lazy JS-DOM engine...</div>
<div class="chips"><div class="chip">classList</div><div class="chip">dataset</div><div class="chip">setTimeout</div><div class="chip">fetch()</div></div>
<p><a href="aml://home">Back to Home</a></p></main><script>
var n=0,out=document.getElementById("out");
setTimeout(function(){var cfg=JSON.parse('{"tier":"4-tier-lazy","sandbox":"0-imports"}');out.classList.add("ready");out.textContent="Ready: "+JSON.stringify(cfg).split(",").join(", ");},0);
document.getElementById("a").addEventListener("click",function(){n=n+1;out.classList.toggle("active");out.dataset.clicks=String(n);out.textContent="clicks="+out.dataset.clicks+" active="+out.classList.contains("active");console.log("js-dom toggle n="+n);});
document.getElementById("b").addEventListener("click",function(){var chips=document.querySelectorAll(".chip");out.textContent="querySelectorAll(.chip) matched "+chips.length+" elements";});
document.getElementById("c").addEventListener("click",function(){n=0;out.classList.remove("active");out.dataset.clicks="0";out.textContent="Reset complete";});
console.log("html-js-demo ready");
</script></body></html>`;
}

function builtinPage(url) {
  const key = url.replace(/^aml:\/\//, "").replace(/\/+$/, "");
  if (!key || key === "home" || key === "newtab") return { kind: "html", src: homeHtml() };
  if (key === "html-js-demo") return { kind: "html", src: htmlJsDemo() };
  if (key === "aml-demo" || key === "dashboard") return { kind: "aml", lazyKind: 1 };
  return null;
}

// Render error page via Pure-Alien `browser_media_error_page` (themed escaped fallback when media Wasm is cold/absent).
export function errorPageWithWasm(mw, url, heading, detail, code = "") {
  const dk = prefersDark();
  if (mw?.e?.browser_media_error_page) {
    const html = mw.withStrings([String(url || ""), String(heading || ""), String(detail || ""), String(code || "")],
      (u, h, d, c) => mw.callText("browser_media_error_page", [...u, ...h, ...d, ...c, dk ? 1 : 0], 4096, 65536));
    if (html) return html;
  }
  const c = themeColors();
  const retry = /^(?:https?:\/\/|aml:\/\/)/i.test(String(url || "")) ? `<a class="btn" href="${escapeHtml(url)}">Try again</a> ` : "";
  const urlEl = url ? `<p><code>${escapeHtml(url)}</code></p>` : "";
  const codeEl = code ? `<p><code>${escapeHtml(code)}</code></p>` : "";
  return `<!doctype html><html><head><title>${escapeHtml(heading)}</title><style>body{margin:0;padding:40px 24px;background:${c.bg};color:${c.fg};font-family:sans-serif;font-size:16px;line-height:1.5;}main{max-width:640px;margin:0 auto;}h1{font-size:28px;margin:0 0 10px;}p{color:${c.muted};}code{font-family:monospace;font-size:13px;color:${c.accent};}.btn{display:inline-block;padding:8px 14px;background:${c.btn};color:#fff;text-decoration:none;border-radius:8px;margin-right:8px;}</style></head><body><main><h1>${escapeHtml(heading)}</h1><p>${escapeHtml(detail)}</p>${urlEl}${codeEl}<p>${retry}<a href="aml://home">Open the start page</a></p></main></body></html>`;
}

// ---------------------------------------------------------------------------
// Network: Pure-Alien fetch planner + progressive BYOB streaming + proxy race
// ---------------------------------------------------------------------------

function childSignal(parent, ms) {
  const ctl = new AbortController();
  const onAbort = () => ctl.abort();
  if (parent) {
    if (parent.aborted) ctl.abort();
    else parent.addEventListener("abort", onAbort, { once: true });
  }
  const timer = setTimeout(() => ctl.abort(), ms);
  return { signal: ctl.signal, done: () => { clearTimeout(timer); parent?.removeEventListener("abort", onAbort); } };
}

const stripScriptsForPartial = (html) => html.replace(/<script\b[^>]*>[\s\S]*?(?:<\/script\s*>|$)/gi, "");

function wrapPlainIfNeeded(text, type) {
  return /^text\/plain/i.test(type) && !/<html|<body|<p|<div/i.test(text.slice(0, 2048))
    ? `<!doctype html><html><body><pre>${escapeHtml(text)}</pre></body></html>`
    : text;
}

const ANET5_BYOB_VIEW_MAX = 65536;
const ANET5_BYOB_EMPTY_LIMIT = 32;
const ANET5_BYOB_OK = (() => {
  if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") return false;
  try {
    const rd = new ReadableStream({ type: "bytes", start(c) { c.close(); } }).getReader({ mode: "byob" });
    rd.releaseLock();
    return true;
  } catch { return false; }
})();

// Hardened anet-5 CSP connect-src validator delegating to Pure-Alien alien_browser_media.wasm (fail-closed).
export function anet5CspConnectAllowed(targetUrl, baseOrigin = "", cspConnect = "'self'", mw = null) {
  if (!mw?.e?.browser_media_csp_connect_ok || !targetUrl || typeof targetUrl !== "string") return false;
  return mw.withStrings([targetUrl, String(baseOrigin || ""), String(cspConnect || "'self'")], (t, b, c) =>
    Number(mw.e.browser_media_csp_connect_ok(t[0].v, t[1], b[0].v, b[1], c[0].v, c[1])) === 1);
}

function combinePageCspWithWasm(headerCsp, html, mw) {
  const fallback = String(headerCsp || "").trim() || "'self'";
  if (!mw?.e?.browser_media_combine_csp) return fallback;
  return mw.withStrings([String(headerCsp || ""), String(html || "")], (h, s) =>
    mw.callText("browser_media_combine_csp", [...h, ...s], 4096, 65536)) || fallback;
}

// Plan direct + CORS proxy fetch attempts in Pure-Alien `browser_media_plan_fetch_json` (exact fallback when cold/absent).
export function planFetchWithWasm(mw, rawUrl) {
  const plan = mw?.e?.browser_media_plan_fetch_json
    ? mw.withStrings([String(rawUrl || "")], (u) => mw.callJson("browser_media_plan_fetch_json", u))
    : null;
  if (plan?.ok && Array.isArray(plan.direct)) return plan;
  const raw = String(rawUrl || ""), direct = [];
  let cernHttp = null;
  try {
    const u = new URL(raw);
    const m = /^([a-z0-9-]+)(?:\.m)?\.wikipedia\.org$/i.exec(u.hostname);
    if (m && u.pathname.startsWith("/wiki/")) {
      const rawTitle = u.pathname.slice(6);
      if (rawTitle) {
        let decoded = null;
        try { decoded = decodeURIComponent(rawTitle); } catch {}
        if (decoded && !/^(Special|File|Category|Talk|User|Help|Template|Portal):/i.test(decoded)) {
          direct.push({ via: "wikipedia-rest", kind: "raw", url: `https://${m[1].toLowerCase()}.wikipedia.org/api/rest_v1/page/html/${rawTitle}`, ms: DIRECT_TIMEOUT_MS, cors: true });
        }
      }
    }
    if (u.protocol === "https:" && u.hostname.toLowerCase() === "info.cern.ch") cernHttp = `http://${u.host}${u.pathname}${u.search}${u.hash}`;
  } catch {}
  direct.push({ via: "direct", kind: "raw", url: raw, ms: DIRECT_TIMEOUT_MS, cors: true });
  const ao = RAW_PROXY_FALLBACK(raw);
  const proxies = [
    { via: "proxy:allorigins", kind: "raw", url: ao, pageUrl: raw, ms: PROXY_TIMEOUT_MS },
    { via: "proxy:jina-reader", kind: "jina", url: `https://r.jina.ai/${raw}`, pageUrl: raw, ms: 10000 },
  ];
  if (cernHttp) proxies.push({ via: "proxy:jina-reader", kind: "jina", url: `https://r.jina.ai/${cernHttp}`, pageUrl: cernHttp, downgradedUrl: cernHttp, ms: 10000 });
  return { ok: true, rawProxyUrl: ao, direct, proxies };
}

// Sanitize, dedup, apply bookmark/history delta, and quota-trim via Pure-Alien or local fallback (for full/cold profile).
export function applyLibraryWithFallback(mw, stObj, incObj, delObj, maxBlob = 0) {
  if (mw?.e?.browser_media_library_apply_json) {
    const r = mw.withStrings([stObj ? JSON.stringify(stObj) : "", incObj ? JSON.stringify(incObj) : "", delObj ? JSON.stringify(delObj) : ""],
      (s, i, d) => mw.callJson("browser_media_library_apply_json", [...s, ...i, ...d, 256n, BigInt(maxBlob)]));
    if (r) return r;
  }
  const san = (arr) => {
    const out = [];
    if (!Array.isArray(arr)) return out;
    for (const p of arr) {
      if (!Array.isArray(p) || p.length !== 2 || typeof p[0] !== "string" || !p[0]) continue;
      if (TE.encode(p[0]).length > 4000) continue;
      const t0 = typeof p[1] === "string" && p[1] ? p[1] : p[0];
      out.push([p[0], trimUtf8(t0, 4000)]);
    }
    return out;
  };
  const dedup = (lists) => {
    const seen = new Set(), out = [];
    for (let li = lists.length - 1; li >= 0; li--) {
      const xs = lists[li];
      for (let i = xs.length - 1; i >= 0 && out.length < 256; i--) {
        if (!seen.has(xs[i][0])) { seen.add(xs[i][0]); out.push(xs[i]); }
      }
    }
    return out.reverse();
  };
  let bms = dedup([san(incObj?.bookmarks), san(stObj?.bookmarks)]);
  let hist = dedup([san(incObj?.history), san(stObj?.history)]);
  let action = "saved";
  if (delObj && typeof delObj === "object") {
    if (typeof delObj.remove === "string" && delObj.remove) {
      bms = bms.filter((x) => x[0] !== delObj.remove); action = "removed";
    } else if (Array.isArray(delObj.toggle) && typeof delObj.toggle[0] === "string" && delObj.toggle[0]) {
      const u = delObj.toggle[0], t = trimUtf8(typeof delObj.toggle[1] === "string" && delObj.toggle[1] ? delObj.toggle[1] : u, 4000);
      if (TE.encode(u).length > 4000) action = "too_long";
      else if (bms.some((x) => x[0] === u)) { bms = bms.filter((x) => x[0] !== u); action = "removed"; }
      else if (bms.length >= 256) action = "full";
      else { bms = [...bms, [u, t]]; action = "added"; }
    }
    if (Array.isArray(delObj.histAdd) && typeof delObj.histAdd[0] === "string" && delObj.histAdd[0] && TE.encode(delObj.histAdd[0]).length <= 4000) {
      const u = delObj.histAdd[0], t = trimUtf8(typeof delObj.histAdd[1] === "string" && delObj.histAdd[1] ? delObj.histAdd[1] : u, 4000);
      hist = dedup([hist, [[u, t]]]);
    }
  }
  let blob = JSON.stringify({ bookmarks: bms, history: hist });
  while (maxBlob > 0 && TE.encode(blob).length > maxBlob) {
    if (!hist.length) return { ok: false, error: "ERR_QUOTA: 256 KiB ceiling exceeded" };
    hist = hist.slice(Math.ceil(hist.length / 2));
    blob = JSON.stringify({ bookmarks: bms, history: hist });
  }
  return { ok: true, action, bookmarks: bms, history: hist, blob_json: blob, blob_bytes: TE.encode(blob).length };
}

// Compute DevTools Shield chips, cards, tier, console text & frame stats via Pure-Alien or synchronous JS fallback.
export function buildDevtoolsReportWithWasm(mw, input) {
  if (mw?.e?.browser_media_devtools_report_json) {
    const r = mw.withStrings([JSON.stringify(input)], (p) => mw.callJson("browser_media_devtools_report_json", p));
    if (r?.ok) return r;
  }
  const os = input.os || {}, frames = Array.isArray(input.frames) ? input.frames.filter((x) => typeof x === "number" && Number.isFinite(x)) : [];
  const lastMs = Number(input.last_frame_ms || 0);
  const fstats = frames.length ? (() => {
    const s = [...frames].sort((a, b) => a - b), avg = s.reduce((a, b) => a + b, 0) / s.length;
    return { count: s.length, last_ms: +lastMs.toFixed(2), avg_ms: +avg.toFixed(2), p50_ms: +s[Math.floor(s.length / 2)].toFixed(2), max_ms: +s[s.length - 1].toFixed(2) };
  })() : { count: 0 };
  const wt = os.wasm_tier || "";
  const chips = [
    `AlienBrowser v${os.version || "18.0"}`,
    os.anet_v2_manifest !== false ? "ANET-v2 (60 obj) + AOSN1 #3" : "ANET-5 + AOSN1 #3",
    os.aosd1_confined !== false ? "AOSD1 Tab SUB Confined" : "AOSD1 Unconfined",
    `${os.lean4_theorems ?? 850} Lean 4 Proofs`,
    `${os.security_assertions ?? 1729} Security Assertions`,
    os.alienfs_opfs !== false ? "AlienFS OPFS A/B CRC32C" : "ADML-v1 WAL",
    os.reader_ai_lazy !== false ? "Reader AI (Opt-In Lazy)" : "Reader Mode",
    wt === "4-tier-lazy" || wt === "3-tier-lazy"
      ? `308.3 KiB Wasm32 (ImgDec:${input.imgdec_on ? "64M" : "idle"} JS:${input.js_on ? "on" : "idle"} Media:${input.media_on ? "on" : "idle"})`
      : "Full Wasm32",
  ];
  const lastStr = `${lastMs.toFixed(2)} ms`;
  if (input.kind === "html" || input.kind === "pdf") {
    const meta = input.meta || {}, dt = meta.devtools || {}, sec = dt.security || {};
    return {
      ok: true, chips, frames_host: fstats, tier_ok: true,
      tier_text: input.kind === "pdf" ? "Zero-Cap PDF" : `Tier ${sec.tier ?? "-"}`,
      console_text: Array.isArray(meta.console_logs) && meta.console_logs.length ? meta.console_logs.join("\n") : "(no console output)",
      cards: [
        ["boxes", String(meta.boxes ?? "-")], ["hit targets", String(dt.hit_targets ?? "-")],
        ["scripts ran / skipped", `${meta.scripts_ran || 0} / ${meta.scripts_skipped || 0}`],
        ["images / controls", `${meta.imgCount || 0} / ${meta.controlCount || 0}`],
        ["content height", `${meta.content_h || 0}px`], ["last frame", lastStr],
      ],
    };
  }
  const rep = input.aml_rep || {}, fds = Array.isArray(rep.findings) ? rep.findings : [];
  return {
    ok: true, chips, frames_host: fstats, tier_ok: !!rep.ok,
    tier_text: rep.ok ? `Tier ${rep.risk_tier ?? "-"}` : "Blocked",
    console_text: fds.length ? fds.map((f) => `${f.code || "?"}: ${f.detail || ""}`).join("\n") : (rep.error || "(no findings)"),
    cards: [
      ["risk tier", String(rep.risk_tier ?? "-")], ["findings", String(fds.length)],
      ["state n", String(input.state_n || 0)], ["AML bytes", String(rep.aml_bytes ?? input.src_bytes ?? 0)],
      ["AMLB bytes", String(rep.amlb_bytes ?? "-")], ["last frame", lastStr],
    ],
  };
}

async function fetchTextStream(url, signal, ms, opts = {}, onChunk = null, wrapPlain = true, metaOut = null) {
  const c = childSignal(signal, ms);
  try {
    const resp = await fetch(url, { redirect: "follow", ...opts, signal: c.signal, credentials: "omit" });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    if (metaOut) metaOut.csp = resp.headers.get("content-security-policy") || "";
    const type = resp.headers.get("content-type") || "";
    const total = parseInt(resp.headers.get("content-length") || "0", 10) || 0;
    const fmt = (t) => (wrapPlain ? wrapPlainIfNeeded(t, type) : t);
    if (!resp.body || typeof resp.body.getReader !== "function") {
      const text = await resp.text();
      if (!text.trim()) throw new Error("empty response");
      return fmt(text);
    }
    let useByob = ANET5_BYOB_OK, reader;
    try { reader = useByob ? resp.body.getReader({ mode: "byob" }) : resp.body.getReader(); }
    catch { useByob = false; reader = resp.body.getReader(); }
    let byobBuf = useByob ? new ArrayBuffer(ANET5_BYOB_VIEW_MAX) : null;
    const dec = new TextDecoder("utf-8", { fatal: false });
    let acc = "", received = 0, lastEmit = 0, emitCount = 0, hasNonWs = false, emptyReads = 0;
    try {
      while (true) {
        let r;
        if (useByob) {
          if (!byobBuf || !byobBuf.byteLength) byobBuf = new ArrayBuffer(ANET5_BYOB_VIEW_MAX);
          const viewLen = Math.min(ANET5_BYOB_VIEW_MAX, Math.max(1, MAX_DOC_BYTES - received), byobBuf.byteLength);
          r = await reader.read(new Uint8Array(byobBuf, 0, viewLen));
          if (r.value?.buffer) byobBuf = r.value.buffer;
        } else {
          r = await reader.read();
        }
        if (r.done) break;
        const val = r.value;
        if (!val || !val.byteLength) {
          if (++emptyReads >= ANET5_BYOB_EMPTY_LIMIT) { try { await reader.cancel(); } catch {} break; }
          await new Promise((res) => setTimeout(res, 0));
          continue;
        }
        emptyReads = 0;
        received += val.byteLength;
        const piece = dec.decode(val, { stream: true });
        if (!hasNonWs && /\S/.test(piece)) hasNonWs = true;
        acc += piece;
        const now = performance.now();
        const minGap = Math.max(120, Math.min(600, acc.length >> 7));
        if (onChunk && emitCount < 6 && hasNonWs &&
            (acc.length >= 1024 || (emitCount === 0 && acc.length >= 320)) &&
            (emitCount === 0 || now - lastEmit >= minGap)) {
          emitCount++;
          lastEmit = now;
          onChunk(fmt(acc), received, total);
        }
        if (received >= MAX_DOC_BYTES) { try { await reader.cancel(); } catch {} break; }
      }
      const tail = dec.decode();
      if (!hasNonWs && /\S/.test(tail)) hasNonWs = true;
      acc += tail;
    } finally { try { reader.releaseLock(); } catch {} }
    if (!hasNonWs) throw new Error("empty response");
    return fmt(acc);
  } finally { c.done(); }
}

const isJinaErrorEnvelope = (raw, mw) =>
  !!(mw?.e?.browser_media_is_jina_error &&
    mw.withStrings([String(raw || "")], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1])) === 1));

function jinaReaderToHtml(text, pageUrl, mw) {
  const html = mw?.e?.browser_media_jina_to_html &&
    mw.withStrings([String(text || ""), String(pageUrl || "")], (r, u) =>
      mw.callText("browser_media_jina_to_html", [...r, ...u, prefersDark() ? 1 : 0], 65536, 4 * 1024 * 1024));
  return html || `<!doctype html><html><body><pre>${escapeHtml(text)}</pre></body></html>`;
}

async function runAttempt(a, u, signal, onPartial, getMediaWasm = null) {
  let mwReady = null;
  const mwP = a.kind === "jina" && getMediaWasm
    ? getMediaWasm().then((w) => (mwReady = w)).catch(() => null)
    : null;
  const onChunk = onPartial ? (partial, received, total) => {
    if (a.kind === "jina") {
      if (!mwReady || isJinaErrorEnvelope(partial, mwReady)) return;
      onPartial({ html: jinaReaderToHtml(partial, a.pageUrl || u.href, mwReady), via: a.via, themed: true, effectiveUrl: a.downgradedUrl || null, received, total });
    } else {
      onPartial({ html: stripScriptsForPartial(partial), via: a.via, themed: false, effectiveUrl: null, received, total });
    }
  } : null;
  const wrapPlain = a.kind !== "jina" && !/\.aml(?:\?|#|$)/i.test(a.pageUrl || u.href);
  const fetchMeta = { csp: "" };
  const opts = a.opts || (a.cors ? { mode: "cors" } : {});
  const raw = await fetchTextStream(a.url, signal, a.ms, opts, onChunk, wrapPlain, fetchMeta);
  if (a.kind === "jina") {
    const mw = mwP ? await mwP : null;
    if (!mw) throw new Error("media wasm unavailable for Jina validation");
    if (isJinaErrorEnvelope(raw, mw)) throw new Error("upstream TLS/connection error");
    return { html: jinaReaderToHtml(raw, a.pageUrl || u.href, mw), via: a.via, themed: true, effectiveUrl: a.downgradedUrl || null, csp: fetchMeta.csp };
  }
  return { html: raw, via: a.via, themed: false, effectiveUrl: null, csp: fetchMeta.csp };
}

async function fetchUrlPdfBytes(rawUrl, signal, mw = null) {
  const plan = planFetchWithWasm(mw, rawUrl);
  const tries = [
    { via: "direct", url: rawUrl, ms: DIRECT_TIMEOUT_MS, opts: { mode: "cors" } },
    { via: "proxy:allorigins", url: plan.rawProxyUrl || RAW_PROXY_FALLBACK(rawUrl), ms: PROXY_TIMEOUT_MS, opts: {} },
  ];
  let lastErr = null;
  for (const t of tries) {
    if (signal?.aborted) throw new DOMException("aborted", "AbortError");
    const c = childSignal(signal, t.ms);
    try {
      const resp = await fetch(t.url, { ...t.opts, signal: c.signal, redirect: "follow", credentials: "omit" });
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
      if ((parseInt(resp.headers.get("content-length") || "0", 10) || 0) > MAX_PDF_BYTES) throw new Error("PDF exceeds 4 MiB limit");
      return { bytes: await readBoundedBytes(resp, MAX_PDF_BYTES), via: t.via, type: (resp.headers.get("content-type") || "").toLowerCase() };
    } catch (err) {
      if (signal?.aborted) throw err;
      lastErr = err;
    } finally { c.done(); }
  }
  throw lastErr || new Error("PDF fetch failed");
}

export async function fetchUrlHtml(rawUrl, signal, onPartial = null, getMediaWasm = null, getReadyMediaWasm = null) {
  const u = new URL(rawUrl);
  // Never block first direct/Wikipedia fetch on lazy media Wasm download; use mediaWasm synchronously if already loaded.
  const plan = planFetchWithWasm(getReadyMediaWasm ? getReadyMediaWasm() : null, u.href);
  let lastErr = null;
  for (const a of plan.direct || []) {
    if (signal?.aborted) throw new DOMException("aborted", "AbortError");
    try { return await runAttempt(a, u, signal, onPartial, getMediaWasm); }
    catch (err) { if (signal?.aborted) throw err; lastErr = err; }
  }
  const readyMw = getReadyMediaWasm ? getReadyMediaWasm() : null;
  const proxies = (readyMw ? planFetchWithWasm(readyMw, u.href).proxies : plan.proxies) || [];
  if (!proxies.length) throw lastErr || new Error("network error");
  return raceProxyAttempts(proxies, (a, sig, emit) => runAttempt(a, u, sig, emit, getMediaWasm), onPartial, signal, lastErr);
}

// Race proxy attempts in parallel: the first stream to emit a partial claims the screen; siblings finishing
// earlier are held as fallbacks and used only if the claimed stream fails.
export function raceProxyAttempts(attempts, start, onPartial, signal, lastErr = null) {
  let claimed = null, settled = false, remaining = attempts.length, errOut = lastErr;
  const ctls = attempts.map(() => new AbortController());
  const held = new Map();
  let onParentAbort = null;
  return new Promise((resolve, reject) => {
    const finish = (fn, v) => {
      if (settled) return;
      settled = true;
      ctls.forEach((c) => c.abort());
      signal?.removeEventListener("abort", onParentAbort);
      fn(v);
    };
    onParentAbort = () => finish(reject, new DOMException("aborted", "AbortError"));
    if (signal) {
      if (signal.aborted) { onParentAbort(); return; }
      signal.addEventListener("abort", onParentAbort, { once: true });
    }
    attempts.forEach((a, idx) => {
      const emit = onPartial ? (info) => {
        if (settled) return;
        if (claimed === null) claimed = idx;
        if (claimed === idx) onPartial(info);
      } : null;
      start(a, ctls[idx].signal, emit).then(
        (res) => {
          if (settled) return;
          if (claimed !== null && claimed !== idx) { held.set(idx, res); return; }
          finish(resolve, res);
        },
        (err) => {
          if (settled) return;
          errOut = err;
          if (--remaining === 0 && claimed !== idx) { finish(reject, errOut || new Error("network error")); return; }
          if (claimed === idx) {
            claimed = null;
            const next = held.values().next();
            if (!next.done) { finish(resolve, next.value); return; }
            if (remaining === 0) finish(reject, errOut || new Error("network error"));
          }
        },
      );
    });
  });
}

export async function runPool(jobs, n, signal) {
  let next = 0;
  const worker = async () => {
    while (next < jobs.length && !signal?.aborted) {
      try { await jobs[next++](); } catch {}
    }
  };
  await Promise.all(Array.from({ length: Math.max(0, Math.min(n, jobs.length)) }, worker));
}

export const imagePxBudget = (total) => Math.max(16384, Math.min(1048576, Math.floor(4194304 / Math.max(1, total))));
export const hasLiveFrame = (hasFrame, doc, wasm) => Boolean(hasFrame && doc && wasm?.frame?.ptr > 0);

export function resolveFollowHref(navUrl, baseUrl) {
  if (!navUrl) return null;
  const target = resolveHref(navUrl, baseUrl);
  return /^aml:/i.test(target) && !String(baseUrl || "").toLowerCase().startsWith("aml:") ? null : target;
}

export function resetFieldForNewHtml(state, nextSrc, closeFieldFn) {
  if (state.renderedSrc === nextSrc) return false;
  if (state.field) closeFieldFn(false);
  state.formVals = {};
  state.renderedSrc = nextSrc;
  return true;
}

export const isUnknownControlReply = (reply) => Boolean(reply && reply.ok === false && reply.error === "unknown control");

export function rekeyFormValsForGen(formVals, parseGen) {
  if (!formVals || !Number.isInteger(parseGen) || parseGen < 0) return {};
  const out = {};
  for (const [k, v] of Object.entries(formVals)) {
    const m = /^(n:|__details:n:)\d+:(\d+)$/.exec(k);
    if (m) out[`${m[1]}${parseGen}:${m[2]}`] = v;
  }
  return out;
}

export async function readBoundedBytes(resp, maxBytes) {
  if (!resp.body || typeof resp.body.getReader !== "function") {
    const bytes = new Uint8Array(await resp.arrayBuffer());
    if (bytes.length > maxBytes || !bytes.length) throw new Error("bad size");
    return bytes;
  }
  const reader = resp.body.getReader();
  const chunks = [];
  let received = 0;
  try {
    while (true) {
      const { done, value } = await reader.read();
      if (done) break;
      if (value?.byteLength) {
        received += value.byteLength;
        if (received > maxBytes) { try { await reader.cancel(); } catch {} throw new Error("too large"); }
        chunks.push(value);
      }
    }
  } finally { try { reader.releaseLock(); } catch {} }
  if (!received) throw new Error("bad size");
  if (chunks.length === 1) return chunks[0];
  const out = new Uint8Array(received);
  for (let off = 0, i = 0; i < chunks.length; off += chunks[i++].byteLength) out.set(chunks[i], off);
  return out;
}

function capBytes(bytes, cap) {
  if (bytes.length <= cap) return bytes;
  let n = cap;
  while (n > 0 && (bytes[n] & 0xc0) === 0x80) n--;
  return bytes.subarray(0, n);
}

const trimUtf8 = (s, maxB) => TD.decode(capBytes(TE.encode(String(s || "")), maxB));

// ---------------------------------------------------------------------------
// Browser shell
// ---------------------------------------------------------------------------

async function boot() {
  const $ = (id) => document.getElementById(id);
  const mk = (tag, cls, text, attrs, ...kids) => {
    const el = document.createElement(tag);
    if (cls) el.className = cls;
    if (text != null) el.textContent = text;
    if (attrs) for (const [k, v] of Object.entries(attrs)) {
      if (k === "on") for (const [ev, fn] of Object.entries(v)) el.addEventListener(ev, fn);
      else if (k === "type" || k === "title" || k === "id") el[k] = v;
      else if (k.startsWith("data-")) el.dataset[k.slice(5)] = v;
      else el.setAttribute(k, v);
    }
    if (kids.length) el.append(...kids);
    return el;
  };
  const [
    viewport, canvas, urlInput, urlForm, omniDrop, lock, badge, progress, scroller, scrollSpacer,
    pill, bootMsg, btnBack, btnFwd, btnReload, btnReader, btnStar, btnLibrary, btnHomeBrand,
    btnTheme, btnMarkup, btnDev, drawerLibrary, libBookmarks, libHistory, libWalPill,
    drawerMarkup, drawerDev, markup, markupKind, tabsEl, btnNewTab, btnFind, findbar,
    findInput, findCount, findPrev, findNext, findClose, fieldPill, fieldInput, fieldArea,
    subPill, shieldBadge, dtShield, audioPill, audioPlay, audioTitle, audioTime, audioSpec, audioClose,
  ] = [
    "viewport", "view", "url-input", "url-form", "omni-drop", "url-lock", "speed-badge", "progress",
    "scroller", "scroll-spacer", "hover-pill", "boot-msg", "btn-back", "btn-fwd", "btn-reload",
    "btn-reader", "btn-star", "btn-library", "btn-home-brand", "btn-theme", "btn-markup",
    "btn-devtools", "library-drawer", "lib-bookmarks", "lib-history", "lib-wal-pill", "drawer-markup",
    "drawer-devtools", "markup", "markup-kind", "tabs", "btn-newtab", "btn-find", "findbar",
    "find-input", "find-count", "find-prev", "find-next", "find-close", "field-pill", "field-input",
    "field-area", "sub-pill", "shield-badge", "dt-shield", "audio-pill", "audio-play", "audio-title",
    "audio-time", "audio-spec", "audio-close",
  ].map($);
  const ctx = canvas.getContext("2d", { alpha: false });
  const progBar = progress.querySelector(".bar");

  const fontFiles = ["sans", "bold", "mono"].map((f) => `./fonts/${f}.ttf?v=${ASSET_VER}`);
  const getBuf = (u, ms = 30000) => {
    const c = childSignal(null, ms);
    return fetch(u, { signal: c.signal }).then((r) => (r.ok ? r.arrayBuffer() : null)).catch(() => null).finally(c.done);
  };
  const earlyBoot = typeof window !== "undefined" && (window.__alienV18Boot || window.__alienV17Boot || window.__alienV16Boot) || null;
  let wasmProfile = "lean-web", wasmModule = null, initialInst = null;
  const [earlyWasmRes, sansBuf] = await Promise.all([
    earlyBoot?.wasm || Promise.resolve(null),
    earlyBoot?.sans || getBuf(fontFiles[0]),
  ]);
  if (earlyWasmRes?.module && earlyWasmRes.instance &&
      WebAssembly.Module.imports(earlyWasmRes.module).length === 0 &&
      H.REQUIRED_WEB_EXPORTS.every((k) => typeof earlyWasmRes.instance.exports[k] === "function")) {
    wasmModule = earlyWasmRes.module;
    initialInst = earlyWasmRes.instance;
  } else {
    const leanCand = await H.tryCompileAndValidateWebWasm(await getBuf(`./alien_browser_web.wasm?v=${ASSET_VER}`), H.REQUIRED_WEB_EXPORTS);
    if (leanCand) { wasmModule = leanCand.mod; initialInst = leanCand.inst; }
  }
  if (!wasmModule) {
    wasmProfile = "full";
    const fullCand = await H.tryCompileAndValidateWebWasm(await getBuf(`./alien_browser.wasm?v=${ASSET_VER}`),
      ["alien_wasm_alloc", "alien_wasm_free", "browser_render_web_rgba", "browser_os_status_json"]);
    if (fullCand) { wasmModule = fullCand.mod; initialInst = fullCand.inst; }
  }
  if (!wasmModule) { bootMsg.textContent = "Could not load ./alien_browser_web.wasm or ./alien_browser.wasm"; return; }
  const fontBytes = [sansBuf ? new Uint8Array(sansBuf) : null, null, null];
  let fontsLoaded = 0;

  function makeLazyWasm({ url, label, maxMem, validate, onReady = null, onFail = "throw", setRef }) {
    let inst = null, pending = null;
    return async function load() {
      if (inst && inst.memoryBytes() < maxMem) return inst;
      if (inst) { inst = null; pending = null; setRef(null); }
      if (!pending) {
        pending = (async () => {
          showSubPill(label, 2000);
          const cand = await validate(await getBuf(url));
          if (!cand) { pending = null; if (onFail === "null") return null; throw new Error(`Could not load or validate ${url}`); }
          const w = new H.AlienWasm(cand.inst.exports);
          w.onFatal = () => { if (inst === w) { inst = null; pending = null; setRef(null); } };
          inst = w;
          setRef(w);
          onReady?.(w);
          return w;
        })().catch((err) => { pending = null; if (onFail === "null") return null; throw err; });
      }
      return pending;
    };
  }

  let mediaWasm = null, imgdecWasm = null, jsWasm = null;
  const REQUIRED_IMGDEC_EXPORTS = [
    "alien_wasm_alloc", "alien_wasm_free",
    "browser_imgdec_decode_image_rgba", "browser_imgdec_decode_data_uri_rgba", "browser_imgdec_inline_media_json",
  ];
  const loadMediaCore = makeLazyWasm({
    url: `./alien_browser_media.wasm?v=${ASSET_VER}`,
    label: "Loading alien_browser_media.wasm...",
    maxMem: RECYCLE_BYTES,
    validate: H.tryCompileAndValidateMediaWasm,
    onReady: (mw) => {
      if (fontBytes[0] && mw.e.browser_media_load_font) {
        mw.withStrings([fontBytes[0]], ([p, len]) => Number(mw.e.browser_media_load_font(0n, p.v, len)));
      }
    },
    setRef: (w) => { mediaWasm = w; },
  });
  const loadShellWasm = loadMediaCore;
  const loadMediaWasm = () => (wasmProfile === "full" ? Promise.resolve(null) : loadMediaCore());
  const ensureMediaWasm = loadMediaWasm;
  const loadImgdecWasm = makeLazyWasm({
    url: `./alien_browser_imgdec.wasm?v=${ASSET_VER}`,
    label: "Loading 64 MiB alien_browser_imgdec.wasm...",
    maxMem: 48 * 1024 * 1024,
    validate: async (buf) => (G.validateWasmMemoryCeiling(buf, 1024, true) ? H.tryCompileAndValidateWebWasm(buf, REQUIRED_IMGDEC_EXPORTS) : null),
    onFail: "null",
    setRef: (w) => { imgdecWasm = w; },
  });
  const loadJsWasm = makeLazyWasm({
    url: `./alien_browser_js.wasm?v=${ASSET_VER}`,
    label: "Loading alien_browser_js.wasm...",
    maxMem: RECYCLE_BYTES,
    validate: H.tryCompileAndValidateJsWasm,
    setRef: (w) => { jsWasm = w; },
  });

  async function fulfillJsPendingFetches(baseOrigin, urls, headerCsp = "", htmlSrc = "") {
    const out = {}, list = Array.isArray(urls) ? urls.slice(0, 8) : [];
    if (!list.length) return out;
    const mw = await loadShellWasm().catch(() => null);
    if (!mw) return out;
    const cspConnect = combinePageCspWithWasm(headerCsp, htmlSrc, mw);
    for (const rawUrl of list) {
      if (!anet5CspConnectAllowed(rawUrl, baseOrigin, cspConnect, mw)) continue;
      let resolvedUrl;
      try { resolvedUrl = baseOrigin ? new URL(rawUrl, baseOrigin).href : new URL(rawUrl).href; } catch { continue; }
      try {
        const body = (await fetchTextStream(resolvedUrl, null, DIRECT_TIMEOUT_MS, { redirect: "error" }, null, false)).slice(0, 65536);
        out[rawUrl] = out[resolvedUrl] = body;
      } catch {}
    }
    return out;
  }

  async function runLazyJsForDoc(d, clickKey = "", evSpec = "") {
    if (!d || d.kind !== "html" || !W.e.browser_web_apply_js_state_json) return null;
    const gen = d.loadGen || 0;
    const stale = () => S.doc !== d || (d.loadGen || 0) !== gen;
    if (stale()) return null;
    try {
      const JW = await loadJsWasm();
      if (stale() || !JW?.e?.browser_js_exec_page_json) return null;
      const base = d.base || d.url || "", htmlStr = d.src || "", htmlBytes = capBytes(TE.encode(htmlStr), MAX_DOC_BYTES);
      const stateJson = JSON.stringify(d.jsState || {});
      let csp = d.effectiveCsp || "";
      if (!csp) {
        if (htmlStr.toLowerCase().includes("content-security-policy")) {
          const mw = await loadShellWasm().catch(() => null);
          if (stale()) return null;
          csp = combinePageCspWithWasm(d.headerCsp || "", htmlStr, mw);
        } else csp = d.headerCsp || "'self'";
        d.effectiveCsp = csp;
      }
      const execJs = (fcJson) => JW.withStrings([htmlBytes, base, stateJson, clickKey, evSpec, fcJson, csp],
        (h, u, st, ck, ev, fc, cs) => JW.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]));
      let res = execJs(JSON.stringify(d.jsFetchCache || {}));
      if (res?.ok && Array.isArray(res.pending_fetches) && res.pending_fetches.length) {
        const fetched = await fulfillJsPendingFetches(base, res.pending_fetches, d.headerCsp || "", htmlStr);
        if (stale()) return null;
        if (Object.keys(fetched).length) {
          d.jsFetchCache = { ...(d.jsFetchCache || {}), ...fetched };
          if (clickKey || evSpec || !d.jsBooted) res = execJs(JSON.stringify(d.jsFetchCache));
        }
      }
      if (!res?.ok || stale()) return null;
      const payload = JSON.stringify(res);
      const applied = W.withStrings([payload], (p) => W.callJson("browser_web_apply_js_state_json", [...p]));
      if (applied?.ok) {
        d.jsState = res.state || {};
        if (Array.isArray(res.click_keys)) d.jsClickKeys = res.click_keys.slice();
        d.jsLastApplyJson = payload;
        d.jsBooted = true;
        S.contentH = Math.max(S.cssH, applied.content_h | 0);
        syncScrollHeight();
        repaint();
        if (!drawerDev.hidden) void updateDevtools();
        return { ok: true, default_prevented: !!res.default_prevented };
      }
    } catch (err) { console.warn("lazy JS execution skipped:", err); }
    return null;
  }

  async function startWasm() {
    const inst = initialInst || await WebAssembly.instantiate(wasmModule, {});
    initialInst = null;
    const w = new H.AlienWasm(inst.exports);
    let n = 0;
    for (let slot = 0; slot < 3; slot++) {
      const bytes = fontBytes[slot] || fontBytes[0];
      if (bytes && w.withStrings([bytes], ([p, len]) => Number(w.e.browser_load_font(BigInt(slot), p.v, len))) === 0) n++;
    }
    fontsLoaded = n;
    w.onFatal = () => scheduleRecycle(true);
    return w;
  }

  let W = await startWasm();
  // Defer bold.ttf & mono.ttf until after Frame 1 paint to keep cold boot minimal.
  setTimeout(() => {
    Promise.all([getBuf(fontFiles[1]), getBuf(fontFiles[2])]).then((bufs) => {
      let upgraded = false;
      bufs.forEach((b, i) => {
        const slot = i + 1;
        if (!b || fontBytes[slot]) return;
        fontBytes[slot] = new Uint8Array(b);
        if (W?.e?.browser_load_font) {
          W.withStrings([fontBytes[slot]], ([p, len]) => Number(W.e.browser_load_font(BigInt(slot), p.v, len)));
          upgraded = true;
        }
      });
      if (upgraded && S.doc) repaint();
      if (upgraded && typeof window !== "undefined") {
        window.__alienV18FidelityTs = window.__alienV17FidelityTs = window.__alienV16FidelityTs = performance.now();
      }
    }).catch(() => {});
  }, 0);

  let recycling = null, recycledFor = null;
  function scheduleRecycle(force) {
    if (recycling || (!force && W.memoryBytes() < RECYCLE_BYTES) || (recycledFor && recycledFor === S.doc)) return;
    recycledFor = S.doc;
    recycling = startWasm().then((w) => {
      W = w;
      if (S.doc) { renderDoc(); restoreFormVals(); startSubresources(); }
    }).catch((e) => console.error(e)).finally(() => { recycling = null; });
  }

  const S = {
    doc: null, scrollY: 0, contentH: 0, stateN: 0, cssW: 1, cssH: 1, dprQ4: 16, phys: { w: 1, h: 1 },
    back: [], fwd: [], nav: null, navSeq: 0, frames: [], lastFrameMs: 0, urlAudit: null,
    paintQueued: false, hoverQueued: null, formVals: {}, sub: null, subTimer: 0, field: null,
    fieldTimer: 0, renderedSrc: null, find: { open: false, q: "", matches: [], idx: 0, timer: 0 },
    sel: { dragging: false, x0: 0, y0: 0, x1: 0, y1: 0, text: "", rects: [], suppressClick: false, raf: 0 },
    audio: { ctx: null, src: null, buf: null, info: null, playing: false, label: "" },
    audioGen: 0, osStatus: null, hasFrame: false, zoom: 1.0, focusIdx: -1,
    library: { bookmarks: [], history: [], walBytes: 0, walValid: true },
  };
  const tabs = [];
  let active = null, tabSeq = 0;

  // ----- chrome UI -----

  const setProgress = (pct) => { if (progBar) progBar.style.width = `${clamp(pct, 0, 100)}%`; };

  function setLoading(on) {
    document.body.classList.toggle("loading", on);
    btnReload.title = on ? "Stop" : "Reload";
    btnReload.setAttribute("aria-label", btnReload.title);
    if (on) { progress.classList.remove("done"); setProgress(12); return; }
    setProgress(100);
    progress.classList.add("done");
    setTimeout(() => { progress.classList.remove("done"); if (!document.body.classList.contains("loading")) setProgress(0); }, 450);
  }

  function setUrlBar(url, via = "") {
    if (document.activeElement !== urlInput) urlInput.value = G.stripChromeBidi(url);
    const proxied = typeof via === "string" && via.startsWith("proxy:");
    const verifiedHttps = url.startsWith("https:") && (via === "direct" || via === "wikipedia-rest");
    const pendingOrErr = !via || via === "loading" || via === "error" || via === "blocked";
    const isLocal = url.startsWith("aml:") || url.startsWith("about:") || via === "local-pdf";
    const state = isLocal ? "local" : proxied ? "proxied" : verifiedHttps ? "secure" : pendingOrErr ? "local" : "insecure";
    lock.className = "lock " + state;
    lock.title = {
      local: { loading: "Loading...", error: "Page could not be loaded", blocked: "Blocked by URL policy", "local-pdf": "Local Zero-Cap PDF" }[via] || "Built-in page",
      proxied: "Loaded via public CORS proxy (third-party relay, not end-to-end verified)",
      secure: "Secure connection",
      insecure: "Not secure",
    }[state];
  }

  const updateNavButtons = () => { btnBack.disabled = !S.back.length; btnFwd.disabled = !S.fwd.length; };

  function noteFrame(ms) {
    S.lastFrameMs = ms;
    S.frames.push(ms);
    if (S.frames.length > 120) S.frames.shift();
    badge.textContent = `${ms < 10 ? ms.toFixed(1) : Math.round(ms)} ms \u00b7 Wasm32`;
    badge.classList.toggle("fast", ms < 16);
  }

  const syncScrollHeight = () => { scrollSpacer.style.height = `${Math.round(Math.max(S.cssH, S.contentH) * S.zoom)}px`; };

  // ----- painting -----

  function blit(srcWasm = W) {
    ctx.putImageData(srcWasm.frameImage(S.phys.w, S.phys.h), 0, 0);
    S.hasFrame = true;
    S.lastFrameWasm = srcWasm;
    S.lastFrameDoc = S.doc;
    drawOverlays();
    bootMsg.hidden = true;
  }

  function drawOverlays() {
    if (!S.doc || (S.doc.kind !== "html" && S.doc.kind !== "pdf")) return;
    const kx = S.phys.w / S.cssW, ky = S.phys.h / S.cssH;
    const rs = S.sel.rects;
    if (rs?.length) {
      ctx.save();
      ctx.fillStyle = "rgba(26, 115, 232, 0.28)";
      for (const m of rs) {
        const top = m.y - S.scrollY;
        if (top + m.h >= 0 && top <= S.cssH) {
          ctx.fillRect(Math.round(m.x * kx), Math.round(top * ky), Math.max(2, Math.round(m.w * kx)), Math.max(2, Math.round(m.h * ky)));
        }
      }
      ctx.restore();
    }
    const f = S.find;
    if (!f.open || !f.matches.length) return;
    if (f.contentRev !== undefined && S.presentedContentRev !== undefined && f.contentRev !== S.presentedContentRev) return;
    ctx.save();
    f.matches.forEach((m, i) => {
      const top = m.fixed === true ? m.y : m.y - S.scrollY;
      if (top + m.h < 0 || top > S.cssH) return;
      const x = Math.round(m.x * kx), y = Math.round(top * ky), w = Math.max(2, Math.round(m.w * kx)), h = Math.max(2, Math.round(m.h * ky));
      const on = i === f.idx;
      ctx.fillStyle = on ? "rgba(255, 140, 0, 0.40)" : "rgba(255, 214, 0, 0.30)";
      ctx.fillRect(x, y, w, h);
      if (on) {
        ctx.lineWidth = Math.max(1, Math.round(kx * 1.5));
        ctx.strokeStyle = "rgba(230, 110, 0, 0.95)";
        ctx.strokeRect(x + 0.5, y + 0.5, w - 1, h - 1);
      }
    });
    ctx.restore();
  }

  const redrawOverlay = () => { const fw = S.lastFrameWasm || W; if (S.lastFrameDoc === S.doc && hasLiveFrame(S.hasFrame, S.doc, fw)) blit(fw); };
  const renderArgsHtml = () => [S.cssW, S.cssH, S.dprQ4];

  let lastRenderedDoc = null;
  function renderDoc() {
    const d = S.doc;
    if (!d) return;
    if (d !== lastRenderedDoc) { lastRenderedDoc = d; S.focusIdx = -1; focusedNonTextCtl = null; closeField(false); }
    else if (S.field) closeField(false);
    S.renderedSrc = d.kind === "html" ? d.src : null;
    const need = S.phys.w * S.phys.h * 4, t0 = performance.now();
    let r;
    if (d.kind === "pdf") {
      const dark = prefersDark() ? 1 : 0;
      const pdfBytes = d.pdfBytes instanceof Uint8Array ? d.pdfBytes.subarray(0, MAX_PDF_BYTES) : new Uint8Array(0);
      if (wasmProfile === "lean-web") {
        if (!mediaWasm) {
          S.hasFrame = false;
          bootMsg.hidden = false;
          bootMsg.textContent = "Loading alien_browser_media.wasm...";
          ensureMediaWasm().then(() => { if (S.doc === d) renderDoc(); }).catch((err) => {
            const msg = String(err?.message || "Media module load failed");
            if (S.doc === d) { bootMsg.hidden = false; bootMsg.textContent = `PDF error: ${msg}`; }
            showSubPill(msg, 2200);
          });
          return;
        }
        const info = mediaWasm.withStrings([d.url, pdfBytes], (u, b) =>
          mediaWasm.callJson("browser_media_load_pdf_json", [...u, ...b, S.cssW, S.cssH, dark]));
        if (info?.ok) {
          d.title = info.title || d.title || "PDF Document";
          d.meta = info;
          const pdfHtml = info.html || errorPageWithWasm(mediaWasm, info.url || d.url, d.title, `Zero-Cap PDF (${pdfBytes.length} bytes)`);
          r = W.withStrings(["about:pdf", capBytes(TE.encode(pdfHtml), MAX_DOC_BYTES)], (u, h) =>
            W.call("browser_render_web_rgba", [...u, ...h, ...renderArgsHtml(), S.scrollY, dark], W.frame, need, false));
          if (r.n <= -2) r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, false);
          const meta = W.callJson("browser_web_meta_json", []);
          S.contentH = Math.max(S.cssH, (meta?.ok ? meta.content_h : info.content_h) | 0);
        } else r = { n: -1, error: info?.error || "PDF decode failed" };
      } else {
        const info = W.withStrings([d.url, pdfBytes], (u, b) => W.callJson("browser_web_load_pdf_json", [...u, ...b, S.cssW, S.cssH, dark]));
        if (info?.ok) { S.contentH = Math.max(S.cssH, info.content_h | 0); d.title = info.title || d.title || "PDF Document"; d.meta = info; }
        r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, true);
      }
    } else if (d.kind === "html") {
      const base = d.base || d.url;
      const dark = (d.themed || base.startsWith("aml:") || base.startsWith("about:")) && prefersDark() ? 1 : 0;
      const html = capBytes(TE.encode(d.src), MAX_DOC_BYTES);
      r = W.withStrings([base, html], (u, h) =>
        W.call("browser_render_web_rgba", [...u, ...h, ...renderArgsHtml(), S.scrollY, dark], W.frame, need, false));
      if (r.n <= -2) r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, false);
      const meta = W.callJson("browser_web_meta_json", []);
      if (meta?.ok) {
        S.contentH = Math.max(S.cssH, meta.content_h | 0);
        S.presentedFrameId = meta.frame_id | 0;
        S.presentedContentRev = meta.content_rev | 0;
        S.frameInteractive = meta.frame_complete !== false;
        d.title = meta.title || d.title;
        d.meta = meta;
      }
      if (wasmProfile === "lean-web" && d.jsBooted && d.jsLastApplyJson && W.e.browser_web_apply_js_state_json) {
        const applied = W.withStrings([d.jsLastApplyJson], (p) => W.callJson("browser_web_apply_js_state_json", [...p]));
        if (applied?.ok) {
          S.contentH = Math.max(S.cssH, applied.content_h | 0);
          r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, false);
        }
      } else if (wasmProfile === "lean-web" && !d.jsBooted && !d.streaming && W.e.browser_web_has_scripts) {
        if (W.withStrings([html], ([p, len]) => Number(W.e.browser_web_has_scripts(p.v, len))) === 1) {
          if (!d.jsBooting) { d.jsBooting = true; runLazyJsForDoc(d, "", "").finally(() => { d.jsBooting = false; }); }
        } else d.jsBooted = true;
      }
    } else r = paintAml(need);
    syncScrollHeight();
    finishFrame(r, need, t0);
    scheduleRecycle(false);
  }

  function paintAml(need) {
    const d = S.doc, src = capBytes(TE.encode(d.src), MAX_AML_BYTES);
    S.contentH = S.cssH + AML_MAX_SCROLL;
    const TW = W.e.browser_render_aml_hidpi_rgba ? W : mediaWasm;
    if (!TW?.e?.browser_render_aml_hidpi_rgba) {
      loadMediaWasm().then(() => { if (S.doc === d) repaint(); }).catch(() => {});
      return { n: 0, error: null };
    }
    const r = TW.withStrings([src], (s) =>
      TW.call("browser_render_aml_hidpi_rgba", [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, prefersDark() ? 1 : 0, 0], TW.frame, need, true));
    r.srcWasm = TW;
    return r;
  }

  function repaint() {
    const d = S.doc;
    if (!d) return;
    const need = S.phys.w * S.phys.h * 4, t0 = performance.now();
    let r;
    if (d.kind === "html" || d.kind === "pdf") {
      r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, true);
      if (r.n === -1 && !r.error) return renderDoc();
    } else r = paintAml(need);
    finishFrame(r, need, t0);
  }

  function syncPresentedMeta() {
    if (!S.doc || (S.doc.kind !== "html" && S.doc.kind !== "pdf") || !W?.e?.browser_web_meta_json) return;
    const m = W.callJson("browser_web_meta_json", []);
    const isV18Atomic = typeof W.e.browser_web_prepare_commit_frame === "function";
    if (m?.ok && isV18Atomic) {
      const ok = m.frame_complete === true && Number.isSafeInteger(m.frame_id) && m.frame_id > 0 && m.frame_id <= 2147483647;
      S.presentedFrameId = ok ? m.frame_id : 0;
      if (ok) S.presentedContentRev = Number.isSafeInteger(m.content_rev) && m.content_rev >= 0 ? m.content_rev : 0;
      S.frameInteractive = ok;
    } else if (m?.ok) {
      const next = Number.isSafeInteger(S.presentedFrameId) && S.presentedFrameId > 0 ? S.presentedFrameId + 1 : 1;
      S.presentedFrameId = next <= 2147483647 ? next : 1;
      S.presentedContentRev = Number.isSafeInteger(m.content_rev) && m.content_rev >= 0 ? m.content_rev : 0;
      S.frameInteractive = m.frame_complete !== false;
    } else { S.presentedFrameId = 0; S.frameInteractive = false; }
  }

  function finishFrame(r, need, t0) {
    const ms = performance.now() - t0;
    const isHtmlOrPdf = Boolean(S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf"));
    if (r?.n === need) {
      let committed = true;
      S.blitInFlight = true;
      try {
        if (isHtmlOrPdf) {
          syncPresentedMeta();
          if (S.frameInteractive) committed = G.atomicHostCommitFrame(W, S.presentedFrameId, () => blit(r.srcWasm || W));
          else { S.presentedFrameId = 0; blit(r.srcWasm || W); }
        } else blit(r.srcWasm || W);
      } finally { S.blitInFlight = false; }
      if (!committed) { S.presentedFrameId = 0; S.frameInteractive = false; canvas.style.visibility = "hidden"; }
      else canvas.style.visibility = "visible";
      noteFrame(ms);
    } else {
      S.frameInteractive = false;
      if (r?.error) { bootMsg.hidden = false; bootMsg.textContent = `Render error: ${r.error}`; }
    }
    const safeTitle = G.stripChromeBidi(S.doc?.title || "");
    document.title = safeTitle ? `${safeTitle} - AlienBrowser` : "AlienBrowser";
    updateTabLabel();
    updateStarButton();
    if (!drawerDev.hidden) void updateDevtools();
  }

  function requestPaint() {
    if (S.paintQueued) return;
    S.paintQueued = true;
    requestAnimationFrame(() => { S.paintQueued = false; repaint(); });
  }

  function scrollTo(y) {
    const ny = Math.round(clamp(y, 0, Math.max(0, S.contentH - S.cssH)));
    const targetTop = Math.round(ny * S.zoom);
    if (Math.round(scroller.scrollTop) !== targetTop) scroller.scrollTop = targetTop;
    if (ny === S.scrollY) return;
    S.scrollY = ny;
    positionField();
    requestPaint();
  }

  // ----- viewport sizing (exact physical pixels with native HiDPI zoom) -----

  function setZoom(nextZoom) {
    const z = Math.round(clamp(nextZoom, ZOOM_MIN, ZOOM_MAX) * 100) / 100;
    if (z === S.zoom) return;
    S.zoom = z;
    resize();
    showSubPill(`Zoom: ${Math.round(S.zoom * 100)}%`, 1400);
  }

  function resize() {
    const rawW = clamp(Math.floor(scroller.clientWidth || viewport.clientWidth), 1, 4096);
    const rawH = clamp(Math.floor(viewport.clientHeight), 1, 4096);
    const cssW = clamp(Math.floor(rawW / S.zoom), 1, 4096), cssH = clamp(Math.floor(rawH / S.zoom), 1, 4096);
    const dprQ4 = Math.round(Math.min(3, Math.max(0.75, (window.devicePixelRatio || 1) * S.zoom)) * 16);
    const phys = physDims(cssW, cssH, dprQ4);
    if (cssW === S.cssW && cssH === S.cssH && dprQ4 === S.dprQ4 && canvas.width === phys.w &&
        canvas.style.width === `${rawW}px` && canvas.style.height === `${rawH}px`) return;
    Object.assign(S, { cssW, cssH, dprQ4, phys, hasFrame: false });
    canvas.width = phys.w; canvas.height = phys.h;
    canvas.style.width = `${rawW}px`; canvas.style.height = `${rawH}px`;
    if (S.doc) {
      if (S.doc.kind === "pdf") { renderDoc(); scrollTo(S.scrollY); }
      else if (S.doc.kind === "html") {
        repaint();
        const meta = W.callJson("browser_web_meta_json", []);
        if (meta?.ok) S.contentH = Math.max(S.cssH, meta.content_h | 0);
        syncScrollHeight();
        scrollTo(S.scrollY);
      } else requestPaint();
    }
    positionField();
  }

  new ResizeObserver(() => resize()).observe(viewport);
  let dprQuery = null;
  const watchDpr = () => {
    dprQuery?.removeEventListener("change", onDpr);
    dprQuery = window.matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
    dprQuery.addEventListener("change", onDpr);
  };
  const onDpr = () => { watchDpr(); resize(); };
  watchDpr();
  resize();

  // ----- navigation -----

  const snapshot = () => (S.doc ? { ...S.doc, scrollY: S.scrollY, stateN: S.stateN, formVals: { ...S.formVals }, formValsSrc: S.doc.src } : null);

  function errDoc(url, heading, detail, code = "", via = "error", extra = {}) {
    return {
      kind: "html", url, title: heading, via, themed: true, ...extra,
      errMeta: { url, heading, detail, code },
      src: errorPageWithWasm(mediaWasm, url, heading, detail, code),
    };
  }

  function show(doc, scrollY = 0, stateN = 0) {
    abortSubresources();
    closeAudio();
    closeField(false);
    clearSelection(false);
    S.focusIdx = -1;
    focusedNonTextCtl = null;
    btnReader?.setAttribute("aria-pressed", String(!!doc.readerOn));
    doc.loadGen = (doc.loadGen || 0) + 1;
    Object.assign(S, { doc, formVals: doc.formVals ? { ...doc.formVals } : {}, scrollY, stateN, contentH: S.cssH });
    syncScrollHeight();
    scroller.scrollTop = Math.round(scrollY * S.zoom);
    setUrlBar(doc.url, doc.via);
    try { W.e.browser_web_clear_subresources?.(); } catch {}
    renderDoc();
    restoreFormVals();
    updateStarButton();
    if (scrollY) scrollTo(scrollY);
    if (!doc.streaming) startSubresources();
    if (S.find.open) runFind(false);
    if (!drawerMarkup.hidden) syncMarkup(true);
    const qs = new URLSearchParams(location.search);
    qs.delete("proxy");
    if (doc.url === HOME_URL || doc.via === "local-pdf") qs.delete("url");
    else qs.set("url", doc.url);
    const q = qs.toString();
    history.replaceState(null, "", q ? `?${q}` : location.pathname);
  }

  const auditUrl = (url) => W.withStrings([url], (s) => W.callJson("browser_audit_url_json", s));

  async function navigate(raw, { push = true } = {}) {
    const url = normalizeUrl(raw);
    if (!url) return;
    S.nav?.abort();
    const ctl = new AbortController();
    S.nav = ctl;
    const seq = ++S.navSeq;
    S.hostRealmEpoch = (S.hostRealmEpoch || 0) + 1;
    const prev = snapshot();
    let pushed = false;
    const commit = (doc) => {
      if (seq !== S.navSeq) return;
      if (push && prev && !pushed) { S.back.push(prev); S.fwd = []; pushed = true; }
      updateNavButtons();
      show(doc);
      if (doc.via !== "error" && doc.via !== "blocked" && !doc.streaming) recordHistory(doc.url, tabTitle(doc));
    };
    pill.classList.remove("show");
    const isBuiltin = url.startsWith("aml://") || url === "about:pdf" || url === "about:audio";
    setUrlBar(url, isBuiltin ? "builtin" : "loading");

    if (url === "about:pdf" || url === "about:audio") {
      setLoading(false);
      S.nav = null;
      S.urlAudit = { ok: true, canonical: url, origin: "about:", builtin: true };
      const mw = await loadShellWasm().catch(() => null);
      if (seq !== S.navSeq) return;
      if (url === "about:pdf") {
        const pdfBytes = mw?.callRawBytes("browser_media_sample_pdf", [], mw.json, 4096, 65536) || null;
        commit(pdfBytes
          ? { kind: "pdf", url, pdfBytes, title: "AlienBrowser V10 Zero-Cap PDF", via: "builtin" }
          : errDoc(url, "PDF unavailable", "Could not load alien_browser_media.wasm.", "ERR_MEDIA_LOAD", "error", { title: "PDF Error" }));
      } else {
        const src = mw?.callText("browser_media_builtin_page", [0, prefersDark() ? 1 : 0], 4096, 65536) || null;
        const wav = mw?.callRawBytes("browser_media_demo_wav", [], mw.json, 65536, 131072) || null;
        commit(src
          ? { kind: "html", url, src, title: "Pure-Alien WAV Audio Player", via: "builtin", themed: true }
          : errDoc(url, "Audio unavailable", "Could not load alien_browser_media.wasm.", "ERR_MEDIA_LOAD", "error", { title: "Pure-Alien WAV Audio Player" }));
        if (wav) decodeAndLoadWav(wav, "440 Hz C-Major Chime (about:audio)").catch(() => {});
      }
      return;
    }

    if (url.startsWith("aml://")) {
      setLoading(false);
      S.nav = null;
      S.urlAudit = { ok: true, canonical: url, origin: "aml://", builtin: true };
      const page = builtinPage(url);
      if (page?.lazyKind !== undefined) {
        const mw = await loadShellWasm().catch(() => null);
        if (seq !== S.navSeq) return;
        const src = mw?.callText("browser_media_builtin_page", [page.lazyKind, prefersDark() ? 1 : 0], 4096, 65536) || "";
        commit(src ? { kind: page.kind, url, src, title: "", via: "builtin" }
          : errDoc(url, "Built-in page unavailable", "Could not load alien_browser_media.wasm.", "ERR_MEDIA_LOAD"));
        return;
      }
      commit(page ? { ...page, url, title: "", via: "builtin" }
        : errDoc(url, "Page not found", "There is no built-in page at this address.", "ERR_AML_NOT_FOUND", "error", { title: "" }));
      return;
    }

    const audit = auditUrl(url);
    S.urlAudit = audit;
    if (!audit?.ok) {
      setLoading(false);
      S.nav = null;
      commit(errDoc(url, "Blocked by AlienBrowser",
        "This address was rejected by the URL security policy (scheme allowlist, SSRF and homograph guards).",
        audit ? audit.error : "ERR_URL", "blocked", { base: "aml://blocked", title: "Blocked" }));
      return;
    }
    const canonical = audit.canonical || url;
    setLoading(true);
    try {
      const t0 = performance.now();
      if (isPdfUrlOrType(canonical, "")) {
        const { bytes, via } = await fetchUrlPdfBytes(canonical, ctl.signal, mediaWasm);
        if (ctl.signal.aborted || seq !== S.navSeq) return;
        commit({ kind: "pdf", url: canonical, pdfBytes: bytes, title: canonical.split("/").pop() || "PDF", via, fetchMs: performance.now() - t0 });
        return;
      }
      const onPartial = ({ html, via, themed, effectiveUrl, received, total }) => {
        if (ctl.signal.aborted || seq !== S.navSeq) return;
        setProgress(total > 0 ? 18 + Math.min(72, Math.round((received / total) * 72)) : Math.min(86, 18 + Math.round(Math.log2(1 + received / 1024) * 11)));
        badge.textContent = `${Math.max(1, Math.round(received / 1024))} KB…`;
        const finalUrl = effectiveUrl || canonical;
        if (html.startsWith("%PDF-") || (/\.aml(?:\?|#|$)/i.test(finalUrl) && isAmlSource(html))) return;
        const pdoc = { kind: "html", url: finalUrl, src: html, title: "", via, themed: !!themed, streaming: true };
        if (!pushed) {
          if (push && prev) { S.back.push(prev); S.fwd = []; }
          pushed = true;
          updateNavButtons();
          show(pdoc, 0, 0);
        } else {
          resetFieldForNewHtml(S, pdoc.src, closeField);
          S.doc = pdoc;
          setUrlBar(pdoc.url, pdoc.via);
          renderDoc();
        }
      };
      const { html, via, themed, effectiveUrl, csp } = await fetchUrlHtml(canonical, ctl.signal, onPartial, loadShellWasm, () => mediaWasm);
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      const finalUrl = effectiveUrl || canonical;
      if (html.startsWith("%PDF-")) {
        let pdfBytes = null;
        try {
          const rawRes = await fetchUrlPdfBytes(finalUrl, ctl.signal, mediaWasm);
          if (ctl.signal.aborted || seq !== S.navSeq) return;
          pdfBytes = rawRes?.bytes || null;
        } catch {}
        commit({ kind: "pdf", url: finalUrl, pdfBytes: pdfBytes || TE.encode(html), title: finalUrl.split("/").pop() || "PDF", via, fetchMs: performance.now() - t0 });
        return;
      }
      const remoteAml = /\.aml(?:\?|#|$)/i.test(finalUrl) && isAmlSource(html);
      const finalDoc = { kind: remoteAml ? "aml" : "html", url: finalUrl, src: html, title: "", via, themed: !!themed, headerCsp: csp || "", fetchMs: performance.now() - t0 };
      if (pushed) {
        const keepY = S.scrollY;
        resetFieldForNewHtml(S, finalDoc.kind === "html" ? finalDoc.src : null, closeField);
        S.doc = finalDoc;
        setUrlBar(finalDoc.url, finalDoc.via);
        renderDoc();
        recordHistory(finalDoc.url, tabTitle(finalDoc));
        if (keepY) scrollTo(keepY);
        startSubresources();
        if (S.find.open) runFind(false);
        if (!drawerMarkup.hidden) syncMarkup(true);
      } else commit(finalDoc);
    } catch (err) {
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      commit(errDoc(canonical, "This site can't be reached",
        "The page could not be fetched directly or through the public CORS gateways. It may block cross-origin reads, or you may be offline.",
        String(err?.message || err), "error", { title: "Can't reach this page" }));
    } finally {
      if (seq === S.navSeq) { setLoading(false); S.nav = null; }
    }
  }

  function cancelNav() { S.navSeq++; S.nav?.abort(); S.nav = null; setLoading(false); }

  function stepHistory(from, to) {
    if (!from.length) return;
    cancelNav();
    const cur = snapshot();
    if (cur) to.push(cur);
    const e = from.pop();
    updateNavButtons();
    show(e, e.scrollY || 0, e.stateN || 0);
  }
  const goBack = () => stepHistory(S.back, S.fwd);
  const goForward = () => stepHistory(S.fwd, S.back);

  function reload() {
    if (document.body.classList.contains("loading")) { cancelNav(); return; }
    if (!S.doc) return;
    if (!S.doc.live && (/^https?:/.test(S.doc.url) || S.doc.url.startsWith("aml://") || S.doc.url.startsWith("about:"))) {
      navigate(S.doc.url, { push: false });
    } else show(S.doc, S.scrollY, S.stateN);
  }

  // ----- pointer interaction -----

  function localPoint(ev) {
    const r = canvas.getBoundingClientRect();
    const sr = scroller ? scroller.getBoundingClientRect() : r;
    const vp = canvas.parentElement?.parentElement ? canvas.parentElement.parentElement.getBoundingClientRect() : sr;
    const pt = G.localDevPointFromRect(ev.clientX, ev.clientY, r, canvas.width || S.cssW, canvas.height || S.cssH, S.zoom);
    if (ev.clientX < Math.max(r.left, sr.left, vp.left) || ev.clientX >= Math.min(r.right, sr.right, vp.right) ||
        ev.clientY < Math.max(r.top, sr.top, vp.top) || ev.clientY >= Math.min(r.bottom, sr.bottom, vp.bottom)) {
      pt.inside = false;
    }
    return pt;
  }

  function followLink(navUrl, inNewTab = false) {
    if (!navUrl) return false;
    if (navUrl.startsWith("#")) { scrollTo(0); return true; }
    const target = resolveFollowHref(navUrl, S.doc.url);
    if (!target) return false;
    if (inNewTab && tabs.length < MAX_TABS) newTab(target);
    else navigate(target);
    return true;
  }

  function clearSelection(repaintNow = true) {
    if (!S.sel.text && !S.sel.rects.length) return;
    S.sel.text = "";
    S.sel.rects = [];
    if (repaintNow) redrawOverlay();
  }

  async function click(x, y, inNewTab = false, devPt = null) {
    const d = S.doc;
    if (!d || (devPt && !devPt.inside)) return;
    if (d.kind === "html" || d.kind === "pdf") {
      if (S.frameInteractive === false) return;
      const r = (devPt && S.presentedFrameId > 0 && W.e.browser_web_click_dev_json)
        ? W.callJson("browser_web_click_dev_json", [S.presentedFrameId, devPt.ix, devPt.iy], false)
        : W.callJson("browser_web_click_json", [x, y, S.scrollY], false);
      if (!r?.ok) return;
      if (r.needs_js && r.hit_id && wasmProfile === "lean-web") {
        const navSeq0 = S.navSeq | 0, inc0 = S.hostRealmEpoch || 1;
        const tok = { deadlineMs: performance.now() + 100, navSeq: navSeq0, inc: inc0, consumed: false };
        const applied = await runLazyJsForDoc(d, r.hit_id, "click");
        if (S.doc !== d || (S.navSeq | 0) !== navSeq0 || (S.hostRealmEpoch || 1) !== inc0) return;
        if (!applied || applied.ok === false || applied.default_prevented) return;
        if (!G.v17CheckClickToken(tok, performance.now(), S.navSeq | 0, S.hostRealmEpoch || 1)) return;
        if (r.nav_url && followLink(r.nav_url, inNewTab)) return;
      } else if (followLink(r.nav_url, inNewTab)) return;
      if (handleControlClick(r)) return;
      if (r.changed) {
        if (r.title) d.title = r.title;
        S.contentH = Math.max(S.cssH, r.content_h | 0);
        syncScrollHeight();
        const maxY = Math.max(0, S.contentH - S.cssH);
        if (S.scrollY > maxY) { S.scrollY = maxY; scroller.scrollTop = maxY; }
        repaint();
      }
    } else {
      const TW = W.e.browser_aml_hidpi_click_json ? W : mediaWasm;
      if (!TW?.e?.browser_aml_hidpi_click_json) return;
      const r = TW.withStrings([capBytes(TE.encode(d.src), MAX_AML_BYTES)], (s) =>
        TW.callJson("browser_aml_hidpi_click_json", [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, x, y]));
      if (!r?.ok || followLink(r.nav_url)) return;
      if (r.state_n !== S.stateN) { S.stateN = r.state_n; repaint(); }
    }
  }

  function hover(x, y) {
    const d = S.doc;
    if (!d || (d.kind !== "html" && d.kind !== "pdf")) {
      viewport.style.cursor = "default";
      viewport.classList.remove("pointer", "text");
      pill.classList.remove("show");
      return;
    }
    const r = W.e.browser_web_hover_info_json
      ? W.callJson("browser_web_hover_info_json", [x, y + S.scrollY])
      : W.callJson("browser_web_hover_json", [x, y, S.scrollY]);
    const href = r?.href ? resolveHref(r.href, d.url) : "";
    const cursor = W.e.browser_web_hover_info_json ? (r?.cursor || "default") : (r && (r.interactive || href) ? "pointer" : "default");
    viewport.style.cursor = cursor;
    viewport.classList.toggle("pointer", cursor === "pointer");
    viewport.classList.toggle("text", cursor === "text");
    if (href) { pill.textContent = G.stripChromeBidi(href); pill.classList.add("show"); }
    else pill.classList.remove("show");
  }

  function updateDragSelect() {
    S.sel.raf = 0;
    const d = S.doc;
    if (!d || (d.kind !== "html" && d.kind !== "pdf") || !W.e.browser_web_select_text_json) return;
    const r = W.callJson("browser_web_select_text_json", [S.sel.x0, S.sel.y0, S.sel.x1, S.sel.y1]);
    S.sel.text = typeof r?.text === "string" ? r.text : "";
    S.sel.rects = Array.isArray(r?.rects) ? r.rects : [];
    redrawOverlay();
  }

  const isHtmlOrPdfDoc = () => Boolean(S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf"));

  scroller.addEventListener("scroll", () => {
    const ny = Math.round(clamp(scroller.scrollTop / S.zoom, 0, Math.max(0, S.contentH - S.cssH)));
    if (ny !== S.scrollY) { S.scrollY = ny; positionField(); requestPaint(); }
  }, { passive: true });

  canvas.addEventListener("pointerdown", (ev) => {
    if (ev.pointerType !== "mouse" || ev.button !== 0 || !isHtmlOrPdfDoc() || !G.canDispatchPageInput(S)) return;
    const p = localPoint(ev);
    Object.assign(S.sel, { dragging: true, suppressClick: false, x0: p.x, y0: p.y + S.scrollY, x1: p.x, y1: p.y + S.scrollY });
  });
  for (const ev of ["pointerup", "pointercancel"]) canvas.addEventListener(ev, () => { S.sel.dragging = false; });

  canvas.addEventListener("click", (ev) => {
    if (S.sel.suppressClick) { S.sel.suppressClick = false; return; }
    if (isHtmlOrPdfDoc() && !G.canDispatchPageInput(S)) return;
    clearSelection(true);
    const p = localPoint(ev);
    if (p.inside) click(p.x, p.y, ev.ctrlKey || ev.metaKey, p);
  });
  canvas.addEventListener("auxclick", (ev) => {
    if (ev.button !== 1 || (isHtmlOrPdfDoc() && !G.canDispatchPageInput(S))) return;
    ev.preventDefault();
    const p = localPoint(ev);
    if (p.inside) click(p.x, p.y, true, p);
  });
  canvas.addEventListener("pointermove", (ev) => {
    if (ev.pointerType !== "mouse" || (isHtmlOrPdfDoc() && !G.canDispatchPageInput(S))) return;
    const p = localPoint(ev);
    if (S.sel.dragging) {
      const py = p.y + S.scrollY;
      if (Math.hypot(p.x - S.sel.x0, py - S.sel.y0) > 6) {
        S.sel.suppressClick = true; S.sel.x1 = p.x; S.sel.y1 = py;
        if (!S.sel.raf) S.sel.raf = requestAnimationFrame(updateDragSelect);
      }
      return;
    }
    if (!S.hoverQueued) requestAnimationFrame(() => { const q = S.hoverQueued; S.hoverQueued = null; if (q) hover(q.x, q.y); });
    S.hoverQueued = p;
  });
  canvas.addEventListener("pointerleave", () => {
    S.sel.dragging = false;
    pill.classList.remove("show");
    viewport.style.cursor = "default";
    viewport.classList.remove("pointer", "text");
  });

  // Drag-and-drop local .pdf files straight into the Zero-Cap PDF viewer.
  viewport.addEventListener("dragover", (ev) => {
    if (Array.from(ev.dataTransfer?.types || []).includes("Files")) { ev.preventDefault(); viewport.classList.add("drop-active"); }
  });
  viewport.addEventListener("dragleave", (ev) => { if (!viewport.contains(ev.relatedTarget)) viewport.classList.remove("drop-active"); });
  viewport.addEventListener("drop", async (ev) => {
    ev.preventDefault();
    viewport.classList.remove("drop-active");
    const file = ev.dataTransfer?.files?.[0];
    if (!file) return;
    if (typeof file.size === "number" && file.size > MAX_PDF_BYTES) { showSubPill("PDF exceeds 4 MiB limit", 2000); return; }
    try {
      const bytes = new Uint8Array(await file.arrayBuffer());
      if (!isPdfBytes(bytes) && !/\.pdf$/i.test(file.name)) { showSubPill("Drop a .pdf file to open zero-cap", 1800); return; }
      if (bytes.length > MAX_PDF_BYTES) { showSubPill("PDF exceeds 4 MiB limit", 2000); return; }
      cancelNav();
      const prev = snapshot();
      if (prev) { S.back.push(prev); S.fwd = []; updateNavButtons(); }
      show({ kind: "pdf", url: `file://${file.name}`, pdfBytes: bytes, title: file.name, via: "local-pdf" });
    } catch { showSubPill("Could not read dropped PDF", 1800); }
  });

  const TEXT_CTL_KINDS = new Set(["input", "text", "search", "url", "email", "textarea", "password"]);
  let focusedNonTextCtl = null;

  function focusNextControl(dir) {
    if (!isHtmlOrPdfDoc() || !W.e.browser_web_focus_next_json) return false;
    const prevIdx = S.focusIdx, r = W.callJson("browser_web_focus_next_json", [prevIdx, dir]);
    if (!r?.ok || r.action !== "focus" || !r.ctl) { focusedNonTextCtl = null; return false; }
    const nextIdx = r.index | 0, total = r.count | 0;
    if (total > 0 && prevIdx >= 0 && ((dir > 0 && nextIdx <= prevIdx) || (dir < 0 && nextIdx >= prevIdx))) {
      S.focusIdx = -1; focusedNonTextCtl = null; closeField(true); return false;
    }
    S.focusIdx = nextIdx;
    const y = r.y | 0, h = Math.max(24, r.h | 0);
    if (y < S.scrollY + 8 || y + h > S.scrollY + S.cssH - 8) scrollTo(y - Math.floor(S.cssH / 3));
    if (TEXT_CTL_KINDS.has(r.kind)) { focusedNonTextCtl = null; openField(r, r.kind); }
    else {
      focusedNonTextCtl = r; closeField(true); repaint();
      showSubPill(`Focus: ${r.name || r.ctl || r.kind} (${nextIdx + 1}/${total}) - Enter/Space to activate`, 1600);
    }
    return true;
  }

  const sendWasmKey = (key, shift) =>
    W.e.browser_web_key_json && S.doc?.kind === "html"
      ? W.withStrings([key], (k) => W.callJson("browser_web_key_json", [...k, shift ? 1n : 0n]))
      : null;

  viewport.addEventListener("keydown", (ev) => {
    if (ev.target === fieldInput || ev.target === fieldArea) return;
    if (isHtmlOrPdfDoc() && !G.canDispatchPageInput(S)) return;
    const plain = !ev.ctrlKey && !ev.metaKey && !ev.altKey;
    if (plain && (ev.key === "Enter" || ev.key === " ") && focusedNonTextCtl) {
      ev.preventDefault();
      if (sendWasmKey(ev.key, ev.shiftKey)?.changed) repaint();
      return;
    }
    if (plain && ev.key === "Tab") {
      const kr = sendWasmKey("Tab", ev.shiftKey);
      if (kr?.ok && kr.changed) { ev.preventDefault(); S.v13FocusedId = kr.focused_id || ""; repaint(); return; }
      if (focusNextControl(ev.shiftKey ? -1 : 1)) { ev.preventDefault(); return; }
    }
    if (plain && S.v13FocusedId && (ev.key === "Enter" || ev.key === "Backspace" || ev.key.length === 1)) {
      if (sendWasmKey(ev.key, ev.shiftKey)?.changed) { ev.preventDefault(); repaint(); return; }
    }
    const page = S.cssH * 0.9;
    const keys = { ArrowDown: 40, ArrowUp: -40, PageDown: page, PageUp: -page, " ": ev.shiftKey ? -page : page };
    if (ev.key in keys) { ev.preventDefault(); scrollTo(S.scrollY + keys[ev.key]); }
    else if (ev.key === "Home") scrollTo(0);
    else if (ev.key === "End") scrollTo(S.contentH);
  });

  document.addEventListener("keydown", (ev) => {
    const inEditable = ev.target && (ev.target.tagName === "INPUT" || ev.target.tagName === "TEXTAREA");
    const mod = ev.ctrlKey || ev.metaKey, key = ev.key.toLowerCase();
    if (mod && !ev.altKey && key === "c" && !inEditable && S.sel.text) {
      ev.preventDefault();
      const done = () => showSubPill("Copied", 1400);
      if (navigator.clipboard?.writeText) navigator.clipboard.writeText(S.sel.text).then(done, done);
      else done();
    } else if (mod && key === "l") { ev.preventDefault(); urlInput.focus(); urlInput.select(); }
    else if (mod && !ev.altKey && key === "f") { ev.preventDefault(); openFind(); }
    else if ((mod && !ev.altKey && key === "t") || (ev.altKey && key === "t")) { ev.preventDefault(); newTab(); }
    else if (((mod && !ev.altKey && key === "w") || (ev.altKey && key === "w")) && tabs.length > 1) { ev.preventDefault(); closeTab(active); }
    else if (mod && !ev.altKey && (ev.key === "=" || ev.key === "+")) { ev.preventDefault(); setZoom(S.zoom + ZOOM_STEP); }
    else if (mod && !ev.altKey && ev.key === "-") { ev.preventDefault(); setZoom(S.zoom - ZOOM_STEP); }
    else if (mod && !ev.altKey && ev.key === "0") { ev.preventDefault(); setZoom(1.0); }
    else if (ev.altKey && ev.key === "ArrowLeft") { ev.preventDefault(); goBack(); }
    else if (ev.altKey && ev.key === "ArrowRight") { ev.preventDefault(); goForward(); }
  });

  // ----- chrome events & Pure-Alien BM25 omnibox autocomplete -----

  const omniState = { hits: [], idx: -1, timer: 0, query: "" };

  function closeOmniDrop() {
    clearTimeout(omniState.timer);
    Object.assign(omniState, { hits: [], idx: -1, query: "" });
    urlInput.removeAttribute("aria-activedescendant");
    if (omniDrop) { omniDrop.hidden = true; omniDrop.textContent = ""; }
    urlInput.setAttribute("aria-expanded", "false");
  }

  function renderOmniDrop() {
    if (!omniDrop) return;
    omniDrop.textContent = "";
    if (!omniState.hits.length) {
      omniDrop.hidden = true;
      urlInput.setAttribute("aria-expanded", "false");
      urlInput.removeAttribute("aria-activedescendant");
      return;
    }
    omniState.hits.forEach((h, i) => {
      const k = h.kind === "bookmark" ? "BM" : h.kind === "tab" ? "TAB" : "HIST";
      const cls = h.kind === "bookmark" ? "bm" : h.kind === "tab" ? "tab" : "hist";
      const btn = mk("button", "omni-item" + (i === omniState.idx ? " active" : ""), null, {
        type: "button", id: `omni-opt-${i}`, role: "option", "aria-selected": String(i === omniState.idx),
        on: { click: (ev) => { ev.preventDefault(); closeOmniDrop(); urlInput.value = h.url || ""; navigate(h.url || ""); urlInput.blur(); viewport.focus({ preventScroll: true }); } },
      },
        mk("span", `omni-badge ${cls}`, k),
        mk("span", "omni-text", null, null,
          mk("span", "omni-title", G.stripChromeBidi(h.title || h.url || "")),
          mk("span", "omni-url", G.stripChromeBidi(h.url || ""))));
      omniDrop.appendChild(btn);
    });
    if (omniState.idx >= 0 && omniState.idx < omniState.hits.length) urlInput.setAttribute("aria-activedescendant", `omni-opt-${omniState.idx}`);
    else urlInput.removeAttribute("aria-activedescendant");
    omniDrop.hidden = false;
    urlInput.setAttribute("aria-expanded", "true");
  }

  async function runOmniboxSearch() {
    const q = urlInput.value.trim();
    if (!q || !W) { closeOmniDrop(); return; }
    const qBytes = capBytes(TE.encode(q), 256);
    if (W?.e?.browser_omnibox_search_json) {
      const docs = [];
      let id = 1;
      const add = (arr, kind, visits) => {
        for (const p of arr || []) {
          if (docs.length >= 1024 || !Array.isArray(p) || !p[0]) continue;
          docs.push({ id: id++, kind, url: trimUtf8(p[0], 512), title: trimUtf8(p[1] || p[0], 256), visits });
        }
      };
      add(S.library.bookmarks, "bookmark", 10);
      add(S.library.history, "history", 3);
      add(tabs.map((t) => [t?.doc?.url || "", t?.doc?.title || ""]), "tab", 5);
      add([
        ["aml://home", "AlienBrowser Home Start Page"], ["aml://html-js-demo", "Interactive JS-DOM Demo"],
        ["aml://aml-demo", "Native AML Reactive Studio"], ["about:pdf", "Zero-Cap PDF Viewer"],
        ["about:audio", "Zero-Trust Pure-Alien Audio"], ["https://example.com/", "Example Domain"],
        ["http://info.cern.ch/hypertext/WWW/TheProject.html", "World Wide Web First Website"],
        ["https://en.wikipedia.org/wiki/WebAssembly", "Wikipedia WebAssembly"],
        ["https://news.ycombinator.com/", "Hacker News"], ["https://text.npr.org/", "NPR Text Edition"],
      ], "bookmark", 2);
      while (docs.length && TE.encode(JSON.stringify(docs)).length > 1048576) docs.pop();
      const hits = W.withStrings([JSON.stringify(docs), qBytes], (d, qs) => W.callJson("browser_omnibox_search_json", [...d, ...qs]));
      if (urlInput.value.trim() !== q) return;
      Object.assign(omniState, { query: q, hits: Array.isArray(hits) ? hits.slice(0, 8) : [], idx: -1 });
      renderOmniDrop();
      return;
    }
    const mw = mediaWasm || await loadShellWasm().catch(() => null);
    if (!mw?.e?.browser_media_omnibox_query_json || urlInput.value.trim() !== q) { closeOmniDrop(); return; }
    const bms = [...(S.library.bookmarks || [])], hist = [...(S.library.history || [])];
    const tbs = tabs.map((t) => [t?.doc?.url || "", t?.doc?.title || ""]);
    let stJson = JSON.stringify({ bookmarks: bms, history: hist, tabs: tbs });
    while (TE.encode(stJson).length > 1048576 && (hist.length || bms.length || tbs.length)) {
      if (hist.length) hist.pop(); else if (bms.length) bms.pop(); else tbs.pop();
      stJson = JSON.stringify({ bookmarks: bms, history: hist, tabs: tbs });
    }
    const hits = mw.withStrings([stJson, qBytes], (st, qs) => mw.callJson("browser_media_omnibox_query_json", [...st, ...qs]));
    if (urlInput.value.trim() !== q) return;
    Object.assign(omniState, { query: q, hits: Array.isArray(hits) ? hits.slice(0, 8) : [], idx: -1 });
    renderOmniDrop();
  }

  urlForm.addEventListener("submit", (ev) => {
    ev.preventDefault();
    const curQ = urlInput.value.trim();
    const pick = omniState.idx >= 0 && omniState.hits[omniState.idx] && omniState.query === curQ ? omniState.hits[omniState.idx].url : urlInput.value;
    closeOmniDrop();
    navigate(pick);
    urlInput.blur();
    viewport.focus({ preventScroll: true });
  });
  urlInput.addEventListener("focus", () => setTimeout(() => urlInput.select(), 0));
  urlInput.addEventListener("input", () => {
    closeOmniDrop();
    omniState.timer = setTimeout(runOmniboxSearch, 35);
  });
  urlInput.addEventListener("keydown", (ev) => {
    if (omniState.hits.length && (ev.key === "ArrowDown" || ev.key === "ArrowUp")) {
      ev.preventDefault();
      omniState.idx = (omniState.idx + (ev.key === "ArrowDown" ? 1 : omniState.hits.length - 1)) % omniState.hits.length;
      renderOmniDrop();
      return;
    }
    if (ev.key === "Escape") {
      if (omniState.hits.length) { ev.preventDefault(); closeOmniDrop(); }
      else if (S.doc) { urlInput.value = S.doc.url; urlInput.blur(); }
    }
  });
  urlInput.addEventListener("blur", (ev) => {
    if (omniDrop?.contains(ev.relatedTarget)) return;
    setTimeout(closeOmniDrop, 180);
    if (S.doc && !urlInput.value.trim()) urlInput.value = S.doc.url;
  });
  btnBack.addEventListener("click", goBack);
  btnFwd.addEventListener("click", goForward);
  btnReload.addEventListener("click", reload);

  function toggleDrawer(drawer, btn, others) {
    const open = drawer.hidden;
    drawer.hidden = !open;
    btn.setAttribute("aria-pressed", String(open));
    if (open && window.innerWidth <= 720) {
      for (const [od, ob] of others) if (od && !od.hidden) { od.hidden = true; ob?.setAttribute("aria-pressed", "false"); }
    }
    return open;
  }

  const resetJsDocState = (d) => Object.assign(d, { jsState: {}, jsFetchCache: {}, jsLastApplyJson: null, jsClickKeys: [], jsBooted: false, jsBooting: false });

  // ----- 1-Click Reader Mode -----

  async function extractReaderHtml(src, title) {
    if (W.e.browser_web_reader_mode_json) return W.callJson("browser_web_reader_mode_json", []);
    const mw = await loadMediaWasm().catch(() => null);
    if (!mw?.e?.browser_media_reader_mode_json) return null;
    return mw.withStrings([capBytes(TE.encode(src), 2 * 1024 * 1024), capBytes(TE.encode(title || "Reader"), 1024)],
      (hs, ts) => mw.callJson("browser_media_reader_mode_json", [...hs, ...ts, BigInt(S.cssW), BigInt(prefersDark() ? 1 : 0)]));
  }

  async function toggleReaderMode() {
    S.focusIdx = -1; focusedNonTextCtl = null; closeField(false);
    const d = S.doc;
    if (!d || d.kind !== "html") { showSubPill("Reader Mode is available on HTML pages", 1600); return; }
    if (d.readerOn && d.readerOrig) {
      const orig = d.readerOrig;
      Object.assign(d, { readerOn: false, readerOrig: null, loadGen: (d.loadGen || 0) + 1, src: orig.src, title: orig.title, themed: orig.themed, url: orig.url, base: orig.base });
      btnReader?.setAttribute("aria-pressed", "false");
      resetJsDocState(d);
      renderDoc();
      scrollTo(orig.scrollY || 0);
      startSubresources();
      showSubPill("Original page restored", 1400);
      return;
    }
    // Generation-gated Safe Reader Mode barrier: capture navSeq & loadGen before awaiting lazy Media.
    const startNavSeq = S.navSeq, startGen = d.loadGen || 0;
    const r = await extractReaderHtml(d.src, d.title);
    if (S.navSeq !== startNavSeq || S.doc !== d || (d.loadGen || 0) !== startGen) return;
    if (!r?.ok || !r.html) { showSubPill("Reader Mode unavailable on this page", 1800); return; }
    d.loadGen = startGen + 1;
    abortSubresources();
    resetJsDocState(d);
    try { jsWasm?.e?.browser_js_realm_reset_v15?.(); W.e.browser_web_clear_subresources?.(); } catch {}
    d.readerOrig = { src: d.src, title: d.title, themed: d.themed, url: d.url, base: d.base, scrollY: S.scrollY };
    Object.assign(d, { readerOn: true, src: r.html, title: r.title ? `${r.title} (Reader)` : d.title, themed: true, base: "about:reader" });
    btnReader?.setAttribute("aria-pressed", "true");
    S.scrollY = scroller.scrollTop = 0;
    renderDoc();
    const words = r.word_count ?? r.words ?? 0, secs = r.est_read_sec ?? r.read_sec ?? 0;
    showSubPill(`Reader Mode: ${words} words (${r.est_read_min ?? (secs > 0 ? Math.max(1, Math.ceil(secs / 60)) : 0)} min read)`, 2000);
  }

  // ----- Persistent Bookmarks & History (Pure-Alien library engine + Crash-Atomic AlienFS OPFS/IDB A/B) -----

  const applyLibraryWasm = (mw, stObj, incObj, delObj, maxBlob = 0) => applyLibraryWithFallback(mw, stObj, incObj, delObj, maxBlob);

  let alienFsPersistPromise = null, alienFsQueue = Promise.resolve(), alienFsHydrated = false, readerAiModPromise = null;
  const ensureAlienFsPersist = () => (alienFsPersistPromise ||= Promise.all([
    import(`./browser_persist_alienfs.mjs?v=${ASSET_VER}`),
    loadShellWasm(),
  ]).then(([m, mw]) => m.createAlienFsPersist("alien_browser_state", mw)).catch(() => null));

  async function runReaderAiSummarize() {
    const d = S.doc;
    if (!d?.src) { showSubPill("Open a page first to summarize", 1600); return; }
    try {
      const [ai, mw] = await Promise.all([readerAiModPromise ||= import(`./browser_reader_ai.mjs?v=${ASSET_VER}`), loadShellWasm()]);
      const res = ai.summarizeReaderText(d.src, { maxBullets: 3, title: d.title || "", wasm: mw });
      showSubPill(`AI Summary (${res.wasmTier}/${res.sentences} sents): ${(res.bullets?.[0] || "No summary sentences found").slice(0, 120)}`, 5000);
      $("btn-reader-ai")?.setAttribute("aria-pressed", "true");
    } catch (err) { showSubPill(`Reader AI error: ${err?.message || err}`, 2200); }
  }
  $("btn-reader-ai")?.addEventListener("click", () => { void runReaderAiSummarize(); });

  const parseJsonPayload = (u8) => { try { return u8 ? JSON.parse(TD.decode(u8)) : null; } catch { return null; } };

  async function hydrateAlienFsUnlocked() {
    if (alienFsHydrated) return;
    let hasV14 = false, legacyWalB64 = null;
    try { hasV14 = localStorage.getItem("alien_browser_alienfs_v14") === "1"; legacyWalB64 = localStorage.getItem(WAL_STORAGE_KEY); } catch {}
    if (!hasV14 && !legacyWalB64) { alienFsHydrated = true; return; }
    const be = await ensureAlienFsPersist();
    const mw = mediaWasm || await loadShellWasm().catch(() => null);
    if (!be || !mw) { alienFsHydrated = true; return; }
    try {
      const fr = await be.load();
      if (fr?.payload) {
        const parsed = parseJsonPayload(fr.payload);
        const merged = parsed && Array.isArray(parsed.bookmarks) ? applyLibraryWasm(mw, S.library, parsed, null, 0) : null;
        if (merged?.ok) {
          Object.assign(S.library, { bookmarks: merged.bookmarks, history: merged.history, walBytes: fr.payload.byteLength, walValid: !!be.durable });
        }
      } else if (legacyWalB64) {
        const MW = W?.e?.browser_storage_import_wal ? W : mw;
        const parsed = MW?.e?.browser_storage_import_wal
          ? MW.withStrings([bytesFromBase64(legacyWalB64), WAL_SALT], (w, s) => MW.callJson("browser_storage_import_wal", [...w, ...s]))
          : null;
        const mig = parsed && Array.isArray(parsed.bookmarks) ? applyLibraryWasm(mw, S.library, parsed, null, 262112) : null;
        if (mig?.ok) {
          const migBlob = TE.encode(mig.blob_json);
          const res = await be.update((existingPayload) => {
            if (existingPayload) {
              const ex = parseJsonPayload(existingPayload);
              const exM = ex && Array.isArray(ex.bookmarks) ? applyLibraryWasm(mw, S.library, ex, null, 0) : null;
              if (exM?.ok) { S.library.bookmarks = exM.bookmarks; S.library.history = exM.history; }
              return null;
            }
            S.library.bookmarks = mig.bookmarks;
            S.library.history = mig.history;
            return migBlob;
          });
          if (res) {
            S.library.walBytes = migBlob.byteLength;
            S.library.walValid = !!res.durable;
            if (res.durable) { try { localStorage.setItem("alien_browser_alienfs_v14", "1"); } catch {} }
          }
        }
      }
    } catch { S.library.walValid = false; }
    finally { alienFsHydrated = true; try { updateStarButton(); } catch {} }
  }

  const hydrateAlienFsLibrary = () => (alienFsQueue = alienFsQueue.then(hydrateAlienFsUnlocked, hydrateAlienFsUnlocked));
  const hasNativeWalExports = () => Boolean(W?.e?.browser_storage_import_wal && W?.e?.browser_storage_export_wal);
  const hasPersistedLibraryFlag = () => {
    try { return localStorage.getItem("alien_browser_alienfs_v14") === "1" || !!localStorage.getItem(WAL_STORAGE_KEY); }
    catch { return false; }
  };
  const isBuiltinHistoryUrl = (u) => !u || u === "about:home" || u === HOME_URL || u.startsWith("aml://") || u.startsWith("about:");

  function loadLibraryFromWal() {
    S.library = { bookmarks: [], history: [], walBytes: 0, walValid: true };
    if (hasNativeWalExports()) {
      let rawB64 = null;
      try { rawB64 = localStorage.getItem(WAL_STORAGE_KEY); } catch { return; }
      if (!rawB64) { alienFsHydrated = true; return; }
      try {
        const bytes = bytesFromBase64(rawB64);
        const parsed = W.withStrings([bytes, WAL_SALT], (w, s) => W.callJson("browser_storage_import_wal", [...w, ...s]));
        if (parsed && Array.isArray(parsed.bookmarks) && Array.isArray(parsed.history)) {
          const clean = applyLibraryWasm(mediaWasm, null, parsed, null, 0);
          if (clean?.ok) S.library = { bookmarks: clean.bookmarks, history: clean.history, walBytes: bytes.length, walValid: true };
          else S.library.walValid = false;
        } else S.library.walValid = false;
      } catch { S.library.walValid = false; }
      alienFsHydrated = true;
      return;
    }
    if (hasPersistedLibraryFlag()) void hydrateAlienFsLibrary();
    else alienFsHydrated = true;
  }

  function bytesToBase64(u8) {
    let bin = "";
    for (let i = 0; i < u8.length; i += 0x8000) bin += String.fromCharCode(...u8.subarray(i, i + 0x8000));
    return btoa(bin);
  }

  function saveLibraryToWal(bmDelta = null) {
    const isBmMutation = Boolean(bmDelta && (bmDelta.toggle || bmDelta.remove));
    const histAdd = bmDelta?.histAdd;
    const hasExt = (histAdd && !isBuiltinHistoryUrl(histAdd[0])) || S.library.history.some((h) => Array.isArray(h) && !isBuiltinHistoryUrl(h[0]));
    // Cold built-in fast path: keep 0 lazy media/persist/WAL fetches on aml://home & aml://html-js-demo in ALL profiles.
    if (!isBmMutation && !S.library.bookmarks.length && !hasExt && !hasPersistedLibraryFlag()) {
      if (histAdd && histAdd[0]) {
        const u = String(histAdd[0]), t = trimUtf8(histAdd[1] || u, 4000);
        if (TE.encode(u).length <= 4000) S.library.history = [...S.library.history.filter((x) => x[0] !== u), [u, t]].slice(-256);
      }
      return Promise.resolve("saved");
    }
    const p = alienFsQueue.then(async () => {
      if (hasNativeWalExports()) {
        const writeNativeWal = () => {
          let action = "saved";
          try {
            const curB64 = localStorage.getItem(WAL_STORAGE_KEY);
            const disk = curB64 ? W.withStrings([bytesFromBase64(curB64), WAL_SALT], (w, s) => W.callJson("browser_storage_import_wal", [...w, ...s])) : null;
            const res = applyLibraryWasm(mediaWasm, disk && Array.isArray(disk.bookmarks) ? disk : S.library, null, bmDelta, 0);
            if (!res?.ok) return false;
            action = res.action;
            if (action === "full") { showSubPill("Bookmark limit (256) reached", 1800); return false; }
            if (action === "too_long") { showSubPill("URL too long for ADML v1 WAL (>4000 B)", 1800); return false; }
            const wal = W.withStrings([res.blob_json, WAL_SALT], (j, s) => W.callRawBytes("browser_storage_export_wal", [...j, ...s], W.json, 16384, 2 * 1024 * 1024));
            if (wal?.length) {
              localStorage.setItem(WAL_STORAGE_KEY, bytesToBase64(wal));
              Object.assign(S.library, { bookmarks: res.bookmarks, history: res.history, walBytes: wal.length, walValid: true });
            }
          } catch { S.library.walValid = false; }
          return action;
        };
        return (typeof navigator !== "undefined" && navigator.locks?.request)
          ? navigator.locks.request("alien_browser_adml_wal_v1", writeNativeWal).catch(() => "saved")
          : writeNativeWal();
      }
      if (!alienFsHydrated) await hydrateAlienFsUnlocked();
      const mw = mediaWasm || await loadShellWasm().catch(() => null);
      if (!mw) { S.library.walValid = false; return false; }
      const be = await ensureAlienFsPersist();
      if (!be) { S.library.walValid = false; return false; }
      let committedBytes = 0, action = "saved";
      const res = await be.update((latestPayload) => {
        const disk = parseJsonPayload(latestPayload);
        const applied = applyLibraryWasm(mw, disk && Array.isArray(disk.bookmarks) ? disk : S.library, null, bmDelta, 262112);
        if (!applied?.ok) throw new RangeError(applied?.error || "ERR_QUOTA: 256 KiB ceiling exceeded");
        action = applied.action;
        if (action === "full" || action === "too_long") return null;
        S.library.bookmarks = applied.bookmarks;
        S.library.history = applied.history;
        committedBytes = applied.blob_bytes;
        return TE.encode(applied.blob_json);
      });
      if (action === "full") { showSubPill("Bookmark limit (256) reached", 1800); return false; }
      if (action === "too_long") { showSubPill("URL too long for ADML v1 WAL (>4000 B)", 1800); return false; }
      S.library.walBytes = committedBytes;
      S.library.walValid = !!res?.durable;
      if (res?.durable) { try { localStorage.setItem("alien_browser_alienfs_v14", "1"); } catch {} }
      else showSubPill("Storage unavailable: library is session-only", 2200);
      try { updateStarButton(); } catch {}
      return action;
    }).catch(() => { S.library.walValid = false; return false; });
    alienFsQueue = p.then(() => {}, () => {});
    return p;
  }

  const isBookmarked = (url) => !!url && S.library.bookmarks.some((b) => b[0] === url);

  function updateStarButton() {
    if (!btnStar) return;
    const on = !!(S.doc && isBookmarked(S.doc.url));
    btnStar.setAttribute("aria-pressed", String(on));
    btnStar.title = on ? "Remove bookmark (ADML v1 WAL)" : "Bookmark this page (ADML v1 WAL)";
  }

  async function toggleBookmark() {
    if (!S.doc?.url) return;
    const res = await saveLibraryToWal({ toggle: [S.doc.url, tabTitle(S.doc)] });
    if (res === "added") showSubPill("Bookmarked (ADML v1 WAL)", 1400);
    else if (res === "removed") showSubPill("Bookmark removed", 1400);
    updateStarButton();
    renderLibraryDrawer();
  }

  function recordHistory(url, title) {
    if (!url) return;
    saveLibraryToWal({ histAdd: [url, title || url] }).then(() => {
      if (drawerLibrary && !drawerLibrary.hidden) renderLibraryDrawer();
    }).catch(() => {});
  }

  function renderLibraryDrawer() {
    if (!libBookmarks || !libHistory) return;
    if (libWalPill) {
      libWalPill.textContent = S.library.walValid ? `ADML v1 WAL (${S.library.walBytes} B)` : "ADML WAL reset";
      libWalPill.className = S.library.walValid ? "pill ok" : "pill err";
    }
    const fillList = (container, items, allowDelete, emptyMsg) => {
      container.textContent = "";
      if (!items.length) { container.append(mk("div", "lib-empty", emptyMsg)); return; }
      for (let i = items.length - 1; i >= 0; i--) {
        const [u, t] = items[i];
        const row = mk("div", "lib-item", null, { role: "listitem" },
          mk("button", "lib-link", null, { type: "button", title: u, on: { click: () => navigate(u) } },
            mk("span", "lib-title", t || u), mk("span", "lib-url", u)));
        if (allowDelete) {
          row.append(mk("button", "lib-del", "\u00d7", {
            type: "button", title: "Remove bookmark", "aria-label": "Remove bookmark",
            on: { click: async () => { if (isBookmarked(u)) { await saveLibraryToWal({ remove: u }); updateStarButton(); renderLibraryDrawer(); } } },
          }));
        }
        container.append(row);
      }
    };
    fillList(libBookmarks, S.library.bookmarks, true, "No bookmarks yet. Click the star icon to save a page.");
    fillList(libHistory, S.library.history, false, "No browsing history yet.");
  }

  btnReader?.addEventListener("click", toggleReaderMode);
  btnStar?.addEventListener("click", toggleBookmark);
  if (btnLibrary && drawerLibrary) {
    btnLibrary.addEventListener("click", () => {
      if (toggleDrawer(drawerLibrary, btnLibrary, [[drawerMarkup, btnMarkup], [drawerDev, btnDev]])) renderLibraryDrawer();
    });
  }

  async function rethemeCurrentDoc() {
    const d = S.doc;
    if (!d || d.live) return;
    const keepY = S.scrollY;
    if (d.readerOn && d.readerOrig) {
      const startNavSeq = S.navSeq, startGen = d.loadGen || 0;
      const r = await extractReaderHtml(d.readerOrig.src, d.readerOrig.title);
      if (S.navSeq === startNavSeq && S.doc === d && (d.loadGen || 0) === startGen && d.readerOn && r?.ok && r.html) {
        d.src = r.html; S.scrollY = keepY; renderDoc();
      }
      return;
    }
    if (d.kind === "pdf") { S.scrollY = keepY; renderDoc(); return; }
    if (d.errMeta) {
      d.src = errorPageWithWasm(mediaWasm, d.errMeta.url, d.errMeta.heading, d.errMeta.detail, d.errMeta.code);
      S.scrollY = keepY; renderDoc();
      return;
    }
    if (d.url === "about:audio") {
      const mw = await loadShellWasm().catch(() => null);
      const src = mw?.callText("browser_media_builtin_page", [0, prefersDark() ? 1 : 0], 4096, 65536);
      if (src && S.doc === d) { d.src = src; S.scrollY = keepY; renderDoc(); }
      return;
    }
    if (d.url?.startsWith("aml://")) {
      const page = builtinPage(d.url);
      if (page?.lazyKind !== undefined) {
        const mw = await loadShellWasm().catch(() => null);
        const src = mw?.callText("browser_media_builtin_page", [page.lazyKind, prefersDark() ? 1 : 0], 4096, 65536);
        if (src && S.doc === d) { d.kind = page.kind; d.src = src; S.scrollY = keepY; renderDoc(); }
      } else if (page) { d.kind = page.kind; d.src = page.src; S.scrollY = keepY; renderDoc(); }
    }
  }

  btnHomeBrand?.addEventListener("click", () => navigate(HOME_URL));
  if (btnTheme) {
    const syncThemeBtn = () => btnTheme.setAttribute("aria-pressed", String(prefersDark()));
    syncThemeBtn();
    btnTheme.addEventListener("click", () => {
      document.documentElement.dataset.theme = prefersDark() ? "light" : "dark";
      syncThemeBtn();
      void rethemeCurrentDoc();
    });
  }
  btnMarkup.addEventListener("click", () => {
    if (toggleDrawer(drawerMarkup, btnMarkup, [[drawerDev, btnDev], [drawerLibrary, btnLibrary]])) { syncMarkup(true); markup.focus({ preventScroll: true }); }
  });
  const onOpenDev = () => { if (toggleDrawer(drawerDev, btnDev, [[drawerMarkup, btnMarkup], [drawerLibrary, btnLibrary]])) void updateDevtools(); };
  btnDev.addEventListener("click", onOpenDev);
  shieldBadge?.addEventListener("click", onOpenDev);

  // ----- Pure-Alien WAV/FLAC planar f32le audio player (zero browser codec parsing) -----

  const fmtDur = (ms) => { const s = Math.max(0, Math.round((ms || 0) / 1000)); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`; };

  function stopAudio() {
    if (S.audio.src) {
      try { S.audio.src.onended = null; S.audio.src.stop(); S.audio.src.disconnect(); } catch {}
      S.audio.src = null;
    }
    S.audio.playing = false;
    if (audioPlay) audioPlay.textContent = "\u25b6";
  }

  function closeAudio() {
    S.audioGen++;
    stopAudio();
    if (S.audio.ctx) { try { S.audio.ctx.close(); } catch {} S.audio.ctx = null; }
    for (const w of [W, mediaWasm]) {
      if (w?.pcm?.ptr) { w.e.alien_wasm_free(w.pcm.ptr, w.pcm.cap); w.pcm = { ptr: 0, cap: 0 }; }
    }
    S.audio.buf = S.audio.info = null;
    if (audioPill) audioPill.hidden = true;
  }

  async function decodeAndLoadWav(wavBytes, label) {
    if (!wavBytes?.length || wavBytes.length > MAX_WAV_BYTES) return false;
    const doc = S.doc, gen = S.audioGen;
    const host = await loadShellWasm().catch(() => null);
    if (S.doc !== doc || S.audioGen !== gen) return false;
    if (!host?.e?.browser_media_decode_audio_json || !host.e.browser_media_decode_audio_f32_planar) {
      showSubPill("Could not load alien_browser_media.wasm", 1800);
      return false;
    }
    const info = host.withStrings([wavBytes], (b) => host.callJson("browser_media_decode_audio_json", b));
    if (!info?.ok || !info.frames || !info.rate || !info.channels) {
      showSubPill(info?.error || "WAV/FLAC decode rejected", 1800);
      return false;
    }
    const ch = info.channels, needBytes = info.frames * ch * 4;
    const f32Bytes = host.withStrings([wavBytes], (b) =>
      host.callRawBytes("browser_media_decode_audio_f32_planar", b, host.pcm, needBytes, 32 * 1024 * 1024));
    if (!f32Bytes || f32Bytes.length < 4 * ch || S.doc !== doc || S.audioGen !== gen) {
      if (S.doc === doc && S.audioGen === gen) showSubPill("WAV PCM decode failed", 1800);
      return false;
    }
    stopAudio();
    const frames = Math.floor(f32Bytes.length / (4 * ch));
    const all = new Float32Array(f32Bytes.buffer, f32Bytes.byteOffset, frames * ch);
    const channels = Array.from({ length: ch }, (_, c) => all.subarray(c * frames, (c + 1) * frames));
    Object.assign(S.audio, { info, buf: { rate: info.rate, channels, frames }, label: label || "WAV Audio" });
    if (audioTitle) audioTitle.textContent = S.audio.label;
    if (audioTime) audioTime.textContent = fmtDur(info.duration_ms);
    if (audioSpec) audioSpec.textContent = `${info.rate} Hz \u00b7 ${ch}ch \u00b7 ${info.peak_dbfs} dBFS`;
    if (audioPlay) audioPlay.textContent = "\u25b6";
    if (audioPill) audioPill.hidden = false;
    return true;
  }

  async function toggleAudioPlay(ev) {
    if (ev?.isTrusted === false) return;
    const a = S.audio;
    if (!a.buf) return;
    if (a.playing) { stopAudio(); return; }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) { showSubPill("WebAudio unavailable", 1600); return; }
    const navAtStart = S.navSeq, genAtStart = ++S.audioGen;
    stopAudio();
    if (!a.ctx) a.ctx = new AC();
    if (a.ctx.state === "suspended") { try { await a.ctx.resume(); } catch { return; } }
    if (S.navSeq !== navAtStart || S.audioGen !== genAtStart || !S.audio.buf || !a.ctx) return;
    stopAudio();
    const abuf = a.ctx.createBuffer(a.buf.channels.length, a.buf.frames, a.buf.rate);
    a.buf.channels.forEach((chBuf, c) => abuf.copyToChannel(chBuf, c));
    const src = a.ctx.createBufferSource();
    src.buffer = abuf;
    src.connect(a.ctx.destination);
    src.onended = () => { if (S.audio.src === src) stopAudio(); };
    a.src = src; a.playing = true;
    if (audioPlay) audioPlay.textContent = "\u23f8";
    src.start(0);
  }

  audioPlay?.addEventListener("click", toggleAudioPlay);
  audioClose?.addEventListener("click", closeAudio);

  // ----- tabs -----

  const makeTab = () => ({ id: ++tabSeq, doc: null, back: [], fwd: [], title: "New Tab" });
  const tabTitle = (d) => (!d ? "New Tab" : d.title || String(d.url || "").replace(/^https?:\/\//, "") || "New Tab");

  function saveActiveTab() {
    if (!active) return;
    const snap = snapshot();
    if (snap) active.doc = snap;
    active.back = S.back; active.fwd = S.fwd; active.title = tabTitle(snap || active.doc);
  }

  function renderTabs() {
    tabsEl.textContent = "";
    for (const t of tabs) {
      const on = t === active, d = on ? S.doc : t.doc;
      tabsEl.append(mk("div", on ? "tab active" : "tab", null, {
        role: "tab", "aria-selected": String(on), "data-id": String(t.id), title: G.stripChromeBidi(d ? d.url : "New Tab"),
      },
        mk("span", "tab-title", G.stripChromeBidi(on ? tabTitle(S.doc) : t.title)),
        mk("button", "tab-close", "\u00d7", { type: "button", title: "Close tab", "aria-label": "Close tab" })));
    }
    btnNewTab.disabled = tabs.length >= MAX_TABS;
    tabsEl.querySelector(".tab.active")?.scrollIntoView?.({ block: "nearest", inline: "nearest" });
  }

  function updateTabLabel() {
    if (!active) return;
    const el = tabsEl.querySelector(".tab.active .tab-title");
    const t = G.stripChromeBidi(tabTitle(S.doc));
    if (el && el.textContent !== t) el.textContent = t;
    if (el && S.doc) {
      const safeUrl = G.stripChromeBidi(S.doc.url);
      if (el.parentElement.title !== safeUrl) el.parentElement.title = safeUrl;
    }
  }

  function leaveTab() { cancelNav(); closeField(true); abortSubresources(); closeAudio(); saveActiveTab(); }

  function enterTab(t, url) {
    active = t; S.back = t.back; S.fwd = t.fwd;
    updateNavButtons(); renderTabs();
    if (url === undefined && t.doc && !t.doc.streaming) show(t.doc, t.doc.scrollY || 0, t.doc.stateN || 0);
    else { S.doc = null; S.hasFrame = false; navigate(url || (t.doc ? t.doc.url : HOME_URL), { push: false }); }
  }

  function newTab(url = HOME_URL) {
    if (tabs.length >= MAX_TABS) return;
    if (active) leaveTab();
    const t = makeTab();
    tabs.push(t);
    enterTab(t, url);
  }

  function switchTab(t) { if (t && t !== active) { leaveTab(); enterTab(t); } }

  function closeTab(t) {
    const i = tabs.indexOf(t);
    if (i < 0) return;
    if (t !== active) { tabs.splice(i, 1); renderTabs(); return; }
    cancelNav(); closeField(false); abortSubresources(); closeAudio();
    tabs.splice(i, 1); active = null;
    if (!tabs.length) newTab(HOME_URL);
    else enterTab(tabs[Math.min(i, tabs.length - 1)]);
  }

  tabsEl.addEventListener("click", (ev) => {
    const el = ev.target.closest(".tab");
    if (!el) return;
    const t = tabs.find((x) => String(x.id) === el.dataset.id);
    if (ev.target.closest(".tab-close")) closeTab(t); else switchTab(t);
  });
  tabsEl.addEventListener("auxclick", (ev) => {
    const el = ev.target.closest(".tab");
    if (ev.button === 1 && el) { ev.preventDefault(); closeTab(tabs.find((x) => String(x.id) === el.dataset.id)); }
  });
  btnNewTab.addEventListener("click", () => newTab());

  // ----- async external CSS + images (never blocks first paint) -----

  function showSubPill(text, hideMs = 0) {
    clearTimeout(showSubPill.t);
    if (!text) { subPill.classList.remove("show"); return; }
    subPill.textContent = text;
    subPill.classList.add("show");
    if (hideMs) showSubPill.t = setTimeout(() => subPill.classList.remove("show"), hideMs);
  }

  function subProgress(st) {
    return [st.cssTotal && `${st.cssOk}/${st.cssTotal} css`, st.imgTotal && `${st.imgOk}/${st.imgTotal} imgs`].filter(Boolean).join(" \u00b7 ");
  }

  function abortSubresources() { S.sub?.ctl.abort(); S.sub = null; clearTimeout(S.subTimer); S.subTimer = 0; showSubPill(""); }

  async function fetchSubBytes(url, signal, maxBytes) {
    const proxyUrl = planFetchWithWasm(mediaWasm, url).rawProxyUrl || RAW_PROXY_FALLBACK(url);
    const tries = [{ url, ms: SUB_DIRECT_MS, opts: { mode: "cors" } }, { url: proxyUrl, ms: SUB_PROXY_MS, opts: {} }];
    let last = null;
    for (const t of tries) {
      if (signal.aborted) throw new DOMException("aborted", "AbortError");
      const c = childSignal(signal, t.ms);
      try {
        const resp = await fetch(t.url, { ...t.opts, signal: c.signal, redirect: "follow", credentials: "omit" });
        if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
        if ((parseInt(resp.headers.get("content-length") || "0", 10) || 0) > maxBytes) throw new Error("too large");
        return { bytes: await readBoundedBytes(resp, maxBytes), type: (resp.headers.get("content-type") || "").toLowerCase() };
      } catch (err) { if (signal.aborted) throw err; last = err; }
      finally { c.done(); }
    }
    throw last || new Error("fetch failed");
  }

  async function transcodeToPng(bytes, type, maxPx) {
    if (typeof createImageBitmap !== "function") return null;
    const bmp = await createImageBitmap(new Blob([bytes], { type: type || "application/octet-stream" }));
    try {
      const k = Math.min(1, SUB_IMG_MAX_SIDE / Math.max(bmp.width, bmp.height), Math.sqrt(maxPx / Math.max(1, bmp.width * bmp.height)));
      const w = Math.max(1, Math.round(bmp.width * k)), h = Math.max(1, Math.round(bmp.height * k));
      let blob;
      if (typeof OffscreenCanvas === "function") {
        const oc = new OffscreenCanvas(w, h);
        oc.getContext("2d").drawImage(bmp, 0, 0, w, h);
        blob = await oc.convertToBlob({ type: "image/png" });
      } else {
        const cv = document.createElement("canvas");
        cv.width = w; cv.height = h;
        cv.getContext("2d").drawImage(bmp, 0, 0, w, h);
        blob = await new Promise((res) => cv.toBlob(res, "image/png"));
      }
      return blob ? new Uint8Array(await blob.arrayBuffer()) : null;
    } finally { bmp.close?.(); }
  }

  const addImage = (url, bytes) => W.withStrings([url, bytes], (u, b) => Number(W.e.browser_web_add_image(u[0].v, u[1], b[0].v, b[1])));
  const putImageRgba = (url, w, h, rgbaBytes) => H.putImageRgbaOnWasm(W, url, w, h, rgbaBytes);
  const decodeImageViaMedia = async (bytes, isDataUri) => {
    const iw = await loadImgdecWasm();
    return iw ? H.decodeImageViaImgdecWasm(iw, bytes, isDataUri) : null;
  };

  function flushCss(st) {
    let added = false;
    while (st.cssNext < st.cssRes.length && st.cssRes[st.cssNext] !== undefined) {
      const res = st.cssRes[st.cssNext++];
      if (!res || !st.live()) continue;
      const rc = W.withStrings([res.url, capBytes(TE.encode(res.text), SUB_CSS_BYTES)], (u, c) => Number(W.e.browser_web_add_css(u[0].v, u[1], c[0].v, c[1])));
      if (rc === 0) { st.cssOk++; added = true; }
    }
    return added;
  }

  async function loadCss(st, url, idx) {
    let res = null;
    try { res = { url, text: TD.decode((await fetchSubBytes(url, st.ctl.signal, SUB_CSS_BYTES)).bytes) }; } catch {}
    if (!st.live()) return;
    st.cssRes[idx] = res;
    if (flushCss(st)) scheduleSubPaint(st);
    showSubPill(subProgress(st));
  }

  async function loadImg(st, url) {
    try {
      const { bytes, type } = await fetchSubBytes(url, st.ctl.signal, SUB_IMG_BYTES);
      if (!st.live()) return;
      const head = TD.decode(bytes.subarray(0, 4096)).replace(/^\uFEFF/, "").replace(/^(?:\s|<!--[\s\S]*?-->)*/, "");
      const isSvg = /svg/i.test(type || "") || /^(?:<\?xml|<svg)\b/i.test(head);
      let rc = -1;
      if (wasmProfile === "full") {
        rc = addImage(url, bytes);
        if (rc !== 0 && !isSvg) {
          const png = await transcodeToPng(bytes, type, imagePxBudget(st.imgTotal)).catch(() => null);
          if (png && st.live()) rc = addImage(url, png);
        }
      } else {
        const dec = await decodeImageViaMedia(bytes, false).catch(() => null);
        if (dec && st.live()) rc = putImageRgba(url, dec.w, dec.h, dec.rgba);
      }
      if (rc === 0) { st.imgOk++; scheduleSubPaint(st); }
    } catch {}
    if (st.live()) showSubPill(subProgress(st));
  }

  async function loadInlineMediaItem(st, item, expectedDomRev = 0) {
    try {
      if (!item || typeof item.key !== "string" || !item.key || typeof item.payload !== "string" || !item.payload) return;
      const dec = await decodeImageViaMedia(TE.encode(item.payload), H.isInlineMediaDataUri(item)).catch(() => null);
      if (!dec || !st.live()) return;
      if (expectedDomRev > 0 && W.e.browser_web_dom_tree_rev && Number(W.e.browser_web_dom_tree_rev()) !== expectedDomRev) return;
      if (putImageRgba(item.key, dec.w, dec.h, dec.rgba) === 0) { st.imgOk++; scheduleSubPaint(st); }
    } catch {}
  }

  function startSubresources() {
    abortSubresources();
    const d = S.doc;
    if (!d || d.kind !== "html" || d.streaming || d.via === "error" || d.via === "blocked") return;
    const list = /^https?:/i.test(d.base || d.url) && W.e.browser_web_subresources_json ? W.callJson("browser_web_subresources_json", []) : null;
    const css = (list?.stylesheets || []).slice(0, SUB_MAX_CSS);
    const imgs = (list?.images || []).slice(0, SUB_MAX_IMGS);
    const audios = (list?.audios || []).slice(0, 1);
    const hasInline = wasmProfile !== "full" && W.e.browser_web_has_inline_media ? Number(W.e.browser_web_has_inline_media()) === 1 : Boolean(list?.has_inline_media);
    if (!css.length && !imgs.length && !audios.length && !hasInline) return;
    const ctl = new AbortController(), inst = W, domRev = W.e.browser_web_dom_tree_rev ? Number(W.e.browser_web_dom_tree_rev()) : 0;
    const st = {
      ctl, cssTotal: css.length, cssOk: 0, imgTotal: imgs.length + (hasInline ? 1 : 0), imgOk: 0,
      cssNext: 0, cssRes: new Array(css.length),
      live: () => S.sub === st && !ctl.signal.aborted && S.doc === d && W === inst,
    };
    S.sub = st;
    showSubPill(subProgress(st));
    const jobs = [
      ...css.map((u, i) => () => loadCss(st, u, i)),
      ...imgs.map((u) => () => loadImg(st, u)),
      ...(hasInline ? [async () => {
        const iw = await loadImgdecWasm();
        if (!iw || !st.live() || (W.e.browser_web_dom_tree_rev && Number(W.e.browser_web_dom_tree_rev()) !== domRev)) return;
        const items = H.extractInlineMediaViaImgdecWasm(iw, d.src || "", 24);
        st.imgTotal = imgs.length + items.length;
        for (const it of items) {
          if (!st.live() || (W.e.browser_web_dom_tree_rev && Number(W.e.browser_web_dom_tree_rev()) !== domRev)) break;
          await loadInlineMediaItem(st, it, domRev);
        }
      }] : []),
      ...audios.map((u) => async () => {
        try {
          const { bytes } = await fetchSubBytes(u, st.ctl.signal, MAX_WAV_BYTES);
          if (st.live()) decodeAndLoadWav(bytes, u.split("/").pop() || "WAV Audio").catch(() => {});
        } catch {}
      }),
    ];
    runPool(jobs, SUB_CONCURRENCY, ctl.signal).then(() => {
      if (!st.live()) return;
      if (S.subTimer) { clearTimeout(S.subTimer); S.subTimer = 0; subRepaint(); }
      showSubPill(subProgress(st), 1600);
    });
  }

  function scheduleSubPaint(st) {
    if (!S.subTimer) S.subTimer = setTimeout(() => { S.subTimer = 0; if (st.live()) subRepaint(); }, SUB_PAINT_MS);
  }

  function subRepaint() {
    if (S.doc?.kind !== "html") return;
    repaint();
    const meta = W.callJson("browser_web_meta_json", []);
    if (meta?.ok && S.doc) {
      S.contentH = Math.max(S.cssH, meta.content_h | 0);
      S.doc.meta = meta;
      if (meta.title) S.doc.title = meta.title;
      syncScrollHeight();
    }
    if (S.find.open && S.find.q) runFind(false);
  }

  // ----- form inputs -----

  function setInput(ctl, value, submit) {
    const r = W.withStrings([ctl, value], (c, v) => W.callJson("browser_web_set_input_json", [...c, ...v, submit ? 1 : 0]));
    if (isUnknownControlReply(r)) {
      if (S.field?.ctl === ctl) closeField(false);
      if (S.formVals && Object.prototype.hasOwnProperty.call(S.formVals, ctl)) delete S.formVals[ctl];
    }
    return r;
  }

  function restoreFormVals() {
    const d = S.doc, raw = S.formVals || {};
    if (d?.kind !== "html" || !Object.keys(raw).length || !W.e.browser_web_set_input_json) return;
    if (d.formValsSrc !== undefined && d.formValsSrc !== d.src) { S.formVals = {}; return; }
    const gen = typeof d.meta?.parse_gen === "number" ? d.meta.parse_gen : null;
    S.formVals = gen !== null ? rekeyFormValsForGen(raw, gen) : raw;
    const ent = Object.entries(S.formVals);
    if (!ent.length) return;
    for (const [ctl, v] of ent) setInput(ctl, v, false);
    repaint();
  }

  function submitForm(ctl, value, isPwdSubmit = false) {
    const r = setInput(ctl, value, true);
    if (r?.ok && r.action === "navigate" && r.url) {
      if (isPwdSubmit && S.doc && !G.v17SameOriginHttpsBarrier(S.doc.url, r.url, true)) {
        showSubPill("Blocked insecure or cross-origin credential submit", 1800);
        return false;
      }
      closeField(false);
      navigate(r.url);
      return true;
    }
    showSubPill(r?.error || "Form submission blocked", 1800);
    return false;
  }

  function syncFocusIdx(ctlId) {
    if (!ctlId || !W?.e?.browser_web_focus_next_json) return;
    let idx = -1;
    for (let step = 0; step < 64; step++) {
      const nxt = W.callJson("browser_web_focus_next_json", [idx, 1]);
      if (!nxt?.ok || nxt.action !== "focus") break;
      const ni = nxt.index | 0;
      if (nxt.ctl === ctlId) { S.focusIdx = ni; return; }
      if ((ni <= idx && step > 0) || ((nxt.count | 0) > 0 && step + 1 >= (nxt.count | 0))) break;
      idx = ni;
    }
  }

  function handleControlClick(r) {
    const info = r.info || {};
    if (!info.ctl) return false;
    syncFocusIdx(info.ctl);
    if (TEXT_CTL_KINDS.has(r.kind)) { openField(info, r.kind); return true; }
    if (info.action === "details_toggle" || r.action === "details_toggle" || info.action === "select_cycle" || r.action === "select_cycle") {
      if (r.changed) { S.formVals[info.ctl] = info.value || ""; return false; }
      const next = (info.action === "details_toggle" || r.action === "details_toggle") ? (info.value === "open" ? "closed" : "open") : (info.value || "");
      S.formVals[info.ctl] = next;
      setInput(info.ctl, next, false);
      repaint();
      return true;
    }
    if (r.kind === "checkbox") {
      const v = /^(?:1|on|true)$/i.test(info.value || "") ? "" : "1";
      S.formVals[info.ctl] = v; setInput(info.ctl, v, false); repaint(); return true;
    }
    if (r.kind === "submit") { closeField(true); submitForm(info.ctl, ""); return true; }
    return false;
  }

  function openField(info, kind) {
    closeField(true);
    const el = kind === "textarea" ? fieldArea : fieldInput;
    (kind === "textarea" ? fieldInput : fieldArea).hidden = true;
    if (el === fieldInput) fieldInput.type = kind === "password" ? "password" : "text";
    el.hidden = false;
    el.value = kind === "password" ? "" : (info.value || "");
    el.placeholder = info.placeholder || "";
    S.pwdShadow = kind === "password" ? { value: "", ctl: info.ctl, action: info.form_action || "", docUrl: S.doc?.url || "" } : null;
    S.field = { ctl: info.ctl, kind, info, el };
    fieldPill.hidden = false;
    positionField();
    el.focus({ preventScroll: true });
    try { el.setSelectionRange(el.value.length, el.value.length); } catch {}
    if (kind !== "password") setInput(info.ctl, el.value, false);
    requestPaint();
  }

  function positionField() {
    const f = S.field;
    if (!f) return;
    const i = f.info, z = S.zoom, vw = Math.round(S.cssW * z), vh = Math.round(S.cssH * z);
    const w = clamp(Math.round((i.w | 0) * z), Math.round(140 * z), Math.max(140, vw - 8));
    const h = Math.max(Math.round((f.kind === "textarea" ? 72 : 36) * z), Math.round((i.h | 0) * z));
    fieldPill.style.left = `${clamp(Math.round((i.x | 0) * z), 4, Math.max(4, vw - w - 4))}px`;
    fieldPill.style.top = `${clamp(Math.round(((i.y | 0) - S.scrollY) * z), 4, Math.max(4, vh - h - 4))}px`;
    fieldPill.style.width = `${w}px`;
    f.el.style.height = `${h}px`;
    f.el.style.fontSize = `${Math.max(12, Math.round(16 * z))}px`;
  }

  function consumePwdShadow(f) {
    const sh = S.pwdShadow, ok = !!(sh && sh.ctl === f.ctl && sh.docUrl === (S.doc?.url || ""));
    S.pwdShadow = null;
    f.el.value = "";
    return { ok, val: ok ? sh.value : "" };
  }

  function closeField(commit) {
    const f = S.field;
    if (!f) return;
    S.field = null;
    clearTimeout(S.fieldTimer);
    let val = f.el.value;
    if (f.kind === "password") {
      const r = consumePwdShadow(f);
      val = r.val;
      if (commit && !r.ok) commit = false;
    } else if (!commit) f.el.value = "";
    fieldPill.hidden = true;
    if (commit) {
      if (f.kind !== "password") S.formVals[f.ctl] = val;
      setInput(f.ctl, val, false);
      requestPaint();
    }
  }

  function onFieldInput(ev) {
    const f = S.field;
    if (!f) return;
    if (f.kind === "password") {
      const sh = S.pwdShadow;
      const ok = !!(sh && sh.ctl === f.ctl && sh.docUrl === (S.doc?.url || "") && ev?.isTrusted === true &&
        (ev.inputType === "insertText" || ev.inputType === "deleteContentBackward" || ev.inputType === "deleteContentForward"));
      if (!ok) { f.el.value = sh ? sh.value : ""; return; }
      sh.value = f.el.value;
    } else S.formVals[f.ctl] = f.el.value;
    clearTimeout(S.fieldTimer);
    S.fieldTimer = setTimeout(() => {
      if (S.field !== f) return;
      setInput(f.ctl, f.kind === "password" ? (S.pwdShadow?.value || "") : f.el.value, false);
      repaint();
    }, INPUT_PAINT_MS);
  }

  function onFieldKey(ev) {
    const f = S.field;
    if (!f) return;
    const submit = ev.key === "Enter" && (f.kind !== "textarea" || ev.ctrlKey || ev.metaKey);
    if (ev.key === "Tab" && !ev.ctrlKey && !ev.metaKey && !ev.altKey) {
      closeField(true);
      if (focusNextControl(ev.shiftKey ? -1 : 1)) ev.preventDefault();
    } else if (submit) {
      ev.preventDefault();
      let val = f.el.value;
      if (f.kind === "password") {
        const r = consumePwdShadow(f);
        if (!r.ok) { closeField(false); return; }
        val = r.val;
      } else S.formVals[f.ctl] = val;
      if (!submitForm(f.ctl, val, f.kind === "password")) repaint();
    } else if (ev.key === "Escape") { ev.preventDefault(); closeField(true); viewport.focus({ preventScroll: true }); }
  }

  for (const el of [fieldInput, fieldArea]) {
    el.addEventListener("input", onFieldInput);
    el.addEventListener("keydown", onFieldKey);
    el.addEventListener("blur", () => setTimeout(() => { if (S.field?.el === el && document.activeElement !== el) closeField(true); }, 0));
  }

  // ----- find in page -----

  function updateFindCount() {
    const f = S.find, n = f.matches.length;
    findCount.textContent = f.amlCount !== undefined ? `${f.amlCount} found` : `${n ? f.idx + 1 : 0} / ${n}${f.truncated ? "+" : ""}`;
    findbar.classList.toggle("nomatch", !!f.q && !n && !f.amlCount);
  }

  function runFind(jump) {
    const f = S.find, q = findInput.value.trim(), d = S.doc;
    Object.assign(f, { q, matches: [], truncated: false, amlCount: undefined });
    if (q && isHtmlOrPdfDoc()) {
      const fn = W.e.browser_web_find_v12_json ? "browser_web_find_v12_json" : "browser_web_find_json";
      const r = W.withStrings([capBytes(TE.encode(q), 128)], (s) => W.callJson(fn, s));
      f.matches = r?.ok && Array.isArray(r.matches) ? r.matches : [];
      f.truncated = !!r?.truncated;
      f.contentRev = typeof r?.content_rev === "number" ? r.content_rev : S.presentedContentRev;
      f.frameId = typeof r?.frame_id === "number" ? r.frame_id : S.presentedFrameId;
    } else if (q && d?.kind === "aml") {
      const TW = W.e.browser_find_in_page_json ? W : mediaWasm;
      const r = TW?.e?.browser_find_in_page_json
        ? TW.withStrings([capBytes(TE.encode(d.src), MAX_AML_BYTES), capBytes(TE.encode(q), 128)], (s, qq) => TW.callJson("browser_find_in_page_json", [...s, ...qq]))
        : null;
      f.amlCount = r?.ok ? r.match_count | 0 : 0;
    }
    if (f.idx >= f.matches.length) f.idx = 0;
    updateFindCount();
    if (jump && f.matches.length) gotoMatch(f.idx);
    else redrawOverlay();
  }

  function gotoMatch(i) {
    const f = S.find;
    if (f.q && f.contentRev !== undefined && S.presentedContentRev !== undefined && f.contentRev !== S.presentedContentRev) { runFind(true); return; }
    const n = f.matches.length;
    if (!n) return;
    f.idx = ((i % n) + n) % n;
    updateFindCount();
    const m = f.matches[f.idx], before = S.scrollY;
    if (m.fixed !== true && (m.y < S.scrollY + 8 || m.y + m.h > S.scrollY + S.cssH - 8)) scrollTo(m.y - Math.floor(S.cssH / 3));
    if (S.scrollY === before) redrawOverlay();
  }

  function openFind() {
    if (!S.find.open) { S.find.open = true; findbar.hidden = false; btnFind.setAttribute("aria-pressed", "true"); }
    findInput.focus({ preventScroll: true });
    findInput.select();
    if (findInput.value.trim()) runFind(true);
  }

  function closeFind() {
    clearTimeout(S.find.timer);
    S.find = { open: false, q: "", matches: [], idx: 0, timer: 0 };
    findbar.hidden = true;
    btnFind.setAttribute("aria-pressed", "false");
    updateFindCount();
    redrawOverlay();
    viewport.focus({ preventScroll: true });
  }

  btnFind.addEventListener("click", () => (S.find.open ? closeFind() : openFind()));
  findbar.addEventListener("submit", (ev) => ev.preventDefault());
  findInput.addEventListener("input", () => { clearTimeout(S.find.timer); S.find.timer = setTimeout(() => { S.find.idx = 0; runFind(true); }, FIND_DEBOUNCE_MS); });
  findInput.addEventListener("keydown", (ev) => {
    if (ev.key === "Enter") { ev.preventDefault(); if (S.find.q !== findInput.value.trim()) runFind(true); else gotoMatch(S.find.idx + (ev.shiftKey ? -1 : 1)); }
    else if (ev.key === "Escape") { ev.preventDefault(); closeFind(); }
  });
  findPrev.addEventListener("click", () => gotoMatch(S.find.idx - 1));
  findNext.addEventListener("click", () => gotoMatch(S.find.idx + 1));
  findClose.addEventListener("click", closeFind);

  // ----- live markup -----

  function syncMarkup(force) {
    if (!S.doc) return;
    if (force || document.activeElement !== markup) {
      markup.value = S.doc.kind === "pdf" ? `<!-- Binary PDF (${S.doc.pdfBytes?.length || 0} bytes) rendered zero-cap in alien_browser.wasm -->` : (S.doc.src || "");
    }
    markupKind.textContent = S.doc.kind === "aml" ? "AML" : S.doc.kind === "pdf" ? "PDF" : "HTML";
  }

  let liveTimer = 0;
  markup.addEventListener("input", () => {
    clearTimeout(liveTimer);
    liveTimer = setTimeout(() => {
      const src = markup.value, kind = isAmlSource(src) ? "aml" : "html";
      const keepState = S.doc?.kind === kind ? S.stateN : 0;
      resetFieldForNewHtml(S, kind === "html" ? src : null, closeField);
      S.doc = { kind, url: S.doc?.url || HOME_URL, base: S.doc?.base, src, title: S.doc?.title || "", live: true };
      S.stateN = keepState;
      markupKind.textContent = kind === "aml" ? "AML" : "HTML";
      renderDoc();
      scrollTo(Math.min(S.scrollY, Math.max(0, S.contentH - S.cssH)));
    }, LIVE_DEBOUNCE_MS);
  });
  markup.addEventListener("keydown", (ev) => {
    if (ev.key === "Tab" && !ev.shiftKey) { ev.preventDefault(); markup.setRangeText("  ", markup.selectionStart, markup.selectionEnd, "end"); markup.dispatchEvent(new Event("input")); }
  });

  // ----- Pure-Alien DevTools inspector & JS REPL -----

  function getOsStatus() {
    if (!S.osStatusLive && mediaWasm?.e?.browser_os_status_json) S.osStatusLive = mediaWasm.callJson("browser_os_status_json", []);
    else if (!S.osStatusLive && W?.e?.browser_os_status_json) S.osStatusLive = W.callJson("browser_os_status_json", []);
    if (S.osStatusLive) return S.osStatusLive;
    if (!S.webStatus && W?.e?.browser_web_status_json) S.webStatus = W.callJson("browser_web_status_json", []);
    return S.webStatus || { ok: true, version: "18.0", wasm_tier: wasmProfile === "full" ? "full" : "4-tier-lazy" };
  }

  const dtReplForm = $("dt-repl-form"), dtReplInput = $("dt-repl-input");
  dtReplForm?.addEventListener("submit", async (ev) => {
    ev.preventDefault();
    const expr = dtReplInput.value.trim(), d = S.doc;
    if (!expr || d?.kind !== "html" || d.streaming) return;
    const gen = d.loadGen || 0;
    try {
      const JW = await loadJsWasm();
      if (S.doc !== d || (d.loadGen || 0) !== gen || !JW?.e?.browser_js_eval_repl_json) return;
      const r = JW.withStrings([capBytes(TE.encode(d.src || ""), MAX_DOC_BYTES), d.base || d.url || "", JSON.stringify(d.jsState || {}), expr],
        (h, u, st, ex) => JW.callJson("browser_js_eval_repl_json", [...h, ...u, ...st, ...ex]));
      if (!r || S.doc !== d || (d.loadGen || 0) !== gen) return;
      const nextState = r.state || d.jsState || {}, line = `${expr} => ${r.value ?? ""}`, pre = $("dt-console");
      if (pre) pre.textContent = pre.textContent === "(no console output)" ? line : `${pre.textContent}\n${line}`;
      if (r.ok && W.e.browser_web_apply_js_state_json) {
        const payload = JSON.stringify({ state: nextState, logs: r.logs || [], scripts_ran: 1, click_keys: d.jsClickKeys || [], default_prevented: false });
        if (W.withStrings([payload], (p) => W.callJson("browser_web_apply_js_state_json", [...p]))?.ok) {
          d.jsState = nextState; d.jsLastApplyJson = payload; repaint();
        }
      } else if (r.ok) d.jsState = nextState;
      dtReplInput.value = "";
      void updateDevtools();
    } catch (err) { showSubPill(`JS REPL error: ${err.message || err}`, 2000); }
  });

  function updateDevtools() {
    const d = S.doc;
    if (!d || drawerDev.hidden) return;
    const os = getOsStatus();
    const isHtmlOrPdf = d.kind === "html" || d.kind === "pdf";
    const meta = isHtmlOrPdf ? (W.callJson("browser_web_meta_json", []) || {}) : null;
    const srcBytes = !isHtmlOrPdf ? capBytes(TE.encode(d.src), MAX_AML_BYTES) : null;
    const amlTw = W.e.browser_audit_aml_json ? W : mediaWasm;
    const amlRep = !isHtmlOrPdf
      ? (amlTw?.e?.browser_audit_aml_json ? (amlTw.withStrings([srcBytes], (s) => amlTw.callJson("browser_audit_aml_json", s)) || { ok: false }) : { ok: false, error: "Loading AML Studio..." })
      : null;
    const rep = buildDevtoolsReportWithWasm(mediaWasm, {
      kind: d.kind, os, imgdec_on: !!imgdecWasm, js_on: !!jsWasm, media_on: !!mediaWasm,
      last_frame_ms: S.lastFrameMs, frames: S.frames, meta, aml_rep: amlRep,
      state_n: S.stateN, src_bytes: srcBytes ? srcBytes.length : 0,
    });
    if (!rep?.ok) return;
    if (dtShield) dtShield.replaceChildren(...(rep.chips || []).map((c) => mk("span", "dt-chip", c)));
    $("dt-cards").replaceChildren(...(rep.cards || []).map(([k, v]) => mk("div", "dt-card", null, null, mk("b", null, String(v), { title: String(v) }), mk("span", null, String(k)))));
    $("dt-console").textContent = rep.console_text || "(no console output)";
    const tierPill = $("tier-pill");
    tierPill.textContent = rep.tier_text || "-";
    tierPill.className = rep.tier_ok ? "pill ok" : "pill err";
    const viewportInfo = { css: `${S.cssW}x${S.cssH}`, physical: `${S.phys.w}x${S.phys.h}`, dpr: S.dprQ4 / 16 };
    const dt = meta?.devtools || {}, sec = dt.security || {};
    $("dt-json").textContent = JSON.stringify(isHtmlOrPdf
      ? {
          url: meta.url, title: meta.title, kind: d.kind,
          fetched_via: d.via || (d.url.startsWith("aml:") || d.url.startsWith("about:") ? "built-in" : d.live ? "live-edit" : "-"),
          fetch_ms: d.fetchMs ? +d.fetchMs.toFixed(1) : undefined, url_audit: S.urlAudit, security: sec,
          alienos: os, fonts_loaded: meta.fonts_loaded, viewport: viewportInfo, frames_host: rep.frames_host,
          source_bytes: dt.source_bytes, ignored_tags: meta.ignored_tags,
          subresources: { stylesheets: meta.cssCount, images_decoded: meta.imgsLoaded, images_laid_out: meta.imgCount, form_controls: meta.controlCount, form_values: S.formVals },
        }
      : {
          audit: { ok: amlRep.ok, no_auto_fetch: amlRep.no_auto_fetch, cap_mask: amlRep.cap_mask, error: amlRep.error },
          alienos: os, fonts_loaded: fontsLoaded, viewport: viewportInfo, frames_host: rep.frames_host,
        }, null, 2);
  }

  window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => {
    if (document.documentElement?.dataset?.theme) return;
    btnTheme?.setAttribute("aria-pressed", String(prefersDark()));
    void rethemeCurrentDoc();
  });

  loadLibraryFromWal();
  const firstTab = makeTab();
  tabs.push(firstTab);
  active = firstTab;
  S.back = firstTab.back;
  S.fwd = firstTab.fwd;
  renderTabs();
  updateNavButtons();
  await navigate(new URLSearchParams(location.search).get("url") || HOME_URL, { push: false });
  viewport.focus({ preventScroll: true });
}

// Boot only in a page, so tests can import the pure helpers above.
if (typeof document !== "undefined") {
  boot().catch((e) => {
    const el = document.getElementById("boot-msg");
    if (el) el.textContent = `Boot error: ${e?.message || e}`;
    console.error(e);
  });
}
