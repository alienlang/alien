// tests/audio_rt/web_worklet_browser_shim.mjs -- Thin Node HTTP/Playwright/CDP/Worklet host shim for tests/audio_rt/web_worklet_browser.aln.
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import os from "node:os";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { fileURLToPath, pathToFileURL } from "node:url";
import { detectVariant, sha256Hex } from "../../ext/audio_rt/web/adsp_main.mjs";
import { FakeCtx, loadBundle, makeWorklet, readJson, stereo } from "./web_worklet_shim.mjs";
const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const WEB_DIR = path.join(REPO_ROOT, "ext/audio_rt/web");
const MIME = { ".html": "text/html; charset=utf-8", ".css": "text/css; charset=utf-8", ".mjs": "text/javascript; charset=utf-8", ".json": "application/json; charset=utf-8", ".wasm": "application/wasm" };
const cfg = readJson(process.argv[2]);
const isoHdrs = (iso, ct) => ({ "Cache-Control": "no-store", ...(ct ? { "Content-Type": ct } : {}), ...(iso ? { "Cross-Origin-Opener-Policy": "same-origin", "Cross-Origin-Embedder-Policy": "require-corp", "Cross-Origin-Resource-Policy": "same-origin" } : {}) });
async function listen(page, handle) {
  const server = http.createServer(handle).listen(0, "127.0.0.1");
  await once(server, "listening");
  return { server, url: `http://127.0.0.1:${server.address().port}/${page}` };
}

function startBundleServer(spec, iso) {
  const html = fs.readFileSync(cfg.certHtmlPath, "utf8").replace("__ADSP_MODE__", JSON.stringify(iso ? "shared" : "unshared")), routes = new Map();
  for (const [k, e] of Object.entries(spec)) { routes.set(`/bundles/${k}.manifest.json`, e.manifest); routes.set(`/bundles/${k}.shared.wasm`, e.shared); routes.set(`/bundles/${k}.unshared.wasm`, e.unshared); }
  return listen("cert.html", (req, res) => {
    const u = (req.url || "/").split("?")[0];
    if (u === "/" || u === "/cert.html") { res.writeHead(200, isoHdrs(iso, MIME[".html"])); return res.end(html); }
    const fp = u.startsWith("/web/") ? path.join(WEB_DIR, path.basename(u)) : routes.get(u) || null;
    if (!fp || !fs.existsSync(fp)) { res.writeHead(404); return res.end("not found"); }
    res.writeHead(200, isoHdrs(iso, MIME[path.extname(fp)] || "application/octet-stream")); res.end(fs.readFileSync(fp));
  });
}
function startStudioServer(studioDir, iso) {
  const root = fs.realpathSync(studioDir);
  return listen("index.html", (req, res) => {
    const u = (req.url || "/").split("?")[0], rel = u === "/" ? "index.html" : u.replace(/^\/+/, "");
    if (!rel || rel.includes("..") || rel.includes("/") || rel.includes("\\")) { res.writeHead(400); return res.end("bad"); }
    const fp = path.join(root, rel); let st; try { st = fs.lstatSync(fp); } catch { res.writeHead(404); return res.end("not found"); }
    if (!st.isFile()) { res.writeHead(403); return res.end("forbidden"); }
    res.writeHead(200, isoHdrs(iso, MIME[path.extname(rel)])); setTimeout(() => res.end(fs.readFileSync(fp)), rel === "studio_app.mjs" ? 500 : 0); // Early clicks are lost.
  });
}

async function runHeadlessContract(spec) {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "adsp-studio-check-"));
  try {
    for (const f of ["adsp_main.mjs", "adsp_processor.mjs", "adsp_ring.mjs"]) fs.copyFileSync(path.join(WEB_DIR, f), path.join(tmpDir, f));
    fs.copyFileSync(path.join(REPO_ROOT, "examples/audio_rt/studio/web/studio_app.mjs"), path.join(tmpDir, "studio_app.mjs"));
    if (cfg.studioCoreWasmPath) fs.copyFileSync(cfg.studioCoreWasmPath, path.join(tmpDir, "studio_core.wasm"));
    const studio = await import(pathToFileURL(path.join(tmpDir, "studio_app.mjs")).href);
    const pump = () => new Promise((r) => setTimeout(r, 0));
    const xn = Float32Array.from(cfg.eqNoise), variants = {}, ctx = new FakeCtx();
    const [gain, gain64, biquad, synth] = ["gain_mix", "gain_mix_64", "biquad8", "synth64"].map((key) => loadBundle(spec[key]));
    for (const fv of ["shared", "unshared"]) {
      const procNames = [];
      const options = { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode(c, name, opts) {
        procNames.push(name);
        return c.createWorkletNode(name, opts);
      } };
      const mkW = (bundle, extra) => makeWorklet(ctx, bundle, { ...options, ...extra });
      const picked = detectVariant(gain.wasmShared, gain.wasmUnshared, options);
      const gmH = await mkW(gain, { setupParams: [{ id: 0, value: 0.5 }, { id: 1, value: 0.25 }] });
      const gmHasIn = Boolean(gmH.inputGains?.[0]), out0 = stereo();
      gmH.node.processor.process([stereo(0.5)], [out0]);
      const gmOut = [out0[0][0], out0[1][0]]; await gmH.retire();
      const bqH = await mkW(biquad);
      const brc = studio.sendBankUpdate(bqH, 0, studio.buildEqBank(48000, new Float32Array([3, 2, 1, 0, -1, 1, 2, 3])));
      bqH.node.processor.process([stereo(0.1)], [stereo()]);
      await bqH.retire();
      const runEq = async (h, x) => { const y = new Float32Array(x.length); for (let o = 0; o < x.length; o += 128) { const xi = x.subarray(o, o + 128), out = stereo(); h.node.processor.process([[xi, xi]], [out]); y.set(out[0], o); await pump(); } return y; };
      const eqH = await mkW(biquad, studio.studioBundleOptions("biquad8", biquad.manifest, 48000, "hall", new Float32Array(8)));
      const yFlat = Array.from(await runEq(eqH, xn));
      const eqBank = Array.from(studio.buildEqBank(48000, new Float32Array([6, -6, 3, -3, 6, -6, 3, -3])));
      const eqAdm = Array.from({ length: 8 }, (_, s) => Boolean(studio.biquadSectionAdmissible(eqBank.slice(s * 5, s * 5 + 5))));
      const eqRc = studio.sendBankUpdate(eqH, 0, Float32Array.from(eqBank));
      await runEq(eqH, new Float32Array(2048));
      const yEq = Array.from(await runEq(eqH, xn)); await eqH.retire();
      const synH = await mkW(synth);
      const prc = studio.sendParamEvents(synH, [{ target: 0, value: 261.63 / 48000, offset: 0 }, { target: 64, value: 0.8, offset: 0 }]);
      synH.node.processor.process([], [stereo()]); await synH.retire();
      const synB = await mkW(synth, studio.studioBundleOptions("synth64", synth.manifest, 48000));
      const peakOf = async (h, q) => { let pk = 0; for (let k = 0; k < q; k++) { const o = stereo(); h.node.processor.process([], [o]); for (let i = 0; i < 128; i++) pk = Math.max(pk, Math.abs(o[0][i]), Math.abs(o[1][i])); await pump(); } return pk; };
      const pkBoot = await peakOf(synB, 32);
      studio.sendParamEvents(synB, [{ target: 5, value: 440 / 48000, offset: 0 }, { target: 69, value: 0.8, offset: 0 }]);
      const pkNote = await peakOf(synB, 32); await synB.retire();
      const { manifest: m64, wasmShared: s64, wasmUnshared: u64 } = gain64;
      let rej64 = false, rej64Msg = "";
      try { await mkW(gain64); }
      catch (e) { rej64 = true; rej64Msg = String(e?.message || e); }
      variants[fv] = { procNames, picked: picked?.variant || "", gmHasIn, gmOut, brc, yFlat, eqBank, eqAdm, eqRc, yEq, prc, pkBoot, pkNote, rej64, rej64Msg, fix64: [m64?.max_frames ?? null, Array.from(s64.slice(0, 4)), Array.from(u64.slice(0, 4))] };
    }
    const fakeTbl = Array.from({ length: 4 }, (_, id) => ({ id, length: 1056 }));
    const convTbls = studio.buildConvolverSetupTables("hall", fakeTbl), cvOpt = studio.studioBundleOptions("convolver_1s", { tables: fakeTbl }, 48000, "hall");
    const tbls = (xs) => Array.isArray(xs) ? xs.map((t) => [t.id, Array.from(t.values)]) : null;
    return { variants, conv: tbls(convTbls), cvSetup: tbls(cvOpt.setupTables) };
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
      results.push({ engine: eng, ...res, pageErrors: errs }); await p.close();
    }
    for (const st of studioUrls) {
      const p = await browser.newPage({ viewport: { width: 390, height: 844 } }), errs = []; p.on("pageerror", (e) => errs.push(String(e)));
      await p.goto(st.url, { waitUntil: "networkidle" });
      const ov = await p.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
      await p.click("#btn-start"); await p.waitForFunction(() => document.getElementById("m-rtf")?.textContent?.trim() === "19 / 19", null, { timeout: 60000 });
      const trText = (await p.textContent("#m-transport")) || "", rtfText = ((await p.textContent("#m-rtf")) || "").trim();
      await p.click('.ir-btn[data-ir="plate"]'); await p.waitForFunction(() => (document.getElementById("status-pill")?.textContent || "").includes("1s Convolver IR active: plate") && Boolean(document.querySelector('.ir-btn[data-ir="plate"].active')), null, { timeout: 30000 });
      await p.click("#btn-voice-run");
      const statusText = (await p.textContent("#status-pill")) || "";
      results.push({ engine: eng, mode: `studio-${st.mode}`, studio: [errs, ov, rtfText, trText, statusText] });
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
    for (const st of studioUrls) { const c = await openEval(st.url, `(()=>{const byId=id=>document.getElementById(id);if(document.readyState==='complete'&&!window.__cs){const b=byId('btn-start');b?.click();window.__cs=!!b;}const r=byId('m-rtf'),st=byId('status-pill')?.textContent||'',tr=byId('m-transport')?.textContent||'';if(r&&r.textContent.trim()==='19 / 19'&&!window.__ir){window.__ir=1;document.querySelector('.ir-btn[data-ir="plate"]')?.click();}if(window.__ir&&st.includes('1s Convolver IR active: plate')&&document.querySelector('.ir-btn[data-ir="plate"].active')){return JSON.stringify({mode:'studio-${st.mode}',studio:[null,null,r?r.textContent.trim():'',tr,st]});}return ''})()`); if (!c) throw new Error("CDP studio timeout " + st.url); results.push({ engine: "chromium-cdp", ...c }); }
  } finally { proc.kill("SIGTERM"); }
  return results;
}

const servers = [], urls = [], studioUrls = [];
let spec = null, srvIso = null, srvStd = null, stuIso = null, stuStd = null;
try {
  if (cfg.specPath) { spec = readJson(cfg.specPath); [srvIso, srvStd] = await Promise.all([startBundleServer(spec, true), startBundleServer(spec, false)]); servers.push(srvIso.server, srvStd.server); urls.push(srvIso.url, srvStd.url); }
  if (cfg.studioDir) { [stuIso, stuStd] = await Promise.all([startStudioServer(cfg.studioDir, true), startStudioServer(cfg.studioDir, false)]); servers.push(stuIso.server, stuStd.server); studioUrls.push({ mode: "unshared", url: stuStd.url }, { mode: "shared", url: stuIso.url }); }
  if (cfg.selfCheck) {
    const out = {};
    if (srvIso && srvStd) {
      const [r1, r2, rw] = await Promise.all([fetch(srvIso.url), fetch(srvStd.url), fetch(new URL("/web/adsp_processor.mjs", srvIso.url))]);
      out.bundle = { isoCoop: r1.headers.get("cross-origin-opener-policy") || "", isoCoep: r1.headers.get("cross-origin-embedder-policy") || "", stdCoop: r2.headers.get("cross-origin-opener-policy") || "", webOk: rw.ok, htmlIso: await r1.text(), contract: await runHeadlessContract(spec) };
    }
    if (stuStd && stuIso) {
      const [rH, rI, rM] = await Promise.all([fetch(stuStd.url), fetch(stuIso.url), fetch(new URL("/studio_manifest.json", stuStd.url))]);
      const checks = await Promise.all((cfg.studioFetchList || []).map(async (f) => { const r = await fetch(new URL(`./${f}`, stuStd.url)), b = new Uint8Array(await r.arrayBuffer()); return [r.ok, Array.from(b.slice(0, 4)), await sha256Hex(b)]; }));
      out.studio = { htmlOk: rH.ok, html: await rH.text(), manifestOk: rM.ok, manifestText: await rM.text(), isoCoop: rI.headers.get("cross-origin-opener-policy") || "", isoCoep: rI.headers.get("cross-origin-embedder-policy") || "", checks };
    }
    process.stdout.write(JSON.stringify(out) + "\n");
  } else {
    let results = ["auto", "chromium", "firefox", "webkit"].includes(cfg.browser) ? await runPlaywright(urls, studioUrls, cfg.browser === "auto" ? "chromium" : cfg.browser) : null;
    if (!results && cfg.chromeBin) results = await runChromeCdp(cfg.chromeBin, urls, studioUrls);
    process.stdout.write(JSON.stringify({ ran: Boolean(results), results: results || [] }) + "\n");
  }
} finally { for (const s of servers) s.close(); }
