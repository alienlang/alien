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
import { makePortPair } from "./web_worklet_shim.mjs";
if (!globalThis.crypto || !globalThis.crypto.subtle) globalThis.crypto = webcrypto;
const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const WEB_DIR = path.join(REPO_ROOT, "ext/audio_rt/web");
const MIME = { ".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8", ".mjs": "text/javascript; charset=utf-8", ".js": "text/javascript; charset=utf-8", ".json": "application/json; charset=utf-8", ".wasm": "application/wasm" };
const cfg = JSON.parse(fs.readFileSync(process.argv[2], "utf8"));
const isoHdrs = (iso, ct) => ({ "Cache-Control": "no-store", ...(ct ? { "Content-Type": ct } : {}), ...(iso ? { "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp", "Cross-Origin-Resource-Policy": "same-origin" } : {}) });
const isWasmMagic = (b) => b.length >= 4 && b[0] === 0 && b[1] === 97 && b[2] === 115 && b[3] === 109;
const listen = (fn) => new Promise((res, rej) => { const s = http.createServer(fn); s.on("error", rej); s.listen(0, "127.0.0.1", () => res({ server: s, port: s.address().port })); });

function startBundleServer(spec, iso) {
  const html = fs.readFileSync(cfg.certHtmlPath, "utf8").replace("__ADSP_MODE__", JSON.stringify(iso ? "shared" : "unshared")), routes = new Map();
  for (const [k, e] of Object.entries(spec)) { routes.set(`/bundles/${k}.manifest.json`, e.manifest); routes.set(`/bundles/${k}.shared.wasm`, e.shared); routes.set(`/bundles/${k}.unshared.wasm`, e.unshared); }
  return listen((req, res) => {
    const u = (req.url || "/").split("?")[0];
    if (u === "/" || u === "/cert.html") { res.writeHead(200, isoHdrs(iso, MIME[".html"])); return res.end(html); }
    const fp = u.startsWith("/web/") ? path.join(WEB_DIR, path.basename(u)) : routes.get(u) || null;
    if (!fp || !fs.existsSync(fp)) { res.writeHead(404); return res.end("not found"); }
    res.writeHead(200, isoHdrs(iso, MIME[path.extname(fp)] || "application/octet-stream")); res.end(fs.readFileSync(fp));
  }).then((s) => ({ ...s, url: `http://127.0.0.1:${s.port}/cert.html` }));
}
function startStudioServer(studioDir, iso) {
  const root = fs.realpathSync(studioDir);
  return listen((req, res) => {
    const u = (req.url || "/").split("?")[0], rel = u === "/" ? "index.html" : u.replace(/^\/+/, "");
    if (!rel || rel.includes("..") || rel.includes("/") || rel.includes("\\")) { res.writeHead(400); return res.end("bad"); }
    const fp = path.join(root, rel); let st; try { st = fs.lstatSync(fp); } catch { res.writeHead(404); return res.end("not found"); }
    if (!st.isFile() || st.isSymbolicLink()) { res.writeHead(403); return res.end("forbidden"); }
    res.writeHead(200, isoHdrs(iso, MIME[path.extname(rel)] || "application/octet-stream")); res.end(fs.readFileSync(fp));
  }).then((s) => ({ ...s, url: `http://127.0.0.1:${s.port}/index.html` }));
}

async function runHeadlessContract(spec) {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "adsp-studio-check-"));
  try {
    for (const f of ["adsp_main.mjs", "adsp_processor.mjs", "adsp_ring.mjs"]) fs.copyFileSync(path.join(WEB_DIR, f), path.join(tmpDir, f));
    fs.copyFileSync(path.join(REPO_ROOT, "examples/audio_rt/studio/web/studio_app.mjs"), path.join(tmpDir, "studio_app.mjs"));
    if (cfg.studioCoreWasmPath) fs.copyFileSync(cfg.studioCoreWasmPath, path.join(tmpDir, "studio_core.wasm"));
    const studio = await import(pathToFileURL(path.join(tmpDir, "studio_app.mjs")).href);
    let nextPort = null;
    const ProcCls = createAdspProcessorClass(class { constructor() { this.port = nextPort; } }, () => 48000, () => 0);
    const fakeCtx = { renderQuantumSize: 128, createGain: () => ({ connect() {}, disconnect() {} }) };
    const pump = () => new Promise((r) => setTimeout(r, 0));
    const xn = Float32Array.from(cfg.eqNoise), n = xn.length, variants = {};
    const loadB = (k) => [JSON.parse(fs.readFileSync(spec[k].manifest, "utf8")), new Uint8Array(fs.readFileSync(spec[k].shared)), new Uint8Array(fs.readFileSync(spec[k].unshared))];
    for (const fv of ["shared", "unshared"]) {
      let badProcName = false;
      const makeNode = (_c, name, opts) => {
        if (name !== "adsp-audio-worklet") badProcName = true;
        const [mp, pp] = makePortPair(); nextPort = pp;
        const proc = new ProcCls({ processorOptions: opts.processorOptions }); nextPort = null;
        return { port: mp, proc, connect() {}, disconnect() {}, addEventListener() {} };
      };
      const mkW = (k, ex = {}) => { const [m, s, u] = loadB(k); return createAdspWorklet(fakeCtx, m, { wasmShared: s, wasmUnshared: u }, { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode: makeNode, ...ex }); };
      const [, gmS, gmU] = loadB("gain_mix"), picked = detectVariant(gmS, gmU, { crossOriginIsolated: fv === "shared", forceVariant: fv });
      const gmH = await mkW("gain_mix", { setupParams: [{ id: 0, value: 0.5 }, { id: 1, value: 0.25 }] });
      const gmHasIn = Boolean(gmH.inputGains?.[0]), out0 = [new Float32Array(128), new Float32Array(128)];
      gmH.node.proc.process([[new Float32Array(128).fill(0.5), new Float32Array(128).fill(0.5)]], [out0]);
      const gmOut = [out0[0][0], out0[1][0]]; await gmH.retire();
      const bqH = await mkW("biquad8");
      const brc = studio.sendBankUpdate(bqH, 0, studio.buildEqBank(48000, new Float32Array([3, 2, 1, 0, -1, 1, 2, 3])));
      bqH.node.proc.process([[new Float32Array(128).fill(0.1), new Float32Array(128).fill(0.1)]], [[new Float32Array(128), new Float32Array(128)]]);
      await bqH.retire();
      const runEq = async (h, x) => { const y = new Float32Array(x.length); for (let o = 0; o < x.length; o += 128) { const xi = x.subarray(o, o + 128), out = [new Float32Array(128), new Float32Array(128)]; h.node.proc.process([[xi, xi]], [out]); y.set(out[0], o); await pump(); } return y; };
      const eqH = await mkW("biquad8", studio.studioBundleOptions("biquad8", loadB("biquad8")[0], 48000, "hall", new Float32Array(8)));
      const yFlat = Array.from(await runEq(eqH, xn));
      const eqBank = Array.from(studio.buildEqBank(48000, new Float32Array([6, -6, 3, -3, 6, -6, 3, -3])));
      const eqAdm = Array.from({ length: 8 }, (_, s) => Boolean(studio.biquadSectionAdmissible(eqBank.slice(s * 5, s * 5 + 5))));
      const eqRc = studio.sendBankUpdate(eqH, 0, Float32Array.from(eqBank));
      await runEq(eqH, new Float32Array(2048));
      const yEq = Array.from(await runEq(eqH, xn)); await eqH.retire();
      const synH = await mkW("synth64");
      const prc = studio.sendParamEvents(synH, [{ target: 0, value: 261.63 / 48000, offset: 0 }, { target: 64, value: 0.8, offset: 0 }]);
      synH.node.proc.process([], [[new Float32Array(128), new Float32Array(128)]]); await synH.retire();
      const synB = await mkW("synth64", studio.studioBundleOptions("synth64", loadB("synth64")[0], 48000));
      const peakOf = async (h, q) => { let pk = 0; for (let k = 0; k < q; k++) { const o = [new Float32Array(128), new Float32Array(128)]; h.node.proc.process([], [o]); for (let i = 0; i < 128; i++) pk = Math.max(pk, Math.abs(o[0][i]), Math.abs(o[1][i])); await pump(); } return pk; };
      const pkBoot = await peakOf(synB, 32);
      studio.sendParamEvents(synB, [{ target: 5, value: 440 / 48000, offset: 0 }, { target: 69, value: 0.8, offset: 0 }]);
      const pkNote = await peakOf(synB, 32); await synB.retire();
      const [m64, s64, u64] = loadB("gain_mix_64");
      if (!m64 || m64.max_frames !== 64 || !isWasmMagic(s64) || !isWasmMagic(u64)) throw new Error("invalid gain_mix_64 fixture");
      let rej64 = false, rej64Msg = "";
      try { await createAdspWorklet(fakeCtx, m64, { wasmShared: s64, wasmUnshared: u64 }, { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode: makeNode }); }
      catch (e) { rej64 = true; rej64Msg = String(e?.message || e); }
      variants[fv] = { badProcName, picked: picked?.variant || "", gmHasIn, gmOut, brc, yFlat, eqBank, eqAdm, eqRc, yEq, prc, pkBoot, pkNote, rej64, rej64Msg };
    }
    const fakeTbl = Array.from({ length: 4 }, (_, id) => ({ id, length: 1056 }));
    const convTbls = studio.buildConvolverSetupTables("hall", fakeTbl), cvOpt = studio.studioBundleOptions("convolver_1s", { tables: fakeTbl }, 48000, "hall");
    const convOk = convTbls.length === 4 && convTbls.every((t, i) => t.id === i && t.values.length === 1056 && Number.isFinite(t.values[0]));
    const convMatch = Array.isArray(cvOpt.setupTables) && cvOpt.setupTables.length === 4 && cvOpt.setupTables.every((t, i) => t.id === convTbls[i].id && t.values.length === convTbls[i].values.length && t.values.every((v, k) => v === convTbls[i].values[k]));
    return { variants, convOk, convMatch };
  } finally { fs.rmSync(tmpDir, { recursive: true, force: true }); }
}

async function runPlaywright(urls, studioUrls, eng) {
  let pw = null; try { pw = await import("playwright"); } catch { return null; }
  const browser = await (pw[eng] || pw.chromium).launch({ headless: true, args: eng === "chromium" ? ["--autoplay-policy=no-user-gesture-required"] : [] });
  const results = [];
  try {
    for (const u of urls) {
      const p = await browser.newPage(), errs = []; p.on("pageerror", (e) => errs.push(String(e)));
      await p.goto(u, { waitUntil: "domcontentloaded" });
      await p.waitForFunction(() => Boolean(globalThis.__ADSP_CERT_RESULT__), null, { timeout: 60000 });
      const res = await p.evaluate(() => globalThis.__ADSP_CERT_RESULT__);
      if (errs.length) res.errors.push(...errs); results.push({ engine: eng, ...res }); await p.close();
    }
    for (const st of studioUrls) {
      const p = await browser.newPage({ viewport: { width: 390, height: 844 } }), errs = []; p.on("pageerror", (e) => errs.push(String(e)));
      await p.goto(st.url, { waitUntil: "networkidle" });
      const ov = await p.evaluate(() => document.documentElement.scrollWidth - window.innerWidth), expTr = st.mode === "shared" ? "SharedArrayBuffer" : "MessagePort";
      await p.click("#btn-start"); await p.waitForFunction(() => document.getElementById("m-rtf")?.textContent?.trim() === "19 / 19", null, { timeout: 60000 });
      const trText = (await p.textContent("#m-transport")) || "";
      await p.click('.ir-btn[data-ir="plate"]'); await p.waitForFunction(() => (document.getElementById("status-pill")?.textContent || "").includes("1s Convolver IR active: plate") && Boolean(document.querySelector('.ir-btn[data-ir="plate"].active')), null, { timeout: 30000 });
      await p.click("#btn-voice-run");
      const statusText = (await p.textContent("#status-pill")) || "", trOk = trText.includes(expTr), stErr = /error:/i.test(statusText);
      const ok = errs.length === 0 && ov <= 0 && trOk && !stErr;
      results.push({ engine: eng, mode: `studio-${st.mode}`, ok, checks: [`studio 19/19 (${st.mode}, ${trText})`, `390px overflow=${ov}px`, `status=${statusText}`], rtf: {}, errors: ok ? [] : [...errs, ...(ov > 0 ? [`overflow: ${ov}px`] : []), ...(trOk ? [] : [`transport mismatch: ${trText}`]), ...(stErr ? [`status error: ${statusText}`] : [])] });
      await p.close();
    }
  } finally { await browser.close(); }
  return results;
}

async function runChromeCdp(chromeBin, urls, studioUrls) {
  const proc = spawn(chromeBin, ["--headless=new", "--no-sandbox", "--disable-gpu", "--remote-debugging-port=0", "--autoplay-policy=no-user-gesture-required", "about:blank"], { stdio: ["ignore", "pipe", "pipe"] });
  const wsBase = await new Promise((res, rej) => {
    const t = setTimeout(() => rej(new Error("Chrome WS timeout")), 15000);
    proc.stderr.on("data", (c) => { const m = String(c).match(/DevTools listening on (ws:\/\/[^\s]+)/); if (m) { clearTimeout(t); res(m[1]); } });
    proc.on("exit", (c) => { clearTimeout(t); rej(new Error("Chrome exit " + c)); });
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
      for (const t0 = Date.now(); Date.now() - t0 < 60000; await new Promise((r) => setTimeout(r, 150))) {
        const ev = await send("Runtime.evaluate", { expression: expr, returnByValue: true });
        if (ev?.result?.value) { ws.close(); return JSON.parse(ev.result.value); }
      }
      ws.close(); return null;
    };
    for (const u of urls) { const c = await openEval(u, "globalThis.__ADSP_CERT_RESULT__ ? JSON.stringify(globalThis.__ADSP_CERT_RESULT__) : ''"); if (!c) throw new Error("CDP cert timeout " + u); results.push({ engine: "chromium-cdp", ...c }); }
    for (const st of studioUrls) { const expTr = st.mode === "shared" ? "SharedArrayBuffer" : "MessagePort"; const c = await openEval(st.url, `(()=>{const b=document.getElementById('btn-start');if(b&&!b.disabled&&!window.__cs){window.__cs=1;b.click();}const r=document.getElementById('m-rtf'),st=document.getElementById('status-pill')?.textContent||'',tr=document.getElementById('m-transport')?.textContent||'';if(r&&r.textContent.trim()==='19 / 19'&&!window.__ir){window.__ir=1;document.querySelector('.ir-btn[data-ir="plate"]')?.click();}if(window.__ir&&st.includes('1s Convolver IR active: plate')&&document.querySelector('.ir-btn[data-ir="plate"].active')){const ok=tr.includes(${JSON.stringify(expTr)})&&!/error:/i.test(st);return JSON.stringify({ok,mode:'studio-${st.mode}',checks:['studio 19/19 (${st.mode}, '+tr+')',st],rtf:{},errors:ok?[]:['mismatch: '+tr+' / '+st]});}return ''})()`); if (!c) throw new Error("CDP studio timeout " + st.url); results.push({ engine: "chromium-cdp", ...c }); }
  } finally { proc.kill("SIGTERM"); }
  return results;
}

const servers = [], urls = [], studioUrls = [];
let spec = null, srvIso = null, srvStd = null, stuIso = null, stuStd = null;
try {
  if (cfg.specPath) { spec = JSON.parse(fs.readFileSync(cfg.specPath, "utf8")); [srvIso, srvStd] = await Promise.all([startBundleServer(spec, true), startBundleServer(spec, false)]); servers.push(srvIso.server, srvStd.server); urls.push(srvIso.url, srvStd.url); }
  if (cfg.studioDir) { [stuIso, stuStd] = await Promise.all([startStudioServer(cfg.studioDir, true), startStudioServer(cfg.studioDir, false)]); servers.push(stuIso.server, stuStd.server); studioUrls.push({ mode: "unshared", url: stuStd.url }, { mode: "shared", url: stuIso.url }); }
  if (cfg.selfCheck) {
    const out = {};
    if (srvIso && srvStd) {
      const [r1, r2, rw] = await Promise.all([fetch(srvIso.url), fetch(srvStd.url), fetch(`http://127.0.0.1:${srvIso.port}/web/adsp_processor.mjs`)]);
      out.bundle = { isoCoop: r1.headers.get("cross-origin-opener-policy") || "", isoCoep: r1.headers.get("cross-origin-embedder-policy") || "", stdCoop: r2.headers.get("cross-origin-opener-policy") || "", webOk: rw.ok, htmlIso: await r1.text(), contract: await runHeadlessContract(spec) };
    }
    if (stuStd && stuIso) {
      const shaHex = async (u8) => Array.from(new Uint8Array(await webcrypto.subtle.digest("SHA-256", u8)), (x) => x.toString(16).padStart(2, "0")).join("");
      const [rH, rI, rM] = await Promise.all([fetch(stuStd.url), fetch(stuIso.url), fetch(`http://127.0.0.1:${stuStd.port}/studio_manifest.json`)]);
      const checks = await Promise.all((cfg.studioFetchList || []).map(async (f) => { const r = await fetch(`http://127.0.0.1:${stuStd.port}/${f}`), b = new Uint8Array(await r.arrayBuffer()); return [r.ok, isWasmMagic(b), await shaHex(b)]; }));
      out.studio = { htmlOk: rH.ok, html: await rH.text(), manifestOk: rM.ok, manifestText: await rM.text(), isoCoop: rI.headers.get("cross-origin-opener-policy") || "", isoCoep: rI.headers.get("cross-origin-embedder-policy") || "", checks };
    }
    process.stdout.write(JSON.stringify(out) + "\n");
  } else {
    let results = ["auto", "chromium", "firefox", "webkit"].includes(cfg.browser) ? await runPlaywright(urls, studioUrls, cfg.browser === "auto" ? "chromium" : cfg.browser) : null;
    if (!results && cfg.chromeBin) results = await runChromeCdp(cfg.chromeBin, urls, studioUrls);
    process.stdout.write(JSON.stringify({ ran: Boolean(results), results: results || [] }) + "\n");
  }
} finally { for (const s of servers) s.close(); }
