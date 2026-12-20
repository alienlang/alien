// tests/web/browser_e2e_shim.mjs -- Thin Node V8 Wasm32/WS/SSE/Playwright bridge for tests/web/browser_e2e_test.aln.
import { existsSync, readFileSync } from "node:fs";
import { pathToFileURL } from "node:url";

const [, , bridgePath, wasmPath] = process.argv;
const { createAlienRpcWasmClient } = await import(pathToFileURL(bridgePath).href);
const wasmBytes = new Uint8Array(readFileSync(wasmPath));

function openWs(url, origin) {
  return new Promise((resolve, reject) => {
    const msgs = [], waiters = [];
    const ws = new WebSocket(url, origin ? { headers: { Origin: origin } } : undefined);
    const t = setTimeout(() => { try { ws.close(); } catch {} reject(new Error("ws open timeout")); }, 5000);
    ws.addEventListener("open", () => {
      clearTimeout(t);
      resolve({
        async nextJson() {
          if (msgs.length) return JSON.parse(msgs.shift());
          const raw = await new Promise((res, rej) => {
            const tm = setTimeout(() => rej(new Error("ws msg timeout")), 5000);
            waiters.push((s) => { clearTimeout(tm); res(s); });
          });
          return JSON.parse(raw);
        },
        close() { try { ws.close(); } catch {} },
      });
    });
    ws.addEventListener("message", (ev) => {
      const s = String(ev.data);
      if (waiters.length) waiters.shift()(s); else msgs.push(s);
    });
    ws.addEventListener("error", () => { clearTimeout(t); reject(new Error("ws error")); });
  });
}

async function openSse(url) {
  const ac = new AbortController();
  const resp = await fetch(url, { headers: { Accept: "text/event-stream" }, signal: ac.signal });
  const events = [], waiters = [];
  const reader = resp.body.getReader(), dec = new TextDecoder();
  let buf = "";
  (async () => {
    try {
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        buf += dec.decode(value, { stream: true });
        for (;;) {
          const sep = buf.indexOf("\n\n");
          if (sep < 0) break;
          const blk = buf.slice(0, sep); buf = buf.slice(sep + 2);
          let evName = "message"; const dl = [];
          for (const ln of blk.split("\n")) {
            if (ln.startsWith(":")) continue;
            if (ln.startsWith("event:")) evName = ln.slice(6).trim();
            else if (ln.startsWith("data:")) dl.push(ln.slice(5).trim());
          }
          if (dl.length) {
            const ev = { event: evName, data: JSON.parse(dl.join("\n")) };
            if (waiters.length) waiters.shift()(ev); else events.push(ev);
          }
        }
      }
    } catch {}
  })();
  return {
    status: resp.status, ct: resp.headers.get("content-type") || "",
    nextEvent() {
      if (events.length) return Promise.resolve(events.shift());
      return new Promise((res, rej) => {
        const tm = setTimeout(() => rej(new Error("sse timeout")), 5000);
        waiters.push((ev) => { clearTimeout(tm); res(ev); });
      });
    },
    close() { ac.abort(); },
  };
}

async function runChromium(baseUrl, port) {
  let pw = null;
  if (process.env.PLAYWRIGHT_PATH && existsSync(process.env.PLAYWRIGHT_PATH)) {
    pw = await import(pathToFileURL(process.env.PLAYWRIGHT_PATH).href);
  } else {
    try { pw = await import("playwright"); } catch { return { skipped: true, reason: "playwright not found" }; }
  }
  const chromium = pw.chromium || pw.default?.chromium;
  if (!chromium) return { skipped: true, reason: "playwright chromium launcher not found" };
  let browser;
  try { browser = await chromium.launch({ headless: true }); } catch (err) {
    const m = err?.message?.split("\n")[0] || String(err);
    if (/executable doesn't exist|not found|ENOENT/i.test(m)) return { skipped: true, reason: `chromium not found (${m})` };
    throw err;
  }
  try {
    const page = await (await browser.newContext()).newPage();
    const consoleErrors = [], pageErrors = [];
    page.on("console", (m) => { if (m.type() === "error") consoleErrors.push(m.text()); });
    page.on("pageerror", (e) => pageErrors.push(String(e)));
    await page.addInitScript(() => {
      window.__cspViolations = [];
      document.addEventListener("securitypolicyviolation", (e) => window.__cspViolations.push(`${e.violatedDirective}:${e.blockedURI}`));
    });
    const resp = await page.goto(`${baseUrl}/`, { waitUntil: "domcontentloaded" });
    await page.waitForFunction(() =>
      document.getElementById("u-wasm-status")?.textContent === "ready" &&
      document.getElementById("u-ws-status")?.textContent === "connected" &&
      document.getElementById("u-sse-status")?.textContent === "connected", { timeout: 10000 });
    const itemsText = await page.locator("#u-items").innerText();
    const xssRan = await page.evaluate(() => Boolean(window.__xss));
    const loadCsp = await page.evaluate(() => [...window.__cspViolations]);
    const loadPageErrs = [...pageErrors], loadConsErrs = [...consoleErrors];
    const before = Number(await page.locator("#u-counter").textContent());
    await page.click("#u-rpc-btn");
    await page.waitForFunction((w) => Number(document.getElementById("u-counter")?.textContent) === w, before + 1, { timeout: 5000 });
    const after = Number(await page.locator("#u-counter").textContent());
    const bigMax = await page.evaluate(async () => window.__alienWeb.rpcClient.callHttpUnaryI61("/rpc", (1n << 60n) - 1n, window.__alienWeb.schemaHash));
    const marker = `ChromiumLiveNote-${port}`;
    await page.fill("#u-note-input", marker);
    await page.click("#u-add-btn");
    await page.waitForFunction((m) =>
      (document.getElementById("u-items")?.textContent || "").includes(m) &&
      (document.getElementById("u-ws-log")?.textContent || "").includes(m) &&
      (document.getElementById("u-sse-log")?.textContent || "").includes(m), marker, { timeout: 5000 });
    return {
      skipped: false, status: resp.status(), itemsText, xssRan, loadCsp, loadPageErrs, loadConsErrs,
      before, after, bigMax, postCsp: await page.evaluate(() => [...window.__cspViolations]),
      postPageErrs: pageErrors, postConsErrs: consoleErrors,
    };
  } finally { await browser.close(); }
}

const cli = await createAlienRpcWasmClient(wasmBytes);
const out = [];
try {
  for (const c of JSON.parse(readFileSync(0, "utf8"))) {
    try {
      if (c.op === "validate") out.push({ ok: true, valid: WebAssembly.validate(wasmBytes), oneHex: Buffer.from(cli.encodeI61(1n)).toString("hex") });
      else if (c.op === "rpc_suite") {
        const incs = [];
        for (let i = 1; i <= c.count; i++) incs.push(await cli.callHttpUnaryI61(c.url, 1n, c.hash));
        const edges = await Promise.all(c.edges.map((v) => cli.callHttpUnaryI61(c.url, BigInt(v), c.hash)));
        const tryCall = async (h) => { try { return { ok: true, v: await cli.callHttpUnaryI61(c.url, 1n, h) }; } catch (e) { return { ok: false, err: String(e.message || e) }; } };
        const tryEnc = (v) => { try { cli.encodeI61(BigInt(v)); return { ok: true }; } catch (e) { return { ok: false, name: e?.name || "", isRangeError: e instanceof RangeError }; } };
        out.push({ ok: true, incs, edges, badHash: await tryCall("999999"), nullHash: await tryCall(null), oobHi: tryEnc(c.oobHi), oobLo: tryEnc(c.oobLo) });
      } else if (c.op === "fanout") {
        let ws1 = null, ws2 = null, sse = null;
        try {
          ws1 = await openWs(c.wsUrl, c.baseUrl);
          ws2 = await openWs(c.wsUrl, c.baseUrl);
          sse = await openSse(`${c.baseUrl}/events`);
          await new Promise((r) => setTimeout(r, 40));
          const postStatuses = [];
          for (const title of c.titles) {
            const r = await fetch(`${c.baseUrl}/api/items`, { method: "POST", headers: { "content-type": "application/json" }, body: JSON.stringify({ title }) });
            postStatuses.push(r.status);
          }
          const rpcCount = await cli.callHttpUnaryI61(`${c.baseUrl}/rpc`, BigInt(c.delta), c.hash);
          const ws1Msgs = [], ws2Msgs = [], sseEvs = [];
          for (let i = 0; i < c.titles.length + 1; i++) {
            const [m1, m2, se] = await Promise.all([ws1.nextJson(), ws2.nextJson(), sse.nextEvent()]);
            ws1Msgs.push(m1); ws2Msgs.push(m2); sseEvs.push(se);
          }
          out.push({ ok: true, sseStatus: sse.status, sseCt: sse.ct, postStatuses, rpcCount, ws1: ws1Msgs, ws2: ws2Msgs, sse: sseEvs });
        } finally { ws1?.close(); ws2?.close(); sse?.close(); }
      } else if (c.op === "chromium") out.push({ ok: true, ...(await runChromium(c.baseUrl, c.port)) });
    } catch (e) { out.push({ ok: false, err: String(e?.stack || e) }); }
  }
} finally { cli.close(); }
process.stdout.write(JSON.stringify(out));
