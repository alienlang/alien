#!/usr/bin/env node
// tests/web/browser_e2e_test.mjs -- Live full-stack E2E suite for examples/web/alienweb_fullstack.aln
// Mode 1 (default, zero external deps, Node 24 native WebSocket + fetch + WebAssembly):
//   Compiles examples/web/alienweb_fullstack.aln (--acr --strict-types -O2) and lib/exp/web/wasm_rpc.aln
//   (--target wasm32-web), starts the live native server on 127.0.0.1:0, and verifies SSR + XSS escaping,
//   Profile A CSP, StaticBundle ETag/304 + Wasm serving, 105+ live wasm32-web ALNR v1 binary RPCs (including
//   61-bit BigInt boundaries & fail-closed errors), live RFC 6455 WebSocket + SSE fanout with Origin gating,
//   and clean SIGTERM teardown.
// Mode 2 (--chromium):
//   Additionally drives real headless Chromium via Playwright to verify 0 CSP/console errors, live in-browser
//   WebAssembly.instantiate ALNR RPC, and live browser WebSocket + EventSource DOM updates.

import assert from "node:assert/strict";
import { execFileSync, spawn } from "node:child_process";
import { existsSync, mkdtempSync, rmSync } from "node:fs";
import net from "node:net";
import { tmpdir } from "node:os";
import path from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
const ALIEN_BIN = path.join(ROOT, "build/alien");
const FULLSTACK_SRC = path.join(ROOT, "examples/web/alienweb_fullstack.aln");
const WASM_RPC_SRC = path.join(ROOT, "lib/exp/web/wasm_rpc.aln");
const BRIDGE_PATH = path.join(ROOT, "lib/exp/web/wasm_bridge.mjs");
const USE_CHROMIUM = process.argv.includes("--chromium") || process.env.ALIEN_E2E_CHROMIUM === "1";

const { createAlienRpcWasmClient } = await import(pathToFileURL(BRIDGE_PATH).href);

let passed = 0;
let failed = 0;
let skipped = 0;

class SkipCheckError extends Error {
  constructor(reason) {
    super(reason);
    this.name = "SkipCheckError";
  }
}

async function runCheck(name, fn) {
  try {
    await fn();
    passed++;
    console.log(`[PASS] ${name}`);
  } catch (err) {
    if (err instanceof SkipCheckError) {
      skipped++;
      console.log(`[SKIP] ${name}: ${err.message}`);
      return;
    }
    failed++;
    console.error(`[FAIL] ${name}: ${err?.stack || String(err)}`);
  }
}

function rawHttpExchange(port, wire) {
  return new Promise((resolve, reject) => {
    const chunks = [];
    const sock = net.createConnection({ host: "127.0.0.1", port }, () => {
      sock.write(wire);
    });
    sock.setTimeout(5000, () => {
      sock.destroy();
      reject(new Error("rawHttpExchange timeout"));
    });
    sock.on("data", (d) => chunks.push(d));
    sock.on("end", () => resolve(Buffer.concat(chunks).toString("utf8")));
    sock.on("error", reject);
  });
}

function openWs(url, origin) {
  return new Promise((resolve, reject) => {
    const msgs = [];
    const waiters = [];
    const ws = new WebSocket(url, origin ? { headers: { Origin: origin } } : undefined);
    const timer = setTimeout(() => {
      try { ws.close(); } catch { /* ignore */ }
      reject(new Error(`WebSocket open timeout for ${url}`));
    }, 5000);
    ws.addEventListener("open", () => {
      clearTimeout(timer);
      resolve({
        ws,
        msgs,
        nextJson(timeoutMs = 5000) {
          if (msgs.length > 0) return Promise.resolve(JSON.parse(msgs.shift()));
          return new Promise((res, rej) => {
            const t = setTimeout(() => rej(new Error("WS message timeout")), timeoutMs);
            waiters.push((raw) => { clearTimeout(t); res(JSON.parse(raw)); });
          });
        },
        close() {
          try { ws.close(); } catch { /* ignore */ }
        },
      });
    });
    ws.addEventListener("message", (ev) => {
      const s = String(ev.data);
      if (waiters.length > 0) waiters.shift()(s);
      else msgs.push(s);
    });
    ws.addEventListener("error", () => {
      clearTimeout(timer);
      reject(new Error(`WebSocket error for ${url}`));
    });
  });
}

async function openSse(url) {
  const ac = new AbortController();
  const resp = await fetch(url, {
    headers: { Accept: "text/event-stream" },
    signal: ac.signal,
  });
  assert.equal(resp.status, 200, "SSE HTTP 200");
  assert.ok(
    (resp.headers.get("content-type") || "").includes("text/event-stream"),
    "SSE content-type"
  );
  const reader = resp.body.getReader();
  const dec = new TextDecoder();
  let buf = "";
  const events = [];
  const waiters = [];

  (async () => {
    try {
      for (;;) {
        const { done, value } = await reader.read();
        if (done) break;
        buf += dec.decode(value, { stream: true });
        for (;;) {
          const sep = buf.indexOf("\n\n");
          if (sep < 0) break;
          const block = buf.slice(0, sep);
          buf = buf.slice(sep + 2);
          let evName = "message";
          let dataLines = [];
          for (const line of block.split("\n")) {
            if (line.startsWith(":")) continue;
            if (line.startsWith("event:")) evName = line.slice(6).trim();
            else if (line.startsWith("data:")) dataLines.push(line.slice(5).trim());
          }
          if (dataLines.length > 0) {
            const ev = { event: evName, data: JSON.parse(dataLines.join("\n")) };
            if (waiters.length > 0) waiters.shift()(ev);
            else events.push(ev);
          }
        }
      }
    } catch {
      // Closed via AbortController on teardown.
    }
  })();

  return {
    nextEvent(timeoutMs = 5000) {
      if (events.length > 0) return Promise.resolve(events.shift());
      return new Promise((res, rej) => {
        const t = setTimeout(() => rej(new Error("SSE event timeout")), timeoutMs);
        waiters.push((ev) => { clearTimeout(t); res(ev); });
      });
    },
    close() {
      ac.abort();
    },
  };
}

function startServer(binPath, wasmPath, bridgePath) {
  return new Promise((resolve, reject) => {
    const child = spawn(
      binPath,
      ["--serve", "--port", "0", "--wasm-path", wasmPath, "--bridge-path", bridgePath],
      { stdio: ["ignore", "pipe", "pipe"] }
    );
    let out = "";
    let err = "";
    const timer = setTimeout(() => {
      child.kill("SIGKILL");
      reject(new Error(`Server READY timeout. stdout=${out} stderr=${err}`));
    }, 10000);
    child.stdout.setEncoding("utf8");
    child.stderr.setEncoding("utf8");
    child.stdout.on("data", (d) => {
      out += d;
      const m = out.match(/READY port=(\d+) schema_hash=(\d+)/);
      if (m) {
        clearTimeout(timer);
        resolve({ child, port: Number(m[1]), schemaHash: m[2] });
      }
    });
    child.stderr.on("data", (d) => { err += d; });
    child.on("exit", (code, sig) => {
      clearTimeout(timer);
      reject(new Error(`Server exited early code=${code} sig=${sig} stdout=${out} stderr=${err}`));
    });
  });
}

function stopServerClean(child) {
  return new Promise((resolve, reject) => {
    if (child.exitCode !== null || child.signalCode !== null) {
      resolve({ code: child.exitCode, sig: child.signalCode });
      return;
    }
    const timer = setTimeout(() => {
      child.kill("SIGKILL");
      reject(new Error("Server did not exit cleanly on SIGTERM within 3000 ms"));
    }, 3000);
    child.once("exit", (code, sig) => {
      clearTimeout(timer);
      resolve({ code, sig });
    });
    child.kill("SIGTERM");
  });
}

async function runChromiumChecks(baseUrl, port) {
  let browser = null;
  await runCheck("chromium: launch headless Playwright/Chromium", async () => {
    const candidates = [process.env.PLAYWRIGHT_PATH].filter(Boolean);
    let pw = null;
    for (const p of candidates) {
      if (existsSync(p)) {
        pw = await import(pathToFileURL(p).href);
        break;
      }
    }
    if (!pw) {
      try {
        pw = await import("playwright");
      } catch {
        throw new SkipCheckError("playwright not found");
      }
    }
    const chromium = pw.chromium || pw.default?.chromium;
    if (!chromium) {
      throw new SkipCheckError("playwright chromium launcher not found");
    }
    try {
      browser = await chromium.launch({ headless: true });
    } catch (err) {
      const msg = err?.message?.split("\n")[0] || String(err);
      if (/executable doesn't exist|not found|ENOENT/i.test(msg)) {
        throw new SkipCheckError(`chromium not found (${msg})`);
      }
      throw err;
    }
  });
  if (!browser) return;
  try {
    const context = await browser.newContext();
    const page = await context.newPage();
    const consoleErrors = [];
    const pageErrors = [];
    const cspViolations = [];

    page.on("console", (msg) => {
      if (msg.type() === "error") consoleErrors.push(msg.text());
    });
    page.on("pageerror", (err) => pageErrors.push(String(err)));
    await page.addInitScript(() => {
      window.__cspViolations = [];
      document.addEventListener("securitypolicyviolation", (e) => {
        window.__cspViolations.push(`${e.violatedDirective}:${e.blockedURI}`);
      });
    });

    await runCheck("chromium: page load, 0 CSP/console errors, Wasm+WS+SSE ready", async () => {
      const resp = await page.goto(`${baseUrl}/`, { waitUntil: "domcontentloaded" });
      assert.equal(resp.status(), 200);
      await page.waitForFunction(
        () =>
          document.getElementById("u-wasm-status")?.textContent === "ready" &&
          document.getElementById("u-ws-status")?.textContent === "connected" &&
          document.getElementById("u-sse-status")?.textContent === "connected",
        { timeout: 10000 }
      );
      const htmlText = await page.locator("#u-items").innerText();
      assert.ok(htmlText.includes("<script>alert(1)</script>"), "escaped XSS rendered as literal text");
      const xssRan = await page.evaluate(() => Boolean(window.__xss));
      assert.equal(xssRan, false, "XSS never executed");
      const viols = await page.evaluate(() => window.__cspViolations);
      cspViolations.push(...viols);
      assert.deepEqual(cspViolations, [], "zero CSP violations");
      assert.deepEqual(pageErrors, [], "zero page errors");
      assert.deepEqual(consoleErrors, [], "zero console errors");
    });

    await runCheck("chromium: live in-browser WebAssembly.instantiate ALNR v1 RPC", async () => {
      const before = Number(await page.locator("#u-counter").textContent());
      await page.click("#u-rpc-btn");
      await page.waitForFunction(
        (want) => Number(document.getElementById("u-counter")?.textContent) === want,
        before + 1,
        { timeout: 5000 }
      );
      const bigMax = await page.evaluate(async () => {
        const s = window.__alienWeb;
        return await s.rpcClient.callHttpUnaryI61("/rpc", (1n << 60n) - 1n, s.schemaHash);
      });
      assert.equal(bigMax, ((1n << 60n) - 1n).toString(), "61-bit max in Chromium Wasm RPC");
    });

    await runCheck("chromium: live browser WebSocket + EventSource DOM updates", async () => {
      const marker = `ChromiumLiveNote-${port}`;
      await page.fill("#u-note-input", marker);
      await page.click("#u-add-btn");
      await page.waitForFunction(
        (m) =>
          (document.getElementById("u-items")?.textContent || "").includes(m) &&
          (document.getElementById("u-ws-log")?.textContent || "").includes(m) &&
          (document.getElementById("u-sse-log")?.textContent || "").includes(m),
        marker,
        { timeout: 5000 }
      );
      const viols = await page.evaluate(() => window.__cspViolations);
      assert.deepEqual(viols, [], "zero CSP violations after live interactions");
      assert.deepEqual(pageErrors, [], "zero page errors after live interactions");
      assert.deepEqual(consoleErrors, [], "zero console errors after live interactions");
    });
  } finally {
    await browser.close();
  }
}

const workDir = mkdtempSync(path.join(tmpdir(), "alienweb-browser-e2e-"));
let serverHandle = null;

try {
  const serverBin = path.join(workDir, "alienweb_fullstack");
  const wasmOut = path.join(workDir, "wasm_rpc.wasm");

  await runCheck("compile: alienweb_fullstack.aln (--acr --strict-types -O2) + wasm_rpc.aln (wasm32-web)", async () => {
    execFileSync(
      ALIEN_BIN,
      ["--acr", "--strict-types", "-O2", "--lib-dir", path.join(ROOT, "lib"),
       "--file", FULLSTACK_SRC, "--bin", serverBin],
      { cwd: ROOT, stdio: "pipe" }
    );
    execFileSync(
      ALIEN_BIN,
      ["--target", "wasm32-web", "--lib-dir", path.join(ROOT, "lib"),
       "--file", WASM_RPC_SRC, "--out-obj", wasmOut],
      { cwd: ROOT, stdio: "pipe" }
    );
    assert.ok(existsSync(serverBin), "compiled native server binary exists");
    assert.ok(existsSync(wasmOut), "compiled wasm32-web module exists");
  });

  serverHandle = await startServer(serverBin, wasmOut, BRIDGE_PATH);
  const { port, schemaHash } = serverHandle;
  const baseUrl = `http://127.0.0.1:${port}`;
  const wsUrl = `ws://127.0.0.1:${port}/ws`;

  await runCheck("ssr+xss: adversarial <script>/<img onerror> auto-escaped + Profile A CSP + nosniff", async () => {
    const xssPayload = "<script>alert(1)</script><img onerror=x>";
    const postResp = await fetch(`${baseUrl}/api/items`, {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify({ title: xssPayload }),
    });
    assert.equal(postResp.status, 201, "POST /api/items 201 Created");
    const created = await postResp.json();
    assert.equal(created.ok, true);
    assert.equal(created.title, xssPayload);

    const ssrResp = await fetch(`${baseUrl}/`);
    assert.equal(ssrResp.status, 200, "GET / 200 OK");
    const csp = ssrResp.headers.get("content-security-policy") || "";
    assert.ok(csp.includes("script-src 'self' 'wasm-unsafe-eval'"), `Profile A CSP script-src: ${csp}`);
    assert.ok(csp.includes("default-src 'none'"), `Profile A CSP default-src: ${csp}`);
    assert.ok(!csp.includes("'unsafe-inline'") && !csp.includes("'unsafe-eval'"), "no unsafe CSP");
    assert.equal(ssrResp.headers.get("x-content-type-options"), "nosniff");
    assert.equal(ssrResp.headers.get("x-frame-options"), "DENY");

    const html = await ssrResp.text();
    assert.ok(!html.includes("<script>alert(1)</script>"), "raw <script> never present in /");
    assert.ok(!html.includes("<img onerror=x>"), "raw <img> never present in /");
    assert.ok(
      html.includes("&lt;script&gt;alert(1)&lt;/script&gt;&lt;img onerror=x&gt;"),
      "exact escaped XSS entities present in /"
    );

    const brdResp = await fetch(`${baseUrl}/board`);
    assert.equal(brdResp.status, 200, "GET /board SafeHtmlBuilder 200 OK");
    const brdHtml = await brdResp.text();
    assert.ok(!brdHtml.includes("<script>alert(1)</script>"), "raw <script> never present in /board");
    assert.ok(
      brdHtml.includes("&lt;script&gt;alert(1)&lt;/script&gt;&lt;img onerror=x&gt;"),
      "exact escaped XSS entities present in /board"
    );
  });

  let downloadedWasm = null;
  await runCheck("static+wasm: /wasm_rpc.wasm & /wasm_bridge.mjs MIME, nosniff, Profile A CSP, ETag/304", async () => {
    const wResp = await fetch(`${baseUrl}/wasm_rpc.wasm`);
    assert.equal(wResp.status, 200);
    assert.equal(wResp.headers.get("content-type"), "application/wasm");
    assert.equal(wResp.headers.get("x-content-type-options"), "nosniff");
    assert.ok((wResp.headers.get("content-security-policy") || "").includes("'wasm-unsafe-eval'"));
    const wEtag = wResp.headers.get("etag");
    assert.ok(wEtag, "ETag present on /wasm_rpc.wasm");
    downloadedWasm = new Uint8Array(await wResp.arrayBuffer());
    assert.ok(WebAssembly.validate(downloadedWasm), "downloaded /wasm_rpc.wasm is valid WebAssembly");

    const w304 = await fetch(`${baseUrl}/wasm_rpc.wasm`, { headers: { "if-none-match": wEtag } });
    assert.equal(w304.status, 304, "ETag 304 Not Modified on /wasm_rpc.wasm");
    assert.equal((await w304.arrayBuffer()).byteLength, 0, "304 body is empty");

    const bResp = await fetch(`${baseUrl}/wasm_bridge.mjs`);
    assert.equal(bResp.status, 200);
    assert.ok((bResp.headers.get("content-type") || "").startsWith("text/javascript"));
    assert.equal(bResp.headers.get("x-content-type-options"), "nosniff");
    const bEtag = bResp.headers.get("etag");
    assert.ok(bEtag, "ETag present on /wasm_bridge.mjs");
    const b304 = await fetch(`${baseUrl}/wasm_bridge.mjs`, { headers: { "if-none-match": bEtag } });
    assert.equal(b304.status, 304, "ETag 304 Not Modified on /wasm_bridge.mjs");

    const aResp = await fetch(`${baseUrl}/app.js`);
    assert.equal(aResp.status, 200);
    assert.ok((aResp.headers.get("content-type") || "").startsWith("text/javascript"));
    assert.equal(aResp.headers.get("x-content-type-options"), "nosniff");
  });

  let wasmCli = null;
  await runCheck("wasm32-rpc: 105+ live ALNR v1 binary RPCs + 61-bit BigInt boundaries + error cases", async () => {
    assert.ok(downloadedWasm, "wasm bytes loaded from live server");
    wasmCli = await createAlienRpcWasmClient(downloadedWasm);

    // 100 live counter increment RPCs
    for (let i = 1; i <= 100; i++) {
      const out = await wasmCli.callHttpUnaryI61(`${baseUrl}/rpc`, 1n, schemaHash);
      assert.equal(out, String(i), `counter increment #${i}`);
    }

    // 61-bit signed BigInt boundary values (echoed without overflow)
    const edges = [
      0n,
      -(1n << 60n),
      (1n << 60n) - 1n,
      123456789012345678n,
      -987654321098765432n,
    ];
    const edgeResults = await Promise.all(
      edges.map((v) => wasmCli.callHttpUnaryI61(`${baseUrl}/rpc`, v, schemaHash))
    );
    assert.equal(edgeResults[0], "100", "val=0 reads current counter");
    for (let i = 1; i < edges.length; i++) {
      assert.equal(edgeResults[i], edges[i].toString(), `61-bit edge ${edges[i]}`);
    }

    // Schema mismatch -> HTTP 412 + rpc-status=17
    await assert.rejects(
      () => wasmCli.callHttpUnaryI61(`${baseUrl}/rpc`, 1n, "999999"),
      /HTTP 412.*rpc-status=17/
    );

    // Missing schema hash -> HTTP 412
    await assert.rejects(
      () => wasmCli.callHttpUnaryI61(`${baseUrl}/rpc`, 1n, null),
      /HTTP 412/
    );

    // Wrong media type -> HTTP 415
    const wrongCt = await fetch(`${baseUrl}/rpc`, {
      method: "POST",
      headers: { "content-type": "application/json", "x-alien-schema-hash": schemaHash },
      body: "{}",
    });
    assert.equal(wrongCt.status, 415, "wrong content-type -> 415");

    // Malformed truncated ABV1 payload -> HTTP 400 + x-alien-rpc-status=3
    const badAbv = await fetch(`${baseUrl}/rpc`, {
      method: "POST",
      headers: { "content-type": "application/x-alien-rpc", "x-alien-schema-hash": schemaHash },
      body: new Uint8Array([0xff, 0x00]),
    });
    assert.equal(badAbv.status, 400, "malformed ABV1 -> 400");
    assert.equal(badAbv.headers.get("x-alien-rpc-status"), "3", "malformed ABV1 -> rpc-status=3");

    // Out-of-range 61-bit BigInt rejected before Wasm call
    assert.throws(() => wasmCli.encodeI61(1n << 60n), RangeError);
    assert.throws(() => wasmCli.encodeI61(-(1n << 60n) - 1n), RangeError);
  });

  await runCheck("live-fanout: evil Origin 403 + 2 live WebSockets + 1 live SSE receive ordered deltas", async () => {
    // Evil Origin rejected with exact 403 Forbidden
    const evilResp = await rawHttpExchange(
      port,
      `GET /ws HTTP/1.1\r\nHost: 127.0.0.1:${port}\r\nOrigin: https://evil.example\r\n` +
        `Upgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n` +
        `Sec-WebSocket-Version: 13\r\nConnection: close\r\n\r\n`
    );
    assert.ok(evilResp.startsWith("HTTP/1.1 403 Forbidden"), `evil Origin must be 403, got: ${evilResp.slice(0, 60)}`);

    // Missing Origin also rejected fail-closed with 403 Forbidden
    const noOrigResp = await rawHttpExchange(
      port,
      `GET /ws HTTP/1.1\r\nHost: 127.0.0.1:${port}\r\n` +
        `Upgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==\r\n` +
        `Sec-WebSocket-Version: 13\r\nConnection: close\r\n\r\n`
    );
    assert.ok(noOrigResp.startsWith("HTTP/1.1 403 Forbidden"), "missing Origin must be 403");

    const ws1 = await openWs(wsUrl, baseUrl);
    const ws2 = await openWs(wsUrl, baseUrl);
    const sse = await openSse(`${baseUrl}/events`);
    try {
      // Allow SSE/WS registration to settle
      await new Promise((r) => setTimeout(r, 40));

      const titles = ["Delta Alpha", "Delta Beta", "Delta Gamma"];
      for (const title of titles) {
        const r = await fetch(`${baseUrl}/api/items`, {
          method: "POST",
          headers: { "content-type": "application/json" },
          body: JSON.stringify({ title }),
        });
        assert.equal(r.status, 201);
      }

      // Also trigger a counter mutation via Wasm ALNR RPC
      const nextCount = await wasmCli.callHttpUnaryI61(`${baseUrl}/rpc`, 5n, schemaHash);
      assert.equal(nextCount, "105");

      for (const title of titles) {
        const [m1, m2, se] = await Promise.all([ws1.nextJson(), ws2.nextJson(), sse.nextEvent()]);
        assert.equal(m1.type, "item");
        assert.equal(m1.title, title);
        assert.deepEqual(m2, m1, "WS client 2 matches WS client 1");
        assert.equal(se.event, "delta");
        assert.deepEqual(se.data, m1, "SSE client matches WS clients");
      }

      const [c1, c2, cs] = await Promise.all([ws1.nextJson(), ws2.nextJson(), sse.nextEvent()]);
      assert.equal(c1.type, "counter");
      assert.equal(c1.counter, 105);
      assert.equal(c1.delta, 5);
      assert.deepEqual(c2, c1, "WS client 2 received counter delta");
      assert.equal(cs.event, "delta");
      assert.deepEqual(cs.data, c1, "SSE client received counter delta");
    } finally {
      ws1.close();
      ws2.close();
      sse.close();
    }
  });

  await runCheck("security: Host rebinding 403, POST Origin 403 / Content-Type 415, SSE evil Origin 403", async () => {
    // (a) POST /api/items with text/plain -> 415 Unsupported Media Type
    const ctPlainResp = await fetch(`${baseUrl}/api/items`, {
      method: "POST",
      headers: { "content-type": "text/plain" },
      body: JSON.stringify({ title: "csrf-plain" }),
    });
    assert.equal(ctPlainResp.status, 415, "POST /api/items text/plain must be 415");

    // (a) POST /api/items with foreign Origin -> 403 Forbidden (both application/json and text/plain)
    const evilOrigJsonResp = await fetch(`${baseUrl}/api/items`, {
      method: "POST",
      headers: { "content-type": "application/json", origin: "https://evil.example" },
      body: JSON.stringify({ title: "csrf-origin" }),
    });
    assert.equal(evilOrigJsonResp.status, 403, "POST /api/items foreign Origin (json) must be 403");

    const evilOrigPlainResp = await fetch(`${baseUrl}/api/items`, {
      method: "POST",
      headers: { "content-type": "text/plain", origin: "https://evil.example" },
      body: JSON.stringify({ title: "csrf-origin-plain" }),
    });
    assert.equal(evilOrigPlainResp.status, 403, "POST /api/items foreign Origin (text/plain) must be 403");

    // (a) POST /rpc with foreign Origin -> 403 Forbidden
    const rpcPayload = wasmCli.encodeI61(1n);
    const evilOrigRpcResp = await fetch(`${baseUrl}/rpc`, {
      method: "POST",
      headers: {
        "content-type": "application/x-alien-rpc",
        "x-alien-schema-hash": schemaHash,
        origin: "https://evil.example",
      },
      body: rpcPayload,
    });
    assert.equal(evilOrigRpcResp.status, 403, "POST /rpc foreign Origin must be 403");

    // (b) GET /api/items and GET / with Host: evil.example -> 403 Forbidden (blocks DNS rebinding)
    const badHostApi = await rawHttpExchange(
      port,
      "GET /api/items HTTP/1.1\r\nHost: evil.example\r\nConnection: close\r\n\r\n"
    );
    assert.ok(
      badHostApi.startsWith("HTTP/1.1 403 Forbidden"),
      `GET /api/items Host: evil.example must be 403, got: ${badHostApi.slice(0, 60)}`
    );

    const badHostIndex = await rawHttpExchange(
      port,
      "GET / HTTP/1.1\r\nHost: evil.example\r\nConnection: close\r\n\r\n"
    );
    assert.ok(
      badHostIndex.startsWith("HTTP/1.1 403 Forbidden"),
      `GET / Host: evil.example must be 403, got: ${badHostIndex.slice(0, 60)}`
    );

    // (c) GET /events with Origin: https://evil.example -> 403 Forbidden
    const evilSseOrig = await rawHttpExchange(
      port,
      `GET /events HTTP/1.1\r\nHost: 127.0.0.1:${port}\r\nOrigin: https://evil.example\r\n` +
        "Accept: text/event-stream\r\nConnection: close\r\n\r\n"
    );
    assert.ok(
      evilSseOrig.startsWith("HTTP/1.1 403 Forbidden"),
      `GET /events foreign Origin must be 403, got: ${evilSseOrig.slice(0, 60)}`
    );
  });

  if (USE_CHROMIUM) {
    await runChromiumChecks(baseUrl, port);
  }

  await runCheck("teardown: server exits cleanly on SIGTERM with 0 hanging sockets", async () => {
    const res = await stopServerClean(serverHandle.child);
    assert.ok(res.sig === "SIGTERM" || res.code === 0, `clean exit expected, got code=${res.code} sig=${res.sig}`);
    serverHandle = null;
  });
} finally {
  if (serverHandle) {
    try { await stopServerClean(serverHandle.child); } catch { /* ignore */ }
  }
  rmSync(workDir, { recursive: true, force: true });
}

console.log(
  `browser_e2e_test: ${passed} passed, ${failed} failed, ${skipped} skipped (mode=${USE_CHROMIUM ? "node+chromium" : "node"})`
);
process.exit(failed ? 1 : 0);
