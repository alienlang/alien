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
const ASSET_VER = "8.3";
const DIRECT_TIMEOUT_MS = 7000;
const PROXY_TIMEOUT_MS = 5500;
const READER_TIMEOUT_MS = 10000;
const HOME_URL = "aml://home";
// Linear memory a Wasm32 instance may reach (the module declares a 256 MiB maximum). Past RECYCLE_BYTES the shell
// moves to a fresh instance at the next quiet point (like a browser discarding a tab), so memory stays bounded.
const RECYCLE_BYTES = 192 * 1024 * 1024;

// Public CORS HTML gateways tried in order when the host browser blocks a direct cross-origin fetch.
// Try raw HTML relay first, then Jina Reader (CORS-enabled on Safari/Chrome/Firefox) so any public URL loads.
const PROXIES = [
  { name: "allorigins", kind: "raw", wrap: (u) => `https://api.allorigins.win/raw?url=${encodeURIComponent(u)}` },
  { name: "jina-reader", kind: "jina", wrap: (u) => `https://r.jina.ai/${u}` },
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
${link("http://info.cern.ch/hypertext/WWW/TheProject.html", "info.cern.ch", "The first website (1991)")}
${link("https://en.wikipedia.org/wiki/WebAssembly", "Wikipedia: WebAssembly", "Direct Wikipedia REST HTML5")}
${link("https://httpbin.org/html", "httpbin.org/html", "Direct CORS HTML5 page")}
${link("https://news.ycombinator.com/", "Hacker News", "Classic table layout")}
${link("https://text.npr.org/", "text.npr.org", "NPR text edition")}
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
  // Only offer a retry link for schemes the shell can navigate to (never javascript:, data:, file: and the like).
  const retry = /^(?:https?|aml):/i.test(String(url)) ? `<a class="btn" href="${escapeHtml(url)}">Try again</a>` : "";
  return `<!doctype html><html><head><title>${escapeHtml(heading)}</title><style>
body { margin: 0; padding: 72px 28px; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.55; }
main { max-width: 600px; margin: 0 auto; }
h1 { font-size: 28px; margin: 0 0 12px; }
p { color: ${c.muted}; }
code { font-family: monospace; font-size: 14px; color: ${c.fg}; background: ${c.card}; border: 1px solid ${c.border}; padding: 2px 6px; border-radius: 5px; }
a.btn { display: block; max-width: 150px; text-align: center; margin-top: 14px; background: ${c.btn}; color: #ffffff; padding: 10px 18px; border-radius: 8px; text-decoration: none; font-weight: bold; }
</style></head><body><main>
<h1>${escapeHtml(heading)}</h1>
<p><b>${escapeHtml(url)}</b></p>
<p>${escapeHtml(detail)}</p>
${code ? `<p><code>${escapeHtml(code)}</code></p>` : ""}
${retry}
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
    this.onFatal = null; // called after an out-of-memory error so the host can move to a fresh instance
    this.img = null; // cached ImageData over the frame buffer (rebuilt when memory grows or the frame moves)
  }

  memoryBytes() {
    return this.e.memory.buffer.byteLength;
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
    this.img = null;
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
    if (this.onFatal && /out of memory/i.test(String(msg))) this.onFatal(msg);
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

  // ImageData aliasing the w x h frame in linear memory, reused across frames. It is rebuilt whenever memory grows
  // (which detaches the old ArrayBuffer), the frame buffer moves, or the size changes.
  frameImage(w, h) {
    const c = this.img;
    const buf = this.e.memory.buffer;
    if (c && c.buf === buf && c.ptr === this.frame.ptr && c.w === w && c.h === h) return c.data;
    const data = new ImageData(new Uint8ClampedArray(buf, this.frame.ptr, w * h * 4), w, h);
    this.img = { buf, ptr: this.frame.ptr, w, h, data };
    return data;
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

function stripScriptsForPartial(html) {
  return html.replace(/<script\b[^>]*>[\s\S]*?(?:<\/script\s*>|$)/gi, "");
}

function wrapPlainIfNeeded(text, type) {
  if (/^text\/plain/i.test(type) && !/<html|<body|<p|<div/i.test(text.slice(0, 2048))) {
    return `<!doctype html><html><body><pre>${escapeHtml(text)}</pre></body></html>`;
  }
  return text;
}

async function fetchTextStream(url, signal, ms, opts = {}, onChunk = null, wrapPlain = true) {
  const c = childSignal(signal, ms);
  try {
    const resp = await fetch(url, { ...opts, signal: c.signal, redirect: "follow", credentials: "omit" });
    if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
    const type = resp.headers.get("content-type") || "";
    const total = parseInt(resp.headers.get("content-length") || "0", 10) || 0;
    const fmt = (t) => (wrapPlain ? wrapPlainIfNeeded(t, type) : t);
    if (!resp.body || typeof resp.body.getReader !== "function") {
      const text = await resp.text();
      if (!text.trim()) throw new Error("empty response");
      return fmt(text);
    }
    const reader = resp.body.getReader();
    const dec = new TextDecoder("utf-8", { fatal: false });
    let acc = "";
    let received = 0;
    let lastEmit = 0;
    let emitCount = 0;
    let hasNonWs = false;
    try {
      while (true) {
        const { done, value } = await reader.read();
        if (done) break;
        if (value && value.byteLength) {
          received += value.byteLength;
          const piece = dec.decode(value, { stream: true });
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
          if (received >= MAX_DOC_BYTES) {
            try { await reader.cancel(); } catch {}
            break;
          }
        }
      }
      const tail = dec.decode();
      if (!hasNonWs && /\S/.test(tail)) hasNonWs = true;
      acc += tail;
    } finally {
      try { reader.releaseLock(); } catch {}
    }
    if (!hasNonWs) throw new Error("empty response");
    return fmt(acc);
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

function safeInlineMd(raw, baseUrl) {
  let out = "";
  let i = 0;
  while (i < raw.length) {
    if (raw[i] === "!" && raw[i + 1] === "[") {
      const cb = raw.indexOf("]", i + 2);
      if (cb > i + 1 && raw[cb + 1] === "(") {
        const cp = raw.indexOf(")", cb + 2);
        if (cp > cb + 1) {
          const alt = raw.slice(i + 2, cb).trim();
          if (alt) out += `<code>[img: ${escapeHtml(alt.slice(0, 60))}]</code> `;
          i = cp + 1;
          continue;
        }
      }
    }
    if (raw[i] === "[") {
      const cb = raw.indexOf("]", i + 1);
      if (cb > i && raw[cb + 1] === "(") {
        const cp = raw.indexOf(")", cb + 2);
        if (cp > cb + 1) {
          const label = raw.slice(i + 1, cb).trim();
          const hrefRaw = raw.slice(cb + 2, cp).trim().split(/\s+/)[0] || "";
          const resolved = resolveHref(hrefRaw, baseUrl);
          if (label && /^https?:\/\//i.test(resolved)) {
            out += `<a href="${escapeHtml(resolved)}">${escapeHtml(label)}</a>`;
          } else if (label) {
            out += escapeHtml(label);
          }
          i = cp + 1;
          continue;
        }
      }
    }
    if (raw[i] === "`") {
      const ce = raw.indexOf("`", i + 1);
      if (ce > i + 1) {
        out += `<code>${escapeHtml(raw.slice(i + 1, ce))}</code>`;
        i = ce + 1;
        continue;
      }
    }
    if (raw[i] === "*" && raw[i + 1] === "*") {
      const ce = raw.indexOf("**", i + 2);
      if (ce > i + 2) {
        out += `<b>${escapeHtml(raw.slice(i + 2, ce))}</b>`;
        i = ce + 2;
        continue;
      }
    }
    out += escapeHtml(raw[i]);
    i++;
  }
  return out;
}

function jinaReaderToHtml(text, pageUrl) {
  const c = themeColors();
  let title = pageUrl;
  let body = text;
  const tm = /^Title:\s*(.+)$/m.exec(text.slice(0, 1024));
  if (tm) title = tm[1].trim();
  const mc = text.indexOf("Markdown Content:");
  if (mc >= 0) body = text.slice(mc + 17).trim();
  const lines = body.split(/\r?\n/);
  const parts = [];
  let inList = false;
  let inCode = false;
  let codeLines = [];
  const flushList = () => { if (inList) { parts.push("</ul>"); inList = false; } };
  for (let idx = 0; idx < lines.length && parts.length < 400; idx++) {
    const ln = lines[idx];
    const t = ln.trim();
    if (t.startsWith("```")) {
      if (inCode) {
        parts.push(`<pre><code>${escapeHtml(codeLines.join("\n"))}</code></pre>`);
        codeLines = [];
        inCode = false;
      } else {
        flushList();
        inCode = true;
      }
      continue;
    }
    if (inCode) { if (codeLines.length < 400) codeLines.push(ln); continue; }
    if (!t) { flushList(); continue; }
    if (/^[-=*_]{3,}$/.test(t)) { flushList(); parts.push("<hr>"); continue; }
    const hm = /^(#{1,4})\s+(.+)$/.exec(t);
    if (hm) {
      flushList();
      const lvl = hm[1].length;
      parts.push(`<h${lvl}>${safeInlineMd(hm[2], pageUrl)}</h${lvl}>`);
      continue;
    }
    if (idx + 1 < lines.length && /^={3,}$/.test(lines[idx + 1].trim())) {
      flushList();
      parts.push(`<h1>${safeInlineMd(t, pageUrl)}</h1>`);
      idx++;
      continue;
    }
    if (idx + 1 < lines.length && /^-{3,}$/.test(lines[idx + 1].trim()) && t.length < 120) {
      flushList();
      parts.push(`<h2>${safeInlineMd(t, pageUrl)}</h2>`);
      idx++;
      continue;
    }
    const lm = /^[-*+]\s+(.+)$/.exec(t);
    if (lm) {
      if (!inList) { parts.push("<ul>"); inList = true; }
      parts.push(`<li>${safeInlineMd(lm[1], pageUrl)}</li>`);
      continue;
    }
    flushList();
    if (t.startsWith("> ")) {
      parts.push(`<blockquote>${safeInlineMd(t.slice(2), pageUrl)}</blockquote>`);
    } else {
      parts.push(`<p>${safeInlineMd(t, pageUrl)}</p>`);
    }
  }
  if (inCode && codeLines.length) parts.push(`<pre><code>${escapeHtml(codeLines.join("\n"))}</code></pre>`);
  flushList();
  return `<!doctype html><html><head><meta charset="utf-8"><title>${escapeHtml(title)}</title><style>
body { margin: 0; padding: 32px 24px 64px; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.6; }
main { max-width: 760px; margin: 0 auto; }
h1 { font-size: 30px; line-height: 1.2; margin: 0 0 12px; }
h2 { font-size: 22px; margin: 24px 0 10px; }
h3 { font-size: 18px; margin: 18px 0 8px; }
p, li { margin: 8px 0; }
a { color: ${c.accent}; }
code { font-family: monospace; font-size: 14px; background: ${c.card}; border: 1px solid ${c.border}; padding: 1px 5px; border-radius: 4px; color: ${c.fg}; }
pre { background: ${c.card}; border: 1px solid ${c.border}; padding: 12px 14px; border-radius: 8px; }
blockquote { border-left: 3px solid ${c.border}; padding-left: 14px; color: ${c.muted}; margin: 12px 0; }
hr { border: 0; border-top: 1px solid ${c.border}; margin: 20px 0; }
.meta { font-size: 13px; color: ${c.muted}; margin-bottom: 18px; }
</style></head><body><main>
${title && !parts.some((p) => p.startsWith("<h1>")) ? `<h1>${escapeHtml(title)}</h1>\n` : ""}<p class="meta">${escapeHtml(pageUrl)}</p>
${parts.join("\n")}
</main></body></html>`;
}

// True when a Jina Reader response is its own failure envelope rather than page content. Only the reader header
// (the lines before "Markdown Content:") or a JSON error object is inspected, and every marker is anchored at a line
// start, so articles that merely mention AsyncSocketException or ERR_SSL_* in their prose or title still render.
function isJinaErrorEnvelope(raw) {
  const head = raw.slice(0, 4096);
  if (head.trimStart().startsWith("{")) {
    try {
      const j = JSON.parse(raw.length <= 65536 ? raw : "");
      if (j && typeof j === "object" && !Array.isArray(j) && (j.data === null || j.data === undefined) &&
          (typeof j.code === "number" || typeof j.status === "number") && (j.message || j.name)) return true;
    } catch {}
  }
  const mc = head.indexOf("Markdown Content:");
  const header = mc >= 0 ? head.slice(0, mc) : head.slice(0, 600);
  return /^(?:Title:[ \t]*Error(?:[ \t]+\d{3}\b[^\n]*)?[ \t]*\r?$|Warning:[ \t]*Target URL returned error\b|Failed to fetch\b|(?:Error:[ \t]*)?(?:AsyncSocketException\b|(?:net::)?ERR_[A-Z0-9_]+\b))/m.test(header);
}

// Fetch a page's HTML: first-party fetches first (Wikipedia REST for /wiki/ titles, then direct CORS), and
// only then the fixed list of public CORS gateways (raw HTML first, then Jina Reader fallback so any public
// site loads even when raw CORS proxies rate-limit or require keys). Also falls back to http:// on TLS-less
// legacy hosts (e.g. info.cern.ch) when https:// fails.
async function runAttempt(a, u, signal, onPartial) {
  const onChunk = onPartial
    ? (partial, received, total) => {
        if (a.kind === "jina") {
          if (isJinaErrorEnvelope(partial)) return;
          onPartial({
            html: jinaReaderToHtml(partial, a.pageUrl || u.href),
            via: a.via,
            themed: true,
            effectiveUrl: a.downgradedUrl || null,
            received,
            total,
          });
        } else {
          onPartial({
            html: stripScriptsForPartial(partial),
            via: a.via,
            themed: false,
            effectiveUrl: null,
            received,
            total,
          });
        }
      }
    : null;
  const wrapPlain = a.kind !== "jina" && !/\.aml(?:\?|#|$)/i.test(a.pageUrl || u.href);
  const raw = await fetchTextStream(a.url, signal, a.ms, a.opts || {}, onChunk, wrapPlain);
  if (a.kind === "jina") {
    if (isJinaErrorEnvelope(raw)) throw new Error("upstream TLS/connection error");
    return { html: jinaReaderToHtml(raw, a.pageUrl || u.href), via: a.via, themed: true, effectiveUrl: a.downgradedUrl || null };
  }
  return { html: raw, via: a.via, themed: false, effectiveUrl: null };
}

// Fetch a page with progressive streaming: try first-party CORS (Wikipedia REST / direct) first, then race
// public CORS gateways in parallel so a stalled gateway never blocks the page for seconds.
async function fetchUrlHtml(rawUrl, signal, onPartial = null) {
  const u = new URL(rawUrl);
  const directAttempts = [];
  const wiki = wikipediaRestUrl(u);
  if (wiki) directAttempts.push({ via: "wikipedia-rest", kind: "raw", url: wiki, ms: DIRECT_TIMEOUT_MS, opts: { mode: "cors" } });
  directAttempts.push({ via: "direct", kind: "raw", url: u.href, ms: DIRECT_TIMEOUT_MS, opts: { mode: "cors" } });

  let lastErr = null;
  for (const a of directAttempts) {
    if (signal && signal.aborted) throw new DOMException("aborted", "AbortError");
    try {
      return await runAttempt(a, u, signal, onPartial);
    } catch (err) {
      if (signal && signal.aborted) throw err;
      lastErr = err;
    }
  }

  // Parallel proxy race: start raw HTML proxy and Jina Reader together; first winner streams immediately.
  const proxyAttempts = [];
  for (const p of PROXIES) {
    proxyAttempts.push({
      via: `proxy:${p.name}`,
      kind: p.kind,
      url: p.wrap(u.href),
      pageUrl: u.href,
      ms: p.kind === "jina" ? READER_TIMEOUT_MS : PROXY_TIMEOUT_MS,
    });
  }
  // Explicit HTTP-only fallback strictly for known TLS-less historical host info.cern.ch;
  // never silently downgrade arbitrary HTTPS URLs, and surface the http:// URL honestly in the omnibox.
  if (u.protocol === "https:" && u.hostname.toLowerCase() === "info.cern.ch") {
    const httpHref = "http://" + u.href.slice(8);
    proxyAttempts.push({
      via: "proxy:jina-reader",
      kind: "jina",
      url: `https://r.jina.ai/${httpHref}`,
      pageUrl: httpHref,
      downgradedUrl: httpHref,
      ms: READER_TIMEOUT_MS,
    });
  }

  if (proxyAttempts.length === 0) {
    throw lastErr || new Error("network error");
  }

  return raceProxyAttempts(proxyAttempts, (a, sig, emit) => runAttempt(a, u, sig, emit), onPartial, signal, lastErr);
}

// Race proxy attempts in parallel. `start(attempt, signal, emit)` returns a promise of the page; `emit` forwards
// a partial render. The first attempt to stream a partial claims the screen, and while it runs only its own
// result is used: a sibling that finishes first (Jina reader mode against raw HTML, or the reverse) is held
// back instead of replacing the page the user is already reading, and is used only if the claimed stream
// then fails. With no partial on screen the first finished attempt wins; the error of the last failure is
// reported once every attempt has failed.
export function raceProxyAttempts(attempts, start, onPartial, signal, lastErr = null) {
  let claimed = null;
  let settled = false;
  const ctls = attempts.map(() => new AbortController());
  const held = new Map();
  let onParentAbort = null;
  return new Promise((resolve, reject) => {
    const finish = (fn, v) => {
      if (settled) return;
      settled = true;
      ctls.forEach((c) => c.abort());
      if (signal) signal.removeEventListener("abort", onParentAbort);
      fn(v);
    };
    onParentAbort = () => finish(reject, new DOMException("aborted", "AbortError"));
    if (signal) {
      if (signal.aborted) { onParentAbort(); return; }
      signal.addEventListener("abort", onParentAbort, { once: true });
    }
    let remaining = attempts.length;
    let errOut = lastErr;
    attempts.forEach((a, idx) => {
      const emit = onPartial
        ? (info) => {
            if (settled) return;
            if (claimed === null) claimed = idx;
            if (claimed === idx) onPartial(info);
          }
        : null;
      start(a, ctls[idx].signal, emit).then(
        (res) => {
          if (settled) return;
          if (claimed !== null && claimed !== idx) { held.set(idx, res); return; }
          finish(resolve, res);
        },
        (err) => {
          if (settled) return;
          errOut = err;
          remaining--;
          if (claimed === idx) {
            claimed = null;
            const next = held.values().next();
            if (!next.done) { finish(resolve, next.value); return; }
          }
          if (remaining === 0) finish(reject, errOut || new Error("network error"));
        },
      );
    });
  });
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
  const scroller = $("scroller");
  const scrollSpacer = $("scroll-spacer");
  const progBar = progress.querySelector(".bar");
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

  const fontFiles = [
    `./fonts/sans.ttf?v=${ASSET_VER}`,
    `./fonts/bold.ttf?v=${ASSET_VER}`,
    `./fonts/mono.ttf?v=${ASSET_VER}`,
  ];
  const getBuf = (u) => fetch(u).then((r) => (r.ok ? r.arrayBuffer() : null)).catch(() => null);
  const [wasmBuf, ...fontBufs] = await Promise.all([getBuf(`./alien_browser.wasm?v=${ASSET_VER}`), ...fontFiles.map(getBuf)]);
  if (!wasmBuf) {
    bootMsg.textContent = "Could not load ./alien_browser.wasm";
    return;
  }
  const wasmModule = await WebAssembly.compile(wasmBuf);
  const fontBytes = fontBufs.map((buf) => (buf ? new Uint8Array(buf) : null));
  let fontsLoaded = 0;

  // Instantiate the module and load the TrueType fonts (glyphs are rasterized lazily on first paint).
  async function startWasm() {
    const inst = await WebAssembly.instantiate(wasmModule, {});
    const w = new AlienWasm(inst.exports);
    let n = 0;
    fontBytes.forEach((bytes, slot) => {
      if (!bytes) return;
      const rc = w.withStrings([bytes], ([p, len]) => Number(w.e.browser_load_font(BigInt(slot), p.v, len)));
      if (rc === 0) n++;
    });
    fontsLoaded = n;
    w.onFatal = () => scheduleRecycle(true);
    return w;
  }

  let W = await startWasm();
  let recycling = null;
  let recycledFor = null;

  // Move to a fresh instance (bounded memory after very large pages or an out-of-memory error) and repaint the
  // current document there. Each document triggers at most one recycle, so a page that is too large even for a
  // fresh instance cannot loop.
  function scheduleRecycle(force) {
    if (recycling || (!force && W.memoryBytes() < RECYCLE_BYTES)) return;
    if (recycledFor && recycledFor === S.doc) return;
    recycledFor = S.doc;
    recycling = startWasm()
      .then((w) => {
        W = w;
        if (S.doc) renderDoc();
      })
      .catch((e) => console.error(e))
      .finally(() => {
        recycling = null;
      });
  }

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

  function setProgress(pct) {
    if (progBar) progBar.style.width = `${clamp(pct, 0, 100)}%`;
  }

  function setLoading(on) {
    document.body.classList.toggle("loading", on);
    btnReload.title = on ? "Stop" : "Reload";
    btnReload.setAttribute("aria-label", on ? "Stop" : "Reload");
    if (!on) {
      setProgress(100);
      progress.classList.add("done");
      setTimeout(() => {
        progress.classList.remove("done");
        if (!document.body.classList.contains("loading")) setProgress(0);
      }, 450);
    } else {
      progress.classList.remove("done");
      setProgress(12);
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

  function syncScrollHeight() {
    const h = Math.max(S.cssH, S.contentH);
    scrollSpacer.style.height = `${h}px`;
  }

  // ----- painting -----

  function blit() {
    const { w, h } = S.phys;
    ctx.putImageData(W.frameImage(w, h), 0, 0);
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
      const dark = (d.themed || base.startsWith("aml:")) && prefersDark() ? 1 : 0;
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
    syncScrollHeight();
    finishFrame(r, need, t0);
    scheduleRecycle(false);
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
    if (Math.round(scroller.scrollTop) !== ny) scroller.scrollTop = ny;
    if (ny === S.scrollY) return;
    S.scrollY = ny;
    requestPaint();
  }

  // ----- viewport sizing (exact physical pixels) -----

  function resize() {
    // Clamp to the 4096 CSS px the Wasm layout accepts so host and guest agree on frame dimensions.
    const cssW = clamp(Math.floor(scroller.clientWidth || viewport.clientWidth), 1, 4096);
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
        syncScrollHeight();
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
    syncScrollHeight();
    scroller.scrollTop = scrollY;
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
    let pushed = false;
    const commit = (doc) => {
      if (seq !== S.navSeq) return;
      if (push && prev && !pushed) {
        S.back.push(prev);
        S.fwd = [];
        pushed = true;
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
      const onPartial = ({ html, via, themed, effectiveUrl, received, total }) => {
        if (ctl.signal.aborted || seq !== S.navSeq) return;
        const pct = total > 0 ? 18 + Math.min(72, Math.round((received / total) * 72)) : Math.min(86, 18 + Math.round(Math.log2(1 + received / 1024) * 11));
        setProgress(pct);
        badge.textContent = `${Math.max(1, Math.round(received / 1024))} KB…`;
        const finalUrl = effectiveUrl || canonical;
        const remoteAml = /\.aml(?:\?|#|$)/i.test(finalUrl) && isAmlSource(html);
        if (remoteAml) return;
        const pdoc = { kind: "html", url: finalUrl, src: html, title: "", via, themed: !!themed, streaming: true };
        if (!pushed) {
          if (push && prev) {
            S.back.push(prev);
            S.fwd = [];
          }
          pushed = true;
          updateNavButtons();
          show(pdoc, 0, 0);
        } else {
          S.doc = pdoc;
          setUrlBar(pdoc.url, pdoc.via);
          renderDoc();
        }
      };
      const { html, via, themed, effectiveUrl } = await fetchUrlHtml(canonical, ctl.signal, onPartial);
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      const finalUrl = effectiveUrl || canonical;
      const remoteAml = /\.aml(?:\?|#|$)/i.test(finalUrl) && isAmlSource(html);
      const finalDoc = { kind: remoteAml ? "aml" : "html", url: finalUrl, src: html, title: "", via, themed: !!themed, fetchMs: performance.now() - t0 };
      if (pushed) {
        const keepY = S.scrollY;
        S.doc = finalDoc;
        setUrlBar(finalDoc.url, finalDoc.via);
        renderDoc();
        if (keepY) scrollTo(keepY);
        if (!drawerMarkup.hidden) syncMarkup(true);
      } else {
        commit(finalDoc);
      }
    } catch (err) {
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      commit({ kind: "html", url: canonical, title: "Can't reach this page", via: "error", themed: true,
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
        syncScrollHeight();
        const maxY = Math.max(0, S.contentH - S.cssH);
        if (S.scrollY > maxY) {
          S.scrollY = maxY;
          scroller.scrollTop = maxY;
        }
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

  // Native UIScrollView / browser scroll container drives 120Hz iOS momentum, rubber-band bounce,
  // tap-status-bar-to-top, and desktop trackpad/wheel inertia; Wasm repaints the sticky canvas on scroll.
  scroller.addEventListener("scroll", () => {
    const max = Math.max(0, S.contentH - S.cssH);
    const ny = Math.round(clamp(scroller.scrollTop, 0, max));
    if (ny !== S.scrollY) {
      S.scrollY = ny;
      requestPaint();
    }
  }, { passive: true });

  canvas.addEventListener("click", (ev) => {
    const p = localPoint(ev);
    click(p.x, p.y);
  });

  canvas.addEventListener("pointermove", (ev) => {
    if (ev.pointerType !== "mouse") return;
    const p = localPoint(ev);
    if (!S.hoverQueued) {
      requestAnimationFrame(() => {
        const q = S.hoverQueued;
        S.hoverQueued = null;
        if (q) hover(q.x, q.y);
      });
    }
    S.hoverQueued = p;
  });

  canvas.addEventListener("pointerleave", () => {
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

// Boot only in a page, so tests can import the pure helpers above.
if (typeof document !== "undefined") {
  boot().catch((e) => {
    const el = document.getElementById("boot-msg");
    if (el) el.textContent = `Boot error: ${e && e.message ? e.message : e}`;
    console.error(e);
  });
}
