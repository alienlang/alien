// Proxy-race regressions for the AlienBrowser web shell, run by tests/browser/run_browser_tests.aln (gate 6).
// raceProxyAttempts must keep the page the user is already reading: once one gateway's stream has rendered a
// partial, a sibling that finishes first (Jina reader mode against raw HTML, or the reverse) cannot replace it,
// and is used only if the claimed stream then fails.
import assert from "node:assert/strict";
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import zlib from "node:zlib";
import { pathToFileURL } from "node:url";
import { execFileSync } from "node:child_process";
import {
  hasLiveFrame,
  homeHtml,
  isUnknownControlReply,
  raceProxyAttempts,
  readBoundedBytes,
  rekeyFormValsForGen,
  resetFieldForNewHtml,
  resolveFollowHref,
  AlienWasm,
  decodeImageViaMediaWasm,
  isInlineMediaDataUri,
  putImageRgbaOnWasm,
  tryCompileAndValidateWebWasm,
  tryCompileAndValidateMediaWasm,
  tryCompileAndValidateJsWasm,
  REQUIRED_WEB_EXPORTS,
  REQUIRED_MEDIA_EXPORTS,
  REQUIRED_JS_EXPORTS,
  stripChromeBidi,
  canDispatchPageInput,
  validateWasmMemoryCeiling,
  atomicHostCommitFrame,
  decodeImageViaImgdecWasm,
  extractInlineMediaViaImgdecWasm,
} from "../../examples/alien_browser/web/browser_demo.mjs";

const TE = new TextEncoder();
const TD = new TextDecoder();

const tick = () => new Promise((r) => setTimeout(r, 0));

// Scripted attempts: each exposes partial(), ok(page) and fail(err) to drive the race step by step.
function scripted(names) {
  const ctl = {};
  const attempts = names.map((name) => ({ name }));
  const start = (a, signal, emit) => new Promise((resolve, reject) => {
    ctl[a.name] = { partial: (html) => emit && emit({ html, via: a.name }), ok: resolve, fail: reject, signal };
  });
  return { attempts, start, ctl };
}

async function claimedStreamWins() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const shown = [];
  const p = raceProxyAttempts(attempts, start, (info) => shown.push(info.via), null);
  ctl.raw.partial("<p>raw page, first chunk");
  ctl.jina.partial("reader mode");
  ctl.jina.ok({ html: "reader mode page", via: "jina" });
  await tick();
  ctl.raw.ok({ html: "<p>raw page</p>", via: "raw" });
  const res = await p;
  assert.equal(res.via, "raw", "the stream on screen finishes the load");
  assert.deepEqual(shown, ["raw"], "the sibling's partials never reach the screen");
  assert.ok(ctl.jina.signal.aborted && ctl.raw.signal.aborted, "every attempt is aborted once settled");
}

async function heldResultAfterClaimedFailure() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const p = raceProxyAttempts(attempts, start, () => {}, null);
  ctl.raw.partial("<p>partial");
  ctl.jina.ok({ html: "reader page", via: "jina" });
  await tick();
  ctl.raw.fail(new Error("stream reset"));
  assert.equal((await p).via, "jina", "the held sibling result completes the load");
}

async function reclaimAfterFailure() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const shown = [];
  const p = raceProxyAttempts(attempts, start, (info) => shown.push(info.via), null);
  ctl.raw.partial("<p>partial");
  ctl.raw.fail(new Error("stream reset"));
  await tick();
  ctl.jina.partial("reader partial");
  ctl.jina.ok({ html: "reader page", via: "jina" });
  assert.equal((await p).via, "jina");
  assert.deepEqual(shown, ["raw", "jina"], "a fresh stream claims the screen after the first one died");
}

async function firstFinisherWithoutPartials() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const p = raceProxyAttempts(attempts, start, () => {}, null);
  ctl.jina.ok({ via: "jina" });
  ctl.raw.ok({ via: "raw" });
  assert.equal((await p).via, "jina");
}

async function allFailAndAbort() {
  const { attempts, start, ctl } = scripted(["raw", "jina"]);
  const p = raceProxyAttempts(attempts, start, () => {}, null, new Error("direct blocked"));
  ctl.raw.fail(new Error("raw 429"));
  ctl.jina.fail(new Error("reader timeout"));
  await assert.rejects(p, /reader timeout/);
  const s2 = scripted(["raw", "jina"]);
  const parent = new AbortController();
  const p2 = raceProxyAttempts(s2.attempts, s2.start, () => {}, parent.signal);
  parent.abort();
  await assert.rejects(p2, (e) => e.name === "AbortError");
  assert.ok(s2.ctl.raw.signal.aborted && s2.ctl.jina.signal.aborted);
}

// Real runtime tests for H2 (remote -> aml: guard), H4 (live frame overlay guard), and H5 (streaming byte cap).
async function boundedSubresourceStream() {
  const u8 = (n, v = 1) => new Uint8Array(n).fill(v);
  function streamResp(chunks, { infinite = false, chunkBytes = 65536 } = {}) {
    const st = { pulls: 0, canceled: false };
    let i = 0;
    const body = new ReadableStream({
      pull(ctl) {
        st.pulls++;
        if (infinite) { ctl.enqueue(new Uint8Array(chunkBytes).fill(65)); return; }
        if (i < chunks.length) ctl.enqueue(chunks[i++]); else ctl.close();
      },
      cancel() { st.canceled = true; },
    }, { highWaterMark: 0 });
    return { resp: { body, arrayBuffer: async () => { throw new Error("arrayBuffer must not be used"); } }, st };
  }
  // Exact cap multi-chunk concatenation.
  {
    const { resp, st } = streamResp([u8(10, 1), u8(20, 2), u8(30, 3)]);
    const out = await readBoundedBytes(resp, 60);
    assert.equal(out.length, 60);
    assert.equal(out[0], 1);
    assert.equal(out[10], 2);
    assert.equal(out[59], 3);
    assert.equal(st.canceled, false);
  }
  // Over-cap chunked stream throws and cancels immediately.
  {
    const { resp, st } = streamResp([u8(40), u8(40), u8(40)]);
    await assert.rejects(() => readBoundedBytes(resp, 60), /too large/);
    assert.equal(st.canceled, true);
    assert.ok(st.pulls <= 3);
  }
  // Infinite 64 KiB stream against 1 MiB cap halts in <= 18 pulls and cancels.
  {
    const { resp, st } = streamResp([], { infinite: true });
    await assert.rejects(() => readBoundedBytes(resp, 1024 * 1024), /too large/);
    assert.equal(st.canceled, true);
    assert.ok(st.pulls <= 18);
  }
  // Empty stream and oversized buffered fallback reject cleanly.
  {
    const { resp } = streamResp([]);
    await assert.rejects(() => readBoundedBytes(resp, 10), /bad size/);
    await assert.rejects(() => readBoundedBytes({ body: null, arrayBuffer: async () => new ArrayBuffer(11) }, 10), /bad size/);
  }
}

async function overlayAndAmlFollowGuards() {
  // H4: overlay redraw requires W.frame.ptr > 0 (never legacy undefined W.framePtr).
  assert.equal(hasLiveFrame(true, { kind: "html" }, { frame: { ptr: 4096 } }), true);
  assert.equal(hasLiveFrame(true, { kind: "html" }, { frame: { ptr: 0 } }), false);
  assert.equal(hasLiveFrame(true, { kind: "html" }, { framePtr: 4096 }), false);
  assert.equal(hasLiveFrame(false, { kind: "html" }, { frame: { ptr: 4096 } }), false);
  assert.equal(hasLiveFrame(true, null, { frame: { ptr: 4096 } }), false);

  // H2: remote pages cannot follow aml: links; aml: pages can.
  assert.equal(resolveFollowHref("aml://home", "https://evil.example/p"), null);
  assert.equal(resolveFollowHref("AML://HOME", "https://evil.example/p"), null);
  assert.equal(resolveFollowHref("aml://html-js-demo", "http://evil.example/p"), null);
  assert.equal(resolveFollowHref("aml://html-js-demo", "aml://home"), "aml://html-js-demo");
  assert.equal(resolveFollowHref("/next", "https://ok.example/a"), "https://ok.example/next");
}

// HIGH-1 shell guard: re-rendering new HTML closes any active password overlay without committing and clears formVals.
async function streamingFieldResetAndUnknownControl() {
  const el = { value: "hunter2-SECRET" };
  const st = {
    renderedSrc: "<form><input name='user'><input type='password' name='pw'></form>",
    field: { ctl: "n:1:798", kind: "password", el },
    formVals: { "n:1:778": "alice" },
  };
  const closes = [];
  const closeFn = (commit) => {
    closes.push(commit);
    if (!commit || st.field.kind === "password") st.field.el.value = "";
    st.field = null;
  };
  // Same HTML is a no-op.
  assert.equal(resetFieldForNewHtml(st, st.renderedSrc, closeFn), false);
  assert.equal(closes.length, 0);
  assert.equal(st.field.ctl, "n:1:798");
  assert.equal(st.formVals["n:1:778"], "alice");

  // New HTML (e.g. final streamed document with <script src> restored) closes without committing & clears password + formVals.
  const finalHtml = "<head><script src='/app.js'></script></head>" + st.renderedSrc;
  assert.equal(resetFieldForNewHtml(st, finalHtml, closeFn), true);
  assert.deepEqual(closes, [false]);
  assert.equal(st.field, null);
  assert.equal(el.value, "");
  assert.deepEqual(st.formVals, {});
  assert.equal(st.renderedSrc, finalHtml);

  // Stale handle reply detection.
  assert.equal(isUnknownControlReply({ ok: false, error: "unknown control" }), true);
  assert.equal(isUnknownControlReply({ ok: true, action: "update" }), false);
  assert.equal(isUnknownControlReply({ ok: false, error: "form action blocked by URL policy" }), false);
  assert.equal(isUnknownControlReply(null), false);

  // Re-keying saved non-password form values across identical-document restores (back/forward, tab switch, recycle).
  assert.deepEqual(
    rekeyFormValsForGen({ "n:13:798": "alice", "n:13:804": "1", "__details:n:13:808": "open", "p:13:810": "secret", "pw": "spoof" }, 15),
    { "n:15:798": "alice", "n:15:804": "1", "__details:n:15:808": "open" },
  );
  assert.deepEqual(rekeyFormValsForGen({ "n:2:10": "x" }, 1), { "n:1:10": "x" });
  assert.deepEqual(rekeyFormValsForGen({ "n:2:10": "x" }, -1), {});
  assert.deepEqual(rekeyFormValsForGen({ "n:2:10": "x" }, null), {});
}

function resolveSplitWasms() {
  let webPath = process.env.ALIEN_WEB_WASM || "examples/alien_browser/web/alien_browser_web.wasm";
  let imgdecPath = process.env.ALIEN_IMGDEC_WASM || "examples/alien_browser/web/alien_browser_imgdec.wasm";
  let mediaPath = process.env.ALIEN_MEDIA_WASM || "examples/alien_browser/web/alien_browser_media.wasm";
  let fullPath = process.env.ALIEN_FULL_WASM || "examples/alien_browser/web/alien_browser.wasm";
  let tmpDir = null;
  if (!fs.existsSync(webPath) || !fs.existsSync(imgdecPath) || !fs.existsSync(mediaPath) || !fs.existsSync(fullPath)) {
    tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "ab-race-wasm-"));
    if (!fs.existsSync(webPath)) {
      webPath = path.join(tmpDir, "ab_web.wasm");
      execFileSync("./build/alien", [
        "--target", "wasm32-web", "-O1", "--wasm-strip", "--wasm-compact", "--wasm-no-eh", "--wasm-no-tail-call", "--lib-dir", "lib",
        "--file", "examples/alien_browser/browser_wasm_web.aln", "--out-obj", webPath,
      ], { stdio: "inherit" });
    }
    if (!fs.existsSync(imgdecPath)) {
      imgdecPath = path.join(tmpDir, "ab_imgdec.wasm");
      execFileSync("./build/alien", [
        "--target", "wasm32-web", "-O1", "--wasm-strip", "--wasm-compact", "--wasm-no-eh", "--wasm-no-tail-call",
        "--wasm-max-pages", "1024", "--lib-dir", "lib",
        "--file", "examples/alien_browser/browser_wasm_imgdec.aln", "--out-obj", imgdecPath,
      ], { stdio: "inherit" });
    }
    if (!fs.existsSync(mediaPath)) {
      mediaPath = path.join(tmpDir, "ab_media.wasm");
      execFileSync("./build/alien", [
        "--target", "wasm32-web", "-O1", "--wasm-strip", "--wasm-compact", "--wasm-no-eh", "--wasm-no-tail-call", "--lib-dir", "lib",
        "--file", "examples/alien_browser/browser_wasm_media.aln", "--out-obj", mediaPath,
      ], { stdio: "inherit" });
    }
    if (!fs.existsSync(fullPath)) {
      fullPath = path.join(tmpDir, "ab_full.wasm");
      execFileSync("./build/alien", [
        "--target", "wasm32-web", "-O1", "--wasm-strip", "--wasm-compact", "--wasm-no-eh", "--wasm-no-tail-call", "--lib-dir", "lib",
        "--file", "examples/alien_browser/browser_wasm.aln", "--out-obj", fullPath,
      ], { stdio: "inherit" });
    }
  }
  return {
    webPath,
    imgdecPath,
    mediaPath,
    fullPath,
    cleanup: () => { if (tmpDir) fs.rmSync(tmpDir, { recursive: true, force: true }); },
  };
}

async function bootValidationFallback() {
  // 1. Corrupt bytes must be rejected cleanly (return null, never throw)
  assert.equal(await tryCompileAndValidateWebWasm(new Uint8Array([0, 1, 2, 3])), null);
  // 2. Minimal valid empty Wasm module missing required exports must be rejected
  const emptyWasm = new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00]);
  assert.equal(await tryCompileAndValidateWebWasm(emptyWasm, REQUIRED_WEB_EXPORTS), null);
  // 3. Valid Wasm module with an import must be rejected (zero-import ABI)
  // (module (import "e" "f" (func)))
  const importingWasm = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    0x01, 0x04, 0x01, 0x60, 0x00, 0x00,
    0x02, 0x07, 0x01, 0x01, 0x65, 0x01, 0x66, 0x00, 0x00,
  ]);
  assert.equal(await tryCompileAndValidateWebWasm(importingWasm, []), null);
}

async function splitMediaDecodeAndPaintE2e() {
  const { webPath, imgdecPath, mediaPath, fullPath, cleanup } = resolveSplitWasms();
  try {
    const webCand = await tryCompileAndValidateWebWasm(fs.readFileSync(webPath), REQUIRED_WEB_EXPORTS);
    assert.ok(webCand, "alien_browser_web.wasm must pass production ABI validation + instantiation");
    const fullCand = await tryCompileAndValidateWebWasm(fs.readFileSync(fullPath), REQUIRED_WEB_EXPORTS);
    assert.ok(fullCand, "alien_browser.wasm must pass production ABI validation + instantiation");

    const imgBytes = fs.readFileSync(imgdecPath);
    assert.equal(validateWasmMemoryCeiling(imgBytes, 1024, true), true, "imgdec must enforce 64 MiB ceiling + no-EH");
    const im = new WebAssembly.Module(imgBytes);
    assert.equal(WebAssembly.Module.imports(im).length, 0);
    const mm = new WebAssembly.Module(fs.readFileSync(mediaPath));
    assert.equal(WebAssembly.Module.imports(mm).length, 0);
    const W = new AlienWasm(webCand.inst.exports);
    const I = new AlienWasm((await WebAssembly.instantiate(im, {})).exports);
    const M = new AlienWasm((await WebAssembly.instantiate(mm, {})).exports);

    // 1. Decode a real PNG strictly via dedicated 64 MiB imgdec sandbox; media.wasm must fail closed (Diet Wave 9)
    const pngBytes = fs.readFileSync("tests/data/image/png_adam7_rgb8.png");
    assert.equal(decodeImageViaMediaWasm(M, pngBytes, false), null, "media.wasm must reject raw image decoding (sandboxed to imgdec)");
    const decPng = decodeImageViaImgdecWasm(I, pngBytes, false);
    assert.ok(decPng && decPng.w > 0 && decPng.h > 0 && decPng.rgba.length === decPng.w * decPng.h * 4);

    // 1b. Regression: 1024x1024 flat & Adam7 RGB8 PNGs (>512 KiB R5 direct-stream/u8-r5 threshold) must decode cleanly
    // inside the 64 MiB imgdec sandbox without speculative R5/with-arena FBIP-clone OOM traps.
    const pngCrc = (buf) => {
      let c = 0xffffffff;
      for (let i = 0; i < buf.length; i++) {
        c ^= buf[i];
        for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1));
      }
      return (c ^ 0xffffffff) >>> 0;
    };
    const pngChunk = (ty, data) => {
      const b = Buffer.alloc(12 + data.length);
      b.writeUInt32BE(data.length, 0);
      b.write(ty, 4, 4, "ascii");
      data.copy(b, 8);
      b.writeUInt32BE(pngCrc(b.subarray(4, 8 + data.length)), 8 + data.length);
      return b;
    };
    const mkRgbPng = (w, h, adam7) => {
      const ihdr = Buffer.alloc(13);
      ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2; ihdr[12] = adam7 ? 1 : 0;
      const parts = [];
      if (!adam7) {
        const buf = Buffer.alloc(h * (1 + w * 3));
        for (let y = 0; y < h; y++) {
          const o = y * (1 + w * 3);
          for (let x = 0; x < w; x++) { buf[o + 1 + x * 3] = (x + y) & 255; buf[o + 2 + x * 3] = (x * 3) & 255; buf[o + 3 + x * 3] = (y * 5) & 255; }
        }
        parts.push(buf);
      } else {
        const x0 = [0, 4, 0, 2, 0, 1, 0], dx = [8, 8, 4, 4, 2, 2, 1], y0 = [0, 0, 4, 0, 2, 0, 1], dy = [8, 8, 8, 4, 4, 2, 2];
        for (let p = 0; p < 7; p++) {
          const pw = w > x0[p] ? Math.floor((w - 1 - x0[p]) / dx[p]) + 1 : 0;
          const ph = h > y0[p] ? Math.floor((h - 1 - y0[p]) / dy[p]) + 1 : 0;
          if (!pw || !ph) continue;
          const rb = 1 + pw * 3, buf = Buffer.alloc(ph * rb);
          for (let py = 0; py < ph; py++) {
            const gy = y0[p] + py * dy[p], o = py * rb;
            for (let px = 0; px < pw; px++) {
              const gx = x0[p] + px * dx[p];
              buf[o + 1 + px * 3] = (gx + gy) & 255; buf[o + 2 + px * 3] = (gx * 3) & 255; buf[o + 3 + px * 3] = (gy * 5) & 255;
            }
          }
          parts.push(buf);
        }
      }
      return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), pngChunk("IHDR", ihdr), pngChunk("IDAT", zlib.deflateSync(Buffer.concat(parts))), pngChunk("IEND", Buffer.alloc(0))]);
    };
    for (const adam7 of [false, true]) {
      const bigInst = new AlienWasm((await WebAssembly.instantiate(im, {})).exports);
      const bigDec = decodeImageViaImgdecWasm(bigInst, mkRgbPng(1024, 1024, adam7), false);
      assert.ok(bigDec && bigDec.w === 1024 && bigDec.h === 1024 && bigDec.rgba.length === 1024 * 1024 * 4,
        `1024x1024 ${adam7 ? "Adam7" : "flat"} PNG must decode inside 64 MiB imgdec sandbox`);
      const sampleOff = (17 * 1024 + 29) * 4;
      assert.equal(bigDec.rgba[sampleOff], (29 + 17) & 255);
      assert.equal(bigDec.rgba[sampleOff + 1], (29 * 3) & 255);
      assert.equal(bigDec.rgba[sampleOff + 2], (17 * 5) & 255);
      assert.equal(bigDec.rgba[sampleOff + 3], 255);
    }

    // 2. Decode an inline SVG and a data:image/svg+xml URI via 64 MiB imgdec sandbox
    const redSvg = '<svg width="24" height="24"><rect width="24" height="24" fill="#ff0000"/></svg>';
    const decSvg = decodeImageViaImgdecWasm(I, TE.encode(redSvg), false);
    assert.ok(decSvg && decSvg.w === 24 && decSvg.h === 24);
    assert.equal(decSvg.rgba[0], 255);
    assert.equal(decSvg.rgba[1], 0);
    assert.equal(decSvg.rgba[2], 0);

    const greenSvg = '<svg width="16" height="16"><rect width="16" height="16" fill="#00ff00"/></svg>';
    const dataUri = "data:image/svg+xml;base64," + Buffer.from(greenSvg, "utf8").toString("base64");
    const decData = decodeImageViaImgdecWasm(I, TE.encode(dataUri), true);
    assert.ok(decData && decData.w === 16 && decData.h === 16);
    assert.equal(decData.rgba[0], 0);
    assert.equal(decData.rgba[1], 255);
    assert.equal(decData.rgba[2], 0);

    // 3. Render HTML with PNG + data:image/svg+xml + inline <svg>, inject RGBA via production helper, verify pixels
    const html = `<!doctype html><html><body style="margin:0;padding:0;background:#101010">` +
      `<div style="margin:0;padding:0"><img src="https://v12.example.com/p.png" width="16" height="16">` +
      `<img src="${dataUri}" width="16" height="16">` +
      `${redSvg}</div></body></html>`;
    const fbCap = 128 * 128 * 4;
    const render0 = W.withStrings(["https://v12.example.com/", html], (u, h) =>
      W.callRawBytes("browser_render_web_rgba", [...u, ...h, 128n, 128n, 16n, 0n, 0n], W.frame, fbCap, fbCap));
    assert.ok(render0 && render0.length === fbCap);

    assert.equal(Number(W.e.browser_web_has_inline_media()), 1, "cold V18 detector must flag inline data URI + SVG");
    const inlineItems = extractInlineMediaViaImgdecWasm(I, html, 24);
    assert.ok(Array.isArray(inlineItems) && inlineItems.length >= 2, "expected inline data URI + SVG items");

    // R1 Surface 6 ImgDec parser-differential pins: false </scriptX>, <textarea>, nested <template>, <div title="<img...>">, abrupt <!-->, <img/src=...>, <svg><rect title="<svg>"/></svg >
    const spoofHtml = `<script>var x="</scriptX><img src='${dataUri}'>";</script>` +
      `<textarea><img src='${dataUri}'></textarea>` +
      `<template><template></template><img src='${dataUri}'></template>` +
      `<div title="<img src='${dataUri}'>">ok</div>` +
      `<!--><img/src=" ${dataUri} ">-->` +
      `<svg width="8" height="8"><rect title="<svg>"/></svg >`;
    const spoofItems = extractInlineMediaViaImgdecWasm(I, spoofHtml, 24);
    assert.equal(spoofItems.length, 2, "imgdec must ignore script/textarea spoofs and extract real img+svg");
    assert.equal(spoofItems[0].key, "idata:0");
    assert.equal(spoofItems[0].payload, dataUri);
    assert.equal(spoofItems[1].key, "iseq:0");

    // Unclosed <img tag at EOF must be dropped identically to HTML5 tokenizer (no parser differential).
    const unclosedItems = extractInlineMediaViaImgdecWasm(I, `<img src="${dataUri}"`, 24);
    assert.equal(unclosedItems.length, 0, "imgdec must drop unclosed <img tag at EOF");

    // Deep nested DOM (64 nested divs, default BrowserLimits max_depth) must render without Stack overflow under --wasm-no-tail-call.
    const deepHtml = "<!doctype html><html><body>" + "<div>".repeat(64) + "ok" + "</div>".repeat(64) + "</body></html>";
    const deepPx = W.withStrings(["https://v12.example.com/", deepHtml], (u, h) =>
      W.callRawBytes("browser_render_web_rgba", [...u, ...h, 128n, 128n, 16n, 0n, 0n], W.frame, fbCap, fbCap));
    assert.ok(deepPx && deepPx.length === fbCap, "64-deep nested DOM must render cleanly under --wasm-no-tail-call");

    // Regression: tail-recursive findings-to-json in media.wasm and full.wasm must serialize many security findings in O(1) Wasm32 stack.
    const manyImgs = Array.from({ length: 80 }, (_, k) => `(img :src "http://127.0.0.1/${k}.png")`).join(" ");
    const manyFindingsAml = `(aml 1 (head (title "ManyFindings") (caps none)) (view (page ${manyImgs})))`;
    const F = new AlienWasm(fullCand.inst.exports);
    for (const [label, inst] of [["media.wasm", M], ["full.wasm", F]]) {
      const auditTxt = inst.withStrings([manyFindingsAml], (s) =>
        inst.callJson("browser_audit_aml_json", [...s], 65536));
      assert.ok(auditTxt && auditTxt.ok === false && Array.isArray(auditTxt.findings) && auditTxt.findings.length >= 80,
        `${label} browser_audit_aml_json must serialize >=80 findings cleanly under --wasm-no-tail-call`);
    }

    // Verify production inline-media classifier routes iseq:<idx> raw <svg> as non-data-URI and idata:/data: as data URI.
    assert.equal(isInlineMediaDataUri({ key: "iseq:0", kind: "svg", payload: redSvg }), false);
    assert.equal(isInlineMediaDataUri({ key: "iseq:1", payload: redSvg }), false);
    assert.equal(isInlineMediaDataUri({ key: "idata:0", kind: "data", payload: dataUri }), true);
    assert.equal(isInlineMediaDataUri({ key: "idata:1", payload: "opaque" }), true);
    assert.equal(isInlineMediaDataUri({ key: "custom", payload: dataUri }), true);
    assert.equal(isInlineMediaDataUri(null), false);

    assert.equal(putImageRgbaOnWasm(W, "https://v12.example.com/p.png", decPng.w, decPng.h, decPng.rgba), 0);
    for (const item of inlineItems) {
      const isData = isInlineMediaDataUri(item);
      const dec = decodeImageViaImgdecWasm(I, TE.encode(item.payload), isData);
      assert.ok(dec, `failed to decode inline item ${item.key}`);
      assert.equal(putImageRgbaOnWasm(W, item.key, dec.w, dec.h, dec.rgba), 0, `putImageRgba failed for ${item.key}`);
    }

    const painted = W.withStrings(["https://v12.example.com/", html], (u, h) =>
      W.callRawBytes("browser_render_web_rgba", [...u, ...h, 128n, 128n, 16n, 0n, 0n], W.frame, fbCap, fbCap));
    assert.ok(painted && painted.length === fbCap);

    // Verify real painted PNG pixels inside the 16x16 PNG layout rect (top-left of body)
    let sawPngPixel = false;
    const pngSampleR = decPng.rgba[0];
    const pngSampleG = decPng.rgba[1];
    const pngSampleB = decPng.rgba[2];
    for (let y = 0; y < 24; y++) {
      for (let x = 0; x < 24; x++) {
        const off = (y * 128 + x) * 4;
        const r = painted[off], g = painted[off + 1], b = painted[off + 2];
        const isBg = r === 16 && g === 16 && b === 16;
        const isRed = r >= 240 && g <= 15 && b <= 15;
        const isGreen = r <= 15 && g >= 240 && b <= 15;
        if (!isBg && !isRed && !isGreen &&
            Math.abs(r - pngSampleR) <= 16 && Math.abs(g - pngSampleG) <= 16 && Math.abs(b - pngSampleB) <= 16) {
          sawPngPixel = true;
        }
      }
    }
    assert.ok(sawPngPixel, "expected real painted PNG pixel from png_adam7_rgb8.png inside its layout rect");

    let sawRed = false;
    let sawGreen = false;
    for (let i = 0; i < painted.length; i += 4) {
      if (painted[i] >= 240 && painted[i + 1] <= 15 && painted[i + 2] <= 15) sawRed = true;
      if (painted[i] <= 15 && painted[i + 1] >= 240 && painted[i + 2] <= 15) sawGreen = true;
    }
    assert.ok(sawRed, "expected painted red pixels from inline <svg> via browser_web_put_image_rgba");
    assert.ok(sawGreen, "expected painted green pixels from data:image/svg+xml via browser_web_put_image_rgba");

    // 4. Negative rejection cases on browser_web_put_image_rgba
    const smallRgba = new Uint8Array(16);
    assert.equal(putImageRgbaOnWasm(W, "https://v12.example.com/bad0", 0, 2, smallRgba), -1);
    assert.equal(W.withStrings(["https://v12.example.com/bad1", smallRgba], (k, r) =>
      Number(W.e.browser_web_put_image_rgba(k[0].v, k[1], 4097n, 1n, r[0].v, BigInt(4097 * 4)))), -1);
    assert.equal(W.withStrings(["https://v12.example.com/bad2", smallRgba], (k, r) =>
      Number(W.e.browser_web_put_image_rgba(k[0].v, k[1], 2n, 2n, r[0].v, 12n))), -1);
    assert.equal(W.withStrings(["https://v12.example.com/bad3", smallRgba], (k, r) =>
      Number(W.e.browser_web_put_image_rgba(k[0].v, k[1], 2049n, 2048n, r[0].v, BigInt(2049 * 2048 * 4)))), -1);

    // 5. Restore -> Click -> GET Submit regression for <details> and <select> on BOTH Lean Web and Full
    const formHtml = `<!doctype html><html><body style="margin:0;padding:8px">` +
      `<details id="d1" open><summary>More info</summary><p>Hidden body</p></details>` +
      `<form action="/go">` +
      `<select id="sel1" name="choice"><option value="a">Alpha</option><option value="b">Beta</option><option value="c">Gamma</option></select>` +
      `<button id="sub1" type="submit">Go</button>` +
      `</form></body></html>`;

    for (const [label, inst] of [["lean-web", webCand.inst], ["full", fullCand.inst]]) {
      const A = new AlienWasm(inst.exports);
      const cap = 400 * 300 * 4;
      const r0 = A.withStrings(["https://v12.example.com/form", formHtml], (u, h) =>
        A.callRawBytes("browser_render_web_rgba", [...u, ...h, 400n, 300n, 16n, 0n, 0n], A.frame, cap, cap));
      assert.ok(r0 && r0.length === cap, `${label}: initial form render failed`);

      // Discover generation-scoped control handles via Tab focus cycling (never relies on bare DOM id/name)
      const f1 = A.callJson("browser_web_focus_next_json", [-1n, 1n]);
      const f2 = A.callJson("browser_web_focus_next_json", [0n, 1n]);
      const f3 = A.callJson("browser_web_focus_next_json", [1n, 1n]);
      const ctls = [f1, f2, f3];
      const detCtl = ctls.find((c) => c && c.kind === "summary");
      const selCtl = ctls.find((c) => c && c.kind === "select");
      const subCtl = ctls.find((c) => c && c.kind === "submit");
      assert.ok(detCtl && selCtl && subCtl, `${label}: expected summary, select, and submit controls`);

      // Bare un-scoped IDs must be rejected by parse-gen handle enforcement
      assert.equal(isUnknownControlReply(A.withStrings(["sel1", "b"], (k, v) =>
        A.callJson("browser_web_set_input_json", [...k, ...v, 0n]))), true, `${label}: bare sel1 must be rejected`);

      // Restore <details> to "open" and <select> to "b" using generation-scoped handles
      const setDet = A.withStrings([detCtl.ctl, "open"], (k, v) =>
        A.callJson("browser_web_set_input_json", [...k, ...v, 0n]));
      assert.ok(setDet && setDet.ok, `${label}: restore <details> failed`);
      const setSel = A.withStrings([selCtl.ctl, "b"], (k, v) =>
        A.callJson("browser_web_set_input_json", [...k, ...v, 0n]));
      assert.ok(setSel && setSel.ok, `${label}: restore <select> failed`);

      // Trigger relayout via scroll so controls reflect restored values and find their rects
      const r1 = A.callRawBytes("browser_web_scroll_rgba", [0n, 400n, 300n, 16n], A.frame, cap, cap);
      assert.ok(r1 && r1.length === cap, `${label}: scroll after restore failed`);

      // Locate <summary> by probing until first hit (break immediately so we only click once)
      let sumPt = null;
      let selPt = null;
      for (let y = 8; y < 220 && !sumPt; y += 8) {
        for (let x = 12; x < 300 && !sumPt; x += 24) {
          const hit = A.callJson("browser_web_click_json", [BigInt(x), BigInt(y), 0n]);
          if (hit && hit.kind === "summary" && hit.info) {
            sumPt = { x: Math.floor(hit.info.x + hit.info.w / 2), y: Math.floor(hit.info.y + hit.info.h / 2), hit };
          }
        }
      }
      assert.ok(sumPt, `${label}: could not find <summary> control`);
      assert.equal(sumPt.hit.changed, true, `${label}: clicking restored open <details> must change state`);
      assert.equal(sumPt.hit.info.value, "closed", `${label}: restored open <details> must close on click`);

      // Click <summary> again -> must reopen (closed -> open)
      const detReopen = A.callJson("browser_web_click_json", [BigInt(sumPt.x), BigInt(sumPt.y), 0n]);
      assert.equal(detReopen.changed, true, `${label}: clicking closed <details> must change state`);
      assert.equal(detReopen.info.value, "open", `${label}: closed <details> must reopen on click`);

      // Now find and click <select> (currently restored to "b") -> must cycle to "c"
      for (let y = sumPt.y + 16; y < 260 && !selPt; y += 8) {
        for (let x = 12; x < 300 && !selPt; x += 20) {
          const hit = A.callJson("browser_web_click_json", [BigInt(x), BigInt(y), 0n]);
          if (hit && hit.kind === "select" && hit.info) {
            selPt = { x: Math.floor(hit.info.x + hit.info.w / 2), y: Math.floor(hit.info.y + hit.info.h / 2), hit };
            break;
          }
        }
      }
      assert.ok(selPt, `${label}: could not find <select> control`);
      assert.equal(selPt.hit.changed, true, `${label}: clicking restored <select> must change state`);
      assert.equal(selPt.hit.info.value, "c", `${label}: clicking restored <select>=b must cycle to c`);

      // Submit form via generation-scoped submit handle -> GET URL must carry choice=c (NOT stale choice=b!)
      const subRes = A.withStrings([subCtl.ctl, ""], (k, v) =>
        A.callJson("browser_web_set_input_json", [...k, ...v, 1n]));
      assert.ok(subRes && subRes.ok && subRes.action === "navigate", `${label}: form submit failed`);
      assert.ok(subRes.url.includes("choice=c"), `${label}: expected choice=c in GET URL, got ${subRes.url}`);
      assert.ok(!subRes.url.includes("choice=b"), `${label}: stale choice=b leaked into GET URL ${subRes.url}`);

      // 6. V12/V13 overflow:hidden & overflow:scroll strict pixel clipping preserved through visible-page in Wasm32
      const ovHtml = `<!doctype html><html><body style="margin:0;padding:0;background:#000000">` +
        `<div style="width:120px;height:30px;overflow:hidden;background:#000000">` +
        `<div style="width:120px;height:140px;background:#ff0000"></div></div></body></html>`;
      const ovCap = 160 * 120 * 4;
      const ovPx = A.withStrings(["https://v13.example.com/ov", ovHtml], (u, h) =>
        A.callRawBytes("browser_render_web_rgba", [...u, ...h, 160n, 120n, 16n, 0n, 0n], A.frame, ovCap, ovCap));
      assert.ok(ovPx && ovPx.length === ovCap, `${label}: overflow render failed`);
      assert.equal(ovPx[(15 * 160 + 40) * 4], 255, `${label}: inside overflow clip must be red`);
      assert.equal(ovPx[(80 * 160 + 40) * 4], 0, `${label}: below overflow clip must be black (clipped)`);

      // 7. V13 position:absolute + z-index stacking preserved through visible-page in Wasm32
      const absHtml = `<!doctype html><html><body style="margin:0;padding:0;background:#000000">` +
        `<div style="position:absolute;top:10px;left:10px;width:60px;height:60px;z-index:10;background:#00ff00"></div>` +
        `<div style="position:absolute;top:10px;left:10px;width:60px;height:60px;z-index:1;background:#ff0000"></div></body></html>`;
      const absPx = A.withStrings(["https://v13.example.com/abs", absHtml], (u, h) =>
        A.callRawBytes("browser_render_web_rgba", [...u, ...h, 160n, 120n, 16n, 0n, 0n], A.frame, ovCap, ovCap));
      assert.ok(absPx && absPx.length === ovCap, `${label}: abs z-index render failed`);
      assert.equal(absPx[(25 * 160 + 25) * 4 + 1], 255, `${label}: higher z-index green layer must paint on top`);
      assert.equal(absPx[(25 * 160 + 25) * 4], 0, `${label}: lower z-index red layer must not overwrite higher z-index`);

      // 8. V12 browser_omnibox_search_json handles huge floats (1e308) and oversized URLs without trapping Wasm32
      //    (in V15, omnibox lives on Full and Lazy Media, strictly off Cold Web)
      if (typeof A.e.browser_omnibox_search_json === "function") {
        const bigUrl = "https://x.org/" + "a".repeat(2100);
        const omniJson = `[{"id":1e308,"kind":"bookmark","url":"https://alien.org","title":"Alien","visits":1e308},` +
          `{"id":2,"kind":"tab","url":"${bigUrl}","title":"TooLong","visits":5}]`;
        const omniHits = A.withStrings([omniJson, "ali"], (d, q) =>
          A.callJson("browser_omnibox_search_json", [...d, ...q]));
        assert.ok(Array.isArray(omniHits) && omniHits.length === 1 && omniHits[0].url === "https://alien.org",
          `${label}: omnibox must survive huge float and oversized doc`);
      }
    }

    // 8b. V15 Lazy Media browser_omnibox_search_json also survives huge floats (1e308) and oversized URLs
    const bigUrlM = "https://x.org/" + "a".repeat(2100);
    const omniJsonM = `[{"id":1e308,"kind":"bookmark","url":"https://alien.org","title":"Alien","visits":1e308},` +
      `{"id":2,"kind":"tab","url":"${bigUrlM}","title":"TooLong","visits":5}]`;
    const omniHitsM = M.withStrings([omniJsonM, "ali"], (d, q) =>
      M.callJson("browser_omnibox_search_json", [...d, ...q]));
    assert.ok(Array.isArray(omniHitsM) && omniHitsM.length === 1 && omniHitsM[0].url === "https://alien.org",
      "lazy-media: omnibox must survive huge float and oversized doc");

    // 9. Lazy media ABI validation + browser_media_decode_audio_pcm resize protocol
    assert.equal(await tryCompileAndValidateMediaWasm(new Uint8Array([0, 1, 2, 3])), null);
    assert.equal(await tryCompileAndValidateMediaWasm(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00])), null);
    const mediaCand = await tryCompileAndValidateMediaWasm(fs.readFileSync(mediaPath));
    assert.ok(mediaCand, "alien_browser_media.wasm must pass REQUIRED_MEDIA_EXPORTS validation");
    const wav = new Uint8Array(44 + 64);
    const wv = new DataView(wav.buffer);
    wav.set(TE.encode("RIFF"), 0); wv.setUint32(4, 36 + 64, true);
    wav.set(TE.encode("WAVEfmt "), 8); wv.setUint32(16, 16, true);
    wv.setUint16(20, 1, true); wv.setUint16(22, 1, true); wv.setUint32(24, 22050, true);
    wv.setUint32(28, 44100, true); wv.setUint16(32, 2, true); wv.setUint16(34, 16, true);
    wav.set(TE.encode("data"), 36); wv.setUint32(40, 64, true);
    const pcmSmall = M.withStrings([wav], (b) =>
      Number(M.e.browser_media_decode_audio_pcm(b[0].v, b[1], 16, 16n)));
    assert.equal(pcmSmall, -65, "audio_pcm must return -1 - need on undersized output buffer");
    const pcmOut = M.withStrings([wav], (b) =>
      M.callRawBytes("browser_media_decode_audio_pcm", b, M.pcm, 16, 4096));
    assert.ok(pcmOut && pcmOut.length === 64, "callRawBytes resize retry must succeed on audio_pcm");

    // 10. V13 browser_web_has_scripts gate on ALIEN_WEB_WASM (zero lazy JS load on static about:home, plus abrupt comment/quoted `>`)
    if (process.env.ALIEN_WEB_WASM) {
      assert.equal(typeof W.e.browser_web_has_scripts, "function",
        "ALIEN_WEB_WASM must export browser_web_has_scripts");
    }
    if (typeof W.e.browser_web_has_scripts === "function") {
      const staticHtml = homeHtml();
      const scriptedHtml = "<!doctype html><html><body><p id=\"n\">0</p><script>let x=1;</script></body></html>";
      const abruptHtml = "<!doctype html><html><body><!--><script>let x=1;</script></body></html>";
      const quotedGtHtml = "<!doctype html><html><body><button title=\"a > b\" onclick=\"go()\">ok</button></body></html>";
      const hasStatic = W.withStrings([staticHtml], ([p, l]) => Number(W.e.browser_web_has_scripts(p.v, l)));
      const hasScript = W.withStrings([scriptedHtml], ([p, l]) => Number(W.e.browser_web_has_scripts(p.v, l)));
      const hasAbrupt = W.withStrings([abruptHtml], ([p, l]) => Number(W.e.browser_web_has_scripts(p.v, l)));
      const hasQuotedGt = W.withStrings([quotedGtHtml], ([p, l]) => Number(W.e.browser_web_has_scripts(p.v, l)));
      assert.equal(hasStatic, 0, "homeHtml() static page must return 0 (zero lazy JS load)");
      assert.equal(hasScript, 1, "scripted page must return 1");
      assert.equal(hasAbrupt, 1, "abrupt HTML5 comment followed by <script> must return 1");
      assert.equal(hasQuotedGt, 1, "button with quoted '>' before onclick must return 1");
    }
  } finally {
    cleanup();
  }
}

async function lazyJsWasmWorkerE2e() {
  const jsPath = process.env.ALIEN_JS_WASM || "";
  if (!jsPath) {
    console.log("[SKIP] browser_demo proxy race: lazyJsWasmWorkerE2e (ALIEN_JS_WASM not set)");
    return;
  }
  const jsBytes = fs.readFileSync(jsPath);
  assert.ok(jsBytes.length > 0 && jsBytes.length <= 1800000, `lazy JS wasm size out of bounds: ${jsBytes.length}`);
  assert.equal(await tryCompileAndValidateJsWasm(new Uint8Array([0, 1, 2, 3])), null);
  assert.equal(await tryCompileAndValidateJsWasm(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00])), null);
  const jsCand = await tryCompileAndValidateJsWasm(jsBytes);
  assert.ok(jsCand, "alien_browser_js.wasm must pass REQUIRED_JS_EXPORTS validation");
  const J = new AlienWasm(jsCand.inst.exports);

  assert.equal(Number(J.e.browser_js_version()), 18, "browser_js_version() must return 18");

  const pageHtml = `<!doctype html><html><body>` +
    `<div id="card" class="box" data-user-id="42">Init</div>` +
    `<p class="item">A</p><p class="item">B</p>` +
    `<script>` +
    `let el = document.getElementById("card");` +
    `el.classList.add("active");` +
    `let hasAct = el.classList.contains("active");` +
    `let uid = el.dataset.userId;` +
    `let items = document.querySelectorAll(".item");` +
    `let parsed = JSON.parse('{"k":7}');` +
    `let str = JSON.stringify({k: parsed.k, ok: true});` +
    `let mp = new Map(); mp.set("x", 5); let st = new Set(); st.add("a"); st.add("a");` +
    `let pv = 0; Promise.resolve(mp.get("x") + st.size).then(v => { pv = v * 2; });` +
    `console.log("init:" + hasAct + ":" + uid + ":" + items.length + ":" + str + ":v14=" + pv);` +
    `queueMicrotask(() => { console.log("micro:1"); });` +
    `setTimeout(() => { console.log("timer:1"); }, 5);` +
    `fetch("https://app.example/api/data");` +
    `fetch("https://evil.example/steal");` +
    `</script></body></html>`;

  const execRes = J.withStrings(
    [pageHtml, "https://app.example/", "", "", "", "", "'self'"],
    (h, u, st, ck, ev, fc, cs) => J.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]),
  );
  assert.ok(execRes && execRes.ok === true, "browser_js_exec_page_json must succeed");
  assert.ok(execRes.scripts_ran >= 1, "expected at least 1 script executed");
  assert.ok(Array.isArray(execRes.logs), "expected logs array");
  const joinedLogs = execRes.logs.join("|");
  assert.ok(joinedLogs.includes("init:true:42:2:"), `expected classList/dataset/qsa/JSON log, got: ${joinedLogs}`);
  assert.ok(joinedLogs.includes("v14=12"), `expected V14 Promise/Map/Set log v14=12, got: ${joinedLogs}`);
  assert.ok(joinedLogs.includes("micro:1"), `expected microtask log, got: ${joinedLogs}`);
  assert.ok(joinedLogs.includes("timer:1"), `expected timer log, got: ${joinedLogs}`);
  assert.ok(Array.isArray(execRes.pending_fetches), "expected pending_fetches array");
  assert.ok(execRes.pending_fetches.includes("https://app.example/api/data"),
    `expected same-origin fetch queued, got: ${JSON.stringify(execRes.pending_fetches)}`);
  assert.ok(!execRes.pending_fetches.some((u) => u.includes("evil.example")),
    `CSP 'self' must block cross-origin fetch, got: ${JSON.stringify(execRes.pending_fetches)}`);

  // Regression: inline <script> past the 2,047-element DOM cap must still execute,
  // while external/non-JS/skipped-subtree scripts past the cap stay ignored.
  const lateHtml = `<!doctype html><html><body>` + `<p>x</p>`.repeat(2048) +
    `<script>console.log("late-after-cap");</script>` +
    `<script src="https://app.example/ext.js">console.log("bad-src");</script>` +
    `<script type="application/json">console.log("bad-type");</script>` +
    `<svg><script>console.log("bad-svg");</script></svg></body></html>`;
  const lateRes = J.withStrings(
    [lateHtml, "https://app.example/", "", "", "", "", "'self'"],
    (h, u, st, ck, ev, fc, cs) => J.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]),
  );
  assert.ok(lateRes && lateRes.ok === true, "late-script page exec must succeed");
  assert.equal(lateRes.scripts_ran, 1, `expected exactly 1 inline script past 2047-element cap, got: ${lateRes.scripts_ran}`);
  assert.ok(Array.isArray(lateRes.logs) && lateRes.logs.includes("late-after-cap"),
    `expected late inline script log, got: ${JSON.stringify(lateRes.logs)}`);
  assert.ok(!lateRes.logs.includes("bad-src") && !lateRes.logs.includes("bad-type") && !lateRes.logs.includes("bad-svg"),
    `non-executable scripts past cap must not run, got: ${JSON.stringify(lateRes.logs)}`);

  // Pins for h5-scripts-go's legacy max_depth / max_nodes rules past the cap (boundaries == the legacy walk):
  // depth 64 runs and 65 is skipped, the 50,000th counted node runs and the 50,001st is skipped, meta refresh is not
  // counted, and other metas, scripts, style and title count once without descending.
  const capDoc = (b) => `<!doctype html><html><body>${b}</body></html>`, capP = (n) => `<p>x</p>`.repeat(n);
  const capS = (t) => `<script>console.log("${t}");</script>`, capM = (a) => `<meta ${a}>`.repeat(3);
  for (const [want, capHtml] of [
    [["pre61"], capDoc("<div>".repeat(61) + capS("pre61") + "</div>".repeat(61))],
    [[], capDoc("<div>".repeat(62) + capS("pre62") + "</div>".repeat(62))],
    [["d61"], capDoc(capP(2048) + "<div>".repeat(61) + capS("d61") + "</div>".repeat(61))],
    [[], capDoc(capP(2048) + "<div>".repeat(62) + capS("d62") + "</div>".repeat(62))],
    [["n24998"], capDoc(capP(24998) + capS("n24998"))],
    [[], capDoc(capP(24999) + capS("n24999"))],
    [["r24998"], capDoc(capP(24998) + capM(`http-equiv="refresh" content="0"`) + capS("r24998"))],
    [["m24997"], capDoc(capP(24997) + capM(`name="x" content="y"`) + capS("m24997"))],
    [[], capDoc(capP(24998) + capM(`name="x" content="y"`) + capS("m24998"))],
    [["e1", "e2"], capDoc(capS("e1") + capS("e2") + capP(24998) + capS("x"))],
    [["st"], capDoc("<style>a{}</style><style>b{}</style>" + capP(24997) + capS("st"))],
    [["ti"], capDoc("<title>t</title><title>u</title>" + capP(24997) + capS("ti"))],
  ]) {
    const capRes = J.withStrings(
      [capHtml, "https://app.example/", "", "", "", "", "'self'"],
      (h, u, st, ck, ev, fc, cs) => J.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]),
    );
    assert.ok(capRes && capRes.ok === true, "past-cap boundary page exec must succeed");
    assert.deepEqual(capRes.logs, want, `past-cap depth/max_nodes boundary: want ${JSON.stringify(want)}, got ${JSON.stringify(capRes.logs)}`);
  }

  // DevTools REPL evaluation against saved state
  const stateJson = JSON.stringify(execRes.state || {});
  const replRes = J.withStrings(
    [pageHtml, "https://app.example/", stateJson, "1 + 2 * 3"],
    (h, u, st, ex) => J.callJson("browser_js_eval_repl_json", [...h, ...u, ...st, ...ex]),
  );
  assert.ok(replRes && replRes.ok === true, "browser_js_eval_repl_json must succeed");
  assert.equal(replRes.value, "7", `expected REPL value "7", got: ${JSON.stringify(replRes)}`);

  // V13 event dispatch preserves key & target.value in browser_js_exec_page_json
  const keyHtml = `<!doctype html><html><body><input id="inp" value="old">` +
    `<script>document.getElementById("inp").addEventListener("keydown", function(e){ console.log("k=" + e.key + "|v=" + e.target.value); });` +
    `document.getElementById("inp").addEventListener("input", function(e){ console.log("i=" + e.key + "|v=" + e.target.value); });</script>` +
    `</body></html>`;
  const keyInit = J.withStrings(
    [keyHtml, "https://app.example/", "", "", "", "", "'self'"],
    (h, u, st, ck, ev, fc, cs) => J.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]),
  );
  assert.ok(keyInit && keyInit.ok === true, "keydown init must succeed");
  const keyEv = J.withStrings(
    [keyHtml, "https://app.example/", JSON.stringify(keyInit.state || {}), "inp", "keydown:Enter", "", "'self'"],
    (h, u, st, ck, ev, fc, cs) => J.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]),
  );
  assert.ok(keyEv && keyEv.ok === true, "keydown event dispatch must succeed");
  assert.ok(Array.isArray(keyEv.logs) && keyEv.logs.includes("k=Enter|v=old"),
    `expected preserved event key/value in lazy JS worker, got: ${JSON.stringify(keyEv.logs)}`);
  const inEv = J.withStrings(
    [keyHtml, "https://app.example/", JSON.stringify(keyInit.state || {}), "inp", "input:new", "", "'self'"],
    (h, u, st, ck, ev, fc, cs) => J.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...ck, ...ev, ...fc, ...cs]),
  );
  assert.ok(inEv && inEv.ok === true && Array.isArray(inEv.logs) && inEv.logs.includes("i=|v=new"),
    `expected input event target.value in lazy JS worker, got: ${JSON.stringify(inEv && inEv.logs)}`);

  // V15 live-realm browser_js_realm_event_v15 also preserves e.key (keydown) and e.target.value (input)
  const callV15 = (fn, args) => {
    let cap = 65536;
    let p = J.e.alien_wasm_alloc(cap);
    try {
      const uargs = args.map((x) => (x && typeof x === "object" && "v" in x) ? x.v : x);
      let rc = Number(fn(...uargs, p, BigInt(cap)));
      if (rc <= -2) {
        J.e.alien_wasm_free(p, cap);
        cap = -2 - rc;
        p = J.e.alien_wasm_alloc(cap);
        rc = Number(J.e.browser_js_realm_read_last_out_v15(p, BigInt(cap)));
      }
      assert.ok(rc >= 0, `v15 live call failed: rc=${rc}`);
      return JSON.parse(TD.decode(new Uint8Array(J.e.memory.buffer, p, rc)));
    } finally {
      J.e.alien_wasm_free(p, cap);
    }
  };
  const v15Html = `<!doctype html><html><body><input id="inp" value="old"><div id="out"></div></body></html>`;
  const v15Init = J.withStrings([v15Html, "https://app.example/v15", "tok15", "{}"], (h, u, nt, pl) =>
    callV15(J.e.browser_js_realm_init_v15, [...h, ...u, 1n, ...nt, 1n, ...pl]));
  assert.ok(v15Init && v15Init.ok === true, "v15 realm init must succeed");
  const v15Reg = J.withStrings([`let last=""; document.getElementById("inp").addEventListener("keydown", function(e){ last="k="+e.key+"|v="+e.target.value; }); document.getElementById("inp").addEventListener("input", function(e){ last="i="+e.key+"|v="+e.target.value; });`], (s) =>
    callV15(J.e.browser_js_realm_exec_v15, [...s]));
  assert.ok(v15Reg && v15Reg.ok === true, "v15 register listeners must succeed");
  const v15Kd = J.withStrings(["inp", "keydown", "Enter"], (nid, ev, ed) =>
    callV15(J.e.browser_js_realm_event_v15, [BigInt(v15Init.realm_incarnation), BigInt(v15Reg.dom_rev), ...nid, ...ev, ...ed]));
  assert.ok(v15Kd && v15Kd.ok === true, "v15 keydown event must succeed");
  const v15R1 = J.withStrings(["last"], (s) => callV15(J.e.browser_js_realm_exec_v15, [...s]));
  assert.equal(v15R1.value, "k=Enter|v=old", `v15 realm_event must preserve keydown e.key/e.target.value, got ${v15R1.value}`);
  const v15In = J.withStrings(["inp", "input", "typed"], (nid, ev, ed) =>
    callV15(J.e.browser_js_realm_event_v15, [BigInt(v15Init.realm_incarnation), BigInt(v15Kd.dom_rev), ...nid, ...ev, ...ed]));
  assert.ok(v15In && v15In.ok === true, "v15 input event must succeed");
  const v15R2 = J.withStrings(["last"], (s) => callV15(J.e.browser_js_realm_exec_v15, [...s]));
  assert.equal(v15R2.value, "i=|v=typed", `v15 realm_event must preserve input e.target.value, got ${v15R2.value}`);
  // V17 canvas draw must respect tab-fuel fatigue latch (never execute after ERR_LIMIT_TAB_FUEL).
  if (J.e.browser_js_canvas_draw_v17_json) {
    let fatigued = false;
    for (let i = 0; i < 64 && !fatigued; i++) {
      const fr = J.withStrings(["while(1){}"], (s) => callV15(J.e.browser_js_realm_exec_v15, [...s]));
      if (fr && fr.error && String(fr.error).includes("ERR_LIMIT_TAB_FUEL")) fatigued = true;
    }
    assert.ok(fatigued, "expected repeated infinite loops to latch ERR_LIMIT_TAB_FUEL");
    const cFat = J.withStrings(["F 16 185 129 255; R 0 0 8 8"], (cmd) =>
      callV15(J.e.browser_js_canvas_draw_v17_json, [1n, 1n, 8n, 8n, ...cmd]));
    assert.equal(cFat.ok, false, "fatigued realm must reject browser_js_canvas_draw_v17_json");
    assert.equal(cFat.error, "ERR_LIMIT_TAB_FUEL");
  }
  J.e.browser_js_realm_reset_v15();
}

async function alienWasmRecoveryAndOomGuards() {
  // 1. withStrings() must free its inputs after a Wasm trap triggers recover(): alien_wasm_reset() keeps the
  //    alien_wasm_alloc free list (host blocks stay live), so skipping the free would leak every input.
  const freed = [];
  let resetCalls = 0;
  let nextPtr = 64;
  const mockMem = new WebAssembly.Memory({ initial: 1 });
  const trapWasm = new AlienWasm({
    memory: mockMem,
    alien_wasm_alloc: (n) => { const p = nextPtr; nextPtr += Math.max(16, n); return p; },
    alien_wasm_free: (p, n) => { freed.push([p, n]); },
    alien_wasm_reset: () => { resetCalls++; },
    boom_fn: () => { throw new Error("wasm trap"); },
  });
  const res = trapWasm.withStrings(["hello"], (s) =>
    trapWasm.call("boom_fn", s, trapWasm.json, 1024, false));
  assert.equal(res.n, -1);
  assert.equal(resetCalls, 1);
  assert.equal(freed.filter(([p]) => p === 64).length, 1, "withStrings must free its input exactly once after recover()");

  // 2. OOM in alien_wasm_alloc (returns 0) must trigger recover("out of memory") + onFatal without calling Wasm fn
  let fatalMsg = null;
  let fnCalled = false;
  const oomWasm = new AlienWasm({
    memory: mockMem,
    alien_wasm_alloc: () => 0,
    alien_wasm_free: () => {},
    alien_wasm_reset: () => {},
    test_fn: () => { fnCalled = true; return 0n; },
  });
  oomWasm.onFatal = (m) => { fatalMsg = m; };
  const oomRes = oomWasm.call("test_fn", [], oomWasm.json, 1024, false);
  assert.equal(oomRes.n, -1);
  assert.equal(fnCalled, false, "call() must not invoke Wasm export with null output pointer on OOM");
  assert.match(String(fatalMsg), /out of memory/i);
}

// V14 AlienFS AOSOPFS1 A/B crash-atomic persistence & torn-write/CRC-flip fault-injection E2E
async function alienFsPersistAbRecoveryE2e() {
  const mod = await import(pathToFileURL(path.resolve("examples/alien_browser/web/browser_persist_alienfs.mjs")).href);
  const te = new TextEncoder();
  const td = new TextDecoder();
  assert.equal(mod.crc32c(te.encode("123456789")), 0xe3069283, "Castagnoli CRC-32C canonical vector mismatch");
  assert.throws(() => mod.crc32c(te.encode("a"), 0, Infinity), /ERR_ARG/);
  assert.throws(() => mod.crc32c(te.encode("a"), 0, 5), /ERR_ARG/);
  await assert.rejects(() => mod.createAlienFsPersist("../bad"), /ERR_ARG/);
  assert.throws(() => mod.assertSafeU52(-1), /ERR_ARG/);
  assert.throws(() => mod.assertSafeU52(mod.ACC_MAX_ID + 1), /ERR_ARG/);
  assert.throws(() => mod.assertSafeU52(1.5), /ERR_ARG/);
  const be = new mod.MemAbPersistBackend();
  await be.save(te.encode('{"v":1}'));
  await be.save(te.encode('{"v":2}'));
  let fr = await be.load();
  assert.ok(fr && fr.gen === 2 && td.decode(fr.payload) === '{"v":2}', "expected gen 2 load");
  for (const faultMode of ["truncate", "flip-crc", "flip-payload"]) {
    await be.save(te.encode('{"v":3}'), { faultMode });
    const rec = await be.load();
    assert.ok(rec && rec.gen === 2 && td.decode(rec.payload) === '{"v":2}', `must survive ${faultMode}`);
  }
  await be.save(te.encode('{"v":3}'));
  fr = await be.load();
  assert.ok(fr && fr.gen === 3 && td.decode(fr.payload) === '{"v":3}', "expected clean gen 3 recovery");
}

// V14 Opt-In Lazy Reader AI Summarize & AMPK Wasm32 SIMD128/Relaxed probe E2E
async function readerAiLazyModuleE2e() {
  const ai = await import(pathToFileURL(path.resolve("examples/alien_browser/web/browser_reader_ai.mjs")).href);
  const tier = ai.detectAmpkWasmTier();
  assert.ok(tier === "relaxed" || tier === "simd128" || tier === "none", `unexpected tier: ${tier}`);
  assert.ok(ai.defaultAmpkCeilingBytes() >= 1024 * 1024 * 1024);
  const bad = ai.inspectAmpkPrefix(new Uint8Array([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]));
  assert.equal(bad.ok, false, "invalid AMPK magic must fail closed");
  const big = new Uint8Array(1153); big.set([0x41, 0x4d, 0x50, 0x4b], 0);
  assert.equal(ai.inspectAmpkPrefix(big).ok, false, "oversized AMPK prefix (>1152 B) must fail closed");
  assert.throws(() => ai.parseWasmInitialMemoryBytes(new Uint8Array([0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x05,0x01,0x01])), /ERR_FORMAT/);
  assert.throws(() => ai.parseWasmInitialMemoryBytes(new Uint8Array([0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x05,0x04,0x01,0x00,0x01,0x00])), /ERR_FORMAT/);
  const sNan = ai.summarizeReaderText("AlienBrowser V14 runs clean offline summaries with bounded memory.", { maxBullets: Number.NaN });
  assert.equal(sNan.ok, true);
  assert.equal(sNan.bullets.length, 1);
  const good = ai.inspectAmpkPrefix(new Uint8Array([0x41, 0x4d, 0x50, 0x4b, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]));
  assert.equal(good.ok, true);
  assert.equal(good.version, 1);
  const s = ai.summarizeReaderText(
    "AlienBrowser compiles into sub-900 KiB cold Wasm32 with zero host imports. " +
    "AlienFS provides crash-atomic A/B OPFS persistence with Castagnoli CRC-32C verification. " +
    "Lean 4 proves 543 public browser security invariants with zero sorry.",
    { maxBullets: 2, title: "V14" },
  );
  assert.equal(s.ok, true);
  assert.equal(s.bullets.length, 2);
}

// V16 Non-Core Host Audio Lifecycle: navigating away BEFORE source exists cancels pending playback & rejects synthetic play!
async function webAudioNavigateBeforeStartCancellation() {
  let started = 0, closed = 0;
  const S = { navSeq: 1, audioGen: 1, audio: { buf: { rate: 48000, channels: [new Float32Array(64)], frames: 64 }, playing: false, ctx: null, src: null } };
  let resolveResume;
  const fakeCtx = {
    state: "suspended",
    resume: () => new Promise((res) => { resolveResume = res; }),
    createBuffer: () => ({ copyToChannel() {} }),
    createBufferSource: () => ({ connect() {}, start() { started++; }, stop() {}, disconnect() {} }),
    close: () => { closed++; },
  };
  async function playChecked(ev) {
    if (ev && ev.isTrusted === false) return "blocked-untrusted";
    const nav0 = S.navSeq, gen0 = S.audioGen;
    S.audio.ctx = fakeCtx;
    await fakeCtx.resume();
    if (S.navSeq !== nav0 || S.audioGen !== gen0 || !S.audio.buf || !S.audio.ctx) return "cancelled";
    const src = fakeCtx.createBufferSource();
    src.start(0);
    return "started";
  }
  assert.equal(await playChecked({ isTrusted: false }), "blocked-untrusted", "untrusted synthetic play must fail closed");
  const pending = playChecked({ isTrusted: true });
  // Navigate away BEFORE AudioContext.resume() resolves and BEFORE source exists!
  S.navSeq++; S.audioGen++; S.audio.buf = null; fakeCtx.close(); S.audio.ctx = null;
  resolveResume();
  assert.equal(await pending, "cancelled", "navigating away before source creation must cancel pending playback");
  assert.equal(started, 0, "cancelled playback must never call source.start()");
  assert.equal(closed, 1, "navigation must close AudioContext");
}

// V17 Shell Invariants: backing-pixel localPoint inverse, same-origin HTTPS form/autofill barrier, one-shot click token, script-free V17 home.
async function v17ShellGuards() {
  const mod = await import("../../examples/alien_browser/web/browser_demo.mjs");
  const pIn = mod.localDevPointFromRect(150, 120, { left: 100, top: 20, width: 400, height: 200 }, 800, 400, 1);
  assert.deepEqual(pIn, { ix: 100, iy: 200, x: 50, y: 100, inside: true }, "2x backing inverse must scale exact device px");
  const pOut = mod.localDevPointFromRect(600, 300, { left: 100, top: 20, width: 400, height: 200 }, 800, 400, 1);
  assert.equal(pOut.inside, false, "out-of-rect pointer must report inside=false");
  assert.equal(pOut.ix, 799); assert.equal(pOut.iy, 399);
  assert.equal(mod.localDevPointFromRect(10, 10, { left: 10, top: 10, width: 0, height: 0 }, 100, 100).inside, false, "collapsed 0x0 rect must report inside=false");
  assert.equal(mod.v17SameOriginHttpsBarrier("https://app.example/login", "/submit", true), true, "same-origin HTTPS relative submit allowed");
  assert.equal(mod.v17SameOriginHttpsBarrier("https://app.example/login", "https://evil.example/steal", true), false, "cross-origin HTTPS submit blocked");
  assert.equal(mod.v17SameOriginHttpsBarrier("https://app.example/login", "http://app.example/submit", true), false, "HTTP downgrade blocked");
  assert.equal(mod.v17SameOriginHttpsBarrier("https://app.example/login", "/submit", false), false, "stale tuple mismatch blocked");
  const tok = { deadlineMs: 1000, navSeq: 3, inc: 2, consumed: false };
  assert.equal(mod.v17CheckClickToken(tok, NaN, 3, 2), false, "NaN nowMs must fail closed without consuming token");
  assert.equal(mod.v17CheckClickToken({ deadlineMs: NaN, navSeq: 3, inc: 2, consumed: false }, 900, 3, 2), false, "NaN deadlineMs must fail closed");
  assert.equal(mod.v17CheckClickToken(tok, 1001, 3, 2), false, "expired click token must fail");
  assert.equal(mod.v17CheckClickToken(tok, 900, 4, 2), false, "nav-mismatched click token must fail");
  assert.equal(mod.v17CheckClickToken(tok, 900, 3, 2), true, "fresh matching click token succeeds once");
  assert.equal(mod.v17CheckClickToken(tok, 900, 3, 2), false, "consumed one-shot click token cannot replay");
  const h = mod.homeHtml();
  assert.ok(!/<script\b/i.test(h) && !/<svg\b/i.test(h), "V18 home must remain 100% script/SVG-free");
  assert.ok(h.includes("378 KiB") && h.includes("850 Proofs"), "V18 home must reflect V18 telemetry");
  // Live Wasm E2E for scroll->tap, find->scroll (highlights stay), and find->form-edit (content_rev bumps, highlights hidden).
  const webPath = process.env.ALIEN_WEB_WASM || "";
  if (webPath && fs.existsSync(webPath)) {
    const we = (await WebAssembly.instantiate(new WebAssembly.Module(fs.readFileSync(webPath)), {})).exports;
    const TE = new TextEncoder(), TD = new TextDecoder();
    const alloc = (s) => { const b = TE.encode(s), p = we.alien_wasm_alloc(Math.max(1, b.length)); new Uint8Array(we.memory.buffer, p, b.length).set(b); return [p, BigInt(b.length)]; };
    const jp = we.alien_wasm_alloc(8192);
    const meta = () => JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_meta_json(jp, 8192n)))));
    const u = alloc("https://v17.example/"), html = alloc("<!doctype html><html><body style=\"margin:0\"><p>FindTargetAlpha</p><form action=\"/go\"><input id=\"q\" name=\"q\" value=\"hi\"></form><div style=\"height:260px\"></div><a href=\"https://v17.example/after-scroll\">AfterScrollLink</a></body></html>");
    const fb = we.alien_wasm_alloc(320 * 180 * 4);
    assert.equal(Number(we.browser_render_web_rgba(...u, ...html, 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const m0 = meta();
    const fq = alloc("FindTargetAlpha");
    const f0 = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_find_v12_json(...fq, jp, 8192n)))));
    assert.equal(f0.ok, true); assert.equal(f0.count, 1); assert.equal(f0.content_rev, m0.content_rev);
    // 1) Scroll then confirm content_rev is unchanged (Find highlights stay visible) while frame_id advances, and tap works on scrolled link!
    assert.equal(Number(we.browser_web_scroll_rgba(240n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const m1 = meta();
    assert.ok(m1.frame_id > m0.frame_id, "scroll must advance frame_id");
    assert.equal(m1.content_rev, f0.content_rev, "pure scroll keeps content_rev so Find highlights stay visible");
    // Stale fid0 tap rejected; fresh fid1 tap hits the scrolled-into-view link!
    const staleTap = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_dev_json(BigInt(m0.frame_id), 20n, 20n, jp, 8192n)))));
    assert.equal(staleTap.ok, false); assert.equal(staleTap.stale, true);
    let hitNav = "";
    for (let y = 4; y < 176 && !hitNav; y += 8) {
      const ck = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_dev_json(BigInt(m1.frame_id), 24n, BigInt(y), jp, 8192n)))));
      if (ck.ok && ck.nav_url) hitNav = ck.nav_url;
    }
    assert.equal(hitNav, "https://v17.example/after-scroll", "fresh frame_id tap after scroll must activate link");
    // 2) Scroll back, edit form field, repaint -> content_rev MUST advance so Find highlights hide!
    assert.equal(Number(we.browser_web_scroll_rgba(0n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const m2 = meta();
    let ctlId = "";
    for (let y = 4; y < 140 && !ctlId; y += 6) {
      const ck = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_dev_json(BigInt(m2.frame_id), 30n, BigInt(y), jp, 8192n)))));
      if (ck.ok && ck.info && ck.info.ctl) ctlId = ck.info.ctl;
    }
    assert.ok(ctlId.length > 0, "must locate input control via dev_click");
    const ca = alloc(ctlId), va = alloc("edited");
    const ed = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_set_input_json(...ca, ...va, 0n, jp, 8192n)))));
    assert.equal(ed.ok, true);
    assert.equal(Number(we.browser_web_scroll_rgba(0n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const m3 = meta();
    assert.ok(m3.content_rev > f0.content_rev, "form edit + repaint must advance content_rev so stale Find highlights hide");
    // 3) V17-BUG-1: multi-char keyboard edits on password input maintain exact masked star count & redact plaintext
    const pwHtml = alloc("<!doctype html><html><body><form action=\"https://v17.example/login\"><input id=\"pw\" type=\"password\" name=\"pw\"></form></body></html>");
    assert.equal(Number(we.browser_render_web_rgba(...u, ...pwHtml, 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const keyCall = (k) => { const ka = alloc(k); const n = Number(we.browser_web_key_json(...ka, 0n, jp, 8192n)); return JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, n))); };
    assert.equal(keyCall("Tab").ok, true);
    const kp1 = keyCall("a"); assert.equal(kp1.ok, true); assert.equal(kp1.changed, true); assert.equal(kp1.value, "");
    const kp2 = keyCall("b"); assert.equal(kp2.ok, true); assert.equal(kp2.changed, true); assert.equal(kp2.value, "");
    const findStr = (q) => { const qa = alloc(q); const n = Number(we.browser_web_find_v12_json(...qa, jp, 8192n)); return JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, n))); };
    assert.equal(findStr("**").count, 1, "two typed password chars must render two masked stars");
    assert.equal(findStr("a").count, 0, "plaintext password char must never leak into rendered page");
    const kp3 = keyCall("Backspace"); assert.equal(kp3.ok, true); assert.equal(kp3.changed, true); assert.equal(kp3.value, "");
    assert.equal(findStr("**").count, 0, "backspace must reduce password mask from 2 stars to 1");
    assert.equal(findStr("*").count, 1, "one masked star must remain after backspace");
    // 4) V17-BUG-2: same-document V16/V17 apply_js_state_json must preserve root scroll offset across fence watermark update
    const tallHtml = alloc("<!doctype html><html><body>" + "<p>line</p>".repeat(80) + "</body></html>");
    assert.equal(Number(we.browser_render_web_rgba(...u, ...tallHtml, 320n, 180n, 16n, 180n, 0n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const jsState = alloc(JSON.stringify({ state: {}, logs: [], click_keys: [], scripts_ran: 1, nav_seq: 1, realm_incarnation: 1, state_turn_id: 1 }));
    const ajsN = Number(we.browser_web_apply_js_state_json(...jsState, jp, 8192n));
    assert.equal(JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, ajsN))).ok, true);
    assert.equal(Number(we.browser_web_scroll_root_rgba(999n, 0n, 320n, 180n, 16n, 0n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const fbAfterJs = new Uint8Array(320 * 180 * 4);
    fbAfterJs.set(new Uint8Array(we.memory.buffer, fb, 320 * 180 * 4));
    assert.equal(Number(we.browser_web_scroll_rgba(0n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    const fbAtZero = new Uint8Array(we.memory.buffer, fb, 320 * 180 * 4);
    let diffZero = false;
    for (let i = 0; i < fbAfterJs.length; i++) { if (fbAfterJs[i] !== fbAtZero[i]) { diffZero = true; break; } }
    assert.equal(diffZero, true, "same-document V16/V17 apply_js_state_json must not reset root scroll to 0");
    // 5) Typed password state survives a same-document V16 JS state turn: masked stars stay and pwd-ephem still edits.
    const pw2 = alloc("<!doctype html><html><body><form action=\"https://v17.example/login\"><input id=\"pw2\" type=\"password\" name=\"pw2\"></form></body></html>");
    assert.equal(Number(we.browser_render_web_rgba(...u, ...pw2, 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    assert.equal(keyCall("Tab").ok, true); assert.equal(keyCall("x").changed, true); assert.equal(keyCall("y").changed, true);
    assert.equal(findStr("**").count, 1, "two typed password chars render two masked stars before the JS turn");
    const pwJs = alloc(JSON.stringify({ state: {}, logs: [], click_keys: [], scripts_ran: 1, nav_seq: 1, realm_incarnation: 1, state_turn_id: 2 }));
    const pwAj = Number(we.browser_web_apply_js_state_json(...pwJs, jp, 8192n));
    assert.equal(JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, pwAj))).ok, true);
    assert.equal(findStr("**").count, 1, "same-document JS state turn must keep the masked stars");
    const pwBs = keyCall("Backspace");
    assert.equal(pwBs.changed, true, "same-document JS state turn must keep tuple-bound pwd-ephem editable");
    assert.equal(findStr("**").count, 0); assert.equal(findStr("*").count, 1);
  } else {
    console.log("[SKIP] browser_demo proxy race: v17ShellGuards live Wasm scroll->tap/find checks (ALIEN_WEB_WASM not set)");
  }
}

async function v18ShellGuardsAndFourTierWasmE2e() {
  assert.equal(stripChromeBidi("pay\u202Emoc.live\u202C.com"), "paymoc.live.com");
  assert.equal(stripChromeBidi("a\u061Cb\u200Ec\u200Fd\u2066e\u2067f\u2068g\u2069h"), "abcdefgh");
  assert.equal(stripChromeBidi(null), "");

  assert.equal(canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7 }), true);
  assert.equal(canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, blitInFlight: true }), false);
  assert.equal(canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, resizeInFlight: true }), false);
  assert.equal(canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, navPending: true }), false);
  assert.equal(canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, modalOpen: true }), false);
  assert.equal(canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 0 }), false);
  // R1 Surface 6 pins: reject wrapped negative frame IDs, missing frameInteractive, missing commit exports, memory64, & reset-free race
  assert.equal(canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: -4294967295 }), false);
  assert.equal(canDispatchPageInput({ hasFrame: true, presentedFrameId: 7 }), false);
  let blitRan = false;
  assert.equal(atomicHostCommitFrame({ e: {} }, 7, () => { blitRan = true; }), false);
  assert.equal(blitRan, false, "atomicHostCommitFrame must fail closed before blit when exports missing");
  assert.equal(atomicHostCommitFrame({ e: { browser_web_prepare_commit_frame: () => 1n } }, 7, () => { blitRan = true; }), false);
  assert.equal(blitRan, false);
  const mem64 = new Uint8Array([0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00, 0x05, 0x04, 0x01, 0x05, 0x01, 0x10]);
  assert.equal(validateWasmMemoryCeiling(mem64, 1024, false), false, "memory64 must be rejected");
  assert.equal(validateWasmMemoryCeiling(new Uint8Array([0xff, 0xff, 0xff, 0xff, 1, 0, 0, 0, 5, 4, 1, 1, 1, 10]), 1024, false), false, "bad magic rejected");
  // Imported exception tag (kind=4 in import section) must be rejected when requireNoEh=true
  const importedTagWasm = new Uint8Array([
    0x00, 0x61, 0x73, 0x6d, 0x01, 0x00, 0x00, 0x00,
    0x02, 0x08, 0x01, 0x01, 0x61, 0x01, 0x62, 0x04, 0x00, 0x00,
    0x05, 0x04, 0x01, 0x01, 0x01, 0x0a,
  ]);
  assert.equal(validateWasmMemoryCeiling(importedTagWasm, 1024, true), false, "imported EH tag must be rejected when requireNoEh=true");
  assert.equal(validateWasmMemoryCeiling(importedTagWasm, 1024, false), true, "imported EH tag permitted when requireNoEh=false");
  const freedScratch = [];
  const fakeW = new AlienWasm({
    memory: { buffer: new ArrayBuffer(4096) },
    alien_wasm_alloc: () => 64,
    alien_wasm_free: (p, n) => { freedScratch.push([p, n]); },
    alien_wasm_reset: () => {},
  });
  fakeW.imgScratch = { ptr: 128, cap: 256 };
  fakeW.withStrings(["abc"], () => { fakeW.recover("trap"); });
  assert.equal(fakeW.imgScratch.ptr, 0, "recover() must clear imgScratch");
  assert.ok(freedScratch.some(([p, n]) => p === 128 && n === 256), "recover() must free imgScratch");

  const calls = [];
  const mockOk = { e: {
    browser_web_prepare_commit_frame: (id) => { calls.push(["prep", Number(id)]); return 1n; },
    browser_web_finalize_commit_frame: (id) => { calls.push(["fin", Number(id)]); return 1n; },
    browser_web_abort_frame: (id) => { calls.push(["abort", Number(id)]); return 1n; },
  } };
  assert.equal(atomicHostCommitFrame(mockOk, 5, () => calls.push(["blit", 5])), true);
  assert.deepEqual(calls, [["prep", 5], ["blit", 5], ["fin", 5]]);

  const abortOnThrow = [];
  const mockThrow = { e: {
    browser_web_prepare_commit_frame: () => 1n,
    browser_web_finalize_commit_frame: () => 1n,
    browser_web_abort_frame: (id) => { abortOnThrow.push(Number(id)); return 1n; },
  } };
  assert.equal(atomicHostCommitFrame(mockThrow, 9, () => { throw new Error("putImageData failed"); }), false);
  assert.deepEqual(abortOnThrow, [9]);

  const abortOnFinFail = [];
  const mockFinFail = { e: {
    browser_web_prepare_commit_frame: () => 1n,
    browser_web_finalize_commit_frame: () => 0n,
    browser_web_abort_frame: (id) => { abortOnFinFail.push(Number(id)); return 1n; },
  } };
  assert.equal(atomicHostCommitFrame(mockFinFail, 11, () => {}), false);
  assert.deepEqual(abortOnFinFail, [11]);

  const webPath = process.env.ALIEN_WEB_WASM || "";
  if (webPath && fs.existsSync(webPath)) {
    const wb = fs.readFileSync(webPath);
    const wm = new WebAssembly.Module(wb);
    assert.equal(WebAssembly.Module.imports(wm).length, 0, "V18 cold web Wasm must have 0 imports");
    const wi = new WebAssembly.Instance(wm, {});
    const we = wi.exports;
    const jp = we.alien_wasm_alloc(8192);
    const stN = Number(we.browser_web_status_json(jp, 8192n));
    const stObj = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, stN)));
    assert.equal(stObj.version, "18.0");
    assert.equal(stObj.lean4_theorems, 850);
    assert.equal(stObj.imgdec_sandbox_64m, true);
    const alloc = (s) => { const bs = TE.encode(s); const p = we.alien_wasm_alloc(bs.length || 1); new Uint8Array(we.memory.buffer, p, bs.length).set(bs); return [p, BigInt(bs.length)]; };
    const u = alloc("https://v18.example/");
    const fb = we.alien_wasm_alloc(320 * 180 * 4);
    const hText = alloc("<!doctype html><html><body><h1>Plain V18</h1></body></html>");
    assert.equal(Number(we.browser_render_web_rgba(...u, ...hText, 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    assert.equal(Number(we.browser_web_has_inline_media()), 0, "text-only page reports 0 inline media");
    const mN = Number(we.browser_web_meta_json(jp, 8192n));
    const mObj = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, mN)));
    const fid = BigInt(mObj.frame_id);
    // Finalize WITHOUT prepare must fail closed!
    assert.equal(Number(we.browser_web_finalize_commit_frame(fid)), 0, "finalize without prepare must fail");
    // Prepare moves pframe -> staged-pf and sets live pframe NON-INTERACTIVE while blit is in flight!
    assert.equal(Number(we.browser_web_prepare_commit_frame(fid)), 1);
    const midN = Number(we.browser_web_click_dev_json(fid, 10n, 10n, jp, 8192n));
    const midObj = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, midN)));
    assert.equal(midObj.ok, false, "click between prepare and finalize must be rejected by renderer");
    assert.equal(midObj.stale, true);
    // Finalize promotes staged-pf -> interactive pframe!
    assert.equal(Number(we.browser_web_finalize_commit_frame(fid)), 1);
    const postN = Number(we.browser_web_click_dev_json(fid, 10n, 10n, jp, 8192n));
    assert.equal(JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, postN))).ok, true);
    // Abort with fid=0 wildcard is rejected; abort with matching fid clears pframe!
    assert.equal(Number(we.browser_web_abort_frame(0n)), 0, "fid<=0 wildcard abort must be rejected");
    assert.equal(Number(we.browser_web_abort_frame(fid)), 1);
    assert.equal(Number(we.browser_web_prepare_commit_frame(fid)), 0, "aborted frame cannot commit");
    // parse_gen-bound form restore: wrong parse_gen rejected, matching parse_gen succeeds
    const curGen = BigInt(we.browser_web_dom_tree_rev());
    const fr = alloc(JSON.stringify({ state: { "n:1:2": "saved", "p:1:3": "secret" }, logs: [], click_keys: [], scripts_ran: 0 }));
    assert.equal(Number(we.browser_web_stage_form_restore_json(curGen + 99n, ...fr)), -1, "wrong parse_gen form restore rejected");
    assert.ok(Number(we.browser_web_stage_form_restore_json(curGen, ...fr)) >= 1, "matching parse_gen form restore succeeds");
    // Memory ceiling validator rejects 256 MiB web.wasm for imgdec slot
    assert.equal(validateWasmMemoryCeiling(wb, 1024, true), false, "256 MiB web.wasm must fail 64 MiB ceiling check");
    // Hostile Wasm binary bypass checks: bad magic, imported unbounded memory, memory64 flags, min>max, 6-byte LEB128 wrap, dup sec 5
    assert.equal(validateWasmMemoryCeiling(new Uint8Array([0, 0, 0, 0, 0, 0, 0, 0, 5, 4, 1, 1, 1, 1])), false, "bad magic rejected");
    assert.equal(validateWasmMemoryCeiling(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, 2, 8, 1, 1, 101, 1, 109, 2, 0, 1, 5, 4, 1, 1, 1, 1])), false, "imported memory rejected");
    assert.equal(validateWasmMemoryCeiling(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, 5, 4, 1, 5, 1, 1])), false, "memory64 flag rejected");
    assert.equal(validateWasmMemoryCeiling(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, 5, 5, 1, 1, 0xd0, 0x0f, 1])), false, "min>max rejected");
    assert.equal(validateWasmMemoryCeiling(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, 5, 9, 1, 1, 1, 0x81, 0x80, 0x80, 0x80, 0x80, 0x00])), false, "6-byte LEB128 wrap rejected");
    assert.equal(validateWasmMemoryCeiling(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, 5, 4, 1, 1, 1, 1, 5, 1, 0])), false, "duplicate memory section rejected");
    assert.equal(validateWasmMemoryCeiling(new Uint8Array([0x00, 0x61, 0x73, 0x6d, 1, 0, 0, 0, 5, 4, 1, 1, 1, 16])), true, "valid bounded 32-bit Wasm accepted");
    const hSvg = alloc("<!doctype html><html><body><svg width='24' height='24'><rect width='24' height='24' fill='#0ea5e9'/></svg></body></html>");
    assert.equal(Number(we.browser_render_web_rgba(...u, ...hSvg, 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4))), 320 * 180 * 4);
    assert.equal(Number(we.browser_web_has_inline_media()), 1, "SVG page triggers lazy imgdec load");
  }

  const imgdecPath = process.env.ALIEN_IMGDEC_WASM || "";
  if (imgdecPath && fs.existsSync(imgdecPath)) {
    const ib = fs.readFileSync(imgdecPath);
    assert.equal(validateWasmMemoryCeiling(ib, 1024, true), true, "imgdec.wasm must pass 64 MiB + no-eh ceiling check");
    const im = new WebAssembly.Module(ib);
    assert.equal(WebAssembly.Module.imports(im).length, 0, "64 MiB imgdec sandbox must have 0 imports");
    const ii = new WebAssembly.Instance(im, {});
    const iw = new AlienWasm(ii.exports);
    const st = iw.callJson("browser_imgdec_status_json", []);
    assert.equal(st.ok, true);
    assert.equal(st.max_pages, 1024);
    assert.equal(st.max_bytes, 67108864);
    const items = extractInlineMediaViaImgdecWasm(iw, "<html><body><svg width='16' height='16'><rect width='16' height='16' fill='#00e5ff'/></svg></body></html>", 8);
    assert.equal(items.length, 1);
    assert.equal(items[0].key, "iseq:0");
    const dec = decodeImageViaImgdecWasm(iw, TE.encode(items[0].payload), false);
    assert.ok(dec && dec.w === 16 && dec.h === 16 && dec.rgba.length === 16 * 16 * 4, "64 MiB imgdec sandbox decodes SVG to exact RGBA");
  }

  const jsPath = process.env.ALIEN_JS_WASM || "";
  if (jsPath && fs.existsSync(jsPath)) {
    const jb = fs.readFileSync(jsPath);
    const jm = new WebAssembly.Module(jb);
    assert.equal(WebAssembly.Module.imports(jm).length, 0);
    const ji = new WebAssembly.Instance(jm, {});
    const jw = new AlienWasm(ji.exports);
    if (jw.e.browser_js_v18_eval_es6_json) {
      const res = jw.withStrings(["const add = (a,b) => a+b; console.log(`v18=${add(9,9)}`);", "https://v18.example"], (s, o) =>
        jw.callJson("browser_js_v18_eval_es6_json", [...s, ...o]));
      assert.equal(res.ok, true);
      assert.equal(res.version, 18);
      assert.deepEqual(res.logs, ["v18=18"]);
    }
  }
}

for (const t of [claimedStreamWins, heldResultAfterClaimedFailure, reclaimAfterFailure, firstFinisherWithoutPartials, allFailAndAbort, boundedSubresourceStream, overlayAndAmlFollowGuards, streamingFieldResetAndUnknownControl, bootValidationFallback, alienWasmRecoveryAndOomGuards, splitMediaDecodeAndPaintE2e, lazyJsWasmWorkerE2e, alienFsPersistAbRecoveryE2e, readerAiLazyModuleE2e, webAudioNavigateBeforeStartCancellation, v17ShellGuards, v18ShellGuardsAndFourTierWasmE2e]) {
  await t();
  console.log(`[PASS] browser_demo proxy race: ${t.name}`);
}
console.log("PASS_BROWSER_DEMO_RACE");
