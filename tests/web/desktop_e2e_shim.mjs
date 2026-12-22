// tests/web/desktop_e2e_shim.mjs -- Shared thin Node V8 / ESM / Wasm32 / FakeDOM / OPFS / IDB / Playwright step runner for tests/web/*.aln.
import { resolveObjectURL } from "node:buffer";
import crypto from "node:crypto";
import fs from "node:fs";
import http from "node:http";
import { createRequire } from "node:module";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import vm from "node:vm";
import zlib from "node:zlib";

export function makeMockOpfs() {
  const files = new Map(), durable = new Map(), locks = new Set();
  let flushFail = null;
  const rootDir = {
    async getFileHandle(name, { create = false } = {}) {
      if (!files.has(name)) {
        if (!create) { const e = new Error(`ENOENT: ${name}`); e.name = "NotFoundError"; throw e; }
        files.set(name, new Uint8Array(0));
      }
      return {
        async createSyncAccessHandle() {
          if (locks.has(name)) { const e = new Error(`ERR_BUSY: ${name}`); e.name = "NoModificationAllowedError"; throw e; }
          locks.add(name); let closed = false;
          return {
            async getSize() { return files.get(name).byteLength; },
            async read(buf, { at = 0 } = {}) { const c = files.get(name), t = Math.min(buf.byteLength, Math.max(0, c.byteLength - at)); buf.set(c.subarray(at, at + t), 0); return t; },
            async truncate(n) { const c = files.get(name), nx = new Uint8Array(n); nx.set(c.subarray(0, Math.min(n, c.byteLength))); files.set(name, nx); },
            async write(buf, { at = 0 } = {}) { const c = files.get(name), nx = new Uint8Array(Math.max(c.byteLength, at + buf.byteLength)); nx.set(c); nx.set(buf, at); files.set(name, nx); return buf.byteLength; },
            async flush() { if (flushFail && flushFail(name)) { flushFail = null; throw new Error(`ERR_IO: injected flush failure on ${name}`); } durable.set(name, files.get(name).slice()); },
            async close() { if (!closed) { closed = true; locks.delete(name); } },
          };
        },
      };
    },
    async removeEntry(name) { files.delete(name); durable.delete(name); },
  };
  return {
    files, durable, locks,
    crash: () => { files.clear(); for (const [n, b] of durable) files.set(n, b.slice()); locks.clear(); },
    setFile: (n, b) => { files.set(n, b); durable.set(n, b.slice()); },
    getFile: (n) => files.get(n) || null,
    failFlush: (p) => { flushFail = p; },
    storage: { async getDirectory() { return rootDir; }, async persist() { return true; } },
  };
}

export function makeMockIdb(opts = {}) {
  const stores = new Map();
  return {
    stores,
    indexedDB: {
      open(dbName) {
        const req = { result: null, error: null, onupgradeneeded: null, onsuccess: null, onerror: null, onblocked: null };
        queueMicrotask(() => {
          if (!stores.has(dbName)) stores.set(dbName, new Map());
          const dbMap = stores.get(dbName);
          const db = {
            objectStoreNames: { contains: (n) => dbMap.has(n) },
            createObjectStore: (n) => { if (!dbMap.has(n)) dbMap.set(n, new Map()); },
            transaction: ([sn], mode) => {
              const tx = { oncomplete: null, onerror: null, onabort: null, error: null, _aborted: false };
              const map = dbMap.get(sn) || new Map(), pend = [];
              tx.abort = () => { tx._aborted = true; queueMicrotask(() => tx.onabort && tx.onabort()); };
              tx.objectStore = () => ({
                get(k) { const r = { result: map.get(k), onsuccess: null, onerror: null }; queueMicrotask(() => { if (tx._aborted) return; r.onsuccess?.(); if (mode === "readonly") queueMicrotask(() => !tx._aborted && tx.oncomplete?.()); }); return r; },
                put(v, k) { const r = { onsuccess: null, onerror: null }; if (opts.abortPut) { tx.error = new Error("ERR_IO: IDB tx abort"); tx.abort(); return r; } pend.push(() => map.set(k, v)); queueMicrotask(() => { if (tx._aborted) return; for (const f of pend.splice(0)) f(); r.onsuccess?.(); tx.oncomplete?.(); }); return r; },
                delete(k) { queueMicrotask(() => { if (!tx._aborted) { map.delete(k); tx.oncomplete?.(); } }); },
              });
              return tx;
            },
            close() {},
          };
          req.result = db; req.onupgradeneeded?.(); req.onsuccess?.();
        });
        return req;
      },
    },
  };
}

const MIME = { ".html": "text/html; charset=utf-8", ".mjs": "application/javascript; charset=utf-8", ".js": "application/javascript; charset=utf-8", ".css": "text/css; charset=utf-8", ".wasm": "application/wasm", ".json": "application/json; charset=utf-8", ".svg": "image/svg+xml", ".png": "image/png" };

export async function startStaticServer({ rootDir, routes = {}, extraHeaders = {} }) {
  const absRoot = path.resolve(rootDir);
  const srv = http.createServer((req, res) => {
    const rawPath = (req.url || "/").split("?")[0];
    if (Object.prototype.hasOwnProperty.call(routes, rawPath)) {
      const r = routes[rawPath];
      res.writeHead(r.status || 200, { "content-type": r.ct || "text/plain; charset=utf-8", ...extraHeaders, ...(r.headers || {}) });
      res.end(r.body);
      return;
    }
    const rel = rawPath === "/" ? "index.html" : rawPath.replace(/^\/+/, "");
    const full = path.resolve(absRoot, rel);
    if (!full.startsWith(absRoot + path.sep) && full !== absRoot) { res.writeHead(403); res.end("forbidden"); return; }
    if (!fs.existsSync(full) || fs.statSync(full).isDirectory()) { res.writeHead(404); res.end("not found"); return; }
    res.writeHead(200, { "content-type": MIME[path.extname(full)] || "application/octet-stream", ...extraHeaders });
    fs.createReadStream(full).pipe(res);
  });
  await new Promise((resolve, reject) => {
    srv.once("error", reject);
    srv.listen(0, "127.0.0.1", () => { srv.off("error", reject); resolve(); });
  });
  srv.unref?.();
  const { port } = srv.address();
  const close = () => new Promise((resolve, reject) => {
    srv.close((err) => err ? reject(err) : resolve());
    srv.closeAllConnections?.();
  });
  return { server: srv, port, baseUrl: `http://127.0.0.1:${port}`, close };
}

export async function tryLaunchChromium(opts = {}) {
  const req = createRequire(import.meta.url);
  let pw;
  const configured = process.env.PLAYWRIGHT_CORE_PATH || process.env.PLAYWRIGHT_PATH;
  const local = ["playwright-core", "playwright"];
  const cands = configured ? [configured] : [...(opts.repoRoot ? local.map((pkg) => path.join(opts.repoRoot, "node_modules", pkg)) : []), ...local];
  for (const pkg of cands) {
    let entry;
    try { entry = req.resolve(pkg); }
    catch (e) {
      if (!configured && e?.code === "MODULE_NOT_FOUND") continue;
      if (e?.code !== "ERR_PACKAGE_PATH_NOT_EXPORTED") throw e;
    }
    // Resolution is separate from loading: a broken installed package is a failure.
    if (entry) {
      try { pw = req(entry); }
      catch (e) { if (e?.code !== "ERR_REQUIRE_ESM") throw e; pw = await import(pathToFileURL(entry).href); }
    } else pw = await import(path.isAbsolute(pkg) ? pathToFileURL(pkg).href : pkg);
    break;
  }
  if (!pw) return { available: false, reason: "playwright-core / Chromium not installed" };
  if (!pw.chromium) throw new Error("installed Playwright package has no Chromium launcher");
  const execPath = opts.executablePath || process.env.PLAYWRIGHT_CHROMIUM_EXECUTABLE_PATH || process.env.CHROMIUM_BIN || undefined;
  try {
    const browser = await pw.chromium.launch({ headless: true, ...(execPath ? { executablePath: execPath } : {}), args: opts.args || ["--no-sandbox"] });
    return { available: true, browser };
  } catch (e) {
    const msg = String(e?.message || e);
    if (/executable (?:doesn't exist|[^\r\n]*not found)/i.test(msg)) return { available: false, reason: msg };
    throw e;
  }
}

export async function runDesktopBrowserGate({ distDir, repoRoot, shotDir = "", showcaseDir = "" }) {
  const pw = await tryLaunchChromium({ repoRoot, args: ["--no-sandbox", "--disable-gpu"] });
  if (!pw.available) return { skipped: true, reason: pw.reason };
  const br = pw.browser;
  let srv, failure;
  try {
  srv = await startStaticServer({
    rootDir: distDir,
    routes: { "/framed_test.html": { ct: "text/html; charset=utf-8", body: '<!doctype html><html><body><iframe id="f" src="/index.html?test_harness=1" width="400" height="320"></iframe></body></html>' } },
  });
  const baseUrl = srv.baseUrl;
  const maybeShot = async (p, n) => { if (!shotDir) return; fs.mkdirSync(shotDir, { recursive: true }); await p.screenshot({ path: path.join(shotDir, n), fullPage: false }); };
  const runJourney = async (label, vp, dpr, isD) => {
    const ctx = await br.newContext({ viewport: vp, deviceScaleFactor: dpr }), page = await ctx.newPage(), errs = [];
    page.on("pageerror", (e) => errs.push(String(e))); page.on("console", (m) => { if (m.type() === "error") errs.push(m.text()); });
    await page.goto(`${baseUrl}/index.html`, { waitUntil: "networkidle" });
    await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().pending_handoff === "none", { timeout: 10000 });
    const s1 = await page.evaluate(() => ({ prodMut: typeof window.__ALIEN_DESKTOP_HOST__.unlockFixture, prodAtk: typeof window.__ALIEN_DESKTOP_HOST__.runAttackLabAll, boot: window.__ALIEN_DESKTOP_HOST__.getBoot(), status: window.__ALIEN_DESKTOP_HOST__.getStatus(), locked: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass(), q: window.__ALIEN_DESKTOP_HOST__.getViewQualified(), c: document.getElementById("desktop-canvas").toDataURL() }));
    await page.click("#btn-attack-lab"); await page.click("#btn-browser-v16");
    const ld = await page.evaluate(() => ({ ah: document.getElementById("attack-lab-panel").hidden, vh: document.getElementById("browser-v16-panel").hidden, ae: document.getElementById("btn-attack-lab").getAttribute("aria-expanded"), ve: document.getElementById("btn-browser-v16").getAttribute("aria-expanded") }));
    if (isD) await maybeShot(page, "desktop_locked.png");
    await page.fill("#unlock-passphrase", "alien-demo-unlock"); await page.click("#btn-unlock");
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
    const s2 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass(), c: document.getElementById("desktop-canvas").toDataURL() }));
    const box = await page.locator("#desktop-canvas").boundingBox(), toC = (dx, dy) => ({ x: box.x + dx / dpr, y: box.y + dy / dpr });
    await page.click("#btn-launcher"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "launcher", { timeout: 5000 });
    const fTile = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().launcher_tiles.find((t) => t.id === "alien-files"));
    await page.waitForTimeout(450); const ftP = toC(fTile.x + 56, fTile.y + 56); await page.mouse.click(ftP.x, ftP.y);
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.some((w) => w.dom === 3), { timeout: 10000 });
    await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getWorkers()["alien-files"]?.booted), { timeout: 10000 });
    await page.waitForTimeout(120); const s3C = await page.evaluate(() => document.getElementById("desktop-canvas").toDataURL());
    await page.click("#btn-launch-pic"); await page.click("#btn-launch-browser"); await page.click("#btn-launch-inspector");
    await page.waitForFunction(() => { const ws = window.__ALIEN_DESKTOP_HOST__.getWindows().windows; return ws.some((w) => w.dom === 6) && ws.some((w) => w.dom === 5) && ws.some((w) => w.dom === 100 && w.kind === 1) && ws.some((w) => w.dom === 11); }, { timeout: 10000 });
    await page.waitForFunction(() => { const wk = window.__ALIEN_DESKTOP_HOST__.getWorkers(); return Boolean(wk["alien-files"]?.booted && wk["alien-pic"]?.booted && wk["alien-browser"]?.booted && wk["sec-inspector"]?.booted); }, { timeout: 10000 });
    await page.click("#btn-audio-chime");
    await page.waitForFunction(() => { const a = window.__ALIEN_DESKTOP_HOST__.getAudioState(); return a.chimes >= 1 && a.workletVerified === true; }, { timeout: 5000 });
    await page.waitForFunction(() => !String(document.getElementById("shell-status")?.textContent || "").includes("headless-muted"), { timeout: 5000 });
    await page.waitForTimeout(150); await maybeShot(page, isD ? "desktop_multiapp.png" : "mobile_390x844.png");
    const fw0 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 3));
    const dS = toC(fw0.x + 80, fw0.title_y + 14), dE = toC(fw0.x + 130, 8);
    await page.mouse.move(dS.x, dS.y); await page.mouse.down(); await page.mouse.move(dE.x, dE.y, { steps: 6 }); await page.mouse.up(); await page.waitForTimeout(120);
    const afD = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows()), fw1 = afD.windows.find((w) => w.sid === fw0.sid);
    await page.click("#btn-camera"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "consent_cam", { timeout: 5000 });
    const cOv = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), okP = toC(cOv.ok_x + 60, cOv.ok_y + 14);
    await page.mouse.click(okP.x, okP.y); const earlyC = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows());
    if (isD) await maybeShot(page, "desktop_camera_consent.png");
    await page.waitForTimeout(450); await page.mouse.click(okP.x, okP.y);
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live === true, { timeout: 5000 });
    await page.waitForTimeout(100);
    const redCam = await page.evaluate(() => { const c = document.getElementById("desktop-canvas"), d = c.getContext("2d").getImageData(0, 0, c.width, 40).data; for (let i = 0; i < d.length; i += 4) if (d[i] >= 170 && d[i + 1] <= 60 && d[i + 2] <= 60) return true; return false; });
    await page.click("#btn-stats-hud"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getTelemetry().visible === true, { timeout: 5000 });
    const hud = await page.evaluate(() => ({ txt: document.getElementById("telemetry-hud").textContent, hid: document.getElementById("telemetry-hud").hidden, q: window.__ALIEN_DESKTOP_HOST__.getViewQualified() }));
    await page.click("#btn-stats-hud"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getTelemetry().visible === false, { timeout: 5000 });
    const pLive = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 6));
    if (pLive) {
      const gB = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getPicGallery().length);
      const sP = toC(pLive.x + Math.floor((pLive.w * 3) / 8), pLive.y + pLive.h - 24); await page.mouse.click(sP.x, sP.y);
      await page.waitForFunction((n) => window.__ALIEN_DESKTOP_HOST__.getPicGallery().length > n, gB, { timeout: 5000 });
      const eP = toC(pLive.x + Math.floor((pLive.w * 5) / 8), pLive.y + pLive.h - 24); await page.mouse.click(eP.x, eP.y);
      await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getLastExportedPng()?.validPng), { timeout: 5000 });
    }
    let brUrlEnd = "alien://os/caps";
    const bLive = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 5));
    if (bLive) {
      const cc = toC(bLive.x + Math.floor((bLive.w * 3) / 8), bLive.y + bLive.h - 14); await page.mouse.click(cc.x, cc.y);
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/caps", { timeout: 5000 });
      const bk = toC(bLive.x + 22, bLive.y + 24); await page.mouse.click(bk.x, bk.y);
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/shell", { timeout: 5000 });
      const fw = toC(bLive.x + 48, bLive.y + 24); await page.mouse.click(fw.x, fw.y);
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/caps", { timeout: 5000 });
      const up = toC(bLive.x + 90, bLive.y + 24); await page.mouse.click(up.x, up.y);
      await page.keyboard.type("javascript:alert(1)"); await page.keyboard.press("Enter");
      await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserState().error.includes("TabPolicy"), { timeout: 5000 });
      brUrlEnd = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl());
      await page.keyboard.press("Alt+ArrowUp");
      await page.waitForFunction(() => { const w = window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((x) => x.dom === 5); return w && w.x === 0 && w.y === 68 && w.title_y === 40; }, { timeout: 5000 });
      await page.keyboard.press("Alt+ArrowUp");
      await page.waitForFunction((ow) => { const w = window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((x) => x.dom === 5); return w && w.w === ow; }, bLive.w, { timeout: 5000 });
    }
    const bBef = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === 5));
    const clP = toC(bBef.x + bBef.w - 16, bBef.title_y + 14); await page.mouse.click(clP.x, clP.y);
    await page.waitForFunction(() => !window.__ALIEN_DESKTOP_HOST__.getWindows().windows.some((w) => w.dom === 5), { timeout: 5000 });
    const ic0 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
    await page.mouse.click(box.x + Math.min(80, box.width / 2), box.y + Math.min(80, box.height / 2)); await page.keyboard.press("KeyA"); await page.waitForTimeout(80);
    const ic1 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getStatus().input_count);
    const sy0 = await page.evaluate(() => ({ d: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(), lk: window.__ALIEN_DESKTOP_HOST__.getLocked() }));
    await page.evaluate(() => { document.getElementById("btn-lock-sak").click(); document.getElementById("btn-launcher").click(); });
    const sy1 = await page.evaluate(() => ({ d: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(), lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), ov: window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode }));
    const chkDr = (pid) => page.evaluate((id) => { const c = document.getElementById("desktop-canvas").getBoundingClientRect(), p = document.getElementById(id).getBoundingClientRect(); return { hid: document.getElementById(id).hidden, ov: c.left < p.right - 0.5 && c.right > p.left + 0.5 && c.top < p.bottom - 0.5 && c.bottom > p.top + 0.5, q: window.__ALIEN_DESKTOP_HOST__.getViewQualified() }; }, pid);
    await page.click("#btn-attack-lab"); await page.waitForTimeout(100); const atkB = await chkDr("attack-lab-panel");
    await page.click("#btn-browser-v16"); await page.waitForTimeout(100); const v16B = await chkDr("browser-v16-panel");
    await page.click("#btn-lock-sak"); await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 });
    const s5 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, cam: Boolean(window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live), lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass(), ah: document.getElementById("attack-lab-panel").hidden, vh: document.getElementById("browser-v16-panel").hidden, ae: document.getElementById("btn-attack-lab").getAttribute("aria-expanded"), ve: document.getElementById("btn-browser-v16").getAttribute("aria-expanded"), c: document.getElementById("desktop-canvas").toDataURL() }));
    await page.fill("#unlock-passphrase", "alien-demo-unlock"); await page.click("#btn-unlock");
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
    const s6 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), cls: window.__ALIEN_DESKTOP_HOST__.getFrameClass() }));
    await page.focus("#btn-launcher"); await page.keyboard.press("Control+Alt+KeyS");
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "sak_menu", { timeout: 5000 });
    await page.focus("#btn-launcher"); await page.keyboard.press("Control+Alt+KeyL");
    await page.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 });
    const s7 = await page.evaluate(() => ({ ls: window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state, lk: window.__ALIEN_DESKTOP_HOST__.getLocked(), w: window.__ALIEN_DESKTOP_HOST__.getWindows() }));
    await ctx.close();
    return { label, prodMut: s1.prodMut, prodAtk: s1.prodAtk, bootOk: s1.boot.ok, aosd1: s1.boot.aosd1_digest, ls1: s1.status.lock_state, lk1: s1.locked, cls1: s1.cls, q1: s1.q, ld, ls2: s2.ls, lk2: s2.lk, cls2: s2.cls, unlRepaint: s2.c !== s1.c, fTileOk: Boolean(fTile), fRepaint: s3C !== s2.c, dragFocus: afD.focused_sid === fw0.sid, dragMoved: fw1.x !== fw0.x || fw1.y !== fw0.y, dragClamp: fw1.title_y >= 40 && fw1.y >= 68, earlyMode: earlyC.overlay_mode, earlyCam: Boolean(earlyC.cam_live), redCam, hudHid: hud.hid, hudMatch: /FPS:\d+ \| Wasm:\d+\.\d+MiB \| Win:\d+ \| AOSD1:[0-9a-f]{12}/.test(hud.txt), hudQ: hud.q, brUrlEnd, inpDelta: ic1 - ic0, syDrop: sy1.d - sy0.d, syLk: sy1.lk, syOv: sy1.ov, atkB, v16B, s5: { ...s5, repaint: s5.c !== s3C, c: undefined }, s6, s7: { ls: s7.ls, lk: s7.lk, red: s7.w.fenced === true && Array.isArray(s7.w.windows) && s7.w.windows.length === 0 && Array.isArray(s7.w.grants) && s7.w.grants.length === 0 && s7.w.photo_granted === false && s7.w.overlay_mode === "none" }, errs };
  };
    const jD = await runJourney("desktop-1280x800@1x", { width: 1280, height: 800 }, 1, true);
    const jM = await runJourney("mobile-390x844@2x", { width: 390, height: 844 }, 2, false);
    const ctx = await br.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 }), page = await ctx.newPage(), errs = [];
    page.on("pageerror", (e) => errs.push(String(e))); page.on("console", (m) => { if (m.type() === "error") errs.push(m.text()); });
    await page.goto(`${baseUrl}/index.html?test_harness=1`, { waitUntil: "networkidle" });
    await page.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__?.unlockFixture), { timeout: 15000 });
    const ep0 = await page.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getViewEpoch());
    await page.evaluate(() => { const c = document.getElementById("desktop-canvas"); c.dispatchEvent(new PointerEvent("pointerdown", { clientX: 40, clientY: 40, buttons: 1, pointerType: "mouse" })); c.dispatchEvent(new KeyboardEvent("keydown", { code: "KeyA", key: "a" })); });
    const afS = await page.evaluate(() => ({ dropped: window.__ALIEN_DESKTOP_HOST__.getDroppedUntrusted(), admitted: window.__ALIEN_DESKTOP_HOST__.getInputEvents().length }));
    const wrk = await page.evaluate(async () => {
      const man = await (await fetch("./manifest.json")).json(), info = man.workers.alien_pic;
      const wb1 = await (await fetch(`./${info.file}`)).arrayBuffer(), wB = new Worker("./desktop_worker.mjs", { type: "module" });
      const badCid = await new Promise((r) => { wB.onmessage = (e) => r(e.data); wB.postMessage({ type: "boot", wasmBytes: wb1, maxPages: info.max_pages, dom: 6, gen: 1, ep: "alien-pic" }, [wb1]); }); wB.terminate();
      const wb2 = await (await fetch(`./${info.file}`)).arrayBuffer(), wb3 = wb2.slice(0), w = new Worker("./desktop_worker.mjs", { type: "module" });
      const bp = await new Promise((r) => { const ms = []; w.onmessage = (e) => { ms.push(e.data); if (ms.length === 2) r(ms); }; w.postMessage({ type: "boot", wasmBytes: wb2, expectedCid: info.cid, maxPages: info.max_pages, dom: 6, gen: 1, ep: "alien-pic" }, [wb2]); w.postMessage({ type: "boot", wasmBytes: wb3, expectedCid: info.cid, maxPages: info.max_pages, dom: 6, gen: 1, ep: "alien-pic" }, [wb3]); });
      const fb = new ArrayBuffer(4096);
      const a1 = await new Promise((r) => { w.onmessage = (e) => r(e.data); w.postMessage({ type: "deliver_buffer", return_move_id: 55, buffer: fb }, [fb]); });
      const a2 = await new Promise((r) => { w.onmessage = (e) => r(e.data); w.postMessage({ type: "deliver_buffer", return_move_id: 55, buffer: new ArrayBuffer(64) }); }); w.terminate();
      const dI = man.workers.ui_decode, dB = await (await fetch(`./${dI.file}`)).arrayBuffer(), wd = new Worker("./desktop_worker.mjs", { type: "module" });
      const dBt = await new Promise((r) => { wd.onmessage = (e) => r(e.data); wd.postMessage({ type: "boot", wasmBytes: dB, expectedCid: dI.cid, maxPages: dI.max_pages, dom: 17, gen: 1, ep: "ui-decode" }, [dB]); });
      const rpc = (id, b) => new Promise((r) => { wd.onmessage = (e) => { if (e.data?.reqId === id) r(e.data); }; wd.postMessage({ type: "decode_png_thumb", reqId: id, pngBuf: b }, [b]); });
      const sm = new ArrayBuffer(28); new Uint8Array(sm).set([137, 80, 78, 71, 13, 10, 26, 10]);
      const bg = new ArrayBuffer(4 * 1024 * 1024 + 1), bi = new ArrayBuffer(40), bv = new DataView(bi);
      bv.setUint32(0, 0x89504e47, false); bv.setUint32(4, 0x0d0a1a0a, false); bv.setUint32(8, 13, false); bv.setUint32(12, 0x42414421, false); bv.setUint32(16, 32, false); bv.setUint32(20, 24, false);
      const pSm = await rpc(101, sm), pBg = await rpc(102, bg), pBi = await rpc(103, bi); wd.terminate();
      return { badCid: badCid.type, bootOk: bp.find((x) => x.type === "boot_ok")?.type, dupBoot: bp.find((x) => x.type === "boot_err")?.type, a1, a2, det: fb.byteLength, dBt: dBt.type, pSm: pSm.type, pBg: pBg.type, pBi: pBi.type };
    });
    await page.setViewportSize({ width: 960, height: 640 }); await page.waitForTimeout(150);
    const afR = await page.evaluate(() => ({ ep: window.__ALIEN_DESKTOP_HOST__.getViewEpoch(), q: window.__ALIEN_DESKTOP_HOST__.getViewQualified() }));
    const fCtx = await br.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 }), fp = await fCtx.newPage();
    await fp.goto(`${baseUrl}/framed_test.html`, { waitUntil: "networkidle" });
    const fr = fp.frame({ url: /index\.html/ }); await fr.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
    const frR = await fr.evaluate(async () => {
      let oe = 0;
      if (navigator.storage?.getDirectory) {
        const rt = await navigator.storage.getDirectory();
        for await (const _ of rt.keys()) oe++;
      }
      const w = window.__ALIEN_DESKTOP_HOST__.getWindows();
      return { fr: window.__ALIEN_DESKTOP_HOST__.getFramedRo(), bFr: window.__ALIEN_DESKTOP_HOST__.getBoot().framed_ro, opfs: window.__ALIEN_DESKTOP_HOST__.getOpfsBackend(), oe, red: w.fenced === true && Array.isArray(w.windows) && w.windows.length === 0 && Array.isArray(w.grants) && w.grants.length === 0 && w.photo_granted === false && w.overlay_mode === "none", unlOk: window.__ALIEN_DESKTOP_HOST__.unlockFixture("alien-demo-unlock").ok };
    });
    let showcase = null;
    if (showcaseDir) {
      fs.mkdirSync(showcaseDir, { recursive: true });
      for (const f of fs.readdirSync(showcaseDir)) if (f.endsWith(".png") || f === "manifest.txt") fs.unlinkSync(path.join(showcaseDir, f));
      const sCtx = await br.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 }), sp = await sCtx.newPage(), sErrs = [];
      sp.on("pageerror", (e) => sErrs.push(String(e))); sp.on("console", (m) => { if (m.type() === "error") sErrs.push(m.text()); });
      await sp.goto(`${baseUrl}/index.html`, { waitUntil: "networkidle" });
      await sp.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__), { timeout: 15000 });
      await sp.fill("#unlock-passphrase", "alien-demo-unlock"); await sp.click("#btn-unlock");
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 });
      for (const id of ["#btn-launch-files", "#btn-launch-pic", "#btn-launch-inspector", "#btn-launch-browser"]) { await sp.click(id); await sp.waitForTimeout(80); }
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWorkerFrames() >= 3, { timeout: 15000 });
      await sp.evaluate(() => {
        const NS = "http://www.w3.org/2000/svg", svg = document.createElementNS(NS, "svg"), g = document.createElementNS(NS, "g"), ring = document.createElementNS(NS, "circle"), arr = document.createElementNS(NS, "path");
        svg.setAttribute("id", "__showcase_cursor_svg__"); svg.setAttribute("class", "showcase-cursor-layer"); svg.setAttribute("viewBox", "0 0 1280 800");
        g.setAttribute("id", "__showcase_cursor_g__"); g.setAttribute("transform", "translate(640 400)");
        ring.setAttribute("id", "__showcase_cursor_ring__"); ring.setAttribute("cx", "0"); ring.setAttribute("cy", "0"); ring.setAttribute("r", "0"); ring.setAttribute("fill", "none"); ring.setAttribute("stroke", "#58a6ff"); ring.setAttribute("stroke-width", "3");
        arr.setAttribute("d", "M0,0 L0,22 L6,17 L11,26 L15,24 L10,15 L18,15 Z"); arr.setAttribute("fill", "#ffffff"); arr.setAttribute("stroke", "#0d1117"); arr.setAttribute("stroke-width", "2");
        g.appendChild(ring); g.appendChild(arr); svg.appendChild(g); document.body.appendChild(svg);
      });
      const mf = []; let fi = 0, cx = 640, cy = 400;
      const setCur = async (x, y, pr = false) => { cx = Math.round(x); cy = Math.round(y); await sp.evaluate(({ x, y, pr }) => { const g = document.getElementById("__showcase_cursor_g__"), r = document.getElementById("__showcase_cursor_ring__"); if (g) g.setAttribute("transform", `translate(${x} ${y})`); if (r) r.setAttribute("r", pr ? "12" : "0"); }, { x: cx, y: cy, pr }); };
      const snap = async (d) => { await sp.evaluate(() => new Promise((r) => requestAnimationFrame(() => requestAnimationFrame(r)))); const nm = `frame_${String(++fi).padStart(3, "0")}.png`; await sp.screenshot({ path: path.join(showcaseDir, nm) }); mf.push(`${nm} ${d}`); };
      const glide = async (tx, ty, steps = 3, d = 10) => { const sx = cx, sy = cy; for (let i = 1; i <= steps; i++) { const nx = sx + ((tx - sx) * i) / steps, ny = sy + ((ty - sy) * i) / steps; await sp.mouse.move(nx, ny); await setCur(nx, ny, false); if (d > 0) await snap(d); } };
      const cb = await sp.locator("#desktop-canvas").boundingBox(), toP = (x, y) => [cb.x + x, cb.y + y];
      const getW = (d) => sp.evaluate((dom) => window.__ALIEN_DESKTOP_HOST__.getWindows().windows.find((w) => w.dom === dom && w.kind === 0) || null, d);
      const waitOv = async () => { await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_presented_ms > 0, null, { timeout: 5000 }); await sp.waitForTimeout(440); };
      await setCur(640, 400, false); await snap(95);
      const [lx, ly] = toP(20, 20); await glide(lx, ly, 3, 10); await setCur(lx, ly, true); await sp.mouse.click(lx, ly);
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "launcher", null, { timeout: 5000 }); await setCur(lx, ly, false); await snap(75);
      const pt = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().launcher_tiles.find((t) => t.id === "alien-pic"));
      const [ptx, pty] = toP(pt.x + 56, pt.y + 56); await glide(ptx, pty, 1, 0); await waitOv(); await setCur(ptx, pty, true); await sp.mouse.click(ptx, pty);
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "none", null, { timeout: 5000 }); await setCur(ptx, pty, false); await snap(40);
      const pw0 = await getW(6), [pdx, pdy] = toP(pw0.x + 120, pw0.title_y + 14); await glide(pdx, pdy, 2, 10); await setCur(pdx, pdy, true); await sp.mouse.move(pdx, pdy); await sp.mouse.down();
      for (let i = 1; i <= 5; i++) { const nx = pdx + i * 38, ny = pdy + i * 6; await sp.mouse.move(nx, ny); await setCur(nx, ny, true); await snap(11); }
      await sp.mouse.up(); await setCur(cx, cy, false); await snap(30);
      const bw0 = await getW(5), [bfx, bfy] = toP(bw0.x + 80, bw0.title_y + 14); await glide(bfx, bfy, 2, 10); await setCur(bfx, bfy, true); await sp.mouse.click(bfx, bfy); await setCur(bfx, bfy, false); await snap(45);
      const bw1 = await getW(5), [rgx, rgy] = toP(bw1.x + bw1.w - 6, bw1.y + bw1.h - 6); await glide(rgx, rgy, 2, 10); await setCur(rgx, rgy, true); await sp.mouse.move(rgx, rgy); await sp.mouse.down();
      for (let i = 1; i <= 4; i++) { const nx = rgx + i * 34, ny = rgy + i * 16; await sp.mouse.move(nx, ny); await setCur(nx, ny, true); await snap(12); }
      await sp.mouse.up(); await setCur(cx, cy, false); await snap(35);
      const bw2 = await getW(5), [ux, uy] = toP(bw2.x + 90, bw2.y + 24); await glide(ux, uy, 2, 10); await setCur(ux, uy, true); await sp.mouse.click(ux, uy); await setCur(ux, uy, false); await snap(25);
      for (const ch of ["alien://", "os/", "shell"]) { await sp.keyboard.type(ch); await snap(18); }
      await sp.keyboard.press("Enter"); await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getBrowserUrl() === "alien://os/shell", null, { timeout: 5000 }); await snap(80);
      const cbb = await sp.locator("#btn-camera").boundingBox(); await glide(cbb.x + cbb.width / 2, cbb.y + cbb.height / 2, 2, 10); await setCur(cx, cy, true); await sp.click("#btn-camera");
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "consent_cam", null, { timeout: 5000 }); await setCur(cx, cy, false); await snap(80);
      const cov = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), [cox, coy] = toP(cov.ok_x + 60, cov.ok_y + 14);
      await glide(cox, coy, 1, 0); await waitOv(); await setCur(cox, coy, true); await sp.mouse.click(cox, coy);
      await sp.waitForFunction(() => Boolean(window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live), null, { timeout: 5000 }); await setCur(cox, coy, false); await snap(85);
      const iw = await getW(11), [irx, iry] = toP(iw.x + iw.w - 120, iw.y + iw.h - 24); await glide(irx, iry, 2, 10); await setCur(irx, iry, true); await sp.mouse.click(irx, iry);
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "consent_revoke", null, { timeout: 5000 }); await setCur(irx, iry, false); await snap(55);
      const rov = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), [rox, roy] = toP(rov.ok_x + 60, rov.ok_y + 14);
      await glide(rox, roy, 1, 0); await waitOv(); await setCur(rox, roy, true); await sp.mouse.click(rox, roy);
      await sp.waitForFunction(() => !window.__ALIEN_DESKTOP_HOST__.getStatus().cam_live, null, { timeout: 5000 }); await setCur(rox, roy, false); await snap(70);
      await sp.keyboard.press("Control+Alt+KeyS"); await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_mode === "sak_menu", null, { timeout: 5000 }); await snap(60);
      const sov = await sp.evaluate(() => window.__ALIEN_DESKTOP_HOST__.getWindows().overlay_rect), [sox, soy] = toP(sov.ok_x + 60, sov.ok_y + 14);
      await glide(sox, soy, 1, 0); await waitOv(); await setCur(sox, soy, true); await sp.mouse.click(sox, soy);
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 2, { timeout: 10000 }); await setCur(sox, soy, false); await snap(75);
      await sp.fill("#unlock-passphrase", "alien-demo-unlock"); await sp.click("#btn-unlock");
      await sp.waitForFunction(() => window.__ALIEN_DESKTOP_HOST__.getStatus().lock_state === 1, { timeout: 10000 }); await snap(45);
      fs.writeFileSync(path.join(showcaseDir, "manifest.txt"), mf.join("\n") + "\n", "utf8");
      await sCtx.close(); showcase = { frames: fi, errs: sErrs };
    }
    await fCtx.close(); await ctx.close();
    return { skipped: false, jD, jM, afS, wrk, epUp: afR.ep > ep0, rQ: afR.q, errs, frR, showcase };
  } catch (e) { failure = e; throw e; }
  finally {
    const close = await Promise.allSettled([br.close(), srv?.close()]);
    const errors = close.filter((r) => r.status === "rejected").map((r) => r.reason);
    if (errors.length) throw new AggregateError(failure ? [failure, ...errors] : errors, "desktop browser cleanup failed");
  }
}

const REPO_ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const TE = new TextEncoder(), TD = new TextDecoder();
const _cleanups = new Set();
const trackCleanup = (fn) => {
  let pending;
  const wrap = () => pending ??= Promise.resolve().then(fn).then(() => { _cleanups.delete(wrap); });
  _cleanups.add(wrap);
  return wrap;
};
export const fakeSeg = { segment: (s) => Array.from(s.matchAll(/\P{M}\p{M}*(?:\u200D\P{M}\p{M}*)*/gu), (m) => ({ segment: m[0] })) };
export const walk = (r, out = []) => { out.push(r); for (const c of (r?.children || [])) walk(c, out); return out; };
const toAb = (b) => b.buffer.slice(b.byteOffset, b.byteOffset + b.byteLength);

export class FakeEl {
  constructor(tag, doc) {
    Object.assign(this, {
      tagName: tag.toUpperCase(), doc, ownerDocument: doc, id: "", className: "", value: "", type: "",
      placeholder: "", autocomplete: "", accept: "", href: "", download: "", src: "", disabled: false, hidden: false,
      dataset: {}, attrs: new Map(), children: [], parentNode: null, listeners: new Map(), _text: "", files: [],
      _scrollTop: 0, clientWidth: doc?._defW ?? 390, clientHeight: doc?._defH ?? 844, scrollHeightOverride: null, anims: [], focusN: 0, blurN: 0, rmN: 0, clicked: 0,
      classList: { toggle() {}, add() {}, remove() {} },
      style: { setProperty(k, v) { this[k] = v; }, removeProperty(k) { delete this[k]; } },
    });
  }
  get firstChild() { return this.children[0] || null; }
  get textContent() { return this._text || this.children.map((c) => c.textContent).join(""); }
  set textContent(v) { for (const c of this.children) c.parentNode = null; this.children = []; this._text = String(v ?? ""); }
  setAttribute(k, v) { this.attrs.set(k, String(v)); }
  getAttribute(k) { return this.attrs.has(k) ? this.attrs.get(k) : null; }
  removeAttribute(k) { this.attrs.delete(k); }
  appendChild(c) {
    if (c.isFrag) { for (const x of [...c.children]) this.appendChild(x); c.children = []; return c; }
    if (c.parentNode) c.parentNode.removeChild(c);
    c.parentNode = this; this.children.push(c); return c;
  }
  insertBefore(c, ref) {
    if (c === ref) return c; c.remove(); c.parentNode = this;
    const i = ref ? this.children.indexOf(ref) : -1;
    if (i < 0) this.children.push(c); else this.children.splice(i, 0, c);
    return c;
  }
  append(...xs) { for (const x of xs) this.appendChild(typeof x === "string" ? this.doc.createTextNode(x) : x); }
  removeChild(c) { const i = this.children.indexOf(c); if (i >= 0) { this.children.splice(i, 1); c.parentNode = null; } return c; }
  remove() { if (this.parentNode) { this.rmN++; this.parentNode.removeChild(this); } }
  replaceChildren(...xs) { for (const c of this.children) c.parentNode = null; this.children = []; this._text = ""; this.append(...xs); }
  addEventListener(type, fn, opts) {
    if (!this.listeners.has(type)) this.listeners.set(type, new Set());
    this.listeners.get(type).add(fn);
    opts?.signal?.addEventListener?.("abort", () => this.listeners.get(type)?.delete(fn));
  }
  removeEventListener(type, fn) { this.listeners.get(type)?.delete(fn); }
  dispatchEvent(ev) {
    const e = ev?.__raw ? ev : { isTrusted: true, eventPhase: 2, target: this, currentTarget: this, preventDefault() { this.defaultPrevented = true; }, stopPropagation() { this.stopped = true; }, ...ev };
    for (const fn of [...(this.listeners.get(e.type) || [])]) fn(e);
    return e;
  }
  dispatch(type, ev = {}) { return this.dispatchEvent({ ...ev, type }); }
  async dispatchAsync(type, ev = {}) {
    const e = { type, isTrusted: true, target: this, currentTarget: this, preventDefault() { this.defaultPrevented = true; }, stopPropagation() { this.stopped = true; }, ...ev };
    for (const fn of [...(this.listeners.get(type) || [])]) await fn(e);
    return e;
  }
  getBoundingClientRect() {
    const n = (s, d) => { const v = parseFloat(s); return Number.isFinite(v) ? v : d; };
    const w = n(this.style.width, this.clientWidth), h = n(this.style.height, this.clientHeight);
    return { left: n(this.style.left, 0), top: n(this.style.top, 0), width: w, height: h, right: w, bottom: h };
  }
  get scrollHeight() { return this.scrollHeightOverride ?? (parseFloat(this.children[0]?.style?.height) || 0); }
  get scrollTop() { return this._scrollTop; }
  set scrollTop(v) { this._scrollTop = (this.scrollHeight > 0 || this.doc?._clamp0) ? Math.max(0, Math.min(v, Math.max(0, this.scrollHeight - this.clientHeight))) : v; }
  animate(frames, opts) { const a = { frames, opts, playState: "running", cancel() { this.playState = "idle"; } }; this.anims.push(a); return a; }
  setPointerCapture(id) { this.captured = id; }
  releasePointerCapture() {}
  getContext() { return { font: "", measureText: (s) => ({ width: [...String(s)].length * (this.doc?._charW || 7.5) }) }; }
  querySelectorAll() { return []; }
  click() { this.clicked++; this.doc?.clicked?.push(this); const f = [...(this.listeners.get("click") || [])][0]; return f ? f({ type: "click", isTrusted: true, target: this }) : undefined; }
  focus() { this.focusN++; if (this.doc) this.doc.activeElement = this; }
  blur() { this.blurN++; }
  findById(w) { if (this.id === w) return this; for (const c of this.children) { const r = c.findById?.(w); if (r) return r; } return null; }
  findByData(k, v) { if (this.dataset?.[k] === v) return this; for (const c of this.children) { const r = c.findByData?.(k, v); if (r) return r; } return null; }
  collectText() { return walk(this).map((n) => n.textContent).join("\n"); }
}

export class FakeDoc {
  constructor(charW = 7.5, defW = 390, defH = 844, clamp0 = false) {
    this._charW = charW; this._defW = defW; this._defH = defH; this._clamp0 = clamp0; this.clicked = []; this.activeElement = null; this._ls = new Map();
    this.fonts = { addEventListener() {}, removeEventListener() {} };
    this.body = new FakeEl("body", this); this.documentElement = new FakeEl("html", this);
  }
  createElement(t) { return new FakeEl(t, this); }
  createElementNS(_ns, t) { return new FakeEl(t, this); }
  createTextNode(t) { const n = new FakeEl("#text", this); n._text = String(t); return n; }
  createDocumentFragment() { const f = new FakeEl("#frag", this); f.isFrag = true; return f; }
  querySelector() { return null; }
  querySelectorAll() { return []; }
  getElementById(id) { return this.body.findById(id); }
  addEventListener(e, f) { if (!this._ls.has(e)) this._ls.set(e, []); this._ls.get(e).push(f); }
  removeEventListener(e, f) { this._ls.set(e, (this._ls.get(e) || []).filter((x) => x !== f)); }
  dispatch(e, o = {}) { for (const f of (this._ls.get(e) || [])) f(o); }
}

export function makeFakeEnv(o = {}) {
  const doc = new FakeDoc(o.charW || 7.5), mount = doc.createElement("div");
  mount.id = "app"; doc.body.appendChild(mount);
  const hStack = [{ s: null }]; let hIdx = 0;
  const history = {
    get state() { return hStack[hIdx].s; },
    pushState(s) { hStack.splice(hIdx + 1); hStack.push({ s }); hIdx = hStack.length - 1; },
    replaceState(s) { hStack[hIdx] = { s }; },
    back() { if (hIdx > 0) hIdx--; },
  };
  const shared = [], copied = [];
  const nav = { userActivation: { isActive: true }, vibrate() {}, async share(x) { shared.push(x); }, clipboard: { async writeText(t) { copied.push(t); } } };
  const win = {
    document: doc, history, navigator: nav, innerWidth: o.w || 390, innerHeight: o.h || 844, devicePixelRatio: 2,
    visualViewport: { width: o.w || 390, height: o.h || 844, addEventListener() {}, removeEventListener() {} },
    location: { href: o.href || "https://alienlang.github.io/alien/alienpic/", search: "" },
    matchMedia: () => ({ matches: false, addEventListener() {}, removeEventListener() {} }),
    getComputedStyle: () => ({ getPropertyValue: () => "0px" }),
    addEventListener() {}, removeEventListener() {}, setTimeout, clearTimeout,
  };
  return { doc, win, mount, history, nav, shared, copied, fakeSeg };
}

export class FakeClock {
  constructor(t = 1000) { this.t = t; this._id = 1; this._ts = new Map(); }
  nowMs = () => this.t;
  scheduleTimer = (fn, d) => { const id = this._id++; this._ts.set(id, { at: this.t + Math.max(0, d), fn }); return id; };
  clearTimer = (id) => { this._ts.delete(id); };
  async advance(ms) {
    const tgt = this.t + ms;
    while (true) {
      let nid = null, nat = Infinity;
      for (const [id, r] of this._ts) if (r.at <= tgt && r.at < nat) { nat = r.at; nid = id; }
      if (nid === null) break;
      const r = this._ts.get(nid); this._ts.delete(nid); this.t = r.at; r.fn();
      for (let i = 0; i < 8; i++) await Promise.resolve();
    }
    this.t = tgt; for (let i = 0; i < 8; i++) await Promise.resolve();
  }
}

export function makeMockLs(init = {}) {
  const m = new Map(Object.entries(init));
  return {
    map: m,
    storage: { getItem: (k) => (m.has(k) ? m.get(k) : null), setItem: (k, v) => m.set(k, String(v)), removeItem: (k) => m.delete(k), clear: () => m.clear() },
    asyncStore: { async get(k) { return m.has(k) ? m.get(k) : null; }, async set(k, v) { m.set(k, v); }, async del(k) { m.delete(k); }, async clear() { m.clear(); } },
  };
}

export function makeWasmJsonCaller(wasmPath) {
  const mod = new WebAssembly.Module(fs.readFileSync(wasmPath));
  let exp = new WebAssembly.Instance(mod, {}).exports;
  const RECYCLE = 24 * 1024 * 1024;
  return (fnName, inBytes, cap = 524288) => {
    const bytes = typeof inBytes === "string" ? TE.encode(inBytes) : inBytes;
    if (exp.memory.buffer.byteLength >= RECYCLE || (bytes.length >= 262144 && exp.memory.buffer.byteLength >= 8 * 1024 * 1024)) exp = new WebAssembly.Instance(mod, {}).exports;
    const ip = exp.alien_wasm_alloc(Math.max(1, bytes.length));
    new Uint8Array(exp.memory.buffer, ip, bytes.length).set(bytes);
    let op = exp.alien_wasm_alloc(cap);
    try {
      let rc = Number(exp[fnName](ip, BigInt(bytes.length), op, BigInt(cap)));
      if (rc <= -2) { exp.alien_wasm_free(op, cap); cap = -rc - 1; op = exp.alien_wasm_alloc(cap); rc = Number(exp[fnName](ip, BigInt(bytes.length), op, BigInt(cap))); }
      if (rc <= 0) throw new Error(`${fnName} failed with rc=${rc}`);
      return JSON.parse(TD.decode(new Uint8Array(exp.memory.buffer, op, rc)));
    } finally {
      exp.alien_wasm_free(ip, Math.max(1, bytes.length)); exp.alien_wasm_free(op, cap);
      if (exp.memory.buffer.byteLength >= RECYCLE) exp = new WebAssembly.Instance(mod, {}).exports;
    }
  };
}

async function makeVaultWorker({ workerPath, wasmBytes, bootId = 7, workerInc = 1, authEpoch = 1, lockEpoch = 1, v2Cid }) {
  const prevSelf = globalThis.self, fakeSelf = { onmessage: null };
  const hadSelf = Object.hasOwn(globalThis, "self");
  const { port1, port2 } = new MessageChannel();
  const close = trackCleanup(() => {
    try { port1.close(); }
    finally {
      try { port2.close(); }
      finally { if (hadSelf) globalThis.self = prevSelf; else delete globalThis.self; }
    }
  });
  globalThis.self = fakeSelf;
  await import(pathToFileURL(workerPath).href + `?w=${Date.now()}_${Math.random()}`);
  const onMsgType = typeof fakeSelf.onmessage;
  const pending = new Map(); let seq = 1;
  port1.onmessage = (ev) => {
    const m = ev.data;
    if (m && m.type) { const fn = pending.get("init"); pending.delete("init"); fn?.(m); return; }
    const fn = pending.get(m.reqId); if (fn) { pending.delete(m.reqId); fn(m); }
  };
  const wait = (key, ms = 10000) => {
    let tm;
    const p = new Promise((res) => pending.set(key, res));
    const tp = new Promise((_, rej) => { tm = setTimeout(() => rej(new Error(`worker timeout: ${key}`)), ms); });
    return Promise.race([p, tp]).finally(() => { pending.delete(key); clearTimeout(tm); });
  };
  const initP = wait("init");
  const [initRes] = await Promise.all([initP, Promise.resolve().then(() => fakeSelf.onmessage({ data: { type: "INIT_VAULT_WORKER", port: port2, wasmBytes: new Uint8Array(wasmBytes), bootId, workerInc, authEpoch, lockEpoch, v2Cid } }))]);
  return {
    onMsgType, initRes,
    call: (op, extra = {}) => {
      const reqId = seq++;
      port1.postMessage({ ...extra, reqId, op, bootId, workerInc, authEpoch, lockEpoch });
      return wait(reqId);
    },
    close,
  };
}

const HELPERS = {
  fake_env: (o) => makeFakeEnv(o || {}),
  fake_doc: (o) => new FakeDoc(o?.charW ?? 7.5, o?.defW ?? 390, o?.defH ?? 844, Boolean(o?.clamp0)),
  vm_run: ({ code, ctx, filename = "vm.js" }) => { const c = vm.createContext(ctx); if (ctx.self === undefined) c.self = c; vm.runInContext(code, c, { filename }); return c; },
  fake_el: (o) => new FakeEl(o?.tag || "div", o?.doc || null),
  fake_clock: (o) => new FakeClock(o?.t ?? 1000),
  mock_ls: (o) => makeMockLs(o?.init || {}),
  mock_opfs: () => makeMockOpfs(),
  mock_idb: (o) => makeMockIdb(o || {}),
  wasm_json_caller: (o) => makeWasmJsonCaller(o.path),
  vault_worker: (o) => makeVaultWorker(o),
  static_server: async (o) => {
    const srv = await startStaticServer(o);
    const rawClose = srv.close;
    srv.close = trackCleanup(rawClose);
    return srv;
  },
  launch_chromium: async (o) => {
    const res = await tryLaunchChromium(o || {});
    if (res.available && res.browser) {
      const br = res.browser, rawClose = br.close.bind(br);
      br.close = trackCleanup(rawClose);
    }
    return res;
  },
  walk: (o) => walk(o.root),
  sine_i16: ({ len, offset = 0, freq, rate, amp }) => Int16Array.from({ length: len }, (_, i) => Math.round(amp * Math.sin((2 * Math.PI * freq * (offset + i)) / rate))),
  sine_f32: ({ len, offset = 0, freq, rate, amp }) => Float32Array.from({ length: len }, (_, i) => amp * Math.sin((2 * Math.PI * freq * (offset + i)) / rate)),
  big_jpeg: ({ len = 780 * 1024 } = {}) => {
    const b = new Uint8Array(len); b[0] = 0xff; b[1] = 0xd8; b[len - 2] = 0xff; b[len - 1] = 0xd9;
    for (let i = 2; i < len - 2; i += 4096) b[i] = (i >> 8) & 0xff;
    return b;
  },
  f32_pack_stats: ({ b64 }) => {
    const raw = Buffer.from(b64, "base64"), p0 = 44 + raw.readUInt32LE(20) + raw.readUInt32LE(24), n = Math.floor(raw.readUInt32LE(32) / 4);
    let negOdd = 0, posOdd = 0, sum = 0, sq = 0;
    for (let i = 0; i < n; i++) { const v = raw.readFloatLE(p0 + i * 4); sum += v; sq += v * v; if ((i & 1) === 1) { if (v < 0) negOdd++; else if (v > 0) posOdd++; } }
    const meanAll = sum / n; return { negOdd, posOdd, meanAll, stdAll: Math.sqrt(sq / n - meanAll * meanAll) };
  },
  deflate_raw_b64url: ({ data }) => zlib.deflateRawSync(typeof data === "string" ? Buffer.from(data, "utf8") : Buffer.from(data)).toString("base64url"),
  big_priors: ({ n = 2000 } = {}) => { const o = {}; for (let i = 0; i < n; i++) o[`w${String(n - i).padStart(4, "0")}`] = 0.5; return o; },
  scan_fb_nonbg: ({ fb, w = 640, x0 = 20, x1 = 380, y0 = 56, y1 = 130 }) => {
    for (let y = y0; y < y1; y++) for (let x = x0; x < x1; x++) { const i = (y * w + x) * 4; if (fb[i] !== 13 || fb[i + 1] !== 17 || fb[i + 2] !== 23) return { ax: x, ay: y }; }
    return { ax: -1, ay: -1 };
  },
  count_nz: ({ buf, step = 1 }) => { let n = 0; const u = buf instanceof Uint8Array ? buf : new Uint8Array(buf); for (let i = 0; i < u.length; i += step) if (u[i] !== 0) n++; return n; },
  mock_worker: ({ onInit, onPost, onTerm } = {}) => class {
    constructor(u) { this.url = String(u ?? ""); this.ls = new Map(); this.terminated = false; if (onInit) onInit(this, this.url); }
    addEventListener(t, f) { if (!this.ls.has(t)) this.ls.set(t, new Set()); this.ls.get(t).add(f); }
    removeEventListener(t, f) { this.ls.get(t)?.delete(f); }
    emit(t, e) { for (const f of [...(this.ls.get(t) || [])]) f(e); }
    postMessage(m) { if (onPost) onPost(m, this); }
    terminate() { this.terminated = true; if (onTerm) onTerm(this); }
  },
  mock_audio_ctors: ({ onAdd, onClose, onPost } = {}) => ({
    AudioContext: class {
      constructor() { this.state = "running"; this.destination = {}; this.audioWorklet = { addModule: async (u) => { if (onAdd) await onAdd(u); } }; }
      close() { this.state = "closed"; if (onClose) onClose(); return Promise.resolve(); }
    },
    AudioWorkletNode: class {
      constructor() { this.port = { postMessage: (m) => { if (onPost) onPost(m); } }; }
      connect() {}
      disconnect() {}
    },
  }),
  desktop_browser: (opts) => runDesktopBrowserGate(opts),
  dom_snap: ({ root, host, faults, want = "full" }) => {
    const base = { state: host.state, faults: faults.length, stackLen: host.rec.committed.stack.length, layersLen: host.rec.layers.length, surface: root.dataset.amSurface || "" };
    if (want === "meta") return base;
    const texts = [], btns = [], imgs = [], roles = [], icons = [];
    const visit = (e, bp) => {
      const role = e.getAttribute("role") || "";
      if (role.startsWith("chrome:")) roles.push(role);
      if (e.dataset.amIcon) icons.push(e.dataset.amIcon);
      if (e.tagName === "IMG") imgs.push({ src: e.attrs.get("src") || e.src || "", w: parseFloat(e.style.width || "0"), h: parseFloat(e.style.height || "0"), fit: e.style.objectFit || "", tf: e.style.transform || "" });
      if (e._text) texts.push(e._text);
      if (e.tagName === "BUTTON" && !bp) {
        const ps = e._text ? [e._text] : [];
        for (const ch of e.children) visit(ch, ps);
        const lb = e._text || ps.join("");
        if (!e._text && lb) texts.push(lb);
        btns.push({ t: lb, left: parseFloat(e.style.left || "0") });
      } else { if (bp && e._text) bp.push(e._text); for (const ch of e.children) visit(ch, bp); }
    };
    visit(root, null);
    return { ...base, texts, btns, imgs, roles, icons };
  },
  mock_audio_track: (o = {}) => {
    const tr = { kind: o.kind || "audio", readyState: "live", stoppedCount: 0, onended: null,
      stop() { tr.stoppedCount++; if (!o.refuseEnd) tr.readyState = "ended"; },
      simulateBrowserEnded() { tr.readyState = "ended"; tr.onended?.(); } };
    return tr;
  },
  mock_audio_ctx: (o = {}) => {
    let closeCalled = 0, resumeCalled = 0;
    const ctx = {
      sampleRate: o.sampleRate ?? 48000, state: o.initialState ?? "running",
      audioWorklet: { addModule: o.addModule || (async () => {}) },
      createMediaStreamSource: () => ({ connected: [], connect(d) { this.connected.push(d); }, disconnect() { this.connected = []; } }),
      resume() { resumeCalled++; if (o.resumeFn) return o.resumeFn(); ctx.state = "running"; return Promise.resolve(); },
      close() { closeCalled++; if (o.closeFn) return o.closeFn(); ctx.state = "closed"; return Promise.resolve(); },
      get closeCalled() { return closeCalled; }, get resumeCalled() { return resumeCalled; },
    };
    return ctx;
  },
  mock_worklet: ({ WorkletCreditController, credits = 4, epoch, suppressRetireAck = false, onRetire = null }) => {
    const ctrl = new WorkletCreditController(epoch, credits), posted = [];
    const node = {
      ctrl, postedToWorklet: posted, disconnect() {},
      port: {
        onmessage: null,
        postMessage(msg) {
          posted.push(msg);
          if (msg.type === "return_credit") {
            ctrl.releaseCredit(msg.epoch);
            if (ctrl.retiring && !ctrl.retiredAcked && ctrl.inFlight === 0 && !suppressRetireAck) {
              const ack = ctrl.completeWorkletRetire(); queueMicrotask(() => node.port.onmessage?.({ data: ack }));
            }
          } else if (msg.type === "retire") {
            ctrl.beginRetire();
            if (onRetire) onRetire(node, ctrl);
            else if (!suppressRetireAck && ctrl.inFlight === 0) {
              const ack = ctrl.completeWorkletRetire(); queueMicrotask(() => node.port.onmessage?.({ data: ack }));
            }
          }
        },
      },
      emitPcmBlock(i16) {
        if (!ctrl.tryConsumeCredit()) return false;
        node.port.onmessage?.({ data: { type: "pcm_block", epoch, pcm: i16.buffer.slice(0) } });
        return true;
      },
    };
    return node;
  },
};

function findScope(env, k) {
  let cur = env;
  while (cur && cur !== Object.prototype) {
    if (Object.prototype.hasOwnProperty.call(cur, k)) return cur;
    cur = Object.getPrototypeOf(cur);
  }
  return env;
}

function getPath(env, p, opt = false) {
  if (typeof p === "string") return p === "global" ? globalThis : env[p];
  let cur = (typeof p[0] === "object" && p[0] !== null) ? evalVal(p[0], env) : (p[0] === "global" ? globalThis : env[p[0]]);
  for (let i = 1; i < p.length; i++) {
    if (cur == null) { if (opt) return undefined; throw new TypeError(`Cannot read '${p[i]}' of ${cur} in ${JSON.stringify(p)}`); }
    const k = (typeof p[i] === "object" && p[i] !== null) ? evalVal(p[i], env) : p[i];
    cur = cur[k];
  }
  return cur;
}

function getCallable(env, ref) {
  if (typeof ref === "string") return { thisArg: undefined, fn: env[ref] };
  const parent = getPath(env, ref.slice(0, -1));
  const k = ref[ref.length - 1];
  return { thisArg: parent, fn: parent[(typeof k === "object" && k !== null) ? evalVal(k, env) : k] };
}

function evalVal(x, env) {
  if (x === null || typeof x !== "object") return x;
  if (Array.isArray(x)) return x.map((e) => evalVal(e, env));
  if ("$raw" in x) return x.$raw;
  if ("$r" in x) return getPath(env, x.$r, Boolean(x.$opt));
  if ("$b64" in x) return new Uint8Array(Buffer.from(String(evalVal(x.$b64, env)), "base64"));
  if ("$hex" in x) return new Uint8Array(Buffer.from(String(evalVal(x.$hex, env)), "hex"));
  if ("$u8" in x) return new Uint8Array(evalVal(x.$u8, env));
  if ("$i16" in x) return new Int16Array(evalVal(x.$i16, env));
  if ("$ab" in x) return toAb(evalVal(x.$ab, env));
  if ("$utf8" in x) return TE.encode(String(evalVal(x.$utf8, env)));
  if ("$hexof" in x) return Buffer.from(evalVal(x.$hexof, env)).toString("hex");
  if ("$b64of" in x) return Buffer.from(evalVal(x.$b64of, env)).toString("base64");
  if ("$utf8of" in x) return TD.decode(evalVal(x.$utf8of, env));
  if ("$json" in x) return JSON.stringify(evalVal(x.$json, env));
  if ("$canon" in x) { const v = evalVal(x.$canon, env); return JSON.stringify(v && typeof v === "object" && !Array.isArray(v) ? Object.fromEntries(Object.entries(v).sort()) : v); }
  if ("$fill" in x) { const [n, v] = evalVal(x.$fill, env); return new Array(n).fill(v); }
  if ("$parse" in x) return JSON.parse(String(evalVal(x.$parse, env)));
  if ("$bi" in x) return BigInt(evalVal(x.$bi, env));
  if ("$num" in x) return Number(evalVal(x.$num, env));
  if ("$str" in x) return String(evalVal(x.$str, env));
  if ("$bool" in x) return Boolean(evalVal(x.$bool, env));
  if ("$nan" in x) return Number.NaN;
  if ("$inf" in x) return x.$inf < 0 ? -Infinity : Infinity;
  if ("$undef" in x) return undefined;
  if ("$sym" in x) return Symbol(String(x.$sym));
  if ("$now" in x) return Date.now();
  if ("$sha256" in x) return crypto.createHash("sha256").update(evalVal(x.$sha256, env)).digest("hex");
  if ("$gz9" in x) return zlib.gzipSync(evalVal(x.$gz9, env), { level: 9 }).length;
  if ("$gz6" in x) return zlib.gzipSync(evalVal(x.$gz6, env), { level: 6 }).length;
  if ("$rep" in x) { const [s, n] = evalVal(x.$rep, env); return String(s).repeat(n); }
  if ("$cat" in x) return evalVal(x.$cat, env).map((v) => String(v ?? "")).join("");
  if ("$add" in x) { const [a, b] = evalVal(x.$add, env); return a + b; }
  if ("$sub" in x) { const [a, b] = evalVal(x.$sub, env); return a - b; }
  if ("$mul" in x) { const [a, b] = evalVal(x.$mul, env); return a * b; }
  if ("$div" in x) { const [a, b] = evalVal(x.$div, env); return a / b; }
  if ("$pow" in x) { const [a, b] = evalVal(x.$pow, env); return a ** b; }
  if ("$eq" in x) { const [a, b] = evalVal(x.$eq, env); return a === b; }
  if ("$ne" in x) { const [a, b] = evalVal(x.$ne, env); return a !== b; }
  if ("$lt" in x) { const [a, b] = evalVal(x.$lt, env); return a < b; }
  if ("$le" in x) { const [a, b] = evalVal(x.$le, env); return a <= b; }
  if ("$gt" in x) { const [a, b] = evalVal(x.$gt, env); return a > b; }
  if ("$ge" in x) { const [a, b] = evalVal(x.$ge, env); return a >= b; }
  if ("$and" in x) { let v = true; for (const e of x.$and) { v = evalVal(e, env); if (!v) return v; } return v; }
  if ("$or" in x) { let v = false; for (const e of x.$or) { v = evalVal(e, env); if (v) return v; } return v; }
  if ("$nullish" in x) return evalVal(x.$nullish[0], env) ?? evalVal(x.$nullish[1], env);
  if ("$not" in x) return !evalVal(x.$not, env);
  if ("$cond" in x) return evalVal(x.$cond[0], env) ? evalVal(x.$cond[1], env) : evalVal(x.$cond[2], env);
  if ("$typeof" in x) return typeof evalVal(x.$typeof, env);
  if ("$in" in x) { const [k, o] = evalVal(x.$in, env); return o != null && k in o; }
  if ("$instof" in x) return evalVal(x.$instof[0], env) instanceof evalVal(x.$instof[1], env);
  if ("$isNull" in x) return evalVal(x.$isNull, env) === null;
  if ("$isFrz" in x) return Object.isFrozen(evalVal(x.$isFrz, env));
  if ("$len" in x) { const v = evalVal(x.$len, env); return v == null ? 0 : (v.length ?? v.byteLength ?? v.size ?? 0); }
  if ("$keys" in x) return Object.keys(evalVal(x.$keys, env));
  if ("$entries" in x) { const v = evalVal(x.$entries, env); return v instanceof Map ? [...v.entries()] : Object.entries(v || {}); }
  if ("$pf" in x) { const v = parseFloat(String(evalVal(x.$pf, env) ?? "0")); return Number.isFinite(v) ? v : 0; }
  if ("$pi" in x) { const v = parseInt(String(evalVal(x.$pi, env) ?? "0"), 10); return Number.isFinite(v) ? v : 0; }
  if ("$rep1" in x) { const [s, a, b] = evalVal(x.$rep1, env); return String(s).replace(a, b); }
  if ("$repAll" in x) { const [s, a, b] = evalVal(x.$repAll, env); return String(s).replaceAll(a, b); }
  if ("$split" in x) { const [s, sep] = evalVal(x.$split, env); return String(s).split(sep); }
  if ("$uniq" in x) return [...new Set(evalVal(x.$uniq, env) || [])];
  if ("$mod" in x) { const [a, b] = evalVal(x.$mod, env); return a % b; }
  if ("$bitor" in x) { const [a, b] = evalVal(x.$bitor, env); return a | b; }
  if ("$bitand" in x) { const [a, b] = evalVal(x.$bitand, env); return a & b; }
  if ("$bitxor" in x) { const [a, b] = evalVal(x.$bitxor, env); return a ^ b; }
  if ("$shl" in x) { const [a, b] = evalVal(x.$shl, env); return a << b; }
  if ("$shr" in x) { const [a, b] = evalVal(x.$shr, env); return a >> b; }
  if ("$ushr" in x) { const [a, b] = evalVal(x.$ushr, env); return a >>> b; }
  if ("$floor" in x) return Math.floor(evalVal(x.$floor, env));
  if ("$isFin" in x) return Number.isFinite(evalVal(x.$isFin, env));
  if ("$toHex" in x) return Number(evalVal(x.$toHex, env)).toString(16);
  if ("$bufEq" in x) { const [a, b] = evalVal(x.$bufEq, env); return Boolean(a && b && Buffer.compare(Buffer.from(a), Buffer.from(b)) === 0); }
  if ("$findIdx" in x) { const [arr, vn, pred] = x.$findIdx; return (evalVal(arr, env) || []).findIndex((it, idx) => { const s = Object.create(env); s[vn] = it; s.$i = idx; return evalVal(pred, s); }); }
  if ("$fromEnt" in x) return Object.fromEntries(evalVal(x.$fromEnt, env) || []);
  if ("$spread" in x) return Object.fromEntries(x.$spread.flatMap((e) => Object.entries(evalVal(e, env) ?? {})));
  if ("$slice" in x) { const [a, s, e] = evalVal(x.$slice, env); return e === undefined ? a.slice(s) : a.slice(s, e); }
  if ("$includes" in x) { const [a, b] = evalVal(x.$includes, env); return Boolean(a?.includes?.(b)); }
  if ("$startsWith" in x) { const [a, b] = evalVal(x.$startsWith, env); return Boolean(String(a ?? "").startsWith(String(b))); }
  if ("$map" in x) { const [arr, vn, body] = x.$map; return (evalVal(arr, env) || []).map((it, idx) => { const s = Object.create(env); s[vn] = it; s.$i = idx; return evalVal(body, s); }); }
  if ("$filter" in x) { const [arr, vn, pred] = x.$filter; return (evalVal(arr, env) || []).filter((it, idx) => { const s = Object.create(env); s[vn] = it; s.$i = idx; return evalVal(pred, s); }); }
  if ("$find" in x) { const [arr, vn, pred] = x.$find; return (evalVal(arr, env) || []).find((it, idx) => { const s = Object.create(env); s[vn] = it; s.$i = idx; return evalVal(pred, s); }); }
  if ("$some" in x) { const [arr, vn, pred] = x.$some; return (evalVal(arr, env) || []).some((it, idx) => { const s = Object.create(env); s[vn] = it; s.$i = idx; return evalVal(pred, s); }); }
  if ("$obj" in x) { const o = {}; for (const [k, v] of x.$obj) Object.defineProperty(o, String(evalVal(k, env)), { value: evalVal(v, env), enumerable: true, writable: true, configurable: true }); return o; }
  if ("$bind" in x) { const { thisArg, fn } = getCallable(env, x.$bind); return fn.bind(thisArg); }
  if ("$push" in x) return (a) => { env[x.$push].push(a); };
  if ("$inc" in x) return () => { const sc = findScope(env, x.$inc); sc[x.$inc] = (sc[x.$inc] || 0) + 1; return sc[x.$inc]; };
  if ("$throw" in x) return () => { const e = new Error(String(x.$throw[0] || "err")); if (x.$throw[1]) e.name = x.$throw[1]; throw e; };
  if ("$invoke" in x) {
    const [target, key, args] = x.$invoke, o = evalVal(target, env), k = evalVal(key, env);
    const fn = k === undefined ? o : o[k];
    if (typeof fn !== "function") throw new TypeError(`not callable: ${JSON.stringify(target)} ${String(k)}`);
    return Reflect.apply(fn, k === undefined ? undefined : o, evalVal(args, env));
  }
  if ("$new" in x) { const [ctor, args] = x.$new; return Reflect.construct(evalVal(ctor, env), evalVal(args, env)); }
  if ("$class" in x) {
    const [ctor, methods] = evalVal(x.$class, env);
    for (const [k, value] of Object.entries(methods)) Object.defineProperty(ctor.prototype, k, { value, writable: true, configurable: true });
    return ctor;
  }
  if ("$arrayCat" in x) return evalVal(x.$arrayCat, env).flatMap((xs) => [...xs]);
  if ("$update" in x) {
    const [k, delta, prefix] = x.$update, sc = findScope(env, k), prev = sc[k];
    sc[k] += delta; return prefix ? sc[k] : prev;
  }
  if ("$propInc" in x) { const [o, k, delta] = evalVal(x.$propInc, env); return o[k] += delta; }
  if ("$assign" in x) { const [k, v] = x.$assign; return findScope(env, k)[k] = evalVal(v, env); }
  if ("$set" in x) { const [o, k, v] = evalVal(x.$set, env); return o[k] = v; }
  if ("$fn" in x) return makeCallback(x.$fn, env, false);
  if ("$afn" in x) return makeCallback(x.$afn, env, true);
  const o = {};
  for (const [k, v] of Object.entries(x)) {
    const rv = evalVal(v, env);
    if (k === "__proto__") Object.defineProperty(o, k, { value: rv, enumerable: true, writable: true, configurable: true });
    else o[k] = rv;
  }
  return o;
}

// Nonlocal flow belongs to the enclosing fixture callback, not its error handler.
class StepReturn { constructor(value) { this.value = value; } }
const stepBreak = Symbol("break"), stepContinue = Symbol("continue");
const isFlow = (e) => e instanceof StepReturn || e === stepBreak || e === stepContinue;
const stepError = (e) => String(e?.stack || e);
function makeCallback([argNames, body, ret, lexical = false, explicitAwait = false], env, async) {
  function scope(self, args) {
    const s = Object.create(env);
    if (!lexical) s.$this = self;
    s.$args = args;
    for (let i = 0; i < argNames.length; i++) s[argNames[i]] = args[i];
    return s;
  }
  if (async) return async function (...args) {
    const s = scope(this, args);
    try {
      if (explicitAwait) {
        const iter = mixedSteps(body || [], s);
        let step = iter.next();
        while (!step.done) {
          let value;
          try { value = await step.value; }
          catch (e) { step = iter.throw(e); continue; }
          step = iter.next(value);
        }
      } else if (body?.length) await execSteps(body, s, {});
    }
    catch (e) { if (e instanceof StepReturn) return e.value; throw e; }
    return evalVal(ret, s);
  };
  return function (...args) {
    const s = scope(this, args);
    try { if (body?.length) execSync(body, s, {}); }
    catch (e) { if (e instanceof StepReturn) return e.value; throw e; }
    return evalVal(ret, s);
  };
}

const mkTryErr = (e) => Object.defineProperty({ ok: false, err: String(e?.message || e), name: e?.name || "", isTypeError: e instanceof TypeError }, "raw", { value: e });

function execSync(steps, env, out) {
  for (const st of steps) {
    const op = st[0];
    if (op === "let") env[st[1]] = evalVal(st[2], env);
    else if (op === "mut") findScope(env, st[1])[st[1]] = evalVal(st[2], env);
    else if (op === "set") { const t = getPath(env, st[1]); t[evalVal(st[2], env)] = evalVal(st[3], env); }
    else if (op === "def_prop") { const t = getPath(env, st[1]); Object.defineProperty(t, evalVal(st[2], env), { configurable: true, value: evalVal(st[3], env) }); }
    else if (op === "del") { const t = getPath(env, st[1]); delete t[evalVal(st[2], env)]; }
    else if (op === "push") getPath(env, st[1]).push(evalVal(st[2], env));
    else if (op === "inc") { const sc = findScope(env, st[1]); sc[st[1]] = (sc[st[1]] || 0) + (st[2] ?? 1); }
    else if (op === "new") { const C = getPath(env, st[2]); env[st[1]] = new C(...evalVal(st[3] || [], env)); }
    else if (op === "call" || op === "start") { const { thisArg, fn } = getCallable(env, st[2]); const r = fn.apply(thisArg, evalVal(st[3] || [], env)); if (st[1]) env[st[1]] = r; }
    else if (op === "try") {
      try { const { thisArg, fn } = getCallable(env, st[2]); env[st[1]] = { ok: true, v: fn.apply(thisArg, evalVal(st[3] || [], env)) }; }
      catch (e) { env[st[1]] = mkTryErr(e); }
    } else if (op === "throw") { const e = new Error(String(evalVal(st[1], env))); if (st[2]) e.name = String(evalVal(st[2], env)); throw e; }
    else if (op === "throw_val") throw evalVal(st[1], env);
    else if (op === "if") { if (evalVal(st[1], env)) execSync(st[2], env, out); else if (st[3]) execSync(st[3], env, out); }
    else if (op === "each" || op === "for" || op === "while") {
      for (const [body, s] of loopSteps(st, env)) {
        try { execSync(body, s, out); }
        catch (e) { if (e === stepBreak) break; if (e !== stepContinue) throw e; }
      }
    } else if (op === "try_new") { try { const C = getPath(env, st[2]); env[st[1]] = { ok: true, v: new C(...evalVal(st[3] || [], env)) }; } catch (e) { env[st[1]] = mkTryErr(e); } }
    else if (op === "try_block") {
      try { execSync(st[1], env, out); }
      catch (e) {
        if (isFlow(e) || (!st[2] && !st[3]?.length)) throw e;
        if (st[2]) env[st[2]] = mkTryErr(e);
        if (st[3]?.length) execSync(st[3], env, out);
      } finally { if (st[4]?.length) execSync(st[4], env, out); }
    } else if (op === "sync") execSync(st[1], env, out);
    else if (op === "ignore") evalVal(st[1], env);
    else if (op === "return") throw new StepReturn(evalVal(st[1], env));
    else if (op === "break") throw stepBreak;
    else if (op === "continue") throw stepContinue;
    else if (op === "mk") env[st[1]] = HELPERS[st[2]](evalVal(st[3], env));
    else if (op === "resolve") getPath(env, st[1]).resolve(evalVal(st[2], env));
    else if (op === "reject") getPath(env, st[1]).reject(evalVal(st[2], env));
    else if (op === "out") out[evalVal(st[1], env)] = toJsonSafe(evalVal(st[2], env));
    else throw new Error(`sync unsupported op: ${op}`);
  }
}

function* loopSteps(st, env) {
  if (st[0] === "while") {
    while (evalVal(st[1], env)) yield [st[2], env];
  } else if (st[0] === "each") {
    for (const it of (evalVal(st[2], env) || [])) {
      const s = Object.create(env); s[st[1]] = it; yield [st[3], s];
    }
  } else {
    const end = evalVal(st[3], env);
    for (let i = evalVal(st[2], env); i < end; i++) {
      const s = Object.create(env); s[st[1]] = i; yield [st[4], s];
    }
  }
}

// Only an explicit await yields. Browser event and microtask order otherwise stays synchronous.
function* mixedSteps(steps, env, out = {}) {
  for (const st of steps) {
    const op = st[0];
    if (op === "await") {
      const value = yield evalVal(st[2], env);
      if (st[1]) env[st[1]] = value;
    } else if (op === "if") {
      yield* mixedSteps((evalVal(st[1], env) ? st[2] : st[3]) || [], env, out);
    } else if (op === "each" || op === "for" || op === "while") {
      for (const [body, s] of loopSteps(st, env)) {
        try { yield* mixedSteps(body, s, out); }
        catch (e) { if (e === stepBreak) break; if (e !== stepContinue) throw e; }
      }
    } else if (op === "try_block") {
      try { yield* mixedSteps(st[1], env, out); }
      catch (e) {
        if (isFlow(e) || (!st[2] && !st[3]?.length)) throw e;
        if (st[2]) env[st[2]] = mkTryErr(e);
        if (st[3]?.length) yield* mixedSteps(st[3], env, out);
      } finally { if (st[4]?.length) yield* mixedSteps(st[4], env, out); }
    } else execSync([st], env, out);
  }
}

async function execSteps(steps, env, out) {
  for (const st of steps) {
    const op = st[0];
    if (op === "imp") {
      const p = String(evalVal(st[2], env));
      const full = path.isAbsolute(p) ? p : path.resolve(REPO_ROOT, p);
      const q = st[3] ? String(evalVal(st[3], env)) : "";
      env[st[1]] = await import(pathToFileURL(full).href + q);
    } else if (op === "read") {
      const p = String(evalVal(st[2], env)), mode = st[3] || "bin";
      const full = path.isAbsolute(p) ? p : path.resolve(REPO_ROOT, p);
      env[st[1]] = mode === "utf8" ? fs.readFileSync(full, "utf8") : mode === "json" ? JSON.parse(fs.readFileSync(full, "utf8")) : new Uint8Array(fs.readFileSync(full));
    } else if (op === "write") {
      fs.writeFileSync(String(evalVal(st[1], env)), evalVal(st[2], env));
    } else if (op === "call") {
      const { thisArg, fn } = getCallable(env, st[2]);
      const r = await fn.apply(thisArg, evalVal(st[3] || [], env));
      if (st[1]) env[st[1]] = r;
    } else if (op === "try") {
      try { const { thisArg, fn } = getCallable(env, st[2]); env[st[1]] = { ok: true, v: await fn.apply(thisArg, evalVal(st[3] || [], env)) }; }
      catch (e) { env[st[1]] = mkTryErr(e); }
    } else if (op === "await") { const r = await evalVal(st[2], env); if (st[1]) env[st[1]] = r; }
    else if (op === "try_await") {
      try { env[st[1]] = { ok: true, v: await evalVal(st[2], env) }; }
      catch (e) { env[st[1]] = mkTryErr(e); }
    } else if (op === "all") { const r = await Promise.all(evalVal(st[2], env)); if (st[1]) env[st[1]] = r; }
    else if (op === "defer") { let resolve, reject; const promise = new Promise((r, j) => { resolve = r; reject = j; }); env[st[1]] = { promise, resolve, reject }; }
    else if (op === "sleep") await new Promise((r) => setTimeout(r, evalVal(st[1], env)));
    else if (op === "flush") { const n = evalVal(st[1], env) ?? 8; for (let i = 0; i < n; i++) await Promise.resolve(); }
    else if (op === "xor") {
      const b = Uint8Array.from(evalVal(st[2], env)), rawIdx = evalVal(st[3], env);
      const idx = rawIdx < 0 ? b.length + rawIdx : rawIdx;
      b[idx] ^= evalVal(st[4], env); env[st[1]] = b;
    } else if (op === "wasm_val") env[st[1]] = WebAssembly.validate(evalVal(st[2], env));
    else if (op === "wasm_mod") env[st[1]] = new WebAssembly.Module(evalVal(st[2], env));
    else if (op === "wasm_inst") {
      const src = evalVal(st[2], env), imps = evalVal(st[3] || {}, env);
      env[st[1]] = src instanceof WebAssembly.Module ? new WebAssembly.Instance(src, imps) : (await WebAssembly.instantiate(src, imps)).instance;
    } else if (op === "wasm_mem") env[st[1]] = new WebAssembly.Memory(evalVal(st[2], env));
    else if (op === "mk") env[st[1]] = await HELPERS[st[2]](evalVal(st[3], env));
    else if (op === "if") { if (evalVal(st[1], env)) await execSteps(st[2], env, out); else if (st[3]) await execSteps(st[3], env, out); }
    else if (op === "each" || op === "for" || op === "while") {
      for (const [body, s] of loopSteps(st, env)) {
        try { await execSteps(body, s, out); }
        catch (e) { if (e === stepBreak) break; if (e !== stepContinue) throw e; }
      }
    }
    else if (op === "try_block") {
      try { await execSteps(st[1], env, out); }
      catch (e) {
        if (isFlow(e) || (!st[2] && !st[3]?.length)) throw e;
        if (st[2]) env[st[2]] = mkTryErr(e);
        if (st[3]?.length) await execSteps(st[3], env, out);
      }
      finally { if (st[4]?.length) await execSteps(st[4], env, out); }
    } else if (op === "out_merge") Object.assign(out, toJsonSafe(evalVal(st[1], env)));
    else execSync([st], env, out);
  }
}

function toJsonSafe(v) {
  if (v === null || v === undefined || typeof v === "boolean" || typeof v === "number" || typeof v === "string") return v;
  if (typeof v === "bigint") return (v >= -9007199254740991n && v <= 9007199254740991n) ? Number(v) : String(v);
  if (v instanceof Uint8Array || ArrayBuffer.isView(v)) return Array.from(new Uint8Array(v.buffer, v.byteOffset, v.byteLength));
  if (Array.isArray(v)) return v.map(toJsonSafe);
  if (typeof v === "object") { const o = {}; for (const [k, val] of Object.entries(v)) if (val !== undefined) o[k] = toJsonSafe(val); return o; }
  return String(v);
}

async function flushWrite(stream, text) {
  await new Promise((resolve, reject) => stream.write(text, (err) => err ? reject(err) : resolve()));
}

async function runCleanups() {
  const fns = [..._cleanups];
  if (!fns.length) return;
  let tm;
  const timeout = new Promise((_, reject) => { tm = setTimeout(() => reject(new Error("bridge cleanup timed out")), 2000); });
  try {
    const settled = await Promise.race([Promise.allSettled(fns.map((f) => Promise.resolve().then(f))), timeout]);
    const errors = settled.filter((r) => r.status === "rejected").map((r) => r.reason);
    if (errors.length) throw new AggregateError(errors, "bridge cleanup failed");
  } finally { clearTimeout(tm); }
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  if (process.argv[2] === "--bun-only" && (typeof Bun !== "object" || typeof Bun.version !== "string")) process.exit(3);
  let exitCode = 0, outText = "", errText = "";
  try {
    const chunks = [];
    for await (const chunk of process.stdin) chunks.push(typeof chunk === "string" ? Buffer.from(chunk) : chunk);
    const raw = Buffer.concat(chunks).toString("utf8");
    const req = raw.trim() ? JSON.parse(raw) : null;
    if (req?.quit || req?.op === "quit") outText = '{"ok":true}';
    else if (req) {
    const rootEnv = { REPO_ROOT, argv: process.argv.slice(2), ENV: process.env, NODE_VERSION: process.version, NODE_MAJOR: parseInt(process.versions.node.split(".")[0], 10), Bun: typeof Bun === "object" ? Bun : null, process, console, Buffer, parseFloat, parseInt, resolveObjectURL, Uint8Array, Int16Array, Int32Array, Uint32Array, Float32Array, Float64Array, BigInt, BigInt64Array, BigUint64Array, ArrayBuffer, DataView, Blob, Map, Set, Promise, Object, Array, Number, String, Boolean, Symbol, Math, JSON, Date, Error, TypeError, RangeError, Event, Request, Response, ReadableStream, URL, URLSearchParams, WebAssembly, WebSocket: globalThis.WebSocket, AbortController, TextDecoder, TextEncoder, crypto: globalThis.crypto, fetch: globalThis.fetch, structuredClone, setTimeout, clearTimeout, setImmediate, queueMicrotask, performance, fs, path, pathToFileURL, vm, zlib, fakeSeg };
    const rootOut = {};
    if (req.init) await execSteps(req.init, rootEnv, rootOut);
    if (req.ops) {
      const res = {};
      for (const [k, steps] of Object.entries(req.ops)) {
        const subOut = {};
        await execSteps(steps, Object.create(rootEnv), subOut);
        res[k] = subOut;
      }
      outText = JSON.stringify(res);
    } else if (req.seq) {
      const res = [];
      for (const item of req.seq) {
        const subOut = {};
        try { await execSteps(item, rootEnv, subOut); }
        catch (e) { subOut.ok = false; subOut.err = String(e?.stack || e); }
        res.push(subOut);
      }
      outText = JSON.stringify(res);
    } else {
      if (req.steps) await execSteps(req.steps, rootEnv, rootOut);
      outText = JSON.stringify(rootOut);
    }
    }
  } catch (e) {
    exitCode = 1;
    errText = String(e?.stack || e) + "\n";
  } finally {
    try { await runCleanups(); }
    catch (e) {
      exitCode = 1;
      errText += stepError(e) + "\n";
      for (const cause of e.errors || []) errText += stepError(cause) + "\n";
    }
  }
  if (exitCode === 0) await flushWrite(process.stdout, outText);
  else await flushWrite(process.stderr, errText);
  process.exit(exitCode);
}
