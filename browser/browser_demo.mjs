// examples/alien_browser/web/browser_demo.mjs
// Zero-server AlienBrowser shell: a minimal real-browser chrome around a full-bleed native-HiDPI <canvas>
// painted by alien_browser.wasm (0 imports). HTML+CSS+JS and AML are parsed, laid out, scripted and
// rasterized inside Wasm with TrueType fonts; scrolling, hovering and clicking reuse the cached page.

const TE = new TextEncoder();
const TD = new TextDecoder();

const MAX_DOC_BYTES = 4 * 1024 * 1024; // matches max-doc-bytes in browser_wasm.aln
const MAX_AML_BYTES = 2 * 1024 * 1024;
const AML_MAX_SCROLL = 2400;
const LIVE_DEBOUNCE_MS = 80;
const DIRECT_TIMEOUT_MS = 7000;
const PROXY_TIMEOUT_MS = 9000;
const HOME_URL = "aml://home";

// Public CORS HTML gateways tried in order when the host browser blocks a direct cross-origin fetch.
const PROXIES = [
  { name: "allorigins", wrap: (u) => `https://api.allorigins.win/raw?url=${encodeURIComponent(u)}` },
  { name: "codetabs", wrap: (u) => `https://api.codetabs.com/v1/proxy?quest=${encodeURIComponent(u)}` },
  { name: "corsproxy", wrap: (u) => `https://corsproxy.io/?url=${encodeURIComponent(u)}` },
];

// ---------------------------------------------------------------------------
// Pure helpers
// ---------------------------------------------------------------------------

const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);

// Mirror of eff-dpr-q4 in browser_wasm.aln: DPR in Q4 (x16) clamped to [0.5x, 3x] and lowered so the
// physical frame fits 2560x1600 (CSS viewports are clamped to <= 4096 on both sides).
function effDprQ4(vw, vh, dprQ4) {
  const d0 = clamp(dprQ4, 16, 48);
  const dw = Math.floor(40960 / clamp(vw, 1, 4096));
  const dh = Math.floor(25600 / clamp(vh, 1, 4096));
  return Math.max(8, Math.min(d0, dw, dh));
}

// Mirror of phys-dims in browser_wasm.aln.
function physDims(vw, vh, dprQ4) {
  const dq = effDprQ4(vw, vh, dprQ4);
  return {
    w: clamp(Math.floor((clamp(vw, 1, 4096) * dq) / 16), 1, 2560),
    h: clamp(Math.floor((clamp(vh, 1, 4096) * dq) / 16), 1, 1600),
  };
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
}

function isAmlSource(src) {
  return /^\s*(;[^\n]*\n\s*)*\(/.test(src);
}

function prefersDark() {
  return !!(window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches);
}

// Normalize omnibox text into a URL: keeps explicit schemes (so the Wasm URL audit can block
// javascript:/file:), maps "aml:x" to "aml://x", sends free text to a search page, else prepends https://.
function normalizeUrl(raw) {
  const s = String(raw || "").trim();
  if (!s) return null;
  if (/^aml:/i.test(s)) return "aml://" + s.slice(4).replace(/^\/+/, "").toLowerCase();
  const hostPort = /^[^\s/:]+:\d+(\/|$)/.test(s);
  if (!hostPort && /^[a-z][a-z0-9+.-]*:/i.test(s)) return s;
  if (/\s/.test(s) || (!/[.:]/.test(s) && s !== "localhost")) {
    return `https://lite.duckduckgo.com/lite/?q=${encodeURIComponent(s)}`;
  }
  return "https://" + s.replace(/^\/+/, "");
}

function resolveHref(href, base) {
  try {
    return new URL(href, base).href;
  } catch {
    return href;
  }
}

// ---------------------------------------------------------------------------
// Built-in pages (instant, zero network)
// ---------------------------------------------------------------------------

function themeColors() {
  return prefersDark()
    ? { bg: "#101216", fg: "#e6e8eb", muted: "#9aa3ad", card: "#181b21", border: "#2d3139", accent: "#8ab4f8", btn: "#2f6fde" }
    : { bg: "#ffffff", fg: "#1f2328", muted: "#59636e", card: "#f6f8fa", border: "#d8dee4", accent: "#0b57d0", btn: "#0b57d0" };
}

function homeHtml() {
  const c = themeColors();
  const link = (href, name, note) =>
    `<a class="tile" href="${href}"><b>${name}</b><span>${note}</span></a>`;
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>New Tab</title>
<style>
body { margin: 0; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.5; }
main { max-width: 760px; margin: 0 auto; padding: 48px 24px 64px; }
h1 { font-size: 40px; line-height: 1.15; margin: 0 0 8px; font-weight: bold; }
p.lead { color: ${c.muted}; font-size: 18px; margin: 0 0 28px; }
h2 { font-size: 20px; margin: 32px 0 12px; }
.grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(200px, 1fr)); gap: 12px; }
.grid4 { display: grid; grid-template-columns: repeat(4, 1fr); gap: 12px; }
.tile { display: block; padding: 14px 16px; background: ${c.card}; border: 1px solid ${c.border}; border-radius: 10px; color: ${c.fg}; text-decoration: none; }
.tile b { display: block; color: ${c.accent}; font-size: 16px; }
.tile span { display: block; color: ${c.muted}; font-size: 14px; }
.card { padding: 16px; background: ${c.card}; border: 1px solid ${c.border}; border-radius: 10px; }
button { background: ${c.btn}; color: #ffffff; border: 0; border-radius: 8px; padding: 10px 18px; font-size: 16px; }
.count { font-size: 28px; font-weight: bold; font-family: monospace; }
.cell { padding: 14px; border-radius: 8px; color: #ffffff; text-align: center; font-weight: bold; }
code { font-family: monospace; font-size: 14px; }
footer { color: ${c.muted}; font-size: 13px; margin-top: 40px; }
</style>
</head>
<body>
<main>
<h1>AlienBrowser</h1>
<p class="lead">A real browser engine compiled to WebAssembly: HTML, CSS and JavaScript are parsed, laid out, scripted and rasterized in Wasm with TrueType fonts, one physical pixel at a time.</p>
<h2>Visit the web</h2>
<div class="grid">
${link("https://example.com/", "example.com", "The classic reserved domain")}
${link("https://info.cern.ch/", "info.cern.ch", "The first website")}
${link("https://lite.cnn.com/", "lite.cnn.com", "Text-only news")}
${link("https://text.npr.org/", "text.npr.org", "NPR text edition")}
${link("https://motherfuckingwebsite.com/", "motherfuckingwebsite.com", "Fast by design")}
${link("https://en.wikipedia.org/wiki/WebAssembly", "Wikipedia: WebAssembly", "Via the Wikipedia REST API")}
</div>
<h2>Live JavaScript</h2>
<div class="card">
<p>This counter runs in the sandboxed JS engine inside the Wasm module.</p>
<p class="count" id="count">0 clicks</p>
<button id="inc" onclick="bump()">Click me</button>
</div>
<h2>CSS Grid</h2>
<div class="grid4">
<div class="cell" style="background: #0b57d0">Parse</div>
<div class="cell" style="background: #1a7f37">Style</div>
<div class="cell" style="background: #8250df">Layout</div>
<div class="cell" style="background: #cf222e">Paint</div>
</div>
<footer>Type any address above, or open <code>&lt;/&gt;</code> to edit this page live. Try <a href="aml://html-js-demo">aml://html-js-demo</a> or <a href="aml://aml-demo">aml://aml-demo</a>.</footer>
</main>
<script>
var clicks = 0;
function bump() {
  clicks = clicks + 1;
  document.getElementById("count").textContent = clicks + (clicks === 1 ? " click" : " clicks");
  console.log("counter = " + clicks);
}
</script>
</body>
</html>`;
}

function htmlJsDemo() {
  const c = themeColors();
  return `<!doctype html>
<html>
<head>
<title>HTML + JS demo</title>
<style>
body { margin: 0; padding: 32px 24px; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.5; }
h1 { font-size: 32px; margin: 0 0 12px; }
.row { display: flex; gap: 10px; margin: 16px 0; }
button { background: ${c.btn}; color: #ffffff; border: 0; border-radius: 8px; padding: 10px 16px; font-size: 16px; }
#out { padding: 16px; border: 1px solid ${c.border}; border-radius: 10px; background: ${c.card}; font-family: monospace; }
ul { padding-left: 20px; }
</style>
</head>
<body>
<h1>HTML + CSS + JS</h1>
<p>Buttons below run inline handlers in the sandboxed script engine; every DOM change repaints instantly.</p>
<div class="row">
<button id="a" onclick="add()">Add item</button>
<button id="b" onclick="toggle()">Toggle theme text</button>
<button id="c" onclick="reset()">Reset</button>
</div>
<div id="out">0 items</div>
<ul id="list"></ul>
<p><a href="aml://home">Back to the start page</a></p>
<script>
var n = 0;
var on = false;
function add() {
  n = n + 1;
  document.getElementById("out").textContent = n + " items";
  var li = document.createElement("li");
  li.textContent = "Item " + n;
  document.getElementById("list").appendChild(li);
  console.log("added item " + n);
}
function toggle() {
  on = !on;
  document.getElementById("out").textContent = on ? "Theme text ON" : n + " items";
}
function reset() {
  n = 0;
  document.getElementById("list").innerHTML = "";
  document.getElementById("out").textContent = "0 items";
}
console.log("html-js-demo ready");
</script>
</body>
</html>`;
}

const AML_DEMO = `(aml 1
  (head
    (title "AML demo")
    (caps none)
    (theme
      (token bg #0e1116)
      (token card #161b22)
      (token fg #e6edf3)
      (style root (bg @bg) (fg @fg) (pad 20px) (gap 12px))
      (style tile (bg @card) (fg @fg) (pad 14px) (radius 8px) (border 1px #30363d))
      (style btn (bg #238636) (fg #ffffff) (pad 10px) (radius 6px))))
  (state (clicks i64 0))
  (update (on (Inc) (set clicks (+ clicks 1))))
  (view
    (page :style root
      (h1 "AlienBrowser Markup (AML)")
      (p "Pure S-expressions, formally audited, zero ambient authority.")
      (btn :style btn :on-tap (Inc) "Click +1")
      (grid :cols (auto-fit 240px) :gap 12px
        (box :style tile (h2 "Tier 1") (p "Zero network, zero storage, zero auto-fetch."))
        (box :style tile (h2 "Reactive") (p (bind-text (cat "Clicks: " (int->str clicks)))))))))`;

function builtinPage(url) {
  const key = url.replace(/^aml:\/\//, "").replace(/\/+$/, "");
  if (key === "" || key === "home" || key === "newtab") return { kind: "html", src: homeHtml() };
  if (key === "html-js-demo") return { kind: "html", src: htmlJsDemo() };
  if (key === "aml-demo" || key === "dashboard") return { kind: "aml", src: AML_DEMO };
  return null;
}

function errorPage(url, heading, detail, code) {
  const c = themeColors();
  return `<!doctype html><html><head><title>${escapeHtml(heading)}</title><style>
body { margin: 0; padding: 72px 28px; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.55; }
main { max-width: 600px; margin: 0 auto; }
h1 { font-size: 28px; margin: 0 0 12px; }
p { color: ${c.muted}; }
code { font-family: monospace; font-size: 14px; color: ${c.fg}; }
a.btn { display: inline-block; margin-top: 12px; background: ${c.btn}; color: #ffffff; padding: 10px 18px; border-radius: 8px; text-decoration: none; }
</style></head><body><main>
<h1>${escapeHtml(heading)}</h1>
<p><b>${escapeHtml(url)}</b></p>
<p>${escapeHtml(detail)}</p>
${code ? `<p><code>${escapeHtml(code)}</code></p>` : ""}
<a class="btn" href="${escapeHtml(url)}">Try again</a>
<p>Tip: you can paste any HTML (or AML) into the <code>&lt;/&gt;</code> live markup drawer and it renders instantly.</p>
<p><a href="aml://home">Open the start page</a></p>
</main></body></html>`;
}

// ---------------------------------------------------------------------------
// Wasm bridge (persistent frame + JSON buffers, -1 - needed resize protocol)
// ---------------------------------------------------------------------------

// Marker for i32 linear-memory pointers (every other numeric export argument is an i64 BigInt).
class Ptr {
  constructor(v) {
    this.v = v;
  }
}

function toWasmArg(x) {
  if (x instanceof Ptr) return x.v;
  if (typeof x === "bigint") return x;
  return BigInt(Math.trunc(Number(x) || 0));
}

class AlienWasm {
  constructor(exports) {
    this.e = exports;
    this.frame = { ptr: 0, cap: 0 };
    this.json = { ptr: 0, cap: 0 };
  }

  ensure(slot, need) {
    if (slot.cap >= need && slot.ptr) return slot;
    if (slot.ptr) this.e.alien_wasm_free(slot.ptr, slot.cap);
    const cap = Math.max(need, 64 * 1024);
    slot.ptr = this.e.alien_wasm_alloc(cap);
    slot.cap = slot.ptr ? cap : 0;
    return slot;
  }

  // Copy bytes into a fresh allocation; returns [ptr, len, allocLen].
  put(bytes) {
    const n = bytes.length;
    const alloc = Math.max(1, n);
    const ptr = this.e.alien_wasm_alloc(alloc);
    if (!ptr) throw new Error("alien_wasm_alloc failed");
    if (n) new Uint8Array(this.e.memory.buffer, ptr, n).set(bytes);
    return [ptr, n, alloc];
  }

  free(a) {
    if (a && a[0]) this.e.alien_wasm_free(a[0], a[2]);
  }

  lastError() {
    const p = Number(this.e.alien_last_error ? this.e.alien_last_error() : 0);
    if (!p) return "";
    const u = new Uint8Array(this.e.memory.buffer, p, 4096);
    let n = 0;
    while (n < u.length && u[n]) n++;
    return TD.decode(u.subarray(0, n));
  }

  // Invoke `fn(...args, outPtr, outCap)` against a persistent buffer, recovering from runtime errors.
  call(fnName, args, slot, minCap, retryOnResize) {
    const fn = this.e[fnName];
    if (!fn) throw new Error(`missing export ${fnName}`);
    const big = args.map(toWasmArg);
    this.ensure(slot, minCap);
    let n;
    try {
      n = Number(fn(...big, slot.ptr, BigInt(slot.cap)));
    } catch (err) {
      this.recover(String(err));
      return { n: -1, error: String(err) };
    }
    if (n <= -2) {
      const need = -n - 1;
      if (need > 64 * 1024 * 1024) return { n: -1, error: "output too large" };
      this.ensure(slot, need);
      if (!retryOnResize) return { n, need };
      try {
        n = Number(fn(...big, slot.ptr, BigInt(slot.cap)));
      } catch (err) {
        this.recover(String(err));
        return { n: -1, error: String(err) };
      }
    }
    if (n === 0) {
      const msg = this.lastError();
      if (msg) {
        this.recover(msg);
        return { n: -1, error: msg };
      }
    }
    return { n };
  }

  recover(msg) {
    console.warn("[alien_browser.wasm]", msg);
    try {
      if (this.e.alien_wasm_reset) this.e.alien_wasm_reset();
    } catch {}
    // Release the persistent buffers before dropping their handles so each recovery does not leak them.
    for (const s of [this.frame, this.json]) {
      try {
        if (s && s.ptr) this.e.alien_wasm_free(s.ptr, s.cap);
      } catch {}
    }
    this.frame = { ptr: 0, cap: 0 };
    this.json = { ptr: 0, cap: 0 };
  }

  callJson(fnName, args, retry = true) {
    const r = this.call(fnName, args, this.json, 256 * 1024, retry);
    if (r.n < 0) return null;
    try {
      return JSON.parse(TD.decode(new Uint8Array(this.e.memory.buffer, this.json.ptr, r.n)));
    } catch {
      return null;
    }
  }

  // Run `fn` with byte strings copied into linear memory; each argument is a `[ptr, len]` pair ready to
  // spread into an export call. Allocations are freed afterwards.
  withStrings(strs, fn) {
    const allocs = strs.map((s) => this.put(typeof s === "string" ? TE.encode(s) : s));
    try {
      return fn(...allocs.map((a) => [new Ptr(a[0]), BigInt(a[1])]));
    } finally {
      allocs.forEach((a) => this.free(a));
    }
  }

  frameView(len) {
    return new Uint8ClampedArray(this.e.memory.buffer, this.frame.ptr, len);
  }
}

// ---------------------------------------------------------------------------
// Network: fetch real pages with a CORS-gateway fallback
// ---------------------------------------------------------------------------

function childSignal(parent, ms) {
  const ctl = new AbortController();
  const onAbort = () => ctl.abort();
  if (parent) {
    if (parent.aborted) ctl.abort();
    else parent.addEventListener("abort", onAbort, { once: true });
  }
  const timer = setTimeout(() => ctl.abort(), ms);
  return {
    signal: ctl.signal,
    done: () => {
      clearTimeout(timer);
      if (parent) parent.removeEventListener("abort", onAbort);
    },
  };
}

async function fetchText(url, signal, ms, opts = {}) {
  const c = childSignal(signal, ms);
  try {
    const resp = await fetch(url, { ...opts, signal: c.signal, redirect: "follow", credentials: "omit" });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const type = resp.headers.get("content-type") || "";
    let text = await resp.text();
    if (!text.trim()) throw new Error("empty response");
    if (/^text\/plain/i.test(type) && !/<html|<body|<p|<div/i.test(text.slice(0, 2048))) {
      text = `<!doctype html><html><body><pre>${escapeHtml(text)}</pre></body></html>`;
    }
    return text;
  } finally {
    c.done();
  }
}

function wikipediaRestUrl(u) {
  const m = /^([a-z0-9-]+)\.(?:m\.)?wikipedia\.org$/i.exec(u.hostname);
  if (!m || !u.pathname.startsWith("/wiki/") || u.pathname.length <= 6) return null;
  const title = u.pathname.slice(6);
  let decoded;
  try {
    decoded = decodeURIComponent(title);
  } catch {
    return null; // malformed % sequence: fall back to a direct/proxied fetch of the page itself
  }
  if (/^(Special|File|Category|Talk|User|Help|Template|Portal):/i.test(decoded)) return null;
  return `https://${m[1].toLowerCase()}.wikipedia.org/api/rest_v1/page/html/${title}`;
}

// Fetch a page's HTML: first-party fetches first (Wikipedia REST for /wiki/ titles, then direct CORS), and
// only then the fixed list of public CORS gateways. The gateway list is hardcoded; no URL parameter can
// redirect fetches elsewhere. Throws the last error when every attempt fails or is aborted.
async function fetchUrlHtml(rawUrl, signal) {
  const u = new URL(rawUrl);
  const attempts = [];
  const wiki = wikipediaRestUrl(u);
  if (wiki) attempts.push({ via: "wikipedia-rest", url: wiki, ms: DIRECT_TIMEOUT_MS, opts: { mode: "cors" } });
  attempts.push({ via: "direct", url: u.href, ms: DIRECT_TIMEOUT_MS, opts: { mode: "cors" } });
  for (const p of PROXIES) attempts.push({ via: `proxy:${p.name}`, url: p.wrap(u.href), ms: PROXY_TIMEOUT_MS });
  let lastErr = null;
  for (const a of attempts) {
    if (signal && signal.aborted) throw new DOMException("aborted", "AbortError");
    try {
      const html = await fetchText(a.url, signal, a.ms, a.opts || {});
      return { html, via: a.via };
    } catch (err) {
      if (signal && signal.aborted) throw err;
      lastErr = err;
    }
  }
  throw lastErr || new Error("network error");
}

// Clip a document to the Wasm input cap without splitting a UTF-8 sequence.
function capBytes(bytes, cap) {
  if (bytes.length <= cap) return bytes;
  let n = cap;
  while (n > 0 && (bytes[n] & 0xc0) === 0x80) n--;
  return bytes.subarray(0, n);
}

// ---------------------------------------------------------------------------
// Browser shell
// ---------------------------------------------------------------------------

async function boot() {
  const $ = (id) => document.getElementById(id);
  const viewport = $("viewport");
  const canvas = $("view");
  const ctx = canvas.getContext("2d", { alpha: false });
  const urlInput = $("url-input");
  const urlForm = $("url-form");
  const lock = $("url-lock");
  const badge = $("speed-badge");
  const progress = $("progress");
  const thumb = $("scroll-thumb");
  const pill = $("hover-pill");
  const bootMsg = $("boot-msg");
  const btnBack = $("btn-back");
  const btnFwd = $("btn-fwd");
  const btnReload = $("btn-reload");
  const btnMarkup = $("btn-markup");
  const btnDev = $("btn-devtools");
  const drawerMarkup = $("drawer-markup");
  const drawerDev = $("drawer-devtools");
  const markup = $("markup");
  const markupKind = $("markup-kind");

  const fontFiles = ["./fonts/sans.ttf", "./fonts/bold.ttf", "./fonts/mono.ttf"];
  const getBuf = (u) => fetch(u).then((r) => (r.ok ? r.arrayBuffer() : null)).catch(() => null);
  const [wasmBuf, ...fontBufs] = await Promise.all([getBuf("./alien_browser.wasm"), ...fontFiles.map(getBuf)]);
  if (!wasmBuf) {
    bootMsg.textContent = "Could not load ./alien_browser.wasm";
    return;
  }
  const { instance } = await WebAssembly.instantiate(wasmBuf, {});
  const W = new AlienWasm(instance.exports);
  let fontsLoaded = 0;
  fontBufs.forEach((buf, slot) => {
    if (!buf) return;
    const rc = W.withStrings([new Uint8Array(buf)], ([p, n]) => Number(W.e.browser_load_font(BigInt(slot), p.v, n)));
    if (rc === 0) fontsLoaded++;
  });

  const S = {
    doc: null, // { kind: "html"|"aml", url, src, title, via }
    scrollY: 0,
    contentH: 0,
    stateN: 0,
    cssW: 1,
    cssH: 1,
    dprQ4: 16,
    phys: { w: 1, h: 1 },
    back: [],
    fwd: [],
    nav: null,
    navSeq: 0,
    frames: [],
    lastFrameMs: 0,
    urlAudit: null,
    paintQueued: false,
    hoverQueued: null,
  };

  // ----- chrome UI -----

  function setLoading(on) {
    document.body.classList.toggle("loading", on);
    btnReload.title = on ? "Stop" : "Reload";
    btnReload.setAttribute("aria-label", on ? "Stop" : "Reload");
    if (!on) {
      progress.classList.add("done");
      setTimeout(() => progress.classList.remove("done"), 500);
    } else {
      progress.classList.remove("done");
    }
  }

  // Update the address bar and lock state. Pages relayed through a public CORS proxy never get the green
  // padlock: the bytes passed through a third party, so HTTPS to the origin is not end-to-end verified.
  function setUrlBar(url, via = "") {
    if (document.activeElement !== urlInput) urlInput.value = url;
    const proxied = typeof via === "string" && via.startsWith("proxy:");
    const verifiedHttps = url.startsWith("https:") && (via === "direct" || via === "wikipedia-rest");
    const pendingOrErr = via === "" || via === "loading" || via === "error" || via === "blocked";
    const state = url.startsWith("aml:") ? "local" : proxied ? "proxied" : verifiedHttps ? "secure" : pendingOrErr ? "local" : "insecure";
    lock.className = "lock " + state;
    lock.title = {
      local: via === "loading" ? "Loading..." : via === "error" ? "Page could not be loaded" : via === "blocked" ? "Blocked by URL policy" : "Built-in page",
      proxied: "Loaded via public CORS proxy (third-party relay, not end-to-end verified)",
      secure: "Secure connection",
      insecure: "Not secure",
    }[state];
  }

  function updateNavButtons() {
    btnBack.disabled = S.back.length === 0;
    btnFwd.disabled = S.fwd.length === 0;
  }

  function noteFrame(ms) {
    S.lastFrameMs = ms;
    S.frames.push(ms);
    if (S.frames.length > 120) S.frames.shift();
    badge.textContent = `${ms < 10 ? ms.toFixed(1) : Math.round(ms)} ms \u00b7 Wasm32`;
    badge.classList.toggle("fast", ms < 16);
  }

  function showThumb() {
    const max = Math.max(0, S.contentH - S.cssH);
    if (max <= 0) {
      thumb.classList.remove("show");
      return;
    }
    const h = Math.max(24, (S.cssH * S.cssH) / S.contentH);
    thumb.style.height = `${h}px`;
    thumb.style.transform = `translateY(${(S.scrollY / max) * (S.cssH - h)}px)`;
    thumb.classList.add("show");
    clearTimeout(showThumb.t);
    showThumb.t = setTimeout(() => thumb.classList.remove("show"), 900);
  }

  // ----- painting -----

  function blit() {
    const { w, h } = S.phys;
    ctx.putImageData(new ImageData(W.frameView(w * h * 4), w, h), 0, 0);
    bootMsg.hidden = true;
  }

  function renderArgsHtml() {
    return [S.cssW, S.cssH, S.dprQ4];
  }

  // Full load of the current document (parse + style + script + layout + paint for HTML).
  function renderDoc() {
    const d = S.doc;
    if (!d) return;
    const need = S.phys.w * S.phys.h * 4;
    const t0 = performance.now();
    let r;
    if (d.kind === "html") {
      const base = d.base || d.url;
      const dark = base.startsWith("aml:") && prefersDark() ? 1 : 0;
      const html = capBytes(TE.encode(d.src), MAX_DOC_BYTES);
      r = W.withStrings([base, html], (u, h) =>
        W.call("browser_render_web_rgba", [...u, ...h, ...renderArgsHtml(), S.scrollY, dark], W.frame, need, false));
      if (r.n <= -2) r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, false);
      const meta = W.callJson("browser_web_meta_json", []);
      if (meta && meta.ok) {
        S.contentH = Math.max(S.cssH, meta.content_h | 0);
        d.title = meta.title || d.title;
        d.meta = meta;
      }
    } else {
      r = paintAml(need);
    }
    finishFrame(r, need, t0);
  }

  function paintAml(need) {
    const d = S.doc;
    const src = capBytes(TE.encode(d.src), MAX_AML_BYTES);
    S.contentH = S.cssH + AML_MAX_SCROLL;
    return W.withStrings([src], (s) =>
      W.call("browser_render_aml_hidpi_rgba",
        [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, prefersDark() ? 1 : 0, 0], W.frame, need, true));
  }

  // Repaint at the current scroll offset; HTML reuses the cached WebPage (no re-parse).
  function repaint() {
    const d = S.doc;
    if (!d) return;
    const need = S.phys.w * S.phys.h * 4;
    const t0 = performance.now();
    let r;
    if (d.kind === "html") {
      r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, true);
      if (r.n === -1 && !r.error) return renderDoc();
    } else {
      r = paintAml(need);
    }
    finishFrame(r, need, t0);
  }

  function finishFrame(r, need, t0) {
    const ms = performance.now() - t0;
    if (r && r.n === need) {
      blit();
      noteFrame(ms);
    } else if (r && r.error) {
      bootMsg.hidden = false;
      bootMsg.textContent = `Render error: ${r.error}`;
    }
    document.title = S.doc && S.doc.title ? `${S.doc.title} - AlienBrowser` : "AlienBrowser";
    if (!drawerDev.hidden) updateDevtools();
  }

  function requestPaint() {
    if (S.paintQueued) return;
    S.paintQueued = true;
    requestAnimationFrame(() => {
      S.paintQueued = false;
      repaint();
    });
  }

  function scrollTo(y) {
    const max = Math.max(0, S.contentH - S.cssH);
    const ny = Math.round(clamp(y, 0, max));
    if (ny === S.scrollY) return;
    S.scrollY = ny;
    showThumb();
    requestPaint();
  }

  // ----- viewport sizing (exact physical pixels) -----

  function resize() {
    // Clamp to the 4096 CSS px the Wasm layout accepts so host and guest agree on frame dimensions.
    const cssW = clamp(Math.floor(viewport.clientWidth), 1, 4096);
    const cssH = clamp(Math.floor(viewport.clientHeight), 1, 4096);
    const dpr = Math.min(3, Math.max(1, window.devicePixelRatio || 1));
    const dprQ4 = Math.round(dpr * 16);
    const phys = physDims(cssW, cssH, dprQ4);
    if (cssW === S.cssW && cssH === S.cssH && dprQ4 === S.dprQ4 && canvas.width === phys.w) return;
    S.cssW = cssW;
    S.cssH = cssH;
    S.dprQ4 = dprQ4;
    S.phys = phys;
    canvas.width = phys.w;
    canvas.height = phys.h;
    canvas.style.width = `${cssW}px`;
    canvas.style.height = `${cssH}px`;
    if (S.doc) {
      if (S.doc.kind === "html") {
        repaint();
        const meta = W.callJson("browser_web_meta_json", []);
        if (meta && meta.ok) S.contentH = Math.max(S.cssH, meta.content_h | 0);
        scrollTo(S.scrollY);
      } else requestPaint();
    }
  }

  new ResizeObserver(() => resize()).observe(viewport);
  let dprQuery = null;
  function watchDpr() {
    if (dprQuery) dprQuery.removeEventListener("change", onDpr);
    dprQuery = window.matchMedia(`(resolution: ${window.devicePixelRatio || 1}dppx)`);
    dprQuery.addEventListener("change", onDpr);
  }
  function onDpr() {
    watchDpr();
    resize();
  }
  watchDpr();
  resize();

  // ----- navigation -----

  function snapshot() {
    return S.doc ? { ...S.doc, scrollY: S.scrollY, stateN: S.stateN } : null;
  }

  function show(doc, scrollY = 0, stateN = 0) {
    S.doc = doc;
    S.scrollY = scrollY;
    S.stateN = stateN;
    S.contentH = S.cssH;
    setUrlBar(doc.url, doc.via);
    renderDoc();
    if (scrollY) scrollTo(scrollY);
    if (!drawerMarkup.hidden) syncMarkup(true);
    const qs = new URLSearchParams(location.search);
    qs.delete("proxy");
    if (doc.url === HOME_URL) qs.delete("url");
    else qs.set("url", doc.url);
    const q = qs.toString();
    history.replaceState(null, "", q ? `?${q}` : location.pathname);
  }

  function auditUrl(url) {
    return W.withStrings([url], (s) => W.callJson("browser_audit_url_json", s));
  }

  async function navigate(raw, { push = true } = {}) {
    const url = normalizeUrl(raw);
    if (!url) return;
    if (S.nav) S.nav.abort();
    const ctl = new AbortController();
    S.nav = ctl;
    const seq = ++S.navSeq;
    const prev = snapshot();
    const commit = (doc) => {
      if (seq !== S.navSeq) return;
      if (push && prev) {
        S.back.push(prev);
        S.fwd = [];
      }
      updateNavButtons();
      show(doc);
    };
    pill.classList.remove("show");
    setUrlBar(url, url.startsWith("aml://") ? "builtin" : "loading");

    if (url.startsWith("aml://")) {
      setLoading(false);
      S.nav = null;
      S.urlAudit = { ok: true, canonical: url, origin: "aml://", builtin: true };
      const page = builtinPage(url);
      commit(page ? { ...page, url, title: "", via: "builtin" } :
        { kind: "html", url, title: "", via: "error", src: errorPage(url, "Page not found", "There is no built-in page at this address.", "ERR_AML_NOT_FOUND") });
      return;
    }

    const audit = auditUrl(url);
    S.urlAudit = audit;
    if (!audit || !audit.ok) {
      setLoading(false);
      S.nav = null;
      commit({ kind: "html", url, base: "aml://blocked", title: "Blocked", via: "blocked", src: errorPage(url, "Blocked by AlienBrowser", "This address was rejected by the URL security policy (scheme allowlist, SSRF and homograph guards).", audit ? audit.error : "ERR_URL") });
      return;
    }
    const canonical = audit.canonical || url;
    setLoading(true);
    try {
      const t0 = performance.now();
      const { html, via } = await fetchUrlHtml(canonical, ctl.signal);
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      commit({ kind: "html", url: canonical, src: html, title: "", via, fetchMs: performance.now() - t0 });
    } catch (err) {
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      commit({ kind: "html", url: canonical, title: "Can't reach this page", via: "error",
        src: errorPage(canonical, "This site can't be reached", "The page could not be fetched directly or through the public CORS gateways. It may block cross-origin reads, or you may be offline.", String(err && err.message ? err.message : err)) });
    } finally {
      if (seq === S.navSeq) {
        setLoading(false);
        S.nav = null;
      }
    }
  }

  // Cancel any in-flight fetch so a late response cannot overwrite a history entry shown afterwards.
  function cancelNav() {
    S.navSeq++;
    if (S.nav) S.nav.abort();
    S.nav = null;
    setLoading(false);
  }

  function goBack() {
    if (!S.back.length) return;
    cancelNav();
    const cur = snapshot();
    if (cur) S.fwd.push(cur);
    const e = S.back.pop();
    updateNavButtons();
    show(e, e.scrollY || 0, e.stateN || 0);
  }

  function goForward() {
    if (!S.fwd.length) return;
    cancelNav();
    const cur = snapshot();
    if (cur) S.back.push(cur);
    const e = S.fwd.pop();
    updateNavButtons();
    show(e, e.scrollY || 0, e.stateN || 0);
  }

  function reload() {
    if (document.body.classList.contains("loading")) {
      if (S.nav) S.nav.abort();
      S.navSeq++;
      setLoading(false);
      return;
    }
    if (!S.doc) return;
    if (/^https?:/.test(S.doc.url) && !S.doc.live) navigate(S.doc.url, { push: false });
    else if (S.doc.url.startsWith("aml://") && !S.doc.live) navigate(S.doc.url, { push: false });
    else show(S.doc, S.scrollY, S.stateN);
  }

  // ----- pointer interaction -----

  function localPoint(ev) {
    const r = canvas.getBoundingClientRect();
    return { x: Math.floor(ev.clientX - r.left), y: Math.floor(ev.clientY - r.top) };
  }

  function followLink(navUrl) {
    if (!navUrl) return false;
    if (navUrl.startsWith("#")) {
      scrollTo(0);
      return true;
    }
    navigate(resolveHref(navUrl, S.doc.url));
    return true;
  }

  function click(x, y) {
    const d = S.doc;
    if (!d) return;
    if (d.kind === "html") {
      const r = W.callJson("browser_web_click_json", [x, y, S.scrollY], false);
      if (!r || !r.ok) return;
      if (followLink(r.nav_url)) return;
      if (r.changed) {
        if (r.title) d.title = r.title;
        S.contentH = Math.max(S.cssH, r.content_h | 0);
        repaint();
      }
    } else {
      const src = capBytes(TE.encode(d.src), MAX_AML_BYTES);
      const r = W.withStrings([src], (s) =>
        W.callJson("browser_aml_hidpi_click_json", [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, x, y]));
      if (!r || !r.ok) return;
      if (followLink(r.nav_url)) return;
      if (r.state_n !== S.stateN) {
        S.stateN = r.state_n;
        repaint();
      }
    }
  }

  function hover(x, y) {
    const d = S.doc;
    if (!d || d.kind !== "html") {
      viewport.classList.remove("pointer");
      return;
    }
    const r = W.callJson("browser_web_hover_json", [x, y, S.scrollY]);
    const href = r && r.href ? resolveHref(r.href, d.url) : "";
    viewport.classList.toggle("pointer", !!(r && (r.interactive || href)));
    if (href) {
      pill.textContent = href;
      pill.classList.add("show");
    } else pill.classList.remove("show");
  }

  viewport.addEventListener("wheel", (ev) => {
    ev.preventDefault();
    const unit = ev.deltaMode === 1 ? 16 : ev.deltaMode === 2 ? S.cssH * 0.9 : 1;
    scrollTo(S.scrollY + ev.deltaY * unit);
  }, { passive: false });

  let drag = null;
  let inertia = 0;
  viewport.addEventListener("pointerdown", (ev) => {
    if (ev.button !== 0) return;
    cancelAnimationFrame(inertia);
    const p = localPoint(ev);
    drag = { id: ev.pointerId, x0: p.x, y0: p.y, lastY: ev.clientY, lastT: performance.now(), v: 0, moved: false, touch: ev.pointerType !== "mouse" };
    if (drag.touch) viewport.setPointerCapture(ev.pointerId);
  });
  viewport.addEventListener("pointermove", (ev) => {
    if (drag && drag.id === ev.pointerId && drag.touch) {
      const now = performance.now();
      const dy = drag.lastY - ev.clientY;
      if (Math.abs(ev.clientY - (drag.y0 + canvas.getBoundingClientRect().top)) > 6) drag.moved = true;
      if (drag.moved) {
        scrollTo(S.scrollY + dy);
        drag.v = (dy / Math.max(1, now - drag.lastT)) * 16;
      }
      drag.lastY = ev.clientY;
      drag.lastT = now;
      return;
    }
    if (ev.pointerType === "mouse") {
      const p = localPoint(ev);
      if (!S.hoverQueued) {
        requestAnimationFrame(() => {
          const q = S.hoverQueued;
          S.hoverQueued = null;
          if (q) hover(q.x, q.y);
        });
      }
      S.hoverQueued = p;
    }
  });
  const endDrag = (ev) => {
    if (!drag || drag.id !== ev.pointerId) return;
    const d = drag;
    drag = null;
    if (!d.moved && ev.type === "pointerup") {
      const p = localPoint(ev);
      if (Math.abs(p.x - d.x0) < 8 && Math.abs(p.y - d.y0) < 8) click(p.x, p.y);
      return;
    }
    let v = d.v;
    const step = () => {
      if (Math.abs(v) < 0.4) return;
      scrollTo(S.scrollY + v);
      v *= 0.94;
      inertia = requestAnimationFrame(step);
    };
    if (d.touch) inertia = requestAnimationFrame(step);
  };
  viewport.addEventListener("pointerup", endDrag);
  viewport.addEventListener("pointercancel", endDrag);
  viewport.addEventListener("pointerleave", () => {
    pill.classList.remove("show");
    viewport.classList.remove("pointer");
  });

  viewport.addEventListener("keydown", (ev) => {
    const page = S.cssH * 0.9;
    const keys = { ArrowDown: 40, ArrowUp: -40, PageDown: page, PageUp: -page, " ": ev.shiftKey ? -page : page };
    if (ev.key in keys) {
      ev.preventDefault();
      scrollTo(S.scrollY + keys[ev.key]);
    } else if (ev.key === "Home") scrollTo(0);
    else if (ev.key === "End") scrollTo(S.contentH);
  });

  document.addEventListener("keydown", (ev) => {
    if ((ev.ctrlKey || ev.metaKey) && ev.key.toLowerCase() === "l") {
      ev.preventDefault();
      urlInput.focus();
      urlInput.select();
    } else if (ev.altKey && ev.key === "ArrowLeft") {
      ev.preventDefault();
      goBack();
    } else if (ev.altKey && ev.key === "ArrowRight") {
      ev.preventDefault();
      goForward();
    }
  });

  // ----- chrome events -----

  urlForm.addEventListener("submit", (ev) => {
    ev.preventDefault();
    navigate(urlInput.value);
    urlInput.blur();
    viewport.focus({ preventScroll: true });
  });
  urlInput.addEventListener("focus", () => setTimeout(() => urlInput.select(), 0));
  urlInput.addEventListener("keydown", (ev) => {
    if (ev.key === "Escape" && S.doc) {
      urlInput.value = S.doc.url;
      urlInput.blur();
    }
  });
  urlInput.addEventListener("blur", () => {
    if (S.doc && !urlInput.value.trim()) urlInput.value = S.doc.url;
  });
  btnBack.addEventListener("click", goBack);
  btnFwd.addEventListener("click", goForward);
  btnReload.addEventListener("click", reload);

  function toggleDrawer(drawer, btn, other, otherBtn) {
    const open = drawer.hidden;
    drawer.hidden = !open;
    btn.setAttribute("aria-pressed", String(open));
    if (open && window.innerWidth <= 720 && !other.hidden) {
      other.hidden = true;
      otherBtn.setAttribute("aria-pressed", "false");
    }
    return open;
  }

  btnMarkup.addEventListener("click", () => {
    if (toggleDrawer(drawerMarkup, btnMarkup, drawerDev, btnDev)) {
      syncMarkup(true);
      markup.focus({ preventScroll: true });
    }
  });
  btnDev.addEventListener("click", () => {
    if (toggleDrawer(drawerDev, btnDev, drawerMarkup, btnMarkup)) updateDevtools();
  });

  // ----- live markup -----

  function syncMarkup(force) {
    if (!S.doc) return;
    if (force || document.activeElement !== markup) markup.value = S.doc.src;
    markupKind.textContent = S.doc.kind === "aml" ? "AML" : "HTML";
  }

  let liveTimer = 0;
  markup.addEventListener("input", () => {
    clearTimeout(liveTimer);
    liveTimer = setTimeout(() => {
      const src = markup.value;
      const kind = isAmlSource(src) ? "aml" : "html";
      const base = S.doc ? S.doc.url : HOME_URL;
      const keepState = S.doc && S.doc.kind === kind ? S.stateN : 0;
      S.doc = { kind, url: base, base: S.doc ? S.doc.base : undefined, src, title: S.doc ? S.doc.title : "", live: true };
      S.stateN = keepState;
      markupKind.textContent = kind === "aml" ? "AML" : "HTML";
      renderDoc();
      scrollTo(Math.min(S.scrollY, Math.max(0, S.contentH - S.cssH)));
    }, LIVE_DEBOUNCE_MS);
  });
  markup.addEventListener("keydown", (ev) => {
    if (ev.key === "Tab" && !ev.shiftKey) {
      ev.preventDefault();
      markup.setRangeText("  ", markup.selectionStart, markup.selectionEnd, "end");
      markup.dispatchEvent(new Event("input"));
    }
  });

  // ----- inspector -----

  function card(label, value) {
    return `<div class="dt-card"><b title="${escapeHtml(value)}">${escapeHtml(value)}</b><span>${escapeHtml(label)}</span></div>`;
  }

  function frameStats() {
    const f = S.frames;
    if (!f.length) return { count: 0 };
    const sorted = [...f].sort((a, b) => a - b);
    const avg = f.reduce((a, b) => a + b, 0) / f.length;
    return {
      count: f.length,
      last_ms: +S.lastFrameMs.toFixed(2),
      avg_ms: +avg.toFixed(2),
      p50_ms: +sorted[Math.floor(sorted.length / 2)].toFixed(2),
      max_ms: +sorted[sorted.length - 1].toFixed(2),
    };
  }

  function updateDevtools() {
    const d = S.doc;
    if (!d) return;
    const tierPill = $("tier-pill");
    const frames = frameStats();
    const viewportInfo = { css: `${S.cssW}x${S.cssH}`, physical: `${S.phys.w}x${S.phys.h}`, dpr: S.dprQ4 / 16 };
    if (d.kind === "html") {
      const meta = W.callJson("browser_web_meta_json", []) || {};
      const dt = meta.devtools || {};
      const sec = dt.security || {};
      $("dt-cards").innerHTML = [
        card("boxes", meta.boxes ?? "-"),
        card("hit targets", dt.hit_targets ?? "-"),
        card("scripts ran / skipped", `${meta.scripts_ran ?? 0} / ${meta.scripts_skipped ?? 0}`),
        card("ignored tags", meta.ignored_tags ?? 0),
        card("content height", `${meta.content_h ?? 0}px`),
        card("last frame", `${S.lastFrameMs.toFixed(2)} ms`),
      ].join("");
      const logs = meta.console_logs || [];
      $("dt-console").textContent = logs.length ? logs.join("\n") : "(no console output)";
      tierPill.textContent = `Tier ${sec.tier ?? "-"}`;
      tierPill.className = "pill ok";
      $("dt-json").textContent = JSON.stringify({
        url: meta.url, title: meta.title, fetched_via: d.via || (d.url.startsWith("aml:") ? "built-in" : d.live ? "live-edit" : "-"),
        fetch_ms: d.fetchMs ? +d.fetchMs.toFixed(1) : undefined, url_audit: S.urlAudit, security: sec,
        fonts_loaded: meta.fonts_loaded, viewport: viewportInfo, frames_host: frames, source_bytes: dt.source_bytes,
      }, null, 2);
    } else {
      const src = capBytes(TE.encode(d.src), MAX_AML_BYTES);
      const rep = W.withStrings([src], (s) => W.callJson("browser_audit_aml_json", s)) || { ok: false };
      $("dt-cards").innerHTML = [
        card("risk tier", rep.risk_tier ?? "-"),
        card("findings", (rep.findings || []).length),
        card("state n", S.stateN),
        card("AML bytes", rep.aml_bytes ?? src.length),
        card("AMLB bytes", rep.amlb_bytes ?? "-"),
        card("last frame", `${S.lastFrameMs.toFixed(2)} ms`),
      ].join("");
      $("dt-console").textContent = (rep.findings || []).map((f) => `${f.code}: ${f.detail}`).join("\n") || (rep.error || "(no findings)");
      tierPill.textContent = rep.ok ? `Tier ${rep.risk_tier}` : "Blocked";
      tierPill.className = rep.ok ? "pill ok" : "pill err";
      $("dt-json").textContent = JSON.stringify({
        audit: { ok: rep.ok, no_auto_fetch: rep.no_auto_fetch, cap_mask: rep.cap_mask, error: rep.error },
        fonts_loaded: fontsLoaded, viewport: viewportInfo, frames_host: frames,
      }, null, 2);
    }
  }

  window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => {
    if (S.doc && S.doc.url.startsWith("aml://") && !S.doc.live) navigate(S.doc.url, { push: false });
  });

  updateNavButtons();
  const start = new URLSearchParams(location.search).get("url") || HOME_URL;
  await navigate(start, { push: false });
  viewport.focus({ preventScroll: true });
}

boot().catch((e) => {
  const el = document.getElementById("boot-msg");
  if (el) el.textContent = `Boot error: ${e && e.message ? e.message : e}`;
  console.error(e);
});
