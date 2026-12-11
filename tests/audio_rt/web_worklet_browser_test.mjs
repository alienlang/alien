#!/usr/bin/env node
/**
 * tests/audio_rt/web_worklet_browser_test.mjs
 *
 * Live [BROWSER] AudioWorklet + OfflineAudioContext & Real Studio certification harness
 * (docs/ALIEN-AUDIO-DSP-PHASE2-DESIGN.md section 5.1).
 *
 * Uses the exact real 3-argument `detectVariant(wasmShared, wasmUnshared, options)` and
 * 4-argument `createAdspWorklet(audioCtx, manifest, artifacts, options)` APIs from
 * `ext/audio_rt/web/adsp_main.mjs`.
 *
 * Modes:
 *   web_worklet_browser_test.mjs <worklet_spec.json> [--studio-dir <dir>] [--require-browser]
 *                                [--browser auto|chromium|firefox|webkit] [--self-check]
 *   web_worklet_browser_test.mjs --studio-dir <dir> [--require-browser] [--browser ...] [--self-check]
 */

import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { spawn, execFileSync } from "node:child_process";
import { fileURLToPath, pathToFileURL } from "node:url";
import os from "node:os";
import { webcrypto } from "node:crypto";
import { createAdspWorklet, detectVariant } from "../../ext/audio_rt/web/adsp_main.mjs";
import { createAdspProcessorClass } from "../../ext/audio_rt/web/adsp_processor.mjs";
import { ADSP_OK, EV_FLAG_SINGLE, EV_PARAM } from "../../ext/audio_rt/web/adsp_ring.mjs";

if (!globalThis.crypto || !globalThis.crypto.subtle) {
  globalThis.crypto = webcrypto;
}


const __dirname = path.dirname(fileURLToPath(import.meta.url));
const REPO_ROOT = path.resolve(__dirname, "../..");
const WEB_DIR = path.join(REPO_ROOT, "ext/audio_rt/web");

function parseArgs(argv) {
  const opts = {
    specPath: null,
    studioDir: null,
    requireBrowser: false,
    browser: "auto",
    selfCheck: false,
  };
  for (let i = 2; i < argv.length; i++) {
    const a = argv[i];
    if (a === "--require-browser") opts.requireBrowser = true;
    else if (a === "--self-check") opts.selfCheck = true;
    else if (a === "--browser") {
      if (i + 1 >= argv.length) throw new Error("dangling --browser flag");
      opts.browser = argv[++i];
    } else if (a === "--studio-dir") {
      if (i + 1 >= argv.length) throw new Error("dangling --studio-dir flag");
      opts.studioDir = argv[++i];
    } else if (a.startsWith("-")) {
      throw new Error(`unknown option: ${a}`);
    } else if (!opts.specPath) {
      opts.specPath = a;
    } else {
      throw new Error(`unexpected positional argument: ${a}`);
    }
  }
  return opts;
}

const MIME = {
  ".html": "text/html; charset=utf-8",
  ".css": "text/css; charset=utf-8",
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
import { ADSP_OK, EV_FLAG_SINGLE, EV_PARAM } from "/web/adsp_ring.mjs";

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

async function loadArtifacts(key) {
  const [manifest, wasmShared, wasmUnshared] = await Promise.all([
    fetchJson("/bundles/" + key + ".manifest.json"),
    fetchBytes("/bundles/" + key + ".shared.wasm"),
    fetchBytes("/bundles/" + key + ".unshared.wasm"),
  ]);
  return { manifest, wasmShared, wasmUnshared };
}

function sendParamPairs(handle, pairs) {
  if (handle.variant === "shared") {
    const pos = handle.producer.position();
    const when = pos >= 0 ? pos : 0;
    const batch = pairs.map(({ id, value }) => ({
      kind: EV_PARAM,
      flags: EV_FLAG_SINGLE,
      target: id >>> 0,
      when,
      group: 0,
      value,
    }));
    const rc = handle.producer.pushBatch(batch);
    assert(rc === ADSP_OK, "shared pushBatch rc===ADSP_OK (got " + rc + ")");
  } else {
    for (const { id, value } of pairs) {
      const rc = handle.producer.enqueueUnit([{
        kind: EV_PARAM,
        flags: EV_FLAG_SINGLE,
        target: id >>> 0,
        offset: 0,
        group: 0,
        value,
      }]);
      assert(rc === ADSP_OK, "unshared enqueueUnit rc===ADSP_OK (got " + rc + ")");
    }
  }
}

async function runOfflineKernel(key, { sr = 48000, frames = 48000, inCh = 2, outCh = 2, setupParams = null, setupTables = null, setupBanks = null, sendEvents = null }) {
  const { manifest, wasmShared, wasmUnshared } = await loadArtifacts(key);
  const picked = detectVariant(wasmShared, wasmUnshared);
  const expectedVariant = MODE === "shared" ? "shared" : "unshared";
  assert(picked && picked.variant === expectedVariant, key + ": detectVariant()==" + expectedVariant);
  const ctx = new OfflineAudioContext(outCh, frames, sr);
  await ctx.audioWorklet.addModule("/web/adsp_processor.mjs");
  const handle = await createAdspWorklet(ctx, manifest, { wasmShared, wasmUnshared }, {
    processorName: "adsp-audio-worklet",
    setupParams,
    setupTables,
    setupBanks,
  });
  if (inCh > 0) {
    const inBuf = ctx.createBuffer(inCh, frames, sr);
    for (let c = 0; c < inCh; c++) {
      const ch = inBuf.getChannelData(c);
      for (let i = 0; i < frames; i++) {
        ch[i] = 0.5 * Math.sin((2 * Math.PI * (440 + c * 110) * i) / sr);
      }
    }
    const srcNode = ctx.createBufferSource();
    srcNode.buffer = inBuf;
    srcNode.connect(handle.inputGains[0]);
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
    setupParams: [{ id: 0, value: 0.5 }, { id: 1, value: 0.25 }],
  });
  assert(gm.maxAbs > 0.2 && gm.maxAbs < 0.3, "gain_mix peak scaled to ~0.25 (got " + gm.maxAbs.toFixed(4) + ")");

  // 2. Biquad8 8-band EQ
  const bq = await runOfflineKernel("biquad8", { sr: 48000, frames: 24000, inCh: 2, outCh: 2 });
  assert(bq.energy > 10.0, "biquad8 rendered finite non-zero energy");

  // 3. Synth64 polyphonic note-on synthesis (output-only 0-input worklet)
  const syn = await runOfflineKernel("synth64", {
    sr: 48000, frames: 48000, inCh: 0, outCh: 2,
    sendEvents: (h) => {
      sendParamPairs(h, [
        { id: 0, value: 261.63 / 48000 },
        { id: 64, value: 0.8 },
        { id: 1, value: 329.63 / 48000 },
        { id: 65, value: 0.7 },
        { id: 2, value: 392.0 / 48000 },
        { id: 66, value: 0.7 },
      ]);
    },
  });
  assert(syn.energy > 1.0, "synth64 produced polyphonic audio (energy=" + syn.energy.toFixed(2) + ")");

  // 4. Fail-closed startup rejection (64-frame max_frames on 128-frame quantum) + clean recovery
  let rejected64 = false;
  const ctxRec = new OfflineAudioContext(2, 4096, 48000);
  await ctxRec.audioWorklet.addModule("/web/adsp_processor.mjs");
  try {
    const a64 = await loadArtifacts("gain_mix_64");
    const p64 = detectVariant(a64.wasmShared, a64.wasmUnshared);
    assert(Boolean(p64), "gain_mix_64 detectVariant non-null");
    await createAdspWorklet(
      ctxRec,
      a64.manifest,
      { wasmShared: a64.wasmShared, wasmUnshared: a64.wasmUnshared },
      { processorName: "adsp-audio-worklet" },
    );
  } catch (e) {
    rejected64 = true;
  }
  assert(rejected64, "gain_mix_64 rejected fail-closed on 128-frame Web Audio quantum");

  // Recovery on the SAME AudioContext after rejection
  const aOk = await loadArtifacts("gain_mix");
  const pOk = detectVariant(aOk.wasmShared, aOk.wasmUnshared);
  assert(Boolean(pOk), "gain_mix recovery detectVariant non-null");
  const recH = await createAdspWorklet(
    ctxRec,
    aOk.manifest,
    { wasmShared: aOk.wasmShared, wasmUnshared: aOk.wasmUnshared },
    { processorName: "adsp-audio-worklet" },
  );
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

function startStudioServer(studioDir, isolated) {
  const rootReal = fs.realpathSync(studioDir);
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const rawPath = (req.url || "/").split("?")[0];
      const rel = rawPath === "/" ? "index.html" : rawPath.replace(/^\/+/, "");
      if (!rel || rel.includes("..") || rel.includes("/") || rel.includes("\\")) {
        res.writeHead(400);
        res.end("invalid path");
        return;
      }
      const fp = path.join(rootReal, rel);
      let st;
      try {
        st = fs.lstatSync(fp);
      } catch {
        res.writeHead(404);
        res.end("not found");
        return;
      }
      if (!st.isFile() || st.isSymbolicLink()) {
        res.writeHead(403);
        res.end("forbidden");
        return;
      }
      const headers = {
        "Cache-Control": "no-store",
        "Content-Type": MIME[path.extname(rel)] || "application/octet-stream",
      };
      if (isolated) {
        headers["Cross-Origin-Opener-Policy"] = "same-origin";
        headers["Cross-Origin-Embedder-Policy"] = "require-corp";
        headers["Cross-Origin-Resource-Policy"] = "same-origin";
      }
      res.writeHead(200, headers);
      res.end(fs.readFileSync(fp));
    });
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => {
      const addr = server.address();
      resolve({ server, port: addr.port, url: `http://127.0.0.1:${addr.port}/index.html` });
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

async function runViaPlaywright(urls, studioUrls, engine) {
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
    for (const st of studioUrls) {
      const page = await browser.newPage({ viewport: { width: 390, height: 844 } });
      const pageErrors = [];
      page.on("pageerror", (e) => pageErrors.push(String(e)));
      await page.goto(st.url, { waitUntil: "networkidle" });
      const overflowPx = await page.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
      await page.click("#btn-start");
      await page.waitForFunction(
        () => document.getElementById("m-rtf")?.textContent?.trim() === "12 / 12",
        { timeout: 60000 },
      );
      await page.click('.ir-btn[data-ir="plate"]');
      await page.click("#btn-voice-run");
      const statusText = await page.textContent("#status-pill");
      const ok = pageErrors.length === 0 && overflowPx <= 0;
      results.push({
        engine,
        mode: `studio-${st.mode}`,
        ok,
        checks: [
          `studio 12/12 loaded (${st.mode})`,
          `390px overflow=${overflowPx}px`,
          `status=${statusText}`,
        ],
        rtf: {},
        errors: ok ? [] : [...pageErrors, ...(overflowPx > 0 ? [`390px horizontal overflow: ${overflowPx}px`] : [])],
      });
      await page.close();
    }
  } finally {
    await browser.close();
  }
  return results;
}

async function runViaChromeCdp(chromeBin, urls, studioUrls) {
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
    const openAndEval = async (u, pollExpr) => {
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
        const ev = await send("Runtime.evaluate", { expression: pollExpr, returnByValue: true });
        if (ev?.result?.value) {
          cert = JSON.parse(ev.result.value);
          break;
        }
        await new Promise((r) => setTimeout(r, 150));
      }
      ws.close();
      return cert;
    };

    for (const u of urls) {
      const cert = await openAndEval(
        u,
        "globalThis.__ADSP_CERT_RESULT__ ? JSON.stringify(globalThis.__ADSP_CERT_RESULT__) : ''",
      );
      if (!cert) throw new Error("Timed out waiting for __ADSP_CERT_RESULT__ on " + u);
      results.push({ engine: "chromium-cdp", ...cert });
    }
    for (const st of studioUrls) {
      const cert = await openAndEval(
        st.url,
        `(() => {
          const b = document.getElementById('btn-start');
          if (b && !b.disabled && !window.__clickedStart) { window.__clickedStart = true; b.click(); }
          const r = document.getElementById('m-rtf');
          if (r && r.textContent.trim() === '12 / 12') {
            return JSON.stringify({
              ok: true,
              mode: 'studio-${st.mode}',
              checks: ['studio 12/12 loaded (${st.mode})'],
              rtf: {},
              errors: [],
            });
          }
          return '';
        })()`,
      );
      if (!cert) throw new Error("Timed out waiting for Studio 12/12 on " + st.url);
      results.push({ engine: "chromium-cdp", ...cert });
    }
  } finally {
    proc.kill("SIGTERM");
  }
  return results;
}

function makePortPair() {
  let closed = false;
  const makeSide = (otherRef) => {
    const q = [];
    let handler = null;
    let scheduled = false;
    const drain = () => {
      scheduled = false;
      while (!closed && handler && q.length > 0) handler({ data: q.shift() });
    };
    return {
      get onmessage() { return handler; },
      set onmessage(fn) {
        handler = fn;
        if (fn && q.length > 0 && !scheduled) { scheduled = true; queueMicrotask(drain); }
      },
      postMessage(data) { if (!closed) otherRef()._enqueue(data); },
      _enqueue(data) {
        if (closed) return;
        q.push(data);
        if (handler && !scheduled) { scheduled = true; queueMicrotask(drain); }
      },
      close() { closed = true; },
    };
  };
  let b;
  const a = makeSide(() => b);
  b = makeSide(() => a);
  return [a, b];
}

async function runHeadlessContractSelfCheck(spec) {
  // Stage studio_app.mjs beside ext/audio_rt/web/*.mjs in a temp dir so relative imports resolve identically to /audio/
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "adsp-studio-check-"));
  try {
    for (const f of ["adsp_main.mjs", "adsp_processor.mjs", "adsp_ring.mjs"]) {
      fs.copyFileSync(path.join(WEB_DIR, f), path.join(tmpDir, f));
    }
    fs.copyFileSync(path.join(REPO_ROOT, "examples/audio_rt/studio/web/studio_app.mjs"), path.join(tmpDir, "studio_app.mjs"));
    const studio = await import(pathToFileURL(path.join(tmpDir, "studio_app.mjs")).href);

    let frame = 0;
    let nextProcPort = null;
    const ProcCls = createAdspProcessorClass(
      class { constructor() { this.port = nextProcPort; } },
      () => 48000,
      () => frame,
    );
    const fakeCtx = {
      renderQuantumSize: 128,
      createGain: () => ({ connect() {}, disconnect() {} }),
    };

    for (const forceVariant of ["shared", "unshared"]) {
      const makeNode = (_ctx, name, nodeOpts) => {
        if (name !== "adsp-audio-worklet") throw new Error("unexpected processorName: " + name);
        const [mainPort, procPort] = makePortPair();
        nextProcPort = procPort;
        const proc = new ProcCls({ processorOptions: nodeOpts.processorOptions });
        nextProcPort = null;
        return {
          port: mainPort,
          proc,
          connect() {},
          disconnect() {},
          addEventListener() {},
        };
      };

      // 1. gain_mix with setupParams & inputGains[0]
      const gmM = JSON.parse(fs.readFileSync(spec.gain_mix.manifest, "utf8"));
      const gmS = new Uint8Array(fs.readFileSync(spec.gain_mix.shared));
      const gmU = new Uint8Array(fs.readFileSync(spec.gain_mix.unshared));
      const picked = detectVariant(gmS, gmU, { crossOriginIsolated: forceVariant === "shared", forceVariant });
      if (!picked || picked.variant !== forceVariant) throw new Error("detectVariant mismatch for " + forceVariant);
      const gmH = await createAdspWorklet(fakeCtx, gmM, { wasmShared: gmS, wasmUnshared: gmU }, {
        crossOriginIsolated: forceVariant === "shared",
        forceVariant,
        setupParams: [{ id: 0, value: 0.5 }, { id: 1, value: 0.25 }],
        createWorkletNode: makeNode,
      });
      if (!gmH.inputGains || !gmH.inputGains[0]) throw new Error("gain_mix missing inputGains[0]");
      const in0 = [new Float32Array(128).fill(0.5), new Float32Array(128).fill(0.5)];
      const out0 = [new Float32Array(128), new Float32Array(128)];
      gmH.node.proc.process([in0], [out0]);
      if (Math.abs(out0[0][0] - 0.25) > 1e-4 || Math.abs(out0[1][0] - 0.125) > 1e-4) {
        throw new Error(`gain_mix setupParams scaling failed (${forceVariant}): got [${out0[0][0]}, ${out0[1][0]}]`);
      }
      await gmH.retire();

      // 2. biquad8 + studio_app sendBankUpdate (8 partial sections <= group_cap=16)
      const bqM = JSON.parse(fs.readFileSync(spec.biquad8.manifest, "utf8"));
      const bqS = new Uint8Array(fs.readFileSync(spec.biquad8.shared));
      const bqU = new Uint8Array(fs.readFileSync(spec.biquad8.unshared));
      const bqH = await createAdspWorklet(fakeCtx, bqM, { wasmShared: bqS, wasmUnshared: bqU }, {
        crossOriginIsolated: forceVariant === "shared",
        forceVariant,
        createWorkletNode: makeNode,
      });
      const bank = studio.buildEqBank(48000, new Float32Array([3, 2, 1, 0, -1, 1, 2, 3]));
      const brc = studio.sendBankUpdate(bqH, 0, bank);
      if (brc !== ADSP_OK) throw new Error(`studio sendBankUpdate failed (${forceVariant}): rc=${brc}`);
      bqH.node.proc.process([[new Float32Array(128).fill(0.1), new Float32Array(128).fill(0.1)]], [[new Float32Array(128), new Float32Array(128)]]);
      await bqH.retire();

      // 2b. biquad8 as the Studio boots it (studioBundleOptions): the UI's flat EQ is an exact pass-through (not the
      // kernel's default 8 x 2 kHz lowpass bank), and every sendBankUpdate section reaches the kernel (the low bands
      // the kernel's Schur-Cohn margin rejects fall back to pass-through, never to a stale section).
      const pump = () => new Promise((r) => setTimeout(r, 0));
      const runEq = async (h, x, n) => {
        const y = new Float32Array(n);
        for (let off = 0; off < n; off += 128) {
          const xi = x.subarray(off, off + 128);
          const o = [new Float32Array(128), new Float32Array(128)];
          h.node.proc.process([[xi, xi]], [o]);
          y.set(o[0], off);
          await pump();
        }
        return y;
      };
      const eqH = await createAdspWorklet(fakeCtx, bqM, { wasmShared: bqS, wasmUnshared: bqU }, {
        crossOriginIsolated: forceVariant === "shared",
        forceVariant,
        createWorkletNode: makeNode,
        ...studio.studioBundleOptions("biquad8", bqM, 48000, "hall", new Float32Array(8)),
      });
      let seed = 541;
      const xn = new Float32Array(4096).map(() => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return (seed / 4294967296 - 0.5) * 0.5; });
      const yFlat = await runEq(eqH, xn, 4096);
      for (let i = 0; i < 4096; i++) {
        if (Math.abs(yFlat[i] - xn[i]) > 1e-6) throw new Error(`studio EQ boot is not the UI's flat EQ (${forceVariant}): |y-x|=${Math.abs(yFlat[i] - xn[i])} at ${i}`);
      }
      const eqBank = Array.from(studio.buildEqBank(48000, new Float32Array([6, -6, 3, -3, 6, -6, 3, -3])));
      // Independent EQ oracle: bands < 500 Hz use a Jury-stable 1st-order shelf (margin >= 0.015), bands >= 500 Hz
      // use RBJ peaking (q = 1.2); every band must also pass biquadSectionAdmissible so no slider silently fails.
      const eqGains = [6, -6, 3, -3, 6, -6, 3, -3];
      [60, 170, 350, 1000, 2500, 5000, 10000, 14000].forEach((f, sct) => {
        const gDb = eqGains[sct];
        let want;
        if (f < 500) {
          const g = Math.pow(10, gDb / 20), p = Math.min(0.985, Math.max(0.5, Math.exp((-2 * Math.PI * f) / 48000)));
          want = [1 + (g - 1) * (1 - p), -p, 0, -p, 0];
        } else {
          const A = Math.pow(10, gDb / 40), w0 = (2 * Math.PI * f) / 48000, al = Math.sin(w0) / 2.4, a0 = 1 + al / A;
          want = [(1 + al * A) / a0, (-2 * Math.cos(w0)) / a0, (1 - al * A) / a0, (-2 * Math.cos(w0)) / a0, (1 - al / A) / a0];
        }
        const got = eqBank.slice(sct * 5, sct * 5 + 5);
        if (!studio.biquadSectionAdmissible(got)) throw new Error(`studio EQ ${f} Hz failed biquadSectionAdmissible (${forceVariant})`);
        for (let j = 0; j < 5; j++) {
          if (Math.abs(got[j] - want[j]) > 1e-6) throw new Error(`studio EQ ${f} Hz coeff ${j}: ${got[j]} != ${want[j]} (${forceVariant})`);
        }
      });
      if (studio.sendBankUpdate(eqH, 0, Float32Array.from(eqBank)) !== ADSP_OK) throw new Error("studio EQ sendBankUpdate rc");
      await runEq(eqH, new Float32Array(2048), 2048);
      const yEq = await runEq(eqH, xn, 4096);
      let ref = Float64Array.from(xn);
      for (let sct = 0; sct < 8; sct++) {
        const [b0, b1, b2, a1, a2] = eqBank.slice(sct * 5, sct * 5 + 5);
        const nx = new Float64Array(4096);
        let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
        for (let i = 0; i < 4096; i++) {
          const v = b0 * ref[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2;
          x2 = x1; x1 = ref[i]; y2 = y1; y1 = v; nx[i] = v;
        }
        ref = nx;
      }
      for (let i = 0; i < 4096; i++) {
        if (Math.abs(yEq[i] - ref[i]) > 1e-4) throw new Error(`studio EQ sendBankUpdate not applied as built (${forceVariant}): |y-ref|=${Math.abs(yEq[i] - ref[i])} at ${i}`);
      }
      await eqH.retire();

      // 3. synth64 + studio_app sendParamEvents
      const synM = JSON.parse(fs.readFileSync(spec.synth64.manifest, "utf8"));
      const synS = new Uint8Array(fs.readFileSync(spec.synth64.shared));
      const synU = new Uint8Array(fs.readFileSync(spec.synth64.unshared));
      const synH = await createAdspWorklet(fakeCtx, synM, { wasmShared: synS, wasmUnshared: synU }, {
        crossOriginIsolated: forceVariant === "shared",
        forceVariant,
        createWorkletNode: makeNode,
      });
      const prc = studio.sendParamEvents(synH, [
        { target: 0, value: 261.63 / 48000, offset: 0 },
        { target: 64, value: 0.8, offset: 0 },
      ]);
      if (prc !== ADSP_OK) throw new Error(`studio sendParamEvents failed (${forceVariant}): rc=${prc}`);
      const synOut = [new Float32Array(128), new Float32Array(128)];
      synH.node.proc.process([], [synOut]);
      await synH.retire();

      // 3b. synth64 as the Studio boots it: silent until a note (the kernel defaults all 64 gates to 1.0), then audible.
      const synB = await createAdspWorklet(fakeCtx, synM, { wasmShared: synS, wasmUnshared: synU }, {
        crossOriginIsolated: forceVariant === "shared",
        forceVariant,
        createWorkletNode: makeNode,
        ...studio.studioBundleOptions("synth64", synM, 48000),
      });
      const peakOf = async (h, quanta) => {
        let pk = 0;
        for (let q = 0; q < quanta; q++) {
          const o = [new Float32Array(128), new Float32Array(128)];
          h.node.proc.process([], [o]);
          for (let i = 0; i < 128; i++) pk = Math.max(pk, Math.abs(o[0][i]), Math.abs(o[1][i]));
          await pump();
        }
        return pk;
      };
      const pkBoot = await peakOf(synB, 32);
      if (pkBoot !== 0) throw new Error(`studio synth64 boot is not silent (${forceVariant}): peak=${pkBoot}`);
      studio.sendParamEvents(synB, [{ target: 5, value: 440 / 48000, offset: 0 }, { target: 69, value: 0.8, offset: 0 }]);
      const pkNote = await peakOf(synB, 32);
      if (!(pkNote > 1e-3)) throw new Error(`studio synth64 note is silent (${forceVariant}): peak=${pkNote}`);
      await synB.retire();

      // 4. gain_mix_64 fail-closed rejection on 128-frame quantum
      const m64 = JSON.parse(fs.readFileSync(spec.gain_mix_64.manifest, "utf8"));
      const w64s = new Uint8Array(fs.readFileSync(spec.gain_mix_64.shared));
      const w64u = new Uint8Array(fs.readFileSync(spec.gain_mix_64.unshared));
      let rejected = false;
      try {
        await createAdspWorklet(fakeCtx, m64, { wasmShared: w64s, wasmUnshared: w64u }, {
          crossOriginIsolated: forceVariant === "shared",
          forceVariant,
          createWorkletNode: makeNode,
        });
      } catch (_) {
        rejected = true;
      }
      if (!rejected) throw new Error(`gain_mix_64 must fail closed (${forceVariant})`);
    }

    // 5. Verify buildConvolverSetupTables produces 4 finite 132*P spectral tables
    const fakeTblMeta = [{ id: 0, length: 132 * 8 }, { id: 1, length: 132 * 8 }, { id: 2, length: 132 * 8 }, { id: 3, length: 132 * 8 }];
    const convTbls = studio.buildConvolverSetupTables("hall", fakeTblMeta);
    if (convTbls.length !== 4 || convTbls.some((t, idx) => t.id !== idx || t.values.length !== 132 * 8 || !Number.isFinite(t.values[0]))) {
      throw new Error("buildConvolverSetupTables produced invalid spectral table layout");
    }
    // 5b. The Studio boots convolver_1s with exactly those 4 IR spectra as setupTables (else the reverb runs on empty tables).
    const cvOpt = studio.studioBundleOptions("convolver_1s", { tables: fakeTblMeta }, 48000, "hall");
    if (!Array.isArray(cvOpt.setupTables) || cvOpt.setupTables.length !== 4 || cvOpt.setupTables.some((t, idx) => t.id !== convTbls[idx].id
        || t.values.length !== convTbls[idx].values.length || t.values.some((v, k) => v !== convTbls[idx].values[k]))) {
      throw new Error("studioBundleOptions(convolver_1s) must pass the 4 partitioned IR tables as setupTables");
    }
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
}


async function verifyStudioSelfCheck(srvStd, srvIso) {
  const rHtml = await fetch(srvStd.url);
  if (!rHtml.ok) throw new Error(`Studio index.html HTTP ${rHtml.status}`);
  const html = await rHtml.text();
  if (!html.includes("Content-Security-Policy") || html.includes("frame-ancestors")) {
    throw new Error("Studio index.html CSP self-check failed");
  }
  const rIso = await fetch(srvIso.url);
  if (rIso.headers.get("cross-origin-opener-policy") !== "same-origin" ||
      rIso.headers.get("cross-origin-embedder-policy") !== "require-corp") {
    throw new Error("Studio isolated server COOP/COEP header check failed");
  }
  const rMan = await fetch(`http://127.0.0.1:${srvStd.port}/studio_manifest.json`);
  if (!rMan.ok) throw new Error(`Studio studio_manifest.json HTTP ${rMan.status}`);
  const man = await rMan.json();
  const keys = Object.keys(man.modules || {});
  if (keys.length !== 19) throw new Error(`Studio expected 19 modules, got ${keys.length}`);
  for (const k of keys) {
    const ent = man.modules[k];
    const [rm, ru, rs] = await Promise.all([
      fetch(`http://127.0.0.1:${srvStd.port}/${ent.manifest}`),
      fetch(`http://127.0.0.1:${srvStd.port}/${ent.unshared}`),
      fetch(`http://127.0.0.1:${srvStd.port}/${ent.shared}`),
    ]);
    if (!rm.ok || !ru.ok || !rs.ok) throw new Error(`Studio module ${k} HTTP fetch failed`);
    const ub = new Uint8Array(await ru.arrayBuffer());
    const sb = new Uint8Array(await rs.arrayBuffer());
    if (ub[0] !== 0 || ub[1] !== 97 || ub[2] !== 115 || ub[3] !== 109 ||
        sb[0] !== 0 || sb[1] !== 97 || sb[2] !== 115 || sb[3] !== 109) {
      throw new Error(`Studio module ${k} invalid wasm magic`);
    }
  }
  const wkeys = Object.keys(man.worker_modules || {});
  if (wkeys.length !== 2) throw new Error(`Studio expected 2 worker_modules, got ${wkeys.length}`);
  for (const wk of wkeys) {
    const rw = await fetch(`http://127.0.0.1:${srvStd.port}/${wk}`);
    if (!rw.ok) throw new Error(`Studio worker module ${wk} HTTP fetch failed`);
    const wb = new Uint8Array(await rw.arrayBuffer());
    if (wb[0] !== 0 || wb[1] !== 97 || wb[2] !== 115 || wb[3] !== 109) {
      throw new Error(`Studio worker module ${wk} invalid wasm magic`);
    }
  }
  console.log("[OK] [BROWSER] local Studio server verified (index.html, CSP, 19 audited + 2 worker wasm32 modules)");
}

async function main() {
  const opts = parseArgs(process.argv);
  if (!opts.specPath && !opts.studioDir) {
    console.error(
      "Usage: web_worklet_browser_test.mjs [<worklet_spec.json>] [--studio-dir <dir>] [--require-browser] [--browser auto|chromium|firefox|webkit] [--self-check]",
    );
    process.exit(2);
  }
  const servers = [];
  const urls = [];
  const studioUrls = [];
  let spec = null;
  let srvIso = null;
  let srvStd = null;
  let stuIso = null;
  let stuStd = null;

  try {
    if (opts.specPath) {
      spec = JSON.parse(fs.readFileSync(opts.specPath, "utf8"));
      srvIso = await startBundleServer(spec, true);
      srvStd = await startBundleServer(spec, false);
      servers.push(srvIso.server, srvStd.server);
      urls.push(srvIso.url, srvStd.url);
    }
    if (opts.studioDir) {
      stuIso = await startStudioServer(opts.studioDir, true);
      stuStd = await startStudioServer(opts.studioDir, false);
      servers.push(stuIso.server, stuStd.server);
      studioUrls.push({ mode: "unshared", url: stuStd.url }, { mode: "shared", url: stuIso.url });
    }

    if (opts.selfCheck) {
      if (srvIso && srvStd) {
        const r1 = await fetch(srvIso.url);
        const r2 = await fetch(srvStd.url);
        if (r1.headers.get("cross-origin-opener-policy") !== "same-origin" ||
            r1.headers.get("cross-origin-embedder-policy") !== "require-corp" ||
            r2.headers.get("cross-origin-opener-policy") !== null) {
          throw new Error("COOP/COEP header verification failed");
        }
        const rWeb = await fetch(`http://127.0.0.1:${srvIso.port}/web/adsp_processor.mjs`);
        if (!rWeb.ok) throw new Error("Failed to serve /web/adsp_processor.mjs");
        const htmlIso = await r1.text();
        if (htmlIso.includes("adsp-processor") || htmlIso.includes("inputNodes") ||
            !htmlIso.includes("createAdspWorklet(ctx, manifest,") || !htmlIso.includes("handle.inputGains[0]")) {
          throw new Error("cert HTML failed worklet API contract check");
        }
        await runHeadlessContractSelfCheck(spec);
        console.log("[OK] [BROWSER] local COOP/COEP + MessagePort bundle servers & headless studio/cert contract verified");
      }
      if (stuStd && stuIso) {
        await verifyStudioSelfCheck(stuStd, stuIso);
      }
      return;
    }

    let results = null;
    if (opts.browser === "auto" || opts.browser === "chromium" || opts.browser === "firefox" || opts.browser === "webkit") {
      const eng = opts.browser === "auto" ? "chromium" : opts.browser;
      results = await runViaPlaywright(urls, studioUrls, eng);
    }
    if (!results) {
      const chromeBin = findChromeBinary();
      if (chromeBin) {
        results = await runViaChromeCdp(chromeBin, urls, studioUrls);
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
    for (const s of servers) s.close();
  }
}

main().catch((err) => {
  console.error(err);
  process.exit(1);
});
