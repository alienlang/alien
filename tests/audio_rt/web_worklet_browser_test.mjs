#!/usr/bin/env node
/**
 * tests/audio_rt/web_worklet_browser_test.mjs
 *
 * Live [BROWSER] AudioWorklet + OfflineAudioContext certification harness
 * (docs/ALIEN-AUDIO-DSP-PHASE2-DESIGN.md section 5.1).
 *
 * Spins up two local 127.0.0.1 HTTP servers:
 *   1. Isolated server (COOP: same-origin, COEP: require-corp) -> tests SharedArrayBuffer (`shared`)
 *   2. Standard server (no COOP/COEP)                          -> tests MessagePort (`unshared`)
 *
 * Launches a real headless browser via Playwright (Chromium/Firefox/WebKit) or direct
 * Chromium CDP (native Node WebSocket, zero npm dependencies). When no browser is installed
 * on the host, prints explicit `[SKIP] [BROWSER]` lines and exits 0 (unless `--require-browser`
 * is passed, which fails closed with exit 1).
 */

import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { spawn, execFileSync } from "node:child_process";
import { fileURLToPath } from "node:url";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "../..");
const WEB_DIR = path.join(REPO_ROOT, "ext/audio_rt/web");

function parseArgs(argv) {
  const opts = { specPath: null, requireBrowser: false, browser: "auto", selfCheck: false };
  for (let i = 2; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--require-browser") opts.requireBrowser = true;
    else if (a === "--self-check") opts.selfCheck = true;
    else if (a === "--browser" && i + 1 < argv.length) opts.browser = argv[++i];
    else if (!opts.specPath) opts.specPath = a;
  }
  return opts;
}

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".mjs": "text/javascript; charset=utf-8",
  ".js": "text/javascript; charset=utf-8",
  ".json": "application/json; charset=utf-8",
  ".wasm": "application/wasm",
};

function buildCertHtml(mode) {
  return `<!doctype html>
<html lang="en"><head><meta charset="utf-8"><title>Alien audio_rt [BROWSER] Cert (${mode})</title></head>
<body><pre id="out">running...</pre>
<script type="module">
import { createAdspWorklet, detectVariant } from "/web/adsp_main.mjs";

const MODE = ${JSON.stringify(mode)};
const REPORT = { mode: MODE, crossOriginIsolated: !!globalThis.crossOriginIsolated, checks: [], rtf: {}, errors: [] };

function assert(cond, msg) {
  if (!cond) throw new Error("ASSERT FAILED [" + MODE + "]: " + msg);
  REPORT.checks.push(msg);
}

async function fetchJson(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error("fetch " + url + " -> " + r.status);
  return r.json();
}

async function fetchBytes(url) {
  const r = await fetch(url);
  if (!r.ok) throw new Error("fetch " + url + " -> " + r.status);
  return new Uint8Array(await r.arrayBuffer());
}

async function runOfflineKernel(key, { sr = 48000, frames = 48000, inCh = 2, outCh = 2, setup = null, sendEvents = null }) {
  const manifest = await fetchJson("/bundles/" + key + ".manifest.json");
  const variant = detectVariant();
  const expectedVariant = MODE === "shared" ? "shared" : "unshared";
  assert(variant === expectedVariant, key + ": detectVariant()==" + expectedVariant);
  const wasmBytes = await fetchBytes("/bundles/" + key + "." + variant + ".wasm");
  const ctx = new OfflineAudioContext(outCh, frames, sr);
  await ctx.audioWorklet.addModule("/web/adsp_processor.mjs");
  const handle = await createAdspWorklet(ctx, {
    manifest,
    wasmBytes,
    variant,
    setup: setup || {},
    processorName: "adsp-processor",
  });
  let srcNode = null;
  if (inCh > 0) {
    const inBuf = ctx.createBuffer(inCh, frames, sr);
    for (let c = 0; c < inCh; c++) {
      const ch = inBuf.getChannelData(c);
      for (let i = 0; i < frames; i++) {
        ch[i] = 0.5 * Math.sin((2 * Math.PI * (440 + c * 110) * i) / sr);
      }
    }
    srcNode = ctx.createBufferSource();
    srcNode.buffer = inBuf;
    srcNode.connect(handle.inputNodes[0]);
    srcNode.start(0);
  }
  handle.node.connect(ctx.destination);
  if (sendEvents) sendEvents(handle);
  const t0 = performance.now();
  const rendered = await ctx.startRendering();
  const wallMs = Math.max(0.01, performance.now() - t0);
  const audioMs = (frames / sr) * 1000;
  REPORT.rtf[key] = Number((audioMs / wallMs).toFixed(2));
  let energy = 0;
  let maxAbs = 0;
  for (let c = 0; c < outCh; c++) {
    const ch = rendered.getChannelData(c);
    for (let i = 0; i < ch.length; i++) {
      const v = ch[i];
      if (!Number.isFinite(v)) throw new Error(key + ": non-finite sample at " + i);
      energy += v * v;
      const a = Math.abs(v);
      if (a > maxAbs) maxAbs = a;
    }
  }
  await handle.retire();
  return { rendered, energy, maxAbs, wallMs };
}

async function main() {
  if (MODE === "shared") {
    assert(globalThis.crossOriginIsolated === true, "COOP/COEP crossOriginIsolated===true");
    assert(typeof SharedArrayBuffer === "function", "SharedArrayBuffer available");
  } else {
    assert(globalThis.crossOriginIsolated !== true, "non-isolated crossOriginIsolated!==true");
  }

  // 1. Gain mix: verify deterministic gain scaling + clean retirement
  const gm = await runOfflineKernel("gain_mix", {
    sr: 48000, frames: 24000, inCh: 2, outCh: 2,
    setup: { params: new Float32Array([0.5, 0.25]) },
  });
  assert(gm.maxAbs > 0.2 && gm.maxAbs < 0.3, "gain_mix peak scaled to ~0.25 (got " + gm.maxAbs.toFixed(4) + ")");

  // 2. Biquad8 8-band EQ
  const bq = await runOfflineKernel("biquad8", { sr: 48000, frames: 24000, inCh: 2, outCh: 2 });
  assert(bq.energy > 10.0, "biquad8 rendered finite non-zero energy");

  // 3. Synth64 polyphonic note-on synthesis (output-only 0-input worklet)
  const syn = await runOfflineKernel("synth64", {
    sr: 48000, frames: 48000, inCh: 0, outCh: 2,
    sendEvents: (h) => {
      h.producer.pushBatch([
        { kind: 2, target: 60, value: 0.8, offset: 0 },
        { kind: 2, target: 64, value: 0.7, offset: 64 },
        { kind: 2, target: 67, value: 0.7, offset: 128 },
      ]);
    },
  });
  assert(syn.energy > 1.0, "synth64 produced polyphonic audio (energy=" + syn.energy.toFixed(2) + ")");

  // 4. Fail-closed startup rejection (64-frame max_frames on 128-frame quantum) + clean recovery
  let rejected64 = false;
  const ctxRec = new OfflineAudioContext(2, 4096, 48000);
  await ctxRec.audioWorklet.addModule("/web/adsp_processor.mjs");
  try {
    const m64 = await fetchJson("/bundles/gain_mix_64.manifest.json");
    const v = detectVariant();
    const w64 = await fetchBytes("/bundles/gain_mix_64." + v + ".wasm");
    await createAdspWorklet(ctxRec, { manifest: m64, wasmBytes: w64, variant: v, processorName: "adsp-processor" });
  } catch (e) {
    rejected64 = true;
  }
  assert(rejected64, "gain_mix_64 rejected fail-closed on 128-frame Web Audio quantum");

  // Recovery on the SAME AudioContext after rejection
  const mOk = await fetchJson("/bundles/gain_mix.manifest.json");
  const vOk = detectVariant();
  const wOk = await fetchBytes("/bundles/gain_mix." + vOk + ".wasm");
  const recH = await createAdspWorklet(ctxRec, { manifest: mOk, wasmBytes: wOk, variant: vOk, processorName: "adsp-processor" });
  recH.node.connect(ctxRec.destination);
  await ctxRec.startRendering();
  await recH.retire();
  assert(true, "recovered cleanly on same AudioContext after rejection");

  REPORT.ok = true;
}

main().catch((err) => {
  REPORT.ok = false;
  REPORT.errors.push(String(err && err.stack ? err.stack : err));
}).finally(() => {
  document.getElementById("out").textContent = JSON.stringify(REPORT, null, 2);
  globalThis.__ADSP_CERT_RESULT__ = REPORT;
});
</script></body></html>`;
}

function startBundleServer(spec, isolated) {
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const urlPath = (req.url || "/").split("?")[0];
      const headers = { "Cache-Control": "no-store" };
      if (isolated) {
        headers["Cross-Origin-Opener-Policy"] = "same-origin";
        headers["Cross-Origin-Embedder-Policy"] = "require-corp";
        headers["Cross-Origin-Resource-Policy"] = "same-origin";
      }
      if (urlPath === "/" || urlPath === "/cert.html") {
        headers["Content-Type"] = MIME[".html"];
        res.writeHead(200, headers);
        res.end(buildCertHtml(isolated ? "shared" : "unshared"));
        return;
      }
      if (urlPath.startsWith("/web/")) {
        const base = path.basename(urlPath);
        const fp = path.join(WEB_DIR, base);
        if (!fs.existsSync(fp)) { res.writeHead(404); res.end("not found"); return; }
        headers["Content-Type"] = MIME[path.extname(base)] || "application/octet-stream";
        res.writeHead(200, headers);
        res.end(fs.readFileSync(fp));
        return;
      }
      if (urlPath.startsWith("/bundles/")) {
        const base = path.basename(urlPath);
        let fp = null;
        for (const [k, ent] of Object.entries(spec)) {
          if (base === k + ".manifest.json") fp = ent.manifest;
          else if (base === k + ".shared.wasm") fp = ent.shared;
          else if (base === k + ".unshared.wasm") fp = ent.unshared;
        }
        if (!fp || !fs.existsSync(fp)) { res.writeHead(404); res.end("bundle not found"); return; }
        headers["Content-Type"] = MIME[path.extname(base)] || "application/octet-stream";
        res.writeHead(200, headers);
        res.end(fs.readFileSync(fp));
        return;
      }
      res.writeHead(404);
      res.end("not found");
    });
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => {
      const addr = server.address();
      resolve({ server, port: addr.port, url: `http://127.0.0.1:${addr.port}/cert.html` });
    });
  });
}

function findChromeBinary() {
  const candidates = [
    process.env.CHROME_BIN,
    process.env.CHROMIUM_BIN,
    "google-chrome",
    "google-chrome-stable",
    "chromium",
    "chromium-browser",
    "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
  ].filter(Boolean);
  for (const c of candidates) {
    if (c.startsWith("/") && fs.existsSync(c)) return c;
    try {
      const out = execFileSync("which", [c], { encoding: "utf8", stdio: ["ignore", "pipe", "ignore"] }).trim();
      if (out) return out;
    } catch {}
  }
  return null;
}

async function runViaPlaywright(urls, engine) {
  let pw = null;
  try {
    pw = await import("playwright");
  } catch {
    return null;
  }
  const browserType = pw[engine] || pw.chromium;
  const launchArgs = engine === "chromium" ? ["--autoplay-policy=no-user-gesture-required"] : [];
  const browser = await browserType.launch({ headless: true, args: launchArgs });
  const results = [];
  try {
    for (const u of urls) {
      const page = await browser.newPage();
      const pageErrors = [];
      page.on("pageerror", (e) => pageErrors.push(String(e)));
      await page.goto(u, { waitUntil: "domcontentloaded" });
      await page.waitForFunction(() => Boolean(globalThis.__ADSP_CERT_RESULT__), { timeout: 60000 });
      const res = await page.evaluate(() => globalThis.__ADSP_CERT_RESULT__);
      if (pageErrors.length) res.errors.push(...pageErrors);
      results.push({ engine, ...res });
      await page.close();
    }
  } finally {
    await browser.close();
  }
  return results;
}

async function runViaChromeCdp(chromeBin, urls) {
  const proc = spawn(chromeBin, [
    "--headless=new",
    "--no-sandbox",
    "--disable-gpu",
    "--remote-debugging-port=0",
    "--autoplay-policy=no-user-gesture-required",
    "about:blank",
  ], { stdio: ["ignore", "pipe", "pipe"] });

  let wsBase = null;
  await new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("Timed out waiting for Chrome DevTools WS URL")), 15000);
    proc.stderr.on("data", (chunk) => {
      const m = String(chunk).match(/DevTools listening on (ws:\/\/[^\s]+)/);
      if (m) {
        wsBase = m[1];
        clearTimeout(timer);
        resolve();
      }
    });
    proc.on("exit", (code) => {
      clearTimeout(timer);
      if (!wsBase) reject(new Error("Chrome exited early with code " + code));
    });
  });

  const portMatch = wsBase.match(/:(\d+)\//);
  const debugPort = portMatch[1];
  const results = [];
  try {
    for (const u of urls) {
      const target = await (await fetch(`http://127.0.0.1:${debugPort}/json/new?${encodeURIComponent(u)}`, { method: "PUT" })).json();
      const ws = new WebSocket(target.webSocketDebuggerUrl);
      await new Promise((res, rej) => { ws.onopen = res; ws.onerror = rej; });
      let nextId = 1;
      const send = (method, params = {}) => new Promise((res, rej) => {
        const id = nextId++;
        const onMsg = (ev) => {
          const msg = JSON.parse(String(ev.data));
          if (msg.id === id) {
            ws.removeEventListener("message", onMsg);
            if (msg.error) rej(new Error(msg.error.message));
            else res(msg.result);
          }
        };
        ws.addEventListener("message", onMsg);
        ws.send(JSON.stringify({ id, method, params }));
      });
      await send("Runtime.enable");
      const pollStart = Date.now();
      let cert = null;
      while (Date.now() - pollStart < 60000) {
        const ev = await send("Runtime.evaluate", {
          expression: "globalThis.__ADSP_CERT_RESULT__ ? JSON.stringify(globalThis.__ADSP_CERT_RESULT__) : ''",
          returnByValue: true,
        });
        if (ev?.result?.value) {
          cert = JSON.parse(ev.result.value);
          break;
        }
        await new Promise((r) => setTimeout(r, 150));
      }
      ws.close();
      if (!cert) throw new Error("Timed out waiting for __ADSP_CERT_RESULT__ on " + u);
      results.push({ engine: "chromium-cdp", ...cert });
    }
  } finally {
    proc.kill("SIGTERM");
  }
  return results;
}

async function main() {
  const opts = parseArgs(process.argv);
  if (!opts.specPath) {
    console.error("Usage: web_worklet_browser_test.mjs <worklet_spec.json> [--require-browser] [--browser auto|chromium|firefox|webkit] [--self-check]");
    process.exit(2);
  }
  const spec = JSON.parse(fs.readFileSync(opts.specPath, "utf8"));
  const srvIso = await startBundleServer(spec, true);
  const srvStd = await startBundleServer(spec, false);
  const urls = [srvIso.url, srvStd.url];

  try {
    if (opts.selfCheck) {
      const r1 = await fetch(srvIso.url);
      const r2 = await fetch(srvStd.url);
      if (r1.headers.get("cross-origin-opener-policy") !== "same-origin" ||
          r1.headers.get("cross-origin-embedder-policy") !== "require-corp" ||
          r2.headers.get("cross-origin-opener-policy") !== null) {
        throw new Error("COOP/COEP header verification failed");
      }
      const rWeb = await fetch(`http://127.0.0.1:${srvIso.port}/web/adsp_processor.mjs`);
      if (!rWeb.ok) throw new Error("Failed to serve /web/adsp_processor.mjs");
      console.log("[OK] [BROWSER] local COOP/COEP + MessagePort bundle servers verified");
      return;
    }

    let results = null;
    if (opts.browser === "auto" || opts.browser === "chromium" || opts.browser === "firefox" || opts.browser === "webkit") {
      const eng = opts.browser === "auto" ? "chromium" : opts.browser;
      results = await runViaPlaywright(urls, eng);
    }
    if (!results) {
      const chromeBin = findChromeBinary();
      if (chromeBin) {
        results = await runViaChromeCdp(chromeBin, urls);
      }
    }
    if (!results) {
      const msg = "[SKIP] [BROWSER] no Playwright or Chrome/Chromium binary found on host (set CHROME_BIN or install playwright to run live AudioWorklet cert)";
      if (opts.requireBrowser) {
        console.error(msg.replace("[SKIP]", "[FAIL]"));
        process.exit(1);
      }
      console.log(msg);
      return;
    }

    for (const r of results) {
      if (!r.ok || (r.errors && r.errors.length > 0)) {
        console.error(`[FAIL] [BROWSER:${r.engine}:${r.mode}]`, JSON.stringify(r, null, 2));
        process.exit(1);
      }
      console.log(`[OK] [BROWSER:${r.engine}:${r.mode}] ${r.checks.length} checks PASSED; RTF=${JSON.stringify(r.rtf)}`);
    }
  } finally {
    srvIso.server.close();
    srvStd.server.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
