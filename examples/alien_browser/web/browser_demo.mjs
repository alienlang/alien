// examples/alien_browser/web/browser_demo.mjs
// Zero-server AlienBrowser shell: a minimal real-browser chrome around a full-bleed native-HiDPI <canvas>
// painted by alien_browser.wasm (0 imports). HTML+CSS+JS and AML are parsed, laid out, scripted and
// rasterized inside Wasm with TrueType fonts; scrolling, hovering and clicking reuse the cached page.
// V10 adds a Zero-Cap PDF viewer (URL + drag-and-drop + about:pdf), Pure-Alien WAV PCM audio player
// (about:audio + <audio>), live hover cursor/URL preview, drag-to-select copy, and AlienOS Shield telemetry.

const TE = new TextEncoder();
const TD = new TextDecoder();

const MAX_DOC_BYTES = 4 * 1024 * 1024; // matches max-doc-bytes in browser_wasm.aln
const MAX_PDF_BYTES = 4 * 1024 * 1024;
const MAX_WAV_BYTES = 8 * 1024 * 1024;
const MAX_AML_BYTES = 2 * 1024 * 1024;
const AML_MAX_SCROLL = 2400;
const LIVE_DEBOUNCE_MS = 80;
const ASSET_VER = "18.0";

// Pure V18 complete Unicode Bidi_Control stripper for trusted chrome text (Contract #86 / Trojan Source defense).
const V18_BIDI_CTL_RE = /[\u061C\u200E\u200F\u202A-\u202E\u2066-\u2069]/g;
export function stripChromeBidi(s) {
  return typeof s === "string" ? s.replace(V18_BIDI_CTL_RE, "") : "";
}

// Pure V18 page-input dispatch barrier (Contract #90): blocks input while host blit, resize, nav, or modal is active.
export function canDispatchPageInput(state) {
  if (!state) return false;
  return Boolean(
    state.hasFrame &&
    state.frameInteractive !== false &&
    (state.presentedFrameId | 0) > 0 &&
    !state.blitInFlight &&
    !state.resizeInFlight &&
    !state.nav &&
    !state.navPending &&
    !state.modalOpen
  );
}

// Validate Wasm binary memory ceiling: requires EXACTLY 1 declared memory with max <= maxPages and optional no-EH.
export function validateWasmMemoryCeiling(buf, maxPages = 1024, requireNoEh = true) {
  if (!buf || buf.byteLength < 8) return false;
  const b = buf instanceof Uint8Array ? buf : new Uint8Array(buf);
  let p = 8, memCount = 0, memMax = -1, hasTag = false;
  const u = () => { let r = 0, s = 0; while (p < b.length) { const c = b[p++]; r |= (c & 127) << s; if (!(c & 128)) return r; s += 7; } return -1; };
  while (p < b.length) {
    const id = b[p++], sz = u();
    if (sz < 0 || p + sz > b.length) return false;
    const end = p + sz;
    if (id === 13) hasTag = true;
    if (id === 5) {
      const cnt = u();
      memCount += cnt;
      if (cnt === 1) { const fl = u(); u(); if (fl & 1) memMax = u(); }
    }
    p = end;
  }
  return memCount === 1 && memMax > 0 && memMax <= maxPages && (!requireNoEh || !hasTag);
}

// Pure V18 two-phase atomic host+renderer PresentedFrame commit helper (Contract #90):
// prepare_commit_frame(fid) -> host blitFn() -> finalize_commit_frame(fid); aborts & fails closed on any error.
export function atomicHostCommitFrame(wasmInst, fid, blitFn) {
  const id = fid | 0;
  const e = wasmInst && wasmInst.e;
  const hasPrep = Boolean(e && typeof e.browser_web_prepare_commit_frame === "function");
  const hasFin = Boolean(e && typeof e.browser_web_finalize_commit_frame === "function");
  const hasAbort = Boolean(e && typeof e.browser_web_abort_frame === "function");
  if (hasPrep && id > 0) {
    let ok = 0;
    try { ok = Number(e.browser_web_prepare_commit_frame(BigInt(id))); } catch { ok = 0; }
    if (ok !== 1) {
      if (hasAbort) { try { e.browser_web_abort_frame(BigInt(id)); } catch {} }
      return false;
    }
  }
  try {
    blitFn();
  } catch {
    if (hasAbort && id > 0) { try { e.browser_web_abort_frame(BigInt(id)); } catch {} }
    return false;
  }
  if (hasFin && id > 0) {
    let ok = 0;
    try { ok = Number(e.browser_web_finalize_commit_frame(BigInt(id))); } catch { ok = 0; }
    if (ok !== 1) {
      if (hasAbort) { try { e.browser_web_abort_frame(BigInt(id)); } catch {} }
      return false;
    }
  }
  return true;
}

// Pure V17 device-pixel inverse mapping with ancestor-clipped viewport bounds (§12.2.1).
export function localDevPointFromRect(clientX, clientY, rect, backingW, backingH, zoom = 1) {
  const rawW = Number(rect && rect.width);
  const rawH = Number(rect && rect.height);
  const rw = rawW > 0 ? rawW : 1;
  const rh = rawH > 0 ? rawH : 1;
  const bw = Math.max(1, backingW | 0);
  const bh = Math.max(1, backingH | 0);
  const rx = (clientX - (Number(rect && rect.left) || 0));
  const ry = (clientY - (Number(rect && rect.top) || 0));
  const inside = rawW > 0 && rawH > 0 && rx >= 0 && rx < rw && ry >= 0 && ry < rh;
  const ix = Math.max(0, Math.min(bw - 1, Math.floor((rx * bw) / rw)));
  const iy = Math.max(0, Math.min(bh - 1, Math.floor((ry * bh) / rh)));
  const z = Number(zoom) > 0 ? Number(zoom) : 1;
  return { ix, iy, x: Math.floor(rx / z), y: Math.floor(ry / z), inside };
}

// Pure V17 same-origin HTTPS form-submit / autofill barrier (§12.4.2 / Contract #78).
export function v17SameOriginHttpsBarrier(docUrl, actionUrl, tupleMatch = true) {
  if (!tupleMatch) return false;
  try {
    const du = new URL(docUrl);
    const au = new URL(actionUrl || docUrl, du);
    return du.protocol === "https:" && au.protocol === "https:" && du.origin === au.origin;
  } catch {
    return false;
  }
}

// Pure V17 one-shot click token admission gate (§12.2.4).
export function v17CheckClickToken(token, nowMs, curNavSeq, curInc) {
  if (!token || token.consumed) return false;
  const now = Number(nowMs);
  const dl = Number(token.deadlineMs);
  if (!Number.isFinite(now) || !Number.isFinite(dl) || now > dl) return false;
  if (token.navSeq !== curNavSeq || token.inc !== curInc) return false;
  token.consumed = true;
  return true;
}
const WAL_STORAGE_KEY = "alien_browser_adml_wal_v1";
const WAL_SALT = "ABRWAL11";
const ZOOM_MIN = 0.75;
const ZOOM_MAX = 2.0;
const ZOOM_STEP = 0.1;
const MAX_TABS = 12;
const SUB_MAX_CSS = 6; // external stylesheets fetched per page (Wasm admits <= 8, <= 512 KiB total)
const SUB_MAX_IMGS = 16; // images fetched per page (Wasm admits <= 24, <= 4,194,304 px total)
const SUB_CONCURRENCY = 4;
const SUB_DIRECT_MS = 4000;
const SUB_PROXY_MS = 6000;
const SUB_CSS_BYTES = 512 * 1024;
const SUB_IMG_BYTES = 8 * 1024 * 1024;
const SUB_IMG_MAX_SIDE = 1024; // host transcodes JPEG (and anything Wasm rejects) to PNG at most this large
const SUB_PAINT_MS = 140;
const INPUT_PAINT_MS = 90;
const FIND_DEBOUNCE_MS = 60;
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

// Mirror of w17/v17-viewport-desc in browser_wasm_web.aln: largest dq in [8, clamp(dprQ4, 8, 64)]
// satisfying ceil(vw*dq/16) <= 2560 and ceil(vh*dq/16) <= 1600.
function effDprQ4(vw, vh, dprQ4) {
  const w = clamp(vw | 0, 1, 5120);
  const h = clamp(vh | 0, 1, 3200);
  let dq = clamp(dprQ4 | 0, 8, 64);
  while (dq >= 8 && (Math.ceil((w * dq) / 16) > 2560 || Math.ceil((h * dq) / 16) > 1600)) dq--;
  return Math.max(8, dq);
}

// Mirror of w17/v17-viewport-desc backing dims (ceiling division matching Wasm).
function physDims(vw, vh, dprQ4) {
  const w = clamp(vw | 0, 1, 5120);
  const h = clamp(vh | 0, 1, 3200);
  const dq = effDprQ4(w, h, dprQ4);
  return {
    w: clamp(Math.ceil((w * dq) / 16), 1, 2560),
    h: clamp(Math.ceil((h * dq) / 16), 1, 1600),
  };
}

function escapeHtml(s) {
  return String(s).replace(/[&<>"']/g, (c) => ({ "&": "&amp;", "<": "&lt;", ">": "&gt;", '"': "&quot;", "'": "&#39;" })[c]);
}

function bytesToBase64(bytes) {
  let bin = "";
  for (let i = 0; i < bytes.length; i += 4096) {
    bin += String.fromCharCode(...bytes.subarray(i, Math.min(bytes.length, i + 4096)));
  }
  return btoa(bin);
}

function base64ToBytes(b64) {
  const bin = atob(b64);
  const out = new Uint8Array(bin.length);
  for (let i = 0; i < bin.length; i++) out[i] = bin.charCodeAt(i);
  return out;
}

function isAmlSource(src) {
  return /^\s*(;[^\n]*\n\s*)*\(/.test(src);
}

function prefersDark() {
  if (typeof document !== "undefined" && document.documentElement) {
    const forced = document.documentElement.dataset && document.documentElement.dataset.theme;
    if (forced === "dark") return true;
    if (forced === "light") return false;
  }
  return typeof window !== "undefined" && !!(window.matchMedia && window.matchMedia("(prefers-color-scheme: dark)").matches);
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

export function isPdfBytes(bytes) {
  return !!(bytes && bytes.length >= 5 && bytes[0] === 0x25 && bytes[1] === 0x50 &&
    bytes[2] === 0x44 && bytes[3] === 0x46 && bytes[4] === 0x2d);
}

export function isPdfUrlOrType(url, type) {
  return /application\/pdf/i.test(type || "") || /\.pdf(?:\?|#|$)/i.test(url || "");
}

// Minimal valid %PDF-1.4 document with Title, readable text lines, and a safe HTTPS link for `about:pdf`.
function buildSamplePdfBytes() {
  const stream = [
    "BT /F1 14 Tf 40 720 Td",
    "(AlienBrowser V10 Zero-Cap PDF Viewer) Tj 0 -24 Td",
    "(Parsed and rendered 100% inside alien_browser.wasm with 0 Wasm imports.) Tj 0 -20 Td",
    "(No browser PDF plugin, no JavaScript execution, <= 4 MiB / <= 32 pages.) Tj 0 -20 Td",
    "(Drag and drop any local .pdf file onto the viewport to inspect it safely.) Tj 0 -24 Td",
    "(Safe link: https://example.com/) Tj",
    "ET",
  ].join("\n");
  const objs = [
    "1 0 obj\n<< /Type /Catalog /Pages 2 0 R >>\nendobj\n",
    "2 0 obj\n<< /Type /Pages /Kids [3 0 R] /Count 1 >>\nendobj\n",
    "3 0 obj\n<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] /Contents 4 0 R /Resources << /Font << /F1 5 0 R >> >> >>\nendobj\n",
    `4 0 obj\n<< /Length ${stream.length} >>\nstream\n${stream}\nendstream\nendobj\n`,
    "5 0 obj\n<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>\nendobj\n",
    "6 0 obj\n<< /Title (AlienBrowser V10 Zero-Cap PDF) >>\nendobj\n",
  ];
  let out = "%PDF-1.4\n";
  const offs = [0];
  for (const o of objs) {
    offs.push(out.length);
    out += o;
  }
  const xrefPos = out.length;
  out += `xref\n0 ${objs.length + 1}\n0000000000 65535 f \n`;
  for (let i = 1; i < offs.length; i++) out += `${String(offs[i]).padStart(10, "0")} 00000 n \n`;
  out += `trailer\n<< /Size ${objs.length + 1} /Root 1 0 R /Info 6 0 R >>\nstartxref\n${xrefPos}\n%%EOF\n`;
  return TE.encode(out);
}

// Synthesize a clean 1.2s 22050 Hz 16-bit mono PCM WAV (C-major + 440 Hz chime) for `about:audio`.
function buildDemoWavBytes() {
  const rate = 22050;
  const frames = Math.floor(rate * 1.2);
  const dataBytes = frames * 2;
  const buf = new ArrayBuffer(44 + dataBytes);
  const dv = new DataView(buf);
  const u8 = new Uint8Array(buf);
  const putStr = (off, s) => { for (let i = 0; i < s.length; i++) u8[off + i] = s.charCodeAt(i); };
  putStr(0, "RIFF");
  dv.setUint32(4, 36 + dataBytes, true);
  putStr(8, "WAVE");
  putStr(12, "fmt ");
  dv.setUint32(16, 16, true);
  dv.setUint16(20, 1, true); // PCM
  dv.setUint16(22, 1, true); // mono
  dv.setUint32(24, rate, true);
  dv.setUint32(28, rate * 2, true);
  dv.setUint16(32, 2, true);
  dv.setUint16(34, 16, true);
  putStr(36, "data");
  dv.setUint32(40, dataBytes, true);
  const freqs = [261.63, 329.63, 392.0, 440.0];
  for (let i = 0; i < frames; i++) {
    const t = i / rate;
    const env = Math.min(1, t / 0.03) * Math.exp(-2.2 * t);
    let s = 0;
    for (const f of freqs) s += Math.sin(2 * Math.PI * f * t);
    const v = Math.max(-32767, Math.min(32767, Math.round((s / freqs.length) * env * 22000)));
    dv.setInt16(44 + i * 2, v, true);
  }
  return u8;
}

// ---------------------------------------------------------------------------
// Built-in pages (instant, zero network)
// ---------------------------------------------------------------------------

function themeColors() {
  return prefersDark()
    ? {
        bg: "#071117", fg: "#e8faf6", muted: "#86b4ae", card: "#0d1e27", cardAlt: "#102632",
        border: "#193644", accent: "#2dd4bf", btn: "#0f766e", btnBdr: "#5eead4",
        heroGrad: "linear-gradient(135deg, #0a2a35, #0e4d50, #0c3547)", heroBdr: "#14b8a6",
        heroSub: "#99f6e4", heroInputBg: "#050d12", heroInputFg: "#f0fdfa",
        cTeal: "#2dd4bf", cGreen: "#34d399", cCyan: "#22d3ee", cAmber: "#fbbf24"
      }
    : {
        bg: "#f4fbfa", fg: "#0c2026", muted: "#3f6368", card: "#ffffff", cardAlt: "#edf7f5",
        border: "#c5dfd9", accent: "#0f766e", btn: "#0f766e", btnBdr: "#5eead4",
        heroGrad: "linear-gradient(135deg, #0f766e, #0e7490, #115e59)", heroBdr: "#0d9488",
        heroSub: "#ccfbf1", heroInputBg: "#ffffff", heroInputFg: "#0c2026",
        cTeal: "#0f766e", cGreen: "#047857", cCyan: "#0e7490", cAmber: "#9a3412"
      };
}

export function homeHtml() {
  const c = themeColors();
  const demoTile = (href, name, note, strip) =>
    `<a class="tile demo" style="border-left: 3px solid ${strip}" href="${href}"><b>${name}</b><span>${note}</span></a>`;
  const link = (href, name, note) =>
    `<a class="tile" href="${href}"><b>${name}</b><span>${note}</span></a>`;
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>AlienBrowser</title>
<style>
body { margin: 0; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.5; }
main { max-width: 780px; margin: 0 auto; padding: 28px 24px 56px; }
.hero { background: ${c.heroGrad}; border: 1px solid ${c.heroBdr}; border-radius: 14px; padding: 24px 24px 22px; margin-bottom: 18px; }
.kicker { display: inline-block; font-family: monospace; font-size: 12px; font-weight: bold; color: #ccfbf1; background: #072630; border: 1px solid #2dd4bf; border-radius: 999px; padding: 3px 10px; margin-bottom: 10px; }
.hero h1 { font-size: 34px; line-height: 1.15; margin: 0 0 8px; font-weight: bold; color: #ffffff; }
.hero p.lead { color: ${c.heroSub}; font-size: 16px; margin: 0 0 18px; }
.search { margin: 0; }
.search input, .search select { padding: 10px 12px; border: 1px solid #2dd4bf; border-radius: 10px; background: ${c.heroInputBg}; color: ${c.heroInputFg}; font-size: 15px; margin-right: 8px; }
.search input { width: 320px; }
.search select { width: 150px; }
.search button { background: ${c.btn}; color: #ffffff; border: 1px solid ${c.btnBdr}; border-radius: 10px; padding: 10px 20px; font-size: 15px; font-weight: bold; }
.stats { display: grid; grid-template-columns: repeat(auto-fit, minmax(140px, 1fr)); gap: 10px; margin: 0 0 24px; }
.stat { padding: 12px 14px; background: ${c.card}; border: 1px solid ${c.border}; border-radius: 10px; }
.stat b { display: block; font-family: monospace; font-size: 18px; color: ${c.fg}; margin-bottom: 2px; }
.stat span { display: block; font-size: 12px; color: ${c.muted}; }
h2 { font-size: 15px; text-transform: uppercase; letter-spacing: 0.8px; color: ${c.muted}; margin: 24px 0 10px; font-family: monospace; }
.grid2 { display: grid; grid-template-columns: repeat(2, 1fr); gap: 12px; }
.grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(210px, 1fr)); gap: 12px; }
.grid4 { display: grid; grid-template-columns: repeat(4, 1fr); gap: 10px; }
.tile { display: block; padding: 14px 16px; background: ${c.card}; border: 1px solid ${c.border}; border-radius: 10px; color: ${c.fg}; text-decoration: none; }
.tile b { display: block; color: ${c.accent}; font-size: 15px; margin-bottom: 3px; }
.tile span { display: block; color: ${c.muted}; font-size: 13px; }
.cell { padding: 13px 10px; border-radius: 10px; color: #ffffff; text-align: center; font-weight: bold; font-family: monospace; font-size: 14px; }
details { padding: 14px 16px; background: ${c.card}; border: 1px solid ${c.border}; border-radius: 10px; margin: 18px 0 0; }
summary { font-weight: bold; color: ${c.accent}; cursor: pointer; font-size: 15px; }
.lab-stage { position: relative; padding: 14px 16px; background: ${c.cardAlt}; border: 1px solid ${c.border}; border-radius: 10px; margin: 12px 0 0; }
.lab-badge { position: absolute; top: 10px; right: 12px; z-index: 5; background: #0f766e; color: #ffffff; padding: 3px 10px; border-radius: 999px; font-size: 12px; font-weight: bold; font-family: monospace; }
textarea { width: 100%; padding: 8px 10px; border: 1px solid ${c.border}; border-radius: 8px; background: ${c.bg}; color: ${c.fg}; font-family: monospace; font-size: 13px; margin-top: 6px; }
code { font-family: monospace; font-size: 13px; color: ${c.accent}; }
footer { color: ${c.muted}; font-size: 13px; margin-top: 28px; text-align: center; }
</style>
</head>
<body>
<main>
<div class="hero">
<div class="kicker">(( )) ALIEN BROWSER</div>
<h1>Native speed, verified by math.</h1>
<p class="lead">Memory-safe HTML5, CSS5, BiDi &amp; ES6 engine compiled to sub-425 KiB zero-import WebAssembly.</p>
<form class="search" action="https://lite.duckduckgo.com/lite/">
<input name="q" id="home-q" placeholder="Search the web or enter any URL">
<select name="kl" id="home-preset">
<option value="">Web Search</option>
<option value="us-en">DuckDuckGo US</option>
<option value="wt-wt">Global</option>
</select>
<button type="submit">Search</button>
</form>
</div>
<div class="stats">
<div class="stat" style="border-left: 3px solid ${c.cTeal}"><b>419 KiB</b><span>Cold Wasm32</span></div>
<div class="stat" style="border-left: 3px solid ${c.cGreen}"><b>0 Imports</b><span>Zero-Cap Sandbox</span></div>
<div class="stat" style="border-left: 3px solid ${c.cCyan}"><b>850 Proofs</b><span>Lean 4 Verified</span></div>
<div class="stat" style="border-left: 3px solid ${c.cAmber}"><b>19x Faster</b><span>Cold Launch</span></div>
</div>
<h2>Interactive Demos</h2>
<div class="grid2">
${demoTile("aml://html-js-demo", "Interactive JS-DOM", "Lazy JS engine, Promise, RegExp, live DOM updates", c.cTeal)}
${demoTile("aml://aml-demo", "Native AML Reactive", "Pure S-expression UI with zero ambient authority", c.cGreen)}
${demoTile("about:audio", "Zero-Trust Audio", "Pure-Alien WAV PCM decoding inside Wasm32", c.cCyan)}
${demoTile("about:pdf", "Zero-Cap PDF Viewer", "Lazy media codec parsing untrusted PDFs safely", c.cAmber)}
</div>
<h2>Explore the Web</h2>
<div class="grid">
${link("https://example.com/", "example.com", "Classic minimal web standard")}
${link("http://info.cern.ch/hypertext/WWW/TheProject.html", "info.cern.ch", "The first website (1991)")}
${link("https://en.wikipedia.org/wiki/WebAssembly", "Wikipedia: WebAssembly", "Direct REST HTML5 article")}
${link("https://news.ycombinator.com/", "Hacker News", "Fast classic table layout")}
${link("https://text.npr.org/", "text.npr.org", "Clean text-first news edition")}
${link("https://httpbin.org/html", "httpbin.org/html", "Direct CORS HTML5 page")}
</div>
<h2>Rendering Pipeline</h2>
<div class="grid4">
<div class="cell" style="background: #0f766e">Parse</div>
<div class="cell" style="background: #0e7490">Style</div>
<div class="cell" style="background: #1d4ed8">Layout</div>
<div class="cell" style="background: #6d28d9">Paint</div>
</div>
<details>
<summary>Engine Architecture &amp; Live Controls</summary>
<p>Capability-isolated microkernel tabs with <code>850</code> public (<code>871</code> total) Lean 4.36.0 proofs, <code>1,585</code> security checks, <code>20.0M</code> fuzz trials, <code>150</code> corpus pages, crash-atomic AlienFS OPFS A/B persistence, and 4-tier lazy WebAssembly (cold boot loads only <code>alien_browser_web.wasm</code> with a dedicated 64 MiB <code>alien_browser_imgdec.wasm</code> decode sandbox).</p>
<div class="lab-stage">
<div class="lab-badge">Verified</div>
<p><b>Pure CSS Controls</b> (no scripts loaded)</p>
<p>Cold Diet: <progress value="98" max="100"></progress> &nbsp; Shield: <meter value="99" min="0" max="100" low="30" high="70" optimum="98"></meter></p>
<textarea id="v13-notes" name="notes">AlienBrowser V18 script-free start page (419 KiB cold Wasm32, 0 KB ImgDec/JS/Media Wasm loaded).</textarea>
</div>
</details>
<footer>Type any address above, drag-and-drop a <code>.pdf</code>, or open <code>&lt;/&gt;</code> to edit live.</footer>
</main>
</body>
</html>`;
}

function audioDemoHtml() {
  const c = themeColors();
  return `<!doctype html>
<html lang="en">
<head>
<meta charset="utf-8">
<title>Zero-Trust WAV Audio</title>
<style>
body { margin: 0; padding: 48px 24px; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.55; }
main { max-width: 680px; margin: 0 auto; }
h1 { font-size: 32px; margin: 0 0 12px; }
p { color: ${c.muted}; }
.card { padding: 16px; background: ${c.card}; border: 1px solid ${c.border}; border-left: 3px solid ${c.accent}; border-radius: 10px; margin: 16px 0; }
code { font-family: monospace; font-size: 14px; color: ${c.accent}; }
a { color: ${c.accent}; }
</style>
</head>
<body>
<main>
<h1>Zero-Trust WAV PCM Player</h1>
<p>The synthesized 440 Hz + C-major chord WAV buffer below is decoded strictly inside <code>alien_browser_media.wasm</code> with zero browser codec parsing.</p>
<div class="card">
<p><b>Verified Audio Pipeline:</b> Untrusted WAV bytes -&gt; Lean-verified bounds (&lt;= 8 MiB, 8-96 kHz, 1-2 ch, &lt;= 4.8M frames) -&gt; contiguous s16le PCM -&gt; minimal WebAudio playback.</p>
<p>Use the player pill at the bottom of the viewport to play or pause the decoded stream.</p>
</div>
<p><a href="aml://home">Back to Home</a> &middot; <a href="about:pdf">Try Zero-Cap PDF Viewer</a></p>
</main>
</body>
</html>`;
}

function htmlJsDemo() {
  const c = themeColors();
  return `<!doctype html>
<html>
<head>
<title>Interactive JS-DOM Demo</title>
<style>
body { margin: 0; padding: 36px 24px; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.5; }
main { max-width: 700px; margin: 0 auto; }
h1 { font-size: 32px; margin: 0 0 10px; }
p { color: ${c.muted}; }
.row { display: flex; gap: 10px; flex-wrap: wrap; margin: 18px 0; }
button { background: ${c.btn}; color: #ffffff; border: 1px solid ${c.btnBdr}; border-radius: 10px; padding: 10px 16px; font-size: 15px; font-weight: bold; }
#out { padding: 16px; border: 1px solid ${c.border}; border-left: 3px solid ${c.accent}; border-radius: 10px; background: ${c.card}; font-family: monospace; color: ${c.fg}; }
.chips { display: grid; grid-template-columns: repeat(4, 1fr); gap: 8px; margin: 14px 0; }
.chip { display: block; padding: 6px 10px; text-align: center; border-radius: 999px; border: 1px solid ${c.border}; background: ${c.card}; font-family: monospace; font-size: 13px; color: ${c.accent}; }
.active { background: #0f766e; color: #ffffff; border-color: #2dd4bf; }
code { font-family: monospace; color: ${c.accent}; }
a { color: ${c.accent}; }
</style>
</head>
<body>
<main>
<h1>Interactive JS-DOM Demo</h1>
<p>Triggers lazy <code>alien_browser_js.wasm</code> (0 imports) on demand for <code>classList</code>, <code>dataset</code>, <code>querySelectorAll</code>, <code>JSON</code>, <code>setTimeout</code>, and CSP-gated <code>fetch()</code>.</p>
<div class="row">
<button id="a">Toggle classList + dataset</button>
<button id="b">Count .chip elements</button>
<button id="c">Reset</button>
</div>
<div id="out" data-clicks="0">Booting lazy JS-DOM engine...</div>
<div class="chips"><div class="chip">classList</div><div class="chip">dataset</div><div class="chip">setTimeout</div><div class="chip">fetch()</div></div>
<p><a href="aml://home">Back to Home</a></p>
</main>
<script>
var n = 0;
var out = document.getElementById("out");
setTimeout(function() {
  var cfg = JSON.parse('{"tier":"3-tier-lazy","sandbox":"0-imports"}');
  out.textContent = "Ready: " + JSON.stringify(cfg);
}, 0);
document.getElementById("a").addEventListener("click", function() {
  n = n + 1;
  out.classList.toggle("active");
  out.dataset.clicks = String(n);
  out.textContent = "clicks=" + out.dataset.clicks + " active=" + out.classList.contains("active");
  console.log("js-dom toggle n=" + n);
});
document.getElementById("b").addEventListener("click", function() {
  var chips = document.querySelectorAll(".chip");
  out.textContent = "querySelectorAll(.chip) matched " + chips.length + " elements";
});
document.getElementById("c").addEventListener("click", function() {
  n = 0;
  out.classList.remove("active");
  out.dataset.clicks = "0";
  out.textContent = "Reset complete";
});
console.log("html-js-demo ready");
</script>
</body>
</html>`;
}

function amlDemoSrc() {
  const c = themeColors();
  return `(aml 1
  (head
    (title "AML Reactive Demo")
    (caps none)
    (theme
      (token bg ${c.bg})
      (token card ${c.card})
      (token fg ${c.fg})
      (style root (bg @bg) (fg @fg) (pad 24px) (gap 14px))
      (style tile (bg @card) (fg @fg) (pad 16px) (radius 10px) (border 1px ${c.border}))
      (style btn (bg ${c.btn}) (fg #ffffff) (pad 10px) (radius 8px))))
  (state (clicks i64 0))
  (update (on (Inc) (set clicks (+ clicks 1))))
  (view
    (page :style root
      (h1 "AlienBrowser Markup (AML)")
      (p "Pure S-expressions, formally audited, zero ambient authority.")
      (btn :style btn :on-tap (Inc) "Click +1")
      (grid :cols (auto-fit 240px) :gap 12px
        (box :style tile (h2 "Tier 1 Sandbox") (p "Zero network, zero storage, zero auto-fetch."))
        (box :style tile (h2 "Reactive State") (p (bind-text (cat "Clicks: " (int->str clicks)))))))))`;
}

function builtinPage(url) {
  const key = url.replace(/^aml:\/\//, "").replace(/\/+$/, "");
  if (key === "" || key === "home" || key === "newtab") return { kind: "html", src: homeHtml() };
  if (key === "html-js-demo") return { kind: "html", src: htmlJsDemo() };
  if (key === "aml-demo" || key === "dashboard") return { kind: "aml", src: amlDemoSrc() };
  return null;
}

function errorPage(url, heading, detail, code) {
  const c = themeColors();
  // Only offer a retry link for schemes the shell can navigate to (never javascript:, data:, file: and the like).
  const retry = /^(?:https?|aml):/i.test(String(url)) ? `<a class="btn" href="${escapeHtml(url)}">Try again</a>` : "";
  return `<!doctype html><html><head><title>${escapeHtml(heading)}</title><style>
body { margin: 0; padding: 72px 28px; background: ${c.bg}; color: ${c.fg}; font-family: sans-serif; font-size: 16px; line-height: 1.55; }
main { max-width: 600px; margin: 0 auto; }
.card { padding: 20px; background: ${c.card}; border: 1px solid ${c.border}; border-left: 3px solid ${c.accent}; border-radius: 12px; }
h1 { font-size: 28px; margin: 0 0 12px; }
p { color: ${c.muted}; }
code { font-family: monospace; font-size: 14px; color: ${c.accent}; background: ${c.cardAlt}; border: 1px solid ${c.border}; padding: 2px 6px; border-radius: 5px; }
a { color: ${c.accent}; }
a.btn { display: block; max-width: 150px; text-align: center; margin-top: 14px; background: ${c.btn}; color: #ffffff; padding: 10px 18px; border-radius: 10px; text-decoration: none; font-weight: bold; }
</style></head><body><main><div class="card">
<h1>${escapeHtml(heading)}</h1>
<p><b>${escapeHtml(url)}</b></p>
<p>${escapeHtml(detail)}</p>
${code ? `<p><code>${escapeHtml(code)}</code></p>` : ""}
${retry}
<p>Tip: paste any HTML (or AML) into the <code>&lt;/&gt;</code> live markup drawer to render instantly.</p>
<p><a href="aml://home">Open the start page</a></p>
</div></main></body></html>`;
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

export class AlienWasm {
  constructor(exports) {
    this.e = exports;
    this.frame = { ptr: 0, cap: 0 };
    this.json = { ptr: 0, cap: 0 };
    this.pcm = { ptr: 0, cap: 0 };
    this.onFatal = null; // called after an out-of-memory error so the host can move to a fresh instance
    this.img = null; // cached ImageData over the frame buffer (rebuilt when memory grows or the frame moves)
  }

  memoryBytes() {
    return this.e.memory.buffer.byteLength;
  }

  ensure(slot, need) {
    if (slot.cap >= need && slot.ptr) return slot;
    if (slot.ptr) {
      try {
        this.e.alien_wasm_free(slot.ptr, slot.cap);
      } catch {}
    }
    slot.ptr = 0;
    slot.cap = 0;
    const cap = Math.max(need, 64 * 1024);
    let ptr = 0;
    try {
      ptr = this.e.alien_wasm_alloc(cap);
    } catch (err) {
      this.recover(String(err));
      return slot;
    }
    if (!ptr) {
      this.recover("out of memory");
      return slot;
    }
    slot.ptr = ptr;
    slot.cap = cap;
    return slot;
  }

  // Copy bytes into a fresh allocation; returns [ptr, len, allocLen].
  put(bytes) {
    const n = bytes.length;
    const alloc = Math.max(1, n);
    let ptr = 0;
    try {
      ptr = this.e.alien_wasm_alloc(alloc);
    } catch (err) {
      this.recover(String(err));
      throw new Error("alien_wasm_alloc failed");
    }
    if (!ptr) {
      this.recover("out of memory");
      throw new Error("alien_wasm_alloc failed");
    }
    if (n) new Uint8Array(this.e.memory.buffer, ptr, n).set(bytes);
    return [ptr, n, alloc];
  }

  free(a) {
    if (a && a[0]) {
      try {
        this.e.alien_wasm_free(a[0], a[2]);
      } catch {}
    }
  }

  lastError() {
    const raw = Number(this.e.alien_last_error ? this.e.alien_last_error() : 0);
    if (!Number.isFinite(raw) || raw === 0) return "";
    const base = raw >>> 0;
    const buf = this.e.memory.buffer;
    if (base >= buf.byteLength) return "";
    const maxLen = Math.min(4096, buf.byteLength - base);
    const u = new Uint8Array(buf, base, maxLen);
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
    if (!slot.ptr || slot.cap < minCap) return { n: -1, error: "out of memory" };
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
      if (!slot.ptr || slot.cap < need) return { n: -1, error: "out of memory" };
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
    for (const s of [this.frame, this.json, this.pcm]) {
      try {
        if (s && s.ptr) this.e.alien_wasm_free(s.ptr, s.cap);
      } catch {}
    }
    this.frame = { ptr: 0, cap: 0 };
    this.json = { ptr: 0, cap: 0 };
    this.pcm = { ptr: 0, cap: 0 };
    if (this.onFatal && /out of memory/i.test(String(msg))) this.onFatal(msg);
  }

  // Invoke a raw-byte output export (like browser_web_decode_audio_wav_pcm or browser_storage_export_wal)
  // that returns byte length >= 0, -1 on error, or (-1 - need) when a larger output buffer is required.
  callRawBytes(fnName, args, slot, needCap, maxResizeCap = 0) {
    const fn = this.e[fnName];
    if (!fn) return null;
    this.ensure(slot, Math.max(1024, needCap));
    if (!slot.ptr || slot.cap < needCap) return null;
    const big = args.map(toWasmArg);
    let n;
    try {
      n = Number(fn(...big, slot.ptr, BigInt(slot.cap)));
    } catch (err) {
      this.recover(String(err));
      return null;
    }
    if (n < -1 && maxResizeCap > 0) {
      const need = -1 - n;
      if (need > maxResizeCap) return null;
      this.ensure(slot, need);
      if (!slot.ptr || slot.cap < need) return null;
      try {
        n = Number(fn(...big, slot.ptr, BigInt(slot.cap)));
      } catch (err) {
        this.recover(String(err));
        return null;
      }
    }
    if (n < 0 || n > slot.cap) return null;
    const base = slot.ptr >>> 0;
    const buf = this.e.memory.buffer;
    if (base + n > buf.byteLength) return null;
    return new Uint8Array(buf, base, n).slice();
  }

  callJson(fnName, args, retry = true) {
    const r = this.call(fnName, args, this.json, 256 * 1024, retry);
    if (r.n < 0 || r.n > this.json.cap) return null;
    const base = this.json.ptr >>> 0;
    const buf = this.e.memory.buffer;
    if (base + r.n > buf.byteLength) return null;
    try {
      return JSON.parse(TD.decode(new Uint8Array(buf, base, r.n)));
    } catch {
      return null;
    }
  }

  // Run `fn` with byte strings copied into linear memory; each argument is a `[ptr, len]` pair ready to
  // spread into an export call. Allocations are freed afterwards.
  withStrings(strs, fn) {
    const allocs = [];
    try {
      for (const s of strs) allocs.push(this.put(typeof s === "string" ? TE.encode(s) : s));
      return fn(...allocs.map((a) => [new Ptr(a[0]), BigInt(a[1])]));
    } finally {
      for (let i = allocs.length - 1; i >= 0; i--) this.free(allocs[i]);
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

const ANET5_BYOB_VIEW_MAX = 65536;
const ANET5_BYOB_EMPTY_LIMIT = 32;

function probeByobSupport() {
  if (typeof ReadableStream === "undefined" || typeof ReadableStreamBYOBReader === "undefined") return false;
  try {
    const rs = new ReadableStream({ type: "bytes", start(c) { c.close(); } });
    const rd = rs.getReader({ mode: "byob" });
    rd.releaseLock();
    return true;
  } catch {
    return false;
  }
}

const ANET5_BYOB_OK = probeByobSupport();

// Hardened anet-5 CSP connect-src validator (matching examples/alien_os/web_net_bridge.mjs).
export function anet5CspConnectAllowed(targetUrl, baseOrigin = "", cspConnect = "'self'") {
  if (!targetUrl || typeof targetUrl !== "string" || targetUrl.length > 8192) return false;
  for (let i = 0; i < targetUrl.length; i++) {
    const cc = targetUrl.charCodeAt(i);
    if (cc < 32 || cc === 127) return false;
  }
  let parsed;
  try {
    parsed = baseOrigin ? new URL(targetUrl, baseOrigin) : new URL(targetUrl);
  } catch {
    return false;
  }
  if (parsed.protocol !== "https:") return false;
  const host = parsed.hostname.toLowerCase().replace(/^\[|\]$/g, "").replace(/\.+$/, "");
  if (!host || host === "localhost" || host.endsWith(".localhost") ||
      host.endsWith(".local") || host.endsWith(".internal") ||
      /^127\./.test(host) || /^0\./.test(host) || /^10\./.test(host) ||
      /^192\.168\./.test(host) || /^169\.254\./.test(host) ||
      /^172\.(1[6-9]|2\d|3[01])\./.test(host) ||
      /^100\.(6[4-9]|[7-9]\d|1[01]\d|12[0-7])\./.test(host) ||
      host === "::" || host === "::1" ||
      (host.includes(":") && (/^f[cd]/.test(host) || /^fe[89ab]/.test(host) || host.startsWith("::ffff:") || host.includes(":ffff:")))) {
    return false;
  }
  let baseOrig = "";
  try { baseOrig = baseOrigin ? new URL(baseOrigin).origin : ""; } catch { baseOrig = ""; }
  const policyList = String(cspConnect || "'self'").split("\n").map((s) => s.trim()).filter(Boolean);
  if (!policyList.length) return false;
  for (const rawCsp of policyList) {
    const segs = rawCsp.split(";").map((s) => s.trim()).filter(Boolean);
    let connectToks = null;
    let defaultToks = null;
    let hasNamedDir = false;
    for (const seg of segs) {
      const parts = seg.split(/\s+/).filter(Boolean).map((t) => t.toLowerCase());
      if (!parts.length) continue;
      const head = parts[0];
      if (head === "connect-src") {
        hasNamedDir = true;
        if (connectToks === null) connectToks = parts.slice(1);
      } else if (head === "default-src") {
        hasNamedDir = true;
        if (defaultToks === null) defaultToks = parts.slice(1);
      } else if (/^[a-z][a-z0-9-]*-src$/.test(head) || head === "base-uri" || head === "form-action" || head === "frame-ancestors" || head === "sandbox") {
        hasNamedDir = true;
      }
    }
    const tokens = connectToks !== null
      ? connectToks
      : defaultToks !== null
        ? defaultToks
        : !hasNamedDir && segs.length > 0
          ? segs[0].split(/\s+/).filter(Boolean).map((t) => t.toLowerCase())
          : [];
    if (!tokens.length || tokens.includes("'none'")) return false;
    let policyAllowed = false;
    for (const tok of tokens) {
      if (tok === "'self'" && baseOrig && parsed.origin === baseOrig) { policyAllowed = true; break; }
      if (tok === "https:" && parsed.protocol === "https:") { policyAllowed = true; break; }
      if (tok.startsWith("https://")) {
        if (tok.includes("*") || tok.includes("?") || tok.includes("#") || tok.includes("@") || tok.includes("\\")) continue;
        const slashIdx = tok.indexOf("/", 8);
        if (slashIdx !== -1 && slashIdx !== tok.length - 1) continue;
        try {
          const tu = new URL(tok);
          if (tu.protocol !== "https:" || tu.username || tu.password || tu.search || tu.hash) continue;
          if (tu.pathname && tu.pathname !== "/") continue;
          if (tu.origin === parsed.origin) { policyAllowed = true; break; }
        } catch {}
      }
    }
    if (!policyAllowed) return false;
  }
  return true;
}

// Extract Content-Security-Policy directives from `<meta http-equiv="Content-Security-Policy" content="...">`.
function extractMetaCsp(html) {
  if (!html || typeof html !== "string") return "";
  const metas = html.match(/<meta\b[^>]*>/gi);
  if (!metas) return "";
  const policies = [];
  for (const tag of metas) {
    if (!/\bhttp-equiv\s*=\s*(?:"content-security-policy"|'content-security-policy'|content-security-policy(?:\s|>|\/|$))/i.test(tag)) continue;
    const cm = tag.match(/\bcontent\s*=\s*(?:"([^"]*)"|'([^']*)'|([^\s>]+))/i);
    if (cm) {
      const val = (cm[1] ?? cm[2] ?? cm[3] ?? "").trim();
      if (val) policies.push(val);
    }
  }
  return policies.join("\n");
}

// Combine response header CSP and `<meta>` CSP as newline-delimited intersected policies (every policy with connect-src/default-src must allow).
function combinePageCsp(headerCsp, html) {
  const rawPols = [String(headerCsp || "").trim(), ...extractMetaCsp(html).split("\n")]
    .flatMap((p) => p.split(","))
    .map((s) => s.trim())
    .filter((s) => /(?:^|;)\s*(?:connect-src|default-src)(?:\s|$)/i.test(s));
  return rawPols.length ? rawPols.join("\n") : "'self'";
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
    let useByob = ANET5_BYOB_OK;
    let reader;
    try {
      reader = useByob ? resp.body.getReader({ mode: "byob" }) : resp.body.getReader();
    } catch {
      useByob = false;
      reader = resp.body.getReader();
    }
    let byobBuf = useByob ? new ArrayBuffer(ANET5_BYOB_VIEW_MAX) : null;
    const dec = new TextDecoder("utf-8", { fatal: false });
    let acc = "";
    let received = 0;
    let lastEmit = 0;
    let emitCount = 0;
    let hasNonWs = false;
    let emptyReads = 0;
    try {
      while (true) {
        let done, value;
        if (useByob) {
          if (!byobBuf || byobBuf.byteLength === 0) byobBuf = new ArrayBuffer(ANET5_BYOB_VIEW_MAX);
          const remain = Math.max(1, MAX_DOC_BYTES - received);
          const viewLen = Math.min(ANET5_BYOB_VIEW_MAX, remain, byobBuf.byteLength);
          const r = await reader.read(new Uint8Array(byobBuf, 0, viewLen));
          done = r.done;
          value = r.value;
          if (value && value.buffer) byobBuf = value.buffer;
        } else {
          const r = await reader.read();
          done = r.done;
          value = r.value;
        }
        if (done) break;
        if (!value || value.byteLength === 0) {
          if (++emptyReads >= ANET5_BYOB_EMPTY_LIMIT) {
            try { await reader.cancel(); } catch {}
            break;
          }
          await new Promise((res) => setTimeout(res, 0));
          continue;
        }
        emptyReads = 0;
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
  const fetchMeta = { csp: "" };
  const raw = await fetchTextStream(a.url, signal, a.ms, a.opts || {}, onChunk, wrapPlain, fetchMeta);
  if (a.kind === "jina") {
    if (isJinaErrorEnvelope(raw)) throw new Error("upstream TLS/connection error");
    return { html: jinaReaderToHtml(raw, a.pageUrl || u.href), via: a.via, themed: true, effectiveUrl: a.downgradedUrl || null, csp: fetchMeta.csp };
  }
  return { html: raw, via: a.via, themed: false, effectiveUrl: null, csp: fetchMeta.csp };
}

// Fetch raw PDF bytes (direct CORS first, then raw relay) up to MAX_PDF_BYTES.
async function fetchUrlPdfBytes(rawUrl, signal) {
  const tries = [
    { via: "direct", url: rawUrl, ms: DIRECT_TIMEOUT_MS, opts: { mode: "cors" } },
    { via: `proxy:${PROXIES[0].name}`, url: PROXIES[0].wrap(rawUrl), ms: PROXY_TIMEOUT_MS, opts: {} },
  ];
  let lastErr = null;
  for (const t of tries) {
    if (signal && signal.aborted) throw new DOMException("aborted", "AbortError");
    const c = childSignal(signal, t.ms);
    try {
      const resp = await fetch(t.url, { ...t.opts, signal: c.signal, redirect: "follow", credentials: "omit" });
      if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
      const cl = parseInt(resp.headers.get("content-length") || "0", 10) || 0;
      if (cl > MAX_PDF_BYTES) throw new Error("PDF exceeds 4 MiB limit");
      const bytes = await readBoundedBytes(resp, MAX_PDF_BYTES);
      return { bytes, via: t.via, type: (resp.headers.get("content-type") || "").toLowerCase() };
    } catch (err) {
      if (signal && signal.aborted) throw err;
      lastErr = err;
    } finally {
      c.done();
    }
  }
  throw lastErr || new Error("PDF fetch failed");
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

// Run async `jobs` (thunks) with at most `n` in flight; stops picking new jobs once `signal` aborts.
export async function runPool(jobs, n, signal) {
  let next = 0;
  const worker = async () => {
    while (next < jobs.length && !(signal && signal.aborted)) {
      const job = jobs[next++];
      try {
        await job();
      } catch {}
    }
  };
  await Promise.all(Array.from({ length: Math.max(0, Math.min(n, jobs.length)) }, worker));
}

// True for JPEG bytes (SOI marker) or a JPEG content type: Sniff JPEG magic bytes (decoded natively inside Wasm32 via lib/jpeg.aln since R6).
export function isJpeg(bytes, type) {
  return (bytes.length >= 2 && bytes[0] === 0xff && bytes[1] === 0xd8) || /image\/(?:jpe?g|pjpeg)/i.test(type || "");
}

// Per-image pixel budget so `total` images fit the Wasm page cap of 4,194,304 px (at most 1 MP each).
export function imagePxBudget(total) {
  return Math.max(16384, Math.min(1048576, Math.floor(4194304 / Math.max(1, total))));
}

// True when a cached Wasm frame buffer is live and safe to re-blit for overlays (Find highlights, etc.).
export function hasLiveFrame(hasFrame, doc, wasm) {
  return Boolean(hasFrame && doc && wasm && wasm.frame && wasm.frame.ptr > 0);
}

// Resolve a clicked href against `baseUrl`, returning null when a non-aml: page targets an internal `aml:` URL.
export function resolveFollowHref(navUrl, baseUrl) {
  if (!navUrl) return null;
  const target = resolveHref(navUrl, baseUrl);
  if (/^aml:/i.test(target) && !String(baseUrl || "").toLowerCase().startsWith("aml:")) return null;
  return target;
}

// Close any active form overlay (without committing) and clear stale form values whenever new HTML is rendered.
export function resetFieldForNewHtml(state, nextSrc, closeFieldFn) {
  if (state.renderedSrc !== nextSrc) {
    if (state.field) closeFieldFn(false);
    state.formVals = {};
    state.renderedSrc = nextSrc;
    return true;
  }
  return false;
}

// True when Wasm `browser_web_set_input_json` refused a stale or unknown control handle.
export function isUnknownControlReply(reply) {
  return Boolean(reply && reply.ok === false && reply.error === "unknown control");
}

// Re-key saved non-password form values (`n:<oldGen>:<nid>`) to the active parse generation `parseGen`
// strictly when restoring a snapshot of the identical HTML document (history back/forward, tab switch, Wasm recycle).
export function rekeyFormValsForGen(formVals, parseGen) {
  if (!formVals || typeof parseGen !== "number" || !Number.isInteger(parseGen) || parseGen < 0) return {};
  const out = {};
  for (const [k, v] of Object.entries(formVals)) {
    const m = /^(n:|__details:n:)\d+:(\d+)$/.exec(k);
    if (m) out[`${m[1]}${parseGen}:${m[2]}`] = v;
  }
  return out;
}

// Read a Fetch response body up to maxBytes, canceling the stream immediately if a chunked server exceeds the cap.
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
      if (value && value.byteLength) {
        received += value.byteLength;
        if (received > maxBytes) {
          try { await reader.cancel(); } catch {}
          throw new Error("too large");
        }
        chunks.push(value);
      }
    }
  } finally {
    try { reader.releaseLock(); } catch {}
  }
  if (!received) throw new Error("bad size");
  if (chunks.length === 1) return chunks[0];
  const out = new Uint8Array(received);
  let off = 0;
  for (const ch of chunks) {
    out.set(ch, off);
    off += ch.byteLength;
  }
  return out;
}

// Clip a document to the Wasm input cap without splitting a UTF-8 sequence.
function capBytes(bytes, cap) {
  if (bytes.length <= cap) return bytes;
  let n = cap;
  while (n > 0 && (bytes[n] & 0xc0) === 0x80) n--;
  return bytes.subarray(0, n);
}

export const REQUIRED_WEB_EXPORTS = [
  "alien_wasm_alloc",
  "alien_wasm_free",
  "browser_render_web_rgba",
  "browser_web_status_json",
  "browser_web_put_image_rgba",
];

export const REQUIRED_MEDIA_EXPORTS = [
  "alien_wasm_alloc",
  "alien_wasm_free",
  "browser_media_load_pdf_json",
  "browser_media_decode_audio_json",
  "browser_media_decode_audio_pcm",
  "browser_media_decode_image_rgba",
  "browser_media_decode_data_uri_rgba",
];

export const REQUIRED_JS_EXPORTS = [
  "alien_wasm_alloc",
  "alien_wasm_free",
  "browser_js_version",
  "browser_js_exec_page_json",
  "browser_js_eval_repl_json",
];

// Compile, verify zero-import ABI + memory/function export kinds, and test-instantiate a web Wasm candidate.
export async function tryCompileAndValidateWebWasm(buf, requiredExports = REQUIRED_WEB_EXPORTS) {
  if (!buf) return null;
  try {
    const mod = await WebAssembly.compile(buf);
    if (WebAssembly.Module.imports(mod).length !== 0) return null;
    const expMap = new Map(WebAssembly.Module.exports(mod).map((e) => [e.name, e.kind]));
    if (expMap.get("memory") !== "memory") return null;
    if (!requiredExports.every((k) => expMap.get(k) === "function")) return null;
    const inst = await WebAssembly.instantiate(mod, {});
    return { mod, inst };
  } catch {
    return null;
  }
}

// Compile and validate the lazy zero-import alien_browser_media.wasm candidate against REQUIRED_MEDIA_EXPORTS.
export async function tryCompileAndValidateMediaWasm(buf) {
  return tryCompileAndValidateWebWasm(buf, REQUIRED_MEDIA_EXPORTS);
}

// Compile and validate the lazy zero-import alien_browser_js.wasm candidate against REQUIRED_JS_EXPORTS.
export async function tryCompileAndValidateJsWasm(buf) {
  return tryCompileAndValidateWebWasm(buf, REQUIRED_JS_EXPORTS);
}

// Inject pre-decoded RGBA pixels into a loaded AlienWasm web instance.
export function putImageRgbaOnWasm(w, url, width, height, rgbaBytes) {
  if (!w || !w.e.browser_web_put_image_rgba || !width || !height || !rgbaBytes || rgbaBytes.length !== width * height * 4) return -1;
  return w.withStrings([url, rgbaBytes], (u, r) =>
    Number(w.e.browser_web_put_image_rgba(u[0].v, u[1], BigInt(width), BigInt(height), r[0].v, r[1])));
}

// Classify whether an inline media item payload is a data: URI (vs raw inline <svg> markup like iseq:<idx>).
export function isInlineMediaDataUri(item) {
  if (!item) return false;
  return item.kind === "data"
    || (typeof item.payload === "string" && /^data:/i.test(item.payload))
    || (typeof item.key === "string" && /^idata:/i.test(item.key));
}

// Decode raw image/SVG bytes or a data: URI via the dedicated 64 MiB alien_browser_imgdec.wasm sandbox
// (or legacy alien_browser_media.wasm fallback).
export function decodeImageViaImgdecWasm(iw, bytes, isDataUri) {
  if (!iw) return null;
  const fnName = isDataUri ? "browser_imgdec_decode_data_uri_rgba" : "browser_imgdec_decode_image_rgba";
  if (!iw.e[fnName]) return decodeImageViaMediaWasm(iw, bytes, isDataUri);
  const maxCap = 16 * 1024 * 1024 + 64;
  if (!iw.imgScratch) iw.imgScratch = { ptr: 0, cap: 0 };
  const raw = iw.withStrings([bytes], (b) =>
    iw.callRawBytes(fnName, isDataUri ? [...b] : [...b, 2048n], iw.imgScratch, 262144, maxCap));
  if (!raw || raw.length < 12) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, 8);
  const w = dv.getUint32(0, true);
  const h = dv.getUint32(4, true);
  if (w < 1 || h < 1 || w > 2048 || h > 2048 || raw.length < 8 + w * h * 4) return null;
  return { w, h, rgba: raw.subarray(8, 8 + w * h * 4) };
}

// Extract inline data:image/* & serialized <svg> items inside the lazy 64 MiB imgdec sandbox (zero cold SVG serializer).
export function extractInlineMediaViaImgdecWasm(iw, htmlStr, maxItems = 24) {
  if (!iw || !iw.e.browser_imgdec_inline_media_json || typeof htmlStr !== "string" || !htmlStr) return [];
  const res = iw.withStrings([htmlStr], (h) => iw.callJson("browser_imgdec_inline_media_json", [...h, BigInt(maxItems)]));
  return Array.isArray(res) ? res.slice(0, maxItems) : [];
}

// Decode raw image/SVG bytes or a data: URI via an instantiated alien_browser_media.wasm AlienWasm adapter.
export function decodeImageViaMediaWasm(mw, bytes, isDataUri) {
  if (!mw) return null;
  const fnName = isDataUri ? "browser_media_decode_data_uri_rgba" : "browser_media_decode_image_rgba";
  if (!mw.e[fnName]) return null;
  const maxCap = 16 * 1024 * 1024 + 64;
  // Use a dedicated decode scratch slot so late image decodes NEVER overwrite mw.frame displayed by AML!
  if (!mw.imgScratch) mw.imgScratch = { ptr: 0, cap: 0 };
  const raw = mw.withStrings([bytes], (b) =>
    mw.callRawBytes(fnName, isDataUri ? [...b] : [...b, 4096n], mw.imgScratch, 262144, maxCap));
  if (!raw || raw.length <= 8) return null;
  const dv = new DataView(raw.buffer, raw.byteOffset, 8);
  const w = dv.getUint32(0, true);
  const h = dv.getUint32(4, true);
  const rgba = raw.subarray(8);
  if (!w || !h || w > 4096 || h > 4096 || w * h > 4194304 || rgba.length !== w * h * 4) return null;
  return { w, h, rgba };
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
  const omniDrop = $("omni-drop");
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
  const btnReader = $("btn-reader");
  const btnStar = $("btn-star");
  const btnLibrary = $("btn-library");
  const btnHomeBrand = $("btn-home-brand");
  const btnTheme = $("btn-theme");
  const btnMarkup = $("btn-markup");
  const btnDev = $("btn-devtools");
  const drawerLibrary = $("library-drawer");
  const libBookmarks = $("lib-bookmarks");
  const libHistory = $("lib-history");
  const libWalPill = $("lib-wal-pill");
  const drawerMarkup = $("drawer-markup");
  const drawerDev = $("drawer-devtools");
  const markup = $("markup");
  const markupKind = $("markup-kind");
  const tabsEl = $("tabs");
  const btnNewTab = $("btn-newtab");
  const btnFind = $("btn-find");
  const findbar = $("findbar");
  const findInput = $("find-input");
  const findCount = $("find-count");
  const findPrev = $("find-prev");
  const findNext = $("find-next");
  const findClose = $("find-close");
  const fieldPill = $("field-pill");
  const fieldInput = $("field-input");
  const fieldArea = $("field-area");
  const subPill = $("sub-pill");
  const shieldBadge = $("shield-badge");
  const dtShield = $("dt-shield");
  const audioPill = $("audio-pill");
  const audioPlay = $("audio-play");
  const audioTitle = $("audio-title");
  const audioTime = $("audio-time");
  const audioSpec = $("audio-spec");
  const audioClose = $("audio-close");

  const fontFiles = [
    `./fonts/sans.ttf?v=${ASSET_VER}`,
    `./fonts/bold.ttf?v=${ASSET_VER}`,
    `./fonts/mono.ttf?v=${ASSET_VER}`,
  ];
  const getBuf = (u) => fetch(u).then((r) => (r.ok ? r.arrayBuffer() : null)).catch(() => null);
  const earlyBoot = (typeof window !== "undefined" && (window.__alienV18Boot || window.__alienV17Boot || window.__alienV16Boot)) || null;
  let wasmProfile = "lean-web";
  let wasmModule = null;
  let initialInst = null;
  // Critical-path V16 boot: overlap streaming Wasm instantiate + primary sans.ttf ONLY before Frame 1;
  // bold.ttf and mono.ttf warm asynchronously right after First Contentful Paint!
  const [earlyWasmRes, sansBuf] = await Promise.all([
    earlyBoot && earlyBoot.wasm ? earlyBoot.wasm : Promise.resolve(null),
    earlyBoot && earlyBoot.sans ? earlyBoot.sans : getBuf(fontFiles[0]),
  ]);
  if (earlyWasmRes && earlyWasmRes.module && earlyWasmRes.instance &&
      WebAssembly.Module.imports(earlyWasmRes.module).length === 0 &&
      REQUIRED_WEB_EXPORTS.every((k) => typeof earlyWasmRes.instance.exports[k] === "function")) {
    wasmModule = earlyWasmRes.module;
    initialInst = earlyWasmRes.instance;
  } else {
    const webWasmBuf = await getBuf(`./alien_browser_web.wasm?v=${ASSET_VER}`);
    const leanCand = await tryCompileAndValidateWebWasm(webWasmBuf, REQUIRED_WEB_EXPORTS);
    if (leanCand) {
      wasmModule = leanCand.mod;
      initialInst = leanCand.inst;
    }
  }
  if (!wasmModule) {
    wasmProfile = "full";
    const fullBuf = await getBuf(`./alien_browser.wasm?v=${ASSET_VER}`);
    const fullCand = await tryCompileAndValidateWebWasm(fullBuf, [
      "alien_wasm_alloc",
      "alien_wasm_free",
      "browser_render_web_rgba",
      "browser_os_status_json",
    ]);
    if (fullCand) {
      wasmModule = fullCand.mod;
      initialInst = fullCand.inst;
    }
  }
  if (!wasmModule) {
    bootMsg.textContent = "Could not load ./alien_browser_web.wasm or ./alien_browser.wasm";
    return;
  }
  const sansU8 = sansBuf ? new Uint8Array(sansBuf) : null;
  const fontBytes = [sansU8, null, null];
  let fontsLoaded = 0;
  let mediaWasm = null;
  let mediaPromise = null;
  let jsWasm = null;
  let jsPromise = null;

  // Lazily fetch, ABI-validate (0 imports + required exports), and instantiate alien_browser_media.wasm
  // only on first image/SVG/PDF/audio decode, recycling the instance if it OOMs or exceeds RECYCLE_BYTES.
  async function loadMediaWasm() {
    if (wasmProfile === "full") return null;
    if (mediaWasm && mediaWasm.memoryBytes() < RECYCLE_BYTES) return mediaWasm;
    if (mediaWasm) {
      mediaWasm = null;
      mediaPromise = null;
    }
    if (!mediaPromise) {
      mediaPromise = (async () => {
        showSubPill("Loading alien_browser_media.wasm...", 2000);
        const buf = await getBuf(`./alien_browser_media.wasm?v=${ASSET_VER}`);
        const cand = await tryCompileAndValidateMediaWasm(buf);
        if (!cand) throw new Error("Could not load or validate ./alien_browser_media.wasm");
        const mw = new AlienWasm(cand.inst.exports);
        mw.onFatal = () => {
          if (mediaWasm === mw) {
            mediaWasm = null;
            mediaPromise = null;
          }
        };
        mediaWasm = mw;
        if (fontBytes[0] && mediaWasm.e.browser_media_load_font) {
          mediaWasm.withStrings([fontBytes[0]], ([p, len]) => Number(mediaWasm.e.browser_media_load_font(0n, p.v, len)));
        }
        return mediaWasm;
      })().catch((err) => {
        mediaPromise = null;
        throw err;
      });
    }
    return mediaPromise;
  }
  let imgdecWasm = null;
  let imgdecPromise = null;
  const REQUIRED_IMGDEC_EXPORTS = [
    "alien_wasm_alloc",
    "alien_wasm_free",
    "browser_imgdec_decode_image_rgba",
    "browser_imgdec_decode_data_uri_rgba",
    "browser_imgdec_inline_media_json",
  ];
  async function loadImgdecWasm() {
    if (imgdecWasm && imgdecWasm.memoryBytes() < 48 * 1024 * 1024) return imgdecWasm;
    if (imgdecWasm) {
      imgdecWasm = null;
      imgdecPromise = null;
    }
    if (!imgdecPromise) {
      imgdecPromise = (async () => {
        showSubPill("Loading 64 MiB alien_browser_imgdec.wasm...", 1800);
        const buf = await getBuf(`./alien_browser_imgdec.wasm?v=${ASSET_VER}`);
        if (!validateWasmMemoryCeiling(buf, 1024, true)) return null;
        const cand = await tryCompileAndValidateWebWasm(buf, REQUIRED_IMGDEC_EXPORTS);
        if (!cand) return null;
        const iw = new AlienWasm(cand.inst.exports);
        iw.onFatal = () => {
          if (imgdecWasm === iw) {
            imgdecWasm = null;
            imgdecPromise = null;
          }
        };
        imgdecWasm = iw;
        return imgdecWasm;
      })().catch(() => {
        imgdecPromise = null;
        return null;
      });
    }
    return imgdecPromise;
  }

  const ensureMediaWasm = loadMediaWasm;

  // Lazily fetch, ABI-validate (0 imports + required exports), and instantiate alien_browser_js.wasm
  // ONLY when browser_web_has_scripts(html) === 1 or DevTools REPL runs, recycling on OOM or RECYCLE_BYTES.
  async function loadJsWasm() {
    if (jsWasm && jsWasm.memoryBytes() < RECYCLE_BYTES) return jsWasm;
    if (jsWasm) {
      jsWasm = null;
      jsPromise = null;
    }
    if (!jsPromise) {
      jsPromise = (async () => {
        showSubPill("Loading alien_browser_js.wasm...", 2000);
        const buf = await getBuf(`./alien_browser_js.wasm?v=${ASSET_VER}`);
        const cand = await tryCompileAndValidateJsWasm(buf);
        if (!cand) throw new Error("Could not load or validate ./alien_browser_js.wasm");
        const jw = new AlienWasm(cand.inst.exports);
        jw.onFatal = () => {
          if (jsWasm === jw) {
            jsWasm = null;
            jsPromise = null;
          }
        };
        jsWasm = jw;
        return jsWasm;
      })().catch((err) => {
        jsPromise = null;
        throw err;
      });
    }
    return jsPromise;
  }

  // Fulfill pending JS fetch() URLs under anet-5 CSP connect-src + BYOB safe fetch.
  async function fulfillJsPendingFetches(baseOrigin, urls, cspConnect = "'self'") {
    const out = {};
    const list = Array.isArray(urls) ? urls.slice(0, 8) : [];
    for (const rawUrl of list) {
      if (!anet5CspConnectAllowed(rawUrl, baseOrigin, cspConnect)) continue;
      let resolvedUrl;
      try {
        resolvedUrl = baseOrigin ? new URL(rawUrl, baseOrigin).href : new URL(rawUrl).href;
      } catch {
        continue;
      }
      try {
        const txt = await fetchTextStream(resolvedUrl, null, DIRECT_TIMEOUT_MS, { redirect: "error" }, null, false);
        const body = txt.slice(0, 65536);
        out[rawUrl] = body;
        out[resolvedUrl] = body;
      } catch {}
    }
    return out;
  }

  // Execute page scripts or DOM events inside lazy alien_browser_js.wasm and apply resulting state overlay onto W.
  async function runLazyJsForDoc(d, clickKey = "", evSpec = "") {
    if (!d || d.kind !== "html" || !W.e.browser_web_apply_js_state_json) return null;
    const gen = d.loadGen || 0;
    if (S.doc !== d || (d.loadGen || 0) !== gen) return null;
    try {
      const JW = await loadJsWasm();
      if (S.doc !== d || (d.loadGen || 0) !== gen) return null;
      if (!JW || !JW.e.browser_js_exec_page_json) return null;
      const base = d.base || d.url || "";
      const htmlBytes = capBytes(TE.encode(d.src || ""), MAX_DOC_BYTES);
      const stateJson = JSON.stringify(d.jsState || {});
      const fcacheJson = JSON.stringify(d.jsFetchCache || {});
      const csp = d.cspConnect || "'self'";
      let res = JW.withStrings([htmlBytes, base, stateJson, clickKey, evSpec, fcacheJson, csp],
        (h, u, st, ck, ev, fc, cs) => JW.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]));
      if (res && res.ok && Array.isArray(res.pending_fetches) && res.pending_fetches.length > 0) {
        const fetched = await fulfillJsPendingFetches(base, res.pending_fetches, csp);
        if (S.doc !== d || (d.loadGen || 0) !== gen) return null;
        if (Object.keys(fetched).length > 0) {
          d.jsFetchCache = { ...(d.jsFetchCache || {}), ...fetched };
          const replayCk = clickKey || "";
          const replayEv = evSpec || "";
          if (replayCk || replayEv || !d.jsBooted) {
            res = JW.withStrings([htmlBytes, base, stateJson, replayCk, replayEv, JSON.stringify(d.jsFetchCache), csp],
              (h, u, st, ck, ev, fc, cs) => JW.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]));
          }
        }
      }
      if (!res || !res.ok || S.doc !== d || (d.loadGen || 0) !== gen) return null;
      const payload = JSON.stringify(res);
      const applied = W.withStrings([payload], (p) => W.callJson("browser_web_apply_js_state_json", [...p]));
      if (applied && applied.ok) {
        d.jsState = res.state || {};
        if (Array.isArray(res.click_keys)) d.jsClickKeys = res.click_keys.slice();
        d.jsLastApplyJson = payload;
        d.jsBooted = true;
        S.contentH = Math.max(S.cssH, applied.content_h | 0);
        syncScrollHeight();
        repaint();
        if (!drawerDev.hidden) updateDevtools();
        return { ok: true, default_prevented: !!res.default_prevented };
      }
    } catch (err) {
      console.warn("lazy JS execution skipped:", err);
    }
    return null;
  }

  // Instantiate the module and load critical-path sans.ttf (fallback across slots 0..2 for instant Frame 1);
  // bold.ttf and mono.ttf load asynchronously right after first paint to achieve full 3-font fidelity.
  async function startWasm() {
    const inst = initialInst || await WebAssembly.instantiate(wasmModule, {});
    initialInst = null;
    const w = new AlienWasm(inst.exports);
    let n = 0;
    for (let slot = 0; slot < 3; slot++) {
      const bytes = fontBytes[slot] || fontBytes[0];
      if (!bytes) continue;
      const rc = w.withStrings([bytes], ([p, len]) => Number(w.e.browser_load_font(BigInt(slot), p.v, len)));
      if (rc === 0) n++;
    }
    fontsLoaded = n;
    w.onFatal = () => scheduleRecycle(true);
    return w;
  }

  let W = await startWasm();
  // Defer non-critical bold.ttf & mono.ttf until after Frame 1 paint (cuts cold font boot ~65%).
  setTimeout(() => {
    Promise.all([getBuf(fontFiles[1]), getBuf(fontFiles[2])]).then(([b1, b2]) => {
      let upgraded = false;
      if (b1 && !fontBytes[1]) {
        fontBytes[1] = new Uint8Array(b1);
        if (W && W.e.browser_load_font) {
          W.withStrings([fontBytes[1]], ([p, len]) => Number(W.e.browser_load_font(1n, p.v, len)));
          upgraded = true;
        }
      }
      if (b2 && !fontBytes[2]) {
        fontBytes[2] = new Uint8Array(b2);
        if (W && W.e.browser_load_font) {
          W.withStrings([fontBytes[2]], ([p, len]) => Number(W.e.browser_load_font(2n, p.v, len)));
          upgraded = true;
        }
      }
      if (upgraded && S.doc) repaint();
      if (upgraded && typeof window !== "undefined") {
        window.__alienV18FidelityTs = window.__alienV17FidelityTs = window.__alienV16FidelityTs = performance.now();
      }
    }).catch(() => {});
  }, 0);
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
        if (S.doc) {
          renderDoc();
          restoreFormVals();
          startSubresources();
        }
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
    formVals: {}, // live form values of the current document ({ control id: value }), restored per tab/history entry
    sub: null, // in-flight async subresource loader for the current document
    subTimer: 0,
    field: null, // open floating form-field editor
    fieldTimer: 0,
    renderedSrc: null,
    find: { open: false, q: "", matches: [], idx: 0, timer: 0 },
    sel: { dragging: false, x0: 0, y0: 0, x1: 0, y1: 0, text: "", rects: [], suppressClick: false, raf: 0 },
    audio: { ctx: null, src: null, buf: null, info: null, playing: false, label: "" },
    audioGen: 0,
    osStatus: null,
    hasFrame: false,
    zoom: 1.0,
    focusIdx: -1,
    library: { bookmarks: [], history: [], walBytes: 0, walValid: true },
  };

  // Tabs: each keeps its own document snapshot ({ url, title, src (html), kind (mode), scrollY, formVals }) and
  // back/forward stacks; the active tab's live state is in S, and one Wasm page cache serves the active tab.
  const tabs = [];
  let active = null;
  let tabSeq = 0;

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
    if (document.activeElement !== urlInput) urlInput.value = stripChromeBidi(url);
    const proxied = typeof via === "string" && via.startsWith("proxy:");
    const verifiedHttps = url.startsWith("https:") && (via === "direct" || via === "wikipedia-rest");
    const pendingOrErr = via === "" || via === "loading" || via === "error" || via === "blocked";
    const isLocal = url.startsWith("aml:") || url.startsWith("about:") || via === "local-pdf";
    const state = isLocal ? "local" : proxied ? "proxied" : verifiedHttps ? "secure" : pendingOrErr ? "local" : "insecure";
    lock.className = "lock " + state;
    lock.title = {
      local: via === "loading" ? "Loading..." : via === "error" ? "Page could not be loaded" : via === "blocked" ? "Blocked by URL policy" : via === "local-pdf" ? "Local Zero-Cap PDF" : "Built-in page",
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
    scrollSpacer.style.height = `${Math.round(h * S.zoom)}px`;
  }

  // ----- painting -----

  function blit(srcWasm = W) {
    const { w, h } = S.phys;
    ctx.putImageData(srcWasm.frameImage(w, h), 0, 0);
    S.hasFrame = true;
    S.lastFrameWasm = srcWasm;
    S.lastFrameDoc = S.doc;
    drawSelOverlay();
    drawFindOverlay();
    bootMsg.hidden = true;
  }

  // Translucent highlight rectangles over canvas drag-selected text runs.
  function drawSelOverlay() {
    const rs = S.sel.rects;
    if (!rs || !rs.length || !S.doc || (S.doc.kind !== "html" && S.doc.kind !== "pdf")) return;
    const kx = S.phys.w / S.cssW;
    const ky = S.phys.h / S.cssH;
    ctx.save();
    ctx.fillStyle = "rgba(26, 115, 232, 0.28)";
    for (const m of rs) {
      const top = m.y - S.scrollY;
      if (top + m.h < 0 || top > S.cssH) continue;
      ctx.fillRect(Math.round(m.x * kx), Math.round(top * ky), Math.max(2, Math.round(m.w * kx)), Math.max(2, Math.round(m.h * ky)));
    }
    ctx.restore();
  }

  // Translucent highlight rectangles over find-in-page matches (page-absolute coords; suppressed if contentRev changed!).
  function drawFindOverlay() {
    const f = S.find;
    if (!f.open || !f.matches.length || !S.doc || (S.doc.kind !== "html" && S.doc.kind !== "pdf")) return;
    if (f.contentRev !== undefined && S.presentedContentRev !== undefined && f.contentRev !== S.presentedContentRev) return;
    const kx = S.phys.w / S.cssW;
    const ky = S.phys.h / S.cssH;
    ctx.save();
    f.matches.forEach((m, i) => {
      const top = m.fixed === true ? m.y : m.y - S.scrollY;
      if (top + m.h < 0 || top > S.cssH) return;
      const x = Math.round(m.x * kx);
      const y = Math.round(top * ky);
      const w = Math.max(2, Math.round(m.w * kx));
      const h = Math.max(2, Math.round(m.h * ky));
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

  // Re-blit the last Wasm frame from its matching owner buffer so AML/HTML frames never cross-contaminate.
  function redrawOverlay() {
    const fw = S.lastFrameWasm || W;
    if (S.lastFrameDoc === S.doc && hasLiveFrame(S.hasFrame, S.doc, fw)) blit(fw);
  }

  function renderArgsHtml() {
    return [S.cssW, S.cssH, S.dprQ4];
  }

  // Full load of the current document (parse + style + script + layout + paint for HTML, or Zero-Cap PDF).
  let lastRenderedDoc = null;
  function renderDoc() {
    const d = S.doc;
    if (!d) return;
    if (d !== lastRenderedDoc) {
      lastRenderedDoc = d;
      S.focusIdx = -1;
      focusedNonTextCtl = null;
      closeField(false);
    } else if (S.field) {
      closeField(false);
    }
    S.renderedSrc = d.kind === "html" ? d.src : null;
    const need = S.phys.w * S.phys.h * 4;
    const t0 = performance.now();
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
            const msg = String(err && err.message ? err.message : "Media module load failed");
            if (S.doc === d) {
              bootMsg.hidden = false;
              bootMsg.textContent = `PDF error: ${msg}`;
            }
            showSubPill(msg, 2200);
          });
          return;
        }
        const info = mediaWasm.withStrings([d.url, pdfBytes], (u, b) =>
          mediaWasm.callJson("browser_media_load_pdf_json", [...u, ...b, S.cssW, S.cssH, dark]));
        if (info && info.ok) {
          d.title = info.title || d.title || "PDF Document";
          d.meta = info;
          const c = themeColors();
          const summaryHtml = `<!doctype html><html><head><meta charset="utf-8"><title>${escapeHtml(d.title)}</title>` +
            `<style>body{margin:0;background:${c.bg};color:${c.fg};font-family:sans-serif;padding:36px 24px;}` +
            `main{max-width:720px;margin:0 auto;}h1{margin:0 0 10px;font-size:28px;}` +
            `.card{padding:16px;background:${c.card};border:1px solid ${c.border};border-radius:10px;margin-top:16px;}` +
            `p{color:${c.muted};line-height:1.6;}</style></head><body><main>` +
            `<h1>${escapeHtml(d.title)}</h1>` +
            `<div class="card"><p><b>Zero-Cap PDF Verified via Lazy alien_browser_media.wasm (0 imports)</b></p>` +
            `<p>URL: ${escapeHtml(info.url || d.url)}</p>` +
            `<p>Boxes: ${info.boxes | 0} &middot; Links: ${info.links | 0} &middot; Content height: ${info.content_h | 0}px &middot; Size: ${pdfBytes.length} bytes</p>` +
            `</div></main></body></html>`;
          const pdfHtml = (typeof info.html === "string" && info.html.length > 0) ? info.html : summaryHtml;
          const htmlBytes = capBytes(TE.encode(pdfHtml), MAX_DOC_BYTES);
          r = W.withStrings(["about:pdf", htmlBytes], (u, h) =>
            W.call("browser_render_web_rgba", [...u, ...h, ...renderArgsHtml(), S.scrollY, dark], W.frame, need, false));
          if (r.n <= -2) r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, false);
          const meta = W.callJson("browser_web_meta_json", []);
          S.contentH = Math.max(S.cssH, (meta && meta.ok ? meta.content_h : info.content_h) | 0);
        } else {
          r = { n: -1, error: (info && info.error) || "PDF decode failed" };
        }
      } else {
        const info = W.withStrings([d.url, pdfBytes], (u, b) =>
          W.callJson("browser_web_load_pdf_json", [...u, ...b, S.cssW, S.cssH, dark]));
        if (info && info.ok) {
          S.contentH = Math.max(S.cssH, info.content_h | 0);
          d.title = info.title || d.title || "PDF Document";
          d.meta = info;
        }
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
      if (meta && meta.ok) {
        S.contentH = Math.max(S.cssH, meta.content_h | 0);
        S.presentedFrameId = meta.frame_id | 0;
        S.presentedContentRev = meta.content_rev | 0;
        S.frameInteractive = meta.frame_complete !== false;
        d.title = meta.title || d.title;
        d.meta = meta;
      }
      if (wasmProfile === "lean-web" && d.jsBooted && d.jsLastApplyJson && W.e.browser_web_apply_js_state_json) {
        const applied = W.withStrings([d.jsLastApplyJson], (p) => W.callJson("browser_web_apply_js_state_json", [...p]));
        if (applied && applied.ok) {
          S.contentH = Math.max(S.cssH, applied.content_h | 0);
          r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, false);
        }
      } else if (wasmProfile === "lean-web" && !d.jsBooted && !d.streaming && W.e.browser_web_has_scripts) {
        const hasScripts = W.withStrings([html], (h) => Number(W.e.browser_web_has_scripts(...h)));
        if (hasScripts === 1) {
          if (!d.jsBooting) {
            d.jsBooting = true;
            runLazyJsForDoc(d, "", "").finally(() => { d.jsBooting = false; });
          }
        } else {
          d.jsBooted = true;
        }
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
    const TW = W.e.browser_render_aml_hidpi_rgba ? W : mediaWasm;
    if (!TW || !TW.e.browser_render_aml_hidpi_rgba) {
      loadMediaWasm().then(() => { if (S.doc === d) repaint(); }).catch(() => {});
      return { n: 0, error: null };
    }
    const r = TW.withStrings([src], (s) =>
      TW.call("browser_render_aml_hidpi_rgba",
        [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, prefersDark() ? 1 : 0, 0], TW.frame, need, true));
    r.srcWasm = TW;
    return r;
  }

  // Repaint at the current scroll offset; HTML and PDF reuse the cached WebPage (no re-parse).
  function repaint() {
    const d = S.doc;
    if (!d) return;
    const need = S.phys.w * S.phys.h * 4;
    const t0 = performance.now();
    let r;
    if (d.kind === "html" || d.kind === "pdf") {
      r = W.call("browser_web_scroll_rgba", [S.scrollY, ...renderArgsHtml()], W.frame, need, true);
      if (r.n === -1 && !r.error) return renderDoc();
    } else {
      r = paintAml(need);
    }
    finishFrame(r, need, t0);
  }

  // Refresh authoritative PresentedFrame identity & revision from Wasm after every HTML/PDF paint.
  function syncPresentedMeta() {
    if (!S.doc || (S.doc.kind !== "html" && S.doc.kind !== "pdf") || !W || !W.e.browser_web_meta_json) return;
    const m = W.callJson("browser_web_meta_json", []);
    if (m && m.ok) {
      // Support both V17/V18 Lean Wasm (`frame_id`) and Full Wasm (which omits `frame_id`, so synthesize monotonic positive ID).
      S.presentedFrameId = typeof m.frame_id === "number" && (m.frame_id | 0) > 0
        ? (m.frame_id | 0)
        : ((S.presentedFrameId | 0) + 1);
      S.presentedContentRev = m.content_rev | 0;
      S.frameInteractive = m.frame_complete !== false;
    } else {
      S.frameInteractive = false;
    }
  }

  function finishFrame(r, need, t0) {
    const ms = performance.now() - t0;
    const isHtmlOrPdf = Boolean(S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf"));
    if (r && r.n === need) {
      let committed = true;
      S.blitInFlight = true;
      try {
        if (isHtmlOrPdf) {
          syncPresentedMeta();
          if (S.frameInteractive) {
            // Two-phase atomic commit for interactive frames (`prepare -> blit -> finalize`).
            committed = atomicHostCommitFrame(W, S.presentedFrameId, () => blit(r.srcWasm || W));
          } else {
            // Large/truncated pages (`frame_complete === false`) remain visible but strictly non-interactive.
            S.presentedFrameId = 0;
            blit(r.srcWasm || W);
            committed = true;
          }
        } else {
          blit(r.srcWasm || W);
        }
      } finally {
        S.blitInFlight = false;
      }
      if (!committed) {
        S.presentedFrameId = 0;
        S.frameInteractive = false;
        canvas.style.visibility = "hidden";
      } else {
        canvas.style.visibility = "visible";
      }
      noteFrame(ms);
    } else {
      S.frameInteractive = false;
      if (r && r.error) {
        bootMsg.hidden = false;
        bootMsg.textContent = `Render error: ${r.error}`;
      }
    }
    const safeTitle = stripChromeBidi(S.doc && S.doc.title ? S.doc.title : "");
    document.title = safeTitle ? `${safeTitle} - AlienBrowser` : "AlienBrowser";
    updateTabLabel();
    updateStarButton();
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
    // Clamp to the 4096 CSS px the Wasm layout accepts so host and guest agree on frame dimensions.
    const rawW = clamp(Math.floor(scroller.clientWidth || viewport.clientWidth), 1, 4096);
    const rawH = clamp(Math.floor(viewport.clientHeight), 1, 4096);
    const cssW = clamp(Math.floor(rawW / S.zoom), 1, 4096);
    const cssH = clamp(Math.floor(rawH / S.zoom), 1, 4096);
    const dpr = Math.min(3, Math.max(0.75, (window.devicePixelRatio || 1) * S.zoom));
    const dprQ4 = Math.round(dpr * 16);
    const phys = physDims(cssW, cssH, dprQ4);
    if (cssW === S.cssW && cssH === S.cssH && dprQ4 === S.dprQ4 && canvas.width === phys.w &&
        canvas.style.width === `${rawW}px` && canvas.style.height === `${rawH}px`) return;
    S.cssW = cssW;
    S.cssH = cssH;
    S.dprQ4 = dprQ4;
    S.phys = phys;
    canvas.width = phys.w;
    canvas.height = phys.h;
    canvas.style.width = `${rawW}px`;
    canvas.style.height = `${rawH}px`;
    S.hasFrame = false;
    if (S.doc) {
      if (S.doc.kind === "pdf") {
        renderDoc();
        scrollTo(S.scrollY);
      } else if (S.doc.kind === "html") {
        repaint();
        const meta = W.callJson("browser_web_meta_json", []);
        if (meta && meta.ok) S.contentH = Math.max(S.cssH, meta.content_h | 0);
        syncScrollHeight();
        scrollTo(S.scrollY);
      } else requestPaint();
    }
    positionField();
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
    return S.doc
      ? { ...S.doc, scrollY: S.scrollY, stateN: S.stateN, formVals: { ...S.formVals }, formValsSrc: S.doc.src }
      : null;
  }

  // Show a new document: cancel the previous page's subresource loads, drop its Wasm-side CSS/image/form caches,
  // render, restore saved form values, then start loading this page's external CSS and images in the background.
  function show(doc, scrollY = 0, stateN = 0) {
    abortSubresources();
    closeAudio();
    closeField(false);
    clearSelection(false);
    S.focusIdx = -1; focusedNonTextCtl = null;
    if (btnReader) btnReader.setAttribute("aria-pressed", String(!!doc.readerOn));
    doc.loadGen = (doc.loadGen || 0) + 1;
    if (doc.kind === "html" && !doc.cspConnect) doc.cspConnect = combinePageCsp("", doc.src);
    S.doc = doc;
    S.formVals = doc.formVals ? { ...doc.formVals } : {};
    S.scrollY = scrollY;
    S.stateN = stateN;
    S.contentH = S.cssH;
    syncScrollHeight();
    scroller.scrollTop = Math.round(scrollY * S.zoom);
    setUrlBar(doc.url, doc.via);
    try {
      if (W.e.browser_web_clear_subresources) W.e.browser_web_clear_subresources();
    } catch {}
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
    S.hostRealmEpoch = (S.hostRealmEpoch || 0) + 1;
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
      if (doc.via !== "error" && doc.via !== "blocked" && !doc.streaming) {
        recordHistory(doc.url, tabTitle(doc));
      }
    };
    pill.classList.remove("show");
    const isBuiltin = url.startsWith("aml://") || url === "about:pdf" || url === "about:audio";
    setUrlBar(url, isBuiltin ? "builtin" : "loading");

    if (url === "about:pdf") {
      setLoading(false);
      S.nav = null;
      S.urlAudit = { ok: true, canonical: url, origin: "about:", builtin: true };
      commit({ kind: "pdf", url, pdfBytes: buildSamplePdfBytes(), title: "AlienBrowser V10 Zero-Cap PDF", via: "builtin" });
      return;
    }

    if (url === "about:audio") {
      setLoading(false);
      S.nav = null;
      S.urlAudit = { ok: true, canonical: url, origin: "about:", builtin: true };
      commit({ kind: "html", url, src: audioDemoHtml(), title: "Pure-Alien WAV Audio Player", via: "builtin", themed: true });
      decodeAndLoadWav(buildDemoWavBytes(), "440 Hz C-Major Chime (about:audio)").catch(() => {});
      return;
    }

    if (url.startsWith("aml://")) {
      setLoading(false);
      S.nav = null;
      S.urlAudit = { ok: true, canonical: url, origin: "aml://", builtin: true };
      const page = builtinPage(url);
      commit(page ? { ...page, url, title: "", via: "builtin" } :
        { kind: "html", url, title: "", via: "error", themed: true,
          errMeta: { url, heading: "Page not found", detail: "There is no built-in page at this address.", code: "ERR_AML_NOT_FOUND" },
          src: errorPage(url, "Page not found", "There is no built-in page at this address.", "ERR_AML_NOT_FOUND") });
      return;
    }

    const audit = auditUrl(url);
    S.urlAudit = audit;
    if (!audit || !audit.ok) {
      setLoading(false);
      S.nav = null;
      const errCode = audit ? audit.error : "ERR_URL";
      commit({ kind: "html", url, base: "aml://blocked", title: "Blocked", via: "blocked", themed: true,
        errMeta: { url, heading: "Blocked by AlienBrowser", detail: "This address was rejected by the URL security policy (scheme allowlist, SSRF and homograph guards).", code: errCode },
        src: errorPage(url, "Blocked by AlienBrowser", "This address was rejected by the URL security policy (scheme allowlist, SSRF and homograph guards).", errCode) });
      return;
    }
    const canonical = audit.canonical || url;
    setLoading(true);
    try {
      const t0 = performance.now();
      if (isPdfUrlOrType(canonical, "")) {
        const { bytes, via } = await fetchUrlPdfBytes(canonical, ctl.signal);
        if (ctl.signal.aborted || seq !== S.navSeq) return;
        commit({ kind: "pdf", url: canonical, pdfBytes: bytes, title: canonical.split("/").pop() || "PDF", via, fetchMs: performance.now() - t0 });
        return;
      }
      const onPartial = ({ html, via, themed, effectiveUrl, received, total }) => {
        if (ctl.signal.aborted || seq !== S.navSeq) return;
        const pct = total > 0 ? 18 + Math.min(72, Math.round((received / total) * 72)) : Math.min(86, 18 + Math.round(Math.log2(1 + received / 1024) * 11));
        setProgress(pct);
        badge.textContent = `${Math.max(1, Math.round(received / 1024))} KB…`;
        const finalUrl = effectiveUrl || canonical;
        if (html.startsWith("%PDF-")) return;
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
          resetFieldForNewHtml(S, pdoc.src, closeField);
          S.doc = pdoc;
          setUrlBar(pdoc.url, pdoc.via);
          renderDoc();
        }
      };
      const { html, via, themed, effectiveUrl, csp } = await fetchUrlHtml(canonical, ctl.signal, onPartial);
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      const finalUrl = effectiveUrl || canonical;
      if (html.startsWith("%PDF-")) {
        let pdfBytes = null;
        try {
          const rawRes = await fetchUrlPdfBytes(finalUrl, ctl.signal);
          if (ctl.signal.aborted || seq !== S.navSeq) return;
          pdfBytes = rawRes && rawRes.bytes ? rawRes.bytes : null;
        } catch {}
        if (!pdfBytes) pdfBytes = TE.encode(html);
        const pdfDoc = { kind: "pdf", url: finalUrl, pdfBytes, title: finalUrl.split("/").pop() || "PDF", via, fetchMs: performance.now() - t0 };
        commit(pdfDoc);
        return;
      }
      const remoteAml = /\.aml(?:\?|#|$)/i.test(finalUrl) && isAmlSource(html);
      const finalDoc = { kind: remoteAml ? "aml" : "html", url: finalUrl, src: html, title: "", via, themed: !!themed, cspConnect: combinePageCsp(csp, html), fetchMs: performance.now() - t0 };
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
      } else {
        commit(finalDoc);
      }
    } catch (err) {
      if (ctl.signal.aborted || seq !== S.navSeq) return;
      const errDetail = String(err && err.message ? err.message : err);
      commit({ kind: "html", url: canonical, title: "Can't reach this page", via: "error", themed: true,
        errMeta: { url: canonical, heading: "This site can't be reached", detail: "The page could not be fetched directly or through the public CORS gateways. It may block cross-origin reads, or you may be offline.", code: errDetail },
        src: errorPage(canonical, "This site can't be reached", "The page could not be fetched directly or through the public CORS gateways. It may block cross-origin reads, or you may be offline.", errDetail) });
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
    else if ((S.doc.url.startsWith("aml://") || S.doc.url.startsWith("about:")) && !S.doc.live) navigate(S.doc.url, { push: false });
    else show(S.doc, S.scrollY, S.stateN);
  }

  // ----- pointer interaction -----

  function localPoint(ev) {
    const r = canvas.getBoundingClientRect();
    const sr = scroller ? scroller.getBoundingClientRect() : r;
    const vp = canvas.parentElement && canvas.parentElement.parentElement ? canvas.parentElement.parentElement.getBoundingClientRect() : sr;
    const visL = Math.max(r.left, sr.left, vp.left);
    const visT = Math.max(r.top, sr.top, vp.top);
    const visR = Math.min(r.right, sr.right, vp.right);
    const visB = Math.min(r.bottom, sr.bottom, vp.bottom);
    const pt = localDevPointFromRect(ev.clientX, ev.clientY, r, canvas.width || S.cssW, canvas.height || S.cssH, S.zoom);
    if (ev.clientX < visL || ev.clientX >= visR || ev.clientY < visT || ev.clientY >= visB) pt.inside = false;
    return pt;
  }

  function followLink(navUrl, inNewTab = false) {
    if (!navUrl) return false;
    if (navUrl.startsWith("#")) {
      scrollTo(0);
      return true;
    }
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
    if (!d) return;
    if (devPt && !devPt.inside) return;
    if (d.kind === "html" || d.kind === "pdf") {
      if (S.frameInteractive === false) return;
      const r = (devPt && S.presentedFrameId > 0 && W.e.browser_web_click_dev_json)
        ? W.callJson("browser_web_click_dev_json", [S.presentedFrameId, devPt.ix, devPt.iy], false)
        : W.callJson("browser_web_click_json", [x, y, S.scrollY], false);
      if (!r || !r.ok) return;
      if (r.needs_js && r.hit_id && wasmProfile === "lean-web") {
        const navSeq0 = S.navSeq | 0;
        const inc0 = S.hostRealmEpoch || 1;
        const tok = { deadlineMs: performance.now() + 100, navSeq: navSeq0, inc: inc0, consumed: false };
        const applied = await runLazyJsForDoc(d, r.hit_id, "click");
        if (S.doc !== d || (S.navSeq | 0) !== navSeq0 || (S.hostRealmEpoch || 1) !== inc0) return;
        if (!applied || applied.ok === false || applied.default_prevented) return;
        if (!v17CheckClickToken(tok, performance.now(), S.navSeq | 0, S.hostRealmEpoch || 1)) return;
        if (r.nav_url && followLink(r.nav_url, inNewTab)) return;
      } else {
        if (followLink(r.nav_url, inNewTab)) return;
      }
      if (handleControlClick(r)) return;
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
      const TW = W.e.browser_aml_hidpi_click_json ? W : mediaWasm;
      if (!TW || !TW.e.browser_aml_hidpi_click_json) return;
      const src = capBytes(TE.encode(d.src), MAX_AML_BYTES);
      const r = TW.withStrings([src], (s) =>
        TW.callJson("browser_aml_hidpi_click_json", [...s, S.stateN, S.scrollY, S.cssW, S.cssH, S.dprQ4, x, y]));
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
    if (!d || (d.kind !== "html" && d.kind !== "pdf")) {
      viewport.style.cursor = "default";
      viewport.classList.remove("pointer", "text");
      pill.classList.remove("show");
      return;
    }
    let cursor = "default";
    let href = "";
    if (W.e.browser_web_hover_info_json) {
      const r = W.callJson("browser_web_hover_info_json", [x, y + S.scrollY]);
      cursor = (r && r.cursor) || "default";
      href = r && r.href ? resolveHref(r.href, d.url) : "";
    } else {
      const r = W.callJson("browser_web_hover_json", [x, y, S.scrollY]);
      href = r && r.href ? resolveHref(r.href, d.url) : "";
      cursor = r && (r.interactive || href) ? "pointer" : "default";
    }
    viewport.style.cursor = cursor;
    viewport.classList.toggle("pointer", cursor === "pointer");
    viewport.classList.toggle("text", cursor === "text");
    if (href) {
      pill.textContent = stripChromeBidi(href);
      pill.classList.add("show");
    } else pill.classList.remove("show");
  }

  function updateDragSelect() {
    S.sel.raf = 0;
    const d = S.doc;
    if (!d || (d.kind !== "html" && d.kind !== "pdf") || !W.e.browser_web_select_text_json) return;
    const r = W.callJson("browser_web_select_text_json", [S.sel.x0, S.sel.y0, S.sel.x1, S.sel.y1]);
    S.sel.text = r && typeof r.text === "string" ? r.text : "";
    S.sel.rects = r && Array.isArray(r.rects) ? r.rects : [];
    redrawOverlay();
  }

  // Native UIScrollView / browser scroll container drives 120Hz iOS momentum, rubber-band bounce,
  // tap-status-bar-to-top, and desktop trackpad/wheel inertia; Wasm repaints the sticky canvas on scroll.
  scroller.addEventListener("scroll", () => {
    const max = Math.max(0, S.contentH - S.cssH);
    const ny = Math.round(clamp(scroller.scrollTop / S.zoom, 0, max));
    if (ny !== S.scrollY) {
      S.scrollY = ny;
      positionField();
      requestPaint();
    }
  }, { passive: true });

  canvas.addEventListener("pointerdown", (ev) => {
    if (ev.pointerType !== "mouse" || ev.button !== 0) return;
    if (!S.doc || (S.doc.kind !== "html" && S.doc.kind !== "pdf")) return;
    if (!canDispatchPageInput(S)) return;
    const p = localPoint(ev);
    S.sel.dragging = true;
    S.sel.suppressClick = false;
    S.sel.x0 = p.x;
    S.sel.y0 = p.y + S.scrollY;
    S.sel.x1 = p.x;
    S.sel.y1 = p.y + S.scrollY;
  });

  canvas.addEventListener("pointerup", () => {
    S.sel.dragging = false;
  });
  canvas.addEventListener("pointercancel", () => {
    S.sel.dragging = false;
  });

  canvas.addEventListener("click", (ev) => {
    if (S.sel.suppressClick) {
      S.sel.suppressClick = false;
      return;
    }
    if (S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf") && !canDispatchPageInput(S)) return;
    clearSelection(true);
    const p = localPoint(ev);
    if (p.inside) click(p.x, p.y, ev.ctrlKey || ev.metaKey, p);
  });
  canvas.addEventListener("auxclick", (ev) => {
    if (ev.button !== 1) return;
    if (S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf") && !canDispatchPageInput(S)) return;
    ev.preventDefault();
    const p = localPoint(ev);
    if (p.inside) click(p.x, p.y, true, p);
  });

  canvas.addEventListener("pointermove", (ev) => {
    if (ev.pointerType !== "mouse") return;
    if (S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf") && !canDispatchPageInput(S)) return;
    const p = localPoint(ev);
    if (S.sel.dragging) {
      const py = p.y + S.scrollY;
      const dist = Math.hypot(p.x - S.sel.x0, py - S.sel.y0);
      if (dist > 6) {
        S.sel.suppressClick = true;
        S.sel.x1 = p.x;
        S.sel.y1 = py;
        if (!S.sel.raf) S.sel.raf = requestAnimationFrame(updateDragSelect);
      }
      return;
    }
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
    S.sel.dragging = false;
    pill.classList.remove("show");
    viewport.style.cursor = "default";
    viewport.classList.remove("pointer", "text");
  });

  // Drag-and-drop local .pdf files straight into the Zero-Cap PDF viewer (0 network, 0 browser PDF plugin).
  viewport.addEventListener("dragover", (ev) => {
    if (ev.dataTransfer && Array.from(ev.dataTransfer.types || []).includes("Files")) {
      ev.preventDefault();
      viewport.classList.add("drop-active");
    }
  });
  viewport.addEventListener("dragleave", (ev) => {
    if (!viewport.contains(ev.relatedTarget)) viewport.classList.remove("drop-active");
  });
  viewport.addEventListener("drop", async (ev) => {
    ev.preventDefault();
    viewport.classList.remove("drop-active");
    const file = ev.dataTransfer && ev.dataTransfer.files && ev.dataTransfer.files[0];
    if (!file) return;
    if (typeof file.size === "number" && file.size > MAX_PDF_BYTES) {
      showSubPill("PDF exceeds 4 MiB limit", 2000);
      return;
    }
    try {
      const ab = await file.arrayBuffer();
      const bytes = new Uint8Array(ab);
      if (!isPdfBytes(bytes) && !/\.pdf$/i.test(file.name)) {
        showSubPill("Drop a .pdf file to open zero-cap", 1800);
        return;
      }
      if (bytes.length > MAX_PDF_BYTES) {
        showSubPill("PDF exceeds 4 MiB limit", 2000);
        return;
      }
      cancelNav();
      const prev = snapshot();
      if (prev) {
        S.back.push(prev);
        S.fwd = [];
        updateNavButtons();
      }
      show({ kind: "pdf", url: `file://${file.name}`, pdfBytes: bytes, title: file.name, via: "local-pdf" });
    } catch {
      showSubPill("Could not read dropped PDF", 1800);
    }
  });

  const TEXT_CTL_KINDS = new Set(["input", "text", "search", "url", "email", "textarea", "password"]);

  let focusedNonTextCtl = null;

  // Cycle keyboard focus across form controls inside the active WebPage via browser_web_focus_next_json.
  // Returns false at Tab boundaries so focus exits cleanly back to the browser chrome.
  function focusNextControl(dir) {
    const d = S.doc;
    if (!d || (d.kind !== "html" && d.kind !== "pdf") || !W.e.browser_web_focus_next_json) return false;
    const prevIdx = S.focusIdx;
    const r = W.callJson("browser_web_focus_next_json", [prevIdx, dir]);
    if (!r || !r.ok || r.action !== "focus" || !r.ctl) {
      focusedNonTextCtl = null;
      return false;
    }
    const nextIdx = r.index | 0;
    const total = r.count | 0;
    if (total > 0 && prevIdx >= 0 && ((dir > 0 && nextIdx <= prevIdx) || (dir < 0 && nextIdx >= prevIdx))) {
      S.focusIdx = -1; focusedNonTextCtl = null;
      focusedNonTextCtl = null;
      closeField(true);
      return false;
    }
    S.focusIdx = nextIdx;
    const y = r.y | 0;
    const h = Math.max(24, r.h | 0);
    if (y < S.scrollY + 8 || y + h > S.scrollY + S.cssH - 8) {
      scrollTo(y - Math.floor(S.cssH / 3));
    }
    if (TEXT_CTL_KINDS.has(r.kind)) {
      focusedNonTextCtl = null;
      openField(r, r.kind);
    } else {
      focusedNonTextCtl = r;
      closeField(true);
      repaint();
      showSubPill(`Focus: ${r.name || r.ctl || r.kind} (${nextIdx + 1}/${total}) - Enter/Space to activate`, 1600);
    }
    return true;
  }

  viewport.addEventListener("keydown", (ev) => {
    // Keys typed into the floating form field must reach it, not scroll the page.
    if (ev.target === fieldInput || ev.target === fieldArea) return;
    if (S.doc && (S.doc.kind === "html" || S.doc.kind === "pdf") && !canDispatchPageInput(S)) return;
    if ((ev.key === "Enter" || ev.key === " ") && focusedNonTextCtl && !ev.ctrlKey && !ev.metaKey && !ev.altKey) {
      ev.preventDefault();
      // Preserve KEYBOARD gesture kind: route strictly through Wasm browser_web_key_json (never synthetic pointer click!).
      if (W.e.browser_web_key_json && S.doc && S.doc.kind === "html") {
        const kr = W.withStrings([ev.key], (k) => W.callJson("browser_web_key_json", [...k, ev.shiftKey ? 1n : 0n]));
        if (kr && kr.ok && kr.changed) repaint();
      }
      return;
    }
    if (ev.key === "Tab" && !ev.ctrlKey && !ev.metaKey && !ev.altKey) {
      if (W.e.browser_web_key_json && S.doc && S.doc.kind === "html") {
        const kr = W.withStrings(["Tab"], (k) => W.callJson("browser_web_key_json", [...k, ev.shiftKey ? 1n : 0n]));
        if (kr && kr.ok && kr.changed) {
          ev.preventDefault();
          S.v13FocusedId = kr.focused_id || "";
          repaint();
          return;
        }
      }
      if (focusNextControl(ev.shiftKey ? -1 : 1)) {
        ev.preventDefault();
        return;
      }
    }
    if (S.v13FocusedId && W.e.browser_web_key_json && S.doc && S.doc.kind === "html" &&
        !ev.ctrlKey && !ev.metaKey && !ev.altKey &&
        (ev.key === "Enter" || ev.key === "Backspace" || ev.key.length === 1)) {
      const kr = W.withStrings([ev.key], (k) => W.callJson("browser_web_key_json", [...k, ev.shiftKey ? 1n : 0n]));
      if (kr && kr.ok && kr.changed) {
        ev.preventDefault();
        repaint();
        return;
      }
    }
    const page = S.cssH * 0.9;
    const keys = { ArrowDown: 40, ArrowUp: -40, PageDown: page, PageUp: -page, " ": ev.shiftKey ? -page : page };
    if (ev.key in keys) {
      ev.preventDefault();
      scrollTo(S.scrollY + keys[ev.key]);
    } else if (ev.key === "Home") scrollTo(0);
    else if (ev.key === "End") scrollTo(S.contentH);
  });

  document.addEventListener("keydown", (ev) => {
    const inEditable = ev.target && (ev.target.tagName === "INPUT" || ev.target.tagName === "TEXTAREA");
    const mod = ev.ctrlKey || ev.metaKey;
    const key = ev.key.toLowerCase();
    if (mod && !ev.altKey && key === "c" && !inEditable && S.sel.text) {
      ev.preventDefault();
      const txt = S.sel.text;
      if (navigator.clipboard && navigator.clipboard.writeText) {
        navigator.clipboard.writeText(txt).then(() => showSubPill("Copied", 1400), () => showSubPill("Copied", 1400));
      } else showSubPill("Copied", 1400);
    } else if (mod && key === "l") {
      ev.preventDefault();
      urlInput.focus();
      urlInput.select();
    } else if (mod && !ev.altKey && key === "f") {
      ev.preventDefault();
      openFind();
    } else if ((mod && !ev.altKey && key === "t") || (ev.altKey && key === "t")) {
      ev.preventDefault();
      newTab();
    } else if ((mod && !ev.altKey && key === "w") || (ev.altKey && key === "w")) {
      if (tabs.length > 1) {
        ev.preventDefault();
        closeTab(active);
      }
    } else if (mod && !ev.altKey && (ev.key === "=" || ev.key === "+")) {
      ev.preventDefault();
      setZoom(S.zoom + ZOOM_STEP);
    } else if (mod && !ev.altKey && ev.key === "-") {
      ev.preventDefault();
      setZoom(S.zoom - ZOOM_STEP);
    } else if (mod && !ev.altKey && ev.key === "0") {
      ev.preventDefault();
      setZoom(1.0);
    } else if (ev.altKey && ev.key === "ArrowLeft") {
      ev.preventDefault();
      goBack();
    } else if (ev.altKey && ev.key === "ArrowRight") {
      ev.preventDefault();
      goForward();
    }
  });

  // ----- chrome events & V12 BM25 omnibox autocomplete -----

  const omniState = { hits: [], idx: -1, timer: 0, query: "" };

  function closeOmniDrop() {
    clearTimeout(omniState.timer);
    omniState.hits = [];
    omniState.idx = -1;
    omniState.query = "";
    urlInput.removeAttribute("aria-activedescendant");
    if (omniDrop) {
      omniDrop.hidden = true;
      omniDrop.textContent = "";
    }
    urlInput.setAttribute("aria-expanded", "false");
  }

  function buildOmniboxDocs() {
    const MAX_DOCS = 1024;
    const docs = [];
    let id = 1;
    const pushDoc = (kind, url, title, visits) => {
      if (docs.length >= MAX_DOCS || !url) return;
      docs.push({ id: id++, kind, url: String(url).slice(0, 512), title: String(title || url).slice(0, 256), visits });
    };
    for (const b of S.library.bookmarks || []) {
      if (b && b[0]) pushDoc("bookmark", b[0], b[1] || b[0], 10);
    }
    for (const h of S.library.history || []) {
      if (h && h[0]) pushDoc("history", h[0], h[1] || h[0], 3);
    }
    for (const t of tabs) {
      const u = (t && t.doc && t.doc.url) || "";
      const tt = (t && t.doc && t.doc.title) || u;
      if (u) pushDoc("tab", u, tt, 5);
    }
    const builtins = [
      ["aml://home", "AlienBrowser Home"],
      ["about:pdf", "Pure Alien Zero-Cap PDF Viewer Demo"],
      ["about:audio", "Pure Alien WAV/FLAC PCM Audio Demo"],
      ["aml://html-js-demo", "Interactive JS-DOM Demo (classList, dataset, setTimeout, fetch)"],
      ["aml://aml-demo", "Native AML v1 Binary (.amlb) Demo"],
      ["https://example.com/", "Example Domain"],
      ["https://en.wikipedia.org/wiki/WebAssembly", "WebAssembly - Wikipedia"],
    ];
    for (const [u, tt] of builtins) {
      pushDoc("bookmark", u, tt, 2);
    }
    return docs;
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
      const btn = document.createElement("button");
      btn.type = "button";
      btn.id = `omni-opt-${i}`;
      btn.className = "omni-item" + (i === omniState.idx ? " active" : "");
      btn.setAttribute("role", "option");
      btn.setAttribute("aria-selected", String(i === omniState.idx));

      const badgeEl = document.createElement("span");
      const k = h.kind === "bookmark" ? "BM" : h.kind === "tab" ? "TAB" : "HIST";
      badgeEl.className = "omni-badge " + (h.kind === "bookmark" ? "bm" : h.kind === "tab" ? "tab" : "hist");
      badgeEl.textContent = k;

      const txt = document.createElement("span");
      txt.className = "omni-text";
      const ttl = document.createElement("span");
      ttl.className = "omni-title";
      ttl.textContent = stripChromeBidi(h.title || h.url || "");
      const urlEl = document.createElement("span");
      urlEl.className = "omni-url";
      urlEl.textContent = stripChromeBidi(h.url || "");
      txt.appendChild(ttl);
      txt.appendChild(urlEl);

      btn.appendChild(badgeEl);
      btn.appendChild(txt);
      btn.addEventListener("click", (ev) => {
        ev.preventDefault();
        closeOmniDrop();
        urlInput.value = h.url || "";
        navigate(h.url || "");
        urlInput.blur();
        viewport.focus({ preventScroll: true });
      });
      omniDrop.appendChild(btn);
    });
    if (omniState.idx >= 0 && omniState.idx < omniState.hits.length) {
      urlInput.setAttribute("aria-activedescendant", `omni-opt-${omniState.idx}`);
    } else {
      urlInput.removeAttribute("aria-activedescendant");
    }
    omniDrop.hidden = false;
    urlInput.setAttribute("aria-expanded", "true");
  }

  async function runOmniboxSearch() {
    const q = urlInput.value.trim();
    if (!q || !W) {
      closeOmniDrop();
      return;
    }
    const TW = W.e.browser_omnibox_search_json ? W : await loadMediaWasm().catch(() => null);
    if (!TW || !TW.e.browser_omnibox_search_json || urlInput.value.trim() !== q) {
      closeOmniDrop();
      return;
    }
    const docs = buildOmniboxDocs();
    let docsJson = JSON.stringify(docs);
    while (docs.length > 0 && TE.encode(docsJson).length > 524288) {
      docs.pop();
      docsJson = JSON.stringify(docs);
    }
    const hits = TW.withStrings([TE.encode(docsJson), capBytes(TE.encode(q), 256)], (ds, qs) =>
      TW.callJson("browser_omnibox_search_json", [...ds, ...qs]));
    if (urlInput.value.trim() !== q) return;
    omniState.query = q;
    omniState.hits = Array.isArray(hits) ? hits.slice(0, 8) : [];
    omniState.idx = -1;
    renderOmniDrop();
  }

  urlForm.addEventListener("submit", (ev) => {
    ev.preventDefault();
    const curQ = urlInput.value.trim();
    const canPick =
      omniState.idx >= 0 && omniState.hits[omniState.idx] && omniState.query === curQ;
    const pick = canPick ? omniState.hits[omniState.idx].url : urlInput.value;
    closeOmniDrop();
    navigate(pick);
    urlInput.blur();
    viewport.focus({ preventScroll: true });
  });
  urlInput.addEventListener("focus", () => setTimeout(() => urlInput.select(), 0));
  urlInput.addEventListener("input", () => {
    clearTimeout(omniState.timer);
    omniState.idx = -1;
    omniState.hits = [];
    omniState.query = "";
    urlInput.removeAttribute("aria-activedescendant");
    if (omniDrop) {
      omniDrop.hidden = true;
      omniDrop.textContent = "";
      urlInput.setAttribute("aria-expanded", "false");
    }
    omniState.timer = setTimeout(runOmniboxSearch, 35);
  });
  urlInput.addEventListener("keydown", (ev) => {
    if (omniState.hits.length) {
      if (ev.key === "ArrowDown") {
        ev.preventDefault();
        omniState.idx = (omniState.idx + 1) % omniState.hits.length;
        renderOmniDrop();
        return;
      }
      if (ev.key === "ArrowUp") {
        ev.preventDefault();
        omniState.idx = (omniState.idx - 1 + omniState.hits.length) % omniState.hits.length;
        renderOmniDrop();
        return;
      }
    }
    if (ev.key === "Escape") {
      if (omniState.hits.length) {
        ev.preventDefault();
        closeOmniDrop();
        return;
      }
      if (S.doc) {
        urlInput.value = S.doc.url;
        urlInput.blur();
      }
    }
  });
  urlInput.addEventListener("blur", (ev) => {
    if (omniDrop && ev.relatedTarget && omniDrop.contains(ev.relatedTarget)) return;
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
      for (const [od, ob] of others) {
        if (od && !od.hidden) {
          od.hidden = true;
          if (ob) ob.setAttribute("aria-pressed", "false");
        }
      }
    }
    return open;
  }

  // ----- 1-Click Reader Mode -----

  async function toggleReaderMode() {
    S.focusIdx = -1; focusedNonTextCtl = null; closeField(false);
    const d = S.doc;
    if (!d || d.kind !== "html") {
      showSubPill("Reader Mode is available on HTML pages", 1600);
      return;
    }
    if (d.readerOn && d.readerOrig) {
      const orig = d.readerOrig;
      d.readerOn = false;
      d.readerOrig = null;
      if (btnReader) btnReader.setAttribute("aria-pressed", "false");
      d.loadGen = (d.loadGen || 0) + 1;
      d.jsState = {};
      d.jsFetchCache = {};
      d.jsLastApplyJson = null;
      d.jsClickKeys = [];
      d.jsBooted = false;
      d.jsBooting = false;
      d.src = orig.src;
      d.title = orig.title;
      d.themed = orig.themed;
      d.url = orig.url;
      d.base = orig.base;
      renderDoc();
      scrollTo(orig.scrollY || 0);
      startSubresources();
      showSubPill("Original page restored", 1400);
      return;
    }
    // Generation-gated Safe Reader Mode publication barrier (§10.1.3):
    // 1. Capture both S.navSeq and d.loadGen BEFORE awaiting lazy Media (no premature teardown if Media fails!).
    const startNavSeq = S.navSeq;
    const startGen = d.loadGen || 0;
    const MAX_READER_HTML_BYTES = 2 * 1024 * 1024;
    let r = null;
    if (W.e.browser_web_reader_mode_json) {
      r = W.callJson("browser_web_reader_mode_json", []);
    } else {
      const MW = await loadMediaWasm().catch(() => null);
      // 2. Indivisible pre-commit generation + navigation recheck after awaiting lazy Media!
      if (S.navSeq !== startNavSeq || S.doc !== d || (d.loadGen || 0) !== startGen) return;
      if (MW && MW.e.browser_media_reader_mode_json) {
        r = MW.withStrings([capBytes(TE.encode(d.src), MAX_READER_HTML_BYTES), capBytes(TE.encode(d.title || "Reader"), 1024)],
          (hs, ts) => MW.callJson("browser_media_reader_mode_json", [...hs, ...ts, BigInt(S.cssW), BigInt(prefersDark() ? 1 : 0)]));
      }
    }
    if (S.navSeq !== startNavSeq || S.doc !== d || (d.loadGen || 0) !== startGen) return;
    if (!r || !r.ok || !r.html) {
      showSubPill("Reader Mode unavailable on this page", 1800);
      return;
    }
    // 3. Commit teardown atomically ONLY after extraction succeeds & generation matches!
    d.loadGen = startGen + 1;
    abortSubresources();
    d.jsState = {};
    d.jsFetchCache = {};
    d.jsLastApplyJson = null;
    d.jsClickKeys = [];
    d.jsBooted = false;
    d.jsBooting = false;
    try {
      if (jsWasm && jsWasm.e.browser_js_realm_reset_v15) jsWasm.e.browser_js_realm_reset_v15();
      if (W.e.browser_web_clear_subresources) W.e.browser_web_clear_subresources();
    } catch {}
    d.readerOrig = { src: d.src, title: d.title, themed: d.themed, url: d.url, base: d.base, scrollY: S.scrollY };
    d.readerOn = true;
    if (btnReader) btnReader.setAttribute("aria-pressed", "true");
    d.src = r.html;
    d.title = r.title ? `${r.title} (Reader)` : d.title;
    d.themed = true;
    d.base = "about:reader";
    S.scrollY = 0;
    scroller.scrollTop = 0;
    renderDoc();
    const words = r.word_count ?? r.words ?? 0;
    const secs = r.est_read_sec ?? r.read_sec ?? 0;
    const mins = r.est_read_min ?? (secs > 0 ? Math.max(1, Math.ceil(secs / 60)) : 0);
    showSubPill(`Reader Mode: ${words} words (${mins} min read)`, 2000);
  }

  // ----- Persistent Bookmarks & History (CRC32C + salt-bound corruption/truncation-checked ADML v1 WAL) -----

  const MAX_WAL_FIELD_BYTES = 4000;
  const MAX_WAL_EXPORT_BYTES = 2 * 1024 * 1024;

  function trimUtf8(str, maxBytes) {
    const s = String(str || "");
    if (TE.encode(s).length <= maxBytes) return s;
    let out = "";
    let used = 0;
    for (const ch of s) {
      const n = TE.encode(ch).length;
      if (used + n > maxBytes) break;
      out += ch;
      used += n;
    }
    return out;
  }

  function sanitizeWalPair(url, title) {
    const u = String(url || "");
    if (!u || TE.encode(u).length > MAX_WAL_FIELD_BYTES) return null;
    return [u, trimUtf8(title || u, MAX_WAL_FIELD_BYTES)];
  }

  // O(1) fixed-offset ASCII case-insensitive prefix match (never scans past needle length).
  function startsWithAsciiCI(src, needleLower, pos) {
    const m = needleLower.length;
    if (pos + m > src.length) return false;
    for (let j = 0; j < m; j += 1) {
      let c = src.charCodeAt(pos + j);
      if (c >= 65 && c <= 90) c += 32;
      if (c !== needleLower.charCodeAt(j)) return false;
    }
    return true;
  }

  // Strictly O(n) zero-allocation ASCII case-insensitive substring search (used only for closing tags).
  function indexOfAsciiCI(src, needleLower, from) {
    const n = src.length;
    const m = needleLower.length;
    if (m === 0) return from;
    const first = needleLower.charCodeAt(0);
    for (let i = from; i <= n - m; i += 1) {
      let c = src.charCodeAt(i);
      if (c >= 65 && c <= 90) c += 32;
      if (c === first && startsWithAsciiCI(src, needleLower, i)) return i;
    }
    return -1;
  }

  // Linear O(n) HTML text extractor (bounded to 128 KiB, zero regex, zero toLowerCase(), exact offsets).
  function stripHtmlLinear(raw, maxBytes = 131072) {
    const src = String(raw || "").slice(0, maxBytes);
    const parts = [];
    let i = 0;
    const n = src.length;
    const isTagBound = (idx) => {
      if (idx >= n) return true;
      const c = src.charCodeAt(idx);
      return c <= 32 || c === 47 || c === 62;
    };
    while (i < n) {
      const lt = src.indexOf("<", i);
      if (lt < 0) { parts.push(src.slice(i)); break; }
      if (lt > i) parts.push(src.slice(i, lt));
      if (startsWithAsciiCI(src, "script", lt + 1) && isTagBound(lt + 7)) {
        const end = indexOfAsciiCI(src, "</script>", lt + 7);
        i = end < 0 ? n : end + 9;
        parts.push(" ");
      } else if (startsWithAsciiCI(src, "style", lt + 1) && isTagBound(lt + 6)) {
        const end = indexOfAsciiCI(src, "</style>", lt + 6);
        i = end < 0 ? n : end + 8;
        parts.push(" ");
      } else {
        const gt = src.indexOf(">", lt + 1);
        i = gt < 0 ? n : gt + 1;
        parts.push(" ");
      }
    }
    return parts.join("");
  }

  // Lazy opt-in AlienFS OPFS/IDB A/B persistence handle & serialized library commit queue (0 B cold-boot cost).
  let alienFsPersistPromise = null;
  let alienFsQueue = Promise.resolve();
  let alienFsHydrated = false;
  function ensureAlienFsPersist() {
    if (!alienFsPersistPromise) {
      alienFsPersistPromise = import(`./browser_persist_alienfs.mjs?v=${ASSET_VER}`)
        .then((m) => m.createAlienFsPersist("alien_browser_state"))
        .catch(() => null);
    }
    return alienFsPersistPromise;
  }

  function mergeLibraryEntries(existing, incoming, cap = 256) {
    const mp = new Map();
    for (const x of incoming || []) {
      if (Array.isArray(x) && x.length === 2) {
        const p = sanitizeWalPair(x[0], x[1]);
        if (p) mp.set(p[0], p);
      }
    }
    for (const x of existing || []) {
      if (Array.isArray(x) && x.length === 2) {
        const p = sanitizeWalPair(x[0], x[1]);
        if (p) mp.set(p[0], p);
      }
    }
    const vals = [...mp.values()];
    return vals.length > cap ? vals.slice(vals.length - cap) : vals;
  }

  // Lazy opt-in On-Device Reader AI Summarize (0 B cold-boot cost; zero cold fetches).
  let readerAiModPromise = null;
  async function runReaderAiSummarize() {
    const d = S.doc;
    if (!d || !d.src) {
      showSubPill("Open a page first to summarize", 1600);
      return;
    }
    try {
      if (!readerAiModPromise) readerAiModPromise = import(`./browser_reader_ai.mjs?v=${ASSET_VER}`);
      const ai = await readerAiModPromise;
      const plain = stripHtmlLinear(d.src, 131072);
      const res = ai.summarizeReaderText(plain, { maxBullets: 3, title: d.title || "" });
      const topLine = res.bullets && res.bullets.length ? res.bullets[0] : "No summary sentences found";
      showSubPill(`AI Summary (${res.wasmTier}/${res.sentences} sents): ${topLine.slice(0, 120)}`, 5000);
      const btnAi = $("btn-reader-ai");
      if (btnAi) btnAi.setAttribute("aria-pressed", "true");
    } catch (err) {
      showSubPill(`Reader AI error: ${err?.message || err}`, 2200);
    }
  }
  const btnReaderAi = $("btn-reader-ai");
  if (btnReaderAi) btnReaderAi.addEventListener("click", () => { void runReaderAiSummarize(); });

  // Unlocked hydration body (invoked strictly inside `alienFsQueue` -- zero self-deadlock).
  async function hydrateAlienFsUnlocked() {
    if (alienFsHydrated) return;
    let hasV14 = false;
    let legacyWalB64 = null;
    try {
      hasV14 = localStorage.getItem("alien_browser_alienfs_v14") === "1";
      legacyWalB64 = localStorage.getItem(WAL_STORAGE_KEY);
    } catch {}
    if (!hasV14 && !legacyWalB64) { alienFsHydrated = true; return; }
    const be = await ensureAlienFsPersist();
    if (!be) { alienFsHydrated = true; return; }
    try {
      const fr = await be.load();
      if (fr && fr.payload) {
        const parsed = JSON.parse(TD.decode(fr.payload));
        if (parsed && Array.isArray(parsed.bookmarks)) {
          S.library.bookmarks = mergeLibraryEntries(S.library.bookmarks, parsed.bookmarks, 256);
          S.library.history = mergeLibraryEntries(S.library.history, parsed.history, 256);
          S.library.walBytes = fr.payload.byteLength;
          S.library.walValid = !!be.durable;
        }
      } else if (legacyWalB64) {
        const MW = await loadMediaWasm();
        if (MW && MW.e.browser_storage_import_wal) {
          const bytes = base64ToBytes(legacyWalB64);
          const parsed = MW.withStrings([bytes, WAL_SALT], (w, s) =>
            MW.callJson("browser_storage_import_wal", [...w, ...s]));
          if (parsed && Array.isArray(parsed.bookmarks)) {
            const migBms = mergeLibraryEntries(S.library.bookmarks, parsed.bookmarks, 256);
            const migHist = mergeLibraryEntries(S.library.history, parsed.history, 256);
            const migBlob = TE.encode(JSON.stringify({ bookmarks: migBms, history: migHist }));
            if (migBlob.byteLength + 32 <= 262144) {
              // Atomic conditional migration under lock: never overwrites a frame committed concurrently by another tab.
              const res = await be.update((existingPayload) => {
                if (existingPayload) {
                  try {
                    const ex = JSON.parse(TD.decode(existingPayload));
                    if (ex && Array.isArray(ex.bookmarks)) {
                      S.library.bookmarks = mergeLibraryEntries(S.library.bookmarks, ex.bookmarks, 256);
                      S.library.history = mergeLibraryEntries(S.library.history, ex.history, 256);
                    }
                  } catch {}
                  return null;
                }
                S.library.bookmarks = migBms;
                S.library.history = migHist;
                return migBlob;
              });
              if (res) {
                S.library.walBytes = migBlob.byteLength;
                S.library.walValid = !!res.durable;
                if (res.durable) { try { localStorage.setItem("alien_browser_alienfs_v14", "1"); } catch {} }
              }
            }
          }
        }
      }
    } catch {
      S.library.walValid = false;
    } finally {
      alienFsHydrated = true;
      try { updateBookmarkButton(); } catch {}
    }
  }

  function hydrateAlienFsLibrary() {
    alienFsQueue = alienFsQueue.then(() => hydrateAlienFsUnlocked(), () => hydrateAlienFsUnlocked());
    return alienFsQueue;
  }

  function loadLibraryFromWal() {
    S.library = { bookmarks: [], history: [], walBytes: 0, walValid: true };
    if (!W || !W.e.browser_storage_import_wal) {
      // Zero cold fetches when neither V14 AlienFS state nor V13 legacy WAL exists.
      let needHydrate = false;
      try {
        needHydrate = localStorage.getItem("alien_browser_alienfs_v14") === "1" || !!localStorage.getItem(WAL_STORAGE_KEY);
      } catch {}
      if (needHydrate) void hydrateAlienFsLibrary();
      else alienFsHydrated = true;
      return;
    }
    let rawB64 = null;
    try { rawB64 = localStorage.getItem(WAL_STORAGE_KEY); } catch { return; }
    if (!rawB64) return;
    try {
      const bytes = base64ToBytes(rawB64);
      const parsed = W.withStrings([bytes, WAL_SALT], (w, s) =>
        W.callJson("browser_storage_import_wal", [...w, ...s]));
      if (!parsed || !Array.isArray(parsed.bookmarks) || !Array.isArray(parsed.history)) {
        // Fail closed cleanly on any corrupted or truncated WAL blob (CRC32C+salt integrity check, not cryptographic auth).
        S.library = { bookmarks: [], history: [], walBytes: 0, walValid: false };
        return;
      }
      S.library.bookmarks = parsed.bookmarks
        .filter((x) => Array.isArray(x) && x.length === 2)
        .map((x) => sanitizeWalPair(x[0], x[1]))
        .filter(Boolean);
      S.library.history = parsed.history
        .filter((x) => Array.isArray(x) && x.length === 2)
        .map((x) => sanitizeWalPair(x[0], x[1]))
        .filter(Boolean);
      S.library.walBytes = bytes.length;
      S.library.walValid = true;
    } catch {
      S.library = { bookmarks: [], history: [], walBytes: 0, walValid: false };
    }
  }

  const MAX_WAL_JSON_BYTES = 1800000;

  // Read latest WAL from localStorage and merge with in-memory bookmarks/history so concurrent windows
  // navigating do not clobber bookmarks added in another window.
  function readStoredWalSnapshot() {
    try {
      const b64 = localStorage.getItem(WAL_STORAGE_KEY);
      if (!b64 || !W || !W.e.browser_storage_import_wal) return null;
      const bytes = base64ToBytes(b64);
      if (!bytes.length || bytes.length > MAX_WAL_EXPORT_BYTES) return null;
      const parsed = W.withStrings([bytes, WAL_SALT], (w, s) =>
        W.callJson("browser_storage_import_wal", [...w, ...s]));
      if (!parsed || !Array.isArray(parsed.bookmarks) || !Array.isArray(parsed.history)) return null;
      return parsed;
    } catch { return null; }
  }

  function commitLibraryWalSync(bmDelta = null, attempt = 0) {
    if (!W || !W.e.browser_storage_export_wal) {
      // Optimistic in-memory update + serialized cross-tab atomic read-modify-write via `be.update(...)`.
      const applyDelta = (baseBms, delta) => {
        const bmMap = new Map();
        for (const x of baseBms || []) {
          if (Array.isArray(x) && x.length === 2) {
            const p = sanitizeWalPair(x[0], x[1]);
            if (p) bmMap.set(p[0], p);
          }
        }
        if (delta && delta.remove) bmMap.delete(delta.remove);
        else if (delta && delta.toggle) {
          const p = sanitizeWalPair(delta.toggle[0], delta.toggle[1]);
          if (p) {
            if (bmMap.has(p[0])) bmMap.delete(p[0]);
            else bmMap.set(p[0], p);
          }
        }
        const vals = [...bmMap.values()];
        return vals.length > 256 ? vals.slice(vals.length - 256) : vals;
      };
      const preBms = (S.library.bookmarks || []).map((x) => (Array.isArray(x) ? [...x] : x));
      S.library.bookmarks = applyDelta(preBms, bmDelta);
      const latestHistEntry = (S.library.history || []).length > 0 ? S.library.history[S.library.history.length - 1] : null;
      // Skip lazy AlienFS module fetch on fresh aml://home cold boot until the user bookmarks or navigates.
      const hasNonHome = S.library.bookmarks.length > 0 || (S.library.history || []).some((h) => Array.isArray(h) && h[0] && h[0] !== "about:home" && h[0] !== "aml://home");
      if (!bmDelta && !hasNonHome) return true;
      const deltaSnap = bmDelta ? { remove: bmDelta.remove || null, toggle: bmDelta.toggle ? [...bmDelta.toggle] : null } : null;
      const histSnap = latestHistEntry ? [...latestHistEntry] : null;
      alienFsQueue = alienFsQueue.then(async () => {
        if (!alienFsHydrated) await hydrateAlienFsUnlocked();
        const be = await ensureAlienFsPersist();
        if (!be) { S.library.walValid = false; return; }
        let committedBytes = 0;
        const res = await be.update((latestPayload) => {
          let diskBms = preBms;
          let diskHist = S.library.history || [];
          if (latestPayload) {
            try {
              const parsed = JSON.parse(TD.decode(latestPayload));
              if (parsed && Array.isArray(parsed.bookmarks)) diskBms = parsed.bookmarks;
              if (parsed && Array.isArray(parsed.history)) diskHist = parsed.history;
            } catch {}
          }
          const nextBms = applyDelta(diskBms, deltaSnap);
          let nextHist = histSnap ? mergeLibraryEntries([histSnap], diskHist, 256) : diskHist.slice(-256);
          let blob = TE.encode(JSON.stringify({ bookmarks: nextBms, history: nextHist }));
          while (blob.byteLength + 32 > 262144 && nextHist.length > 0) {
            nextHist = nextHist.slice(Math.ceil(nextHist.length / 2));
            blob = TE.encode(JSON.stringify({ bookmarks: nextBms, history: nextHist }));
          }
          if (blob.byteLength + 32 > 262144) throw new RangeError("ERR_QUOTA: 256 KiB ceiling exceeded");
          S.library.bookmarks = nextBms;
          S.library.history = nextHist;
          committedBytes = blob.byteLength;
          return blob;
        });
        S.library.walBytes = committedBytes;
        S.library.walValid = !!(res && res.durable);
        if (res && res.durable) {
          try { localStorage.setItem("alien_browser_alienfs_v14", "1"); } catch {}
        } else {
          showSubPill("Storage unavailable: library is session-only", 2200);
        }
        try { updateBookmarkButton(); } catch {}
      }).catch(() => {
        S.library.walValid = false;
      });
      return true;
    }
    const beforeRaw = (() => { try { return localStorage.getItem(WAL_STORAGE_KEY); } catch { return null; } })();
    const disk = readStoredWalSnapshot();
    const bmMap = new Map();
    const baseBms = disk ? disk.bookmarks : S.library.bookmarks;
    for (const x of baseBms) {
      if (Array.isArray(x) && x.length === 2) {
        const p = sanitizeWalPair(x[0], x[1]);
        if (p) bmMap.set(p[0], p);
      }
    }
    let deltaAction = "saved";
    if (bmDelta && bmDelta.remove) {
      bmMap.delete(bmDelta.remove);
      deltaAction = "removed";
    } else if (bmDelta && bmDelta.toggle) {
      const pair = bmDelta.toggle;
      if (bmMap.has(pair[0])) {
        bmMap.delete(pair[0]);
        deltaAction = "removed";
      } else {
        if (bmMap.size >= 256) {
          showSubPill("Bookmark limit (256) reached", 1800);
          return false;
        }
        bmMap.set(pair[0], pair);
        deltaAction = "added";
      }
    } else if (bmDelta && bmDelta.add) {
      if (!bmMap.has(bmDelta.add[0]) && bmMap.size >= 256) {
        showSubPill("Bookmark limit (256) reached", 1800);
        return false;
      }
      bmMap.set(bmDelta.add[0], bmDelta.add);
      deltaAction = "added";
    }
    let bms = Array.from(bmMap.values());
    const histMap = new Map();
    const baseHist = disk ? disk.history : S.library.history;
    for (const x of baseHist) {
      if (!Array.isArray(x) || x.length !== 2) continue;
      const p = sanitizeWalPair(x[0], x[1]);
      if (p) { histMap.delete(p[0]); histMap.set(p[0], p); }
    }
    if (bmDelta && bmDelta.histAdd) {
      const p = sanitizeWalPair(bmDelta.histAdd[0], bmDelta.histAdd[1]);
      if (p) {
        const curList = Array.from(histMap.values());
        const last = curList.length ? curList[curList.length - 1] : null;
        if (!bmDelta.add && !bmDelta.remove && !bmDelta.toggle && last && last[0] === p[0] && (!p[1] || last[1] === p[1])) {
          S.library.bookmarks = bms;
          S.library.history = curList.slice(-512);
          return "saved";
        }
        histMap.delete(p[0]);
        histMap.set(p[0], p);
      }
    }
    let hist = Array.from(histMap.values()).slice(-512);
    let payload = JSON.stringify({ bookmarks: bms, history: hist });
    while (TE.encode(payload).length > MAX_WAL_JSON_BYTES && hist.length > 0) {
      hist = hist.slice(Math.max(1, Math.floor(hist.length / 4)));
      payload = JSON.stringify({ bookmarks: bms, history: hist });
    }
    if (TE.encode(payload).length > MAX_WAL_JSON_BYTES) {
      showSubPill("WAL save skipped: payload exceeds 2 MiB budget", 2000);
      return false;
    }
    const walBytes = W.withStrings([payload, WAL_SALT], (j, s) =>
      W.callRawBytes("browser_storage_export_wal", [...j, ...s], W.json, 256 * 1024, MAX_WAL_EXPORT_BYTES));
    if (!walBytes || !walBytes.length) {
      showSubPill("WAL save failed: export rejected", 2000);
      return false;
    }
    try {
      const curRaw = localStorage.getItem(WAL_STORAGE_KEY);
      if (curRaw !== beforeRaw) {
        if (attempt < 3) return commitLibraryWalSync(bmDelta, attempt + 1);
        showSubPill("WAL save aborted: concurrent edit conflict", 2000);
        return false;
      }
      localStorage.setItem(WAL_STORAGE_KEY, bytesToBase64(walBytes));
      S.library.bookmarks = bms;
      S.library.history = hist;
      S.library.walBytes = walBytes.length;
      S.library.walValid = true;
      return deltaAction;
    } catch {
      showSubPill("WAL save failed: storage quota exceeded", 2000);
      return false;
    }
  }

  // Serialize cross-window WAL read-modify-write strictly INSIDE Web Locks API (`navigator.locks`) so
  // concurrent windows commit atomically once under the lock (best-effort CAS abort when Web Locks is absent).
  let walWriteQueue = Promise.resolve(true);
  function saveLibraryToWal(bmDelta = null) {
    const run = () => {
      if (typeof navigator !== "undefined" && navigator.locks && typeof navigator.locks.request === "function") {
        return navigator.locks.request("alien_browser_adml_wal_v1", () => commitLibraryWalSync(bmDelta, 0));
      }
      return Promise.resolve(commitLibraryWalSync(bmDelta, 0));
    };
    const p = walWriteQueue.then(run, run).catch(() => false);
    walWriteQueue = p;
    return p;
  }

  function isBookmarked(url) {
    return !!url && S.library.bookmarks.some((b) => b[0] === url);
  }

  function updateStarButton() {
    if (!btnStar) return;
    const on = !!(S.doc && isBookmarked(S.doc.url));
    btnStar.setAttribute("aria-pressed", String(on));
    btnStar.title = on ? "Remove bookmark (ADML v1 WAL)" : "Bookmark this page (ADML v1 WAL)";
  }

  async function toggleBookmark() {
    if (!S.doc || !S.doc.url) return;
    const pair = sanitizeWalPair(S.doc.url, tabTitle(S.doc));
    if (!pair) {
      showSubPill("URL too long for ADML v1 WAL (>4000 B)", 1800);
      return;
    }
    const res = await saveLibraryToWal({ toggle: pair });
    if (res === "added") showSubPill("Bookmarked (ADML v1 WAL)", 1400);
    else if (res === "removed") showSubPill("Bookmark removed", 1400);
    updateStarButton();
    renderLibraryDrawer();
  }

  function recordHistory(url, title) {
    const pair = sanitizeWalPair(url, title);
    if (!pair) return;
    saveLibraryToWal({ histAdd: pair }).then(() => {
      if (drawerLibrary && !drawerLibrary.hidden) renderLibraryDrawer();
    }).catch(() => {});
  }

  // Render bookmarks and history strictly with createElement + textContent (zero innerHTML with untrusted data).
  function renderLibraryDrawer() {
    if (!libBookmarks || !libHistory) return;
    if (libWalPill) {
      libWalPill.textContent = S.library.walValid
        ? `ADML v1 WAL (${S.library.walBytes} B)`
        : "ADML WAL reset";
      libWalPill.className = S.library.walValid ? "pill ok" : "pill err";
    }
    const fillList = (container, items, allowDelete, emptyMsg) => {
      container.textContent = "";
      if (!items.length) {
        const em = document.createElement("div");
        em.className = "lib-empty";
        em.textContent = emptyMsg;
        container.append(em);
        return;
      }
      for (let i = items.length - 1; i >= 0; i--) {
        const [u, t] = items[i];
        const row = document.createElement("div");
        row.className = "lib-item";
        row.setAttribute("role", "listitem");
        const btn = document.createElement("button");
        btn.type = "button";
        btn.className = "lib-link";
        btn.title = u;
        const ttl = document.createElement("span");
        ttl.className = "lib-title";
        ttl.textContent = t || u;
        const sub = document.createElement("span");
        sub.className = "lib-url";
        sub.textContent = u;
        btn.append(ttl, sub);
        btn.addEventListener("click", () => navigate(u));
        row.append(btn);
        if (allowDelete) {
          const del = document.createElement("button");
          del.type = "button";
          del.className = "lib-del";
          del.title = "Remove bookmark";
          del.setAttribute("aria-label", "Remove bookmark");
          del.textContent = "\u00d7";
          del.addEventListener("click", async () => {
            if (S.library.bookmarks.some((b) => b[0] === u)) {
              await saveLibraryToWal({ remove: u });
              updateStarButton();
              renderLibraryDrawer();
            }
          });
          row.append(del);
        }
        container.append(row);
      }
    };
    fillList(libBookmarks, S.library.bookmarks, true, "No bookmarks yet. Click the star icon to save a page.");
    fillList(libHistory, S.library.history, false, "No browsing history yet.");
  }

  if (btnReader) btnReader.addEventListener("click", toggleReaderMode);
  if (btnStar) btnStar.addEventListener("click", toggleBookmark);
  if (btnLibrary && drawerLibrary) {
    btnLibrary.addEventListener("click", () => {
      if (toggleDrawer(drawerLibrary, btnLibrary, [[drawerMarkup, btnMarkup], [drawerDev, btnDev]])) {
        renderLibraryDrawer();
      }
    });
  }
  async function rethemeCurrentDoc() {
    const d = S.doc;
    if (!d || d.live) return;
    const keepY = S.scrollY;
    if (d.readerOn && d.readerOrig) {
      const startNavSeq = S.navSeq;
      const startGen = d.loadGen || 0;
      const MW = await loadMediaWasm().catch(() => null);
      if (S.navSeq !== startNavSeq || S.doc !== d || (d.loadGen || 0) !== startGen || !d.readerOn) return;
      if (MW && MW.e.browser_media_reader_mode_json) {
        const r = MW.withStrings([capBytes(TE.encode(d.readerOrig.src), 2 * 1024 * 1024), capBytes(TE.encode(d.readerOrig.title || "Reader"), 1024)],
          (hs, ts) => MW.callJson("browser_media_reader_mode_json", [...hs, ...ts, BigInt(S.cssW), BigInt(prefersDark() ? 1 : 0)]));
        if (r && r.ok && r.html && S.doc === d && d.readerOn) {
          d.src = r.html;
          S.scrollY = keepY;
          renderDoc();
        }
      }
      return;
    }
    if (d.kind === "pdf") {
      S.scrollY = keepY;
      renderDoc();
      return;
    }
    if (d.errMeta) {
      const m = d.errMeta;
      d.src = errorPage(m.url, m.heading, m.detail, m.code);
      S.scrollY = keepY;
      renderDoc();
      return;
    }
    if (d.url === "about:audio") {
      d.src = audioDemoHtml();
      S.scrollY = keepY;
      renderDoc();
      return;
    }
    if (d.url && d.url.startsWith("aml://")) {
      const page = builtinPage(d.url);
      if (page) {
        d.kind = page.kind;
        d.src = page.src;
        S.scrollY = keepY;
        renderDoc();
      }
    }
  }

  if (btnHomeBrand) {
    btnHomeBrand.addEventListener("click", () => navigate(HOME_URL));
  }
  if (btnTheme) {
    const syncThemeBtn = () => btnTheme.setAttribute("aria-pressed", String(prefersDark()));
    syncThemeBtn();
    btnTheme.addEventListener("click", () => {
      const next = prefersDark() ? "light" : "dark";
      document.documentElement.dataset.theme = next;
      syncThemeBtn();
      rethemeCurrentDoc();
    });
  }
  btnMarkup.addEventListener("click", () => {
    if (toggleDrawer(drawerMarkup, btnMarkup, [[drawerDev, btnDev], [drawerLibrary, btnLibrary]])) {
      syncMarkup(true);
      markup.focus({ preventScroll: true });
    }
  });
  btnDev.addEventListener("click", () => {
    if (toggleDrawer(drawerDev, btnDev, [[drawerMarkup, btnMarkup], [drawerLibrary, btnLibrary]])) updateDevtools();
  });
  if (shieldBadge) {
    shieldBadge.addEventListener("click", () => {
      if (toggleDrawer(drawerDev, btnDev, [[drawerMarkup, btnMarkup], [drawerLibrary, btnLibrary]])) updateDevtools();
    });
  }

  // ----- Pure-Alien WAV PCM audio player (zero browser codec parsing) -----

  function fmtDur(ms) {
    const s = Math.max(0, Math.round((ms || 0) / 1000));
    return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, "0")}`;
  }

  function stopAudio() {
    if (S.audio.src) {
      try { S.audio.src.onended = null; } catch {}
      try { S.audio.src.stop(); } catch {}
      try { S.audio.src.disconnect(); } catch {}
      S.audio.src = null;
    }
    S.audio.playing = false;
    if (audioPlay) audioPlay.textContent = "\u25b6";
  }

  function closeAudio() {
    S.audioGen++;
    stopAudio();
    if (S.audio.ctx) {
      try { S.audio.ctx.close(); } catch {}
      S.audio.ctx = null;
    }
    if (W && W.pcm && W.pcm.ptr) {
      W.e.alien_wasm_free(W.pcm.ptr, W.pcm.cap);
      W.pcm = { ptr: 0, cap: 0 };
    }
    if (mediaWasm && mediaWasm.pcm && mediaWasm.pcm.ptr) {
      mediaWasm.e.alien_wasm_free(mediaWasm.pcm.ptr, mediaWasm.pcm.cap);
      mediaWasm.pcm = { ptr: 0, cap: 0 };
    }
    S.audio.buf = null;
    S.audio.info = null;
    if (audioPill) audioPill.hidden = true;
  }

  async function decodeAndLoadWav(wavBytes, label) {
    if (!wavBytes || !wavBytes.length || wavBytes.length > MAX_WAV_BYTES) return false;
    const doc = S.doc;
    const gen = S.audioGen;
    let host = W;
    let jsonFn = "browser_web_decode_audio_wav_json";
    let pcmFn = "browser_web_decode_audio_wav_pcm";
    if (wasmProfile === "lean-web") {
      try {
        host = await ensureMediaWasm();
        jsonFn = "browser_media_decode_audio_json";
        pcmFn = "browser_media_decode_audio_pcm";
      } catch {
        if (S.doc === doc && S.audioGen === gen) {
          showSubPill("Could not load alien_browser_media.wasm", 1800);
        }
        return false;
      }
      if (S.doc !== doc || S.audioGen !== gen) return false;
    }
    if (!host || !host.e[jsonFn] || !host.e[pcmFn]) return false;
    const info = host.withStrings([wavBytes], (b) => host.callJson(jsonFn, b));
    if (!info || !info.ok || !info.frames || !info.rate || !info.channels) {
      showSubPill(info && info.error ? info.error : "WAV/FLAC decode rejected", 1800);
      return false;
    }
    const needBytes = info.frames * info.channels * 2;
    const pcmBytes = host.withStrings([wavBytes], (b) =>
      host.callRawBytes(pcmFn, b, host.pcm, needBytes));
    if (!pcmBytes || pcmBytes.length < 2) {
      showSubPill("WAV PCM decode failed", 1800);
      return false;
    }
    stopAudio();
    const ch = info.channels;
    const frames = Math.floor(pcmBytes.length / (2 * ch));
    const dv = new DataView(pcmBytes.buffer, pcmBytes.byteOffset, pcmBytes.byteLength);
    const channels = Array.from({ length: ch }, () => new Float32Array(frames));
    for (let i = 0; i < frames; i++) {
      for (let c = 0; c < ch; c++) {
        const v = dv.getInt16((i * ch + c) * 2, true) / 32768.0;
        channels[c][i] = Number.isFinite(v) ? Math.max(-1.0, Math.min(1.0, v)) : 0.0;
      }
    }
    if (S.doc !== doc || S.audioGen !== gen) return false;
    S.audio.info = info;
    S.audio.buf = { rate: info.rate, channels, frames };
    S.audio.label = label || "WAV Audio";
    if (audioTitle) audioTitle.textContent = S.audio.label;
    if (audioTime) audioTime.textContent = fmtDur(info.duration_ms);
    if (audioSpec) audioSpec.textContent = `${info.rate} Hz \u00b7 ${ch}ch \u00b7 ${info.peak_dbfs} dBFS`;
    if (audioPlay) audioPlay.textContent = "\u25b6";
    if (audioPill) audioPill.hidden = false;
    return true;
  }

  async function toggleAudioPlay(ev) {
    if (ev && ev.isTrusted === false) return;
    const a = S.audio;
    if (!a.buf) return;
    if (a.playing) {
      stopAudio();
      return;
    }
    const AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) {
      showSubPill("WebAudio unavailable", 1600);
      return;
    }
    const navAtStart = S.navSeq;
    const genAtStart = ++S.audioGen;
    stopAudio();
    if (!a.ctx) a.ctx = new AC();
    if (a.ctx.state === "suspended") {
      try { await a.ctx.resume(); } catch { return; }
    }
    // Revalidate (navSeq, audioGen) after async ctx.resume() and immediately stop any prior node before start()!
    if (S.navSeq !== navAtStart || S.audioGen !== genAtStart || !S.audio.buf || !a.ctx) return;
    stopAudio();
    const abuf = a.ctx.createBuffer(a.buf.channels.length, a.buf.frames, a.buf.rate);
    for (let c = 0; c < a.buf.channels.length; c++) abuf.copyToChannel(a.buf.channels[c], c);
    const src = a.ctx.createBufferSource();
    src.buffer = abuf;
    src.connect(a.ctx.destination);
    src.onended = () => {
      if (S.audio.src === src) stopAudio();
    };
    a.src = src;
    a.playing = true;
    if (audioPlay) audioPlay.textContent = "\u23f8";
    src.start(0);
  }

  if (audioPlay) audioPlay.addEventListener("click", toggleAudioPlay);
  if (audioClose) audioClose.addEventListener("click", closeAudio);

  // ----- tabs -----

  function makeTab() {
    return { id: ++tabSeq, doc: null, back: [], fwd: [], title: "New Tab" };
  }

  function tabTitle(d) {
    if (!d) return "New Tab";
    return d.title || String(d.url || "").replace(/^https?:\/\//, "") || "New Tab";
  }

  // Store the active tab's live state (document snapshot with scroll, AML state and form values).
  function saveActiveTab() {
    if (!active) return;
    const snap = snapshot();
    if (snap) active.doc = snap;
    active.back = S.back;
    active.fwd = S.fwd;
    active.title = tabTitle(snap || active.doc);
  }

  function renderTabs() {
    tabsEl.textContent = "";
    for (const t of tabs) {
      const el = document.createElement("div");
      const on = t === active;
      el.className = on ? "tab active" : "tab";
      el.setAttribute("role", "tab");
      el.setAttribute("aria-selected", String(on));
      el.dataset.id = String(t.id);
      const d = on ? S.doc : t.doc;
      el.title = stripChromeBidi(d ? d.url : "New Tab");
      const label = document.createElement("span");
      label.className = "tab-title";
      label.textContent = stripChromeBidi(on ? tabTitle(S.doc) : t.title);
      const x = document.createElement("button");
      x.type = "button";
      x.className = "tab-close";
      x.title = "Close tab";
      x.setAttribute("aria-label", "Close tab");
      x.textContent = "\u00d7";
      el.append(label, x);
      tabsEl.append(el);
    }
    btnNewTab.disabled = tabs.length >= MAX_TABS;
    const a = tabsEl.querySelector(".tab.active");
    if (a && a.scrollIntoView) a.scrollIntoView({ block: "nearest", inline: "nearest" });
  }

  // Refresh only the active tab's label (called after every frame, so it must stay cheap).
  function updateTabLabel() {
    if (!active) return;
    const el = tabsEl.querySelector(".tab.active .tab-title");
    const t = stripChromeBidi(tabTitle(S.doc));
    if (el && el.textContent !== t) el.textContent = t;
    if (el && S.doc) {
      const safeUrl = stripChromeBidi(S.doc.url);
      if (el.parentElement.title !== safeUrl) el.parentElement.title = safeUrl;
    }
  }

  // Leave the active tab: stop its fetches, commit an open form field and snapshot it.
  function leaveTab() {
    cancelNav();
    closeField(true);
    abortSubresources();
    closeAudio();
    saveActiveTab();
  }

  function enterTab(t, url) {
    active = t;
    S.back = t.back;
    S.fwd = t.fwd;
    updateNavButtons();
    renderTabs();
    if (url === undefined && t.doc && !t.doc.streaming) {
      show(t.doc, t.doc.scrollY || 0, t.doc.stateN || 0);
    } else {
      S.doc = null;
      S.hasFrame = false;
      navigate(url || (t.doc ? t.doc.url : HOME_URL), { push: false });
    }
  }

  function newTab(url = HOME_URL) {
    if (tabs.length >= MAX_TABS) return;
    if (active) leaveTab();
    const t = makeTab();
    tabs.push(t);
    enterTab(t, url);
  }

  function switchTab(t) {
    if (!t || t === active) return;
    leaveTab();
    enterTab(t);
  }

  function closeTab(t) {
    const i = tabs.indexOf(t);
    if (i < 0) return;
    if (t !== active) {
      tabs.splice(i, 1);
      renderTabs();
      return;
    }
    cancelNav();
    closeField(false);
    abortSubresources();
    closeAudio();
    tabs.splice(i, 1);
    active = null;
    if (!tabs.length) newTab(HOME_URL);
    else enterTab(tabs[Math.min(i, tabs.length - 1)]);
  }

  tabsEl.addEventListener("click", (ev) => {
    const el = ev.target.closest(".tab");
    if (!el) return;
    const t = tabs.find((x) => String(x.id) === el.dataset.id);
    if (ev.target.closest(".tab-close")) closeTab(t);
    else switchTab(t);
  });
  tabsEl.addEventListener("auxclick", (ev) => {
    const el = ev.target.closest(".tab");
    if (ev.button !== 1 || !el) return;
    ev.preventDefault();
    closeTab(tabs.find((x) => String(x.id) === el.dataset.id));
  });
  btnNewTab.addEventListener("click", () => newTab());

  // ----- async external CSS + images (never blocks first paint) -----

  function showSubPill(text, hideMs = 0) {
    clearTimeout(showSubPill.t);
    if (!text) {
      subPill.classList.remove("show");
      return;
    }
    subPill.textContent = text;
    subPill.classList.add("show");
    if (hideMs) showSubPill.t = setTimeout(() => subPill.classList.remove("show"), hideMs);
  }

  function subProgress(st) {
    const parts = [];
    if (st.cssTotal) parts.push(`${st.cssOk}/${st.cssTotal} css`);
    if (st.imgTotal) parts.push(`${st.imgOk}/${st.imgTotal} imgs`);
    return parts.join(" \u00b7 ");
  }

  function abortSubresources() {
    if (S.sub) S.sub.ctl.abort();
    S.sub = null;
    clearTimeout(S.subTimer);
    S.subTimer = 0;
    showSubPill("");
  }

  // Fetch subresource bytes: direct CORS first, then the raw HTML relay; aborts with the page's controller.
  async function fetchSubBytes(url, signal, maxBytes) {
    const tries = [
      { url, ms: SUB_DIRECT_MS, opts: { mode: "cors" } },
      { url: PROXIES[0].wrap(url), ms: SUB_PROXY_MS, opts: {} },
    ];
    let last = null;
    for (const t of tries) {
      if (signal.aborted) throw new DOMException("aborted", "AbortError");
      const c = childSignal(signal, t.ms);
      try {
        const resp = await fetch(t.url, { ...t.opts, signal: c.signal, redirect: "follow", credentials: "omit" });
        if (!resp.ok) throw new Error(`HTTP ${resp.status}`);
        if ((parseInt(resp.headers.get("content-length") || "0", 10) || 0) > maxBytes) throw new Error("too large");
        const bytes = await readBoundedBytes(resp, maxBytes);
        return { bytes, type: (resp.headers.get("content-type") || "").toLowerCase() };
      } catch (err) {
        if (signal.aborted) throw err;
        last = err;
      } finally {
        c.done();
      }
    }
    throw last || new Error("fetch failed");
  }

  // Decode any browser-supported image (JPEG, lossy WebP, AVIF...) on the host and re-encode it as PNG, scaled to
  // `maxPx` pixels and SUB_IMG_MAX_SIDE per side, so Wasm32 can decode it.
  async function transcodeToPng(bytes, type, maxPx) {
    if (typeof createImageBitmap !== "function") return null;
    const bmp = await createImageBitmap(new Blob([bytes], { type: type || "application/octet-stream" }));
    try {
      const k = Math.min(1, SUB_IMG_MAX_SIDE / Math.max(bmp.width, bmp.height), Math.sqrt(maxPx / Math.max(1, bmp.width * bmp.height)));
      const w = Math.max(1, Math.round(bmp.width * k));
      const h = Math.max(1, Math.round(bmp.height * k));
      let blob;
      if (typeof OffscreenCanvas === "function") {
        const oc = new OffscreenCanvas(w, h);
        oc.getContext("2d").drawImage(bmp, 0, 0, w, h);
        blob = await oc.convertToBlob({ type: "image/png" });
      } else {
        const cv = document.createElement("canvas");
        cv.width = w;
        cv.height = h;
        cv.getContext("2d").drawImage(bmp, 0, 0, w, h);
        blob = await new Promise((res) => cv.toBlob(res, "image/png"));
      }
      return blob ? new Uint8Array(await blob.arrayBuffer()) : null;
    } finally {
      if (bmp.close) bmp.close();
    }
  }

  function addImage(url, bytes) {
    return W.withStrings([url, bytes], (u, b) => Number(W.e.browser_web_add_image(u[0].v, u[1], b[0].v, b[1])));
  }

  function putImageRgba(url, w, h, rgbaBytes) {
    return putImageRgbaOnWasm(W, url, w, h, rgbaBytes);
  }

  // Strictly decode untrusted image/SVG bytes inside the 64 MiB alien_browser_imgdec.wasm sandbox (fail closed).
  async function decodeImageViaMedia(bytes, isDataUri) {
    const iw = await loadImgdecWasm();
    if (!iw) return null;
    return decodeImageViaImgdecWasm(iw, bytes, isDataUri);
  }

  // Hand finished stylesheets to Wasm strictly in document order, so the cascade matches the page.
  function flushCss(st) {
    let added = false;
    while (st.cssNext < st.cssRes.length && st.cssRes[st.cssNext] !== undefined) {
      const res = st.cssRes[st.cssNext++];
      if (!res || !st.live()) continue;
      const css = capBytes(TE.encode(res.text), SUB_CSS_BYTES);
      const rc = W.withStrings([res.url, css], (u, c) => Number(W.e.browser_web_add_css(u[0].v, u[1], c[0].v, c[1])));
      if (rc === 0) {
        st.cssOk++;
        added = true;
      }
    }
    return added;
  }

  async function loadCss(st, url, idx) {
    let res = null;
    try {
      const { bytes } = await fetchSubBytes(url, st.ctl.signal, SUB_CSS_BYTES);
      res = { url, text: TD.decode(bytes) };
    } catch {}
    if (!st.live()) return;
    st.cssRes[idx] = res;
    if (flushCss(st)) scheduleSubPaint(st);
    showSubPill(subProgress(st));
  }

  async function loadImg(st, url) {
    try {
      const { bytes, type } = await fetchSubBytes(url, st.ctl.signal, SUB_IMG_BYTES);
      if (!st.live()) return;
      const headText = TD.decode(bytes.subarray(0, 4096)).replace(/^\uFEFF/, "").replace(/^(?:\s|<!--[\s\S]*?-->)*/, "");
      const isSvg = /svg/i.test(type || "") || /^(?:<\?xml|<svg)\b/i.test(headText);
      let rc = -1;
      if (wasmProfile === "full") {
        rc = addImage(url, bytes);
        if (rc !== 0 && !isSvg) {
          const png = await transcodeToPng(bytes, type, imagePxBudget(st.imgTotal)).catch(() => null);
          if (!st.live()) return;
          if (png) rc = addImage(url, png);
        }
      } else {
        // Strictly confine lean-mode image decoding to the 64 MiB alien_browser_imgdec.wasm sandbox (zero host fallback).
        const dec = await decodeImageViaMedia(bytes, false).catch(() => null);
        if (!st.live()) return;
        if (dec && st.live()) rc = putImageRgba(url, dec.w, dec.h, dec.rgba);
      }
      if (rc === 0) {
        st.imgOk++;
        scheduleSubPaint(st);
      }
    } catch {}
    if (st.live()) showSubPill(subProgress(st));
  }

  async function loadInlineMediaItem(st, item, expectedDomRev = 0) {
    try {
      if (!item || typeof item.key !== "string" || !item.key || typeof item.payload !== "string" || !item.payload) return;
      const isData = isInlineMediaDataUri(item);
      const dec = await decodeImageViaMedia(TE.encode(item.payload), isData).catch(() => null);
      if (!dec || !st.live()) return;
      if (expectedDomRev > 0 && W.e.browser_web_dom_tree_rev && Number(W.e.browser_web_dom_tree_rev()) !== expectedDomRev) return;
      if (putImageRgba(item.key, dec.w, dec.h, dec.rgba) === 0) {
        st.imgOk++;
        scheduleSubPaint(st);
      }
    } catch {}
  }

  // After a page finishes streaming, fetch up to SUB_MAX_CSS stylesheets and SUB_MAX_IMGS images (audited
  // http/https URLs from Wasm) plus lazy-decoded inline data:image/* & <svg> via alien_browser_media.wasm.
  function startSubresources() {
    abortSubresources();
    const d = S.doc;
    if (!d || d.kind !== "html" || d.streaming || d.via === "error" || d.via === "blocked") return;
    const isHttp = /^https?:/i.test(d.base || d.url);
    const list = isHttp && W.e.browser_web_subresources_json ? W.callJson("browser_web_subresources_json", []) : null;
    const css = ((list && list.stylesheets) || []).slice(0, SUB_MAX_CSS);
    const imgs = ((list && list.images) || []).slice(0, SUB_MAX_IMGS);
    const audios = ((list && list.audios) || []).slice(0, 1);
    const hasInline =
      wasmProfile !== "full" && W.e.browser_web_has_inline_media
        ? Number(W.e.browser_web_has_inline_media()) === 1
        : Boolean(list && list.has_inline_media);
    const legacyInlineItems =
      !hasInline && wasmProfile !== "full" && W.e.browser_web_inline_media_json
        ? (W.callJson("browser_web_inline_media_json", []) || []).slice(0, 24)
        : [];
    if (!css.length && !imgs.length && !audios.length && !hasInline && !legacyInlineItems.length) return;
    const ctl = new AbortController();
    const inst = W;
    const domRev = W.e.browser_web_dom_tree_rev ? Number(W.e.browser_web_dom_tree_rev()) : 0;
    const st = {
      ctl, cssTotal: css.length, cssOk: 0, imgTotal: imgs.length + legacyInlineItems.length + (hasInline ? 1 : 0), imgOk: 0,
      cssNext: 0, cssRes: new Array(css.length),
      live: () => S.sub === st && !ctl.signal.aborted && S.doc === d && W === inst,
    };
    S.sub = st;
    showSubPill(subProgress(st));
    const audioJobs = audios.map((u) => async () => {
      try {
        const { bytes } = await fetchSubBytes(u, st.ctl.signal, MAX_WAV_BYTES);
        if (st.live()) decodeAndLoadWav(bytes, u.split("/").pop() || "WAV Audio").catch(() => {});
      } catch {}
    });
    const inlineJobs = hasInline
      ? [async () => {
          const iw = await loadImgdecWasm();
          if (!iw || !st.live()) return;
          if (W.e.browser_web_dom_tree_rev && Number(W.e.browser_web_dom_tree_rev()) !== domRev) return;
          const items = extractInlineMediaViaImgdecWasm(iw, d.src || "", 24);
          st.imgTotal = imgs.length + items.length;
          for (const it of items) {
            if (!st.live()) break;
            if (W.e.browser_web_dom_tree_rev && Number(W.e.browser_web_dom_tree_rev()) !== domRev) break;
            await loadInlineMediaItem(st, it, domRev);
          }
        }]
      : legacyInlineItems.map((it) => () => loadInlineMediaItem(st, it));
    const jobs = [
      ...css.map((u, i) => () => loadCss(st, u, i)),
      ...imgs.map((u) => () => loadImg(st, u)),
      ...inlineJobs,
      ...audioJobs,
    ];
    runPool(jobs, SUB_CONCURRENCY, ctl.signal).then(() => {
      if (!st.live()) return;
      if (S.subTimer) {
        clearTimeout(S.subTimer);
        S.subTimer = 0;
        subRepaint();
      }
      showSubPill(subProgress(st), 1600);
    });
  }

  // Debounced repaint as stylesheets and images land (the Wasm page rebuilds lazily on the next paint).
  function scheduleSubPaint(st) {
    if (S.subTimer) return;
    S.subTimer = setTimeout(() => {
      S.subTimer = 0;
      if (st.live()) subRepaint();
    }, SUB_PAINT_MS);
  }

  function refreshMeta() {
    const meta = W.callJson("browser_web_meta_json", []);
    if (!meta || !meta.ok || !S.doc) return;
    S.contentH = Math.max(S.cssH, meta.content_h | 0);
    S.doc.meta = meta;
    if (meta.title) S.doc.title = meta.title;
    syncScrollHeight();
  }

  function subRepaint() {
    if (!S.doc || S.doc.kind !== "html") return;
    repaint();
    refreshMeta();
    if (S.find.open && S.find.q) runFind(false);
  }

  // ----- form inputs -----

  function setInput(ctl, value, submit) {
    const r = W.withStrings([ctl, value], (c, v) => W.callJson("browser_web_set_input_json", [...c, ...v, submit ? 1 : 0]));
    if (isUnknownControlReply(r)) {
      if (S.field && S.field.ctl === ctl) closeField(false);
      if (S.formVals && Object.prototype.hasOwnProperty.call(S.formVals, ctl)) delete S.formVals[ctl];
    }
    return r;
  }

  // Re-apply saved form values after a document is rendered (history entries, tab switches, Wasm recycle).
  // Re-keys `n:<oldGen>:<nid>` to the active `meta.parse_gen` only when re-rendering the identical snapshot source.
  function restoreFormVals() {
    const d = S.doc;
    const raw = S.formVals || {};
    const ent0 = Object.entries(raw);
    if (!d || d.kind !== "html" || !ent0.length || !W.e.browser_web_set_input_json) return;
    if (d.formValsSrc !== undefined && d.formValsSrc !== d.src) {
      S.formVals = {};
      return;
    }
    const gen = d.meta && typeof d.meta.parse_gen === "number" ? d.meta.parse_gen : null;
    const vals = gen !== null ? rekeyFormValsForGen(raw, gen) : raw;
    S.formVals = vals;
    const ent = Object.entries(vals);
    if (!ent.length) return;
    for (const [ctl, v] of ent) setInput(ctl, v, false);
    repaint();
  }

  // Submit the form owning control `ctl`; enforces V17 same-origin HTTPS barrier on credential-bearing submissions.
  function submitForm(ctl, value, isPwdSubmit = false) {
    const r = setInput(ctl, value, true);
    if (r && r.ok && r.action === "navigate" && r.url) {
      if (isPwdSubmit && S.doc && !v17SameOriginHttpsBarrier(S.doc.url, r.url, true)) {
        showSubPill("Blocked insecure or cross-origin credential submit", 1800);
        return false;
      }
      closeField(false);
      navigate(r.url);
      return true;
    }
    showSubPill(r && r.error ? r.error : "Form submission blocked", 1800);
    return false;
  }

  function syncFocusIdx(ctlId) {
    if (!ctlId || !W || !W.e.browser_web_focus_next_json) return;
    let idx = -1;
    for (let step = 0; step < 64; step++) {
      const nxt = W.callJson("browser_web_focus_next_json", [idx, 1]);
      if (!nxt || !nxt.ok || nxt.action !== "focus") break;
      const ni = nxt.index | 0;
      if (nxt.ctl === ctlId) {
        S.focusIdx = ni;
        return;
      }
      if (ni <= idx && step > 0) break;
      idx = ni;
      if ((nxt.count | 0) > 0 && step + 1 >= (nxt.count | 0)) break;
    }
  }

  function handleControlClick(r) {
    const info = r.info || {};
    if (!info.ctl) return false;
    syncFocusIdx(info.ctl);
    if (TEXT_CTL_KINDS.has(r.kind)) {
      openField(info, r.kind);
      return true;
    }
    if (info.action === "details_toggle" || r.action === "details_toggle") {
      if (r.changed) {
        S.formVals[info.ctl] = info.value || "";
        return false;
      }
      const next = info.value === "open" ? "closed" : "open";
      S.formVals[info.ctl] = next;
      setInput(info.ctl, next, false);
      repaint();
      return true;
    }
    if (info.action === "select_cycle" || r.action === "select_cycle") {
      if (r.changed) {
        S.formVals[info.ctl] = info.value || "";
        return false;
      }
      const next = info.value || "";
      S.formVals[info.ctl] = next;
      setInput(info.ctl, next, false);
      repaint();
      return true;
    }
    if (r.kind === "checkbox") {
      const v = /^(?:1|on|true)$/i.test(info.value || "") ? "" : "1";
      S.formVals[info.ctl] = v;
      setInput(info.ctl, v, false);
      repaint();
      return true;
    }
    if (r.kind === "submit") {
      closeField(true);
      submitForm(info.ctl, "");
      return true;
    }
    return false;
  }

  // Floating editor anchored over the clicked control (scaled with S.zoom; never pre-fills passwords from Wasm JSON).
  function openField(info, kind) {
    closeField(true);
    const el = kind === "textarea" ? fieldArea : fieldInput;
    (kind === "textarea" ? fieldInput : fieldArea).hidden = true;
    if (el === fieldInput) fieldInput.type = kind === "password" ? "password" : "text";
    el.hidden = false;
    el.value = kind === "password" ? "" : (info.value || "");
    el.placeholder = info.placeholder || "";
    S.pwdShadow = kind === "password" ? { value: "", ctl: info.ctl, action: info.form_action || "", docUrl: S.doc ? S.doc.url : "" } : null;
    S.field = { ctl: info.ctl, kind, info, el };
    fieldPill.hidden = false;
    positionField();
    el.focus({ preventScroll: true });
    try {
      el.setSelectionRange(el.value.length, el.value.length);
    } catch {}
    if (kind !== "password") setInput(info.ctl, el.value, false);
    requestPaint();
  }

  function positionField() {
    const f = S.field;
    if (!f) return;
    const i = f.info;
    const z = S.zoom;
    const vw = Math.round(S.cssW * z);
    const vh = Math.round(S.cssH * z);
    const w = clamp(Math.round((i.w | 0) * z), Math.round(140 * z), Math.max(140, vw - 8));
    const h = f.kind === "textarea"
      ? Math.max(Math.round(72 * z), Math.round((i.h | 0) * z))
      : Math.max(Math.round(36 * z), Math.round((i.h | 0) * z));
    const left = Math.round((i.x | 0) * z);
    const top = Math.round(((i.y | 0) - S.scrollY) * z);
    fieldPill.style.left = `${clamp(left, 4, Math.max(4, vw - w - 4))}px`;
    fieldPill.style.top = `${clamp(top, 4, Math.max(4, vh - h - 4))}px`;
    fieldPill.style.width = `${w}px`;
    f.el.style.height = `${h}px`;
    f.el.style.fontSize = `${Math.max(12, Math.round(16 * z))}px`;
  }

  function closeField(commit) {
    const f = S.field;
    if (!f) return;
    S.field = null;
    clearTimeout(S.fieldTimer);
    let val = f.el.value;
    if (f.kind === "password") {
      const sh = S.pwdShadow;
      const ok = !!(sh && sh.ctl === f.ctl && sh.docUrl === (S.doc ? S.doc.url : ""));
      val = ok ? sh.value : "";
      S.pwdShadow = null;
      f.el.value = "";
      if (commit && !ok) commit = false;
    } else if (!commit) {
      f.el.value = "";
    }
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
      const ok = !!(sh && sh.ctl === f.ctl && sh.docUrl === (S.doc ? S.doc.url : "") &&
        ev && ev.isTrusted === true &&
        (ev.inputType === "insertText" || ev.inputType === "deleteContentBackward" || ev.inputType === "deleteContentForward"));
      if (!ok) {
        f.el.value = sh ? sh.value : "";
        return;
      }
      sh.value = f.el.value;
    } else {
      S.formVals[f.ctl] = f.el.value;
    }
    clearTimeout(S.fieldTimer);
    S.fieldTimer = setTimeout(() => {
      if (S.field !== f) return;
      const v = f.kind === "password" ? (S.pwdShadow ? S.pwdShadow.value : "") : f.el.value;
      setInput(f.ctl, v, false);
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
        const sh = S.pwdShadow;
        const ok = !!(sh && sh.ctl === f.ctl && sh.docUrl === (S.doc ? S.doc.url : ""));
        val = ok ? sh.value : "";
        S.pwdShadow = null;
        f.el.value = "";
        if (!ok) { closeField(false); return; }
      } else {
        S.formVals[f.ctl] = val;
      }
      if (!submitForm(f.ctl, val, f.kind === "password")) repaint();
    } else if (ev.key === "Escape") {
      ev.preventDefault();
      closeField(true);
      viewport.focus({ preventScroll: true });
    }
  }

  for (const el of [fieldInput, fieldArea]) {
    el.addEventListener("input", onFieldInput);
    el.addEventListener("keydown", onFieldKey);
    el.addEventListener("blur", () => setTimeout(() => {
      if (S.field && S.field.el === el && document.activeElement !== el) closeField(true);
    }, 0));
  }

  // ----- find in page -----

  function updateFindCount() {
    const f = S.find;
    const n = f.matches.length;
    findCount.textContent =
      f.amlCount !== undefined ? `${f.amlCount} found` : `${n ? f.idx + 1 : 0} / ${n}${f.truncated ? "+" : ""}`;
    findbar.classList.toggle("nomatch", !!f.q && !n && !f.amlCount);
  }

  function runFind(jump) {
    const f = S.find;
    const q = findInput.value.trim();
    f.q = q;
    f.matches = [];
    f.truncated = false;
    f.amlCount = undefined;
    const d = S.doc;
    if (q && d && (d.kind === "html" || d.kind === "pdf")) {
      const fn = W.e.browser_web_find_v12_json ? "browser_web_find_v12_json" : "browser_web_find_json";
      const r = W.withStrings([capBytes(TE.encode(q), 128)], (s) => W.callJson(fn, s));
      f.matches = r && r.ok && Array.isArray(r.matches) ? r.matches : [];
      f.truncated = !!(r && r.truncated);
      f.contentRev = r && typeof r.content_rev === "number" ? r.content_rev : S.presentedContentRev;
      f.frameId = r && typeof r.frame_id === "number" ? r.frame_id : S.presentedFrameId;
    } else if (q && d && d.kind === "aml") {
      const TW = W.e.browser_find_in_page_json ? W : mediaWasm;
      const src = capBytes(TE.encode(d.src), MAX_AML_BYTES);
      const r = (TW && TW.e.browser_find_in_page_json) ? TW.withStrings([src, capBytes(TE.encode(q), 128)], (s, qq) => TW.callJson("browser_find_in_page_json", [...s, ...qq])) : null;
      f.amlCount = r && r.ok ? r.match_count | 0 : 0;
    }
    if (f.idx >= f.matches.length) f.idx = 0;
    updateFindCount();
    if (jump && f.matches.length) gotoMatch(f.idx);
    else redrawOverlay();
  }

  function gotoMatch(i) {
    const f = S.find;
    if (f.q && f.contentRev !== undefined && S.presentedContentRev !== undefined && f.contentRev !== S.presentedContentRev) {
      runFind(true);
      return;
    }
    const n = f.matches.length;
    if (!n) return;
    f.idx = ((i % n) + n) % n;
    updateFindCount();
    const m = f.matches[f.idx];
    const before = S.scrollY;
    if (m.fixed !== true && (m.y < S.scrollY + 8 || m.y + m.h > S.scrollY + S.cssH - 8)) {
      scrollTo(m.y - Math.floor(S.cssH / 3));
    }
    if (S.scrollY === before) redrawOverlay();
  }

  function openFind() {
    if (!S.find.open) {
      S.find.open = true;
      findbar.hidden = false;
      btnFind.setAttribute("aria-pressed", "true");
    }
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
  findInput.addEventListener("input", () => {
    clearTimeout(S.find.timer);
    S.find.timer = setTimeout(() => {
      S.find.idx = 0;
      runFind(true);
    }, FIND_DEBOUNCE_MS);
  });
  findInput.addEventListener("keydown", (ev) => {
    if (ev.key === "Enter") {
      ev.preventDefault();
      if (S.find.q !== findInput.value.trim()) runFind(true);
      else gotoMatch(S.find.idx + (ev.shiftKey ? -1 : 1));
    } else if (ev.key === "Escape") {
      ev.preventDefault();
      closeFind();
    }
  });
  findPrev.addEventListener("click", () => gotoMatch(S.find.idx - 1));
  findNext.addEventListener("click", () => gotoMatch(S.find.idx + 1));
  findClose.addEventListener("click", closeFind);

  // ----- live markup -----

  function syncMarkup(force) {
    if (!S.doc) return;
    if (force || document.activeElement !== markup) {
      markup.value = S.doc.kind === "pdf" ? `<!-- Binary PDF (${(S.doc.pdfBytes && S.doc.pdfBytes.length) || 0} bytes) rendered zero-cap in alien_browser.wasm -->` : (S.doc.src || "");
    }
    markupKind.textContent = S.doc.kind === "aml" ? "AML" : S.doc.kind === "pdf" ? "PDF" : "HTML";
  }

  let liveTimer = 0;
  markup.addEventListener("input", () => {
    clearTimeout(liveTimer);
    liveTimer = setTimeout(() => {
      const src = markup.value;
      const kind = isAmlSource(src) ? "aml" : "html";
      const base = S.doc ? S.doc.url : HOME_URL;
      const keepState = S.doc && S.doc.kind === kind ? S.stateN : 0;
      resetFieldForNewHtml(S, kind === "html" ? src : null, closeField);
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
    const div = document.createElement("div");
    div.className = "dt-card";
    const b = document.createElement("b");
    const vStr = String(value);
    b.title = vStr;
    b.textContent = vStr;
    const sp = document.createElement("span");
    sp.textContent = String(label);
    div.append(b, sp);
    return div;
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

  function getOsStatus() {
    if (!S.osStatusLive && mediaWasm && mediaWasm.e.browser_os_status_json) {
      S.osStatusLive = mediaWasm.callJson("browser_os_status_json", []);
    } else if (!S.osStatusLive && W && W.e.browser_os_status_json) {
      S.osStatusLive = W.callJson("browser_os_status_json", []);
    }
    if (S.osStatusLive) return S.osStatusLive;
    if (!S.webStatus && W && W.e.browser_web_status_json) {
      S.webStatus = W.callJson("browser_web_status_json", []);
    }
    return S.webStatus || {
      ok: true, version: "18.0", lean4_theorems: 850, lean4_theorems_total: 871, security_assertions: 1585, anet5: true, anet_v2_manifest: true,
      bm25_omnibox: true, alienfs_opfs: true, reader_ai_lazy: true,
      wal_format: "ADML-v1", wasm_profile: wasmProfile,
      aosn1_backend: 3, aosd1_confined: true,
      codecs: ["jpeg", "png", "gif", "webp-lossless", "bmp", "svg", "wav-pcm", "flac-pcm", "pdf", "zstd", "brotli", "gzip"],
    };
  }

  function renderShieldBanner(os) {
    if (!dtShield) return;
    const chips = [
      `AlienBrowser v${os.version ?? "14.0"}`,
      os.anet_v2_manifest !== false ? "ANET-v2 (60 obj) + AOSN1 #3" : "ANET-5 + AOSN1 #3",
      os.aosd1_confined !== false ? "AOSD1 Tab SUB Confined" : "AOSD1 Unconfined",
      `${os.lean4_theorems ?? 850} Lean 4 Proofs`,
      `${os.security_assertions ?? 1585} Security Assertions`,
      os.alienfs_opfs !== false ? "AlienFS OPFS A/B CRC32C" : "ADML-v1 WAL",
      os.reader_ai_lazy !== false ? "Reader AI (Opt-In Lazy)" : "Reader Mode",
      (os.wasm_tier === "4-tier-lazy" || os.wasm_tier === "3-tier-lazy")
        ? `419 KiB Wasm32 (ImgDec:${imgdecWasm ? "64M" : "idle"} JS:${jsWasm ? "on" : "idle"} Media:${mediaWasm ? "on" : "idle"})`
        : "Full Wasm32",
    ];
    dtShield.textContent = "";
    for (const c of chips) {
      const sp = document.createElement("span");
      sp.className = "dt-chip";
      sp.textContent = c;
      dtShield.appendChild(sp);
    }
  }

  const dtReplForm = $("dt-repl-form");
  const dtReplInput = $("dt-repl-input");
  if (dtReplForm && dtReplInput) {
    dtReplForm.addEventListener("submit", async (ev) => {
      ev.preventDefault();
      const expr = dtReplInput.value.trim();
      const d = S.doc;
      if (!expr || !d || d.kind !== "html" || d.streaming) return;
      const gen = d.loadGen || 0;
      if (S.doc !== d || (d.loadGen || 0) !== gen) return;
      try {
        const JW = await loadJsWasm();
        if (S.doc !== d || (d.loadGen || 0) !== gen) return;
        if (!JW || !JW.e.browser_js_eval_repl_json) return;
        const htmlBytes = capBytes(TE.encode(d.src || ""), MAX_DOC_BYTES);
        const r = JW.withStrings([htmlBytes, d.base || d.url || "", JSON.stringify(d.jsState || {}), expr],
          (h, u, st, ex) => JW.callJson("browser_js_eval_repl_json", [...h, ...u, ...st, ...ex]));
        if (S.doc !== d || (d.loadGen || 0) !== gen) return;
        if (r) {
          const nextState = r.state || d.jsState || {};
          const line = `${expr} => ${r.value ?? ""}`;
          const pre = $("dt-console");
          if (pre) pre.textContent = pre.textContent === "(no console output)" ? line : `${pre.textContent}\n${line}`;
          if (r.ok && W.e.browser_web_apply_js_state_json) {
            const payload = JSON.stringify({ state: nextState, logs: r.logs || [], scripts_ran: 1, click_keys: d.jsClickKeys || [], default_prevented: false });
            const applied = W.withStrings([payload], (p) => W.callJson("browser_web_apply_js_state_json", [...p]));
            if (applied && applied.ok) {
              d.jsState = nextState;
              d.jsLastApplyJson = payload;
              repaint();
            }
          } else if (r.ok) {
            d.jsState = nextState;
          }
          dtReplInput.value = "";
          updateDevtools();
        }
      } catch (err) {
        showSubPill(`JS REPL error: ${err.message || err}`, 2000);
      }
    });
  }

  function updateDevtools() {
    const d = S.doc;
    if (!d) return;
    const os = getOsStatus();
    renderShieldBanner(os);
    const tierPill = $("tier-pill");
    const frames = frameStats();
    const viewportInfo = { css: `${S.cssW}x${S.cssH}`, physical: `${S.phys.w}x${S.phys.h}`, dpr: S.dprQ4 / 16 };
    if (d.kind === "html" || d.kind === "pdf") {
      const meta = W.callJson("browser_web_meta_json", []) || {};
      const dt = meta.devtools || {};
      const sec = dt.security || {};
      $("dt-cards").replaceChildren(
        card("boxes", meta.boxes ?? "-"),
        card("hit targets", dt.hit_targets ?? "-"),
        card("scripts ran / skipped", `${meta.scripts_ran ?? 0} / ${meta.scripts_skipped ?? 0}`),
        card("images / controls", `${meta.imgCount ?? 0} / ${meta.controlCount ?? 0}`),
        card("content height", `${meta.content_h ?? 0}px`),
        card("last frame", `${S.lastFrameMs.toFixed(2)} ms`),
      );
      const logs = meta.console_logs || [];
      $("dt-console").textContent = logs.length ? logs.join("\n") : "(no console output)";
      tierPill.textContent = d.kind === "pdf" ? "Zero-Cap PDF" : `Tier ${sec.tier ?? "-"}`;
      tierPill.className = "pill ok";
      $("dt-json").textContent = JSON.stringify({
        url: meta.url, title: meta.title, kind: d.kind,
        fetched_via: d.via || (d.url.startsWith("aml:") || d.url.startsWith("about:") ? "built-in" : d.live ? "live-edit" : "-"),
        fetch_ms: d.fetchMs ? +d.fetchMs.toFixed(1) : undefined, url_audit: S.urlAudit, security: sec,
        alienos: os,
        fonts_loaded: meta.fonts_loaded, viewport: viewportInfo, frames_host: frames, source_bytes: dt.source_bytes,
        ignored_tags: meta.ignored_tags, subresources: { stylesheets: meta.cssCount, images_decoded: meta.imgsLoaded,
          images_laid_out: meta.imgCount, form_controls: meta.controlCount, form_values: S.formVals },
      }, null, 2);
    } else {
      const TW = W.e.browser_audit_aml_json ? W : mediaWasm;
      const src = capBytes(TE.encode(d.src), MAX_AML_BYTES);
      const rep = (TW && TW.e.browser_audit_aml_json) ? (TW.withStrings([src], (s) => TW.callJson("browser_audit_aml_json", s)) || { ok: false }) : { ok: false, error: "Loading AML Studio..." };
      $("dt-cards").replaceChildren(
        card("risk tier", rep.risk_tier ?? "-"),
        card("findings", (rep.findings || []).length),
        card("state n", S.stateN),
        card("AML bytes", rep.aml_bytes ?? src.length),
        card("AMLB bytes", rep.amlb_bytes ?? "-"),
        card("last frame", `${S.lastFrameMs.toFixed(2)} ms`),
      );
      $("dt-console").textContent = (rep.findings || []).map((f) => `${f.code}: ${f.detail}`).join("\n") || (rep.error || "(no findings)");
      tierPill.textContent = rep.ok ? `Tier ${rep.risk_tier}` : "Blocked";
      tierPill.className = rep.ok ? "pill ok" : "pill err";
      $("dt-json").textContent = JSON.stringify({
        audit: { ok: rep.ok, no_auto_fetch: rep.no_auto_fetch, cap_mask: rep.cap_mask, error: rep.error },
        alienos: os,
        fonts_loaded: fontsLoaded, viewport: viewportInfo, frames_host: frames,
      }, null, 2);
    }
  }

  window.matchMedia("(prefers-color-scheme: dark)").addEventListener("change", () => {
    if (document.documentElement && document.documentElement.dataset && document.documentElement.dataset.theme) return;
    if (btnTheme) btnTheme.setAttribute("aria-pressed", String(prefersDark()));
    rethemeCurrentDoc();
  });

  loadLibraryFromWal();
  const firstTab = makeTab();
  tabs.push(firstTab);
  active = firstTab;
  S.back = firstTab.back;
  S.fwd = firstTab.fwd;
  renderTabs();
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
