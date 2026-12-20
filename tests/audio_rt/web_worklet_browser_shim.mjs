// tests/audio_rt/web_worklet_browser_shim.mjs -- Thin Node HTTP/Playwright/CDP/Worklet host shim for tests/audio_rt/web_worklet_browser.aln.
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawn } from "node:child_process";
import { fileURLToPath, pathToFileURL } from "node:url";
import { webcrypto } from "node:crypto";
import { createAdspWorklet, detectVariant } from "../../ext/audio_rt/web/adsp_main.mjs";
import { createAdspProcessorClass } from "../../ext/audio_rt/web/adsp_processor.mjs";

if (!globalThis.crypto || !globalThis.crypto.subtle) globalThis.crypto = webcrypto;
const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const WEB_DIR = path.join(REPO_ROOT, "ext/audio_rt/web");
const MIME = { ".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8", ".mjs": "text/javascript; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".json": "application/json; charset=utf-8", ".wasm": "application/wasm" };

const cfg = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const certHtmlFor = (mode) => fs.readFileSync(cfg.certHtmlPath, "utf8").replace("__ADSP_MODE__", JSON.stringify(mode));

function startBundleServer(spec, isolated) {
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const urlPath = (req.url || "/").split("?")[0], h = { "Cache-Control": "no-store" };
      if (isolated) { h["Cross-Origin-Opener-Policy"] = "same-origin"; h["Cross-Origin-Embedder-Policy"] = "require-corp"; h["Cross-Origin-Resource-Policy"] = "same-origin"; }
      if (urlPath === "/" || urlPath === "/cert.html") { h["Content-Type"] = MIME[".html"]; res.writeHead(200, h); res.end(certHtmlFor(isolated ? "shared" : "unshared")); return; }
      if (urlPath.startsWith("/web/")) {
        const base = path.basename(urlPath), fp = path.join(WEB_DIR, base);
        if (!fs.existsSync(fp)) { res.writeHead(404); res.end("not found"); return; }
        h["Content-Type"] = MIME[path.extname(base)] || "application/octet-stream"; res.writeHead(200, h); res.end(fs.readFileSync(fp)); return;
      }
      if (urlPath.startsWith("/bundles/")) {
        const base = path.basename(urlPath); let fp = null;
        for (const [k, ent] of Object.entries(spec)) {
          if (base === k + ".manifest.json") fp = ent.manifest;
          else if (base === k + ".shared.wasm") fp = ent.shared;
          else if (base === k + ".unshared.wasm") fp = ent.unshared;
        }
        if (!fp || !fs.existsSync(fp)) { res.writeHead(404); res.end("not found"); return; }
        h["Content-Type"] = MIME[path.extname(base)] || "application/octet-stream"; res.writeHead(200, h); res.end(fs.readFileSync(fp)); return;
      }
      res.writeHead(404); res.end("not found");
    });
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => { const { port } = server.address(); resolve({ server, port, url: `http://127.0.0.1:${port}/cert.html` }); });
  });
}

function startStudioServer(studioDir, isolated) {
  const rootReal = fs.realpathSync(studioDir);
  return new Promise((resolve, reject) => {
    const server = http.createServer((req, res) => {
      const rel = ((req.url || "/").split("?")[0] === "/") ? "index.html" : (req.url || "/").split("?")[0].replace(/^\/+/, "");
      if (!rel || rel.includes("..") || rel.includes("/") || rel.includes("\\")) { res.writeHead(400); res.end("bad"); return; }
      const fp = path.join(rootReal, rel);
      let st; try { st = fs.lstatSync(fp); } catch { res.writeHead(404); res.end("not found"); return; }
      if (!st.isFile() || st.isSymbolicLink()) { res.writeHead(403); res.end("forbidden"); return; }
      const h = { "Cache-Control": "no-store", "Content-Type": MIME[path.extname(rel)] || "application/octet-stream" };
      if (isolated) { h["Cross-Origin-Opener-Policy"] = "same-origin"; h["Cross-Origin-Embedder-Policy"] = "require-corp"; h["Cross-Origin-Resource-Policy"] = "same-origin"; }
      res.writeHead(200, h); res.end(fs.readFileSync(fp));
    });
    server.on("error", reject);
    server.listen(0, "127.0.0.1", () => { const { port } = server.address(); resolve({ server, port, url: `http://127.0.0.1:${port}/index.html` }); });
  });
}

function makePortPair() {
  let closed = false;
  const mk = (other) => {
    const q = []; let h = null, s = false;
    const d = () => { s = false; while (!closed && h && q.length) h({ data: q.shift() }); };
    return {
      get onmessage() { return h; }, set onmessage(fn) { h = fn; if (fn && q.length && !s) { s = true; queueMicrotask(d); } },
      postMessage(x) { if (!closed) other()._e(x); }, _e(x) { if (!closed) { q.push(x); if (h && !s) { s = true; queueMicrotask(d); } } },
      close() { closed = true; },
    };
  };
  let b; const a = mk(() => b); b = mk(() => a); return [a, b];
}

async function runHeadlessContract(spec) {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "adsp-studio-check-"));
  try {
    for (const f of ["adsp_main.mjs", "adsp_processor.mjs", "adsp_ring.mjs"]) fs.copyFileSync(path.join(WEB_DIR, f), path.join(tmpDir, f));
    fs.copyFileSync(path.join(REPO_ROOT, "examples/audio_rt/studio/web/studio_app.mjs"), path.join(tmpDir, "studio_app.mjs"));
    const studio = await import(pathToFileURL(path.join(tmpDir, "studio_app.mjs")).href);
    let nextPort = null;
    const ProcCls = createAdspProcessorClass(class { constructor() { this.port = nextPort; } }, () => 48000, () => 0);
    const fakeCtx = { renderQuantumSize: 128, createGain: () => ({ connect() {}, disconnect() {} }) };
    const pump = () => new Promise((r) => setTimeout(r, 0));
    const variants = {};
    for (const fv of ["shared", "unshared"]) {
      let badProcName = false;
      const makeNode = (_c, name, opts) => {
        if (name !== "adsp-audio-worklet") badProcName = true;
        const [mp, pp] = makePortPair(); nextPort = pp;
        const proc = new ProcCls({ processorOptions: opts.processorOptions }); nextPort = null;
        return { port: mp, proc, connect() {}, disconnect() {}, addEventListener() {} };
      };
      const loadB = (k) => [JSON.parse(fs.readFileSync(spec[k].manifest, "utf8")), new Uint8Array(fs.readFileSync(spec[k].shared)), new Uint8Array(fs.readFileSync(spec[k].unshared))];
      const [gmM, gmS, gmU] = loadB("gain_mix");
      const picked = detectVariant(gmS, gmU, { crossOriginIsolated: fv === "shared", forceVariant: fv });
      const gmH = await createAdspWorklet(fakeCtx, gmM, { wasmShared: gmS, wasmUnshared: gmU }, { crossOriginIsolated: fv === "shared", forceVariant: fv, setupParams: [{ id: 0, value: 0.5 }, { id: 1, value: 0.25 }], createWorkletNode: makeNode });
      const gmHasIn = Boolean(gmH.inputGains && gmH.inputGains[0]);
      const out0 = [new Float32Array(128), new Float32Array(128)];
      gmH.node.proc.process([[new Float32Array(128).fill(0.5), new Float32Array(128).fill(0.5)]], [out0]);
      const gmOut = [out0[0][0], out0[1][0]]; await gmH.retire();

      const [bqM, bqS, bqU] = loadB("biquad8");
      const bqH = await createAdspWorklet(fakeCtx, bqM, { wasmShared: bqS, wasmUnshared: bqU }, { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode: makeNode });
      const brc = studio.sendBankUpdate(bqH, 0, studio.buildEqBank(48000, new Float32Array([3, 2, 1, 0, -1, 1, 2, 3])));
      bqH.node.proc.process([[new Float32Array(128).fill(0.1), new Float32Array(128).fill(0.1)]], [[new Float32Array(128), new Float32Array(128)]]);
      await bqH.retire();

      const runEq = async (h, x, n) => {
        const y = new Float32Array(n);
        for (let off = 0; off < n; off += 128) { const xi = x.subarray(off, off + 128), o = [new Float32Array(128), new Float32Array(128)]; h.node.proc.process([[xi, xi]], [o]); y.set(o[0], off); await pump(); }
        return y;
      };
      const eqH = await createAdspWorklet(fakeCtx, bqM, { wasmShared: bqS, wasmUnshared: bqU }, { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode: makeNode, ...studio.studioBundleOptions("biquad8", bqM, 48000, "hall", new Float32Array(8)) });
      let seed = 541;
      const xn = new Float32Array(4096).map(() => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return (seed / 4294967296 - 0.5) * 0.5; });
      const yFlat = await runEq(eqH, xn, 4096);
      let flatMaxDiff = 0; for (let i = 0; i < 4096; i++) flatMaxDiff = Math.max(flatMaxDiff, Math.abs(yFlat[i] - xn[i]));
      const eqBank = Array.from(studio.buildEqBank(48000, new Float32Array([6, -6, 3, -3, 6, -6, 3, -3])));
      const eqAdm = Array.from({ length: 8 }, (_, s) => Boolean(studio.biquadSectionAdmissible(eqBank.slice(s * 5, s * 5 + 5))));
      const eqRc = studio.sendBankUpdate(eqH, 0, Float32Array.from(eqBank));
      await runEq(eqH, new Float32Array(2048), 2048);
      const yEq = await runEq(eqH, xn, 4096);
      let ref = Float64Array.from(xn);
      for (let sct = 0; sct < 8; sct++) {
        const [b0, b1, b2, a1, a2] = eqBank.slice(sct * 5, sct * 5 + 5), nx = new Float64Array(4096);
        let x1 = 0, x2 = 0, y1 = 0, y2 = 0;
        for (let i = 0; i < 4096; i++) { const v = b0 * ref[i] + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = ref[i]; y2 = y1; y1 = v; nx[i] = v; }
        ref = nx;
      }
      let eqMaxDiff = 0; for (let i = 0; i < 4096; i++) eqMaxDiff = Math.max(eqMaxDiff, Math.abs(yEq[i] - ref[i]));
      await eqH.retire();

      const [synM, synS, synU] = loadB("synth64");
      const synH = await createAdspWorklet(fakeCtx, synM, { wasmShared: synS, wasmUnshared: synU }, { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode: makeNode });
      const prc = studio.sendParamEvents(synH, [{ target: 0, value: 261.63 / 48000, offset: 0 }, { target: 64, value: 0.8, offset: 0 }]);
      synH.node.proc.process([], [[new Float32Array(128), new Float32Array(128)]]); await synH.retire();
      const synB = await createAdspWorklet(fakeCtx, synM, { wasmShared: synS, wasmUnshared: synU }, { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode: makeNode, ...studio.studioBundleOptions("synth64", synM, 48000) });
      const peakOf = async (h, q) => { let pk = 0; for (let k = 0; k < q; k++) { const o = [new Float32Array(128), new Float32Array(128)]; h.node.proc.process([], [o]); for (let i = 0; i < 128; i++) pk = Math.max(pk, Math.abs(o[0][i]), Math.abs(o[1][i])); await pump(); } return pk; };
      const pkBoot = await peakOf(synB, 32);
      studio.sendParamEvents(synB, [{ target: 5, value: 440 / 48000, offset: 0 }, { target: 69, value: 0.8, offset: 0 }]);
      const pkNote = await peakOf(synB, 32); await synB.retire();

      const [m64, w64s, w64u] = loadB("gain_mix_64");
      let rej64 = false;
      try { await createAdspWorklet(fakeCtx, m64, { wasmShared: w64s, wasmUnshared: w64u }, { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode: makeNode }); } catch (_) { rej64 = true; }
      variants[fv] = { badProcName, picked: picked?.variant || "", gmHasIn, gmOut, brc, flatMaxDiff, eqBank, eqAdm, eqRc, eqMaxDiff, prc, pkBoot, pkNote, rej64 };
    }
    const fakeTbl = [{ id: 0, length: 1056 }, { id: 1, length: 1056 }, { id: 2, length: 1056 }, { id: 3, length: 1056 }];
    const convTbls = studio.buildConvolverSetupTables("hall", fakeTbl);
    const cvOpt = studio.studioBundleOptions("convolver_1s", { tables: fakeTbl }, 48000, "hall");
    const convOk = convTbls.length === 4 && convTbls.every((t, i) => t.id === i && t.values.length === 1056 && Number.isFinite(t.values[0]));
    const convMatch = Array.isArray(cvOpt.setupTables) && cvOpt.setupTables.length === 4 && cvOpt.setupTables.every((t, i) => t.id === convTbls[i].id && t.values.length === convTbls[i].values.length && t.values.every((v, k) => v === convTbls[i].values[k]));
    return { variants, convOk, convMatch };
  } finally { fs.rmSync(tmpDir, { recursive: true, force: true }); }
}

async function runPlaywright(urls, studioUrls, engine) {
  let pw = null; try { pw = await import("playwright"); } catch { return null; }
  const browser = await (pw[engine] || pw.chromium).launch({ headless: true, args: engine === "chromium" ? ["--autoplay-policy=no-user-gesture-required"] : [] });
  const results = [];
  try {
    for (const u of urls) {
      const p = await browser.newPage(), errs = []; p.on("pageerror", (e) => errs.push(String(e)));
      await p.goto(u, { waitUntil: "domcontentloaded" });
      await p.waitForFunction(() => Boolean(globalThis.__ADSP_CERT_RESULT__), { timeout: 60000 });
      const res = await p.evaluate(() => globalThis.__ADSP_CERT_RESULT__);
      if (errs.length) res.errors.push(...errs); results.push({ engine, ...res }); await p.close();
    }
    for (const st of studioUrls) {
      const p = await browser.newPage({ viewport: { width: 390, height: 844 } }), errs = []; p.on("pageerror", (e) => errs.push(String(e)));
      await p.goto(st.url, { waitUntil: "networkidle" });
      const ov = await p.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
      await p.click("#btn-start"); await p.waitForFunction(() => document.getElementById("m-rtf")?.textContent?.trim() === "12 / 12", { timeout: 60000 });
      await p.click('.ir-btn[data-ir="plate"]'); await p.click("#btn-voice-run");
      const statusText = await p.textContent("#status-pill"), ok = errs.length === 0 && ov <= 0;
      results.push({ engine, mode: `studio-${st.mode}`, ok, checks: [`studio 12/12 loaded (${st.mode})`, `390px overflow=${ov}px`, `status=${statusText}`], rtf: {}, errors: ok ? [] : [...errs, ...(ov > 0 ? [`overflow: ${ov}px`] : [])] });
      await p.close();
    }
  } finally { await browser.close(); }
  return results;
}

async function runChromeCdp(chromeBin, urls, studioUrls) {
  const proc = spawn(chromeBin, ["--headless=new", "--no-sandbox", "--disable-gpu", "--remote-debugging-port=0", "--autoplay-policy=no-user-gesture-required", "about:blank"], { stdio: ["ignore", "pipe", "pipe"] });
  let wsBase = null;
  await new Promise((res, rej) => {
    const t = setTimeout(() => rej(new Error("Chrome WS timeout")), 15000);
    proc.stderr.on("data", (c) => { const m = String(c).match(/DevTools listening on (ws:\/\/[^\s]+)/); if (m) { wsBase = m[1]; clearTimeout(t); res(); } });
    proc.on("exit", (c) => { clearTimeout(t); if (!wsBase) rej(new Error("Chrome exit " + c)); });
  });
  const dport = wsBase.match(/:(\d+)\//)[1], results = [];
  try {
    const openEval = async (u, expr) => {
      const tgt = await (await fetch(`http://127.0.0.1:${dport}/json/new?${encodeURIComponent(u)}`, { method: "PUT" })).json();
      const ws = new WebSocket(tgt.webSocketDebuggerUrl); await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
      let nid = 1;
      const send = (method, params = {}) => new Promise((r, j) => {
        const id = nid++, onM = (ev) => { const m = JSON.parse(String(ev.data)); if (m.id === id) { ws.removeEventListener("message", onM); m.error ? j(new Error(m.error.message)) : r(m.result); } };
        ws.addEventListener("message", onM); ws.send(JSON.stringify({ id, method, params }));
      });
      await send("Runtime.enable");
      const t0 = Date.now(); let cert = null;
      while (Date.now() - t0 < 60000) { const ev = await send("Runtime.evaluate", { expression: expr, returnByValue: true }); if (ev?.result?.value) { cert = JSON.parse(ev.result.value); break; } await new Promise((r) => setTimeout(r, 150)); }
      ws.close(); return cert;
    };
    for (const u of urls) {
      const cert = await openEval(u, "globalThis.__ADSP_CERT_RESULT__ ? JSON.stringify(globalThis.__ADSP_CERT_RESULT__) : ''");
      if (!cert) throw new Error("CDP cert timeout " + u); results.push({ engine: "chromium-cdp", ...cert });
    }
    for (const st of studioUrls) {
      const cert = await openEval(st.url, `(()=>{const b=document.getElementById('btn-start');if(b&&!b.disabled&&!window.__cs){window.__cs=1;b.click();}const r=document.getElementById('m-rtf');return r&&r.textContent.trim()==='12 / 12'?JSON.stringify({ok:true,mode:'studio-${st.mode}',checks:['studio 12/12 loaded (${st.mode})'],rtf:{},errors:[]}):''})()`);
      if (!cert) throw new Error("CDP studio timeout " + st.url); results.push({ engine: "chromium-cdp", ...cert });
    }
  } finally { proc.kill("SIGTERM"); }
  return results;
}

const servers = [], urls = [], studioUrls = [];
let spec = null, srvIso = null, srvStd = null, stuIso = null, stuStd = null;
try {
  if (cfg.specPath) {
    spec = JSON.parse(fs.readFileSync(cfg.specPath, "utf8"));
    srvIso = await startBundleServer(spec, true); srvStd = await startBundleServer(spec, false);
    servers.push(srvIso.server, srvStd.server); urls.push(srvIso.url, srvStd.url);
  }
  if (cfg.studioDir) {
    stuIso = await startStudioServer(cfg.studioDir, true); stuStd = await startStudioServer(cfg.studioDir, false);
    servers.push(stuIso.server, stuStd.server); studioUrls.push({ mode: "unshared", url: stuStd.url }, { mode: "shared", url: stuIso.url });
  }
  if (cfg.selfCheck) {
    const out = {};
    if (srvIso && srvStd) {
      const r1 = await fetch(srvIso.url), r2 = await fetch(srvStd.url), rw = await fetch(`http://127.0.0.1:${srvIso.port}/web/adsp_processor.mjs`);
      out.bundle = {
        isoCoop: r1.headers.get("cross-origin-opener-policy") || "", isoCoep: r1.headers.get("cross-origin-embedder-policy") || "",
        stdCoop: r2.headers.get("cross-origin-opener-policy") || "", webOk: rw.ok, htmlIso: await r1.text(),
        contract: await runHeadlessContract(spec),
      };
    }
    if (stuStd && stuIso) {
      const rH = await fetch(stuStd.url), rI = await fetch(stuIso.url), rM = await fetch(`http://127.0.0.1:${stuStd.port}/studio_manifest.json`);
      const html = await rH.text(), man = await rM.json(), keys = Object.keys(man.modules || {}), wkeys = Object.keys(man.worker_modules || {});
      const isWasm = (b) => b[0] === 0 && b[1] === 97 && b[2] === 115 && b[3] === 109;
      let modsOk = true, workersOk = true;
      for (const k of keys) {
        const e = man.modules[k], [rm, ru, rs] = await Promise.all([fetch(`http://127.0.0.1:${stuStd.port}/${e.manifest}`), fetch(`http://127.0.0.1:${stuStd.port}/${e.unshared}`), fetch(`http://127.0.0.1:${stuStd.port}/${e.shared}`)]);
        if (!rm.ok || !ru.ok || !rs.ok || !isWasm(new Uint8Array(await ru.arrayBuffer())) || !isWasm(new Uint8Array(await rs.arrayBuffer()))) modsOk = false;
      }
      for (const wk of wkeys) {
        const rw = await fetch(`http://127.0.0.1:${stuStd.port}/${wk}`);
        if (!rw.ok || !isWasm(new Uint8Array(await rw.arrayBuffer()))) workersOk = false;
      }
      out.studio = { htmlOk: rH.ok, html, isoCoop: rI.headers.get("cross-origin-opener-policy") || "", isoCoep: rI.headers.get("cross-origin-embedder-policy") || "", manOk: rM.ok, modCount: keys.length, modsOk, workerCount: wkeys.length, workersOk };
    }
    process.stdout.write(JSON.stringify(out) + "\n");
  } else {
    let results = null;
    if (cfg.browser === "auto" || cfg.browser === "chromium" || cfg.browser === "firefox" || cfg.browser === "webkit") {
      const eng = cfg.browser === "auto" ? "chromium" : cfg.browser;
      results = await runPlaywright(urls, studioUrls, eng);
    }
    if (!results && cfg.chromeBin) results = await runChromeCdp(cfg.chromeBin, urls, studioUrls);
    process.stdout.write(JSON.stringify({ ran: Boolean(results), results: results || [] }) + "\n");
  }
} finally { for (const s of servers) s.close(); }
