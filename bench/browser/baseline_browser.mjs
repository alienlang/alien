// bench/browser/baseline_browser.mjs -- Self-contained Node.js (V8) / Bun (JSC) competitive browser baseline
import vm from "node:vm";

let html = '<!doctype html><html><head><title>Bench 200</title><style>body{background:#0e1116;color:#e6edf3;padding:16px}.card{background:#161b22;padding:10px;border-radius:6px}</style></head><body><h1>Benchmark Corpus</h1><div class="grid">';
for (let i = 0; i < 200; i++) {
  html += `<div class="card"><h3>Card #${i}</h3><p>Deterministic Q4 grid layout and capability audit.</p></div>`;
}
html += "</div></body></html>";

function parseCards(s) {
  const out = [];
  let pos = 0;
  while (true) {
    const i = s.indexOf("<h3>", pos);
    if (i < 0) break;
    const j = s.indexOf("</h3>", i + 4);
    out.push({ x: 0, y: 0, w: 0, h: 0, title: s.slice(i + 4, j) });
    pos = j + 5;
  }
  return out;
}

function layoutGrid(cs, vw) {
  const pad = 16, gap = 8, inner = vw - 2 * pad;
  const cols = Math.max(1, (inner / 228) | 0);
  const cw = ((inner - (cols - 1) * gap) / cols) | 0;
  const ch = 72;
  for (let i = 0; i < cs.length; i++) {
    const c = i % cols, r = (i / cols) | 0;
    cs[i].x = pad + c * (cw + gap);
    cs[i].y = 80 + r * (ch + gap);
    cs[i].w = cw;
    cs[i].h = ch;
  }
}

function fillRect(buf32, W, H, cx0, cy0, cx1, cy1, rx0, ry0, rx1, ry1, abgr) {
  const x0 = Math.max(0, cx0, rx0), y0 = Math.max(0, cy0, ry0);
  const x1 = Math.min(W, cx1, rx1), y1 = Math.min(H, cy1, ry1);
  if (x0 >= x1 || y0 >= y1) return;
  for (let y = y0; y < y1; y++) {
    buf32.fill(abgr, y * W + x0, y * W + x1);
  }
}

function tileHashes(cs) {
  const out = new Uint32Array(15);
  for (let ty = 0; ty < 3; ty++) {
    for (let tx = 0; tx < 5; tx++) {
      const x0 = tx * 256, y0 = ty * 256, x1 = x0 + 256, y1 = y0 + 256;
      let h = 2166136261 >>> 0;
      for (let i = 0; i < cs.length; i++) {
        const c = cs[i];
        if (c.x < x1 && c.x + c.w > x0 && c.y < y1 && c.y + c.h > y0) {
          h = Math.imul(h ^ c.x, 16777619) >>> 0;
          h = Math.imul(h ^ c.y, 16777619) >>> 0;
          for (let k = 0; k < c.title.length; k++) h = Math.imul(h ^ c.title.charCodeAt(k), 16777619) >>> 0;
        }
      }
      out[ty * 5 + tx] = h;
    }
  }
  return out;
}

const GLYPH_MAP = {
  65: 11117, 66: 27502, 67: 14627, 68: 27501, 69: 31183, 70: 31180, 71: 14699, 72: 23533,
  73: 29847, 74: 4694,  75: 23469, 76: 18727, 77: 24557, 78: 23549, 79: 11114, 80: 27500,
  81: 11131, 82: 27509, 83: 14478, 84: 29842, 85: 23407, 86: 23402, 87: 23421, 88: 23213,
  89: 23186, 90: 29351, 48: 11114, 49: 11415, 50: 25255, 51: 25230, 52: 23497, 53: 31118,
  54: 14831, 55: 29257, 56: 31599, 57: 11150, 32: 0,
};
const INSETS = [6, 3, 2, 1, 1, 0];

function drawText3x5Clip(buf32, cx0, cy0, cx1, cy1, x, y, sc, rgba, s) {
  for (let i = 0; i < s.length; i++, x += sc * 4) {
    let ch = s.charCodeAt(i);
    if (ch >= 97 && ch <= 122) ch -= 32;
    const m = GLYPH_MAP[ch] !== undefined ? GLYPH_MAP[ch] : 11114;
    if (!m) continue;
    for (let r = 0; r < 5; r++)
      for (let c = 0; c < 3; c++)
        if ((m >> (14 - (r * 3 + c))) & 1)
          fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x + c * sc, y + r * sc, x + (c + 1) * sc, y + (r + 1) * sc, rgba);
  }
}

function paintFullFidelityRegion(buf32, cx0, cy0, cx1, cy1, cs) {
  const body = "Deterministic Q4 grid layout and capability audit.";
  fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, 0, 0, 1280, 720, 0xff16110e);
  for (let i = 0; i < cs.length; i++) {
    const c = cs[i];
    const x0 = c.x, y0 = c.y, x1 = x0 + c.w, y1 = y0 + c.h;
    if (x1 <= cx0 || x0 >= cx1 || y1 <= cy0 || y0 >= cy1) continue;
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0, y0 + 6, x1, y1 - 6, 0xff221b16);
    for (let r = 0; r < 6; r++) {
      const ins = INSETS[r];
      fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0 + ins, y0 + r, x1 - ins, y0 + r + 1, 0xff221b16);
      fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0 + ins, y1 - 1 - r, x1 - ins, y1 - r, 0xff221b16);
    }
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0, y0, x1, y0 + 1, 0xff3d3630);
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0, y1 - 1, x1, y1, 0xff3d3630);
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0, y0 + 1, x0 + 1, y1 - 1, 0xff3d3630);
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x1 - 1, y0 + 1, x1, y1 - 1, 0xff3d3630);
    drawText3x5Clip(buf32, cx0, cy0, cx1, cy1, x0 + 10, y0 + 12, 2, 0xfff3ede6, c.title);
    drawText3x5Clip(buf32, cx0, cy0, cx1, cy1, x0 + 10, y0 + 30, 2, 0xfff3ede6, body);
  }
}

function paintFullFidelity(buf32, cs) {
  paintFullFidelityRegion(buf32, 0, 0, 1280, 720, cs);
}

function paintRegion(buf32, cx0, cy0, cx1, cy1, cs) {
  fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, 0, 0, 1280, 720, 0xff16110e);
  for (let i = 0; i < cs.length; i++) {
    const c = cs[i];
    const x0 = c.x, y0 = c.y, x1 = x0 + c.w, y1 = y0 + c.h;
    if (x1 <= cx0 || x0 >= cx1 || y1 <= cy0 || y0 >= cy1) continue;
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0, y0, x1, y1, 0xff221b16);
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0, y0, x1, y0 + 1, 0xff3d3630);
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0, y1 - 1, x1, y1, 0xff3d3630);
    fillRect(buf32, 1280, 720, cx0, cy0, cx1, cy1, x0 + 10, y0 + 14, x0 + 90, y0 + 24, 0xfff3ede6);
  }
}

const hr = () => process.hrtime.bigint();
let sink = 0;
// Warmup
let cards = parseCards(html);
layoutGrid(cards, 1280);
const buf32 = new Uint32Array(1280 * 720);
paintRegion(buf32, 0, 0, 1280, 720, cards);

const t0 = hr();
for (let it = 0; it < 200; it++) { cards = parseCards(html); sink += cards.length; }
const dParse = Number(hr() - t0) / 200_000;

const t1 = hr();
for (let it = 0; it < 2000; it++) { layoutGrid(cards, 1280); sink += cards[199].y; }
const dLay = Number(hr() - t1) / 2000;

let th0;
const t2 = hr();
for (let it = 0; it < 40; it++) {
  th0 = tileHashes(cards);
  paintRegion(buf32, 0, 0, 1280, 720, cards);
  sink += th0[0];
}
const dPaint = Number(hr() - t2) / 40_000;

const t2f = hr();
for (let it = 0; it < 40; it++) {
  paintFullFidelity(buf32, cards);
  sink += buf32[0];
}
const dPaintFull = Number(hr() - t2f) / 40_000;

cards[0].title = "Card #0*";
const th1 = tileHashes(cards);
const t3 = hr();
for (let it = 0; it < 200; it++) {
  for (let ty = 0; ty < 3; ty++)
    for (let tx = 0; tx < 5; tx++)
      if (th0[ty * 5 + tx] !== th1[ty * 5 + tx])
        paintRegion(buf32, tx * 256, ty * 256, tx * 256 + 256, ty * 256 + 256, cards);
}
const dDirty = Number(hr() - t3) / 200_000;

const t3f = hr();
for (let it = 0; it < 200; it++) {
  for (let ty = 0; ty < 3; ty++)
    for (let tx = 0; tx < 5; tx++)
      if (th0[ty * 5 + tx] !== th1[ty * 5 + tx])
        paintFullFidelityRegion(buf32, tx * 256, ty * 256, tx * 256 + 256, ty * 256 + 256, cards);
}
const dDirtyFull = Number(hr() - t3f) / 200_000;

const t4 = hr();
for (let it = 0; it < 50; it++) {
  const ctx = vm.createContext({ out: "" });
  vm.runInContext("out = 'ok';", ctx);
  sink += ctx.out.length;
}
const dIso = Number(hr() - t4) / 50_000;

const t5 = hr();
for (let it = 0; it < 10000; it++) {
  let s = 0;
  for (let i = 0; i < 100; i++) s += i;
  const out = "sum=" + s;
  sink += out.length;
}
const dReact = Number(hr() - t5) / 10000;

const rt = typeof Bun !== "undefined" ? "Bun-JSC" : "Node-V8";
console.log(`${rt}: parse=${dParse.toFixed(0)} us | layout=${dLay.toFixed(0)} ns | paint720p=${dPaint.toFixed(0)} us | paintFull=${dPaintFull.toFixed(0)} us | dirtyTile=${dDirty.toFixed(0)} us | dirtyTileFull=${dDirtyFull.toFixed(0)} us | tabVmCtx=${dIso.toFixed(0)} us | reactive=${dReact.toFixed(0)} ns (sink=${sink})`);
