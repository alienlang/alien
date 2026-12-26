#!/usr/bin/env node
// Thin Playwright reference-capture driver for WebKit and Chromium visual parity scoring.
// Zero hardcoded user paths; configure via CLI flags or PLAYWRIGHT_CORE_PATH / WEBKIT_BIN / CHROME_BIN.
import fs from "node:fs";
import http from "node:http";
import path from "node:path";
import { createRequire } from "node:module";

function parseArgs(argv) {
  const o = {
    fixtures: "bench/browser/render_quality/fixtures.json",
    out: "/tmp/ab-render-quality-refs",
    engine: "both",
    fontsDir: "examples/alien_browser/web/fonts",
    pwCore: process.env.PLAYWRIGHT_CORE_PATH || "",
    webkitBin: process.env.WEBKIT_BIN || "",
    chromeBin: process.env.CHROME_BIN || "",
    only: "",
    hidpi: false,
    systemFonts: false,
  };
  for (let i = 2; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--fixtures") o.fixtures = argv[++i];
    else if (a === "--out") o.out = argv[++i];
    else if (a === "--engine") o.engine = argv[++i];
    else if (a === "--fonts-dir") o.fontsDir = argv[++i];
    else if (a === "--pw-core") o.pwCore = argv[++i];
    else if (a === "--webkit-bin") o.webkitBin = argv[++i];
    else if (a === "--chrome-bin") o.chromeBin = argv[++i];
    else if (a === "--only") o.only = argv[++i];
    else if (a === "--hidpi") o.hidpi = true;
    else if (a === "--system-fonts") o.systemFonts = true;
  }
  return o;
}

function buildFontStyle(fontsDir) {
  const b64 = (f) => fs.readFileSync(path.join(fontsDir, f)).toString("base64");
  return `<style id="ab-bundled-fonts">
@font-face{font-family:'AlienSans';src:url(data:font/ttf;base64,${b64("sans.ttf")}) format('truetype');font-weight:400;font-style:normal;}
@font-face{font-family:'AlienSans';src:url(data:font/ttf;base64,${b64("bold.ttf")}) format('truetype');font-weight:700;font-style:normal;}
@font-face{font-family:'AlienMono';src:url(data:font/ttf;base64,${b64("mono.ttf")}) format('truetype');font-weight:400;font-style:normal;}
</style>`;
}

function injectStyle(html, styleTag) {
  if (!styleTag) return html;
  const idx = html.indexOf("</head>");
  return idx >= 0 ? html.slice(0, idx) + styleTag + html.slice(idx) : styleTag + html;
}

function fixtureRoute(id) {
  return `/fixture/${encodeURIComponent(id)}.html`;
}

function startFixtureServer(data, fontCss) {
  const htmlByRoute = new Map();
  for (const fix of data.fixtures) {
    const html = fix.inject_fonts === false ? fix.html : injectStyle(fix.html, fontCss);
    htmlByRoute.set(fixtureRoute(fix.id), html);
  }
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const body = htmlByRoute.get((req.url || "/").split("?", 1)[0]);
      // Acid2's nested object must receive HTTP 404 to fall back to the embedded eyes.
      res.writeHead(body === undefined ? 404 : 200, { "Content-Type": "text/html; charset=utf-8" });
      res.end(body ?? "<!doctype html><title>Not Found</title>Not Found");
    });
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => {
      const addr = server.address();
      resolve({ server, baseUrl: `http://127.0.0.1:${addr.port}` });
    });
  });
}

async function captureOne(browser, fix, baseUrl, outPng, vw, vh, dpr) {
  const ctx = await browser.newContext({
    viewport: { width: vw, height: vh },
    deviceScaleFactor: dpr,
    colorScheme: fix.dark ? "dark" : "light",
  });
  try {
    const page = await ctx.newPage();
    const hash = fix.scroll_id ? `#${encodeURIComponent(fix.scroll_id)}` : "";
    const response = await page.goto(`${baseUrl}${fixtureRoute(fix.id)}${hash}`, { waitUntil: "load" });
    if (!response?.ok()) throw new Error(`Could not load fixture ${fix.id}: HTTP ${response?.status()}`);
    await page.evaluate(async (f) => {
      if (document.fonts && document.fonts.ready) await document.fonts.ready;
      if (f.scroll_id) {
        const el = document.getElementById(f.scroll_id);
        if (el) el.scrollIntoView({ behavior: "instant", block: "start" });
      } else if (f.scroll_y > 0) {
        window.scrollTo(0, f.scroll_y);
      }
    }, { scroll_id: fix.scroll_id || "", scroll_y: fix.scroll_y || 0 });
    const t0 = Date.now();
    await page.screenshot({ path: outPng, type: "png" });
    return Date.now() - t0;
  } finally {
    await ctx.close();
  }
}

async function runEngine(pw, name, opts, data, baseUrl) {
  const launchOpts = { headless: true };
  if (name === "webkit") {
    if (opts.webkitBin) launchOpts.executablePath = opts.webkitBin;
    launchOpts.env = { ...process.env, LD_LIBRARY_PATH: "" };
  } else {
    if (opts.chromeBin) launchOpts.executablePath = opts.chromeBin;
    launchOpts.args = ["--no-sandbox", "--disable-gpu", "--disable-dev-shm-usage"];
  }
  const browser = await (name === "webkit" ? pw.webkit : pw.chromium).launch(launchOpts);
  const version = browser.version();
  const dir = path.join(opts.out, name);
  fs.mkdirSync(dir, { recursive: true });
  const records = [];
  const { vw: hvw = 1280, vh: hvh = 720, dpr = 2 } = data.hidpi_viewport ?? {};
  const hv = [hvw, hvh, dpr].every(Number.isSafeInteger) &&
    dpr >= 2 && hvw > 0 && hvh > 0 && hvw <= 16384 / dpr && hvh <= 16384 / dpr
    ? { vw: hvw, vh: hvh, dpr } : { vw: 1280, vh: 720, dpr: 2 };
  const onlySet = opts.only ? new Set(opts.only.split(",").map((s) => s.trim()).filter(Boolean)) : null;
  try {
    for (const fix of data.fixtures) {
      if (onlySet && !onlySet.has(fix.id)) continue;
      const vw = fix.vw ?? 800;
      const vh = fix.vh ?? 600;
      const out1x = path.join(dir, `${fix.id}.png`);
      const ms1 = await captureOne(browser, fix, baseUrl, out1x, vw, vh, 1);
      records.push({ id: fix.id, scale: "1x", vw, vh, dpr: 1, ms: ms1 });
      if (opts.hidpi && fix.hidpi) {
        const scale = `${hv.dpr}x`;
        const outHiDpi = path.join(dir, `${fix.id}@${scale}.png`);
        const ms = await captureOne(browser, fix, baseUrl, outHiDpi, hv.vw, hv.vh, hv.dpr);
        records.push({ id: fix.id, scale, vw: hv.vw, vh: hv.vh, dpr: hv.dpr, ms });
      }
    }
    if (records.length === 0) throw new Error(`No ${name} fixtures matched`);
  } finally {
    await browser.close();
  }
  if (!onlySet) {
    const manifest = { engine: name, version, bundled_fonts: !opts.systemFonts, count: records.length, records };
    fs.writeFileSync(path.join(dir, "manifest.json"), JSON.stringify(manifest, null, 2) + "\n");
  }
  console.log(`[${name} ${version}] captured ${records.length} PNGs into ${dir}`);
}

async function main() {
  const opts = parseArgs(process.argv);
  const req = createRequire(import.meta.url);
  const pw = req(opts.pwCore || "playwright-core");
  const data = JSON.parse(fs.readFileSync(opts.fixtures, "utf8"));
  const fontCss = opts.systemFonts ? "" : buildFontStyle(opts.fontsDir);
  const { server, baseUrl } = await startFixtureServer(data, fontCss);
  try {
    if (opts.engine === "webkit" || opts.engine === "both") {
      await runEngine(pw, "webkit", opts, data, baseUrl);
    }
    if (opts.engine === "chrome" || opts.engine === "both") {
      await runEngine(pw, "chrome", opts, data, baseUrl);
    }
  } finally {
    if (typeof server.closeAllConnections === "function") server.closeAllConnections();
    await new Promise((res) => server.close(() => res()));
  }
}

main().catch((e) => { console.error(e); process.exit(1); });
