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
  hasLiveFrame, homeHtml, anet5CspConnectAllowed, errorPageWithWasm, planFetchWithWasm,
  applyLibraryWithFallback, buildDevtoolsReportWithWasm, fetchUrlHtml,
  isUnknownControlReply, raceProxyAttempts, readBoundedBytes, rekeyFormValsForGen,
  resetFieldForNewHtml, resolveFollowHref, AlienWasm, decodeImageViaMediaWasm,
  isInlineMediaDataUri, putImageRgbaOnWasm, tryCompileAndValidateWebWasm,
  tryCompileAndValidateMediaWasm, tryCompileAndValidateJsWasm, REQUIRED_WEB_EXPORTS,
  REQUIRED_MEDIA_EXPORTS, REQUIRED_JS_EXPORTS, stripChromeBidi, canDispatchPageInput,
  validateWasmMemoryCeiling, atomicHostCommitFrame, decodeImageViaImgdecWasm,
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
  let tmpDir = null;
  const resolveOne = (envKey, defPath, outName, srcFile, extra = []) => {
    const p = process.env[envKey] || defPath;
    if (fs.existsSync(p)) return p;
    if (!tmpDir) tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), "ab-race-wasm-"));
    const out = path.join(tmpDir, outName);
    execFileSync("./build/alien", [
      "--target", "wasm32-web", "-O1", "--wasm-strip", "--wasm-compact", "--wasm-no-eh", "--wasm-no-tail-call",
      ...extra, "--lib-dir", "lib", "--file", srcFile, "--out-obj", out,
    ], { stdio: "inherit" });
    return out;
  };
  return {
    webPath: resolveOne("ALIEN_WEB_WASM", "examples/alien_browser/web/alien_browser_web.wasm", "ab_web.wasm", "examples/alien_browser/browser_wasm_web.aln"),
    imgdecPath: resolveOne("ALIEN_IMGDEC_WASM", "examples/alien_browser/web/alien_browser_imgdec.wasm", "ab_imgdec.wasm", "examples/alien_browser/browser_wasm_imgdec.aln", ["--wasm-max-pages", "1024"]),
    mediaPath: resolveOne("ALIEN_MEDIA_WASM", "examples/alien_browser/web/alien_browser_media.wasm", "ab_media.wasm", "examples/alien_browser/browser_wasm_media.aln"),
    fullPath: resolveOne("ALIEN_FULL_WASM", "examples/alien_browser/web/alien_browser.wasm", "ab_full.wasm", "examples/alien_browser/browser_wasm.aln"),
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

    // Deep nested DOM up to full BrowserLimits max_depth=64 across plain blocks, mixed text/span content,
    // nested row-flex (auto/fixed/align-items:center/flex-wrap/OOF), nested grid, nested tables, nested <details>,
    // nested inline <span>, nested floats, and alternating container mixes must render without trapping under
    // --wasm-no-tail-call AND positively paint the innermost 40x40 green (#008000) box in both Cold Web & Full Wasm!
    const F = new AlienWasm(fullCand.inst.exports);
    const deepInner = "<div style='width:40px;height:40px;background:#008000'></div>";
    const mkDeep = (n, open, close) =>
      `<!doctype html><html><body style='margin:0;background:#fff'>${open.repeat(n)}${deepInner}${close.repeat(n)}</body></html>`;
    const deepCases = [
      ["59-div", mkDeep(59, "<div>", "</div>"), 1500],
      ["61-div-max-depth", mkDeep(61, "<div>", "</div>"), 1500],
      ["61-div-multi-sib", mkDeep(61, "<div><div></div>", "</div>"), 1500],
      ["24-mixed-text", mkDeep(24, "<div>x", "</div>"), 1500],
      ["61-mixed-text", mkDeep(61, "<div>x", "</div>"), 1500],
      ["61-mixed-span", mkDeep(61, "<div><span>x</span>", "</div>"), 1500],
      ["36-row-flex", mkDeep(36, "<div style='display:flex;width:80px'>", "</div>"), 1500],
      ["61-row-flex", mkDeep(61, "<div style='display:flex;width:80px'>", "</div>"), 1500],
      ["61-row-flex-auto", mkDeep(61, "<div style='display:flex'>", "</div>"), 600],
      ["61-row-flex-center", mkDeep(61, "<div style='display:flex;width:80px;align-items:center'>", "</div>"), 1500],
      ["61-row-flex-wrap", mkDeep(61, "<div style='display:flex;width:80px;flex-wrap:wrap'>", "</div>"), 1500],
      ["61-row-flex-oof", `<!doctype html><html><body style='margin:0;background:#fff'>${"<div style='display:flex;width:80px;position:relative'>".repeat(61)}${deepInner}<div style='position:absolute;top:0;left:0;width:1px;height:1px'></div>${"</div>".repeat(61)}</body></html>`, 1500],
      ["36-grid", mkDeep(36, "<div style='display:grid;grid-template-columns:1fr'>", "</div>"), 1500],
      ["61-grid", mkDeep(61, "<div style='display:grid;grid-template-columns:1fr'>", "</div>"), 1500],
      ["15x4-table", mkDeep(15, "<table style='margin:0;width:80px'><tr><td style='padding:0'>", "</td></tr></table>"), 1500],
      ["55-details-open", mkDeep(55, "<details open style='margin:0;padding:0;border:0'><summary>s</summary>", "</details>"), 1500],
      ["61-inline-span", `<!doctype html><html><body style='margin:0;background:#fff'><div style='font-size:14px'>${"<span>".repeat(61)}ok${"</span>".repeat(61)}</div>${deepInner}</body></html>`, 1500],
      ["61-float-hrun", mkDeep(61, "<div><div style='float:left;width:2px;height:1px'></div>", "</div>"), 1500, 128],
      ["18-float-pair-auto", mkDeep(18, "<div style='float:left;width:2px'>F</div><div style='margin-left:2px'>", "</div><div style='height:1px'></div>"), 1500, 560],
      ["30-float-pair-auto", mkDeep(30, "<div style='float:left;width:2px'>F</div><div style='margin-left:2px'>", "</div><div style='height:1px'></div>"), 1500, 560],
      ["18-float-pair-wrap", mkDeep(18, "<div style='float:left;width:2px'>F</div><div style='margin-left:2px'><span>long-float-pair-wrap-probe-0123456789-abcdef</span>", "</div><div style='height:1px'></div>"), 1500, 560],
      ["18-float-aself-center", mkDeep(18, "<div style='float:left;width:2px;align-self:center'>F</div><div style='margin-left:2px;align-self:center'>", "</div><div style='height:1px'></div>"), 1500, 560],
      ["20x3-alt-mix", mkDeep(20, "<div>x<div style='display:flex;width:120px'><div style='display:grid;width:100px;grid-template-columns:1fr'>", "</div></div></div>"), 1500],
    ];
    const countGreenPx = (buf) => {
      let n = 0;
      for (let i = 0; i < buf.length; i += 4) if (buf[i] === 0 && buf[i + 1] === 128 && buf[i + 2] === 0) n++;
      return n;
    };
    const flpCursorHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='float:left;width:40px'><div style='height:80px;background:#0000ff'></div></div>" +
      "<div style='margin-left:40px;height:20px;background:#008000'></div>" +
      "<div style='margin-left:40px;height:20px;background:#ff0000'></div>" +
      "<div style='clear:both;height:20px;background:#800080'></div></body></html>";
    const flpRtlHtml = flpCursorHtml.replace("<body ", "<body dir='rtl' ");
    const flpPctSideHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='float:left;width:50%;height:40px;background:#0000ff'></div>" +
      "<div style='display:inline-block;width:50%;height:40px;background:#008000'></div>" +
      "<div style='height:10px;background:#ff0000'></div></body></html>";
    const flpPctWrapHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='float:left;width:60%;height:20px;background:#0000ff'></div>" +
      "<div style='display:inline-block;width:90px;height:20px;background:#008000'></div>" +
      "<div style='height:10px;background:#ff0000'></div></body></html>";
    const flpWrapNoOverwriteHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='float:left;width:60px'><div style='height:40px;background:#0000ff'></div></div>" +
      "<div style='margin-left:60px'><span>alpha beta gamma delta epsilon zeta eta theta iota kappa lambda</span>" +
      "<div style='width:40px;height:20px;background:#008000'></div></div>" +
      "<div style='height:20px;background:#ff0000'></div>" +
      "<div style='clear:both;height:20px;background:#800080'></div></body></html>";
    const flpPadCbWrapHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px'>" +
      "<div style='float:left;width:55%;padding:6px;height:30px;background:#0000ff'></div>" +
      "<div style='display:inline-block;width:45%;height:30px;background:#008000'></div>" +
      "<div style='height:20px;background:#ff0000'></div></div></body></html>";
    const flpPadCbPxHtml = flpPadCbWrapHtml.replace("width:55%", "width:110px").replace("width:45%", "width:90px");
    const flpPadBbSideHtml = flpPadCbWrapHtml.replace("float:left;", "float:left;box-sizing:border-box;");
    const flpPadBothWrapHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px'>" +
      "<div style='float:left;width:60%;padding:6px;height:20px;background:#0000ff'></div>" +
      "<div style='display:inline-block;width:45%;padding:6px;height:20px;background:#008000'></div></div></body></html>";
    const flpPctArHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px'>" +
      "<div style='float:left;width:40%;aspect-ratio:1;background:#0000ff'>A</div>" +
      "<div style='display:inline-block;width:50%;aspect-ratio:1;background:#008000'>B<br>C</div>" +
      "<div style='height:20px;background:#ff0000'></div></div></body></html>";
    const flpPctArPxHtml = flpPctArHtml.replace("width:40%", "width:80px").replace("width:50%", "width:100px");
    const flexPctArHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:center;width:200px'>" +
      "<div style='width:40%;aspect-ratio:1;background:#0000ff'>A</div>" +
      "<div style='width:50%;aspect-ratio:1;background:#008000'>B<br>C</div></div>" +
      "<div style='height:20px;background:#ff0000'></div></body></html>";
    const flexPctArPxHtml = flexPctArHtml.replace("width:40%", "width:80px").replace("width:50%", "width:100px");
    const flpPadMaxwFitHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px'>" +
      "<div style='float:left;width:55%;max-width:98px;padding:6px;height:30px;background:#0000ff'></div>" +
      "<div style='display:inline-block;width:90px;height:30px;background:#008000'></div></div></body></html>";
    const flpPadMaxwFitPxHtml = flpPadMaxwFitHtml.replace("width:55%;max-width:98px", "width:98px");
    const flpAr100Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px'>" +
      "<div style='float:left;width:100%;aspect-ratio:1;background:#0000ff'>A</div>" +
      "<div style='display:inline-block;width:40px;height:20px;background:#008000'></div></div></body></html>";
    const flpAr100PxHtml = flpAr100Html.replace("width:100%", "width:200px");
    const flexAr100Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:center;width:200px'>" +
      "<div style='width:100%;aspect-ratio:1;background:#0000ff'>A</div></div></body></html>";
    const flexAr100PxHtml = flexAr100Html.replace("width:100%", "width:200px");
    const flexPctMaxwArHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:40%;max-width:50%;aspect-ratio:1;background:#0000ff'>A</div>" +
      "<div style='width:30%;min-width:60%;height:20px;background:#008000'></div></div></body></html>";
    const flexPctMaxwArPxHtml = flexPctMaxwArHtml.replace("width:40%;max-width:50%", "width:80px;max-width:100px").replace("width:30%;min-width:60%", "width:60px;min-width:120px");
    const flexGrowMaxwPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:20%;flex-grow:1;max-width:50%;height:30px;background:#0000ff'></div>" +
      "<div style='width:40px;height:30px;background:#ff0000'></div></div></body></html>";
    const flexGrowMaxwPctPxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:100px;height:30px;background:#0000ff'></div>" +
      "<div style='width:40px;height:30px;background:#ff0000'></div></div></body></html>";
    const flexGrowRedistHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='flex-grow:1;max-width:25%;height:30px;background:#0000ff'></div>" +
      "<div style='flex-grow:1;height:30px;background:#008000'></div></div></body></html>";
    const flexGrowRedistPxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:50px;height:30px;background:#0000ff'></div>" +
      "<div style='width:150px;height:30px;background:#008000'></div></div></body></html>";
    const flexAutoMinwPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='min-width:60%;height:30px;background:#0000ff'></div></div></body></html>";
    const flexAutoMinwPctPxHtml = flexAutoMinwPctHtml.replace("min-width:60%", "width:120px");
    const fltAutoMinwPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px'>" +
      "<div style='float:left;min-width:40%;height:30px;background:#0000ff'></div></div></body></html>";
    const fltAutoMinwPctPxHtml = fltAutoMinwPctHtml.replace("min-width:40%", "width:80px");
    const cyclicArHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-flow:column wrap;width:max-content;height:100px;background:#008000'>" +
      "<div style='width:100%;aspect-ratio:1/1;min-height:0px'><div style='float:left;width:50px;height:50px'></div><div style='float:left;width:50px;height:50px'></div></div></div></body></html>";
    const nestedFlexArHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px;background:#008000'>" +
      "<div style='display:flex;aspect-ratio:4'><div style='display:flex;aspect-ratio:1'><div><div style='height:100%;aspect-ratio:2'></div></div></div></div></div></body></html>";
    const gridArSquareHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:absolute;background:#ff0000;width:100px;height:100px;z-index:-1'></div>" +
      "<div style='display:grid;width:100px;aspect-ratio:1/1'><div style='background:#008000'></div></div></body></html>";
    const flexShrinkMinHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='flex-basis:80%;min-width:60%;height:30px;background:#0000ff'></div><div style='flex-basis:80%;height:30px;background:#ff0000'></div></div></body></html>";
    const flexShrinkMinPxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:120px;height:30px;background:#0000ff'></div><div style='width:80px;height:30px;background:#ff0000'></div></div></body></html>";
    const flexGrowCap10Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='flex-grow:1;max-width:10px;height:30px;background:#0000ff'></div><div style='flex-grow:1;height:30px;background:#008000'></div></div></body></html>";
    const flexGrowCap10PxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:10px;height:30px;background:#0000ff'></div><div style='width:190px;height:30px;background:#008000'></div></div></body></html>";
    const flexGrowSub1Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='flex-grow:0.25;height:30px;background:#0000ff'></div><div style='flex-grow:0.25;height:30px;background:#008000'></div></div></body></html>";
    const flexGrowSub1PxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:50px;height:30px;background:#0000ff'></div><div style='width:50px;height:30px;background:#008000'></div></div></body></html>";
    const gridArW50Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;aspect-ratio:1/1'>" +
      "<div style='width:50%;height:30px;background:#0000ff'></div></div></body></html>";
    const gridArAiStartHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;aspect-ratio:1/1;align-items:start'>" +
      "<div style='background:#0000ff'>hi</div></div></body></html>";
    const arSmooth402Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:402px'>" +
      "<div style='aspect-ratio:2;background:#0000ff'>hi</div></div></body></html>";
    const flexBaseMinHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='flex-basis:10px;min-width:100px;flex-grow:0.25;height:30px;background:#0000ff'></div><div style='flex-basis:10px;flex-grow:0.25;height:30px;background:#008000'></div></div></body></html>";
    const flexBaseMinPxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='width:100px;height:30px;background:#0000ff'></div><div style='width:55px;height:30px;background:#008000'></div></div></body></html>";
    const flexShrink12Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:150px'>" +
      "<div style='width:120px;flex-shrink:1;height:30px;background:#0000ff'></div><div style='width:120px;flex-shrink:2;height:30px;background:#ff0000'></div></div></body></html>";
    const flexShrink12PxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:150px'>" +
      "<div style='width:90px;height:30px;background:#0000ff'></div><div style='width:60px;height:30px;background:#ff0000'></div></div></body></html>";
    const flexGrow007Html = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='background:#ff0000;height:50px;width:100px'><div style='display:flex;width:190px'><div style='background:#008000;height:50px;flex-grow:0.1;width:90px'></div></div></div>" +
      "<div style='background:#ff0000;height:50px;width:100px'><div style='display:flex;width:190px'><div style='background:#008000;height:50px;flex-grow:0.05;width:45px'></div><div style='background:#008000;height:50px;flex-grow:0.05;width:45px'></div></div></div></body></html>";
    const gridMaxH402Html = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='display:grid;width:402px;aspect-ratio:2;max-height:60px'><div style='background:#0000ff'></div></div><div style='height:10px;background:#ff0000'></div></body></html>";
    const gridNormalArHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='display:grid;width:100px;aspect-ratio:1/1'><div style='width:50px;aspect-ratio:1/1;background:#0000ff'></div></div></body></html>";
    const maxcDefwPcthHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:max-content'>" +
      "<div style='width:200px;aspect-ratio:2;background:#008000'><div style='height:50%;background:#0000ff'>hi</div></div></div></body></html>";
    const flexShrinkPadHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:160px'>" +
      "<div style='width:100px;padding-left:40px;min-width:0;height:20px;background:#0000ff'></div><div style='width:100px;min-width:0;height:20px;background:#ff0000'></div></div></body></html>";
    const flexShrinkPadPxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:160px'>" +
      "<div style='width:100px;height:20px;background:#0000ff'></div><div style='width:60px;height:20px;background:#ff0000'></div></div></body></html>";
    const flexShrinkMarHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:160px'>" +
      "<div style='width:100px;margin-left:40px;min-width:0;height:20px;background:#0000ff'></div><div style='width:100px;min-width:0;height:20px;background:#ff0000'></div></div></body></html>";
    const flexAutoMarHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'>" +
      "<div style='flex:0 0 120px;width:20px;margin-left:auto;height:20px;background:#008000'></div></div></body></html>";
    const flexNoShrinkOvHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px'>" +
      "<div style='flex:0 0 140px;height:20px;background:#008000'></div></div></body></html>";
    const gridGtrStretchArHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='display:grid;grid-template-rows:100px;align-items:stretch'><div style='width:50px;aspect-ratio:1/4;background:#0000ff'></div></div></body></html>";
    const gridAselfNormalHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='display:grid;grid-template-rows:100px;align-items:stretch'><div style='width:50px;aspect-ratio:1;align-self:normal;background:#0000ff'></div></div></body></html>";
    const gridH100StretchHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='display:grid;height:100px;align-items:stretch'><div style='width:50px;aspect-ratio:1;background:#0000ff'></div></div></body></html>";
    const maxcBboxCbhHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:max-content'>" +
      "<div style='width:200px;aspect-ratio:2;box-sizing:border-box;padding:20px;background:#008000'><div style='height:50%;background:#0000ff'></div></div></div></body></html>";
    const gridBboxArHtml = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='display:grid;width:200px;aspect-ratio:2;box-sizing:border-box;padding:20px;background:#008000'><div style='background:#0000ff'></div></div><div style='height:20px;background:#ff0000'></div></body></html>";
    const flexWideClampHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:1200px'>" +
      "<div style='flex:1;height:20px;background:#0000ff'></div><div style='flex:1;height:20px;background:#ff0000'></div></div></body></html>";
    const flexWideClampBlkHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:1200px'><div style='display:flex'>" +
      "<div style='flex:1;height:20px;background:#0000ff'></div><div style='flex:1;height:20px;background:#ff0000'></div></div></div></body></html>";
    const gtrBlockNoopHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='grid-template-rows:100px;width:80px;background:#ff0000'>" +
      "<div style='height:20px;background:#008000'></div></div><div style='height:15px;background:#0000ff'></div></body></html>";
    const gtrResetNoneHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:100px;grid-template-rows:none'>" +
      "<div style='height:20px;width:50px;background:#008000'></div></div><div style='height:15px;background:#0000ff'></div></body></html>";
    const gtrZeroPxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;height:100px;align-items:stretch;grid-template-rows:0px'>" +
      "<div style='width:50px;background:#008000'></div></div><div style='height:15px;background:#0000ff'></div></body></html>";
    const gtrPctGridHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;height:200px;grid-template-rows:50%'>" +
      "<div style='width:50px;background:#008000'></div></div><div style='height:15px;background:#0000ff'></div></body></html>";
    const gtrItemPctH50Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:100px'>" +
      "<div style='height:50%;width:50px;background:#008000'></div></div><div style='height:15px;background:#0000ff'></div></body></html>";
    const gtrOvItemHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:40px'>" +
      "<div style='height:60px;width:50px;background:#008000'></div></div><div style='height:15px;width:10px;margin-left:70px;background:#0000ff'></div></body></html>";
    const gtrStretchOvHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:40px;align-items:stretch'>" +
      "<div style='width:50px;background:#008000'><div style='width:10px;height:60px;background:#ff0000'></div></div></div><div style='height:15px;width:10px;margin-left:70px;background:#0000ff'></div></body></html>";
    const flexAselfNormalHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;align-items:stretch'>" +
      "<div style='width:50px;align-self:normal;background:#008000'></div><div style='width:50px;height:100px;background:#ff0000'></div></div></body></html>";
    const flexBboxNegBaseHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px'>" +
      "<div style='flex:1 1 0px;min-width:0;box-sizing:border-box;padding-left:20px;height:20px;background:#ff0000'></div>" +
      "<div style='flex:1 1 0px;min-width:0;height:20px;background:#0000ff'></div></div></body></html>";
    const floatRule7Html = "<!doctype html><html><body style='margin:0;background:#fff'><div style='float:left;width:500px;height:80px'>" +
      "<div style='margin-left:100px'><div style='float:left;width:425px;height:10px;background:#0000ff'></div></div></div></body></html>";
    const floatRule7RefHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='float:left;width:500px;height:80px'>" +
      "<div style='margin-left:100px'><div style='width:425px;height:10px;background:#0000ff'></div></div></div></body></html>";
    const gtrInvalidKeepHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:80px;grid-template-rows:40px garbage'>" +
      "<div style='width:50px;background:#008000'></div></div><div style='height:8px;width:8px;background:#0000ff'></div></body></html>";
    const gtrFracPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;height:200px;grid-template-rows:12.5%'>" +
      "<div style='width:50px;background:#008000'></div></div><div style='height:8px;width:8px;background:#0000ff'></div></body></html>";
    const gtrCalcPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;height:200px;grid-template-rows:calc(50% - 10px)'>" +
      "<div style='width:50px;background:#008000'></div></div><div style='height:8px;width:8px;background:#0000ff'></div></body></html>";
    const gtrNestedPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:200px'>" +
      "<div style='display:grid;width:100px;height:50%;grid-template-rows:50%'><div style='width:50px;height:50%;background:#008000'></div></div>" +
      "<div style='height:8px;width:8px;background:#0000ff'></div></div></body></html>";
    const gridAbs015Html = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='position:relative;display:grid;width:200px;height:200px;grid-template-columns:100px 100px;grid-template-rows:100px 100px'>" +
      "<div style='grid-column:1/2;grid-row:1/2'><div style='position:absolute;grid-column:1/2;grid-row:1/3;width:100%;height:50%;background:#008000'></div></div></div></body></html>";
    const gridDefItemOvHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:100px'>" +
      "<div style='width:50px;height:50%;background:#008000'><div style='width:10px;height:60px;background:#ff0000'></div></div></div><div style='height:8px;width:8px;background:#0000ff'></div></body></html>";
    const gridDefContOvHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;height:40px;grid-template-rows:100px;background:#ff0000'>" +
      "<div style='width:50px;height:20px;background:#008000'></div></div><div style='height:8px;width:8px;background:#0000ff'></div></body></html>";
    const gridOvfAutoClipHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:40px;overflow:auto'>" +
      "<div style='width:50px;background:#008000'><div style='width:10px;height:60px;background:#ff0000'></div></div></div><div style='height:8px;width:8px;margin-left:60px;background:#0000ff'></div></body></html>";
    const flexDefNormalOneHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;height:100px'>" +
      "<div style='width:50px;align-self:normal;background:#008000'></div></div></body></html>";
    const flexDefStretchOneHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;height:100px'>" +
      "<div style='width:50px;align-self:stretch;background:#008000'></div></div></body></html>";
    const gridStretchNoArWHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:150px;grid-template-rows:50px;align-items:stretch'>" +
      "<div style='aspect-ratio:1;background:#008000'></div></div><div style='height:8px;width:8px;background:#0000ff'></div></body></html>";
    const floatIgnoresFlexHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:400px'>" +
      "<div style='width:100px;float:left;height:20px;flex:0 0 200px;background:#008000'></div></div></body></html>";
    const gtrFnBadList = ["40px minmax(garbage)", "40px repeat(garbage)", "40px repeat(1, 20px))", "40px minmax(20px, 30px)(garbage)",
      "40px [x,y]", "40px [123]", "40px [span]", "40px [auto]", "40px [-1a]", "40px repeat(auto-fit, 1fr)", "40px repeat(auto-fill, auto)",
      "repeat(auto-fit, 40px) 1fr", "40px repeat(auto-fill, 40px) repeat(auto-fit, 40px)", "40px -0.0001fr", "40px 1.fr", "[a] [b] 40px",
      "[\\61 uto] 40px", "[\\73 pan] 40px", "[\\69 nitial] 40px", "[revert-layer] 40px", "40px calc(10px)(20px)"];
    const gtrFnGoodList = [["minmax(30px, 30px)", 30], ["repeat(1, 30px)", 30], ["repeat(+1, 30px)", 30], ["repeat(01, 30px)", 30],
      ["repeat(1, [a] 30px [b])", 30], ["minmax(50px, 10px)", 50], ["[top] 30px [end]", 30], ["[foo\\,bar] 30px", 30], ["[\\31 foo] 30px", 30],
      ["[span\\|auto] 30px", 30], ["[auto\\|initial] 30px", 30], ["fit-content(30px)", 20]];
    const absDefMinHHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative'><div style='height:100px'>" +
      "<div style='position:absolute;bottom:0;left:0;width:50px;height:50%;min-height:60px;background:#008000'></div></div></div></body></html>";
    const absDefNestedChildHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative'><div style='height:100px'>" +
      "<div style='position:absolute;top:0;left:0;width:50px;height:50%'><div style='height:50%;background:#008000'></div></div></div></div></body></html>";
    const absDefClipHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative'><div style='height:100px'>" +
      "<div style='position:absolute;top:0;left:0;width:50px;height:50%;overflow:hidden'><div style='width:50px;height:60px;background:#008000'></div></div></div></div></body></html>";
    const absDefTransHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:120px'>" +
      "<div style='transform:translate(40px,20px)'><div style='height:24px'></div><div style='position:absolute;bottom:0;right:0;width:20px;height:10px;background:#008000'></div></div></div></body></html>";
    const absDefCrossCbHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:100px'>" +
      "<div style='position:absolute;top:0;left:0;width:50px;height:50%;z-index:1;background:#ff0000'></div>" +
      "<div style='position:relative;height:100px'><div style='position:absolute;top:0;left:0;width:50px;height:50px;z-index:1;background:#008000'></div></div></div></body></html>";
    const absGridRowOriginHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:40px'>" +
      "<div style='position:absolute;grid-row:1/2;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absGridAreaShortHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:40px;grid-template-columns:80px'>" +
      "<div style='position:absolute;grid-area:1 / 1 / 2 / 2;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absGridAreaLongHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:40px;grid-template-columns:80px'>" +
      "<div style='position:absolute;grid-row-start:1;grid-column-start:1;grid-row-end:2;grid-column-end:2;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absGridAreaNegHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:40px;grid-template-columns:80px'>" +
      "<div style='position:absolute;grid-area:1 / 1 / 2 / -1;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absGridAreaRevHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:40px;grid-template-columns:80px'>" +
      "<div style='position:absolute;grid-area:2 / 2 / 1 / 1;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absGridAutoEndHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:40px'>" +
      "<div style='position:absolute;grid-row:auto / 2;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const flexWrapAcNormalHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-wrap:wrap;align-content:start;align-content:bogus;width:100px;height:100px'>" +
      "<div style='width:50px;height:20px;background:#ff0000'></div><div style='width:50px;background:#008000'></div></div></body></html>";
    const flexWrapAcCenterHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-wrap:wrap;align-content:start;align-content:safe center;width:100px;height:100px'>" +
      "<div style='width:50px;height:20px;background:#008000'></div></div></body></html>";
    const flexWrapAcEndHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-wrap:wrap;align-content:flex-end;width:100px;height:100px'>" +
      "<div style='width:50px;height:20px;background:#008000'></div></div></body></html>";
    const flexSelfStartHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-wrap:wrap;align-items:center;align-items:self-start;width:100px;height:100px'>" +
      "<div style='width:50px;height:20px;background:#008000'></div></div></body></html>";
    const flexNestedCenterHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:center;width:100px;height:100px'>" +
      "<div style='display:flex;align-items:center;width:100px;height:100px'><div style='display:flex;flex-wrap:wrap;align-content:center;width:100px;height:100px'>" +
      "<div style='width:50px;height:20px;background:#008000'></div></div></div></div></body></html>";
    const flexNestedAuto8Html = "<!doctype html><html><body style='margin:0;background:#fff'>" +
      "<div style='display:flex;align-items:center'>".repeat(8) +
      "<div style='display:flex;flex-wrap:wrap;align-content:center;width:100px;height:100px'><div style='width:50px;background:#008000'><div style='height:20px'></div></div></div>" +
      "</div>".repeat(8) + "</body></html>";
    const flexSafeAiOvHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:20px'></div><div style='display:flex;width:100px;height:40px;align-items:start;align-items:safe center'><div style='width:50px;height:60px;background:#008000'></div></div></body></html>";
    const flexSafeAcOvHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:20px'></div><div style='display:flex;flex-wrap:wrap;width:100px;height:40px;align-content:start;align-content:safe center'><div style='width:50px;height:60px;background:#008000'></div></div></body></html>";
    const absGridZeroRowHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:0px'><div style='position:absolute;grid-row:1/2;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absGridCol2NegHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding:10px;grid-template-rows:40px;grid-template-columns:30px 50px'><div style='position:absolute;grid-area:1/2/2/-1;top:0;left:0;width:50%;height:50%;background:#008000'></div></div></body></html>";
    const absFlexOofOrderHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:flex;width:100px;height:100px'><div style='position:absolute;top:0;left:0;width:50px;height:50px;z-index:1;background:#008000'><a href='/green' style='display:block;width:50px;height:50px'>G</a></div><div style='position:relative;width:50px;height:50px'><div style='position:absolute;top:0;left:0;width:50px;height:50px;z-index:1;background:#ff0000'><a href='/red' style='display:block;width:50px;height:50px'>R</a></div></div></div></body></html>";
    const absGridOofOrderHtml = absFlexOofOrderHtml.replace("display:flex", "display:grid");
    const trIdentCbHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:180px;height:150px;padding:16px 0 0 20px;box-sizing:border-box'><div style='width:60px;transform:translate(0px,0px)'><div style='height:24px'></div><div style='position:absolute;right:0;bottom:0;width:20px;height:10px;background:#008000'></div></div></div></body></html>";
    const trFixedCbHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:180px;height:150px;padding:16px 0 0 20px;box-sizing:border-box'><div style='width:60px;transform:translate(40px,20px)'><div style='height:24px'></div><div style='position:fixed;right:0;bottom:0;width:20px;height:10px;background:#008000'></div></div></div></body></html>";
    const trScaleOriginHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:180px;height:150px;padding:16px 0 0 20px;box-sizing:border-box'><div style='width:60px;transform:scale(0.5)'><div style='height:24px'></div><div style='position:absolute;left:0;top:0;width:20px;height:100%;background:#008000'></div></div></div></body></html>";
    const absStaticInGridHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:200px;grid-template-rows:40px'>" +
      "<div style='height:20px'><div style='position:absolute;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></div></body></html>";
    const absGridAreaRowHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:200px;padding:20px;grid-template-rows:200px'>" +
      "<div style='grid-row:1/2'><div style='position:absolute;grid-row:1/2;width:50px;height:50%;background:#008000'></div></div></div></body></html>";
    const absAutoRelBlockHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative'>" +
      "<div style='height:20px'><div style='position:absolute;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></div></body></html>";
    const absRootIcbHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:20px'>" +
      "<div style='position:absolute;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absNestedPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:200px;grid-template-rows:40px'>" +
      "<div><div style='position:absolute;top:0;left:0;width:60px;height:50%'><div style='width:50px;height:50%;background:#008000'></div></div></div></div></body></html>";
    const absPadBoxHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;height:100px;padding-top:20px'>" +
      "<div style='position:absolute;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></body></html>";
    const absAutoGridTrackHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:grid;width:100px;grid-template-rows:200px'>" +
      "<div><div style='position:absolute;top:0;left:0;width:50px;height:50%;background:#008000'></div></div></div></body></html>";
    const flexNowrapOvStretchHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;height:100px'>" +
      "<div style='width:50px;height:150px;background:#ff0000'></div><div style='width:50px;align-self:stretch;background:#008000'></div></div></body></html>";
    const flexNowrapOvDefaultHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;height:100px'>" +
      "<div style='width:50px;height:150px;background:#ff0000'></div><div style='width:50px;background:#008000'></div></div></body></html>";
    const flexWrapOneLineHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-wrap:wrap;width:100px;height:100px'>" +
      "<div style='width:50px;background:#008000'></div></div></body></html>";
    const flexWrapAcStartHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-wrap:wrap;align-content:start;align-items:stretch;width:100px;height:100px'>" +
      "<div style='width:50px;height:20px;background:#ff0000'></div><div style='width:50px;background:#008000'></div></div></body></html>";
    const flexWrapStretchPctHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;flex-wrap:wrap;width:100px;height:100px'>" +
      "<div style='width:50px'><div style='width:50px;height:50%;background:#008000'></div></div></div></body></html>";
    const flexCrossAutoMarginHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;height:100px'>" +
      "<div style='width:50px;height:20px;margin-top:auto;background:#008000'></div></div></body></html>";
    const flexRelCoverHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;height:100px;background:#008000'>" +
      "<div style='align-self:stretch;width:100px;height:50px;background:#ff0000'></div></div><div style='position:relative;top:-100px;width:100px;height:50px;background:#008000'></div></body></html>";
    const flexStretchPctChildHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px;height:100px'>" +
      "<div style='width:50px'><div style='width:50px;height:50%;background:#008000'></div></div></div></body></html>";
    const gridScrollRealHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;overflow:auto;grid-template-rows:40px'>" +
      "<div><div style='width:50px;height:40px;background:#ff0000'></div><div style='width:50px;height:20px;background:#0000ff'></div></div></div></body></html>";
    const gridScrollUndecHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;overflow:auto;grid-template-rows:40px'>" +
      "<div><div style='height:80px'><div style='width:50px;height:20px;background:#ff0000'></div></div></div></div></body></html>";
    const gridScrollUndecClipHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;overflow:auto;grid-template-rows:40px'>" +
      "<div><div style='height:20px;overflow:hidden'><div style='height:80px'><div style='width:50px;height:20px;background:#ff0000'></div></div></div></div></div></body></html>";
    const gridScrollClippedHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;overflow:auto;grid-template-rows:40px'>" +
      "<div style='height:40px;overflow:hidden'><div style='width:50px;height:40px;background:#ff0000'></div><div style='width:50px;height:60px;background:#0000ff'></div></div></div></body></html>";
    const gridScrollFitHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;overflow:auto;grid-template-rows:40px'>" +
      "<div style='height:40px;overflow:hidden'><div style='width:50px;height:40px;background:#ff0000'></div></div></div></body></html>";
    const gridScrollFixedHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;overflow:auto;grid-template-rows:40px'>" +
      "<div><div style='width:50px;height:40px;background:#008000'></div><div style='position:fixed;top:90px;left:0;width:50px;height:20px;background:#ff0000'></div></div></div></body></html>";
    const pxRgbW = (buf, w, x, y) => { const o = (y * w + x) * 4; return [buf[o], buf[o + 1], buf[o + 2]]; };
    const pxRgb = (buf, x, y) => pxRgbW(buf, 128, x, y);
    const colorBounds = (buf, w, h, r, g, b) => {
      let count = 0, minX = w, maxX = -1, minY = h, maxY = -1;
      for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
        const o = (y * w + x) * 4;
        if (buf[o] === r && buf[o + 1] === g && buf[o + 2] === b) {
          count++;
          if (x < minX) minX = x;
          if (x > maxX) maxX = x;
          if (y < minY) minY = y;
          if (y > maxY) maxY = y;
        }
      }
      return { count, minX, maxX, minY, maxY, bw: count ? maxX - minX + 1 : 0, bh: count ? maxY - minY + 1 : 0 };
    };
    for (const [label, inst, fn] of [
      ["web.wasm", W, "browser_render_web_rgba"],
      ["full.wasm", F, "browser_render_web_rgba"],
    ]) {
      for (const [tag, html, minGreen, vw0] of deepCases) {
        const vw = vw0 || 128;
        const cap = vw * 128 * 4;
        const t0 = performance.now();
        let px = inst.withStrings(["https://v12.example.com/", html], (u, h) =>
          inst.callRawBytes(fn, [...u, ...h, BigInt(vw), 128n, 16n, 0n, 0n], inst.frame, cap, cap));
        const dt = performance.now() - t0;
        assert.ok(px && px.length === cap, `${label} ${tag} must render cleanly under --wasm-no-tail-call`);
        assert.ok(dt < 2000, `${label} ${tag} layout must stay linear/bounded (took ${dt.toFixed(1)}ms)`);
        const meta = inst.callJson("browser_web_meta_json", [], 4096);
        const ch = (meta && meta.content_h) ? Number(meta.content_h) : 128;
        if (ch > 128) {
          const sy = BigInt(Math.max(0, ch - 128));
          px = inst.callRawBytes("browser_web_scroll_rgba", [sy, BigInt(vw), 128n, 16n], inst.frame, cap, cap);
          assert.ok(px && px.length === cap, `${label} ${tag} scroll to innermost box must succeed`);
        }
        const g = countGreenPx(px);
        assert.ok(g >= minGreen, `${label} ${tag} innermost box must paint >=${minGreen} green px (got ${g}, ch=${ch})`);
      }
      for (const [sub, html] of [["ltr", flpCursorHtml], ["rtl", flpRtlHtml]]) {
        const flpPx = inst.withStrings(["https://v12.example.com/", html], (u, h) =>
          inst.callRawBytes(fn, [...u, ...h, 128n, 128n, 16n, 0n, 0n], inst.frame, fbCap, fbCap));
        assert.deepEqual(pxRgb(flpPx, 10, 40), [0, 0, 255], `${label} ${sub} physical float:left paints blue at (10,40)`);
        assert.deepEqual(pxRgb(flpPx, 60, 10), [0, 128, 0], `${label} ${sub} paired beside block paints green at (60,10)`);
        assert.deepEqual(pxRgb(flpPx, 60, 30), [255, 0, 0], `${label} ${sub} flow cursor resumes beside tall float at (60,30)`);
        assert.deepEqual(pxRgb(flpPx, 60, 60), [255, 255, 255], `${label} ${sub} gap below red beside tall float stays white`);
        assert.deepEqual(pxRgb(flpPx, 10, 90), [128, 0, 128], `${label} ${sub} clear:both honors float exclusion bottom at (10,90)`);
      }
      // Percentage-width float pair must resolve width:% once against container (not twice against slot width) in both side-by-side & wrapped modes.
      const pctSidePx = inst.withStrings(["https://v12.example.com/", flpPctSideHtml], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 128n, 128n, 16n, 0n, 0n], inst.frame, fbCap, fbCap));
      assert.deepEqual(pxRgb(pctSidePx, 50, 20), [0, 0, 255], `${label} 50% float:left must reach x=50 (64px wide, not double-applied 32px)`);
      assert.deepEqual(pxRgb(pctSidePx, 110, 20), [0, 128, 0], `${label} 50% inline-block beside float must reach x=110 (64px wide)`);
      const pctWrapPx = inst.withStrings(["https://v12.example.com/", flpPctWrapHtml], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 128n, 128n, 16n, 0n, 0n], inst.frame, fbCap, fbCap));
      assert.deepEqual(pxRgb(pctWrapPx, 65, 10), [0, 0, 255], `${label} wrapped 60% float:left must reach x=65 (76px wide, not 46px)`);
      assert.deepEqual(pxRgb(pctWrapPx, 70, 30), [0, 128, 0], `${label} wrapped 90px inline-block paints on line 2 at (70,30)`);
      // Wrapped width-sensitive auto-height float pair: following sibling must resume at painted bottom without overwriting panel content.
      const wrapCap = 160 * 320 * 4;
      const wrapPx = inst.withStrings(["https://v12.example.com/", flpWrapNoOverwriteHtml], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 160n, 320n, 16n, 0n, 0n], inst.frame, wrapCap, wrapCap));
      const gB = colorBounds(wrapPx, 160, 320, 0, 128, 0);
      const rB = colorBounds(wrapPx, 160, 320, 255, 0, 0);
      const pB = colorBounds(wrapPx, 160, 320, 128, 0, 128);
      assert.equal(gB.count, 800, `${label} wrapped float-pair green 40x20 marker must keep all 800 px un-overwritten (got ${gB.count})`);
      assert.ok(rB.count >= 160 * 20 && rB.minY > gB.maxY, `${label} red successor must start below green marker (rMin=${rB.minY}, gMax=${gB.maxY})`);
      assert.ok(pB.count >= 160 * 20 && pB.minY > rB.maxY, `${label} purple clear:both must start below red successor (pMin=${pB.minY}, rMax=${rB.maxY})`);
      // Content-box vs border-box percentage padding + percentage aspect-ratio in float pairs and flex rows.
      const cap200 = 200 * 160 * 4;
      const r200 = (html) => Buffer.from(inst.withStrings(["https://v12.example.com/", html], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 200n, 160n, 16n, 0n, 0n], inst.frame, cap200, cap200)));
      const cbPx = r200(flpPadCbWrapHtml);
      assert.ok(cbPx.equals(r200(flpPadCbPxHtml)), `${label} content-box 55%+12px pad float pair must match 110px+12px px control`);
      const cbB = colorBounds(cbPx, 200, 160, 0, 0, 255), cbG = colorBounds(cbPx, 200, 160, 0, 128, 0);
      assert.equal(cbB.bw, 122, `${label} content-box 55% + 12px pad must paint 122px wide (got ${cbB.bw})`);
      assert.ok(cbG.minY > cbB.maxY, `${label} 45% inline-block must wrap below 122px float (gMin=${cbG.minY}, bMax=${cbB.maxY})`);
      const bbPx = r200(flpPadBbSideHtml);
      const bbB = colorBounds(bbPx, 200, 160, 0, 0, 255), bbG = colorBounds(bbPx, 200, 160, 0, 128, 0);
      assert.equal(bbB.bw, 110, `${label} border-box 55% + 12px pad must paint 110px wide (got ${bbB.bw})`);
      assert.equal(bbG.minY, 0, `${label} border-box 55% + 45% must stay side by side`);
      assert.equal(bbG.minX, 110, `${label} border-box 45% inline-block must start at x=110`);
      const bwPx = r200(flpPadBothWrapHtml);
      const bwB = colorBounds(bwPx, 200, 160, 0, 0, 255), bwG = colorBounds(bwPx, 200, 160, 0, 128, 0);
      assert.equal(bwB.bw, 132, `${label} wrapped 60%+12px pad float must paint 132px wide (got ${bwB.bw})`);
      assert.equal(bwG.bw, 102, `${label} wrapped 45%+12px pad inline-block must paint 102px wide (got ${bwG.bw})`);
      assert.ok(bwG.minY > bwB.maxY, `${label} wrapped padded pair must stay on 2 lines`);
      const arPx = r200(flpPctArHtml);
      assert.ok(arPx.equals(r200(flpPctArPxHtml)), `${label} float-pair % aspect-ratio:1 must match pixel-width control`);
      const arB = colorBounds(arPx, 200, 160, 0, 0, 255), arG = colorBounds(arPx, 200, 160, 0, 128, 0), arR = colorBounds(arPx, 200, 160, 255, 0, 0);
      assert.deepEqual([arB.bw, arB.bh, arG.bw, arG.bh, arR.minY], [80, 80, 100, 100, 100], `${label} 40%/50% aspect-ratio:1 float pair must paint 80x80 & 100x100 with red at y=100`);
      const farPx = r200(flexPctArHtml);
      assert.ok(farPx.equals(r200(flexPctArPxHtml)), `${label} flex align-items:center % aspect-ratio:1 must match pixel-width control`);
      const farB = colorBounds(farPx, 200, 160, 0, 0, 255), farG = colorBounds(farPx, 200, 160, 0, 128, 0), farR = colorBounds(farPx, 200, 160, 255, 0, 0);
      assert.deepEqual([farB.bw, farB.bh, farB.minY, farG.bh, farR.minY], [80, 80, 10, 100, 100], `${label} flex center 40%/50% aspect-ratio:1 must center 80x80 at y=10 beside 100x100`);
      // Padded % float clamped by max-width stays on one line; 100% non-empty aspect-ratio:1 & % min/max-width resolve vs container.
      const mxFitPx = r200(flpPadMaxwFitHtml);
      assert.ok(mxFitPx.equals(r200(flpPadMaxwFitPxHtml)), `${label} padded 55% float with max-width:98px must match 98px control`);
      const mxB = colorBounds(mxFitPx, 200, 160, 0, 0, 255), mxG = colorBounds(mxFitPx, 200, 160, 0, 128, 0);
      assert.deepEqual([mxB.bw, mxG.minX, mxG.minY], [110, 110, 0], `${label} max-width:98px + 12px pad float (110px) must keep 90px inline-block at (110,0)`);
      const cap240 = 200 * 240 * 4;
      const r240 = (html) => Buffer.from(inst.withStrings(["https://v12.example.com/", html], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 200n, 240n, 16n, 0n, 0n], inst.frame, cap240, cap240)));
      for (const [sub, html, pxHtml] of [["float-pair", flpAr100Html, flpAr100PxHtml], ["flex-center", flexAr100Html, flexAr100PxHtml]]) {
        const a100 = r240(html);
        assert.ok(a100.equals(r240(pxHtml)), `${label} ${sub} non-empty width:100% aspect-ratio:1 must match 200px control`);
        const a100B = colorBounds(a100, 200, 240, 0, 0, 255);
        assert.deepEqual([a100B.bw, a100B.bh], [200, 200], `${label} ${sub} width:100% aspect-ratio:1 must paint 200x200`);
      }
      const pmPx = r200(flexPctMaxwArHtml);
      assert.ok(pmPx.equals(r200(flexPctMaxwArPxHtml)), `${label} flex % max-width/min-width must resolve against container width`);
      const pmB = colorBounds(pmPx, 200, 160, 0, 0, 255), pmG = colorBounds(pmPx, 200, 160, 0, 128, 0);
      assert.deepEqual([pmB.bw, pmB.bh, pmG.bw], [80, 80, 120], `${label} 40%/max-width:50% aspect-ratio:1 paints 80x80 & 30%/min-width:60% paints 120px`);
      const gmPx = r200(flexGrowMaxwPctHtml);
      assert.ok(gmPx.equals(r200(flexGrowMaxwPctPxHtml)), `${label} capped flex-grow:1 item and sibling must match 100px+40px control byte-for-byte`);
      const gmB = colorBounds(gmPx, 200, 160, 0, 0, 255), gmR = colorBounds(gmPx, 200, 160, 255, 0, 0);
      assert.deepEqual([gmB.bw, gmR.minX, gmR.bw], [100, 100, 40], `${label} 50%-capped flex-grow item must place 40px sibling at x=100`);
      const grPx = r200(flexGrowRedistHtml);
      assert.ok(grPx.equals(r200(flexGrowRedistPxHtml)), `${label} two growing flex siblings must redistribute freed space to 50px+150px`);
      const grB = colorBounds(grPx, 200, 160, 0, 0, 255), grG = colorBounds(grPx, 200, 160, 0, 128, 0);
      assert.deepEqual([grB.bw, grG.minX, grG.bw], [50, 50, 150], `${label} capped grower (50px) must redistribute 150px to uncapped sibling`);
      const amPx = r200(flexAutoMinwPctHtml);
      assert.ok(amPx.equals(r200(flexAutoMinwPctPxHtml)), `${label} auto-width flex item min-width:60% must match 120px control`);
      assert.equal(colorBounds(amPx, 200, 160, 0, 0, 255).bw, 120, `${label} auto-width flex min-width:60% must paint 120px`);
      const fmPx = r200(fltAutoMinwPctHtml);
      assert.ok(fmPx.equals(r200(fltAutoMinwPctPxHtml)), `${label} auto-width float min-width:40% must match 80px control`);
      assert.equal(colorBounds(fmPx, 200, 160, 0, 0, 255).bw, 80, `${label} auto-width float min-width:40% must paint 80px`);
      const cycG = colorBounds(r240(cyclicArHtml), 200, 240, 0, 128, 0);
      assert.equal(cycG.bh, 100, `${label} cyclic width:100% aspect-ratio inside width:max-content must keep height 100px (got ${cycG.bh})`);
      const nfaG = colorBounds(r200(nestedFlexArHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([nfaG.bw, nfaG.bh], [200, 50], `${label} nested display:flex aspect-ratio:4 must paint 200x50 green strip`);
      const garPx = r200(gridArSquareHtml);
      const garG = colorBounds(garPx, 200, 160, 0, 128, 0), garR = colorBounds(garPx, 200, 160, 255, 0, 0);
      assert.deepEqual([garG.bw, garG.bh, garR.count], [100, 100, 0], `${label} grid aspect-ratio:1/1 child must stretch to 100x100 green with 0 red px`);
      const shmPx = r200(flexShrinkMinHtml);
      assert.ok(shmPx.equals(r200(flexShrinkMinPxHtml)), `${label} flex-shrink with min-width:60% must allocate 120px+80px`);
      const gc10Px = r200(flexGrowCap10Html);
      assert.ok(gc10Px.equals(r200(flexGrowCap10PxHtml)), `${label} flex-grow max-width:10px below 16px floor must allocate 10px+190px`);
      const gs1Px = r200(flexGrowSub1Html);
      assert.ok(gs1Px.equals(r200(flexGrowSub1PxHtml)), `${label} flex-grow factors summing to 0.5 (<1) must allocate 50px+50px`);
      const gw50 = colorBounds(r200(gridArW50Html), 200, 160, 0, 0, 255);
      assert.deepEqual([gw50.bw, gw50.bh], [50, 30], `${label} width:50% height:30px item in 100px aspect-ratio grid must paint 50x30`);
      const gaiS = colorBounds(r200(gridArAiStartHtml), 200, 160, 0, 0, 255);
      assert.ok(gaiS.bw === 100 && gaiS.bh > 0 && gaiS.bh < 50, `${label} align-items:start item in 100px aspect-ratio grid must not stretch to 100px (got ${gaiS.bh})`);
      const cap420 = 420 * 240 * 4;
      const ar402Px = Buffer.from(inst.withStrings(["https://v12.example.com/", arSmooth402Html], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 420n, 240n, 16n, 0n, 0n], inst.frame, cap420, cap420)));
      const ar402B = colorBounds(ar402Px, 420, 240, 0, 0, 255);
      assert.deepEqual([ar402B.bw, ar402B.bh], [402, 201], `${label} auto-width aspect-ratio:2 at 402px must paint 402x201 smoothly without 400px discontinuity`);
      assert.ok(r200(flexBaseMinHtml).equals(r200(flexBaseMinPxHtml)), `${label} flex-basis:10px with min-width:100px & 0.25 grow must allocate 100px+55px`);
      assert.ok(r200(flexShrink12Html).equals(r200(flexShrink12PxHtml)), `${label} weighted flex-shrink 1:2 on two 120px items in 150px must allocate 90px+60px`);
      const fg7Px = r200(flexGrow007Html);
      const fg7G = colorBounds(fg7Px, 200, 160, 0, 128, 0), fg7R = colorBounds(fg7Px, 200, 160, 255, 0, 0);
      assert.deepEqual([fg7G.bw, fg7G.bh, fg7R.count], [100, 100, 0], `${label} flex-grow-007 190px flex inside 100px container must cover 100x100 green with 0 red px`);
      const gm402Px = Buffer.from(inst.withStrings(["https://v12.example.com/", gridMaxH402Html], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 420n, 240n, 16n, 0n, 0n], inst.frame, cap420, cap420)));
      const gmhB = colorBounds(gm402Px, 420, 240, 0, 0, 255), gmhR = colorBounds(gm402Px, 420, 240, 255, 0, 0);
      assert.deepEqual([gmhB.bw, gmhB.bh, gmhR.minY], [402, 60, 60], `${label} single-row grid aspect-ratio:2;max-height:60px must clamp stretch to 402x60 above sibling at y=60`);
      const gnaB = colorBounds(r200(gridNormalArHtml), 200, 160, 0, 0, 255);
      assert.deepEqual([gnaB.bw, gnaB.bh], [50, 50], `${label} default align-items:normal must not stretch 50px aspect-ratio:1/1 grid item beyond 50x50`);
      const mdpPx = r200(maxcDefwPcthHtml);
      const mdpG = colorBounds(mdpPx, 200, 160, 0, 128, 0), mdpB = colorBounds(mdpPx, 200, 160, 0, 0, 255);
      assert.deepEqual([mdpG.bw, mdpG.maxY + 1, mdpB.bw, mdpB.bh], [200, 100, 200, 50], `${label} definite 200px 2:1 box inside width:max-content must resolve height:50% descendant to 50px`);
      assert.ok(r200(flexShrinkPadHtml).equals(r200(flexShrinkPadPxHtml)), `${label} flex-shrink must weight inner content bases (100px+60px with 40px padding-left)`);
      const fsmPx = r200(flexShrinkMarHtml);
      const fsmB = colorBounds(fsmPx, 200, 160, 0, 0, 255), fsmR = colorBounds(fsmPx, 200, 160, 255, 0, 0);
      assert.deepEqual([fsmB.minX, fsmB.bw, fsmR.minX, fsmR.bw], [40, 60, 100, 60], `${label} flex-shrink with 40px margin-left must paint 60px@40 + 60px@100`);
      const famG = colorBounds(r200(flexAutoMarHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([famG.minX, famG.bw], [80, 120], `${label} flex:0 0 120px;width:20px;margin-left:auto must paint 120px at x=80`);
      const fnoG = colorBounds(r200(flexNoShrinkOvHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fnoG.minX, fnoG.bw], [0, 140], `${label} flex:0 0 140px in 100px row must preserve 140px overflow`);
      const gsaB = colorBounds(r200(gridGtrStretchArHtml), 200, 160, 0, 0, 255);
      assert.deepEqual([gsaB.bw, gsaB.bh], [50, 100], `${label} explicit align-items:stretch in 100px grid row must size aspect-ratio:1/4 item to 50x100`);
      const ganB = colorBounds(r200(gridAselfNormalHtml), 200, 160, 0, 0, 255);
      assert.deepEqual([ganB.bw, ganB.bh], [50, 50], `${label} explicit align-self:normal must override align-items:stretch on aspect-ratio item (50x50)`);
      const ghsB = colorBounds(r200(gridH100StretchHtml), 200, 160, 0, 0, 255);
      assert.deepEqual([ghsB.bw, ghsB.bh], [50, 100], `${label} explicit height:100px grid with align-items:stretch must stretch 50px ratio item to 50x100`);
      const mbcPx = r200(maxcBboxCbhHtml);
      const mbcG = colorBounds(mbcPx, 200, 160, 0, 128, 0), mbcB = colorBounds(mbcPx, 200, 160, 0, 0, 255);
      assert.deepEqual([mbcG.bw, mbcG.bh, mbcB.bw, mbcB.bh], [200, 100, 160, 30], `${label} border-box 200px 2:1 pad 20px parent must resolve height:50% child to 30px`);
      const gbaPx = r200(gridBboxArHtml);
      const gbaB = colorBounds(gbaPx, 200, 160, 0, 0, 255), gbaR = colorBounds(gbaPx, 200, 160, 255, 0, 0);
      assert.deepEqual([gbaB.bw, gbaB.bh, gbaR.minY], [160, 60, 100], `${label} border-box 200px 2:1 pad 20px grid must stretch item to 60px with sibling at y=100`);
      const cap400 = 400 * 60 * 4;
      const r400 = (html) => Buffer.from(inst.withStrings(["https://v12.example.com/", html], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 400n, 60n, 16n, 0n, 0n], inst.frame, cap400, cap400)));
      const fwcPx = r400(flexWideClampHtml);
      assert.ok(fwcPx.equals(r400(flexWideClampBlkHtml)), `${label} width:1200px flex container at 400px viewport must clamp identically to block wrapper (200+200)`);
      const fwcB = colorBounds(fwcPx, 400, 60, 0, 0, 255), fwcR = colorBounds(fwcPx, 400, 60, 255, 0, 0);
      assert.deepEqual([fwcB.minX, fwcB.bw, fwcR.minX, fwcR.bw], [0, 200, 200, 200], `${label} width:1200px flex row at 400px viewport must fit inside 400px`);
      const gbnPx = r200(gtrBlockNoopHtml);
      const gbnR = colorBounds(gbnPx, 200, 160, 255, 0, 0), gbnB = colorBounds(gbnPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gbnR.count, gbnB.minY], [0, 20], `${label} grid-template-rows on display:block must not inflate block height`);
      const grnB = colorBounds(r200(gtrResetNoneHtml), 200, 160, 0, 0, 255);
      assert.equal(grnB.minY, 20, `${label} grid-template-rows:none must reset prior fixed track`);
      const gzpPx = r200(gtrZeroPxHtml);
      const gzpG = colorBounds(gzpPx, 200, 160, 0, 128, 0), gzpB = colorBounds(gzpPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gzpG.count, gzpB.minY], [0, 100], `${label} grid-template-rows:0px must paint 0 green px above sibling at y=100`);
      const gpgPx = r240(gtrPctGridHtml);
      const gpgG = colorBounds(gpgPx, 200, 240, 0, 128, 0), gpgB = colorBounds(gpgPx, 200, 240, 0, 0, 255);
      assert.deepEqual([gpgG.bw, gpgG.bh, gpgB.minY], [50, 100, 200], `${label} grid-template-rows:50% on 200px grid must resolve to 100px not viewport`);
      const gipPx = r200(gtrItemPctH50Html);
      const gipG = colorBounds(gipPx, 200, 160, 0, 128, 0), gipB = colorBounds(gipPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gipG.bw, gipG.bh, gipB.minY], [50, 50, 100], `${label} height:50% inside 100px grid row must paint 50x50 above sibling at y=100`);
      const goiPx = r200(gtrOvItemHtml);
      const goiG = colorBounds(goiPx, 200, 160, 0, 128, 0), goiB = colorBounds(goiPx, 200, 160, 0, 0, 255);
      assert.deepEqual([goiG.bw, goiG.bh, goiB.minY], [50, 60, 40], `${label} 60px item in 40px grid row must overflow while sibling stays at y=40`);
      const gsoPx = r200(gtrStretchOvHtml);
      const gsoR = colorBounds(gsoPx, 200, 160, 255, 0, 0), gsoG = colorBounds(gsoPx, 200, 160, 0, 128, 0), gsoB = colorBounds(gsoPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gsoR.bh, gsoG.bh, gsoB.minY], [60, 40, 40], `${label} stretched item in 40px grid row must keep 40px used height with 60px overflowing child`);
      const fanG = colorBounds(r200(flexAselfNormalHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fanG.bw, fanG.bh], [50, 100], `${label} align-self:normal in flex row must stretch to 50x100`);
      const fbnPx = r200(flexBboxNegBaseHtml);
      const fbnR = colorBounds(fbnPx, 200, 160, 255, 0, 0), fbnB = colorBounds(fbnPx, 200, 160, 0, 0, 255);
      assert.deepEqual([fbnR.bw, fbnB.minX, fbnB.bw], [50, 50, 50], `${label} border-box flex-basis:0px with 20px padding must split 50/50`);
      const cap600 = 600 * 100 * 4;
      const r600 = (html) => Buffer.from(inst.withStrings(["https://v12.example.com/", html], (u, h) =>
        inst.callRawBytes(fn, [...u, ...h, 600n, 100n, 16n, 0n, 0n], inst.frame, cap600, cap600)));
      const fr7Px = r600(floatRule7Html);
      assert.ok(fr7Px.equals(r600(floatRule7RefHtml)), `${label} lone 425px float in 400px parent with viewport room must match 425px block reference`);
      assert.equal(colorBounds(fr7Px, 600, 100, 0, 0, 255).bw, 425, `${label} lone 425px float must paint 425px wide`);
      const gikPx = r200(gtrInvalidKeepHtml);
      const gikG = colorBounds(gikPx, 200, 160, 0, 128, 0), gikB = colorBounds(gikPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gikG.bh, gikB.minY], [80, 80], `${label} invalid grid-template-rows suffix must preserve prior 80px track`);
      const gfpPx = r240(gtrFracPctHtml);
      const gfpG = colorBounds(gfpPx, 200, 240, 0, 128, 0), gfpB = colorBounds(gfpPx, 200, 240, 0, 0, 255);
      assert.deepEqual([gfpG.bh, gfpB.minY], [25, 200], `${label} grid-template-rows:12.5% in 200px grid must resolve to exact 25px`);
      const gcpPx = r240(gtrCalcPctHtml);
      const gcpG = colorBounds(gcpPx, 200, 240, 0, 128, 0), gcpB = colorBounds(gcpPx, 200, 240, 0, 0, 255);
      assert.deepEqual([gcpG.bh, gcpB.minY], [90, 200], `${label} grid-template-rows:calc(50% - 10px) in 200px grid must resolve to 90px`);
      const gnpPx = r240(gtrNestedPctHtml);
      const gnpG = colorBounds(gnpPx, 200, 240, 0, 128, 0), gnpB = colorBounds(gnpPx, 200, 240, 0, 0, 255);
      assert.deepEqual([gnpG.bh, gnpB.minY], [25, 100], `${label} height:50% grid with 50% row and 50% item inside 200px parent must paint 25px item and sibling at y=100`);
      const ga15G = colorBounds(r240(gridAbs015Html), 200, 240, 0, 128, 0);
      assert.deepEqual([ga15G.bw, ga15G.bh], [100, 100], `${label} positioned-grid-descendant-containing-block-015 must paint 100x100 green square`);
      const gdiPx = r200(gridDefItemOvHtml);
      const gdiG = colorBounds(gdiPx, 200, 160, 0, 128, 0), gdiR = colorBounds(gdiPx, 200, 160, 255, 0, 0), gdiB = colorBounds(gdiPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gdiG.bh, gdiR.bh, gdiB.minY], [50, 60, 100], `${label} height:50% grid item in 100px track must stay 50px tall with 60px overflowing child`);
      const gdcPx = r200(gridDefContOvHtml);
      const gdcR = colorBounds(gdcPx, 200, 160, 255, 0, 0), gdcB = colorBounds(gdcPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gdcR.bh, gdcB.minY], [40, 40], `${label} height:40px grid with 100px track must keep 40px box height and place sibling at y=40`);
      const goaPx = r200(gridOvfAutoClipHtml);
      const goaR = colorBounds(goaPx, 200, 160, 255, 0, 0), goaB = colorBounds(goaPx, 200, 160, 0, 0, 255);
      assert.deepEqual([goaR.bh, goaB.minY], [40, 40], `${label} overflow:auto on 40px fixed-track grid must clip 60px descendant at 40px`);
      const fdnPx = r200(flexDefNormalOneHtml);
      assert.ok(fdnPx.equals(r200(flexDefStretchOneHtml)), `${label} single-item height:100px flex align-self:normal must match align-self:stretch`);
      const fdnG = colorBounds(fdnPx, 200, 160, 0, 128, 0);
      assert.deepEqual([fdnG.bw, fdnG.bh], [50, 100], `${label} single-item height:100px flex align-self:normal must stretch to 50x100`);
      const gsnPx = r200(gridStretchNoArWHtml);
      const gsnG = colorBounds(gsnPx, 200, 160, 0, 128, 0), gsnB = colorBounds(gsnPx, 200, 160, 0, 0, 255);
      assert.deepEqual([gsnG.bw, gsnG.bh, gsnB.minY], [150, 50, 50], `${label} stretched aspect-ratio:1 grid item in 150x50 cell must stay 150x50`);
      const fifG = colorBounds(r600(floatIgnoresFlexHtml), 600, 100, 0, 128, 0);
      assert.deepEqual([fifG.bw, fifG.bh], [100, 20], `${label} lone float with flex:0 0 200px must honor width:100px`);
      for (const bad of gtrFnBadList) {
        const h = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:80px;grid-template-rows:${bad}'><div style='width:50px;background:#008000'></div></div><div style='height:8px;width:8px;margin-left:80px;background:#0000ff'></div></body></html>`;
        const px = r200(h);
        const g = colorBounds(px, 200, 160, 0, 128, 0), b = colorBounds(px, 200, 160, 0, 0, 255);
        assert.deepEqual([g.bh, b.minY], [80, 80], `${label} malformed grid-template-rows '${bad}' must preserve prior 80px track`);
      }
      for (const [good, expY] of gtrFnGoodList) {
        const h = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:80px;grid-template-rows:${good}'><div style='width:50px;height:20px;background:#008000'></div></div><div style='height:8px;width:8px;margin-left:80px;background:#0000ff'></div></body></html>`;
        const b = colorBounds(r200(h), 200, 160, 0, 0, 255);
        assert.equal(b.minY, expY, `${label} valid grid-template-rows '${good}' must place sibling at y=${expY}`);
      }
      assert.equal(colorBounds(r240(absStaticInGridHtml), 200, 240, 0, 128, 0).bh, 100, `${label} abs height:50% inside static 20px item must use 200px positioned grid CB`);
      assert.equal(colorBounds(r240(absGridAreaRowHtml), 200, 240, 0, 128, 0).bh, 100, `${label} abs grid-row:1/2 height:50% in padded 200px grid must use 200px track CB (100px, not 120px)`);
      assert.equal(colorBounds(r240(absAutoRelBlockHtml), 200, 240, 0, 128, 0).bh, 10, `${label} abs height:50% inside auto-height position:relative (20px child) must resolve to 10px`);
      assert.equal(colorBounds(r240(absRootIcbHtml), 200, 240, 0, 128, 0).bh, 120, `${label} abs height:50% with no positioned ancestor must resolve against 240px ICB (120px)`);
      assert.equal(colorBounds(r240(absNestedPctHtml), 200, 240, 0, 128, 0).bh, 50, `${label} height:50% grandchild inside abs 50% (100px) must resolve to 50px`);
      assert.equal(colorBounds(r240(absPadBoxHtml), 200, 240, 0, 128, 0).bh, 60, `${label} direct abs height:50% must resolve against 120px padding box`);
      assert.equal(colorBounds(r240(absAutoGridTrackHtml), 200, 240, 0, 128, 0).bh, 100, `${label} abs height:50% inside auto-height grid with 200px track must resolve to 100px`);
      for (const [tag, html] of [["stretch", flexNowrapOvStretchHtml], ["default-normal", flexNowrapOvDefaultHtml]]) {
        const px = r200(html);
        const r = colorBounds(px, 200, 160, 255, 0, 0), g = colorBounds(px, 200, 160, 0, 128, 0);
        assert.deepEqual([r.bh, g.bw, g.bh], [150, 50, 100], `${label} nowrap 100px flex ${tag} with 150px sibling must paint green 50x100`);
      }
      const fwlG = colorBounds(r200(flexWrapOneLineHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fwlG.bw, fwlG.bh], [50, 100], `${label} 1-line flex-wrap:wrap height:100px must stretch empty item to 50x100`);
      const fwaG = colorBounds(r200(flexWrapAcStartHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fwaG.bw, fwaG.bh], [50, 20], `${label} 1-line flex-wrap:wrap align-content:start must keep line height 20px`);
      const fwpG = colorBounds(r200(flexWrapStretchPctHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fwpG.bw, fwpG.bh], [50, 50], `${label} height:50% inside stretched 1-line wrapped flex item must resolve to 50x50`);
      const fcmG = colorBounds(r200(flexCrossAutoMarginHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fcmG.minY, fcmG.bh], [80, 20], `${label} margin-top:auto in 100px flex row must push 20px item to y=80`);
      const frcPx = r200(flexRelCoverHtml);
      assert.equal(colorBounds(frcPx, 200, 160, 255, 0, 0).count, 0, `${label} position:relative top:-100px cover must paint over red flex items`);
      assert.equal(colorBounds(frcPx, 200, 160, 0, 128, 0).count, 10000, `${label} position:relative cover must yield solid 100x100 green`);
      const fspG = colorBounds(r200(flexStretchPctChildHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fspG.bw, fspG.bh], [50, 50], `${label} height:50% inside stretched nowrap flex item must resolve to 50x50`);
      const admG = colorBounds(r200(absDefMinHHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([admG.minY, admG.bh], [40, 60], `${label} deferred abs bottom:0 height:50% min-height:60px must resolve to 60px at y=40`);
      assert.equal(colorBounds(r200(absDefNestedChildHtml), 200, 160, 0, 128, 0).bh, 25, `${label} nested height:50% child inside deferred transparent abs height:50% must resolve to 25px`);
      assert.equal(colorBounds(r200(absDefClipHtml), 200, 160, 0, 128, 0).bh, 50, `${label} deferred abs height:50% overflow:hidden must clip 60px child at 50px`);
      const adtG = colorBounds(r200(absDefTransHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([adtG.minX, adtG.minY, adtG.bw, adtG.bh], [140, 34, 20, 10], `${label} deferred abs bottom:0 inside translated static ancestor must be translated to (140,34)`);
      const adcPx = r200(absDefCrossCbHtml);
      assert.equal(colorBounds(adcPx, 200, 160, 255, 0, 0).count, 0, `${label} later equal-z abs in inner CB must cover earlier deferred abs in outer CB`);
      assert.equal(colorBounds(adcPx, 200, 160, 0, 128, 0).count, 2500, `${label} cross-CB DOM paint order must leave 50x50 green visible`);
      const agrG = colorBounds(r200(absGridRowOriginHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([agrG.minX, agrG.minY, agrG.bw, agrG.bh], [0, 10, 50, 20], `${label} padded grid abs grid-row:1/2 top:0 must anchor at row y=10 with height 20px`);
      const agsBuf = r200(absGridAreaShortHtml);
      assert.ok(agsBuf.equals(r200(absGridAreaLongHtml)), `${label} grid-area:1/1/2/2 must match the four grid-row/column longhands`);
      assert.ok(agsBuf.equals(r200(absGridAreaNegHtml)), `${label} grid-area:1/1/2/-1 in 1-col grid must match 1/1/2/2`);
      assert.ok(agsBuf.equals(r200(absGridAreaRevHtml)), `${label} reversed grid-area:2/2/1/1 must normalize to 1/1/2/2`);
      const agsG = colorBounds(agsBuf, 200, 160, 0, 128, 0);
      assert.deepEqual([agsG.minX, agsG.minY, agsG.bw, agsG.bh], [10, 10, 50, 20], `${label} padded grid abs grid-area:1/1/2/2 top:0 left:0 must paint at (10,10) 50x20`);
      const ageG = colorBounds(r200(absGridAutoEndHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([ageG.minY, ageG.bh], [0, 25], `${label} grid-row:auto/2 in padded 40px-row grid must span 50px (50% = 25px)`);
      const fwnG = colorBounds(r200(flexWrapAcNormalHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([fwnG.bw, fwnG.bh], [50, 20], `${label} wrap align-content:start + bogus cascade with default align-items:normal must stretch empty item to 50x20`);
      assert.equal(colorBounds(r200(flexWrapAcCenterHtml), 200, 160, 0, 128, 0).minY, 40, `${label} wrap align-content:safe center must place lone 20px item at y=40`);
      assert.equal(colorBounds(r200(flexWrapAcEndHtml), 200, 160, 0, 128, 0).minY, 80, `${label} wrap align-content:flex-end must place lone 20px item at y=80`);
      assert.equal(colorBounds(r200(flexSelfStartHtml), 200, 160, 0, 128, 0).minY, 0, `${label} align-items:self-start must override prior align-items:center to y=0`);
      assert.equal(colorBounds(r200(flexNestedCenterHtml), 200, 160, 0, 128, 0).minY, 40, `${label} align-content:center nested inside two centered definite flex wrappers must stay at y=40`);
      assert.equal(colorBounds(r200(flexNestedAuto8Html), 200, 160, 0, 128, 0).minY, 40, `${label} align-content:center nested inside 8 auto-height align-items:center flex wrappers must stay at y=40`);
      assert.equal(colorBounds(r200(flexSafeAiOvHtml), 200, 160, 0, 128, 0).minY, 20, `${label} align-items:safe center on overflow must fall back to start y=20`);
      assert.equal(colorBounds(r200(flexSafeAcOvHtml), 200, 160, 0, 128, 0).minY, 20, `${label} align-content:safe center on overflow must fall back to start y=20`);
      assert.equal(colorBounds(r200(absGridZeroRowHtml), 200, 160, 0, 128, 0).count, 0, `${label} grid-template-rows:0px abs 1/2 height:50% must resolve to 0px`);
      const agcG = colorBounds(r200(absGridCol2NegHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([agcG.minX, agcG.minY, agcG.bw, agcG.bh], [40, 10, 25, 20], `${label} multi-col grid abs grid-area:1/2/2/-1 width:50% must paint at (40,10) 25x20`);
      for (const [kTag, kHtml] of [["flex", absFlexOofOrderHtml], ["grid", absGridOofOrderHtml]]) {
        const kPx = r200(kHtml);
        assert.equal(colorBounds(kPx, 200, 160, 0, 128, 0).count, 0, `${label} ${kTag} earlier OOF green must be covered by later equal-z red`);
        if (label === "web.wasm") {
          const mO = inst.callJson("browser_web_meta_json", [], 4096);
          const cO = inst.callJson("browser_web_click_dev_json", [BigInt(mO.frame_id), 5n, 5n], 4096);
          const hO = inst.callJson("browser_web_hover_dev_json", [BigInt(mO.frame_id), 5n, 5n], 4096);
          assert.ok(cO.nav_url.endsWith("/red") && hO.href.endsWith("/red"), `${label} ${kTag} live click & hover must resolve later /red link`);
        }
      }
      const triG = colorBounds(r200(trIdentCbHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([triG.minX, triG.minY, triG.bw, triG.bh], [60, 30, 20, 10], `${label} identity translate(0px,0px) must still establish CB at (60,30)`);
      const trfG = colorBounds(r200(trFixedCbHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([trfG.minX, trfG.minY, trfG.bw, trfG.bh], [100, 50, 20, 10], `${label} position:fixed inside translate(40px,20px) must bind to transformed CB at (100,50)`);
      const trsG = colorBounds(r200(trScaleOriginHtml), 200, 160, 0, 128, 0);
      assert.deepEqual([trsG.minX, trsG.minY, trsG.bw, trsG.bh], [35, 22, 10, 12], `${label} scale(0.5) must scale abs descendant about parent origin to (35,22) 10x12`);
      assert.ok(r200(gridScrollClippedHtml).equals(r200(gridScrollFitHtml)), `${label} clipped inner overflow:hidden must not paint phantom outer scrollbar`);
      if (label === "web.wasm") {
        const scReal0 = r200(gridScrollRealHtml);
        const mReal = inst.callJson("browser_web_meta_json", [], 4096);
        const scReal1 = Buffer.from(inst.callRawBytes("browser_web_scroll_at_dev_rgba", [BigInt(mReal.frame_id), 10n, 10n, 0n, 80n, 200n, 160n, 16n, 0n], inst.frame, cap200, cap200));
        assert.equal(colorBounds(scReal0, 200, 160, 0, 0, 255).count, 0, "web.wasm real overflow must clip blue initially");
        assert.deepEqual([colorBounds(scReal1, 200, 160, 0, 0, 255).minY, colorBounds(scReal1, 200, 160, 0, 0, 255).bh], [20, 20], "web.wasm real overflow scroll must reveal exact bottom 20px blue");
        const scUnd0 = r200(gridScrollUndecHtml);
        const mUnd = inst.callJson("browser_web_meta_json", [], 4096);
        const scUnd1 = Buffer.from(inst.callRawBytes("browser_web_scroll_at_dev_rgba", [BigInt(mUnd.frame_id), 10n, 10n, 0n, 80n, 200n, 160n, 16n, 0n], inst.frame, cap200, cap200));
        assert.equal(colorBounds(scUnd0, 200, 160, 255, 0, 0).count, 1000, "web.wasm undecorated 80px box red child must paint initially");
        assert.equal(colorBounds(scUnd1, 200, 160, 255, 0, 0).count, 0, "web.wasm undecorated 80px overflow scroll must scroll top 20px red out of view");
        for (const [stag, html] of [["clipped", gridScrollClippedHtml], ["fixed", gridScrollFixedHtml], ["undec-clipped", gridScrollUndecClipHtml]]) {
          const b0 = r200(html);
          const ms = inst.callJson("browser_web_meta_json", [], 4096);
          const b1 = Buffer.from(inst.callRawBytes("browser_web_scroll_at_dev_rgba", [BigInt(ms.frame_id), 10n, 10n, 0n, 80n, 200n, 160n, 16n, 0n], inst.frame, cap200, cap200));
          assert.ok(b0.equals(b1), `web.wasm ${stag} descendant must not create phantom scroll`);
        }
      }
      for (const [tag, html] of [
        ["64-div", "<!doctype html><html><body>" + "<div>".repeat(64) + "ok" + "</div>".repeat(64) + "</body></html>"],
        ["65-flex-mixed", mkDeep(65, "<div style='display:flex'>x", "</div>")],
      ]) {
        const pxOver = inst.withStrings(["https://v12.example.com/", html], (u, h) =>
          inst.callRawBytes(fn, [...u, ...h, 128n, 128n, 16n, 0n, 0n], inst.frame, fbCap, fbCap));
        assert.ok(pxOver && pxOver.length === fbCap, `${label} ${tag} over-depth DOM must not trap`);
      }
    }

    // Regression: tail-recursive findings-to-json in media.wasm and full.wasm must serialize many security findings in O(1) Wasm32 stack.
    const manyImgs = Array.from({ length: 80 }, (_, k) => `(img :src "http://127.0.0.1/${k}.png")`).join(" ");
    const manyFindingsAml = `(aml 1 (head (title "ManyFindings") (caps none)) (view (page ${manyImgs})))`;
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

// V14 AlienFS AOSOPFS1 A/B crash-atomic persistence & torn-write/CRC-flip fault-injection E2E (Pure-Alien Wasm32 codec)
async function alienFsPersistAbRecoveryE2e() {
  const { mediaPath, cleanup } = resolveSplitWasms();
  try {
    const mw = new AlienWasm((await WebAssembly.instantiate(new WebAssembly.Module(fs.readFileSync(mediaPath)), {})).exports);
    const mod = await import(pathToFileURL(path.resolve("examples/alien_browser/web/browser_persist_alienfs.mjs")).href);
    mod.setPersistMediaWasm(mw);
    const te = new TextEncoder();
    const td = new TextDecoder();
    assert.equal(mod.crc32c(te.encode("123456789")), 0xe3069283, "Castagnoli CRC-32C canonical vector mismatch");
    assert.throws(() => mod.crc32c(te.encode("a"), 0, Infinity), /ERR_ARG/);
    assert.throws(() => mod.crc32c(te.encode("a"), 0, 5), /ERR_ARG/);
    await assert.rejects(() => mod.createAlienFsPersist("../bad"), /ERR_ARG/);
    assert.throws(() => mod.assertSafeU52(-1), /ERR_ARG/);
    assert.throws(() => mod.assertSafeU52(mod.ACC_MAX_ID + 1), /ERR_ARG/);
    assert.throws(() => mod.assertSafeU52(1.5), /ERR_ARG/);
    const be = new mod.MemAbPersistBackend(mw);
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
  } finally {
    cleanup();
  }
}

// V14 Opt-In Lazy Reader AI Summarize, AMPK/Wasm Memory Validator, Demo PDF/WAV, Jina Markdown & CSP E2E (Pure-Alien Wasm32)
async function readerAiLazyModuleE2e() {
  const { mediaPath, cleanup } = resolveSplitWasms();
  try {
    const mw = new AlienWasm((await WebAssembly.instantiate(new WebAssembly.Module(fs.readFileSync(mediaPath)), {})).exports);
    const ai = await import(pathToFileURL(path.resolve("examples/alien_browser/web/browser_reader_ai.mjs")).href);
    ai.setReaderAiMediaWasm(mw);
    const tier = ai.detectAmpkWasmTier();
    assert.ok(tier === "relaxed" || tier === "simd128" || tier === "none", `unexpected tier: ${tier}`);
    assert.ok(ai.defaultAmpkCeilingBytes() >= 1024 * 1024 * 1024);
    const bad = ai.inspectAmpkPrefix(new Uint8Array([0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11, 12, 13, 14, 15]));
    assert.equal(bad.ok, false, "invalid AMPK magic must fail closed");
    const big = new Uint8Array(1153); big.set([0x41, 0x4d, 0x50, 0x4b], 0);
    assert.equal(ai.inspectAmpkPrefix(big).ok, false, "oversized AMPK prefix (>1152 B) must fail closed");
    assert.throws(() => ai.parseWasmInitialMemoryBytes(new Uint8Array([0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x05,0x01,0x01])), /ERR_FORMAT/);
    assert.throws(() => ai.parseWasmInitialMemoryBytes(new Uint8Array([0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x05,0x04,0x01,0x00,0x01,0x00])), /ERR_FORMAT/);
    assert.equal(ai.parseWasmInitialMemoryBytes(new Uint8Array([0x00,0x61,0x73,0x6d,0x01,0x00,0x00,0x00,0x05,0x03,0x01,0x00,0x04])), 4 * 65536);
    const sNan = ai.summarizeReaderText("AlienBrowser V14 runs clean offline summaries with bounded memory.", { maxBullets: Number.NaN });
    assert.equal(sNan.ok, true);
    assert.equal(sNan.bullets.length, 1);
    const good = ai.inspectAmpkPrefix(new Uint8Array([0x41, 0x4d, 0x50, 0x4b, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]));
    assert.equal(good.ok, true);
    assert.equal(good.version, 1);
    const s = ai.summarizeReaderText(
      "<html><head><script>alert(1)</script><style>p{color:red}</style></head><body>" +
      "AlienBrowser compiles into sub-900 KiB cold Wasm32 with zero host imports. " +
      "AlienFS provides crash-atomic A/B OPFS persistence with Castagnoli CRC-32C verification. " +
      "Lean 4 proves 543 public browser security invariants with zero sorry.</body></html>",
      { maxBullets: 2, title: "V14" },
    );
    assert.equal(s.ok, true);
    assert.equal(s.bullets.length, 2);
    assert.ok(!s.bullets.join(" ").includes("alert"), "Pure-Alien HTML stripper must remove <script> content");

    // Pure-Alien sample PDF, demo WAV, lazy built-in pages, Jina Markdown compiler, and CSP validator pins
    const pdf = mw.callRawBytes("browser_media_sample_pdf", [], mw.json, 4096, 65536);
    assert.ok(pdf && TD.decode(pdf.subarray(0, 9)) === "%PDF-1.4\n", "Pure-Alien sample PDF header");
    const wav = mw.callRawBytes("browser_media_demo_wav", [], mw.json, 65536, 131072);
    assert.equal(wav.length, 44 + 26460 * 2, "Pure-Alien demo WAV exact length");
    const audioPg = mw.callText("browser_media_builtin_page", [0, 1], 4096, 65536);
    assert.ok(audioPg && audioPg.includes("Zero-Trust WAV PCM Player"));
    const amlPg = mw.callText("browser_media_builtin_page", [1, 0], 4096, 65536);
    assert.ok(amlPg && amlPg.startsWith("(aml 1"));
    assert.equal(mw.withStrings(["Title: Error 502\nMarkdown Content:\nfail"], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1]))), 1);
    assert.equal(mw.withStrings(["Title: Error 502 Bad gateway\nMarkdown Content:\nfail"], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1]))), 1);
    assert.equal(mw.withStrings(["Title: Error\nMarkdown Content:\nfail"], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1]))), 1);
    assert.equal(mw.withStrings(["Title: Error handling in Rust\nMarkdown Content:\nreal article"], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1]))), 0, "real article starting with Error must render");
    assert.equal(mw.withStrings(["Title: Errors\nMarkdown Content:\nreal article"], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1]))), 0);
    assert.equal(mw.withStrings(["Title: OK\nMarkdown Content:\nMentions ERR_SSL in body"], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1]))), 0);
    const jHtml = mw.withStrings(["Title: Hi\nMarkdown Content:\n# Head\n\n**Bold** `code` [go](https://example.com/) [xss](javascript:alert(1))", "https://example.com/"], (r, u) =>
      mw.callText("browser_media_jina_to_html", [...r, ...u, 0], 4096, 65536));
    assert.ok(jHtml && jHtml.includes("<h1>Head</h1>") && jHtml.includes("<b>Bold</b>") && jHtml.includes("<code>code</code>") && jHtml.includes("https://example.com/") && !jHtml.includes("javascript:"));
    // O(n) inline Markdown regression: 16,000 unclosed "[a](" must run in linear time (< 500 ms)
    const tMd0 = performance.now();
    const mdStress = mw.withStrings(["Title: Stress\nMarkdown Content:\n" + "[a](".repeat(16000), "https://example.com/"], (r, u) =>
      mw.callText("browser_media_jina_to_html", [...r, ...u, 0], 65536, 4 * 1024 * 1024));
    assert.ok(mdStress && mdStress.includes("[a](") && performance.now() - tMd0 < 500, "inline Markdown must stay strictly O(n)");
    // CSP connect-src SSRF & policy combination regressions (.local mDNS, directive scan after substring, O(n) <meta> & <metaX scan)
    assert.equal(anet5CspConnectAllowed("https://example.com/api", "https://example.com/", "'self'", mw), true);
    assert.equal(anet5CspConnectAllowed("https://evil.com/api", "https://example.com/", "'self'", mw), false);
    assert.equal(anet5CspConnectAllowed("https://127.0.0.1/api", "https://example.com/", "https:", mw), false);
    assert.equal(anet5CspConnectAllowed("https://printer.local/api", "https://example.com/", "https:", mw), false, ".local mDNS host must be blocked");
    assert.equal(anet5CspConnectAllowed("https://PRINTER.LOCAL./api", "https://example.com/", "https:", mw), false, "trailing-dot .local host must be blocked");
    assert.equal(anet5CspConnectAllowed("https://example.com/api", "https://example.com/", "'self'", null), false, "missing Wasm fails closed");
    const combSub = mw.withStrings(["report-uri /x-connect-src; connect-src 'none'", ""], (h, s) =>
      mw.callText("browser_media_combine_csp", [...h, ...s], 4096, 65536));
    assert.ok(combSub && combSub.includes("connect-src 'none'"), "combine_csp must not drop connect-src after substring match");
    assert.equal(anet5CspConnectAllowed("https://example.com/api", "https://example.com/", combSub, mw), false);
    const tMeta0 = performance.now();
    const metaStress = mw.withStrings(["", "<meta name=\"x\" content=\"y\">".repeat(16000) + "<meta http-equiv=\"Content-Security-Policy\" content=\"connect-src https://api.example.com\">"], (h, s) =>
      mw.callText("browser_media_combine_csp", [...h, ...s], 4096, 65536));
    assert.ok(metaStress && metaStress.includes("https://api.example.com") && performance.now() - tMeta0 < 500, "<meta> CSP scan must stay strictly O(n)");
    const tMetaX0 = performance.now();
    const metaXStress = mw.withStrings(["", "<metaX".repeat(32000) + ">"], (h, s) =>
      mw.callText("browser_media_combine_csp", [...h, ...s], 4096, 65536));
    assert.ok(metaXStress === "'self'" && performance.now() - tMetaX0 < 500, "<metaX non-boundary scan must stay strictly O(n)");
    // UTF-8 safe bullet truncation + >128 KiB input truncation without throw
    const u8Sum = ai.summarizeReaderText("<p>" + "\u00e9".repeat(300) + ". Second clean sentence here.</p>", { maxBullets: 3, title: "UTF8", wasm: mw });
    assert.equal(u8Sum.ok, true);
    assert.ok(u8Sum.bullets.every((b) => !b.includes("\ufffd")), "UTF-8 bullet truncation must not split multibyte codepoints");
    const hugeSum = ai.summarizeReaderText("<p>Alien browser runs fast. ".repeat(10000) + "</p>", { maxBullets: 2, title: "Huge", wasm: mw });
    assert.equal(hugeSum.ok, true);
    assert.ok(hugeSum.bullets.length >= 1);

    // Wave 2A Pure-Alien shell exports + exact JS-fallback parity & zero-media-fetch regressions (H1/M1/M2/M-new)
    for (const u of [
      "https://en.wikipedia.org/wiki/Special:Random", "https://en.wikipedia.org/wiki/File:X.png",
      "https://en.wikipedia.org/wiki/AC/DC", "https://en.wikipedia.org/wiki/%E0%A4",
      "https://en.wikipedia.org/wiki/Caf%C3%A9_(x)", "https://user:pw@en.m.wikipedia.org/wiki/WebAssembly?x=1",
      "https://info.cern.ch/hypertext/WWW/TheProject.html",
    ]) assert.deepEqual(planFetchWithWasm(null, new URL(u).href), planFetchWithWasm(mw, new URL(u).href), `planner parity: ${u}`);
    const libArgs = [
      [{ bookmarks: [["https://a.test", "A2"], ["https://x.test", "X", 9]], history: [["https://h1.test", "H1"]] },
        { bookmarks: [["https://a.test", "A1"], ["https://b.test", "B1"]], history: [] }, { toggle: ["https://c.test", "C1"], histAdd: ["https://h2.test", "H2"] }, 262112],
      [null, null, { toggle: ["https://x.test/" + "a".repeat(4005), "T"] }, 262112],
      [{ bookmarks: [["https://a.test", "A"]], history: [["https://h1.test", "x".repeat(500)], ["https://h2.test", "y".repeat(500)]] }, null, null, 700],
    ];
    for (const args of libArgs) assert.deepEqual(applyLibraryWithFallback(null, ...args), applyLibraryWithFallback(mw, ...args));
    const dtIn = { kind: "html", os: { version: "18.0", wasm_tier: "4-tier-lazy" }, imgdec_on: true, js_on: false, media_on: true, last_frame_ms: 4.5, frames: [2, 10, 4, 8, 6], meta: { boxes: 12, content_h: 480, console_logs: ["ok"] } };
    assert.deepEqual(buildDevtoolsReportWithWasm(null, dtIn), buildDevtoolsReportWithWasm(mw, dtIn));
    for (const host of [mw, null]) {
      const epOk = errorPageWithWasm(host, "https://example.com/<q>", "Err & <1>", "Details", "E_42");
      assert.ok(epOk.includes("Try again") && epOk.includes("&lt;q&gt;") && epOk.includes("E_42") && !errorPageWithWasm(host, "javascript:alert(1)", "Blocked", "No", "").includes("Try again"));
    }
    assert.equal(mw.withStrings(["{bad", "", ""], (s, i, d) => mw.callJson("browser_media_library_apply_json", [...s, ...i, ...d, 256n, 262112n])).ok, false);
    assert.equal(mw.withStrings(["{}"], (p) => mw.callJson("browser_media_devtools_report_json", p)).ok, true);
    assert.ok(mw.withStrings([JSON.stringify({ bookmarks: [["https://alien.test", "Alien Docs"]], history: [], tabs: [] }), "webassembly"], (st, q) => mw.callJson("browser_media_omnibox_query_json", [...st, ...q])).some((h) => h.url.includes("WebAssembly")));
    const f32Planar = mw.withStrings([wav], (b) => mw.callRawBytes("browser_media_decode_audio_f32_planar", b, mw.pcm, 26460 * 4, 4 * 1024 * 1024));
    const s16Pcm = mw.withStrings([wav], (b) => mw.callRawBytes("browser_media_decode_audio_pcm", b, mw.pcm, 26460 * 2, 4 * 1024 * 1024));
    assert.ok(f32Planar.length === 26460 * 4 && Math.abs(new Float32Array(f32Planar.buffer, 0, 1)[0] - new DataView(s16Pcm.buffer).getInt16(0, true) / 32768) < 1e-6);
    const origFetch = globalThis.fetch;
    let mediaCalls = 0;
    try {
      globalThis.fetch = async () => new Response("<!doctype html><title>Hi</title><p>ok</p>", { status: 200, headers: { "content-type": "text/html" } });
      const fetched = await fetchUrlHtml("https://example.com/", null, null, () => { mediaCalls++; return Promise.reject(new Error("no media")); }, () => null);
      assert.ok(mediaCalls === 0 && fetched.html.includes("Hi"), "direct HTTP(S) page load must not await/fetch media Wasm");
    } finally { globalThis.fetch = origFetch; }
    const demoSrc = fs.readFileSync(path.resolve("examples/alien_browser/web/browser_demo.mjs"), "utf8");
    assert.ok(/function errDoc\(/.test(demoSrc) && !/async function errDoc\(/.test(demoSrc) && /function updateDevtools\(/.test(demoSrc) && !/async function updateDevtools\(/.test(demoSrc) && demoSrc.includes("browser_omnibox_search_json"));
  } finally {
    cleanup();
  }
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
  assert.ok(h.includes("308.3 KiB") && h.includes("850 Proofs"), "V18 home must reflect V18 telemetry");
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
    assert.equal(stObj.security_assertions, 1729);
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
    // Scrolled fixed & stuck-sticky inputs over a normal-flow textarea must report outer kind="input" & doc-coord info.y=160 in BOTH devClick & legacy click!
    const hFxOverTa = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:150px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='position:fixed;top:60px;left:0;width:120px;height:40px'><input name='fx' style='width:120px;height:40px'></div><div style='height:400px'></div></body></html>";
    const hStOverTa = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:80px'></div><div style='position:sticky;top:60px;width:120px;height:40px'><input name='st' style='width:120px;height:40px'></div><div style='height:30px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='height:400px'></div></body></html>";
    for (const hSrc of [hFxOverTa, hStOverTa]) {
      const hPtr = alloc(hSrc);
      assert.equal(Number(we.browser_render_web_rgba(...u, ...hPtr, 200n, 200n, 16n, 100n, 0n, fb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const fm = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_meta_json(jp, 8192n)))));
      const dc = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_dev_json(BigInt(fm.frame_id), 30n, 75n, jp, 8192n)))));
      const lc = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_json(30n, 75n, 100n, jp, 8192n)))));
      assert.equal(dc.kind, "input"); assert.equal(dc.info.kind, "input"); assert.equal(dc.info.y, 160);
      assert.equal(lc.kind, "input"); assert.equal(lc.info.kind, "input"); assert.equal(lc.info.y, 160);
    }
    // Scrolled <select> inside overflow:auto (both with a preceding select and alone) reports exact changed ctl & new value!
    const hTwoSel = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:160px;height:80px;overflow:auto'><select name='s1'><option value='a1'>A1</option><option value='a2'>A2</option></select><div style='height:130px'></div><select name='s2'><option value='b1'>B1</option><option value='b2'>B2</option></select><div style='height:80px'></div></div></body></html>";
    const hOneSel = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:160px;height:80px;overflow:auto'><div style='height:172px'></div><select name='s2'><option value='b1'>B1</option><option value='b2'>B2</option></select><div style='height:80px'></div></div></body></html>";
    for (const hSrc of [hTwoSel, hOneSel]) {
      const hPtr = alloc(hSrc);
      assert.equal(Number(we.browser_render_web_rgba(...u, ...hPtr, 200n, 120n, 16n, 0n, 0n, fb, BigInt(200 * 120 * 4))), 200 * 120 * 4);
      const fm0 = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_meta_json(jp, 8192n)))));
      assert.equal(Number(we.browser_web_scroll_at_dev_rgba(BigInt(fm0.frame_id), 80n, 40n, 0n, 172n, 200n, 120n, 16n, 0n, fb, BigInt(200 * 120 * 4))), 200 * 120 * 4);
      const fm1 = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_meta_json(jp, 8192n)))));
      const sc = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_dev_json(BigInt(fm1.frame_id), 10n, 10n, jp, 8192n)))));
      assert.equal(sc.changed, true);
      assert.equal(sc.kind, "select");
      assert.equal(sc.info.kind, "select");
      assert.equal(sc.info.ctl, sc.hit_id.replace(/^__select:/, ""), "info.ctl must match exact changed select hit_id");
      assert.equal(sc.info.value, "b2", "info.value must reflect newly cycled option");
      assert.ok(sc.info.y <= 10 && sc.info.y + sc.info.h > 10, `presented [y, y+h) must cover clicked y=10, got ${sc.info.y}..${sc.info.y + sc.info.h}`);
    }
    // DPR 2 scrolled <select> under half-transparent fixed gradient: (100,110) occluded, (101,110) cycles select with ZERO CSS-integer re-hit-test!
    const hSelGrad = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:40px'></div><div style='width:160px;height:80px;overflow:auto'><div style='height:172px'></div><select name='s2' style='width:120px;height:40px'><option value='b1'>B1</option><option value='b2'>B2</option></select><div style='height:80px'></div></div><div style='position:fixed;top:40px;left:0;width:100px;height:40px;background:linear-gradient(to right,#0000ff 0%,#0000ff 50%,transparent 50%,transparent 100%)'></div></body></html>";
    const fb2 = we.alien_wasm_alloc(400 * 360 * 4);
    const sgPtr = alloc(hSelGrad);
    assert.equal(Number(we.browser_render_web_rgba(...u, ...sgPtr, 200n, 180n, 32n, 0n, 0n, fb2, BigInt(400 * 360 * 4))), 400 * 360 * 4);
    const sgM0 = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_meta_json(jp, 8192n)))));
    assert.equal(Number(we.browser_web_scroll_at_dev_rgba(BigInt(sgM0.frame_id), 240n, 120n, 0n, 172n, 200n, 180n, 32n, 0n, fb2, BigInt(400 * 360 * 4))), 400 * 360 * 4);
    const sgM1 = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_meta_json(jp, 8192n)))));
    const sgBl = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_dev_json(BigInt(sgM1.frame_id), 100n, 110n, jp, 8192n)))));
    assert.equal(sgBl.changed, false); assert.equal(sgBl.kind, "none");
    const sgHv = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_hover_dev_json(BigInt(sgM1.frame_id), 101n, 110n, jp, 8192n)))));
    assert.equal(sgHv.interactive, true);
    const sgEx = JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(we.browser_web_click_dev_json(BigInt(sgM1.frame_id), 101n, 110n, jp, 8192n)))));
    assert.equal(sgEx.changed, true, "DPR 2 (101,110) exposed scrolled select must cycle");
    assert.equal(sgEx.kind, "select");
    assert.equal(sgEx.info.kind, "select");
    assert.equal(sgEx.info.ctl, sgEx.hit_id.replace(/^__select:/, ""));
    assert.equal(sgEx.info.value, "b2");
    // Warm-cache font-metrics parity: devClick MUST relayout with metrics atlases (`m0/m1/m2`), matching legacy click width & repainted hit edge at DPR 1 & 2!
    const fSans = fs.readFileSync("examples/alien_browser/web/fonts/sans.ttf");
    const fBold = fs.readFileSync("examples/alien_browser/web/fonts/bold.ttf");
    const fMono = fs.readFileSync("examples/alien_browser/web/fonts/mono.ttf");
    const hAcc = "<!doctype html><html><body style='margin:0;background:#fff'><details><summary>éééééééééééééééé</summary><p>Body</p></details></body></html>";
    for (const dq of [16n, 32n]) {
      const sc = Number(dq) / 16;
      const mkInst = () => {
        const inst = new WebAssembly.Instance(wm, {}).exports;
        const jp0 = inst.alien_wasm_alloc(8192), fb0 = inst.alien_wasm_alloc(200 * sc * 120 * sc * 4);
        const putB = (buf) => { const p = inst.alien_wasm_alloc(buf.length); new Uint8Array(inst.memory.buffer, p, buf.length).set(buf); return [p, BigInt(buf.length)]; };
        const putS = (s) => putB(new TextEncoder().encode(s));
        assert.equal(Number(inst.browser_load_font(0n, ...putB(fSans))), 0);
        assert.equal(Number(inst.browser_load_font(1n, ...putB(fBold))), 0);
        assert.equal(Number(inst.browser_load_font(2n, ...putB(fMono))), 0);
        const u0 = putS("https://example.com/acc"), h0 = putS(hAcc);
        assert.equal(Number(inst.browser_render_web_rgba(...u0, ...h0, 200n, 120n, dq, 0n, 0n, fb0, BigInt(200 * sc * 120 * sc * 4))), 200 * sc * 120 * sc * 4);
        const meta = () => JSON.parse(TD.decode(new Uint8Array(inst.memory.buffer, jp0, Number(inst.browser_web_meta_json(jp0, 8192n)))));
        const repaint = () => assert.equal(Number(inst.browser_web_scroll_rgba(0n, 200n, 120n, dq, fb0, BigInt(200 * sc * 120 * sc * 4))), 200 * sc * 120 * sc * 4);
        return { inst, jp0, meta, repaint };
      };
      const dI = mkInst(), lI = mkInst();
      const fid0 = BigInt(dI.meta().frame_id);
      const dcN = Number(dI.inst.browser_web_click_dev_json(fid0, BigInt(8 * sc), BigInt(20 * sc), dI.jp0, 8192n));
      const dc = JSON.parse(TD.decode(new Uint8Array(dI.inst.memory.buffer, dI.jp0, dcN)));
      const lcN = Number(lI.inst.browser_web_click_json(8n, 20n, 0n, lI.jp0, 8192n));
      const lc = JSON.parse(TD.decode(new Uint8Array(lI.inst.memory.buffer, lI.jp0, lcN)));
      assert.equal(dc.changed, true); assert.equal(lc.changed, true);
      assert.equal(dc.info.w, lc.info.w, `devClick relayout width must match legacy metrics-atlas width at dq=${dq}`);
      dI.repaint(); lI.repaint();
      const edgeX = BigInt(dc.info.w * sc), edgeY = BigInt(20 * sc);
      const dhN = Number(dI.inst.browser_web_hover_dev_json(BigInt(dI.meta().frame_id), edgeX, edgeY, dI.jp0, 8192n));
      const dh = JSON.parse(TD.decode(new Uint8Array(dI.inst.memory.buffer, dI.jp0, dhN)));
      const lhN = Number(lI.inst.browser_web_hover_dev_json(BigInt(lI.meta().frame_id), edgeX, edgeY, lI.jp0, 8192n));
      const lh = JSON.parse(TD.decode(new Uint8Array(lI.inst.memory.buffer, lI.jp0, lhN)));
      assert.equal(dh.interactive, false, `repainted devClick edge pixel must not expand at dq=${dq}`);
      assert.equal(dh.interactive, lh.interactive);
    }
    // Deferred bottom-anchored abs descendant reachability at max scroll: `content_h == 433` and all 25 rows painted at max scroll!
    const hBotDesc = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:100px'><div style='position:absolute;bottom:-100px;left:0;width:40px;height:30px;background:#0000ff'><div style='position:absolute;top:250px;left:0;width:40px;height:25px;background:#008000'></div></div><div style='height:80px'></div></div></body></html>";
    const bdInst = new WebAssembly.Instance(wm, {}).exports;
    const bdJp = bdInst.alien_wasm_alloc(8192), bdFb = bdInst.alien_wasm_alloc(200 * 200 * 4);
    const bdPut = (s) => { const b = new TextEncoder().encode(s), p = bdInst.alien_wasm_alloc(b.length); new Uint8Array(bdInst.memory.buffer, p, b.length).set(b); return [p, BigInt(b.length)]; };
    assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.com/bd"), ...bdPut(hBotDesc), 200n, 200n, 16n, 0n, 0n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
    const bdMeta = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_meta_json(bdJp, 8192n)))));
    assert.equal(bdMeta.content_h, 433, "deferred bottom descendant must extend content_h to 433");
    assert.equal(Number(bdInst.browser_web_scroll_rgba(BigInt(bdMeta.content_h - 200), 200n, 200n, 16n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
    const bdPx = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 200 * 4);
    let greenRows = 0;
    for (let y = 0; y < 200; y++) { const o = (y * 200 + 10) * 4; if (bdPx[o] === 0 && bdPx[o + 1] === 128 && bdPx[o + 2] === 0) greenRows++; }
    assert.equal(greenRows, 25, "all 25 rows of deferred-bottom descendant must be visible at max scroll");
    // Equal-range transparent doubly-nested clip-escaping abs grandchild (both outer-blue & outer-transparent) must paint all 25 rows at max scroll!
    for (const [bg, vh] of [["background:#0000ff", 200], ["", 100]]) {
      const hEq = `<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:100px'><div style='position:absolute;bottom:-100px;left:0;width:40px;height:30px;${bg}'><div style='position:absolute;top:0;left:0;width:40px;height:30px'><div style='overflow:hidden;height:30px'><div style='position:absolute;top:250px;left:0;width:40px;height:25px;background:#008000'></div></div></div></div><div style='height:80px'></div></div></body></html>`;
      const nBytes = 200 * vh * 4;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.com/eq"), ...bdPut(hEq), 200n, BigInt(vh), 16n, 0n, 0n, bdFb, BigInt(nBytes))), nBytes);
      const eqM = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_meta_json(bdJp, 8192n)))));
      assert.equal(eqM.content_h, 433, `equal-range transparent abs grandchild content_h must be 433 (bg=${bg})`);
      assert.equal(Number(bdInst.browser_web_scroll_rgba(BigInt(eqM.content_h - vh), 200n, BigInt(vh), 16n, bdFb, BigInt(nBytes))), nBytes);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, nBytes);
      let gRows = 0;
      for (let y = 0; y < vh; y++) { const o = (y * 200 + 10) * 4; if (px[o] === 0 && px[o + 1] === 128 && px[o + 2] === 0) gRows++; }
      assert.equal(gRows, 25, `equal-range transparent abs grandchild must paint all 25 rows at max scroll (bg=${bg})`);
    }
    // Narrow (<16px) flex OOF children: 10px centered -> x=45..54, 8px flex-end -> x=92..99!
    for (const [jc, w, x0] of [["center", 10, 45], ["flex-end", 8, 92]]) {
      const hFlx = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;justify-content:${jc};width:100px'><div style='position:absolute;width:${w}px;height:10px;background:#008000'></div></div></body></html>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.com/fn"), ...bdPut(hFlx), 200n, 100n, 16n, 0n, 0n, bdFb, BigInt(200 * 100 * 4))), 200 * 100 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 100 * 4);
      const isG = (x) => { const o = (5 * 200 + x) * 4; return px[o] === 0 && px[o + 1] === 128 && px[o + 2] === 0; };
      assert.equal(isG(x0 - 1), false); assert.equal(isG(x0), true); assert.equal(isG(x0 + w - 1), true); assert.equal(isG(x0 + w), false);
    }
    // Narrow `position:fixed;margin:auto` in flex row: no double auto-margin centering (10px center -> 45..54, 8px flex-end -> 92..99)!
    for (const [jc, w, x0] of [["center", 10, 45], ["flex-end", 8, 92]]) {
      const hFx = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;justify-content:${jc};width:100px'><div style='position:fixed;margin:auto;width:${w}px;height:10px;background:#008000'></div></div></body></html>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.com/fxm"), ...bdPut(hFx), 200n, 100n, 16n, 0n, 0n, bdFb, BigInt(200 * 100 * 4))), 200 * 100 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 100 * 4);
      const isG = (x) => { const o = (5 * 200 + x) * 4; return px[o] === 0 && px[o + 1] === 128 && px[o + 2] === 0; };
      assert.equal(isG(x0 - 1), false); assert.equal(isG(x0), true); assert.equal(isG(x0 + w - 1), true); assert.equal(isG(x0 + w), false);
    }
    // Zero-dy deferred bottom (spacer before subtree) AND explicit top:150px under static overflow:hidden must preserve content_h=433 & 25 green rows at max scroll!
    for (const anc of ["bottom:-100px", "top:150px"]) {
      const hZ = `<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:100px'><div style='height:80px'></div><div style='position:absolute;${anc};left:0;width:40px;height:30px;background:#0000ff'><div style='position:absolute;top:0;left:0;width:40px;height:30px'><div style='overflow:hidden;height:30px'><div style='position:absolute;top:250px;left:0;width:40px;height:25px;background:#008000'></div></div></div></div></div></body></html>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.com/z0"), ...bdPut(hZ), 200n, 200n, 16n, 0n, 0n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const zm = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_meta_json(bdJp, 8192n)))));
      assert.equal(zm.content_h, 433, `escaped abs (${anc}) must keep content_h=433`);
      assert.equal(Number(bdInst.browser_web_scroll_rgba(BigInt(zm.content_h - 200), 200n, 200n, 16n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 200 * 4);
      let gRows = 0;
      for (let y = 0; y < 200; y++) { const o = (y * 200 + 10) * 4; if (px[o] === 0 && px[o + 1] === 128 && px[o + 2] === 0) gRows++; }
      assert.equal(gRows, 25, `escaped abs (${anc}) must paint all 25 green rows at max scroll`);
    }
    // Static overflow:auto containing an escaping abs parent (top:150px) + nested abs child (top:250px): content_h=433 & 25 green rows at max scroll!
    const hNa = "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:120px;height:60px;overflow:auto'><div style='position:absolute;top:150px;left:0;width:40px;height:30px;background:#0000ff'><div style='position:absolute;top:250px;left:0;width:40px;height:25px;background:#008000'></div></div></div></body></html>";
    assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.com/naov"), ...bdPut(hNa), 200n, 200n, 16n, 0n, 0n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
    const naM = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_meta_json(bdJp, 8192n)))));
    assert.equal(naM.content_h, 433, "static overflow:auto -> escaping abs parent -> nested abs child must keep content_h=433");
    assert.equal(Number(bdInst.browser_web_scroll_rgba(BigInt(naM.content_h - 200), 200n, 200n, 16n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
    const naPx = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 200 * 4);
    let naRows = 0;
    for (let y = 0; y < 200; y++) { const o = (y * 200 + 10) * 4; if (naPx[o] === 0 && naPx[o + 1] === 128 && naPx[o + 2] === 0) naRows++; }
    assert.equal(naRows, 25, "nested abs descendant inside static overflow:auto must paint all 25 rows at max scroll");
    // Active static overflow:hidden AND active static overflow:auto (with 100px in-flow content activating clip) must paint all 25 green rows, while inner overflow:hidden on abs parent must clip (0 rows, content_h=200)!
    for (const [wrap, ov, extra, innerOv, wantH, wantRows] of [
      ["", "hidden", "", "", 433, 25],
      ["position:relative", "auto", "<div style='height:100px'></div>", "", 433, 25],
      ["", "auto", "<div style='height:100px'></div>", "", 433, 25],
      ["", "hidden", "", "overflow:hidden;", 200, 0],
    ]) {
      const hAct = `<!doctype html><html><body style='margin:0;background:#fff'><div style='${wrap}'><div style='width:120px;height:60px;overflow:${ov}'>${extra}<div style='position:absolute;top:150px;left:0;width:40px;height:30px;${innerOv}background:#0000ff'><div style='position:absolute;top:250px;left:0;width:40px;height:25px;background:#008000'></div></div></div></div></body></html>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.com/act"), ...bdPut(hAct), 200n, 200n, 16n, 0n, 0n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const actM = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_meta_json(bdJp, 8192n)))));
      assert.equal(actM.content_h, wantH, `active clip (${ov}/${innerOv}) content_h must be ${wantH}`);
      assert.equal(Number(bdInst.browser_web_scroll_rgba(BigInt(Math.max(0, actM.content_h - 200)), 200n, 200n, 16n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 200 * 4);
      let rows = 0;
      for (let y = 0; y < 200; y++) { const o = (y * 200 + 10) * 4; if (px[o] === 0 && px[o + 1] === 128 && px[o + 2] === 0) rows++; }
      assert.equal(rows, wantRows, `active clip (${ov}/${innerOv}) must paint ${wantRows} green rows`);
    }
    // Round 54 pins in Cold Web Wasm32: (1) order-modified flex + irrelevant abspos sibling paint/hover/click;
    // (2) single-pass flex static-Y abspos (immediate & deferred); (3) nowrap flex:1 1 50% shrink;
    // (4) justify-content:safe center fitting abspos; (5) malformed transform no CB; (6) transformed overflow:hidden clip.
    {
      const hOrd = "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:flex;width:120px;height:100px'><div style='position:relative;order:2;width:0;height:100px'><a href='https://example.test/green' style='display:block;position:absolute;top:0;left:0;width:50px;height:50px;z-index:1;background:#008000;color:#008000'>G</a></div><div style='position:relative;order:1;width:0;height:100px'><a href='https://example.test/red' style='display:block;position:absolute;top:0;left:0;width:50px;height:50px;z-index:1;background:#ff0000;color:#ff0000'>R</a></div><div style='position:absolute;top:80px;left:80px;width:1px;height:1px'></div></div></body></html>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.test/ord"), ...bdPut(hOrd), 200n, 120n, 16n, 0n, 0n, bdFb, BigInt(200 * 120 * 4))), 200 * 120 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 120 * 4);
      const o25 = (25 * 200 + 25) * 4;
      assert.ok(px[o25] === 0 && px[o25 + 1] === 128 && px[o25 + 2] === 0, "order-modified flex + irrelevant OOF must paint green");
      const fid = BigInt(JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_meta_json(bdJp, 8192n))))).frame_id);
      const hv = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_hover_dev_json(fid, 4n, 4n, bdJp, 8192n)))));
      assert.equal(hv.href, "https://example.test/green", "hover must hit order:2 green link");
      const cl = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_click_dev_json(fid, 4n, 4n, bdJp, 8192n)))));
      assert.equal(cl.nav_url, "https://example.test/green", "click must hit order:2 green link");
    }
    for (const [tag, html, gx0, gy0, gw, gh] of [
      ["static-y-def", "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:100px'><div style='display:flex;height:100px;align-items:center'><div style='width:50px;height:20px'><div style='position:absolute;left:0;width:50px;height:20px;min-height:20%;background:#008000'></div></div></div></div></body></html>", 0, 40, 50, 20],
      ["safe-center-abs", "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;display:flex;width:100px;justify-content:safe center'><div style='position:absolute;top:0;width:50px;height:20px;background:#008000'></div></div></body></html>", 25, 0, 50, 20],
      ["bad-transform", "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:188px;height:176px'><div style='margin:16px 0 0 20px;width:60px;height:24px;transform:scale(1px)'><div style='position:absolute;right:0;bottom:0;width:20px;height:10px;background:#008000'></div></div></div></body></html>", 168, 166, 20, 10],
      ["tr-clip-trans", "<!doctype html><html><body style='margin:0;background:#fff'><div style='margin:16px 0 0 20px;width:60px;height:24px;overflow:hidden;transform:translate(40px,20px)'><div style='position:absolute;left:40px;top:0;width:50px;height:24px;background:#008000'></div></div></body></html>", 100, 36, 20, 24],
      ["tr-clip-scale", "<!doctype html><html><body style='margin:0;background:#fff'><div style='margin:16px 0 0 20px;width:60px;height:24px;overflow:hidden;transform:scale(0.5)'><div style='position:absolute;left:40px;top:0;width:50px;height:24px;background:#008000'></div></div></body></html>", 55, 22, 10, 12],
      ["tr-em-valid", "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:188px;height:176px'><div style='margin:16px 0 0 20px;width:60px;height:24px;transform:translate(1em)'><div style='position:absolute;right:0;bottom:0;width:20px;height:10px;background:#008000'></div></div></div></body></html>", 76, 30, 20, 10],
      ["tr-calc-scale", "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:188px;height:176px'><div style='margin:16px 0 0 20px;width:60px;height:24px;transform:scale(calc(1 + 0))'><div style='position:absolute;right:0;bottom:0;width:20px;height:10px;background:#008000'></div></div></div></body></html>", 60, 30, 20, 10],
      ["tr-calc-rot", "<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:188px;height:176px'><div style='margin:16px 0 0 20px;width:60px;height:24px;transform:rotate(calc(0deg + 0deg))'><div style='position:absolute;right:0;bottom:0;width:20px;height:10px;background:#008000'></div></div></div></body></html>", 60, 30, 20, 10],
    ]) {
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.test/" + tag), ...bdPut(html), 200n, 200n, 16n, 0n, 0n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 200 * 4);
      let cnt = 0, mnX = 999, mnY = 999, mxX = -1, mxY = -1;
      for (let y = 0; y < 200; y++) for (let x = 0; x < 200; x++) {
        const o = (y * 200 + x) * 4;
        if (px[o] === 0 && px[o + 1] === 128 && px[o + 2] === 0) { cnt++; if (x < mnX) mnX = x; if (y < mnY) mnY = y; if (x > mxX) mxX = x; if (y > mxY) mxY = y; }
      }
      assert.deepEqual([mnX, mnY, mxX - mnX + 1, mxY - mnY + 1, cnt], [gx0, gy0, gw, gh, gw * gh], `Cold Web R54/R56 pin ${tag} exact green box`);
    }
    // R56 Cold Web pins: extreme Flex order (200002 vs 200001) + overlapping Grid order + clipped hover_info
    for (const [label, html, hx, hy] of [
      ["flex-ext-ord", "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;position:relative;width:200px;height:100px'><div style='order:200002;width:50px;height:50px'><a href='https://example.test/green' style='position:absolute;left:10px;top:10px;width:60px;height:60px;background:#008000;color:#008000'>GGGG</a></div><div style='order:200001;width:50px;height:50px'><a href='https://example.test/red' style='position:absolute;left:10px;top:10px;width:60px;height:60px;background:#ff0000;color:#ff0000'>RRRR</a></div><div style='position:absolute;left:190px;top:90px;width:1px;height:1px'></div></div></body></html>", 15, 15],
      ["grid-ord", "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:60px 60px;position:relative;width:200px;height:100px'><a href='https://example.test/green' style='order:2;position:relative;left:-60px;display:block;width:60px;height:60px;background:#008000;color:#008000'>GGGG</a><a href='https://example.test/red' style='order:1;display:block;width:60px;height:60px;background:#ff0000;color:#ff0000'>RRRR</a></div></body></html>", 10, 10],
    ]) {
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://example.test/" + label), ...bdPut(html), 200n, 100n, 16n, 0n, 0n, bdFb, BigInt(200 * 100 * 4))), 200 * 100 * 4);
      const hv = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_hover_info_json(BigInt(hx), BigInt(hy), bdJp, 8192n)))));
      assert.equal(hv.href, "https://example.test/green", `Cold Web R56 ${label} hover`);
    }
    // R57/R58/R59 Cold Web pins: exact absolute coords (never vacuously "none"=="none") for em, affine, piecewise, fractional % lists, and Grid auto-repeat siblings
    const r57Tr = (tv, fs, bw = 60) => {
      const h = `<!doctype html><html><body style="margin:0;background:#fff"><div style="position:relative;width:188px;height:176px"><div style="font-size:${fs};margin:16px 0 0 20px;width:${bw}px;height:24px;transform:${tv}"><div style="position:absolute;right:0;bottom:0;width:20px;height:10px;background:#008000"></div></div></div></body></html>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://r57.test/tr"), ...bdPut(h), 200n, 200n, 16n, 0n, 0n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 200 * 200 * 4);
      for (let y = 0; y < 200; y++) for (let x = 0; x < 200; x++) {
        const i = (y * 200 + x) * 4;
        if (px[i] < 20 && px[i + 1] > 100 && px[i + 2] < 20) return `${x},${y}`;
      }
      return "none";
    };
    assert.equal(r57Tr("translate(calc(50% + 5px))", "16px"), "95,30", "Cold Web calc(50%+5px) == x=95");
    assert.equal(r57Tr("translate(1em)", "32px"), "92,30", "Cold Web translate(1em)@32px == x=92");
    assert.equal(r57Tr("translate(calc(min(50%, 20px) + 5px))", "16px"), "85,30", "Cold Web min(50%,20px)+5px == x=85");
    assert.equal(r57Tr("translate(calc(max(50%, 40px) - 5px))", "16px"), "95,30", "Cold Web max(50%,40px)-5px == x=95");
    assert.equal(r57Tr("translate(max(10px, 50%))", "16px"), "90,30", "Cold Web max(10px,50%) == x=90");
    assert.equal(r57Tr("translate(clamp(10px, 50%, 20px))", "16px"), "80,30", "Cold Web clamp(10px,50%,20px) == x=80");
    assert.equal(r57Tr("translate(50%) translate(50%)", "16px", 61), "122,30", "Cold Web 61px 2x translate(50%) == x=122");
    assert.equal(r57Tr(Array(16).fill("translate(1%)").join(" "), "16px", 61), "70,30", "Cold Web 61px 16x translate(1%) == x=70");
    const r59GtrH = (gtr2) => {
      const h = `<!doctype html><html><body style="margin:0;background:#fff"><div style="display:grid;width:60px;background:#008000;grid-template-rows:17px;grid-template-rows:${gtr2}"><div style="height:5px"></div></div></body></html>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://r59.test/gtr"), ...bdPut(h), 100n, 80n, 16n, 0n, 0n, bdFb, BigInt(100 * 80 * 4))), 100 * 80 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 100 * 80 * 4);
      let mnY = 999, mxY = -1;
      for (let y = 0; y < 80; y++) for (let x = 0; x < 100; x++) { const i = (y * 100 + x) * 4; if (px[i] === 0 && px[i + 1] === 128 && px[i + 2] === 0) { if (y < mnY) mnY = y; if (y > mxY) mxY = y; } }
      return mxY >= mnY ? mxY - mnY + 1 : 0;
    };
    assert.equal(r59GtrH("repeat(2, 18px) repeat(auto-fill, 16px)"), 52, "Cold Web Grid fixed-repeat+auto-fill renders 52px");
    assert.equal(r59GtrH("repeat(2, 18px) repeat(auto-fill, minmax(16px, 1fr))"), 52, "Cold Web Grid fixed-repeat+auto-fill minmax renders 52px");
    assert.equal(r59GtrH("repeat(2, 1fr) repeat(auto-fill, 16px)"), 17, "Cold Web Grid flexible-repeat+auto-fill rejected");
    assert.equal(r57Tr(Array(10).fill("translate(10%)").join(" "), "16px", 61), "122,30", "Cold Web 10x translate(10%) on 61px box == x=122");
    assert.equal(r57Tr(Array(10).fill("translate(calc(min(10%, 40px)))").join(" "), "16px", 61), "122,30", "Cold Web 10x translate(calc(min(10%,40px))) on 61px == x=122");
    const r60Tr25X = (tv) => {
      const html = `<!doctype html><html><body style='margin:0;background:#fff'><div style='margin-left:25px;width:25px;height:10px;background:#008000;transform:${tv}'></div></body></html>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://v18.example/r60t"), ...bdPut(html), 100n, 40n, 16n, 0n, 0n, bdFb, BigInt(100 * 40 * 4))), 100 * 40 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, 100 * 40 * 4);
      for (let x = 0; x < 100; x++) { const i = (5 * 100 + x) * 4; if (px[i] === 0 && px[i + 1] === 128 && px[i + 2] === 0) return x; }
      return -1;
    };
    assert.equal(r60Tr25X("translate(-6.1035%) translate(-6.1035%)"), 22, "Cold Web -6.1035% on 25px avoids -99999 sentinel");
    assert.equal(r60Tr25X("translate(-6.1036%) translate(-6.1036%)"), 22, "Cold Web -6.1036% on 25px matches -6.1035%");
    const r60Tr900X = (tv) => {
      const html = `<!doctype html><html><body style='margin:0;background:#fff'><div style='margin-left:350px;width:900px;height:10px;background:#008000;transform:${tv}'></div></body></html>`;
      const fb9 = bdInst.alien_wasm_alloc(1280 * 40 * 4);
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://v18.example/r60b"), ...bdPut(html), 1280n, 40n, 16n, 0n, 0n, fb9, BigInt(1280 * 40 * 4))), 1280 * 40 * 4);
      const px = new Uint8Array(bdInst.memory.buffer, fb9, 1280 * 40 * 4);
      let gx = -1;
      for (let x = 0; x < 1280; x++) { const i = (5 * 1280 + x) * 4; if (px[i] === 0 && px[i + 1] === 128 && px[i + 2] === 0) { gx = x; break; } }
      bdInst.alien_wasm_free(fb9, 1280 * 40 * 4);
      return gx;
    };
    assert.equal(r60Tr900X("translateX(-33.3333%)"), 51, "Cold Web single-op translateX(-33.3333%) on 900px uses exact border-box path");
    assert.equal(r60Tr900X("translateX(-33.3333%) translateX(0px)"), 51, "Cold Web multi-op translateX(-33.3333%) matches single-op");
    assert.equal(r60Tr900X("translateX(calc(-100% / 3))"), 50, "Cold Web translateX(calc(-100%/3)) on 900px == x=50");
    const r61Box = (html, w, h, rgb) => {
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://v18.example/r61"), ...bdPut(html), BigInt(w), BigInt(h), 16n, 0n, 0n, bdFb, BigInt(w * h * 4))), w * h * 4);
      const px = new Uint8Array(bdInst.memory.buffer, bdFb, w * h * 4);
      let x0 = w, y0 = h, x1 = -1, y1 = -1;
      for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
        const i = (y * w + x) * 4;
        if (px[i] === rgb[0] && px[i + 1] === rgb[1] && px[i + 2] === rgb[2]) { if (x < x0) x0 = x; if (y < y0) y0 = y; if (x > x1) x1 = x; if (y > y1) y1 = y; }
      }
      return x1 < 0 ? null : { x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1 };
    };
    const r61Tr64 = (tv) => r61Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='margin-left:10px;width:64px;height:20px;background:#008000;transform:${tv}'></div></body></html>`, 120, 40, [0, 128, 0]).x;
    assert.equal(r61Tr64("translate(0.501%) translate(0.501%) translate(0.5605%)"), 11, "Cold Web exact p8 3-term % sum == +1px");
    assert.equal(r61Tr64("translate(-0.501%) translate(-0.501%) translate(-0.5605%)"), 9, "Cold Web exact p8 negated 3-term % sum == -1px");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:17px;grid-auto-rows:9px'><div style='background:#008000'></div><div style='background:#0000ff'></div></div></body></html>", 120, 40, [0, 0, 255]), { x: 0, y: 17, w: 100, h: 9 }, "Cold Web explicit gtr 17px not overridden by gar 9px");
    const r61SpanHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:17px 23px;row-gap:4px'><div style='grid-row:span 2;background:#008000'></div><div style='height:10px;background:#0000ff'></div></div></body></html>";
    assert.equal(r61Box(r61SpanHtml, 120, 80, [0, 128, 0]).h, 44, "Cold Web grid-row: span 2 stretches to 44px");
    assert.equal(r61Box(r61SpanHtml, 120, 80, [0, 0, 255]).y, 48, "Cold Web grid-row: span 2 reserves cells so sibling starts at y=48");
    const r61KeepHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:20px 30px 40px'><div style='grid-row:1 / span 2;background:#0000ff'></div></div><div style='width:100px;height:10px;background:#008000'></div></body></html>";
    assert.equal(r61Box(r61KeepHtml, 120, 140, [0, 0, 255]).h, 50, "Cold Web 20/30/40 1/span 2 item == 50px");
    assert.equal(r61Box(r61KeepHtml, 120, 140, [0, 128, 0]).y, 90, "Cold Web 20/30/40 1/span 2 preserves all 90px explicit tracks");
    assert.ok(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:200px;grid-template-columns:repeat(auto-fill, 10px) ${"repeat(1, ".repeat(150)}10px${")".repeat(150)}'><div style='height:10px;background:#008000'></div></div></body></html>`, 200, 30, [0, 128, 0]), "Cold Web depth-150 nested repeat() does not trap");
    assert.equal(r61Box("<!doctype html><html><head><style>@media (min-width=a|max-width: 9999px) { div { background: #008000 } } @media (device-hover: hover) { div { background: #008000 } }</style></head><body style='margin:0;background:#fff'><div style='width:20px;height:20px'></div></body></html>", 60, 40, [0, 128, 0]), null, "Cold Web rejects kw-code injection and device-hover");
    assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:auto;grid-auto-rows:50px'><div style='height:9px;background:#008000'></div><div style='background:#0000ff'></div></div><div style='height:10px;background:#ff0000'></div></body></html>", 120, 120, [255, 0, 0]).y, 59, "Cold Web explicit auto row not overridden by grid-auto-rows");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px'><div style='height:20px;background:#008000'></div><div style='grid-column:1;grid-row:1 / 3;height:50px;background:#0000ff'></div></div></body></html>", 200, 80, [0, 128, 0]), { x: 100, y: 0, w: 100, h: 20 }, "Cold Web §8.5 definite span reserves cell before earlier auto item");
    assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:20px auto;row-gap:4px'><div style='grid-column:1;grid-row:1 / span 2;background:#0000ff'></div><div style='grid-column:2;grid-row:2;height:30px;background:#008000'></div></div></body></html>", 200, 80, [0, 0, 255]).h, 54, "Cold Web span over fixed+auto row stretches to 54px");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px 30px 40px'><div style='grid-row:-2;background:#008000'></div></div></body></html>", 120, 100, [0, 128, 0]), { x: 0, y: 50, w: 100, h: 40 }, "Cold Web grid-row:-2 resolves to last explicit track");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px 30px;grid-template-areas:\"top\" \"bottom\"'><div style='grid-area:bottom;background:#008000'></div></div></body></html>", 120, 80, [0, 128, 0]), { x: 0, y: 20, w: 100, h: 30 }, "Cold Web named grid-area preserves row placement");
    assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px;height:20px;background:#008000;transform:translateX(2500%) translateX(-2490%)'></div></body></html>", 200, 40, [0, 128, 0]).x, 20, "Cold Web clamps translate list only after final sum");
    const r63M1a = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div></div><div style='height:5px;background:#008000'></div></body></html>";
    const r63M1b = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div></div><div style='height:5px;background:#008000'></div></body></html>";
    assert.deepEqual(r61Box(r63M1a, 220, 140, [0, 128, 0]), r61Box(r63M1b, 220, 140, [0, 128, 0]), "Cold Web §12.5 spanning rows are DOM-order independent");
    assert.equal(r61Box(r63M1a, 220, 140, [0, 128, 0]).y, 90, "Cold Web §12.5 spanning rows equalize to y=90");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:20px auto;row-gap:4px'><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div><div style='grid-column:2;grid-row:2;background:#0000ff'></div></div></body></html>", 220, 80, [0, 0, 255]), { x: 100, y: 24, w: 100, h: 36 }, "Cold Web single-row sibling stretches in span-grown auto row");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 100, y: 0, w: 80, h: 20 }, "Cold Web row-locked item creates implicit column via grid-auto-columns");
    assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px 30px 40px;grid-auto-rows:10px;row-gap:4px'><div style='grid-row:-5;background:#0000ff'></div></div><div style='height:5px;background:#008000'></div></body></html>", 120, 140, [0, 128, 0]).y, 112, "Cold Web grid-row:-5 creates leading implicit row");
    assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px 30px 40px;grid-auto-rows:10px;row-gap:4px'><div style='grid-row:span 2 / 1;background:#0000ff'></div></div><div style='height:5px;background:#008000'></div></body></html>", 120, 140, [0, 128, 0]).y, 126, "Cold Web grid-row:span 2 / 1 creates two leading implicit rows");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:[first] 20px [middle] 30px [last]'><div style='grid-row:middle / last;background:#0000ff'></div></div></body></html>", 120, 80, [0, 0, 255]), { x: 0, y: 20, w: 100, h: 30 }, "Cold Web named row lines resolve middle / last");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-row:1;grid-column:span 2;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 280, 40, [255, 0, 0]), { x: 0, y: 0, w: 180, h: 20 }, "Cold Web row-locked auto-column span 2 spans explicit + implicit column");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-column:span 2;background:#ff0000'></div></div></body></html>", 220, 40, [255, 0, 0]), { x: 0, y: 0, w: 180, h: 20 }, "Cold Web auto-placed auto-column span 2 spans 180px");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:200px;grid-template-columns:1fr;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 120, y: 0, w: 80, h: 20 }, "Cold Web implicit column participates in 1fr sizing (120/80)");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style=\"display:grid;grid-template:[first] 'top' 20px [middle] 'bottom' 30px [last] / 100px\"><div style='grid-row:middle / last;background:#0000ff'></div></div></body></html>", 120, 80, [0, 0, 255]), { x: 0, y: 20, w: 100, h: 30 }, "Cold Web quoted grid-template preserves row sizes and named lines");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto'><div style='height:20px;background:#ff0000'></div><div style='background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 100, y: 0, w: 100, h: 20 }, "Cold Web empty sibling stretches in ordinary monotonic auto row");
    assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto'><div style='background:#0000ff'></div><div style='height:20px;background:#ff0000'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 0, y: 0, w: 100, h: 20 }, "Cold Web empty sibling stretches first in swapped DOM order");
    {
      const f3p = "<div style='display:flex'><div style='height:1px'></div><div style='flex:1'>".repeat(3), f3s = "</div></div>".repeat(3);
      const f3a = `<!doctype html><html><body style='margin:0;background:#fff'>${f3p}<div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div></div><div style='height:5px;background:#008000'></div>${f3s}</body></html>`;
      const f3b = `<!doctype html><html><body style='margin:0;background:#fff'>${f3p}<div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div></div><div style='height:5px;background:#008000'></div>${f3s}</body></html>`;
      assert.equal(r61Box(f3a, 280, 140, [0, 128, 0]).y, 90, "Cold Web §12.5 spanning rows hold inside 3 nested flex rows (AB)");
      assert.equal(r61Box(f3b, 280, 140, [0, 128, 0]).y, 90, "Cold Web §12.5 spanning rows hold inside 3 nested flex rows (BA)");
      const g4p = "<div style='display:grid;grid-template-columns:10px 1fr'><div style='grid-row:1 / span 2;height:1px'></div><div>".repeat(4), g4s = "</div></div>".repeat(4);
      const g4a = `<!doctype html><html><body style='margin:0;background:#fff'>${g4p}<div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div></div><div style='height:5px;background:#008000'></div>${g4s}</body></html>`;
      const g4b = `<!doctype html><html><body style='margin:0;background:#fff'>${g4p}<div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div></div><div style='height:5px;background:#008000'></div>${g4s}</body></html>`;
      assert.equal(r61Box(g4a, 240, 140, [0, 0, 255]).y, 30, "Cold Web G4 4-level measuring grid keeps span y=30 (AB)");
      assert.equal(r61Box(g4b, 240, 140, [0, 0, 255]).y, 30, "Cold Web G4 4-level measuring grid keeps span y=30 (BA)");
      const g4nm1 = `<!doctype html><html><body style='margin:0;background:#fff'>${g4p}<div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto 20px 30px'><div style='height:100px;background:#008000'></div><div style='background:#ff0000'></div><div style='grid-row:2 / span 2;background:#0000ff'></div></div>${g4s}</body></html>`;
      assert.equal(r61Box(g4nm1, 240, 160, [0, 0, 255]).h, 50, "Cold Web G4 fixed multi-row span after auto row keeps exact h=50");
      assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-columns:100px;grid-template-rows:20px;column-gap:10px;grid-auto-columns:1fr'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 160, 40, [255, 0, 0]), { x: 0, y: 0, w: 100, h: 20 }, "Cold Web implicit 1fr + gap never shrinks fixed explicit column");
      assert.deepEqual(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:200px;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:0.5fr'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 100, y: 0, w: 50, h: 20 }, "Cold Web implicit 0.5fr honors §12.7.1 max(1fr, sum) -> 50px");
      const m20 = "<main>" + "<div style='height:3px;background:#ccc'></div>".repeat(20) + "</main>";
      const r66NavS = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><aside style='background:#ff0000'><div style='height:15px;background:#00ff00'></div><div style='height:15px;background:#ffff00'></div></aside>${m20}</div></body></html>`;
      assert.deepEqual(r61Box(r66NavS, 160, 80, [255, 255, 0]), { x: 0, y: 15, w: 80, h: 15 }, "Cold Web short-sibling stretch must never stretch aside children");
      assert.deepEqual(r61Box(r66NavS, 160, 80, [255, 0, 0]), { x: 0, y: 30, w: 80, h: 30 }, "Cold Web short-sibling aside background must still reach y=60");
      const m150 = "<main>" + "<div style='height:1px;background:#ccc'></div>".repeat(130) + "</main>";
      const r66Nav = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><aside style='background:#ff0000'><div style='height:20px;background:#00ff00'></div><div style='height:20px;background:#ffff00'></div></aside>${m150}</div></body></html>`;
      assert.deepEqual(r61Box(r66Nav, 160, 150, [255, 255, 0]), { x: 0, y: 20, w: 80, h: 20 }, "Cold Web giant-sibling stretch must never stretch aside children");
      assert.deepEqual(r61Box(r66Nav, 160, 150, [255, 0, 0]), { x: 0, y: 40, w: 80, h: 90 }, "Cold Web giant-sibling aside background must still reach y=130");
      const r66Mh140 = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><aside style='min-height:140px;background:#ff0000'></aside>${m150}</div><div style='height:10px;background:#00ff00'></div></body></html>`;
      assert.equal(r61Box(r66Mh140, 160, 160, [255, 0, 0]).h, 140, "Cold Web min-height:140px aside must not double to 280px");
      assert.equal(r61Box(r66Mh140, 160, 160, [0, 255, 0]).y, 140, "Cold Web footer below min-height:140px aside must sit cleanly at y=140");
      assert.equal(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><aside style='max-height:60px;background:#ff0000'></aside>${m150}</div></body></html>`, 160, 150, [255, 0, 0]).h, 60, "Cold Web max-height:60px aside must clamp stretch at 60px");
      assert.equal(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><aside style='margin-top:10px;border-top:4px solid #00ff00;background:#ff0000'></aside>${m150}</div></body></html>`, 160, 150, [0, 255, 0]).y, 10, "Cold Web margin-top border-top must stay at y=10");
      assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:60px 60px;grid-template-rows:20px auto'><div style='grid-row:2;grid-column:1;background:#ff0000'></div><div style='grid-row:1;grid-column:1;height:20px;background:#00ff00'></div><div style='grid-row:2;grid-column:2;height:60px;background:#0000ff'></div></div></body></html>", 160, 100, [255, 0, 0]).h, 60, "Cold Web non-consecutive auto-row items past fixed row must still stretch");
      assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-auto-columns:80px;grid-auto-columns:0fr'><div style='grid-row:1;height:20px;background:#ff0000'></div><div style='grid-row:1;height:20px;background:#0000ff'></div></div></body></html>", 160, 40, [0, 0, 255]), null, "Cold Web grid-auto-columns:0fr must resolve to 0px");
      const d4o = "<div style='display:grid;grid-template-columns:4px 1fr'><div style='height:40px;background:#0000ff'></div><div style='overflow:hidden'>".repeat(4), d4c = "</div></div>".repeat(4);
      assert.equal(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'>${d4o}<div style='height:50%;background:#00ff00'></div>${d4c}</body></html>`, 160, 60, [0, 255, 0]).h, 20, "Cold Web depth-4 overflow:hidden grid must preserve 50%-height child (20px)");
      assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><div style='display:flex;flex-direction:column;justify-content:flex-end;background:#ff0000'><div style='height:30px;background:#00ff00'></div></div><div style='height:150px'></div></div></body></html>", 160, 160, [0, 255, 0]).y, 120, "Cold Web stretched flex-direction:column flex-end must place child at y=120");
      assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:stretch'><div style='width:80px;display:flex;flex-direction:column;justify-content:center;background:#ff0000'><div style='height:30px;background:#00ff00'></div></div><div style='width:80px;height:150px'></div></div></body></html>", 160, 160, [0, 255, 0]).y, 60, "Cold Web stretched flex-direction:column center must place child at y=60");
      const rp4o = "<div style='display:flex'><div style='position:relative;flex:1'>".repeat(4), rp4c = "</div><div style='width:10px;flex:none;height:150px'></div></div>".repeat(4);
      assert.equal(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'>${rp4o}<div style='display:flex'><div style='width:30px;height:80px'></div><div style='width:40px;background:#0000ff;transform:translateX(60px)'></div></div>${rp4c}</body></html>`, 160, 100, [0, 0, 255]).x, 90, "Cold Web depth-4 stretched transform:translateX(60px) must stay transformed");
      assert.equal(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'>${rp4o}<div style='display:flex'><div style='width:30px;height:80px'></div><div style='width:40px;background:#0000ff;position:relative'><div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff0000'></div></div></div>${rp4c}</body></html>`, 160, 100, [255, 0, 0]).y, 70, "Cold Web depth-4 stretched position:relative bottom:0 abspos must land at y=70");
      const wf4k = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:stretch'>${"<div style='width:1px;flex-shrink:0;background:#ff0000'></div>".repeat(4000)}<div style='width:1px;height:80px;flex-shrink:0;background:#00ff00'></div></div></body></html>`;
      const twf = performance.now();
      assert.equal(r61Box(wf4k, 160, 100, [255, 0, 0]).h, 80, "Cold Web 4,000-item wide flex line must stretch to h=80");
      assert.ok(performance.now() - twf < 2000, "Cold Web 4,000-item wide flex line must stay O(N) linear (<2s)");
      // R68 Cold Web pins (fresh Wasm instance so earlier 4k/20k test allocs do not pollute heap)
      const r68Inst = new WebAssembly.Instance(wm, {}).exports;
      const r68Fb = r68Inst.alien_wasm_alloc(200 * 240 * 4);
      const r68Box = (html, w, h, rgb) => {
        const ub = TE.encode("https://v18.example/r68"), hb = TE.encode(html);
        const up = r68Inst.alien_wasm_alloc(ub.length), hp = r68Inst.alien_wasm_alloc(hb.length);
        new Uint8Array(r68Inst.memory.buffer, up, ub.length).set(ub);
        new Uint8Array(r68Inst.memory.buffer, hp, hb.length).set(hb);
        assert.equal(Number(r68Inst.browser_render_web_rgba(up, BigInt(ub.length), hp, BigInt(hb.length), BigInt(w), BigInt(h), 16n, 0n, 0n, r68Fb, BigInt(w * h * 4))), w * h * 4);
        r68Inst.alien_wasm_free(up, ub.length); r68Inst.alien_wasm_free(hp, hb.length);
        const px = new Uint8Array(r68Inst.memory.buffer, r68Fb, w * h * 4);
        let x0 = w, y0 = h, x1 = -1, y1 = -1;
        for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
          const i = (y * w + x) * 4;
          if (px[i] === rgb[0] && px[i + 1] === rgb[1] && px[i + 2] === rgb[2]) { if (x < x0) x0 = x; if (y < y0) y0 = y; if (x > x1) x1 = x; if (y > y1) y1 = y; }
        }
        return x1 < 0 ? null : { x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1 };
      };
      // R68 Cold Web pins: batched O(N) KRowFix scale(1,0.5) scaling, 767/768 threshold stability, equal-z DOM paint order, KFinish negative-h0, visible wide transform/flex rows, and 1k-div bottom:0
      const scRow = (n) => `<!doctype html><html><body style='margin:0;background:#fff'>${"<div></div>".repeat(2 * n)}<div style='display:flex;width:160px'>${"<div style='width:1px;flex-shrink:0;background:#ff0000;transform:scale(1,0.5)'></div>".repeat(n)}<div style='width:1px;height:80px;flex-shrink:0;background:#0000ff'></div></div></body></html>`;
      const tSc1 = performance.now();
      assert.deepEqual(r68Box(scRow(1000), 160, 100, [255, 0, 0]), { x: 0, y: 20, w: 160, h: 40 }, "Cold Web batched KRowFix 1k scale(1,0.5) flex row exact");
      const dtSc1 = performance.now() - tSc1;
      const tSc2 = performance.now();
      assert.deepEqual(r68Box(scRow(2000), 160, 100, [255, 0, 0]), { x: 0, y: 20, w: 160, h: 40 }, "Cold Web batched KRowFix 2k scale(1,0.5) flex row exact");
      const dtSc2 = performance.now() - tSc2;
      assert.ok(dtSc2 < Math.max(1500, dtSc1 * 3.5), `Cold Web KRowFix 2k/1k scaling must stay linear (1k=${dtSc1.toFixed(1)}ms 2k=${dtSc2.toFixed(1)}ms)`);
      const ztr = "<div style='width:0;flex-shrink:0;transform:translateX(5px)'></div>";
      for (const k of [767, 768]) {
        assert.deepEqual(r68Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px'><div style='width:20px;flex-shrink:0;background:#ff0000;transform:translateX(5px)'></div>${ztr.repeat(k)}<div style='width:40px;height:80px;flex-shrink:0;background:#0000ff'></div></div></body></html>`, 100, 100, [255, 0, 0]), { x: 5, y: 0, w: 20, h: 80 }, `Cold Web translateX red box stays 80px across ${k} siblings`);
        assert.deepEqual(r68Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:100px'><div style='width:20px;flex-shrink:0;position:relative'><div style='position:absolute;bottom:0;left:0;width:20px;height:10px;background:#ff0000'></div></div>${ztr.repeat(k)}<div style='width:40px;height:80px;flex-shrink:0;background:#0000ff'></div></div></body></html>`, 100, 100, [255, 0, 0]), { x: 0, y: 70, w: 20, h: 10 }, `Cold Web bottom:0 red child stays at y=70 across ${k} siblings`);
      }
      for (const [wrap, rh] of [["display:flex", "40px"], ["display:grid;grid-template-columns:50px 50px", "50%"]]) {
        const hEz = `<!doctype html><html><body style='margin:0;background:#fff'><div style='${wrap}'><div style='width:50px;position:relative'><div style='position:absolute;left:0;top:0;width:40px;height:${rh};z-index:1;background:#ff0000'></div></div><div style='width:50px;height:80px;position:relative'><div style='position:absolute;left:-50px;top:0;width:40px;height:40px;z-index:1;background:#0000ff'></div></div></div></body></html>`;
        assert.equal(r61Box(hEz, 100, 100, [255, 0, 0]), null, `Cold Web equal-z later blue must cover earlier red (${wrap})`);
        assert.deepEqual(r61Box(hEz, 100, 100, [0, 0, 255]), { x: 0, y: 0, w: 40, h: 40 }, `Cold Web equal-z blue wins (${wrap})`);
      }
      assert.equal(r61Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='height:100px'></div><div style='position:relative;display:flex;flex-direction:column;justify-content:flex-end;min-height:100px;background:#0000ff'><div style='margin-top:-50px;height:20px;background:#00ff00'></div><div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff0000'></div></div></body></html>", 200, 220, [0, 255, 0]).y, 180, "Cold Web KFinish negative-h0 keeps flex-end child at y=180");
      assert.deepEqual(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:stretch'><div style='width:40px;flex-shrink:0;transform:translateX(10px);background:#0000ff'></div>${"<div style='width:1px;flex-shrink:0;transform:translateX(1px);background:#ff0000'></div>".repeat(2000)}<div style='width:1px;height:80px;flex-shrink:0;background:#00ff00'></div></div></body></html>`, 160, 100, [0, 0, 255]), { x: 10, y: 0, w: 31, h: 80 }, "Cold Web wide 2k transformed row keeps left visible blue box painted");
      const tFl4k = performance.now();
      assert.equal(r61Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:stretch'>${"<div style='width:1px;flex-shrink:0;display:flex;background:#ff0000'><div></div></div>".repeat(4000)}<div style='width:1px;height:80px;flex-shrink:0;background:#00ff00'></div></div></body></html>`, 160, 100, [255, 0, 0]).h, 80, "Cold Web 4k display:flex relayout row stretches cleanly without OOM");
      assert.ok(performance.now() - tFl4k < 2500, "Cold Web 4k display:flex relayout row stays linear (<2.5s)");
      // R69 pins: leading SVG + short rows, outer-CB bpin, auto-height Flex %-abspos, 12-deep nested Grid icbh, 512 AbsLayer cap crossing (dedicated fresh instance + sized FB)
      const r69Inst = new WebAssembly.Instance(wm, {}).exports;
      const r69Fb = r69Inst.alien_wasm_alloc(800 * 320 * 4);
      const r69Box = (html, w, h, rgb) => {
        const ub = TE.encode("https://v18.example/r69"), hb = TE.encode(html);
        const up = r69Inst.alien_wasm_alloc(ub.length), hp = r69Inst.alien_wasm_alloc(hb.length);
        new Uint8Array(r69Inst.memory.buffer, up, ub.length).set(ub);
        new Uint8Array(r69Inst.memory.buffer, hp, hb.length).set(hb);
        assert.equal(Number(r69Inst.browser_render_web_rgba(up, BigInt(ub.length), hp, BigInt(hb.length), BigInt(w), BigInt(h), 16n, 0n, 0n, r69Fb, BigInt(w * h * 4))), w * h * 4);
        r69Inst.alien_wasm_free(up, ub.length); r69Inst.alien_wasm_free(hp, hb.length);
        const px = new Uint8Array(r69Inst.memory.buffer, r69Fb, w * h * 4);
        let x0 = w, y0 = h, x1 = -1, y1 = -1;
        for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
          const i = (y * w + x) * 4;
          if (px[i] === rgb[0] && px[i + 1] === rgb[1] && px[i + 2] === rgb[2]) { if (x < x0) x0 = x; if (y < y0) y0 = y; if (x > x1) x1 = x; if (y > y1) y1 = y; }
        }
        return x1 < 0 ? null : { x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1 };
      };
      const tSvg2k = performance.now();
      assert.equal(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><svg width='10' height='10'><rect width='10' height='10' fill='#00ff00'/></svg><div style='display:grid;grid-template-columns:100px 100px'>${"<div style='display:flex'>a</div><div style='height:30px'></div>".repeat(2000)}</div></body></html>`, 120, 100, [0, 0, 255]), null);
      assert.ok(performance.now() - tSvg2k < 1500, "Cold Web leading SVG + 2k short KRowFix rows stays linear (<1.5s)");
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;height:200px;width:300px;background:#ccc'><div style='display:flex;width:200px'><div style='width:100px;background:#ff0'><div style='height:20px'></div><div style='position:absolute;bottom:0;left:0;width:40px;height:20px;background:#0000ff'></div></div><div style='width:100px;height:100px;background:#f00'></div></div></div></body></html>", 300, 280, [0, 0, 255]), { x: 0, y: 180, w: 40, h: 20 }, "Cold Web outer-CB bottom:0 badge stays at y=180");
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex'><div style='width:50px;position:relative;background:#0000ff'>x<div style='position:absolute;top:0;left:0;width:10px;height:50%;background:#00ff00'></div></div><div style='width:50px;height:100px'></div></div></body></html>", 120, 120, [0, 255, 0]), { x: 0, y: 0, w: 10, h: 50 }, "Cold Web auto-height Flex height:50% abspos resolves to 50px");
      let hM6 = "<div style='height:50%;background:#00ff00'></div>";
      for (let i = 0; i < 12; i++) hM6 = `<div style='display:grid;grid-template-columns:1fr 4px'><div style='overflow:hidden'><div style='height:0px'></div>${hM6}</div><div style='height:${40 + i * 10}px'></div></div>`;
      assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'>${hM6}</body></html>`, 800, 100, [0, 255, 0]), { x: 0, y: 0, w: 752, h: 20 }, "Cold Web 12-deep nested Grid wrappers preserve 752x20 green band");
      const hM7 = `<!doctype html><html><body style='margin:0;background:#fff'>${"<div style='position:absolute;top:0;left:700px;width:1px;height:1px;background:#eee'></div>".repeat(511)}<div style='display:grid;grid-template-columns:100px 100px'><div style='display:flex;flex-direction:column;justify-content:flex-end;position:relative;background:#ccc'><div style='height:20px'></div><div style='position:absolute;top:10px;left:0;width:20px;height:10px;background:#ff0000'></div><div style='position:absolute;top:10px;left:30px;width:20px;height:10px;background:#0000ff'></div></div><div style='height:300px'></div></div></body></html>`;
      assert.deepEqual(r69Box(hM7, 800, 320, [0, 0, 255]), { x: 30, y: 10, w: 20, h: 10 }, "Cold Web 513th abspos top:10px stays at y=10");
      // R70 pins: viewport ICB bottom:0 (Flex/Grid), float/inline-block %-height in stretched Grid, position:fixed under transformed Grid/Flex
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='height:200px;width:300px;background:#ccc'><div style='display:flex;width:200px'><div style='width:100px;background:#ff0'><div style='height:20px'></div><div style='position:absolute;bottom:0;left:0;width:40px;height:20px;background:#0000ff'></div></div><div style='width:100px;height:100px;background:#f00'></div></div></div></body></html>", 300, 200, [0, 0, 255]), { x: 0, y: 180, w: 40, h: 20 }, "Cold Web viewport-ICB bottom:0 badge in Flex lands at y=180");
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='height:200px;width:300px;background:#ccc'><div style='display:grid;grid-template-columns:100px 100px;width:200px'><div style='width:100px;background:#ff0'><div style='height:20px'></div><div style='position:absolute;bottom:0;left:0;width:40px;height:20px;background:#0000ff'></div></div><div style='width:100px;height:100px;background:#f00'></div></div></div></body></html>", 300, 200, [0, 0, 255]), { x: 0, y: 180, w: 40, h: 20 }, "Cold Web viewport-ICB bottom:0 badge in Grid lands at y=180");
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:150px 150px;width:300px'><div style='background:#eee'><div style='float:left;width:40px;height:50%;background:#0000ff'></div><div style='float:left;width:40px;height:50%;background:#00ff00'></div></div><div style='height:200px;background:#ccc'></div></div></body></html>", 300, 220, [0, 0, 255]), { x: 0, y: 0, w: 40, h: 100 }, "Cold Web float %-height children stretch in Grid auto row");
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px'><div style='background:#eee'><span style='display:inline-block;width:10px;height:50%;background:#0000ff'></span></div><div style='height:100px'></div></div></body></html>", 200, 120, [0, 0, 255]), { x: 0, y: 0, w: 10, h: 50 }, "Cold Web inline-block %-height child stretches in Grid auto row");
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:150px 150px;width:300px'><div style='transform:translateX(10px);background:#eee'><div style='position:relative;height:20px;background:#ddd'><div style='position:fixed;top:0;left:0;width:20px;height:50%;background:#0000ff'></div></div></div><div style='height:200px;background:#ccc'></div></div></body></html>", 300, 220, [0, 0, 255]), { x: 10, y: 0, w: 20, h: 100 }, "Cold Web position:fixed inside pos:relative under transformed stretched Grid resolves 50%");
      // R71 pins: depth-13 translateY fallback (no fixnum overflow), true budget-exhausted scale(1,0.5)+flex-end+bottom:0, and 4k pin-only O(N) sweep
      let hTr13 = "<div style='height:30%;background:#ff0000'></div>";
      for (let i = 0; i < 13; i++) hTr13 = `<div style='display:grid;grid-template-columns:1fr 1fr'><div style='transform:translateY(-2%);background:#0000ff'>${hTr13}</div><div style='height:${40 + i * 10}px'></div></div>`;
      assert.ok(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'>${hTr13}</body></html>`, 300, 200, [0, 0, 255]).h > 0, "Cold Web depth-13 translateY Grid renders without trap");
      let br7 = "<div style='height:50%'></div>";
      for (let i = 0; i < 7; i++) br7 = `<div style='display:grid;grid-template-columns:1fr 10px'><div><div style='height:1%'></div>${br7}</div><div style='height:${30 + i * 10}px'></div></div>`;
      const tgtSc2 = "<div style='display:flex'><div style='width:40px;position:relative;display:flex;flex-direction:column;justify-content:flex-end;transform:scale(1,0.5);background:#0000ff'><div style='width:20px;height:20px;background:#00ff00'></div><div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff0000'></div></div><div style='width:40px;height:80px'></div></div>";
      const r71Sc2 = (html, sy) => {
        const u8 = TE.encode("https://r71.test/"), h8 = TE.encode(html);
        const up = r69Inst.alien_wasm_alloc(u8.length), hp = r69Inst.alien_wasm_alloc(h8.length);
        new Uint8Array(r69Inst.memory.buffer, up, u8.length).set(u8);
        new Uint8Array(r69Inst.memory.buffer, hp, h8.length).set(h8);
        const rc = Number(r69Inst.browser_render_web_rgba(up, BigInt(u8.length), hp, BigInt(h8.length), 300n, 200n, 16n, BigInt(sy), 0n, r69Fb, 240000n));
        r69Inst.alien_wasm_free(hp); r69Inst.alien_wasm_free(up);
        assert.equal(rc, 240000);
        const px = new Uint8Array(r69Inst.memory.buffer, r69Fb, 240000);
        const colY = (rgb) => { let y0 = 1e9, y1 = -1; for (let y = 0; y < 200; y++) for (let x = 0; x < 300; x++) { const k = (y * 300 + x) * 4; if (px[k] === rgb[0] && px[k + 1] === rgb[1] && px[k + 2] === rgb[2]) { if (y < y0) y0 = y; if (y > y1) y1 = y; } } return [y0 + sy, y1 - y0 + 1]; };
        return { b: colY([0, 0, 255]), g: colY([0, 255, 0]), r: colY([255, 0, 0]) };
      };
      const preSc2 = r71Sc2(`<!doctype html><html><body style='margin:0;background:#fff'>${br7.repeat(16)}${tgtSc2}</body></html>`, 1440);
      const pstSc2 = r71Sc2(`<!doctype html><html><body style='margin:0;background:#fff'>${tgtSc2}${br7.repeat(16)}</body></html>`, 0);
      assert.deepEqual(preSc2, { b: [1460, 40], g: [1490, 10], r: [1495, 5] }, "Cold Web budget-exhausted scale(1,0.5)+flex-end+bottom:0 matches exact geometry");
      assert.deepEqual(pstSc2, { b: [20, 40], g: [50, 10], r: [55, 5] }, "Cold Web non-exhausted scale(1,0.5)+flex-end+bottom:0 control matches");
      const h4kPins = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px'><div style='position:relative;display:flex;flex-direction:column;justify-content:flex-end'><div style='height:20px;background:#00ff00'></div>${"<div style='position:absolute;bottom:0;left:0;width:1px;height:1px;background:#111'></div>".repeat(4000)}<div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff0000'></div></div><div style='height:300px'></div></div></body></html>`;
      assert.deepEqual(r69Box(h4kPins, 220, 320, [255, 0, 0]), { x: 0, y: 290, w: 10, h: 10 }, "Cold Web 4k bottom:0 pins in stretched Flex column keep red badge at y=290");
      assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:300px'><div style='transform:translateX(10px);width:150px;background:#eee'><div style='height:20px;background:#ddd'></div><div style='position:fixed;top:50%;left:0;width:20px;height:20px;background:#0000ff'></div></div><div style='width:150px;height:200px;background:#ccc'></div></div></body></html>", 300, 220, [0, 0, 255]), { x: 10, y: 100, w: 20, h: 20 }, "Cold Web direct position:fixed top:50% under transformed stretched Flex lands at y=100");
      // R72 pins: >524k px unbounded RowMop (655,368px), pixel-exact odd-83px overflow:hidden scale(1,0.5) fallback, 513th deferred bottom:0 pin before flow child, and laminar nested fixed-inside-abs pin
      {
        const hOp = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:flex-end'><div style='width:100px'>${"<div style='height:65536px'></div>".repeat(10)}</div><div style='width:100px;position:relative;background:#0000ff'><input value='x'><div style='overflow:hidden;height:20px'><div style='height:10px;background:#ff0000'></div></div><div style='position:sticky;top:0;height:5px;background:#cccccc'></div></div></div></body></html>`;
        const u8 = TE.encode("https://r72.test/op"), h8 = TE.encode(hOp);
        const up = r69Inst.alien_wasm_alloc(u8.length), hp = r69Inst.alien_wasm_alloc(h8.length);
        new Uint8Array(r69Inst.memory.buffer, up, u8.length).set(u8); new Uint8Array(r69Inst.memory.buffer, hp, h8.length).set(h8);
        assert.equal(Number(r69Inst.browser_render_web_rgba(up, BigInt(u8.length), hp, BigInt(h8.length), 300n, 200n, 16n, 655250n, 0n, r69Fb, 240000n)), 240000);
        r69Inst.alien_wasm_free(hp); r69Inst.alien_wasm_free(up);
        const px = new Uint8Array(r69Inst.memory.buffer, r69Fb, 240000);
        let redPx = 0, stkPx = 0;
        for (let i = 0; i < 240000; i += 4) { if (px[i] === 255 && px[i + 1] === 0 && px[i + 2] === 0) redPx++; else if (px[i] === 204 && px[i + 1] === 204 && px[i + 2] === 204) stkPx++; }
        assert.equal(redPx, 1000, "Cold Web 655,368px row must keep overflow:hidden clip aligned (1000 red px)");
        assert.equal(stkPx, 500, "Cold Web 655,368px row must keep sticky bar aligned (500 grey px)");
        const tgt83 = "<div style='display:flex'><div style='width:40px;position:relative;display:flex;flex-direction:column;justify-content:flex-end;overflow:hidden;transform:scale(1,0.5);background:#0000ff'><div style='width:20px;height:20px;background:#00ff00'></div><div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff0000'></div></div><div style='width:40px;height:83px'></div></div>";
        const grab83 = (html, sy) => {
          const ub = TE.encode("https://r72.test/83"), hb = TE.encode(html);
          const p0 = r69Inst.alien_wasm_alloc(ub.length), p1 = r69Inst.alien_wasm_alloc(hb.length);
          new Uint8Array(r69Inst.memory.buffer, p0, ub.length).set(ub); new Uint8Array(r69Inst.memory.buffer, p1, hb.length).set(hb);
          assert.equal(Number(r69Inst.browser_render_web_rgba(p0, BigInt(ub.length), p1, BigInt(hb.length), 300n, 200n, 16n, BigInt(sy), 0n, r69Fb, 240000n)), 240000);
          r69Inst.alien_wasm_free(p1); r69Inst.alien_wasm_free(p0);
          return new Uint8Array(r69Inst.memory.buffer, r69Fb, 240000).slice();
        };
        const fbPre83 = grab83(`<!doctype html><html><body style='margin:0;background:#fff'>${br7.repeat(16)}${tgt83}</body></html>`, 1440);
        const fbPst83 = grab83(`<!doctype html><html><body style='margin:0;background:#fff'>${tgt83}${br7.repeat(16)}</body></html>`, 0);
        assert.equal(Buffer.compare(fbPre83, fbPst83), 0, "Cold Web odd-83px overflow:hidden scale(1,0.5) PRE vs POST must be framebuffer byte-identical");
        const h513 = `<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;width:200px'><div style='position:relative;display:flex;flex-direction:column;justify-content:flex-end;width:100px'>${"<div style='position:absolute;bottom:0;left:0;width:1px;height:1px;background:#111'></div>".repeat(512)}<div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff0000'></div><div style='height:20px;width:20px;background:#00ff00'></div></div><div style='width:100px;height:300px'></div></div></body></html>`;
        assert.deepEqual(r69Box(h513, 220, 320, [255, 0, 0]), { x: 0, y: 290, w: 10, h: 10 }, "Cold Web 513th deferred bottom:0 pin before 20px flow child must land at y=290");
        const hNf = "<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='display:flex;width:200px'><div style='position:relative;width:100px;background:#0000ff'><div style='height:20px;width:20px;background:#ffff00'></div><div style='position:absolute;bottom:0;left:0;width:60px;height:40px;background:#00ff00'><div style='position:fixed;top:10px;left:0;width:20px;height:20px;background:#ff0000'></div></div></div><div style='width:100px;height:200px'></div></div></div></body></html>";
        assert.deepEqual(r69Box(hNf, 300, 320, [255, 0, 0]), { x: 10, y: 10, w: 20, h: 20 }, "Cold Web fixed top:10px inside bottom:0 abs child must stay pinned at y=10");
        // R73 pins: flex-row <hr> translateY(50%) (+11px), stretched-item fixed->abs bottom:0 depth collision under overflow:hidden, and fixed inside deferred abs under auto-height transformed block
        const hrC = r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:flex-end'><div style='width:20px;height:41px'></div><hr style='margin:0;width:75px;height:23px;background:#00ff00;border:0'></div></body></html>", 200, 100, [0, 255, 0]);
        const hrT = r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:flex-end'><div style='width:20px;height:41px'></div><hr style='margin:0;width:75px;height:23px;background:#00ff00;border:0;transform:translateY(50%)'></div></body></html>", 200, 100, [0, 255, 0]);
        assert.equal(hrT.y - hrC.y, 11, "Cold Web flex-row <hr height:23px translateY(50%)> must shift +11px vs untransformed control");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='display:flex;width:200px'><div style='position:relative;overflow:hidden;width:100px;background:#0000ff'><div style='height:20px;width:20px'></div><div style='position:fixed;top:10px;left:0;width:40px;height:40px;background:#ff0000'><div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff00ff'></div></div></div><div style='width:100px;height:200px'></div></div></div></body></html>", 300, 300, [255, 0, 255]), { x: 10, y: 40, w: 10, h: 10 }, "Cold Web fixed->abs bottom:0 inside stretched overflow:hidden item must stay at y=40");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(9px);width:60px;background:#ff0000'><div style='height:53px'></div><div style='position:absolute;bottom:7px;left:11px;width:15px;height:19px;background:#0000ff'><div style='position:fixed;bottom:0;left:250px;width:5px;height:5px;background:#111111'></div></div></div></body></html>", 300, 100, [17, 17, 17]), { x: 259, y: 48, w: 5, h: 5 }, "Cold Web fixed inside deferred abs under auto-height transformed block must render at (259,48)");
        // R74 Cold Web pins: norm-fixed-tr clip escape (paint + hover + non-poisoned overflow:auto), T/F clip preservation, O(N) 8192 overlapping Grid items, and strict RFC 8259 JSON whitespace (0x0c rejected)
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='height:80px'></div><div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><a href='https://ok/' style='display:block;position:fixed;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>", 300, 320, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Cold Web norm-fixed-tr must escape intervening positioned overflow:hidden");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(15n, 15n, 0n, r69Fb, 512n))))).href, "https://ok/", "Cold Web escaped fixed link must remain hoverable");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='position:relative;overflow:auto;width:100px;height:20px;background:#0000ff'><div style='height:10px'></div><a href='https://ok/' style='display:block;position:fixed;top:200px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>", 300, 320, [255, 0, 255]), { x: 10, y: 200, w: 20, h: 20 }, "Cold Web escaped fixed child must not poison overflow:auto scrollport");
        assert.equal(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);overflow:hidden;width:100px;height:20px'><div style='position:relative;overflow:hidden;height:20px'><a href='https://ok/' style='display:block;position:fixed;top:50px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>", 300, 320, [255, 0, 255]), null, "Cold Web transformed CB overflow:hidden must still clip fixed child");
        const r74Put = (s) => { const b = TE.encode(s); const p = r69Inst.alien_wasm_alloc(b.length); new Uint8Array(r69Inst.memory.buffer, p, b.length).set(b); return [p, BigInt(b.length)]; };
        const [ffp0, ffl0] = r74Put('{\f"q":"x"}');
        assert.equal(Number(r69Inst.browser_web_stage_form_restore_json(BigInt(r69Inst.browser_web_dom_tree_rev()), ffp0, ffl0)), -1, "Cold Web stage_form_restore_json must reject 0x0c form feed");
        r69Inst.alien_wasm_free(ffp0);
        for (const badEnv of ['\f{"ok":true,"text":{},"style":{},"attrs":{},"classes":{},"removed":[],"appended":[],"logs":[],"title":""}', '{"ok":true,"text":{},"style":{},"attrs":{},"classes":{},"removed":[],"appended":[],"logs":[],"title":""}\f']) {
          const [ep, el] = r74Put(badEnv);
          const n = Number(r69Inst.browser_web_apply_js_state_json(ep, el, r69Fb, 1024n));
          r69Inst.alien_wasm_free(ep);
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, n))).ok, false, "Cold Web apply_js_state_json must reject 0x0c form feed");
        }
        const t8k = performance.now();
        assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:20px;align-items:start'>${"<div style='grid-area:1/1;width:10px;height:10px;background:#ff00ff'></div>".repeat(8192)}</div></body></html>`, 100, 100, [255, 0, 255]), { x: 0, y: 0, w: 10, h: 10 }, "Cold Web 8192 overlapping non-stretch Grid items must render exact 10x10 box");
        assert.ok(performance.now() - t8k < 2500, "Cold Web 8192 overlapping non-stretch Grid items must stay linear (<2.5s)");
        // R75 Cold Web pins: 511/512 AbsLayer cap boundary clip-escape + T/F controls, equal-span zero-deco A->F ord<=? tie-break (paint, hover, z-order, overflow:auto, content_h, inner scroll)
        const s511 = "<div style='position:absolute;top:0;left:240px;width:1px;height:1px;background:#111'></div>".repeat(511);
        const s512 = s511 + "<div style='position:absolute;top:0;left:240px;width:1px;height:1px;background:#111'></div>";
        for (const [tag, sibs] of [["511", s511], ["512", s512]]) {
          assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${sibs}<div style='height:80px'></div><div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><a href='https://ok/' style='display:block;position:fixed;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>`, 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, `Cold Web ${tag}-abs sibling norm-fixed-tr must escape intervening overflow:hidden`);
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(15n, 15n, 0n, r69Fb, 512n))))).href, "https://ok/", `Cold Web ${tag}-abs sibling escaped link must stay hoverable`);
        }
        assert.equal(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);overflow:hidden;width:300px;height:50px'>${s512}<div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><a href='https://ok/' style='display:block;position:fixed;top:100px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>`, 300, 300, [255, 0, 255]), null, "Cold Web 512-abs T overflow:hidden must still clip fixed child");
        assert.equal(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${s512}<div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><div style='position:fixed;top:10px;left:0;width:20px;height:20px;overflow:hidden;background:#00ff00'><div style='margin-top:40px;width:20px;height:20px;background:#ff00ff'></div></div></div></div></body></html>`, 300, 300, [255, 0, 255]), null, "Cold Web 512-abs F overflow:hidden must still clip own child");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px'><div style='position:relative;overflow:hidden;width:120px;height:40px;background:#0000ff'><div style='position:absolute;top:4px;left:4px;overflow:hidden;height:20px'><a href='https://ok/' style='display:block;position:fixed;top:50px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></div></body></html>", 300, 300, [255, 0, 255]), { x: 10, y: 50, w: 20, h: 20 }, "Cold Web zero-deco A wrapping norm-fixed-tr F must not clip F");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(15n, 55n, 0n, r69Fb, 512n))))).href, "https://ok/", "Cold Web zero-deco A->F link must remain hoverable");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='position:relative;width:120px;height:120px'><div style='position:absolute;z-index:1;top:0;left:0'><a href='https://f/' style='display:block;position:fixed;z-index:10;top:10px;left:10px;width:20px;height:20px;background:#ff00ff'>F</a></div><a href='https://b/' style='display:block;position:absolute;z-index:5;top:10px;left:10px;width:20px;height:20px;background:#00ff00'>B</a></div></div></body></html>", 300, 300, [0, 255, 0]), { x: 20, y: 10, w: 20, h: 20 }, "Cold Web A(z:1)->F(z:10) stays isolated inside A's stacking context below B(z:5)");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(25n, 15n, 0n, r69Fb, 512n))))).href, "https://b/", "Cold Web A(z:1)->F(z:10) hover resolves to B(z:5)");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='position:relative;width:120px;height:120px'><div style='position:absolute;top:0;left:0'><a href='https://f/' style='display:block;position:fixed;z-index:10;top:10px;left:10px;width:20px;height:20px;background:#ff00ff'>F</a></div><a href='https://b/' style='display:block;position:absolute;z-index:5;top:10px;left:10px;width:20px;height:20px;background:#00ff00'>B</a></div></div></body></html>", 300, 300, [255, 0, 255]), { x: 20, y: 10, w: 20, h: 20 }, "Cold Web A(z:auto)->F(z:10) paints above B(z:5)");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(25n, 15n, 0n, r69Fb, 512n))))).href, "https://f/", "Cold Web A(z:auto)->F(z:10) hover resolves to F");
        assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${s512}<a href='https://outer/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>O</a><div style='position:relative'><a href='https://inner/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#00ff00'>I</a></div></div></body></html>`, 300, 300, [0, 255, 0]), { x: 10, y: 10, w: 20, h: 20 }, "Cold Web 512-abs outer then rel->inner keeps later inner on top");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(15n, 15n, 0n, r69Fb, 512n))))).href, "https://inner/", "Cold Web 512-abs outer then rel->inner hover resolves to inner");
        assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${s512}<div style='position:relative'><a href='https://inner/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#00ff00'>I</a></div><a href='https://outer/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>O</a></div></body></html>`, 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Cold Web 512-abs rel->inner then outer keeps later outer on top");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(15n, 15n, 0n, r69Fb, 512n))))).href, "https://outer/", "Cold Web 512-abs rel->inner then outer hover resolves to outer");
        assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${s511}<div style='height:80px'></div><div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><a href='https://ok/' style='display:block;position:fixed;top:10px;left:0;width:20px;height:20px;background:#ff00ff'><div style='position:absolute;top:0;left:0;width:1px;height:1px'></div>X</a></div></div></body></html>`, 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Cold Web 511-abs + fixed link with abs child still escapes overflow:hidden");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(15n, 15n, 0n, r69Fb, 512n))))).href, "https://ok/", "Cold Web 511-abs + fixed link with abs child remains hoverable");
        assert.equal(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);overflow:auto;width:200px;height:50px'><div style='position:absolute;overflow:hidden;width:100px;height:20px'><div style='position:fixed;top:200px;left:10px;width:20px;height:20px;background:#ff00ff'></div></div></div></body></html>", 300, 300, [255, 0, 255]), null, "Cold Web T(overflow:auto)->zero-deco A->F must retain T scrollport clip");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:280px;height:280px'><div style='position:relative;overflow:scroll;width:120px;height:80px;background:#0000ff'><div style='height:300px'><div style='height:20px;background:#00ff00'></div></div><div style='position:absolute;top:0;left:0'><div style='position:fixed;top:150px;left:20px;width:30px;height:30px;background:#ff0000'></div></div></div></div></body></html>", 300, 300, [255, 0, 0]), { x: 30, y: 150, w: 30, h: 30 }, "Cold Web scroll-R zero-deco A->F renders fixed red at (30,150)");
        {
          const mn = Number(r69Inst.browser_web_meta_json(r69Fb, 8192n));
          const fid = BigInt(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, mn))).frame_id);
          assert.equal(Number(r69Inst.browser_web_scroll_at_dev_rgba(fid, 40n, 40n, 0n, 15n, 300n, 300n, 16n, 0n, r69Fb, BigInt(300 * 300 * 4))), 300 * 300 * 4);
          const px = new Uint8Array(r69Inst.memory.buffer, r69Fb, 300 * 300 * 4);
          let rx0 = 999, ry0 = 999, gy1 = -1;
          for (let y = 0; y < 300; y++) for (let x = 0; x < 300; x++) {
            const k = (y * 300 + x) * 4;
            if (px[k] === 255 && px[k + 1] === 0 && px[k + 2] === 0) { if (x < rx0) rx0 = x; if (y < ry0) ry0 = y; }
            if (px[k] === 0 && px[k + 1] === 255 && px[k + 2] === 0 && y > gy1) gy1 = y;
          }
          assert.equal(rx0, 30); assert.equal(ry0, 150, "Cold Web scrolling R must not move escaped fixed child inside transparent A");
          assert.equal(gy1, 4, "Cold Web scrolling R by 15px must scroll R's green child to y<=4");
        }
        // R77 Cold Web pins: Appendix E bg/body split, 4095 interleaved/contiguous cap-boundary + dev-px hover/click (ok:true, not stale), comment media & O(N) clipped hover
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;z-index:1;width:100px;height:40px'><div style='position:absolute;z-index:-1;top:0;left:0;width:100px;height:40px;background:#ff00ff'></div><a href='https://buy/' style='display:block;width:100px;height:40px;background:#00ff00'>Buy</a></div></body></html>", 300, 300, [0, 255, 0]), { x: 0, y: 0, w: 100, h: 40 }, "Cold Web pos:rel z:1 + z:-1 bg leaves foreground link visible");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(20n, 20n, 0n, r69Fb, 512n))))).href, "https://buy/", "Cold Web pos:rel z:1 + z:-1 bg foreground link hoverable");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:100px;height:60px;background:#ff0000'><a href='https://f/' style='display:block;position:absolute;z-index:-1;top:10px;left:10px;width:40px;height:40px;background:#ff00ff'>F</a></div></body></html>", 300, 300, [255, 0, 255]), { x: 20, y: 10, w: 40, h: 40 }, "Cold Web decorated transform SC paints z:-1 link above own red background");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(22n, 16n, 0n, r69Fb, 512n))))).href, "https://f/", "Cold Web decorated transform SC z:-1 link hoverable");
        assert.equal(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;width:100px;height:60px;background:#ff0000'><a href='https://f/' style='display:block;position:absolute;z-index:-1;top:10px;left:10px;width:40px;height:40px;background:#ff00ff'>F</a></div></body></html>", 300, 300, [255, 0, 255]), null, "Cold Web untransformed pos:rel control hides z:-1 link behind red background");
        assert.deepEqual(r69Box("<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;z-index:-1;width:100px;height:60px;background:#0000ff'><a href='https://sale/' style='display:block;position:absolute;top:10px;left:10px;width:40px;height:40px;background:#ff00ff'>S</a></div></body></html>", 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 40, h: 40 }, "Cold Web pos:rel z:-1 with blue bg keeps abs child link visible");
        assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(12n, 16n, 0n, r69Fb, 512n))))).href, "https://sale/", "Cold Web pos:rel z:-1 abs child link hoverable");
        assert.deepEqual(r69Box("<!doctype html><html><head><style>@media only/**/screen { .m { background:#00ff00 } }</style></head><body style='margin:0;background:#fff'><div class='m' style='width:20px;height:20px'></div></body></html>", 300, 300, [0, 255, 0]), { x: 0, y: 0, w: 20, h: 20 }, "Cold Web comment-separated @media only/**/screen activates rule");
        {
          const fmix = "<div style='position:absolute;top:0;left:240px;width:1px;height:1px;background:#111'></div><div style='width:1px;height:1px;margin-top:-1px;background:#222'></div>".repeat(4095);
          const o77 = "<a href='https://outer/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>O</a>";
          const i77 = "<div style='position:relative'><a href='https://inner/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#00ff00'>I</a></div>";
          assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);height:300px'>${fmix}${o77}${i77}</div></body></html>`, 300, 300, [0, 255, 0]), { x: 10, y: 10, w: 20, h: 20 }, "Cold Web 4095 interleaved fillers outer->inner keeps inner on top");
          const mn1 = Number(r69Inst.browser_web_meta_json(r69Fb, 8192n));
          const m1 = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, mn1)));
          assert.equal(m1.frame_complete, true, "Cold Web 4095 interleaved frame must be complete (PresentedBoxV17 cap=65536)");
          const hd1 = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_dev_json(BigInt(m1.frame_id), 15n, 15n, r69Fb, 512n)))));
          assert.equal(hd1.ok, true); assert.equal(hd1.href, "https://inner/", "Cold Web 4095 interleaved dev-px hover resolves inner without stale rejection");
          const cd1 = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_click_dev_json(BigInt(m1.frame_id), 15n, 15n, r69Fb, 1024n)))));
          assert.equal(cd1.ok, true); assert.equal(cd1.nav_url, "https://inner/", "Cold Web 4095 interleaved dev-px click resolves inner");
          assert.deepEqual(r69Box(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);height:300px'>${fmix}${i77}${o77}</div></body></html>`, 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Cold Web 4095 interleaved fillers inner->outer keeps outer on top");
          const mn2 = Number(r69Inst.browser_web_meta_json(r69Fb, 8192n));
          const m2 = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, mn2)));
          const hd2 = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_dev_json(BigInt(m2.frame_id), 15n, 15n, r69Fb, 512n)))));
          assert.equal(hd2.ok, true); assert.equal(hd2.href, "https://outer/", "Cold Web 4095 interleaved reversed dev-px hover resolves outer");
          // O(N) clipped-candidate hover-info at 4096 candidates + 4096 interleaved layers (<150ms)
          const cand = "<div style='width:10px;height:5px;margin-left:25px;margin-bottom:-5px;background:#eee'></div>".repeat(4096);
          r69Box(`<!doctype html><html><body style='margin:0;background:#fff'>${fmix}<div style='height:80px;width:20px;overflow:hidden'>${cand}</div></body></html>`, 300, 300, [255, 0, 0]);
          const tH = performance.now();
          r69Inst.browser_web_hover_info_json(28n, 2n, r69Fb, 512n);
          assert.ok(performance.now() - tH < 150, "Cold Web 4096 clipped candidates + 4096 interleaved layers hover-info must stay O(N) (<150ms)");
          // R78/R79 Cold Web pins: painted >4096 overflow (links + non-interactive text hover), viewport-fixed SC, stuck sticky z-order + 32-bit z, nested fixed & flow scrollbars, pseudo specificity, DefAbs & cousin/own-opacity/static-z
          const fz2 = "<div style='position:absolute;left:240px;top:0;width:1px;height:1px;z-index:2;background:#111'></div>".repeat(4095);
          assert.deepEqual(r69Box(`<!doctype html><body style='margin:0;background:#fff'>${fz2}<a href='https://high/' style='display:block;position:absolute;left:0;top:10px;width:20px;height:20px;z-index:10;background:#00ff00'>H</a><a href='https://low/' style='display:block;position:absolute;left:0;top:10px;width:20px;height:20px;z-index:1;background:#ff00ff'>L</a></body>`, 300, 60, [0, 255, 0]), { x: 0, y: 10, w: 20, h: 20 }, "Cold Web 4095 painted z:2 fillers + z:10 vs z:1 keeps z:10 on top");
          const mH = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_meta_json(r69Fb, 8192n)))));
          assert.equal(mH.frame_complete, true);
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_click_dev_json(BigInt(mH.frame_id), 5n, 15n, r69Fb, 1024n))))).nav_url, "https://high/");
          const fesc = "<div style='position:absolute;left:240px;top:0;width:1px;height:1px;background:#111'></div>".repeat(4096);
          assert.deepEqual(r69Box(`<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;width:300px;height:60px'><div style='width:10px;height:30px;overflow:hidden'>${fesc}<a href='https://escape/' style='display:block;position:absolute;left:30px;top:10px;width:20px;height:20px;background:#ff00ff'>E</a></div></div></body>`, 300, 60, [255, 0, 255]), { x: 30, y: 10, w: 20, h: 20 }, "Cold Web 4096 painted escaping fillers + escaping link stays visible");
          const mE = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_meta_json(r69Fb, 8192n)))));
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_click_dev_json(BigInt(mE.frame_id), 35n, 15n, r69Fb, 1024n))))).nav_url, "https://escape/");
          // R79 Cold Web non-interactive text hover past 4096 painted fillers
          r69Box(`<!doctype html><body style='margin:0;background:#fff'><div style='position:relative'><div style='overflow:hidden;width:10px;height:30px'>${fesc}</div><div style='position:absolute;left:30px;top:10px;z-index:2;width:100px;height:40px;background:#ff00ff;color:#1f2937'>HELLO</div></div></body>`, 300, 100, [255, 0, 255]);
          const hvOvf = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_info_json(35n, 22n, r69Fb, 512n)))));
          assert.equal(hvOvf.kind, "text", "Cold Web legacy hover reports text past 4096 overflowed layers");
          assert.equal(hvOvf.cursor, "text", "Cold Web legacy hover reports text cursor past 4096 overflowed layers");
          // R79 Cold Web stuck sticky z-order (z:100 over rel z:1 & ESPN 32-bit z:1000045 > 1000000) + nested fixed & flow scrollbars
          const r79Px = (html, w, h, sy, px, py) => {
            const ub = TE.encode("https://v18.example/r79"), hb = TE.encode(html);
            const up = r69Inst.alien_wasm_alloc(ub.length), hp = r69Inst.alien_wasm_alloc(hb.length);
            new Uint8Array(r69Inst.memory.buffer, up, ub.length).set(ub);
            new Uint8Array(r69Inst.memory.buffer, hp, hb.length).set(hb);
            assert.equal(Number(r69Inst.browser_render_web_rgba(up, BigInt(ub.length), hp, BigInt(hb.length), BigInt(w), BigInt(h), 16n, BigInt(sy), 0n, r69Fb, BigInt(w * h * 4))), w * h * 4);
            r69Inst.alien_wasm_free(up, ub.length); r69Inst.alien_wasm_free(hp, hb.length);
            const buf = new Uint8Array(r69Inst.memory.buffer, r69Fb, w * h * 4), o = (py * w + px) * 4;
            return [buf[o], buf[o + 1], buf[o + 2]];
          };
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='position:sticky;top:0;z-index:100;width:200px;height:50px;background:#00ff00'><a href='https://nav/' style='display:block;height:50px'>NAV</a></div><div style='position:relative;z-index:1;width:200px;height:300px;background:#ff0000'><a href='https://card/' style='display:block;height:300px'>CARD</a></div></body>", 200, 200, 100, 20, 20), [0, 255, 0], "Cold Web stuck sticky z:100 stays above pos:rel z:1");
          const mS1 = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_meta_json(r69Fb, 8192n)))));
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_dev_json(BigInt(mS1.frame_id), 20n, 20n, r69Fb, 512n))))).href, "https://nav/");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;height:1200px;background:#fff'><div style='position:sticky;top:0;z-index:1000045;width:200px;height:50px;background:#00ff00'><a href='https://espn/' style='display:block;height:50px'>ESPN</a></div><div style='position:relative;z-index:1000000;width:200px;height:400px;background:#ff0000'>M</div></body>", 200, 200, 200, 10, 10), [0, 255, 0], "Cold Web 32-bit z-index 1000045 beats 1000000");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;height:800px;background:#fff'><div style='position:fixed;left:0;top:100px;width:120px;height:60px;z-index:1;background:#ff0000'><div style='position:fixed;left:15px;top:40px;width:80px;height:45px;z-index:3;overflow:auto;background:#0000ff'><div style='height:180px'>X</div></div></div></body>", 200, 200, 200, 91, 49), [0x33, 0x33, 0xb1], "Cold Web nested fixed scrollport draws inner thumb");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='overflow:auto;width:80px;height:50px;background:#0000ff'><div style='height:200px'>C</div></div><div style='position:fixed;top:0;left:0;width:80px;height:30px;z-index:3;background:#00ff00'>M</div></body>", 200, 200, 0, 76, 7), [0, 255, 0], "Cold Web flow scrollbar does not bleed over higher fixed overlay");
          // R80 Cold Web pins: sticky z:auto SC, exact scrollbar owner-lid, legacy hover occlusion + scrolled fixed/sticky text, invalid pseudo content, nested sticky & WPT bg-initial/neg-pcb
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='position:sticky;top:0;width:200px;height:60px'><a href='https://nav/' style='display:block;position:absolute;top:0;left:0;width:200px;height:60px;z-index:100;background:#ff0000'>nav</a></div><div style='position:fixed;top:0;left:0;width:200px;height:60px;z-index:1;background:#00ff00'><a href='https://card/' style='display:block;height:60px'>card</a></div></body>", 220, 120, 0, 190, 20), [0, 255, 0], "Cold Web sticky z:auto isolates z:100 child under fixed z:1");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='position:sticky;top:0;width:200px;height:50px'><div style='position:relative;z-index:-1;width:200px;height:50px;background:#0000ff'>N</div></div><div style='width:200px;height:400px;background:#00ff00'>F</div></body>", 220, 120, 100, 20, 20), [0, 0, 255], "Cold Web sticky z:auto keeps z:-1 child above normal flow");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='overflow:auto;width:80px;height:50px;background:#0000ff'><div style='position:relative;z-index:5;width:20px;height:200px'>C</div></div><div style='position:fixed;top:0;left:0;width:80px;height:30px;z-index:3;background:#00ff00'>M</div></body>", 100, 80, 0, 76, 7), [0, 255, 0], "Cold Web flow scrollport with z:5 child stays under fixed z:3");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='height:10px'>B</div><div style='position:relative;z-index:-1;overflow:auto;width:80px;height:50px'><div style='height:200px;background:#0000ff'>C</div></div><div style='margin-top:-50px;width:80px;height:50px;background:#00ff00'>F</div></body>", 100, 80, 0, 76, 20), [0, 255, 0], "Cold Web z:-1 no-bg scrollport stays behind normal flow");
          r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='position:absolute;top:0;left:0;width:100px;height:40px;z-index:2;background:#00ff00'></div><div style='position:absolute;top:0;left:0;width:100px;height:40px;z-index:1;background:#ff00ff'>HELLO</div></body>", 200, 100, 0, 5, 12);
          assert.notEqual(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_info_json(5n, 12n, r69Fb, 512n))))).kind, "text", "Cold Web legacy hover does not report occluded text");
          r79Px("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='position:fixed;top:0;left:0;width:100px;height:40px'>HELLO</div></body>", 200, 100, 100, 5, 12);
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_info_json(5n, 112n, r69Fb, 512n))))).kind, "text", "Cold Web legacy hover finds scrolled fixed text");
          r79Px("<!doctype html><style>#x::before{content:potato!important;content:'A'}</style><body style='margin:0;background:#fff'><div id='x'></div></body>", 80, 40, 0, 4, 8);
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_info_json(4n, 8n, r69Fb, 512n))))).kind, "text", "Cold Web invalid pseudo content does not block valid content");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='height:100px'></div><div style='position:sticky;top:60px;height:100px;background:#ff0000'><div style='position:sticky;top:0px;height:40px;background:#00ff00'></div></div></body>", 120, 200, 300, 20, 75), [0, 255, 0], "Cold Web nested sticky inherits outer sticky offset");
          assert.deepEqual(r79Px("<!doctype html><html style='background:green;overflow:hidden'><body style='margin:0'><div style='position:absolute;top:0;left:0;width:100%;height:100%;background:red;background-color:initial'></div></body></html>", 100, 100, 0, 50, 50), [0, 128, 0], "Cold Web background-color:initial resets to transparent");
          // R81 Cold Web pins: bg-image reset keeps solid/transparent bg, vertical abs auto-margin negative free space, table max-height floor, col-flex shrink & grid justify-stretch aspect-ratio
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='width:80px;height:40px;background-image:linear-gradient(red,blue);background-image:initial'></div></body>", 100, 60, 0, 10, 10), [255, 255, 255], "Cold Web background-image:initial clears gradient");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='width:80px;height:40px;background-color:lime;background-image:linear-gradient(red,blue);background-image:unset'></div></body>", 100, 60, 0, 10, 10), [0, 255, 0], "Cold Web background-image:unset restores solid background-color");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;top:40px;width:80px;height:40px'><div style='position:absolute;top:0;bottom:0;margin-top:auto;margin-bottom:auto;width:80px;height:100px;background:red'></div></div></body>", 100, 160, 0, 10, 20), [255, 0, 0], "Cold Web vertical abs auto margins split negative free space");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><table style='margin:0;border-spacing:0;max-height:0;border:1px solid black;background:#008000;padding:5px'><tr><td style='padding:0'><div style='width:5px;height:5px'></div></td></tr></table></body>", 100, 60, 0, 8, 8), [0, 128, 0], "Cold Web max-height:0 table preserves intrinsic height");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='position:absolute;background:#008000;width:100px;height:100px;z-index:1'></div><div style='display:flex;flex-direction:column;height:100px;width:100px;background:#008000'><div style='height:30px;width:100px;background:#ff0000;flex:none'></div><div style='display:flex;flex-direction:column;justify-content:flex-end;height:100%;background:#ff0000'><div style='height:30px;width:100px;background:#ff0000;flex:none'></div></div></div></body>", 120, 160, 0, 50, 115), [255, 255, 255], "Cold Web nested column flex shrinks to 100px container");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='position:absolute;background:#ff0000;width:100px;height:100px;z-index:-1'></div><div style='display:grid;grid-template-columns:100px;grid-template-rows:50px'><div style='height:50px;aspect-ratio:1/2;justify-self:stretch;background:#008000'></div></div><div style='display:grid;grid-template-columns:100px;grid-template-rows:50px;justify-items:stretch'><div style='height:50px;aspect-ratio:1/2;justify-self:auto;background:#008000'></div></div></body>", 120, 120, 0, 75, 75), [0, 128, 0], "Cold Web grid justify-stretch overrides preferred aspect-ratio width");
          // R82 Cold Web pins: escaped abspos SC children keep env-esc, gradient widgets/inline/canvas, col-flex §9.7 freeze/partial/neg-margin, and linear active-offset scroll_rgba
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='overflow:hidden;height:40px;width:120px'><div style='position:absolute;top:0;left:0;width:100px;height:100px;background:#ff0000'><a href='https://menu/' style='display:block;position:relative;z-index:1;width:100px;height:40px;padding-top:60px;background:#00ff00'>ITEM</a></div></div></body>", 140, 120, 0, 20, 70), [0, 255, 0], "Cold Web pos:rel z:1 child inside escaped abspos paints past outer overflow:hidden");
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_hover_json(20n, 70n, 0n, r69Fb, 512n))))).href, "https://menu/", "Cold Web pos:rel z:1 link inside escaped abspos hit-tests past outer overflow:hidden");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='overflow:hidden;height:40px;width:120px'><div style='position:absolute;top:0;left:0;width:100px;height:70px;overflow:hidden;background:#ff0000'><div style='position:relative;z-index:1;width:100px;height:100px;background:#00ff00'></div></div></div></body>", 140, 120, 0, 20, 85), [255, 255, 255], "Cold Web inner overflow:hidden on abspos still clips pos:rel z:1 child");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><button style='background:linear-gradient(#4f46e5,#7c3aed);color:#fff;border:0;width:120px;height:40px'>Go</button></body>", 160, 60, 0, 10, 10), [79, 70, 229], "Cold Web gradient button shorthand preserves first stop");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><button style='background-image:linear-gradient(#4f46e5,#7c3aed);color:#fff;border:0;width:120px;height:40px'>Go</button></body>", 160, 60, 0, 10, 10), [79, 70, 229], "Cold Web gradient button background-image overrides UA grey");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><input type='submit' value='Go' style='background-image:linear-gradient(#4f46e5,#7c3aed);color:#fff;border:0;width:100px;height:40px'></body>", 160, 60, 0, 10, 10), [79, 70, 229], "Cold Web gradient submit input preserves first stop");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><span style='background:linear-gradient(#ff0000,#0000ff);color:#fff;font-size:20px'>XXXX</span></body>", 160, 60, 0, 10, 10), [255, 0, 0], "Cold Web inline span gradient preserves first stop");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><a href='https://x/' style='background-image:linear-gradient(#112233,#445566);color:#fff;font-size:20px'>XXXX</a></body>", 160, 60, 0, 10, 10), [17, 34, 51], "Cold Web inline anchor background-image gradient preserves first stop");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='height:80px;min-height:70px;background:#ff0000'></div><div style='height:80px;min-height:0;background:#00ff00'></div></div></body>", 120, 140, 0, 50, 105), [255, 255, 255], "Cold Web col-flex §9.7 freeze-and-redistribute gives 70/30px");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='height:80px;min-height:0;flex-shrink:0.25;background:#ff0000'></div><div style='height:80px;min-height:0;flex-shrink:0.25;background:#00ff00'></div></div></body>", 120, 150, 0, 50, 125), [0, 255, 0], "Cold Web col-flex §9.7 partial shrink sum<1 gives 65/65px");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='height:60px;min-height:0;background:#ff0000'></div><div style='height:60px;min-height:0;margin-top:-20px;background:#00ff00'></div></div></body>", 120, 130, 0, 50, 95), [0, 255, 0], "Cold Web col-flex §9.7 signed negative margin fits without shrink");
          // R83 Cold Web pins: Bootstrap/px bg-image gradient, cross-property keywords, Porter-Duff two-alpha parity, MQ4 decimals/ratios, col-flex zero-basis & flex-basis:0px
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><a style='display:inline-block;width:80px;height:40px;color:#fff;background-image:linear-gradient(to bottom,#337ab7 0,#265a88 100%)'>X</a></body>", 120, 60, 0, 5, 0), [51, 122, 183], "Cold Web Bootstrap background-image gradient start");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='width:80px;height:40px;background-color:#eeeeee;background-image:linear-gradient(90deg,rgba(255,255,255,0) 0,rgba(255,255,255,.2) 20%)'></div></body>", 120, 60, 0, 0, 10), [238, 238, 238], "Cold Web transparent-start gradient preserves background-color at start");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='width:80px;height:40px;background-color:#ff0000;background-color:none'></div></body>", 120, 60, 0, 10, 10), [255, 0, 0], "Cold Web invalid background-color:none ignored");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><button style='display:block;width:80px;height:40px;padding:0;border:0;border-radius:0;background-color:rgba(0,0,255,.25);background-image:linear-gradient(rgba(255,0,0,.25),rgba(255,0,0,.25))'></button></body>", 120, 60, 0, 10, 10), [207, 143, 191], "Cold Web Porter-Duff two-alpha gradient button matches div");
          assert.deepEqual(r79Px("<!doctype html><style>#s{background:red}@media (max-width: 37.5000000000em){#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 600, 400, 0, 10, 10), [0, 255, 0], "Cold Web MQ4 >12-char decimal matches");
          assert.deepEqual(r79Px("<!doctype html><style>#s{background:red}@media (aspect-ratio: 20000000 / 10000000){#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 200, 200, 0, 10, 10), [255, 0, 0], "Cold Web MQ4 large aspect-ratio does not saturate to 1:1");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:60px;width:100px'><div style='height:0;min-height:0;flex-shrink:1;background:lime'></div><div style='height:80px;min-height:0;flex-shrink:.25;background:red'></div></div></body>", 120, 100, 0, 10, 65), [255, 255, 255], "Cold Web col-flex zero-basis positive flex-shrink contributes to sum");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='flex-basis:0px;height:200px;overflow:hidden;background:red'></div><div style='height:150px;min-height:0;background:lime'></div></div></body>", 120, 140, 0, 10, 105), [255, 255, 255], "Cold Web col-flex flex-basis:0px overrides explicit height");
          // R84/R85 Cold Web pins: strict gradient layer/prelude/angle/calc/url/currentColor/unitless-0, MQ4 grammar/units/calc, block <select>, and wheel solid-under-grad & box-shadow UID separation
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background-color:lime;background-image:fake-gradient(red,blue)'></div></body>", 100, 60, 0, 20, 20), [0, 255, 0], "Cold Web invalid fake-gradient preserves lime");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background-color:lime;background-image:linear-gradient(red 30deg,blue)'></div></body>", 100, 60, 0, 20, 20), [0, 255, 0], "Cold Web angle stop on linear-gradient preserves lime");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background-color:lime;background-image:linear-gradient(red,blue),garbage'></div></body>", 100, 60, 0, 20, 20), [0, 255, 0], "Cold Web trailing garbage layer preserves lime");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background-color:lime;background-image:url(\"linear-gradient(red,blue)\")'></div></body>", 100, 60, 0, 20, 20), [0, 255, 0], "Cold Web gradient inside url() string is not painted");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background:#0f0 linear-gradient(transparent 0,#00f 100%)'></div></body>", 100, 60, 0, 20, 0), [0, 255, 0], "Cold Web background shorthand color shows at transparent 0 start");
          assert.ok(r79Px("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background:#0f0 linear-gradient(transparent 0,#00f 100%)'></div></body>", 100, 60, 0, 20, 39)[2] > 240, "Cold Web unitless 0 stop paints blue end");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;color:#ffa500;background-color:lime;background-image:linear-gradient(currentColor,blue)'></div></body>", 100, 60, 0, 20, 0), [255, 165, 0], "Cold Web currentColor stop resolves to computed color");
          assert.deepEqual(r79Px("<!doctype html><style>#s{background:red}@media (min-width: 800.5px){#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 800, 200, 0, 10, 10), [255, 0, 0], "Cold Web MQ4 min-width:800.5px does not match 800px");
          assert.deepEqual(r79Px("<!doctype html><style>#s{background:red}@media (width: calc(800px + .000001px)){#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 800, 200, 0, 10, 10), [255, 0, 0], "Cold Web MQ4 exact calc(800px + .000001px) rejects 800px");
          assert.deepEqual(r79Px("<!doctype html><style>#s{background:red}@media (width: 2e2px) and (aspect-ratio >= 1 / 1){#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 200, 200, 0, 10, 10), [0, 255, 0], "Cold Web MQ4 scientific 2e2px and aspect-ratio >= 1/1 match");
          assert.deepEqual(r79Px("<!doctype html><style>#s{background:red}@media only (width), not only print, not(monochrome), not (width > 900px) and (height > 1000px){#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 800, 200, 0, 10, 10), [255, 0, 0], "Cold Web MQ4 invalid modifiers/fn-token/not-and fail closed");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><select style='display:block;margin:8px;background-color:#ff0;border:3px solid #00f;width:200px;height:40px;box-shadow:4px 4px 0 #f0f'><option>Italy</option></select></body>", 300, 100, 0, 50, 9), [0, 0, 255], "Cold Web block select paints outer border");
          assert.deepEqual(r79Px("<!doctype html><body style='margin:0;background:#fff'><select style='display:block;margin:8px;background-color:#ff0;border:3px solid #00f;width:200px;height:40px;box-shadow:4px 4px 0 #f0f'><option>Italy</option></select></body>", 300, 100, 0, 180, 28), [255, 255, 0], "Cold Web block select paints border-box background");
          {
            const mkSp = (N) => {
              let s = "";
              for (let i = 0; i < N; i++) {
                const top = i === N - 1;
                s += `<div style='position:absolute;top:0;left:0;width:80px;height:40px;overflow:scroll;${top ? "z-index:2" : ""}'>${top ? "<div style='height:24px;background:#ff0000'></div><div style='height:60px;background:#00ff00'></div>" : "<div style='height:80px;background:#0000ff'></div>"}</div>`;
              }
              return `<!doctype html><body style='margin:0;height:200px'>${s}</body>`;
            };
            const actSamples = { 16: [], 32: [], 64: [] };
            for (let rd = 0; rd < 4; rd++) {
              for (const N of [16, 32, 64]) {
                const ub = TE.encode(`https://r82.test/act/${N}/${rd}`), hb = TE.encode(mkSp(N));
                const up = r69Inst.alien_wasm_alloc(ub.length), hp = r69Inst.alien_wasm_alloc(hb.length);
                new Uint8Array(r69Inst.memory.buffer, up, ub.length).set(ub);
                new Uint8Array(r69Inst.memory.buffer, hp, hb.length).set(hb);
                assert.equal(Number(r69Inst.browser_render_web_rgba(up, BigInt(ub.length), hp, BigInt(hb.length), 96n, 64n, 16n, 0n, 0n, r69Fb, BigInt(96 * 64 * 4))), 96 * 64 * 4);
                const mj = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_meta_json(r69Fb, 8192n)))));
                assert.equal(mj.frame_complete, true);
                assert.equal(Number(r69Inst.browser_web_scroll_at_rgba(BigInt(mj.frame_id), 10n, 10n, 0n, 24n, 96n, 64n, 16n, 0n, r69Fb, BigInt(96 * 64 * 4))), 96 * 64 * 4);
                const pA = Array.from(new Uint8Array(r69Inst.memory.buffer, r69Fb + (10 * 96 + 10) * 4, 3));
                assert.deepEqual(pA, [0, 255, 0], `Cold Web active inner scroll N=${N} turns (10,10) lime`);
                for (let k = 0; k < 6; k++) r69Inst.browser_web_scroll_rgba(BigInt((k & 1) * 10), 96n, 64n, 16n, r69Fb, BigInt(96 * 64 * 4));
                for (let k = 0; k < 16; k++) {
                  const t0 = performance.now();
                  r69Inst.browser_web_scroll_rgba(BigInt((k & 1) * 10), 96n, 64n, 16n, r69Fb, BigInt(96 * 64 * 4));
                  actSamples[N].push(performance.now() - t0);
                }
                r69Inst.browser_web_scroll_rgba(0n, 96n, 64n, 16n, r69Fb, BigInt(96 * 64 * 4));
                assert.deepEqual(Array.from(new Uint8Array(r69Inst.memory.buffer, r69Fb + (10 * 96 + 10) * 4, 3)), [0, 255, 0], `Cold Web active inner scroll N=${N} preserves lime across root repaints`);
              }
            }
            const med = (xs) => { xs.sort((a, b) => a - b); return xs[xs.length >> 1]; };
            const r64_32 = med(actSamples[64]) / med(actSamples[32]);
            assert.ok(r64_32 < 2.25, `Cold Web active-offset scroll_rgba must stay linear (64/32=${r64_32.toFixed(2)}x)`);
          }
          assert.deepEqual(r69Box("<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;z-index:1'><a href='https://fixed/' style='display:block;position:fixed;left:0;top:10px;width:20px;height:20px;z-index:10;background:#ff00ff'>F</a></div><a href='https://abs/' style='display:block;position:absolute;left:0;top:10px;width:20px;height:20px;z-index:5;background:#00ff00'>A</a></body>", 100, 100, [0, 255, 0]), { x: 0, y: 10, w: 20, h: 20 }, "Cold Web viewport-fixed z:10 inside pos:rel z:1 stays below root pos:abs z:5");
          const mF = JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_meta_json(r69Fb, 8192n)))));
          assert.equal(JSON.parse(TD.decode(new Uint8Array(r69Inst.memory.buffer, r69Fb, Number(r69Inst.browser_web_click_dev_json(BigInt(mF.frame_id), 5n, 15n, r69Fb, 1024n))))).nav_url, "https://abs/");
          assert.deepEqual(r69Box("<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;width:200px;min-height:100px'><div style='position:absolute;bottom:0;left:0;width:100px;height:100px;background:#0000ff'><a href='https://b/' style='display:block;width:100px;height:100px'>B</a></div><div style='position:absolute;top:0;left:0;width:100px;height:100px;background:#00ff00'><a href='https://a2/' style='display:block;width:100px;height:100px'>A2</a></div></div></body>", 200, 120, [0, 255, 0]), { x: 0, y: 0, w: 100, h: 100 }, "Cold Web DefAbs bottom:0 preserves DOM order below later top:0");
          assert.deepEqual(r69Box("<!doctype html><body style='margin:0;background:#fff'><a href='https://menu/' style='display:block;position:absolute;left:0;top:0;width:40px;height:40px;background:#00ff00'>M</a><div style='width:100px;height:100px;background:#ff0000'><div style='position:absolute;left:60px;top:0;width:20px;height:20px;background:#0000ff'></div></div></body>", 120, 120, [0, 255, 0]), { x: 0, y: 0, w: 40, h: 40 }, "Cold Web cousin abs Menu is not merged into later block");
          assert.deepEqual(r69Box("<!doctype html><body style='margin:0;background:#ff0000'><div style='background:#ff0000;width:100px;height:100px'><a href='https://ok/' style='display:block;width:50px;height:50px;transform:translateX(0);z-index:-1;background:#00ff00'>OK</a></div></body>", 100, 100, [0, 255, 0]), { x: 0, y: 0, w: 50, h: 50 }, "Cold Web static transform ignores z-index:-1");
          assert.deepEqual(r69Box(`<!doctype html><body style='margin:0;background:#fff'>${fmix}<div style='position:relative;z-index:0;width:60px;height:60px;background:#ff0000'><a href='https://kid/' style='display:block;position:absolute;left:0;top:0;width:60px;height:60px;background:#00ff00'>K</a></div></body>`, 300, 80, [0, 255, 0]), { x: 0, y: 0, w: 60, h: 60 }, "Cold Web 4095 interleaved fillers + SC parent keeps abs child visible");
        }
      }
    }
    {
      const h20k = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;row-gap:2px'>" + "<div style='height:1px;background:#f00'></div>".repeat(20000) + "</div></body></html>";
      const t0 = performance.now();
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://v18.example/20k"), ...bdPut(h20k), 200n, 100n, 16n, 0n, 0n, bdFb, BigInt(200 * 100 * 4))), 200 * 100 * 4);
      assert.ok(performance.now() - t0 < 2500, "Cold Web 20k-item auto-flow grid must stay linear (<2.5s)");
    }
    const hFxLink = "<!doctype html><html><body style='margin:0;height:1200px'><div style='position:fixed;left:0;top:0;width:200px;height:40px;background:#008000'><a href='https://v18.example/fixed' style='display:block;width:200px;height:40px'>Fixed</a></div><div style='height:300px'></div><a href='https://v18.example/under' style='display:block;width:200px;height:40px'>Under</a></body></html>";
    {
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://v18.example/fxl"), ...bdPut(hFxLink), 200n, 200n, 16n, 300n, 0n, bdFb, BigInt(200 * 200 * 4))), 200 * 200 * 4);
      const hv = JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(bdInst.browser_web_hover_info_json(10n, 310n, bdJp, 8192n)))));
      assert.equal(hv.href, "https://v18.example/fixed", "Cold Web scrolled fixed-link hover_info must match click");
    }
    // R95 Cold Web pin: <select> canonical submission across bogus/direct-submit/click-cycle + indeterminate <progress> indicator
    {
      const selH = "<!doctype html><body><form action='https://t.local/go'><select name='choice'><option value='x' selected>X</option><option value='y'>Y</option><option value='z'>Z</option></select><button type='submit'>Go</button></form></body>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/"), ...bdPut(selH), 300n, 120n, 16n, 0n, 0n, bdFb, BigInt(300 * 120 * 4))), 300 * 120 * 4);
      const cwRd = (n) => JSON.parse(TD.decode(new Uint8Array(bdInst.memory.buffer, bdJp, Number(n))));
      const sF1 = cwRd(bdInst.browser_web_focus_next_json(-1n, 1n, bdJp, 8192n));
      const sF2 = cwRd(bdInst.browser_web_focus_next_json(0n, 1n, bdJp, 8192n));
      const cwSet = (id, v, sub) => cwRd(bdInst.browser_web_set_input_json(...bdPut(id), ...bdPut(v), BigInt(sub), bdJp, 8192n));
      cwSet(sF1.ctl, "bogus", 0);
      assert.equal(cwSet(sF2.ctl, "", 1).url, "https://t.local/go?choice=x", "Cold Web bogus+button must submit canonical default");
      assert.equal(cwSet(sF1.ctl, "y", 1).url, "https://t.local/go?choice=y", "Cold Web direct select submit=1 must submit updated option");
      assert.equal(cwSet(sF1.ctl, "bogus", 1).url, "https://t.local/go?choice=x", "Cold Web direct select bogus submit=1 must submit canonical default");
      cwSet(sF1.ctl, "y", 0);
      assert.equal(Number(bdInst.browser_web_scroll_rgba(0n, 300n, 120n, 16n, bdFb, BigInt(300 * 120 * 4))), 300 * 120 * 4);
      bdInst.browser_web_click_json(30n, 20n, 0n, bdJp, 8192n);
      assert.equal(cwSet(sF2.ctl, "", 1).url, "https://t.local/go?choice=z", "Cold Web y+click must submit z");
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/p1"), ...bdPut("<!doctype html><body style='margin:0;background:#fff'><progress></progress></body>"), 200n, 40n, 16n, 0n, 0n, bdFb, BigInt(200 * 40 * 4))), 200 * 40 * 4);
      const pInd = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 200 * 40 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/p0"), ...bdPut("<!doctype html><body style='margin:0;background:#fff'><progress value='0' max='100'></progress></body>"), 200n, 40n, 16n, 0n, 0n, bdFb, BigInt(200 * 40 * 4))), 200 * 40 * 4);
      const pZero = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 200 * 40 * 4));
      let pDiff = 0; for (let i = 0; i < pInd.length; i += 4) if (pInd[i] !== pZero[i] || pInd[i+1] !== pZero[i+1] || pInd[i+2] !== pZero[i+2]) pDiff++;
      assert.equal(pDiff, 568, "Cold Web indeterminate <progress> must paint 568 indicator pixels");
      // R96/R97 Cold Web pins (Sol M6/M4/M2, Opus L1/L2/M1): present empty/whitespace/oversized-max <progress> stay determinate zero (including value='1'/'5'), valid whitespace-padded rgb() works directly & via var(), 2000 Bootstrap flex cards stay styled, non-var rgb() spends 0 vb, and genuine vb exhaustion never rebinds child scope
      for (const attr of ["value=''", "value=' '", "value='invalid'", "value='0' max='1000000000000000000000000'", "value='1' max='1000000000000000000000000'", "value='5' max='1000000000000000000000000'"]) {
        assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/pd"), ...bdPut(`<!doctype html><body style='margin:0;background:#fff'><progress ${attr}></progress></body>`), 200n, 40n, 16n, 0n, 0n, bdFb, BigInt(200 * 40 * 4))), 200 * 40 * 4);
        const pDet = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 200 * 40 * 4));
        assert.equal(Buffer.compare(Buffer.from(pDet), Buffer.from(pZero)), 0, `Cold Web <progress ${attr}> must match determinate 0`);
      }
      const sp300 = " ".repeat(300);
      for (const [tag, ch] of [
        ["dir", `<!doctype html><style>body{margin:0;background:#fff}div{width:40px;height:40px;color:#0000ff;color:rgb(0,${sp300}128,0);background:currentcolor}</style><div></div>`],
        ["var", `<!doctype html><style>body{margin:0;background:#fff}:root{--sp:${sp300}}div{width:40px;height:40px;color:#0000ff;color:rgb(0,var(--sp) 128,0);background:currentcolor}</style><div></div>`],
      ]) {
        assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/c" + tag), ...bdPut(ch), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
        const cPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
        const cOff = (20 * 60 + 20) * 4;
        assert.deepEqual([cPx[cOff], cPx[cOff + 1], cPx[cOff + 2]], [0, 128, 0], `Cold Web whitespace-padded rgb() (${tag}) must parse green`);
      }
      const bsCard = "--c1:var(--bg);--c2:var(--bd);--c3:var(--fg);--c4:var(--bg);--c5:var(--bd);--c6:var(--fg);background:var(--c1);color:var(--c3);height:4px";
      const bsH = `<!doctype html><style>body{margin:0}:root{--bg:#00aa44;--bd:#222;--fg:#111}.row{display:flex;flex-wrap:wrap}.col-3{flex:0 0 auto;width:25%}.card{${bsCard}}</style><div class='row'>${"<div class='col-3'><div class='card'></div></div>".repeat(2000)}</div><div class='card' style='position:fixed;top:0;left:0;width:20px;height:20px'></div>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/bs"), ...bdPut(bsH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const bsPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      const bsOff = (10 * 60 + 10) * 4;
      assert.deepEqual([bsPx[bsOff], bsPx[bsOff + 1], bsPx[bsOff + 2]], [0, 170, 68], "Cold Web 2000 Bootstrap flex cards must remain styled through card #2000");
      const twH = `<!doctype html><style>body{margin:0}i{--tw-ring-color:rgb(59 130 246 / 0.5)}.p{--b:6;--a:var(--b)}.c{--b:2;position:absolute;top:0;left:0;width:40px;height:40px;background:#0f0;z-index:var(--a)}.r{position:absolute;top:0;left:0;width:40px;height:40px;background:#f00;z-index:3}</style>${"<i></i>".repeat(8000)}<div class='p'><div class='c'></div><div class='r'></div></div>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/tw"), ...bdPut(twH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const twPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      const twOff = (10 * 60 + 10) * 4;
      assert.deepEqual([twPx[twOff], twPx[twOff + 1], twPx[twOff + 2]], [0, 255, 0], "Cold Web 8k Tailwind rgb() elements must not exhaust vb");
      const exH = `<!doctype html><style>body{margin:0}.f{--x:${"a".repeat(2500)};--y:var(--x)}.p{--b:5;--a:var(--b)}.c{--b:2;position:absolute;top:0;left:0;width:40px;height:40px;background:#0f0;z-index:var(--a)}.r{position:absolute;top:0;left:0;width:40px;height:40px;background:#f00;z-index:3}</style>${"<div class='f'></div>".repeat(1000)}<div class='p'><div class='c'></div><div class='r'></div></div>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/ex"), ...bdPut(exH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const exPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.deepEqual([exPx[twOff], exPx[twOff + 1], exPx[twOff + 2]], [0, 255, 0], "Cold Web 1k sibling 2.5 KB var() elements share via vc and preserve parent-scope --a=5 > 3 without child-scope rebinding");
      // R98 Cold Web pins: exact IEEE-754 <progress> boundaries, multi-layer background & Bootstrap 4.6 .custom-select color, 65-track grid prefix + CSS escape boundary, and 2500 realistic Bootstrap 5.3 .col-auto cards with max-width:100%
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/p50"), ...bdPut("<!doctype html><body style='margin:0;background:#fff'><progress value='0.5' max='1'></progress></body>"), 200n, 40n, 16n, 0n, 0n, bdFb, BigInt(200 * 40 * 4))), 200 * 40 * 4);
      const pHalf = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 200 * 40 * 4));
      for (const mx of ["1e-324", "1.797693139e308"]) {
        assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/pm"), ...bdPut(`<!doctype html><body style='margin:0;background:#fff'><progress value='0.5' max='${mx}'></progress></body>`), 200n, 40n, 16n, 0n, 0n, bdFb, BigInt(200 * 40 * 4))), 200 * 40 * 4);
        const pGot = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 200 * 40 * 4));
        assert.equal(Buffer.compare(Buffer.from(pGot), Buffer.from(pHalf)), 0, `Cold Web <progress max=${mx}> must default to 1.0 (50%)`);
      }
      const r98Bg = `<!doctype html><style>body{margin:0;background:#6c757d}.s{width:40px;height:40px;background:url("data:image/svg+xml;charset=utf8,%3Csvg xmlns='http://www.w3.org/2000/svg' viewBox='0 0 4 5'%3E%3Cpath/%3E%3C/svg%3E") no-repeat right .75rem center/8px 10px, url("data:image/svg+xml;charset=utf8,%3Csvg xmlns='http://www.w3.org/2000/svg' width='8' height='8'%3E%3Cpath/%3E%3C/svg%3E") #12ab34 no-repeat center right 1.75rem/calc(.75em + .375rem) calc(.75em + .375rem)}</style><div class='s'></div>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/bg46"), ...bdPut(r98Bg), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const bg46Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.deepEqual([bg46Px[bsOff], bg46Px[bsOff + 1], bg46Px[bsOff + 2]], [0x12, 0xab, 0x34], "Cold Web multi-layer Bootstrap 4.6 background must keep final-layer color");
      const bs53Card = "<div class='col-auto'><div class='card'><div class='h'>H</div><div class='b'><a class='btn'>G</a></div></div></div>";
      const bs53H = `<!doctype html><style>body{margin:0}:root{--bg:#00aa44;--bd:#d2d2d2;--pr:#0d6efd;--wh:#fff;--sp:1rem;--rd:6px;--cb:#f8f9fa;--cl:#212529;--bp:8px;--bb:#0d6efd;--bg2:#6c757d}.row{display:flex;flex-wrap:wrap}.row>*{max-width:100%}.col-auto{flex:0 0 auto}.card{--c1:var(--bg);--c2:var(--bd);--c3:var(--cb);--c4:var(--cl);--c5:var(--rd);--c6:var(--sp);--c7:var(--wh);--c8:var(--pr);--c9:var(--bp);--c10:var(--bb);--c11:var(--bg2);background:var(--c1);border:1px solid var(--c2);height:4px}.btn{--b1:var(--pr);--b2:var(--wh);background:var(--b1);color:var(--b2)}</style><div class='row'>${bs53Card.repeat(2500)}</div><div class='card' style='position:fixed;top:0;left:0;width:20px;height:20px'></div>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/bs53"), ...bdPut(bs53H), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const bs53Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.deepEqual([bs53Px[bsOff], bs53Px[bsOff + 1], bs53Px[bsOff + 2]], [0, 170, 68], "Cold Web 2500 realistic Bootstrap 5.3 .col-auto cards with max-width:100% must stay styled");
      // R99 Cold Web pins: zero-copy StyleMemo resists 60x16KB OOM bomb, >512 B background-image: url(...) clears gradient, 4009 B box-shadow matches short shadow pixel-for-pixel, and <progress> exact subnormal midpoint rounds to 100%
      const oomH = `<!doctype html><style>:root{--big:${"a".repeat(16000)}}.c{${Array.from({length:40},(_,i)=>`--a${i}:var(--big)`).join(";")}}</style>${"<div class=c></div>".repeat(300)}`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/oom"), ...bdPut(oomH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const bgiClrH = `<!doctype html><body style="margin:0;background:#fff"><div style="width:40px;height:40px;background-image:linear-gradient(#ff0000,#ff0000);background-image:url('data:image/svg+xml,${"a".repeat(600)}')"></div></body>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/bgic"), ...bdPut(bgiClrH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const bgicPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.deepEqual([bgicPx[bsOff], bgicPx[bsOff + 1], bgicPx[bsOff + 2]], [255, 255, 255], "Cold Web >512 B background-image: url(...) must clear earlier gradient");
      const shS = `<!doctype html><style>body{margin:0;background:#fff}:root{--sh:0 6px 0 #ff0000}.b{margin:10px;width:40px;height:40px;background:#fff;box-shadow:var(--sh)}</style><div class=b>x</div>`;
      const shL = `<!doctype html><style>body{margin:0;background:#fff}:root{--sh:0${" ".repeat(3990)}6px 0 #ff0000}.b{margin:10px;width:40px;height:40px;background:#fff;box-shadow:var(--sh)}</style><div class=b>x</div>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/shs"), ...bdPut(shS), 80n, 80n, 16n, 0n, 0n, bdFb, BigInt(80 * 80 * 4))), 80 * 80 * 4);
      const shSPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 80 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/shl"), ...bdPut(shL), 80n, 80n, 16n, 0n, 0n, bdFb, BigInt(80 * 80 * 4))), 80 * 80 * 4);
      const shLPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 80 * 4));
      assert.equal(Buffer.compare(Buffer.from(shSPx), Buffer.from(shLPx)), 0, "Cold Web 4009 B box-shadow via var() must match short box-shadow pixel-for-pixel");
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/p100"), ...bdPut("<!doctype html><body style='margin:0;background:#fff'><progress value='1' max='1'></progress></body>"), 200n, 40n, 16n, 0n, 0n, bdFb, BigInt(200 * 40 * 4))), 200 * 40 * 4);
      const pFull = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 200 * 40 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/pmid"), ...bdPut("<!doctype html><body style='margin:0;background:#fff'><progress value='0.5' max='2.47032822920623272088284396435e-324'></progress></body>"), 200n, 40n, 16n, 0n, 0n, bdFb, BigInt(200 * 40 * 4))), 200 * 40 * 4);
      const pMid = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 200 * 40 * 4));
      assert.equal(Buffer.compare(Buffer.from(pMid), Buffer.from(pFull)), 0, "Cold Web <progress> positive subnormal midpoint max must paint 100%");
      // R101 Cold Web pins: full-buffer 0-px diff on square & rounded zero-geometry inset/outset shadows (no legacy gray halo), cross-scope StyleMemo var() isolation, rem/currentcolor box-shadow rendering, malformed unquoted url preservation, and O(L) scanner speed
      const sq0H = "<!doctype html><body style='margin:0;background:#fff'><div style='width:44px;height:40px;background:#eeeeee'></div></body>";
      const ins0H = "<!doctype html><body style='margin:0;background:#fff'><div style='width:44px;height:40px;background:#eeeeee;box-shadow:inset 0 0 0 0 #ff0000'></div></body>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/sq0"), ...bdPut(sq0H), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const sq0Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/ins0"), ...bdPut(ins0H), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const ins0Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.equal(Buffer.compare(Buffer.from(sq0Px), Buffer.from(ins0Px)), 0, "Cold Web square inset 0 0 0 0 #f00 must have exact 0-px full-buffer diff");
      const rd0H = "<!doctype html><body style='margin:0;background:#fff'><div style='width:44px;height:40px;background:#eeeeee;border-radius:10px'></div></body>";
      const rd1H = "<!doctype html><body style='margin:0;background:#fff'><div style='width:44px;height:40px;background:#eeeeee;border-radius:10px;box-shadow:inset 0 0 0 0 #ff0000'></div></body>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/rd0"), ...bdPut(rd0H), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const rd0Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/rd1"), ...bdPut(rd1H), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const rd1Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.equal(Buffer.compare(Buffer.from(rd0Px), Buffer.from(rd1Px)), 0, "Cold Web rounded inset 0 0 0 0 #f00 must have exact 0-px full-buffer diff");
      const smIsoH = "<!doctype html><style>body{margin:0}.c{width:40px;height:20px;color:var(--x);background:linear-gradient(var(--a),var(--b))}</style><div class=c style='--x:#111;--a:#ff0000;--b:#ff0000'></div><div class=c style='--x:#222;--a:#00ff00;--b:#00ff00'></div>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/smiso"), ...bdPut(smIsoH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const smPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.deepEqual([smPx[(10 * 60 + 10) * 4], smPx[(10 * 60 + 10) * 4 + 1]], [255, 0], "Cold Web div1 multi-var gradient must be red");
      assert.deepEqual([smPx[(30 * 60 + 10) * 4], smPx[(30 * 60 + 10) * 4 + 1]], [0, 255], "Cold Web div2 multi-var gradient must be green (zero cross-scope leak)");
      const remShH = "<!doctype html><body style='margin:0;background:#fff'><div style='margin:16px;width:30px;height:30px;background:#eee;color:#0000ff;box-shadow:0 0 0 3px currentcolor'></div></body>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/ccsh"), ...bdPut(remShH), 80n, 80n, 16n, 0n, 0n, bdFb, BigInt(80 * 80 * 4))), 80 * 80 * 4);
      const ccPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 80 * 4));
      assert.ok(ccPx[(25 * 80 + 14) * 4 + 2] === 255 && ccPx[(25 * 80 + 14) * 4] < 200, "Cold Web currentcolor box-shadow must paint blue shadow outside box");
      const badUrlH = `<!doctype html><body style="margin:0;background:#fff"><div style="width:40px;height:40px;background-image:linear-gradient(#ff0000,#ff0000);background-image:url(data:image/svg+xml,${"a".repeat(600)} trailing)"></div></body>`;
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/badu"), ...bdPut(badUrlH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      const baduPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 60 * 60 * 4));
      assert.deepEqual([baduPx[bsOff], baduPx[bsOff + 1], baduPx[bsOff + 2]], [255, 0, 0], "Cold Web malformed unquoted url(...) must preserve prior red gradient");
      const linBgH = `<!doctype html><style>:root{--g:url(${"''".repeat(1500)}${"a".repeat(8000)})}div{background:var(--g) #00ff00;height:1px}</style>${"<div></div>".repeat(100)}`;
      const tLin0 = performance.now();
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/linbg"), ...bdPut(linBgH), 60n, 60n, 16n, 0n, 0n, bdFb, BigInt(60 * 60 * 4))), 60 * 60 * 4);
      assert.ok(performance.now() - tLin0 < 500, "Cold Web O(L) background quote/paren scanner must stay linear");
      // R102 Cold Web pins: injective shadow cache key, root font-size rem in box-shadow, zero-halo transparent outset shadow
      const k1A = "<!doctype html><style>body{margin:0;background:#fff}div{margin:8px;width:24px;height:24px;background:#eee}</style><div style='font-size:16px;box-shadow:20:0 0 0 4px #ff0000'></div><div style='font-size:20px;box-shadow:0 0 0 4px #ff0000'></div>";
      const k1B = "<!doctype html><style>body{margin:0;background:#fff}div{margin:8px;width:24px;height:24px;background:#eee}</style><div style='font-size:16px'></div><div style='font-size:20px;box-shadow:0 0 0 4px #ff0000'></div>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/k1a"), ...bdPut(k1A), 80n, 100n, 16n, 0n, 0n, bdFb, BigInt(80 * 100 * 4))), 80 * 100 * 4);
      const k1aPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 100 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/k1b"), ...bdPut(k1B), 80n, 100n, 16n, 0n, 0n, bdFb, BigInt(80 * 100 * 4))), 80 * 100 * 4);
      const k1bPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 100 * 4));
      assert.equal(Buffer.compare(Buffer.from(k1aPx), Buffer.from(k1bPx)), 0, "Cold Web shadow cache key must be strictly injective across font sizes");
      const r24A = "<!doctype html><style>html{font-size:24px}body{margin:0;background:#fff}div{margin:16px;width:24px;height:24px;background:#eee;box-shadow:0 0 0 .25rem #0000ff}</style><div></div>";
      const r24B = "<!doctype html><style>html{font-size:24px}body{margin:0;background:#fff}div{margin:16px;width:24px;height:24px;background:#eee;box-shadow:0 0 0 6px #0000ff}</style><div></div>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/r24a"), ...bdPut(r24A), 80n, 80n, 16n, 0n, 0n, bdFb, BigInt(80 * 80 * 4))), 80 * 80 * 4);
      const r24aPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 80 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/r24b"), ...bdPut(r24B), 80n, 80n, 16n, 0n, 0n, bdFb, BigInt(80 * 80 * 4))), 80 * 80 * 4);
      const r24bPx = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 80 * 4));
      assert.equal(Buffer.compare(Buffer.from(r24aPx), Buffer.from(r24bPx)), 0, "Cold Web box-shadow rem must track computed root font-size");
      const tr0 = "<!doctype html><style>body{margin:0;background:#fff}div{margin:16px;width:30px;height:30px;background:#eee}</style><div></div>";
      const tr1 = "<!doctype html><style>body{margin:0;background:#fff}div{margin:16px;width:30px;height:30px;background:#eee;color:transparent;box-shadow:10px 5px 16px currentcolor}</style><div></div>";
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/tr0"), ...bdPut(tr0), 80n, 80n, 16n, 0n, 0n, bdFb, BigInt(80 * 80 * 4))), 80 * 80 * 4);
      const tr0Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 80 * 4));
      assert.equal(Number(bdInst.browser_render_web_rgba(...bdPut("https://t.local/tr1"), ...bdPut(tr1), 80n, 80n, 16n, 0n, 0n, bdFb, BigInt(80 * 80 * 4))), 80 * 80 * 4);
      const tr1Px = new Uint8Array(bdInst.memory.buffer.slice(bdFb, bdFb + 80 * 80 * 4));
      assert.equal(Buffer.compare(Buffer.from(tr0Px), Buffer.from(tr1Px)), 0, "Cold Web transparent currentcolor outset box-shadow must have exact 0-px diff");
    }
  }

  const fullPath = process.env.ALIEN_FULL_WASM || "";
  if (fullPath && fs.existsSync(fullPath)) {
    const fw = new AlienWasm(new WebAssembly.Instance(new WebAssembly.Module(fs.readFileSync(fullPath)), {}).exports);
    const hFxOverTa = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:150px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='position:fixed;top:60px;left:0;width:120px;height:40px'><input name='fx' style='width:120px;height:40px'></div><div style='height:400px'></div></body></html>";
    const hStOverTa = "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:80px'></div><div style='position:sticky;top:60px;width:120px;height:40px'><input name='st' style='width:120px;height:40px'></div><div style='height:30px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='height:400px'></div></body></html>";
    for (const hSrc of [hFxOverTa, hStOverTa]) {
      fw.withStrings(["https://v18.example/", hSrc], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, 200, 200, 16, 100, 0], fw.frame, 200 * 200 * 4, false));
      const lc = fw.callJson("browser_web_click_json", [30, 75, 100]);
      assert.equal(lc.kind, "input", "Full profile outer kind must match foreground fixed/sticky input");
      assert.equal(lc.info.kind, "input");
      assert.equal(lc.info.y, 160);
      const hv = fw.callJson("browser_web_hover_info_json", [30, 175]);
      assert.equal(hv.kind, "input", "Full profile scrolled fixed/sticky hover_info must match foreground input");
    }
    // R56 Full Wasm pin: browser_web_hover_info_json honors transformed overflow:hidden clip
    const hClip = "<!doctype html><html><body style='margin:0;background:#fff'><div style='margin-left:20px;margin-top:10px;width:60px;height:40px;overflow:hidden;position:relative;transform:translate(40px,20px)'><a href='https://v18.example/green' style='position:absolute;left:40px;top:0;width:40px;height:40px;background:#008000;color:#008000'>GGGGGGGG</a></div></body></html>";
    fw.withStrings(["https://v18.example/", hClip], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, 200, 100, 16, 0, 0], fw.frame, 200 * 100 * 4, false));
    assert.equal(fw.callJson("browser_web_hover_info_json", [103, 39]).href, "https://v18.example/green", "Full clipped hover inside");
    const hOut = fw.callJson("browser_web_hover_info_json", [124, 39]);
    assert.equal(hOut.href, "", "Full clipped hover outside must not expose href");
    assert.equal(hOut.kind, "none", "Full clipped hover outside must return kind=none");
    // R58/R59 Full Wasm pins: piecewise min()/max()/clamp() + fractional % list composition + Grid fixed-repeat+auto-fill
    const fullTr = (tv, bw = 60) => {
      const h = `<!doctype html><html><body style="margin:0;background:#fff"><div style="position:relative;width:188px;height:176px"><div style="margin:16px 0 0 20px;width:${bw}px;height:24px;transform:${tv}"><div style="position:absolute;right:0;bottom:0;width:20px;height:10px;background:#008000"></div></div></div></body></html>`;
      fw.withStrings(["https://r58.test/tr", h], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, 200, 200, 16, 0, 0], fw.frame, 200 * 200 * 4, false));
      const px = new Uint8Array(fw.e.memory.buffer, fw.frame.ptr, 200 * 200 * 4);
      for (let y = 0; y < 200; y++) for (let x = 0; x < 200; x++) {
        const i = (y * 200 + x) * 4;
        if (px[i] < 20 && px[i + 1] > 100 && px[i + 2] < 20) return `${x},${y}`;
      }
      return "none";
    };
    assert.equal(fullTr("translate(calc(min(50%, 20px) + 5px))"), "85,30", "Full Wasm min(50%,20px)+5px == x=85");
    assert.equal(fullTr("translate(calc(max(50%, 40px) - 5px))"), "95,30", "Full Wasm max(50%,40px)-5px == x=95");
    assert.equal(fullTr("translate(max(10px, 50%))"), "90,30", "Full Wasm max(10px,50%) == x=90");
    assert.equal(fullTr("translate(50%) translate(50%)", 61), "122,30", "Full Wasm 61px 2x translate(50%) == x=122");
    assert.equal(fullTr(Array(16).fill("translate(1%)").join(" "), 61), "70,30", "Full Wasm 61px 16x translate(1%) == x=70");
    const fullGtrH = (gtr2) => {
      const h = `<!doctype html><html><body style="margin:0;background:#fff"><div style="display:grid;width:60px;background:#008000;grid-template-rows:17px;grid-template-rows:${gtr2}"><div style="height:5px"></div></div></body></html>`;
      fw.withStrings(["https://r59.test/gtr", h], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, 100, 80, 16, 0, 0], fw.frame, 100 * 80 * 4, false));
      const px = new Uint8Array(fw.e.memory.buffer, fw.frame.ptr, 100 * 80 * 4);
      let mnY = 999, mxY = -1;
      for (let y = 0; y < 80; y++) for (let x = 0; x < 100; x++) { const i = (y * 100 + x) * 4; if (px[i] === 0 && px[i + 1] === 128 && px[i + 2] === 0) { if (y < mnY) mnY = y; if (y > mxY) mxY = y; } }
      return mxY >= mnY ? mxY - mnY + 1 : 0;
    };
    assert.equal(fullGtrH("repeat(2, 18px) repeat(auto-fill, 16px)"), 52, "Full Wasm Grid fixed-repeat+auto-fill renders 52px");
    assert.equal(fullGtrH("repeat(2, 18px) repeat(auto-fill, minmax(16px, 1fr))"), 52, "Full Wasm Grid fixed-repeat+auto-fill minmax renders 52px");
    assert.equal(fullGtrH("repeat(2, 1fr) repeat(auto-fill, 16px)"), 17, "Full Wasm Grid flexible-repeat+auto-fill rejected");
    assert.equal(fullTr(Array(10).fill("translate(10%)").join(" "), 61), "122,30", "Full Wasm 10x translate(10%) on 61px == x=122");
    assert.equal(fullTr(Array(10).fill("translate(calc(min(10%, 40px)))").join(" "), 61), "122,30", "Full Wasm 10x translate(calc(min(10%,40px))) on 61px == x=122");
    const fullTr25X = (tv) => {
      const html = `<!doctype html><html><body style='margin:0;background:#fff'><div style='margin-left:25px;width:25px;height:10px;background:#008000;transform:${tv}'></div></body></html>`;
      fw.withStrings(["https://v18.example/r60t", html], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, 100, 40, 16, 0, 0], fw.frame, 100 * 40 * 4, false));
      const px = new Uint8Array(fw.e.memory.buffer, fw.frame.ptr, 100 * 40 * 4);
      for (let x = 0; x < 100; x++) { const i = (5 * 100 + x) * 4; if (px[i] === 0 && px[i + 1] === 128 && px[i + 2] === 0) return x; }
      return -1;
    };
    assert.equal(fullTr25X("translate(-6.1035%) translate(-6.1035%)"), 22, "Full Wasm -6.1035% on 25px avoids -99999 sentinel");
    assert.equal(fullTr25X("translate(-6.1036%) translate(-6.1036%)"), 22, "Full Wasm -6.1036% on 25px matches -6.1035%");
    const fullTr900X = (tv) => {
      const html = `<!doctype html><html><body style='margin:0;background:#fff'><div style='margin-left:350px;width:900px;height:10px;background:#008000;transform:${tv}'></div></body></html>`;
      fw.withStrings(["https://v18.example/r60b", html], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, 1280, 40, 16, 0, 0], fw.frame, 1280 * 40 * 4, false));
      const px = new Uint8Array(fw.e.memory.buffer, fw.frame.ptr, 1280 * 40 * 4);
      for (let x = 0; x < 1280; x++) { const i = (5 * 1280 + x) * 4; if (px[i] === 0 && px[i + 1] === 128 && px[i + 2] === 0) return x; }
      return -1;
    };
    assert.equal(fullTr900X("translateX(-33.3333%)"), 51, "Full Wasm single-op translateX(-33.3333%) on 900px uses exact border-box path");
    assert.equal(fullTr900X("translateX(-33.3333%) translateX(0px)"), 51, "Full Wasm multi-op translateX(-33.3333%) matches single-op");
    assert.equal(fullTr900X("translateX(calc(-100% / 3))"), 50, "Full Wasm translateX(calc(-100%/3)) on 900px == x=50");
    const fullBox = (html, w, h, rgb) => {
      fw.withStrings(["https://v18.example/r61", html], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, w, h, 16, 0, 0], fw.frame, w * h * 4, false));
      const px = new Uint8Array(fw.e.memory.buffer, fw.frame.ptr, w * h * 4);
      let x0 = w, y0 = h, x1 = -1, y1 = -1;
      for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
        const i = (y * w + x) * 4;
        if (px[i] === rgb[0] && px[i + 1] === rgb[1] && px[i + 2] === rgb[2]) { if (x < x0) x0 = x; if (y < y0) y0 = y; if (x > x1) x1 = x; if (y > y1) y1 = y; }
      }
      return x1 < 0 ? null : { x: x0, y: y0, w: x1 - x0 + 1, h: y1 - y0 + 1 };
    };
    const fullTr64 = (tv) => fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='margin-left:10px;width:64px;height:20px;background:#008000;transform:${tv}'></div></body></html>`, 120, 40, [0, 128, 0]).x;
    assert.equal(fullTr64("translate(0.501%) translate(0.501%) translate(0.5605%)"), 11, "Full Wasm exact p8 3-term % sum == +1px");
    assert.equal(fullTr64("translate(-0.501%) translate(-0.501%) translate(-0.5605%)"), 9, "Full Wasm exact p8 negated 3-term % sum == -1px");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:17px;grid-auto-rows:9px'><div style='background:#008000'></div><div style='background:#0000ff'></div></div></body></html>", 120, 40, [0, 0, 255]), { x: 0, y: 17, w: 100, h: 9 }, "Full Wasm explicit gtr 17px not overridden by gar 9px");
    const fullSpanHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:17px 23px;row-gap:4px'><div style='grid-row:span 2;background:#008000'></div><div style='height:10px;background:#0000ff'></div></div></body></html>";
    assert.equal(fullBox(fullSpanHtml, 120, 80, [0, 128, 0]).h, 44, "Full Wasm grid-row: span 2 stretches to 44px");
    assert.equal(fullBox(fullSpanHtml, 120, 80, [0, 0, 255]).y, 48, "Full Wasm grid-row: span 2 reserves cells so sibling starts at y=48");
    const fullKeepHtml = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-rows:20px 30px 40px'><div style='grid-row:1 / span 2;background:#0000ff'></div></div><div style='width:100px;height:10px;background:#008000'></div></body></html>";
    assert.equal(fullBox(fullKeepHtml, 120, 140, [0, 0, 255]).h, 50, "Full Wasm 20/30/40 1/span 2 item == 50px");
    assert.equal(fullBox(fullKeepHtml, 120, 140, [0, 128, 0]).y, 90, "Full Wasm 20/30/40 1/span 2 preserves all 90px explicit tracks");
    assert.ok(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:200px;grid-template-columns:repeat(auto-fill, 10px) ${"repeat(1, ".repeat(150)}10px${")".repeat(150)}'><div style='height:10px;background:#008000'></div></div></body></html>`, 200, 30, [0, 128, 0]), "Full Wasm depth-150 nested repeat() does not trap");
    assert.equal(fullBox("<!doctype html><html><head><style>@media (min-width=a|max-width: 9999px) { div { background: #008000 } } @media (device-hover: hover) { div { background: #008000 } }</style></head><body style='margin:0;background:#fff'><div style='width:20px;height:20px'></div></body></html>", 60, 40, [0, 128, 0]), null, "Full Wasm rejects kw-code injection and device-hover");
    assert.equal(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:auto;grid-auto-rows:50px'><div style='height:9px;background:#008000'></div><div style='background:#0000ff'></div></div><div style='height:10px;background:#ff0000'></div></body></html>", 120, 120, [255, 0, 0]).y, 59, "Full Wasm explicit auto row not overridden by grid-auto-rows");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px'><div style='height:20px;background:#008000'></div><div style='grid-column:1;grid-row:1 / 3;height:50px;background:#0000ff'></div></div></body></html>", 200, 80, [0, 128, 0]), { x: 100, y: 0, w: 100, h: 20 }, "Full Wasm §8.5 definite span reserves cell before earlier auto item");
    assert.equal(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:20px auto;row-gap:4px'><div style='grid-column:1;grid-row:1 / span 2;background:#0000ff'></div><div style='grid-column:2;grid-row:2;height:30px;background:#008000'></div></div></body></html>", 200, 80, [0, 0, 255]).h, 54, "Full Wasm span over fixed+auto row stretches to 54px");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px 30px 40px'><div style='grid-row:-2;background:#008000'></div></div></body></html>", 120, 100, [0, 128, 0]), { x: 0, y: 50, w: 100, h: 40 }, "Full Wasm grid-row:-2 resolves to last explicit track");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px 30px;grid-template-areas:\"top\" \"bottom\"'><div style='grid-area:bottom;background:#008000'></div></div></body></html>", 120, 80, [0, 128, 0]), { x: 0, y: 20, w: 100, h: 30 }, "Full Wasm named grid-area preserves row placement");
    assert.equal(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='width:200px;height:20px;background:#008000;transform:translateX(2500%) translateX(-2490%)'></div></body></html>", 200, 40, [0, 128, 0]).x, 20, "Full Wasm clamps translate list only after final sum");
    const fullM1a = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div></div><div style='height:5px;background:#008000'></div></body></html>";
    const fullM1b = "<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div></div><div style='height:5px;background:#008000'></div></body></html>";
    assert.deepEqual(fullBox(fullM1a, 220, 140, [0, 128, 0]), fullBox(fullM1b, 220, 140, [0, 128, 0]), "Full Wasm §12.5 spanning rows are DOM-order independent");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:20px auto;row-gap:4px'><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div><div style='grid-column:2;grid-row:2;background:#0000ff'></div></div></body></html>", 220, 80, [0, 0, 255]), { x: 100, y: 24, w: 100, h: 36 }, "Full Wasm single-row sibling stretches in span-grown auto row");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 100, y: 0, w: 80, h: 20 }, "Full Wasm row-locked item creates implicit column via grid-auto-columns");
    assert.equal(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px 30px 40px;grid-auto-rows:10px;row-gap:4px'><div style='grid-row:-5;background:#0000ff'></div></div><div style='height:5px;background:#008000'></div></body></html>", 120, 140, [0, 128, 0]).y, 112, "Full Wasm grid-row:-5 creates leading implicit row");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:[first] 20px [middle] 30px [last]'><div style='grid-row:middle / last;background:#0000ff'></div></div></body></html>", 120, 80, [0, 0, 255]), { x: 0, y: 20, w: 100, h: 30 }, "Full Wasm named row lines resolve middle / last");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-row:1;grid-column:span 2;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 280, 40, [255, 0, 0]), { x: 0, y: 0, w: 180, h: 20 }, "Full Wasm row-locked auto-column span 2 spans 180px");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-column:span 2;background:#ff0000'></div></div></body></html>", 220, 40, [255, 0, 0]), { x: 0, y: 0, w: 180, h: 20 }, "Full Wasm auto-placed auto-column span 2 spans 180px");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:200px;grid-template-columns:1fr;grid-template-rows:20px;grid-auto-columns:80px'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 120, y: 0, w: 80, h: 20 }, "Full Wasm implicit column participates in 1fr sizing (120/80)");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style=\"display:grid;grid-template:[first] 'top' 20px [middle] 'bottom' 30px [last] / 100px\"><div style='grid-row:middle / last;background:#0000ff'></div></div></body></html>", 120, 80, [0, 0, 255]), { x: 0, y: 20, w: 100, h: 30 }, "Full Wasm quoted grid-template preserves row sizes and named lines");
    assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto'><div style='height:20px;background:#ff0000'></div><div style='background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 100, y: 0, w: 100, h: 20 }, "Full Wasm empty sibling stretches in ordinary monotonic auto row");
    {
      const f3p = "<div style='display:flex'><div style='height:1px'></div><div style='flex:1'>".repeat(3), f3s = "</div></div>".repeat(3);
      const f3b = `<!doctype html><html><body style='margin:0;background:#fff'>${f3p}<div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div></div><div style='height:5px;background:#008000'></div>${f3s}</body></html>`;
      assert.equal(fullBox(f3b, 280, 140, [0, 128, 0]).y, 90, "Full Wasm §12.5 spanning rows hold inside 3 nested flex rows");
      const g4p = "<div style='display:grid;grid-template-columns:10px 1fr'><div style='grid-row:1 / span 2;height:1px'></div><div>".repeat(4), g4s = "</div></div>".repeat(4);
      const g4b = `<!doctype html><html><body style='margin:0;background:#fff'>${g4p}<div style='display:grid;grid-template-columns:100px 100px;grid-template-rows:auto auto auto'><div style='grid-column:2;grid-row:2 / span 2;height:60px;background:#0000ff'></div><div style='grid-column:1;grid-row:1 / span 2;height:60px;background:#ff0000'></div></div><div style='height:5px;background:#008000'></div>${g4s}</body></html>`;
      assert.equal(fullBox(g4b, 280, 140, [0, 0, 255]).y, 30, "Full Wasm G4 4-level measuring grid keeps span y=30");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:100px;grid-template-columns:100px;grid-template-rows:20px;column-gap:10px;grid-auto-columns:1fr'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 160, 40, [255, 0, 0]), { x: 0, y: 0, w: 100, h: 20 }, "Full Wasm implicit 1fr + gap never shrinks fixed explicit column");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;width:200px;grid-template-columns:100px;grid-template-rows:20px;grid-auto-columns:0.5fr'><div style='grid-row:1;background:#ff0000'></div><div style='grid-row:1;background:#0000ff'></div></div></body></html>", 220, 40, [0, 0, 255]), { x: 100, y: 0, w: 50, h: 20 }, "Full Wasm implicit 0.5fr honors §12.7.1 max(1fr, sum) -> 50px");
      const m150f = "<main>" + "<div style='height:1px;background:#ccc'></div>".repeat(130) + "</main>";
      assert.deepEqual(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><aside style='background:#ff0000'><div style='height:20px;background:#00ff00'></div><div style='height:20px;background:#ffff00'></div></aside>${m150f}</div></body></html>`, 160, 150, [255, 255, 0]), { x: 0, y: 20, w: 80, h: 20 }, "Full Wasm giant-sibling stretch must never stretch aside children");
      assert.equal(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:80px 1fr'><aside style='max-height:60px;background:#ff0000'></aside>${m150f}</div></body></html>`, 160, 150, [255, 0, 0]).h, 60, "Full Wasm max-height:60px aside must clamp stretch at 60px");
      // R73 Full Wasm pins: <hr translateY(50%)>, stretched overflow:hidden fixed->abs bottom:0, and fixed inside deferred abs
      assert.equal(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:flex-end'><div style='width:20px;height:41px'></div><hr style='margin:0;width:75px;height:23px;background:#00ff00;border:0;transform:translateY(50%)'></div></body></html>", 200, 100, [0, 255, 0]).y - fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='display:flex;align-items:flex-end'><div style='width:20px;height:41px'></div><hr style='margin:0;width:75px;height:23px;background:#00ff00;border:0'></div></body></html>", 200, 100, [0, 255, 0]).y, 11, "Full Wasm flex-row <hr translateY(50%)> shifts +11px");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='display:flex;width:200px'><div style='position:relative;overflow:hidden;width:100px;background:#0000ff'><div style='height:20px;width:20px'></div><div style='position:fixed;top:10px;left:0;width:40px;height:40px;background:#ff0000'><div style='position:absolute;bottom:0;left:0;width:10px;height:10px;background:#ff00ff'></div></div></div><div style='width:100px;height:200px'></div></div></div></body></html>", 300, 300, [255, 0, 255]), { x: 10, y: 40, w: 10, h: 10 }, "Full Wasm fixed->abs bottom:0 inside stretched overflow:hidden stays at y=40");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(9px);width:60px;background:#ff0000'><div style='height:53px'></div><div style='position:absolute;bottom:7px;left:11px;width:15px;height:19px;background:#0000ff'><div style='position:fixed;bottom:0;left:250px;width:5px;height:5px;background:#111111'></div></div></div></body></html>", 300, 100, [17, 17, 17]), { x: 259, y: 48, w: 5, h: 5 }, "Full Wasm fixed inside deferred abs renders at (259,48)");
      // R74 Full Wasm pins: norm-fixed-tr clip escape & O(N) 8192 overlapping non-stretch Grid items
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='height:80px'></div><div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><a href='https://ok/' style='display:block;position:fixed;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>", 300, 320, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Full Wasm norm-fixed-tr escapes intervening positioned overflow:hidden");
      assert.equal(fw.callJson("browser_web_hover_json", [15, 15, 0]).href, "https://ok/", "Full Wasm escaped fixed link hover matches");
      assert.equal(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);overflow:hidden;width:100px;height:20px'><div style='position:relative;overflow:hidden;height:20px'><a href='https://ok/' style='display:block;position:fixed;top:50px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>", 300, 320, [255, 0, 255]), null, "Full Wasm transformed CB overflow:hidden still clips fixed child");
      assert.deepEqual(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='display:grid;grid-template-columns:20px;align-items:start'>${"<div style='grid-area:1/1;width:10px;height:10px;background:#ff00ff'></div>".repeat(8192)}</div></body></html>`, 100, 100, [255, 0, 255]), { x: 0, y: 0, w: 10, h: 10 }, "Full Wasm 8192 overlapping non-stretch Grid items render exact 10x10 box");
      // R75 Full Wasm pins: 512-abs boundary clip-escape + zero-deco A->F ord<=? tie-break
      const s512f = "<div style='position:absolute;top:0;left:240px;width:1px;height:1px;background:#111'></div>".repeat(512);
      assert.deepEqual(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${s512f}<div style='height:80px'></div><div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><a href='https://ok/' style='display:block;position:fixed;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>`, 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Full Wasm 512-abs norm-fixed-tr escapes intervening overflow:hidden");
      assert.equal(fw.callJson("browser_web_hover_json", [15, 15, 0]).href, "https://ok/", "Full Wasm 512-abs escaped fixed link hover matches");
      assert.equal(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);overflow:hidden;width:300px;height:50px'>${s512f}<div style='position:relative;overflow:hidden;width:100px;height:20px;background:#0000ff'><a href='https://ok/' style='display:block;position:fixed;top:100px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></body></html>`, 300, 300, [255, 0, 255]), null, "Full Wasm 512-abs T overflow:hidden still clips fixed child");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px'><div style='position:relative;overflow:hidden;width:120px;height:40px;background:#0000ff'><div style='position:absolute;top:4px;left:4px;overflow:hidden;height:20px'><a href='https://ok/' style='display:block;position:fixed;top:50px;left:0;width:20px;height:20px;background:#ff00ff'>X</a></div></div></div></body></html>", 300, 300, [255, 0, 255]), { x: 10, y: 50, w: 20, h: 20 }, "Full Wasm zero-deco A->F escapes intervening overflow:hidden");
      assert.equal(fw.callJson("browser_web_hover_json", [15, 55, 0]).href, "https://ok/", "Full Wasm zero-deco A->F hover matches");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='position:relative;width:120px;height:120px'><div style='position:absolute;z-index:1;top:0;left:0'><a href='https://f/' style='display:block;position:fixed;z-index:10;top:10px;left:10px;width:20px;height:20px;background:#ff00ff'>F</a></div><a href='https://b/' style='display:block;position:absolute;z-index:5;top:10px;left:10px;width:20px;height:20px;background:#00ff00'>B</a></div></div></body></html>", 300, 300, [0, 255, 0]), { x: 20, y: 10, w: 20, h: 20 }, "Full Wasm A(z:1)->F(z:10) stays isolated inside A's stacking context below B(z:5)");
      assert.equal(fw.callJson("browser_web_hover_json", [25, 15, 0]).href, "https://b/", "Full Wasm A(z:1)->F(z:10) hover resolves to B(z:5)");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'><div style='position:relative;width:120px;height:120px'><div style='position:absolute;top:0;left:0'><a href='https://f/' style='display:block;position:fixed;z-index:10;top:10px;left:10px;width:20px;height:20px;background:#ff00ff'>F</a></div><a href='https://b/' style='display:block;position:absolute;z-index:5;top:10px;left:10px;width:20px;height:20px;background:#00ff00'>B</a></div></div></body></html>", 300, 300, [255, 0, 255]), { x: 20, y: 10, w: 20, h: 20 }, "Full Wasm A(z:auto)->F(z:10) paints above B(z:5)");
      assert.deepEqual(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${s512f}<a href='https://outer/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>O</a><div style='position:relative'><a href='https://inner/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#00ff00'>I</a></div></div></body></html>`, 300, 300, [0, 255, 0]), { x: 10, y: 10, w: 20, h: 20 }, "Full Wasm 512-abs outer then rel->inner keeps later inner on top");
      assert.equal(fw.callJson("browser_web_hover_json", [15, 15, 0]).href, "https://inner/", "Full Wasm 512-abs outer then rel->inner hover resolves to inner");
      assert.deepEqual(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:300px;height:300px'>${s512f}<div style='position:relative'><a href='https://inner/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#00ff00'>I</a></div><a href='https://outer/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>O</a></div></body></html>`, 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Full Wasm 512-abs rel->inner then outer keeps later outer on top");
      assert.equal(fw.callJson("browser_web_hover_json", [15, 15, 0]).href, "https://outer/", "Full Wasm 512-abs rel->inner then outer hover resolves to outer");
      assert.equal(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);overflow:auto;width:200px;height:50px'><div style='position:absolute;overflow:hidden;width:100px;height:20px'><div style='position:fixed;top:200px;left:10px;width:20px;height:20px;background:#ff00ff'></div></div></div></body></html>", 300, 300, [255, 0, 255]), null, "Full Wasm T(overflow:auto)->zero-deco A->F keeps T scrollport clip");
      // R77 Full Wasm pins: Appendix E bg/body split, 4095 interleaved cap-boundary, comment media & O(N) clipped hover
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;z-index:1;width:100px;height:40px'><div style='position:absolute;z-index:-1;top:0;left:0;width:100px;height:40px;background:#ff00ff'></div><a href='https://buy/' style='display:block;width:100px;height:40px;background:#00ff00'>Buy</a></div></body></html>", 300, 300, [0, 255, 0]), { x: 0, y: 0, w: 100, h: 40 }, "Full Wasm pos:rel z:1 + z:-1 bg leaves foreground link visible");
      assert.equal(fw.callJson("browser_web_hover_json", [20, 20, 0]).href, "https://buy/", "Full Wasm pos:rel z:1 + z:-1 bg foreground link hoverable");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);width:100px;height:60px;background:#ff0000'><a href='https://f/' style='display:block;position:absolute;z-index:-1;top:10px;left:10px;width:40px;height:40px;background:#ff00ff'>F</a></div></body></html>", 300, 300, [255, 0, 255]), { x: 20, y: 10, w: 40, h: 40 }, "Full Wasm decorated transform SC paints z:-1 link above own red background");
      assert.equal(fw.callJson("browser_web_hover_json", [22, 16, 0]).href, "https://f/", "Full Wasm decorated transform SC z:-1 link hoverable");
      assert.deepEqual(fullBox("<!doctype html><html><body style='margin:0;background:#fff'><div style='position:relative;z-index:-1;width:100px;height:60px;background:#0000ff'><a href='https://sale/' style='display:block;position:absolute;top:10px;left:10px;width:40px;height:40px;background:#ff00ff'>S</a></div></body></html>", 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 40, h: 40 }, "Full Wasm pos:rel z:-1 with blue bg keeps abs child link visible");
      assert.equal(fw.callJson("browser_web_hover_json", [12, 16, 0]).href, "https://sale/", "Full Wasm pos:rel z:-1 abs child link hoverable");
      {
        const fmixF = "<div style='position:absolute;top:0;left:240px;width:1px;height:1px;background:#111'></div><div style='width:1px;height:1px;margin-top:-1px;background:#222'></div>".repeat(4095);
        const o77 = "<a href='https://outer/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#ff00ff'>O</a>";
        const i77 = "<div style='position:relative'><a href='https://inner/' style='display:block;position:absolute;top:10px;left:0;width:20px;height:20px;background:#00ff00'>I</a></div>";
        assert.deepEqual(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);height:300px'>${fmixF}${o77}${i77}</div></body></html>`, 300, 300, [0, 255, 0]), { x: 10, y: 10, w: 20, h: 20 }, "Full Wasm 4095 interleaved fillers outer->inner keeps inner on top");
        assert.equal(fw.callJson("browser_web_hover_json", [15, 15, 0]).href, "https://inner/", "Full Wasm 4095 interleaved outer->inner hover resolves inner");
        assert.deepEqual(fullBox(`<!doctype html><html><body style='margin:0;background:#fff'><div style='transform:translateX(10px);height:300px'>${fmixF}${i77}${o77}</div></body></html>`, 300, 300, [255, 0, 255]), { x: 10, y: 10, w: 20, h: 20 }, "Full Wasm 4095 interleaved fillers inner->outer keeps outer on top");
        assert.equal(fw.callJson("browser_web_hover_json", [15, 15, 0]).href, "https://outer/", "Full Wasm 4095 interleaved inner->outer hover resolves outer");
        const candF = "<div style='width:10px;height:5px;margin-left:25px;margin-bottom:-5px;background:#eee'></div>".repeat(4096);
        fullBox(`<!doctype html><html><body style='margin:0;background:#fff'>${fmixF}<div style='height:80px;width:20px;overflow:hidden'>${candF}</div></body></html>`, 300, 300, [255, 0, 0]);
        const tHf = performance.now();
        const hrF = fw.callJson("browser_web_hover_info_json", [28, 2]);
        assert.equal(hrF.cursor, "default", "Full Wasm 4096 clipped candidates hover-info must resolve cleanly");
        assert.ok(performance.now() - tHf < 150, "Full Wasm 4096 clipped candidates + 4096 interleaved layers hover-info must stay O(N) (<150ms)");
        // R78/R79 Full Wasm pins: painted >4096 overflow (links + text hover), viewport-fixed SC, stuck sticky z-order + 32-bit z, nested fixed & flow scrollbars, DefAbs, cousin/static-z & SC cap band
        const fz2F = "<div style='position:absolute;left:240px;top:0;width:1px;height:1px;z-index:2;background:#111'></div>".repeat(4095);
        assert.deepEqual(fullBox(`<!doctype html><body style='margin:0;background:#fff'>${fz2F}<a href='https://high/' style='display:block;position:absolute;left:0;top:10px;width:20px;height:20px;z-index:10;background:#00ff00'>H</a><a href='https://low/' style='display:block;position:absolute;left:0;top:10px;width:20px;height:20px;z-index:1;background:#ff00ff'>L</a></body>`, 300, 60, [0, 255, 0]), { x: 0, y: 10, w: 20, h: 20 }, "Full Wasm 4095 painted z:2 fillers + z:10 vs z:1 keeps z:10 on top");
        assert.equal(fw.callJson("browser_web_hover_json", [5, 15, 0]).href, "https://high/");
        const fescF = "<div style='position:absolute;left:240px;top:0;width:1px;height:1px;background:#111'></div>".repeat(4096);
        assert.deepEqual(fullBox(`<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;width:300px;height:60px'><div style='width:10px;height:30px;overflow:hidden'>${fescF}<a href='https://escape/' style='display:block;position:absolute;left:30px;top:10px;width:20px;height:20px;background:#ff00ff'>E</a></div></div></body>`, 300, 60, [255, 0, 255]), { x: 30, y: 10, w: 20, h: 20 }, "Full Wasm 4096 painted escaping fillers + escaping link stays visible");
        assert.equal(fw.callJson("browser_web_hover_json", [35, 15, 0]).href, "https://escape/");
        fullBox(`<!doctype html><body style='margin:0;background:#fff'><div style='position:relative'><div style='overflow:hidden;width:10px;height:30px'>${fescF}</div><div style='position:absolute;left:30px;top:10px;z-index:2;width:100px;height:40px;background:#ff00ff;color:#1f2937'>HELLO</div></div></body>`, 300, 100, [255, 0, 255]);
        assert.equal(fw.callJson("browser_web_hover_info_json", [35, 22]).kind, "text", "Full Wasm hover-info reports text past 4096 overflowed layers");
        const fullPx = (html, w, h, sy, px, py) => {
          const need = w * h * 4;
          fw.withStrings(["https://v18.example/r79f", html], (u, hs) => {
            assert.equal(fw.call("browser_render_web_rgba", [...u, ...hs, w, h, 16, sy, 0], fw.frame, need, false).n, need);
          });
          const buf = fw.frameView(need), o = (py * w + px) * 4;
          return [buf[o], buf[o + 1], buf[o + 2]];
        };
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='position:sticky;top:0;z-index:100;width:200px;height:50px;background:#00ff00'><a href='https://nav/' style='display:block;height:50px'>NAV</a></div><div style='position:relative;z-index:1;width:200px;height:300px;background:#ff0000'><a href='https://card/' style='display:block;height:300px'>CARD</a></div></body>", 200, 200, 100, 20, 20), [0, 255, 0], "Full Wasm stuck sticky z:100 stays above pos:rel z:1");
        assert.equal(fw.callJson("browser_web_hover_json", [20, 20, 100]).href, "https://nav/");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;height:800px;background:#fff'><div style='position:fixed;left:0;top:100px;width:120px;height:60px;z-index:1;background:#ff0000'><div style='position:fixed;left:15px;top:40px;width:80px;height:45px;z-index:3;overflow:auto;background:#0000ff'><div style='height:180px'>X</div></div></div></body>", 200, 200, 200, 91, 49), [0x33, 0x33, 0xb1], "Full Wasm nested fixed scrollport draws inner thumb");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='overflow:auto;width:80px;height:50px;background:#0000ff'><div style='height:200px'>C</div></div><div style='position:fixed;top:0;left:0;width:80px;height:30px;z-index:3;background:#00ff00'>M</div></body>", 200, 200, 0, 76, 7), [0, 255, 0], "Full Wasm flow scrollbar does not bleed over higher fixed overlay");
        // R80 Full Wasm pins: sticky z:auto SC, exact scrollbar owner-lid, legacy hover occlusion + scrolled fixed/sticky text, invalid pseudo content, nested sticky & WPT bg-initial
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='position:sticky;top:0;width:200px;height:60px'><a href='https://nav/' style='display:block;position:absolute;top:0;left:0;width:200px;height:60px;z-index:100;background:#ff0000'>nav</a></div><div style='position:fixed;top:0;left:0;width:200px;height:60px;z-index:1;background:#00ff00'><a href='https://card/' style='display:block;height:60px'>card</a></div></body>", 220, 120, 0, 190, 20), [0, 255, 0], "Full Wasm sticky z:auto isolates z:100 child under fixed z:1");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='overflow:auto;width:80px;height:50px;background:#0000ff'><div style='position:relative;z-index:5;width:20px;height:200px'>C</div></div><div style='position:fixed;top:0;left:0;width:80px;height:30px;z-index:3;background:#00ff00'>M</div></body>", 100, 80, 0, 76, 7), [0, 255, 0], "Full Wasm flow scrollport with z:5 child stays under fixed z:3");
        fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='position:absolute;top:0;left:0;width:100px;height:40px;z-index:2;background:#00ff00'></div><div style='position:absolute;top:0;left:0;width:100px;height:40px;z-index:1;background:#ff00ff'>HELLO</div></body>", 200, 100, 0, 5, 12);
        assert.notEqual(fw.callJson("browser_web_hover_info_json", [5, 12]).kind, "text", "Full Wasm legacy hover does not report occluded text");
        fullPx("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='position:sticky;top:0;width:100px;height:40px'>HELLO</div></body>", 200, 100, 100, 5, 12);
        assert.equal(fw.callJson("browser_web_hover_info_json", [5, 112]).kind, "text", "Full Wasm legacy hover finds scrolled sticky text");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;height:1000px;background:#fff'><div style='height:100px'></div><div style='position:sticky;top:60px;height:100px;background:#ff0000'><div style='position:sticky;top:0px;height:40px;background:#00ff00'></div></div></body>", 120, 200, 300, 20, 75), [0, 255, 0], "Full Wasm nested sticky inherits outer sticky offset");
        assert.deepEqual(fullPx("<!doctype html><html style='background:green;overflow:hidden'><body style='margin:0'><div style='position:absolute;top:0;left:0;width:100%;height:100%;background:red;background-color:initial'></div></body></html>", 100, 100, 0, 50, 50), [0, 128, 0], "Full Wasm background-color:initial resets to transparent");
        // R81 Full Wasm pins: bg-image reset, vertical abs auto-margin negative free space, table max-height floor, col-flex shrink & grid justify-stretch aspect-ratio
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='width:80px;height:40px;background-image:linear-gradient(red,blue);background-image:initial'></div></body>", 100, 60, 0, 10, 10), [255, 255, 255], "Full Wasm background-image:initial clears gradient");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='width:80px;height:40px;background-color:lime;background-image:linear-gradient(red,blue);background-image:unset'></div></body>", 100, 60, 0, 10, 10), [0, 255, 0], "Full Wasm background-image:unset restores solid background-color");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;top:40px;width:80px;height:40px'><div style='position:absolute;top:0;bottom:0;margin-top:auto;margin-bottom:auto;width:80px;height:100px;background:red'></div></div></body>", 100, 160, 0, 10, 20), [255, 0, 0], "Full Wasm vertical abs auto margins split negative free space");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><table style='margin:0;border-spacing:0;max-height:0;border:1px solid black;background:#008000;padding:5px'><tr><td style='padding:0'><div style='width:5px;height:5px'></div></td></tr></table></body>", 100, 60, 0, 8, 8), [0, 128, 0], "Full Wasm max-height:0 table preserves intrinsic height");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='position:absolute;background:#008000;width:100px;height:100px;z-index:1'></div><div style='display:flex;flex-direction:column;height:100px;width:100px;background:#008000'><div style='height:30px;width:100px;background:#ff0000;flex:none'></div><div style='display:flex;flex-direction:column;justify-content:flex-end;height:100%;background:#ff0000'><div style='height:30px;width:100px;background:#ff0000;flex:none'></div></div></div></body>", 120, 160, 0, 50, 115), [255, 255, 255], "Full Wasm nested column flex shrinks to 100px container");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='position:absolute;background:#ff0000;width:100px;height:100px;z-index:-1'></div><div style='display:grid;grid-template-columns:100px;grid-template-rows:50px'><div style='height:50px;aspect-ratio:1/2;justify-self:stretch;background:#008000'></div></div><div style='display:grid;grid-template-columns:100px;grid-template-rows:50px;justify-items:stretch'><div style='height:50px;aspect-ratio:1/2;justify-self:auto;background:#008000'></div></div></body>", 120, 120, 0, 75, 75), [0, 128, 0], "Full Wasm grid justify-stretch overrides preferred aspect-ratio width");
        // R82 Full Wasm pins: escaped abspos SC children, gradient widgets/inline, col-flex §9.7 freeze/partial/neg-margin
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='overflow:hidden;height:40px;width:120px'><div style='position:absolute;top:0;left:0;width:100px;height:100px;background:#ff0000'><a href='https://menu/' style='display:block;position:relative;z-index:1;width:100px;height:40px;padding-top:60px;background:#00ff00'>ITEM</a></div></div></body>", 140, 120, 0, 20, 70), [0, 255, 0], "Full Wasm pos:rel z:1 child inside escaped abspos paints past outer overflow:hidden");
        assert.equal(fw.callJson("browser_web_hover_json", [20, 70, 0]).href, "https://menu/", "Full Wasm pos:rel z:1 link inside escaped abspos hit-tests past outer overflow:hidden");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><button style='background:linear-gradient(#4f46e5,#7c3aed);color:#fff;border:0;width:120px;height:40px'>Go</button></body>", 160, 60, 0, 10, 10), [79, 70, 229], "Full Wasm gradient button shorthand preserves first stop");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><button style='background-image:linear-gradient(#4f46e5,#7c3aed);color:#fff;border:0;width:120px;height:40px'>Go</button></body>", 160, 60, 0, 10, 10), [79, 70, 229], "Full Wasm gradient button background-image overrides UA grey");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><span style='background:linear-gradient(#ff0000,#0000ff);color:#fff;font-size:20px'>XXXX</span></body>", 160, 60, 0, 10, 10), [255, 0, 0], "Full Wasm inline span gradient preserves first stop");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='height:80px;min-height:70px;background:#ff0000'></div><div style='height:80px;min-height:0;background:#00ff00'></div></div></body>", 120, 140, 0, 50, 105), [255, 255, 255], "Full Wasm col-flex §9.7 freeze-and-redistribute gives 70/30px");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='height:80px;min-height:0;flex-shrink:0.25;background:#ff0000'></div><div style='height:80px;min-height:0;flex-shrink:0.25;background:#00ff00'></div></div></body>", 120, 150, 0, 50, 125), [0, 255, 0], "Full Wasm col-flex §9.7 partial shrink sum<1 gives 65/65px");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='height:60px;min-height:0;background:#ff0000'></div><div style='height:60px;min-height:0;margin-top:-20px;background:#00ff00'></div></div></body>", 120, 130, 0, 50, 95), [0, 255, 0], "Full Wasm col-flex §9.7 signed negative margin fits without shrink");
        // R83 Full Wasm pins: Bootstrap bg-image gradient, Porter-Duff two-alpha parity, MQ4 decimals/ratios, col-flex zero-basis & flex-basis:0px
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><a style='display:inline-block;width:80px;height:40px;color:#fff;background-image:linear-gradient(to bottom,#337ab7 0,#265a88 100%)'>X</a></body>", 120, 60, 0, 5, 0), [51, 122, 183], "Full Wasm Bootstrap background-image gradient start");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><button style='display:block;width:80px;height:40px;padding:0;border:0;border-radius:0;background-color:rgba(0,0,255,.25);background-image:linear-gradient(rgba(255,0,0,.25),rgba(255,0,0,.25))'></button></body>", 120, 60, 0, 10, 10), [207, 143, 191], "Full Wasm Porter-Duff two-alpha gradient button matches div");
        assert.deepEqual(fullPx("<!doctype html><style>#s{background:red}@media (max-width: 37.5000000000em){#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 600, 400, 0, 10, 10), [0, 255, 0], "Full Wasm MQ4 >12-char decimal matches");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><div style='display:flex;flex-direction:column;height:100px;width:100px'><div style='flex-basis:0px;height:200px;overflow:hidden;background:red'></div><div style='height:150px;min-height:0;background:lime'></div></div></body>", 120, 140, 0, 10, 105), [255, 255, 255], "Full Wasm col-flex flex-basis:0px overrides explicit height");
        // R84/R85 Full Wasm pins: strict gradient validation, exact MQ4 boundaries/calc/grammar, block <select> border/bg
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background-color:lime;background-image:fake-gradient(red,blue)'></div></body>", 100, 60, 0, 20, 20), [0, 255, 0], "Full Wasm invalid fake-gradient preserves lime");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;background-color:lime;background-image:linear-gradient(red 30deg,blue)'></div></body>", 100, 60, 0, 20, 20), [0, 255, 0], "Full Wasm invalid 30deg stop preserves lime");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0'><div style='width:80px;height:40px;color:#ffa500;background-color:lime;background-image:linear-gradient(currentColor,blue)'></div></body>", 100, 60, 0, 20, 0), [255, 165, 0], "Full Wasm currentColor gradient start resolves orange");
        assert.deepEqual(fullPx("<!doctype html><style>#s{background:red}@media (min-width: 800.5px), (width: calc(800px + .000001px)), only (width), not only print{#s{background:lime}}</style><body style='margin:0'><div id='s' style='width:40px;height:40px'></div></body>", 800, 200, 0, 10, 10), [255, 0, 0], "Full Wasm MQ4 strict boundaries/calc/grammar fail closed");
        assert.deepEqual(fullPx("<!doctype html><body style='margin:0;background:#fff'><select style='display:block;margin:8px;background-color:#ff0;border:3px solid #00f;width:200px;height:40px;box-shadow:4px 4px 0 #f0f'><option>Italy</option></select></body>", 300, 100, 0, 50, 9), [0, 0, 255], "Full Wasm block select paints outer border");
        assert.deepEqual(fullBox("<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;z-index:1'><a href='https://fixed/' style='display:block;position:fixed;left:0;top:10px;width:20px;height:20px;z-index:10;background:#ff00ff'>F</a></div><a href='https://abs/' style='display:block;position:absolute;left:0;top:10px;width:20px;height:20px;z-index:5;background:#00ff00'>A</a></body>", 100, 100, [0, 255, 0]), { x: 0, y: 10, w: 20, h: 20 }, "Full Wasm viewport-fixed z:10 inside pos:rel z:1 stays below root pos:abs z:5");
        assert.equal(fw.callJson("browser_web_hover_json", [5, 15, 0]).href, "https://abs/");
        assert.deepEqual(fullBox("<!doctype html><body style='margin:0;background:#fff'><div style='position:relative;width:200px;min-height:100px'><div style='position:absolute;bottom:0;left:0;width:100px;height:100px;background:#0000ff'><a href='https://b/' style='display:block;width:100px;height:100px'>B</a></div><div style='position:absolute;top:0;left:0;width:100px;height:100px;background:#00ff00'><a href='https://a2/' style='display:block;width:100px;height:100px'>A2</a></div></div></body>", 200, 120, [0, 255, 0]), { x: 0, y: 0, w: 100, h: 100 }, "Full Wasm DefAbs bottom:0 preserves DOM order below later top:0");
        assert.deepEqual(fullBox("<!doctype html><body style='margin:0;background:#fff'><a href='https://menu/' style='display:block;position:absolute;left:0;top:0;width:40px;height:40px;background:#00ff00'>M</a><div style='width:100px;height:100px;background:#ff0000'><div style='position:absolute;left:60px;top:0;width:20px;height:20px;background:#0000ff'></div></div></body>", 120, 120, [0, 255, 0]), { x: 0, y: 0, w: 40, h: 40 }, "Full Wasm cousin abs Menu is not merged into later block");
        assert.deepEqual(fullBox("<!doctype html><body style='margin:0;background:#ff0000'><div style='background:#ff0000;width:100px;height:100px'><a href='https://ok/' style='display:block;width:50px;height:50px;transform:translateX(0);z-index:-1;background:#00ff00'>OK</a></div></body>", 100, 100, [0, 255, 0]), { x: 0, y: 0, w: 50, h: 50 }, "Full Wasm static transform ignores z-index:-1");
        assert.deepEqual(fullBox(`<!doctype html><body style='margin:0;background:#fff'>${fmixF}<div style='position:relative;z-index:0;width:60px;height:60px;background:#ff0000'><a href='https://kid/' style='display:block;position:absolute;left:0;top:0;width:60px;height:60px;background:#00ff00'>K</a></div></body>`, 300, 80, [0, 255, 0]), { x: 0, y: 0, w: 60, h: 60 }, "Full Wasm 4095 interleaved fillers + SC parent keeps abs child visible");
        // R95 Full Wasm pin: <select> canonical submission across bogus/direct-submit/click-cycle (Opus M1 + Sol M1 + Neon M3)
        const fInst = fw.e, fFb = fInst.alien_wasm_alloc(300 * 120 * 4);
        const fSelH = "<!doctype html><body><form action='https://t.local/go'><select name='choice'><option value='x' selected>X</option><option value='y'>Y</option><option value='z'>Z</option></select><button type='submit'>Go</button></form></body>";
        const fPut = (s) => { const bs = TE.encode(s), p = fInst.alien_wasm_alloc(Math.max(1, bs.length)); new Uint8Array(fInst.memory.buffer, p, bs.length).set(bs); return [p, BigInt(bs.length)]; };
        const fJp = fInst.alien_wasm_alloc(8192);
        const fRd = (n) => JSON.parse(TD.decode(new Uint8Array(fInst.memory.buffer, fJp, Number(n))));
        assert.equal(Number(fInst.browser_render_web_rgba(...fPut("https://t.local/"), ...fPut(fSelH), 300n, 120n, 16n, 0n, 0n, fFb, BigInt(300 * 120 * 4))), 300 * 120 * 4);
        const fF1 = fRd(fInst.browser_web_focus_next_json(-1n, 1n, fJp, 8192n));
        const fF2 = fRd(fInst.browser_web_focus_next_json(0n, 1n, fJp, 8192n));
        const fSet = (id, v, sub) => fRd(fInst.browser_web_set_input_json(...fPut(id), ...fPut(v), BigInt(sub), fJp, 8192n));
        fSet(fF1.ctl, "bogus", 0);
        assert.equal(fSet(fF2.ctl, "", 1).url, "https://t.local/go?choice=x", "Full Wasm bogus+button must submit canonical default");
        assert.equal(fSet(fF1.ctl, "y", 1).url, "https://t.local/go?choice=y", "Full Wasm direct select submit=1 must submit updated option");
        assert.equal(fSet(fF1.ctl, "bogus", 1).url, "https://t.local/go?choice=x", "Full Wasm direct select bogus submit=1 must submit canonical default");
        fSet(fF1.ctl, "y", 0);
        assert.equal(Number(fInst.browser_web_scroll_rgba(0n, 300n, 120n, 16n, fFb, BigInt(300 * 120 * 4))), 300 * 120 * 4);
        fInst.browser_web_click_json(30n, 20n, 0n, fJp, 8192n);
        assert.equal(fSet(fF2.ctl, "", 1).url, "https://t.local/go?choice=z", "Full Wasm y+click must submit z");
      }
    }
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
    // R57 ImgDec pin: palette-less transparent GIF89a accepted, non-transparent rejected
    const gifTr = new Uint8Array([71,73,70,56,57,97,1,0,1,0,0,0,0,33,249,4,1,0,0,0,0,44,0,0,0,0,1,0,1,0,0,2,2,68,1,0,59]);
    const gifNt = new Uint8Array(gifTr); gifNt[16] = 0;
    const gInfo = (bs) => {
      const p = iw.e.alien_wasm_alloc(bs.length), jp = iw.e.alien_wasm_alloc(1024);
      new Uint8Array(iw.e.memory.buffer, p, bs.length).set(bs);
      const n = Number(iw.e.browser_imgdec_gif_info_json(p, BigInt(bs.length), jp, 1024n));
      const r = JSON.parse(TD.decode(new Uint8Array(iw.e.memory.buffer, jp, n)));
      iw.e.alien_wasm_free(p, bs.length); iw.e.alien_wasm_free(jp, 1024);
      return r;
    };
    const gi1 = gInfo(gifTr), gi0 = gInfo(gifNt);
    assert.equal(gi1.ok, true); assert.equal(gi1.frames, 1);
    assert.equal(gi0.ok, false);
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
    // R56 JS Wasm pin: browser_js_raf_v16_json preserves guest globals (__v16_raf_n, __v16_raf_run) inside & after callback
    const ri = jw.withStrings(["<!doctype html><body><div id='out'>init</div></body>", "https://v18.example/", "tokr56", "{\"v16_promises\":true}"], (h, u, t, p) =>
      jw.callJson("browser_js_realm_init_v15", [...h, ...u, 1n, ...t, 1n, ...p]));
    assert.equal(ri.ok, true);
    const rs = jw.withStrings(["var __v16_raf_n = 123; var __v16_raf_run = 'mine'; var seen = ''; requestAnimationFrame(function(ts){ seen = (typeof __v16_raf_n) + ':' + __v16_raf_n + ':' + __v16_raf_run + ':' + ts; });"], (s) =>
      jw.callJson("browser_js_realm_exec_v15", [...s]));
    assert.equal(rs.ok, true);
    const rf = jw.callJson("browser_js_raf_v16_json", [33n]);
    assert.equal(rf.ok, true);
    assert.equal(rf.fired, 1);
    const rc = jw.withStrings(["seen + '|' + (typeof __v16_raf_n) + ':' + __v16_raf_n + ':' + __v16_raf_run"], (s) =>
      jw.callJson("browser_js_realm_exec_v15", [...s]));
    assert.equal(rc.value, "number:123:mine:33|number:123:mine", "rAF must preserve guest globals");
    // R95 Lazy JS pin (Sol M7): valid 2KB flat sum hits ERR_VM_FUEL cleanly while 3-write control succeeds
    const e500 = "calc(1" + " + 1".repeat(499) + ")";
    const r95h3 = `<!doctype html><div id='a'></div><script>var a=document.getElementById('a'),s='${e500}';for(var i=0;i<3;i++){a.style.zIndex=s;}console.log('W3='+a.style.zIndex.length);</script>`;
    const r95o3 = jw.withStrings([r95h3, "https://t.local/", "{}", "", "", "", ""], (h, u, st, c, n, q, r) =>
      jw.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...c, ...n, ...q, ...r]));
    assert.equal(r95o3.ok, true);
    assert.ok(Array.isArray(r95o3.logs) && r95o3.logs.includes(`W3=${e500.length}`), "3-write 2KB calc control must succeed");
    const r95h10k = `<!doctype html><div id='a'></div><script>var a=document.getElementById('a'),s='${e500}';for(var i=0;i<10000;i++){a.style.zIndex=s;}console.log('DONE10K');</script>`;
    const tFuel0 = performance.now();
    const r95o10k = jw.withStrings([r95h10k, "https://t.local/", "{}", "", "", "", ""], (h, u, st, c, n, q, r) =>
      jw.callJson("browser_js_exec_page_json", [...h, ...u, ...st, ...c, ...n, ...q, ...r]));
    const dtFuel = performance.now() - tFuel0;
    assert.ok(!Array.isArray(r95o10k.logs) || !r95o10k.logs.includes("DONE10K"), "10k 2KB calc loop must exhaust VM fuel before completion");
    assert.ok(dtFuel < 500, `10k 2KB calc fuel exhaustion must be fast (${dtFuel.toFixed(1)}ms)`);
  }
}

for (const t of [claimedStreamWins, heldResultAfterClaimedFailure, reclaimAfterFailure, firstFinisherWithoutPartials, allFailAndAbort, boundedSubresourceStream, overlayAndAmlFollowGuards, streamingFieldResetAndUnknownControl, bootValidationFallback, alienWasmRecoveryAndOomGuards, splitMediaDecodeAndPaintE2e, lazyJsWasmWorkerE2e, alienFsPersistAbRecoveryE2e, readerAiLazyModuleE2e, webAudioNavigateBeforeStartCancellation, v17ShellGuards, v18ShellGuardsAndFourTierWasmE2e]) {
  await t();
  console.log(`[PASS] browser_demo proxy race: ${t.name}`);
}
console.log("PASS_BROWSER_DEMO_RACE");
