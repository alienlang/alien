// Thin Node HTTP/Playwright/CDP/Worklet host shim for web_worklet_browser.aln.
import http from "node:http";
import fs from "node:fs";
import path from "node:path";
import { spawn } from "node:child_process";
import { once } from "node:events";
import { fileURLToPath, pathToFileURL } from "node:url";
import { detectVariant, sha256Hex } from "../../ext/audio_rt/web/adsp_main.mjs";
import { FakeCtx, loadBundle, makeWorklet, readJson, stereo } from "./web_worklet_shim.mjs";
const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../.."), pjoin = path.join;
const WEB_DIR = pjoin(REPO_ROOT, "ext/audio_rt/web");
const MIME = Object.fromEntries([[".html", "text/html"], [".css", "text/css"], [".mjs", "text/javascript"], [".json", "application/json"]].map(([k, v]) => [k, v + "; charset=utf-8"]).concat([[".wasm", "application/wasm"]]));
const cfg = readJson(process.argv[2]), sleep = (ms) => new Promise((r) => setTimeout(r, ms)), cp = (a, b) => fs.copyFileSync(a, b);
const COOP = "Cross-Origin-Opener-Policy", COEP = "Cross-Origin-Embedder-Policy";
const isoHdrs = (iso, ct) => ({ "Cache-Control": "no-store", ...(ct ? { "Content-Type": ct } : {}), ...(iso ? { [COOP]: "same-origin", [COEP]: "require-corp", "Cross-Origin-Resource-Policy": "same-origin" } : {}) });
const send = (res, c, h, b) => (res.writeHead(c, h), res.end(b));
async function listen(page, handle) {
  const server = http.createServer(handle).listen(0, "127.0.0.1");
  await once(server, "listening");
  return { server, url: `http://127.0.0.1:${server.address().port}/${page}` };
}

function startBundleServer(spec, iso) {
  const html = fs.readFileSync(cfg.certHtmlPath, "utf8").replace("__ADSP_MODE__", JSON.stringify(iso ? "shared" : "unshared")), routes = new Map();
  for (const [k, v] of Object.entries(spec)) for (const [ext, f] of [["manifest.json", v.manifest], ["shared.wasm", v.shared], ["unshared.wasm", v.unshared]]) routes.set(`/bundles/${k}.${ext}`, f);
  return listen("cert.html", (req, res) => {
    const u = (req.url || "/").split("?")[0];
    if (u === "/" || u === "/cert.html") return send(res, 200, isoHdrs(iso, MIME[".html"]), html);
    const fp = u.startsWith("/web/") ? pjoin(WEB_DIR, path.basename(u)) : routes.get(u);
    return (!fp || !fs.existsSync(fp)) ? send(res, 404, {}, "not found") : send(res, 200, isoHdrs(iso, MIME[path.extname(fp)] || "application/octet-stream"), fs.readFileSync(fp));
  });
}
function startStudioServer(studioDir, iso) {
  const root = fs.realpathSync(studioDir);
  return listen("index.html", (req, res) => {
    const u = (req.url || "/").split("?")[0], rel = u === "/" ? "index.html" : u.replace(/^\/+/, "");
    if (!rel || rel.includes("..") || rel.includes("/") || rel.includes("\\")) return send(res, 400, {}, "bad");
    const fp = pjoin(root, rel); let st; try { st = fs.lstatSync(fp); } catch { return send(res, 404, {}, "not found"); }
    if (!st.isFile()) return send(res, 403, {}, "forbidden");
    res.writeHead(200, isoHdrs(iso, MIME[path.extname(rel)])); setTimeout(() => res.end(fs.readFileSync(fp)), rel === "studio_app.mjs" ? 500 : 0);
  });
}

async function runHeadlessContract(spec) {
  const tmpDir = cfg.studioCheckDir; fs.mkdirSync(tmpDir, { recursive: true });
  for (const f of ["adsp_main.mjs", "adsp_processor.mjs", "adsp_ring.mjs"]) cp(pjoin(WEB_DIR, f), pjoin(tmpDir, f));
  cp(pjoin(REPO_ROOT, "examples/audio_rt/studio/web/studio_app.mjs"), pjoin(tmpDir, "studio_app.mjs"));
  if (cfg.studioCoreWasmPath) cp(cfg.studioCoreWasmPath, pjoin(tmpDir, "studio_core.wasm"));
  const studio = await import(pathToFileURL(pjoin(tmpDir, "studio_app.mjs")).href), pump = () => sleep(0);
  const xn = Float32Array.from(cfg.eqNoise), variants = {}, ctx = new FakeCtx(), f32 = (x) => new Float32Array(x);
  const [gain, gain64, biquad, synth] = ["gain_mix", "gain_mix_64", "biquad8", "synth64"].map((k) => loadBundle(spec[k]));
  for (const fv of ["shared", "unshared"]) {
    const procNames = [], options = { crossOriginIsolated: fv === "shared", forceVariant: fv, createWorkletNode(c, n, o) { procNames.push(n); return c.createWorkletNode(n, o); } };
    const mkW = (b, ex) => makeWorklet(ctx, b, { ...options, ...ex }), picked = detectVariant(gain.wasmShared, gain.wasmUnshared, options);
    const gmH = await mkW(gain, { setupParams: [{ id: 0, value: 0.5 }, { id: 1, value: 0.25 }] }), gmHasIn = !!gmH.inputGains?.[0], out0 = stereo();
    gmH.node.processor.process([stereo(0.5)], [out0]);
    const gmOut = [out0[0][0], out0[1][0]]; await gmH.retire();
    const bqH = await mkW(biquad), brc = studio.sendBankUpdate(bqH, 0, studio.buildEqBank(48000, f32([3, 2, 1, 0, -1, 1, 2, 3])));
    bqH.node.processor.process([stereo(0.1)], [stereo()]); await bqH.retire();
    const runEq = async (h, x) => { const y = f32(x.length); for (let o = 0; o < x.length; o += 128) { const xi = x.subarray(o, o + 128), out = stereo(); h.node.processor.process([[xi, xi]], [out]); y.set(out[0], o); await pump(); } return y; };
    const eqH = await mkW(biquad, studio.studioBundleOptions("biquad8", biquad.manifest, 48000, "hall", f32(8)));
    const yFlat = [...await runEq(eqH, xn)], eqBank = [...studio.buildEqBank(48000, f32([6, -6, 3, -3, 6, -6, 3, -3]))];
    const eqAdm = Array.from({ length: 8 }, (_, s) => !!studio.biquadSectionAdmissible(eqBank.slice(s * 5, s * 5 + 5)));
    const eqRc = studio.sendBankUpdate(eqH, 0, f32(eqBank));
    await runEq(eqH, f32(2048));
    const yEq = [...await runEq(eqH, xn)]; await eqH.retire();
    const synH = await mkW(synth), prc = studio.sendParamEvents(synH, [{ target: 0, value: 261.63 / 48000, offset: 0 }, { target: 64, value: 0.8, offset: 0 }]);
    synH.node.processor.process([], [stereo()]); await synH.retire();
    const synB = await mkW(synth, studio.studioBundleOptions("synth64", synth.manifest, 48000));
    const peakOf = async (h, q) => { let pk = 0; for (let k = 0; k < q; k++) { const o = stereo(); h.node.processor.process([], [o]); for (let i = 0; i < 128; i++) pk = Math.max(pk, Math.abs(o[0][i]), Math.abs(o[1][i])); await pump(); } return pk; };
    const pkBoot = await peakOf(synB, 32);
    studio.sendParamEvents(synB, [{ target: 5, value: 440 / 48000, offset: 0 }, { target: 69, value: 0.8, offset: 0 }]);
    const pkNote = await peakOf(synB, 32); await synB.retire();
    const { manifest: m64, wasmShared: s64, wasmUnshared: u64 } = gain64;
    let rej64 = false, rej64Msg = "";
    try { await mkW(gain64); } catch (e) { rej64 = true; rej64Msg = String(e?.message || e); }
    variants[fv] = { procNames, picked: picked?.variant || "", gmHasIn, gmOut, brc, yFlat, eqBank, eqAdm, eqRc, yEq, prc, pkBoot, pkNote, rej64, rej64Msg, fix64: [m64?.max_frames ?? null, [...s64.slice(0, 4)], [...u64.slice(0, 4)]] };
  }
    const fakeTbl = Array.from({ length: 4 }, (_, id) => ({ id, length: 1056 })), tbls = (xs) => Array.isArray(xs) ? xs.map((t) => [t.id, [...t.values]]) : null;
  return { variants, conv: tbls(studio.buildConvolverSetupTables("hall", fakeTbl)), cvSetup: tbls(studio.studioBundleOptions("convolver_1s", { tables: fakeTbl }, 48000, "hall").setupTables) };
}

async function runPlaywright(urls, studioUrls, eng) {
  let pw = null; try { pw = await import("playwright"); } catch { return null; }
  const browser = await (pw[eng] || pw.chromium).launch({ headless: true, args: eng === "chromium" ? ["--autoplay-policy=no-user-gesture-required"] : [] }), results = [];
  const openPage = async (u, opts, wu) => { const p = await browser.newPage(opts), errs = []; p.on("pageerror", (e) => errs.push(String(e))); await p.goto(u, { waitUntil: wu }); return [p, errs]; };
  const T60 = { timeout: 60000 };
  try {
    for (const u of urls) {
      const [p, errs] = await openPage(u, undefined, "domcontentloaded");
      await p.waitForFunction(() => !!globalThis.__ADSP_CERT_RESULT__, null, T60);
      results.push({ engine: eng, ...(await p.evaluate(() => globalThis.__ADSP_CERT_RESULT__)), pageErrors: errs }); await p.close();
    }
    for (const st of studioUrls) {
      const [p, errs] = await openPage(st.url, { viewport: { width: 390, height: 844 } }, "networkidle");
      const ov = await p.evaluate(() => document.documentElement.scrollWidth - window.innerWidth);
      await p.click("#btn-start"); await p.waitForFunction(() => document.getElementById("m-rtf")?.textContent?.trim() === "19 / 19", null, T60);
      const [tr, rtf] = [(await p.textContent("#m-transport")) || "", ((await p.textContent("#m-rtf")) || "").trim()];
      await p.click('.ir-btn[data-ir="plate"]'); await p.waitForFunction(() => (document.getElementById("status-pill")?.textContent || "").includes("1s Convolver IR active: plate") && !!document.querySelector('.ir-btn[data-ir="plate"].active'), null, { timeout: 30000 });
      await p.click("#btn-voice-run");
      results.push({ engine: eng, mode: `studio-${st.mode}`, studio: [errs, ov, rtf, tr, (await p.textContent("#status-pill")) || ""] }); await p.close();
    }
  } finally { await browser.close(); }
  return results;
}

async function runChromeCdp(chromeBin, urls, studioUrls) {
  const portFile = pjoin(cfg.chromeProfileDir, "DevToolsActivePort"), results = [];
  const proc = spawn(chromeBin, cfg.chromeArgs, { stdio: ["ignore", "ignore", "pipe"] });
  try {
    const dport = await new Promise((res, rej) => {
      let err = "", done = false;
      const tail = () => (err.trim() ? `: ${err.trim().slice(-400)}` : ""), fin = (fn, v) => { if (!done) { done = true; clearTimeout(t); clearInterval(iv); proc.stderr.removeListener("data", onErr); proc.stderr.resume(); fn(v); } };
      const onErr = (c) => { const s = err + String(c), m = s.match(/DevTools listening on ws:\/\/\S+:(\d+)\//); if (m) fin(res, m[1]); else err = s.slice(-4096); };
      const iv = setInterval(() => { try { const [p = "", wp = ""] = fs.readFileSync(portFile, "utf8").split(/\r?\n/); if (/^\d+$/.test(p.trim()) && wp.trim().startsWith("/")) fin(res, p.trim()); } catch {} }, 100);
      const t = setTimeout(() => fin(rej, new Error("Chrome WS timeout" + tail())), 60000);
      proc.stderr.on("data", onErr); proc.on("error", (e) => fin(rej, e));
      proc.on("exit", (c) => setTimeout(() => fin(rej, new Error(`Chrome exit ${c}` + tail())), 50));
    });
    const openEval = async (u, expr) => {
      const tgt = await (await fetch(`http://127.0.0.1:${dport}/json/new?${encodeURIComponent(u)}`, { method: "PUT" })).json();
      const ws = new WebSocket(tgt.webSocketDebuggerUrl); await new Promise((r, j) => { ws.onopen = r; ws.onerror = j; });
      let nid = 1;
      const send = (method, params = {}) => new Promise((r, j) => {
        const id = nid++, onM = (ev) => { const m = JSON.parse(String(ev.data)); if (m.id === id) { ws.removeEventListener("message", onM); m.error ? j(new Error(m.error.message)) : r(m.result); } };
        ws.addEventListener("message", onM); ws.send(JSON.stringify({ id, method, params }));
      });
      await send("Runtime.enable");
      for (const t0 = Date.now(); Date.now() - t0 < 60000; await sleep(150)) {
        const ev = await send("Runtime.evaluate", { expression: expr, returnByValue: true });
        if (ev?.result?.value) { ws.close(); return JSON.parse(ev.result.value); }
      }
      ws.close(); return null;
    };
    for (const u of urls) { const c = await openEval(u, "globalThis.__ADSP_CERT_RESULT__ ? JSON.stringify(globalThis.__ADSP_CERT_RESULT__) : ''"); if (!c) throw new Error("CDP cert timeout " + u); results.push({ engine: "chromium-cdp", ...c }); }
    for (const st of studioUrls) { const c = await openEval(st.url, `(()=>{const byId=id=>document.getElementById(id);if(document.readyState==='complete'&&!window.__cs){const b=byId('btn-start');b?.click();window.__cs=!!b;}const r=byId('m-rtf'),st=byId('status-pill')?.textContent||'',tr=byId('m-transport')?.textContent||'';if(r&&r.textContent.trim()==='19 / 19'&&!window.__ir){window.__ir=1;document.querySelector('.ir-btn[data-ir="plate"]')?.click();}if(window.__ir&&st.includes('1s Convolver IR active: plate')&&document.querySelector('.ir-btn[data-ir="plate"].active')){return JSON.stringify({mode:'studio-${st.mode}',studio:[null,null,r?r.textContent.trim():'',tr,st]});}return ''})()`); if (!c) throw new Error("CDP studio timeout " + st.url); results.push({ engine: "chromium-cdp", ...c }); }
  } finally {
    try { proc.kill("SIGTERM"); } catch {}
    await new Promise((r) => { if (proc.exitCode !== null || proc.signalCode !== null) return r(); const k = setTimeout(() => { try { proc.kill("SIGKILL"); } catch {} setTimeout(r, 250); }, 2000); proc.once("exit", () => { clearTimeout(k); r(); }); });
  }
  return results;
}

const servers = [], urls = [], studioUrls = [];
let spec = null, srvIso = null, srvStd = null, stuIso = null, stuStd = null;
try {
  if (cfg.specPath) { spec = readJson(cfg.specPath); [srvIso, srvStd] = await Promise.all([true, false].map((i) => startBundleServer(spec, i))); servers.push(srvIso.server, srvStd.server); urls.push(srvIso.url, srvStd.url); }
  if (cfg.studioDir) { [stuIso, stuStd] = await Promise.all([true, false].map((i) => startStudioServer(cfg.studioDir, i))); servers.push(stuIso.server, stuStd.server); studioUrls.push({ mode: "unshared", url: stuStd.url }, { mode: "shared", url: stuIso.url }); }
  if (cfg.selfCheck) {
    const out = {}, h = (r, k) => r.headers.get(k) || "";
    if (srvIso && srvStd) {
      const [r1, r2, rw] = await Promise.all([fetch(srvIso.url), fetch(srvStd.url), fetch(new URL("/web/adsp_processor.mjs", srvIso.url))]);
      out.bundle = { isoCoop: h(r1, COOP), isoCoep: h(r1, COEP), stdCoop: h(r2, COOP), webOk: rw.ok, htmlIso: await r1.text(), contract: await runHeadlessContract(spec) };
    }
    if (stuStd && stuIso) {
        const [rH, rI, rM] = await Promise.all([fetch(stuStd.url), fetch(stuIso.url), fetch(new URL("/studio_manifest.json", stuStd.url))]);
      const checks = await Promise.all((cfg.studioFetchList || []).map(async (f) => { const r = await fetch(new URL(`./${f}`, stuStd.url)), b = new Uint8Array(await r.arrayBuffer()); return [r.ok, [...b.slice(0, 4)], await sha256Hex(b)]; }));
      out.studio = { htmlOk: rH.ok, html: await rH.text(), manifestOk: rM.ok, manifestText: await rM.text(), isoCoop: h(rI, COOP), isoCoep: h(rI, COEP), checks };
    }
    process.stdout.write(JSON.stringify(out) + "\n");
  } else {
    let results = ["auto", "chromium", "firefox", "webkit"].includes(cfg.browser) ? await runPlaywright(urls, studioUrls, cfg.browser === "auto" ? "chromium" : cfg.browser) : null;
    if (!results && cfg.chromeBin) results = await runChromeCdp(cfg.chromeBin, urls, studioUrls);
    process.stdout.write(JSON.stringify({ ran: !!results, results: results || [] }) + "\n");
  }
} finally { for (const s of servers) s.close(); }
