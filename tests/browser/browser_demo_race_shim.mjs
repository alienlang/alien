// tests/browser/browser_demo_race_shim.mjs -- Thin Node V8 Wasm/DOM host shim for tests/browser/test_browser_demo_race.aln.
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import { pathToFileURL } from "node:url";
import { isDeepStrictEqual } from "node:util";
import * as demo from "../../examples/alien_browser/web/browser_demo.mjs";

const TE = new TextEncoder(), TD = new TextDecoder();
const tick = () => new Promise((r) => setTimeout(r, 0));
const trySync = (fn) => { try { return { ok: true, v: fn() }; } catch (e) { return { ok: false, err: String(e?.message || e), name: e?.name || "" }; } };
const tryAsync = async (fn) => { try { return { ok: true, v: await fn() }; } catch (e) { return { ok: false, err: String(e?.message || e), name: e?.name || "" }; } };

const [, , webPath, imgdecPath, mediaPath, fullPath, jsPath] = process.argv;

function scripted(names) {
  const ctl = {}, attempts = names.map((name) => ({ name }));
  const start = (a, signal, emit) => new Promise((resolve, reject) => {
    ctl[a.name] = { partial: (html) => emit && emit({ html, via: a.name }), ok: resolve, fail: reject, signal };
  });
  return { attempts, start, ctl };
}

function colorBounds(buf, w, h, r, g, b) {
  let count = 0, minX = w, maxX = -1, minY = h, maxY = -1;
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const o = (y * w + x) * 4;
    if (buf[o] === r && buf[o + 1] === g && buf[o + 2] === b) {
      count++;
      if (x < minX) minX = x; if (x > maxX) maxX = x;
      if (y < minY) minY = y; if (y > maxY) maxY = y;
    }
  }
  return count ? { c: count, x: minX, y: minY, w: maxX - minX + 1, h: maxY - minY + 1, maxY } : { c: 0, x: -1, y: -1, w: 0, h: 0, maxY: -1 };
}

async function runProxyAndShellGuards() {
  const [s1, s2, s3, s4, s5a, s5b] = [scripted(["raw", "jina"]), scripted(["raw", "jina"]), scripted(["raw", "jina"]), scripted(["raw", "jina"]), scripted(["raw", "jina"]), scripted(["raw", "jina"])];
  const shown1 = [], p1 = demo.raceProxyAttempts(s1.attempts, s1.start, (i) => shown1.push(i.via), null);
  s1.ctl.raw.partial("<p>raw"); s1.ctl.jina.partial("reader"); s1.ctl.jina.ok({ html: "r", via: "jina" }); await tick(); s1.ctl.raw.ok({ html: "<p>raw</p>", via: "raw" }); const r1 = await p1;
  const p2 = demo.raceProxyAttempts(s2.attempts, s2.start, () => {}, null);
  s2.ctl.raw.partial("<p>p"); s2.ctl.jina.ok({ html: "r", via: "jina" }); await tick(); s2.ctl.raw.fail(new Error("stream reset")); const r2 = await p2;
  const shown3 = [], p3 = demo.raceProxyAttempts(s3.attempts, s3.start, (i) => shown3.push(i.via), null);
  s3.ctl.raw.partial("<p>p"); s3.ctl.raw.fail(new Error("stream reset")); await tick(); s3.ctl.jina.partial("rp"); s3.ctl.jina.ok({ html: "r", via: "jina" }); const r3 = await p3;
  const p4 = demo.raceProxyAttempts(s4.attempts, s4.start, () => {}, null);
  s4.ctl.jina.ok({ via: "jina" }); s4.ctl.raw.ok({ via: "raw" }); const r4 = await p4;
  const p5a = demo.raceProxyAttempts(s5a.attempts, s5a.start, () => {}, null, new Error("direct blocked"));
  s5a.ctl.raw.fail(new Error("raw 429")); s5a.ctl.jina.fail(new Error("reader timeout")); const r5a = await tryAsync(() => p5a);
  const ac = new AbortController(), p5b = demo.raceProxyAttempts(s5b.attempts, s5b.start, () => {}, ac.signal); ac.abort(); const r5b = await tryAsync(() => p5b);

  const u8 = (n, v = 1) => new Uint8Array(n).fill(v);
  const mkResp = (chunks, { inf = false, cb = 65536 } = {}) => {
    const st = { pulls: 0, canceled: false }; let i = 0;
    const body = new ReadableStream({
      pull(ctl) { st.pulls++; if (inf) { ctl.enqueue(new Uint8Array(cb).fill(65)); return; } if (i < chunks.length) ctl.enqueue(chunks[i++]); else ctl.close(); },
      cancel() { st.canceled = true; },
    }, { highWaterMark: 0 });
    return { resp: { body, arrayBuffer: async () => { throw new Error("arrayBuffer must not be used"); } }, st };
  };
  const b1 = mkResp([u8(10, 1), u8(20, 2), u8(30, 3)]), o1 = await demo.readBoundedBytes(b1.resp, 60);
  const b2 = mkResp([u8(40), u8(40), u8(40)]), o2 = await tryAsync(() => demo.readBoundedBytes(b2.resp, 60));
  const b3 = mkResp([], { inf: true }), o3 = await tryAsync(() => demo.readBoundedBytes(b3.resp, 1024 * 1024));
  const b4 = mkResp([]), o4 = await tryAsync(() => demo.readBoundedBytes(b4.resp, 10));
  const o5 = await tryAsync(() => demo.readBoundedBytes({ body: null, arrayBuffer: async () => new ArrayBuffer(11) }, 10));

  const el = { value: "hunter2-SECRET" };
  const st = { renderedSrc: "<form><input name='user'><input type='password' name='pw'></form>", field: { ctl: "n:1:798", kind: "password", el }, formVals: { "n:1:778": "alice" } };
  const closes = [];
  const closeFn = (commit) => { closes.push(commit); if (!commit || st.field.kind === "password") st.field.el.value = ""; st.field = null; };
  const rfSame = demo.resetFieldForNewHtml(st, st.renderedSrc, closeFn);
  const rfSameInfo = { closes: closes.length, ctl: st.field?.ctl, v: st.formVals["n:1:778"] };
  const finalHtml = "<head><script src='/app.js'></script></head>" + st.renderedSrc;
  const rfNew = demo.resetFieldForNewHtml(st, finalHtml, closeFn);
  const rfNewInfo = { closes: [...closes], fieldNull: st.field === null, elVal: el.value, fvLen: Object.keys(st.formVals).length, srcEq: st.renderedSrc === finalHtml };

  const boot = {
    corrupt: (await demo.tryCompileAndValidateWebWasm(new Uint8Array([0, 1, 2, 3]))) === null,
    empty: (await demo.tryCompileAndValidateWebWasm(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]), demo.REQUIRED_WEB_EXPORTS)) === null,
    imp: (await demo.tryCompileAndValidateWebWasm(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 1, 4, 1, 96, 0, 0, 2, 7, 1, 1, 101, 1, 102, 0, 0]), [])) === null,
  };
  return {
    race: {
      r1Via: r1.via, shown1, r1Aborted: s1.ctl.jina.signal.aborted && s1.ctl.raw.signal.aborted,
      r2Via: r2.via, r3Via: r3.via, shown3, r4Via: r4.via, r5a, r5b, r5bAborted: s5b.ctl.raw.signal.aborted && s5b.ctl.jina.signal.aborted,
    },
    stream: {
      o1Len: o1.length, o1Pts: [o1[0], o1[10], o1[59]], b1Can: b1.st.canceled,
      o2, b2Can: b2.st.canceled, b2Pulls: b2.st.pulls, o3, b3Can: b3.st.canceled, b3Pulls: b3.st.pulls, o4, o5,
    },
    overlay: [
      demo.hasLiveFrame(true, { kind: "html" }, { frame: { ptr: 4096 } }),
      demo.hasLiveFrame(true, { kind: "html" }, { frame: { ptr: 0 } }),
      demo.hasLiveFrame(true, { kind: "html" }, { framePtr: 4096 }),
      demo.hasLiveFrame(false, { kind: "html" }, { frame: { ptr: 4096 } }),
      demo.hasLiveFrame(true, null, { frame: { ptr: 4096 } }),
    ],
    follow: [
      demo.resolveFollowHref("aml://home", "https://evil.example/p"),
      demo.resolveFollowHref("AML://HOME", "https://evil.example/p"),
      demo.resolveFollowHref("aml://html-js-demo", "http://evil.example/p"),
      demo.resolveFollowHref("aml://html-js-demo", "aml://home"),
      demo.resolveFollowHref("/next", "https://ok.example/a"),
    ],
    fieldReset: {
      rfSame, rfSameInfo, rfNew, rfNewInfo,
      unk: [
        demo.isUnknownControlReply({ ok: false, error: "unknown control" }),
        demo.isUnknownControlReply({ ok: true, action: "update" }),
        demo.isUnknownControlReply({ ok: false, error: "form action blocked by URL policy" }),
        demo.isUnknownControlReply(null),
      ],
      rekey1: demo.rekeyFormValsForGen({ "n:13:798": "alice", "n:13:804": "1", "__details:n:13:808": "open", "p:13:810": "secret", pw: "spoof" }, 15),
      rekey2: demo.rekeyFormValsForGen({ "n:2:10": "x" }, 1),
      rekey3: demo.rekeyFormValsForGen({ "n:2:10": "x" }, -1),
      rekey4: demo.rekeyFormValsForGen({ "n:2:10": "x" }, null),
    },
    boot, ...await runPureHostGuards(),
  };
}

async function runPureHostGuards() {
  const freed = []; let resetCalls = 0, nextPtr = 64;
  const mockMem = new WebAssembly.Memory({ initial: 1 });
  const trapWasm = new demo.AlienWasm({
    memory: mockMem, alien_wasm_alloc: (n) => { const p = nextPtr; nextPtr += Math.max(16, n); return p; },
    alien_wasm_free: (p, n) => freed.push([p, n]), alien_wasm_reset: () => { resetCalls++; }, boom_fn: () => { throw new Error("wasm trap"); },
  });
  const trapRes = trapWasm.withStrings(["hello"], (s) => trapWasm.call("boom_fn", s, trapWasm.json, 1024, false));
  let fatalMsg = null, fnCalled = false;
  const oomWasm = new demo.AlienWasm({ memory: mockMem, alien_wasm_alloc: () => 0, alien_wasm_free() {}, alien_wasm_reset() {}, test_fn: () => { fnCalled = true; return 0n; } });
  oomWasm.onFatal = (m) => { fatalMsg = m; };
  const oomRes = oomWasm.call("test_fn", [], oomWasm.json, 1024, false);

  let started = 0, closed = 0, resolveResume;
  const S = { navSeq: 1, audioGen: 1, audio: { buf: { rate: 48000, channels: [new Float32Array(64)], frames: 64 }, ctx: null } };
  const fakeCtx = { state: "suspended", resume: () => new Promise((r) => { resolveResume = r; }), createBuffer: () => ({ copyToChannel() {} }), createBufferSource: () => ({ connect() {}, start() { started++; }, stop() {}, disconnect() {} }), close: () => { closed++; } };
  const playChecked = async (ev) => {
    if (ev && ev.isTrusted === false) return "blocked-untrusted";
    const n0 = S.navSeq, g0 = S.audioGen; S.audio.ctx = fakeCtx; await fakeCtx.resume();
    if (S.navSeq !== n0 || S.audioGen !== g0 || !S.audio.buf || !S.audio.ctx) return "cancelled";
    fakeCtx.createBufferSource().start(0); return "started";
  };
  const auUntrusted = await playChecked({ isTrusted: false });
  const pend = playChecked({ isTrusted: true });
  S.navSeq++; S.audioGen++; S.audio.buf = null; fakeCtx.close(); S.audio.ctx = null; resolveResume();
  const auCancelled = await pend;

  const tok = { deadlineMs: 1000, navSeq: 3, inc: 2, consumed: false };
  const v17 = {
    pIn: demo.localDevPointFromRect(150, 120, { left: 100, top: 20, width: 400, height: 200 }, 800, 400, 1),
    pOut: demo.localDevPointFromRect(600, 300, { left: 100, top: 20, width: 400, height: 200 }, 800, 400, 1),
    pZero: demo.localDevPointFromRect(10, 10, { left: 10, top: 10, width: 0, height: 0 }, 100, 100).inside,
    bar: [
      demo.v17SameOriginHttpsBarrier("https://app.example/login", "/submit", true),
      demo.v17SameOriginHttpsBarrier("https://app.example/login", "https://evil.example/steal", true),
      demo.v17SameOriginHttpsBarrier("https://app.example/login", "http://app.example/submit", true),
      demo.v17SameOriginHttpsBarrier("https://app.example/login", "/submit", false),
    ],
    toks: [
      demo.v17CheckClickToken(tok, NaN, 3, 2),
      demo.v17CheckClickToken({ deadlineMs: NaN, navSeq: 3, inc: 2, consumed: false }, 900, 3, 2),
      demo.v17CheckClickToken(tok, 1001, 3, 2),
      demo.v17CheckClickToken(tok, 900, 4, 2),
      demo.v17CheckClickToken(tok, 900, 3, 2),
      demo.v17CheckClickToken(tok, 900, 3, 2),
    ],
    home: demo.homeHtml(),
  };

  let blitRan = false;
  const ah1 = demo.atomicHostCommitFrame({ e: {} }, 7, () => { blitRan = true; });
  const ah2 = demo.atomicHostCommitFrame({ e: { browser_web_prepare_commit_frame: () => 1n } }, 7, () => { blitRan = true; });
  const calls = [];
  const ahOk = demo.atomicHostCommitFrame({ e: { browser_web_prepare_commit_frame: (id) => { calls.push(["prep", Number(id)]); return 1n; }, browser_web_finalize_commit_frame: (id) => { calls.push(["fin", Number(id)]); return 1n; }, browser_web_abort_frame: (id) => { calls.push(["abort", Number(id)]); return 1n; } } }, 5, () => calls.push(["blit", 5]));
  const abThrow = [];
  const ahTh = demo.atomicHostCommitFrame({ e: { browser_web_prepare_commit_frame: () => 1n, browser_web_finalize_commit_frame: () => 1n, browser_web_abort_frame: (id) => { abThrow.push(Number(id)); return 1n; } } }, 9, () => { throw new Error("putImageData failed"); });
  const abFin = [];
  const ahFn = demo.atomicHostCommitFrame({ e: { browser_web_prepare_commit_frame: () => 1n, browser_web_finalize_commit_frame: () => 0n, browser_web_abort_frame: (id) => { abFin.push(Number(id)); return 1n; } } }, 11, () => {});
  const freedSc = [];
  const fakeW = new demo.AlienWasm({ memory: { buffer: new ArrayBuffer(4096) }, alien_wasm_alloc: () => 64, alien_wasm_free: (p, n) => freedSc.push([p, n]), alien_wasm_reset() {} });
  fakeW.imgScratch = { ptr: 128, cap: 256 };
  fakeW.withStrings(["abc"], () => { fakeW.recover("trap"); });
  const impTag = new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 2, 8, 1, 1, 97, 1, 98, 4, 0, 0, 5, 4, 1, 1, 1, 10]);
  const v18 = {
    bidi: [demo.stripChromeBidi("pay\u202Emoc.live\u202C.com"), demo.stripChromeBidi("a\u061Cb\u200Ec\u200Fd\u2066e\u2067f\u2068g\u2069h"), demo.stripChromeBidi(null)],
    disp: [
      demo.canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7 }),
      demo.canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, blitInFlight: true }),
      demo.canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, resizeInFlight: true }),
      demo.canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, navPending: true }),
      demo.canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 7, modalOpen: true }),
      demo.canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: 0 }),
      demo.canDispatchPageInput({ hasFrame: true, frameInteractive: true, presentedFrameId: -4294967295 }),
      demo.canDispatchPageInput({ hasFrame: true, presentedFrameId: 7 }),
    ],
    ah: { ah1, ah2, blitRan, ahOk, calls, ahTh, abThrow, ahFn, abFin },
    ceil: [
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 4, 1, 5, 1, 16]), 1024, false),
      demo.validateWasmMemoryCeiling(new Uint8Array([255, 255, 255, 255, 1, 0, 0, 0, 5, 4, 1, 1, 1, 10]), 1024, false),
      demo.validateWasmMemoryCeiling(impTag, 1024, true),
      demo.validateWasmMemoryCeiling(impTag, 1024, false),
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 0, 0, 0, 0, 0, 0, 0, 5, 4, 1, 1, 1, 1])),
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 2, 8, 1, 1, 101, 1, 109, 2, 0, 1, 5, 4, 1, 1, 1, 1])),
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 4, 1, 5, 1, 1])),
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 5, 1, 1, 0xd0, 0x0f, 1])),
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 9, 1, 1, 1, 0x81, 0x80, 0x80, 0x80, 0x80, 0])),
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 4, 1, 1, 1, 1, 5, 1, 0])),
      demo.validateWasmMemoryCeiling(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 4, 1, 1, 1, 16])),
    ],
    scratchPtr: fakeW.imgScratch.ptr, scratchFreed: freedSc.some(([p, n]) => p === 128 && n === 256),
  };
  return {
    wasmRec: { n: trapRes.n, resetCalls, freed64: freed.filter(([p]) => p === 64).length, oomN: oomRes.n, fnCalled, fatalMsg: String(fatalMsg) },
    audio: { auUntrusted, auCancelled, started, closed },
    v17, v18,
  };
}

const webBytes = fs.readFileSync(webPath);
const imgBytes = fs.readFileSync(imgdecPath);
const mediaBytes = fs.readFileSync(mediaPath);
const fullBytes = fs.readFileSync(fullPath);
const webMod = new WebAssembly.Module(webBytes);
const imgMod = new WebAssembly.Module(imgBytes);
const mediaMod = new WebAssembly.Module(mediaBytes);
const fullMod = new WebAssembly.Module(fullBytes);
const pool = {};
function getInst(name) {
  if (name === "web_fresh") return new demo.AlienWasm(new WebAssembly.Instance(webMod, {}).exports);
  if (!pool[name]) {
    const m = name.startsWith("full") ? fullMod : webMod;
    pool[name] = new demo.AlienWasm(new WebAssembly.Instance(m, {}).exports);
  }
  return pool[name];
}

function renderOne(inst, url, html, w, h, sy = 0) {
  const cap = w * h * 4;
  const t0 = performance.now();
  const px = inst.withStrings([url, html], (u, b) => inst.callRawBytes("browser_render_web_rgba", [...u, ...b, BigInt(w), BigInt(h), 16n, BigInt(sy), 0n], inst.frame, cap, cap));
  return { px, dt: performance.now() - t0, cap };
}

function runRenderBatch(ops) {
  const res = [];
  for (const op of ops) {
    const inst = getInst(op.inst || "web");
    const url = op.url || "https://v12.example.com/", w = op.w || 200, h = op.h || 160, sy = op.sy || 0;
    if (op.k === "deep") {
      let { px, dt, cap } = renderOne(inst, url, op.html, w, h, 0);
      const initOk = Boolean(px && px.length === cap);
      const meta = inst.callJson("browser_web_meta_json", [], 4096);
      const ch = meta?.content_h ? Number(meta.content_h) : h;
      let scrollOk = true;
      if (ch > h) {
        px = inst.callRawBytes("browser_web_scroll_rgba", [BigInt(Math.max(0, ch - h)), BigInt(w), BigInt(h), 16n], inst.frame, cap, cap);
        scrollOk = Boolean(px && px.length === cap);
      }
      let g = 0;
      if (px) for (let i = 0; i < px.length; i += 4) if (px[i] === 0 && px[i + 1] === 128 && px[i + 2] === 0) g++;
      res.push({ ok: initOk, scrollOk, dt, ch, g });
    } else if (op.k === "eq") {
      const a = renderOne(inst, url, op.a, w, h, sy);
      const aBuf = Buffer.from(a.px);
      const boxes = (op.rgbs || []).map(([r, g, b]) => colorBounds(aBuf, w, h, r, g, b));
      const b = renderOne(inst, url, op.b, w, h, op.syB ?? sy);
      let diff = 0;
      for (let i = 0; i < aBuf.length; i += 4) if (aBuf[i] !== b.px[i] || aBuf[i + 1] !== b.px[i + 1] || aBuf[i + 2] !== b.px[i + 2]) diff++;
      res.push({ eq: aBuf.equals(Buffer.from(b.px)), diff, boxes, dt: a.dt });
    } else if (op.k === "box") {
      let { px, dt, cap } = renderOne(inst, url, op.html, w, h, sy);
      const out = { ok: Boolean(px && px.length === cap), dt };
      if (op.scrollMax) {
        const m = inst.callJson("browser_web_meta_json", [], 4096);
        out.ch = m?.content_h || 0;
        px = inst.callRawBytes("browser_web_scroll_rgba", [BigInt(Math.max(0, out.ch - h)), BigInt(w), BigInt(h), 16n], inst.frame, cap, cap);
      }
      const buf = Buffer.from(px);
      out.boxes = (op.rgbs || []).map(([r, g, b]) => colorBounds(buf, w, h, r, g, b));
      if (op.pts) out.pts = op.pts.map(([x, y]) => { const o = (y * w + x) * 4; return [buf[o], buf[o + 1], buf[o + 2]]; });
      if (op.firstGreen) {
        let found = "none";
        for (let y = 0; y < h && found === "none"; y++) for (let x = 0; x < w; x++) {
          const o = (y * w + x) * 4;
          if (buf[o] < 20 && buf[o + 1] > 100 && buf[o + 2] < 20) { found = `${x},${y}`; break; }
        }
        out.fg = found;
      }
      if (op.meta) out.meta = inst.callJson("browser_web_meta_json", [], 4096);
      if (op.hoverDev && typeof inst.e.browser_web_hover_dev_json === "function") {
        const m = out.meta || inst.callJson("browser_web_meta_json", [], 4096);
        if (m?.frame_id != null) out.hoverDev = inst.callJson("browser_web_hover_dev_json", [BigInt(m.frame_id), BigInt(op.hoverDev[0]), BigInt(op.hoverDev[1])], 4096);
      }
      if (op.clickDev && typeof inst.e.browser_web_click_dev_json === "function") {
        const m = out.meta || inst.callJson("browser_web_meta_json", [], 4096);
        if (m?.frame_id != null) out.clickDev = inst.callJson("browser_web_click_dev_json", [BigInt(m.frame_id), BigInt(op.clickDev[0]), BigInt(op.clickDev[1])], 4096);
      }
      if (op.hoverInfo) {
        const tH = performance.now();
        out.hoverInfo = inst.callJson("browser_web_hover_info_json", [BigInt(op.hoverInfo[0]), BigInt(op.hoverInfo[1])], 4096);
        out.hoverMs = performance.now() - tH;
      }
      if (op.hover) out.hover = inst.callJson("browser_web_hover_json", [BigInt(op.hover[0]), BigInt(op.hover[1]), BigInt(op.hover[2] || 0)], 4096);
      if (op.scrollAt) {
        const m = out.meta || inst.callJson("browser_web_meta_json", [], 4096);
        const [sx, sy2, dx, dy] = op.scrollAt;
        const px2 = Buffer.from(inst.callRawBytes("browser_web_scroll_at_dev_rgba", [BigInt(m.frame_id), BigInt(sx), BigInt(sy2), BigInt(dx), BigInt(dy), BigInt(w), BigInt(h), 16n, 0n], inst.frame, cap, cap));
        out.scrollEq = buf.equals(px2);
        out.scrollBoxes = (op.scrollRgbs || []).map(([r, g, b]) => colorBounds(px2, w, h, r, g, b));
      }
      res.push(out);
    }
  }
  return res;
}

function mkRgbPng(w, h, adam7) {
  const crc = (buf) => { let c = 0xffffffff; for (let i = 0; i < buf.length; i++) { c ^= buf[i]; for (let k = 0; k < 8; k++) c = (c >>> 1) ^ (0xedb88320 & -(c & 1)); } return (c ^ 0xffffffff) >>> 0; };
  const chunk = (ty, data) => { const b = Buffer.alloc(12 + data.length); b.writeUInt32BE(data.length, 0); b.write(ty, 4, 4, "ascii"); data.copy(b, 8); b.writeUInt32BE(crc(b.subarray(4, 8 + data.length)), 8 + data.length); return b; };
  const ihdr = Buffer.alloc(13); ihdr.writeUInt32BE(w, 0); ihdr.writeUInt32BE(h, 4); ihdr[8] = 8; ihdr[9] = 2; ihdr[12] = adam7 ? 1 : 0;
  const parts = [];
  if (!adam7) {
    const buf = Buffer.alloc(h * (1 + w * 3));
    for (let y = 0; y < h; y++) { const o = y * (1 + w * 3); for (let x = 0; x < w; x++) { buf[o + 1 + x * 3] = (x + y) & 255; buf[o + 2 + x * 3] = (x * 3) & 255; buf[o + 3 + x * 3] = (y * 5) & 255; } }
    parts.push(buf);
  } else {
    const x0 = [0, 4, 0, 2, 0, 1, 0], dx = [8, 8, 4, 4, 2, 2, 1], y0 = [0, 0, 4, 0, 2, 0, 1], dy = [8, 8, 8, 4, 4, 2, 2];
    for (let p = 0; p < 7; p++) {
      const pw = w > x0[p] ? Math.floor((w - 1 - x0[p]) / dx[p]) + 1 : 0, ph = h > y0[p] ? Math.floor((h - 1 - y0[p]) / dy[p]) + 1 : 0;
      if (!pw || !ph) continue;
      const rb = 1 + pw * 3, buf = Buffer.alloc(ph * rb);
      for (let py = 0; py < ph; py++) { const gy = y0[p] + py * dy[p], o = py * rb; for (let px = 0; px < pw; px++) { const gx = x0[p] + px * dx[p]; buf[o + 1 + px * 3] = (gx + gy) & 255; buf[o + 2 + px * 3] = (gx * 3) & 255; buf[o + 3 + px * 3] = (gy * 5) & 255; } }
      parts.push(buf);
    }
  }
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk("IHDR", ihdr), chunk("IDAT", zlib.deflateSync(Buffer.concat(parts))), chunk("IEND", Buffer.alloc(0))]);
}

async function runMediaAndForms() {
  const webCand = await demo.tryCompileAndValidateWebWasm(webBytes, demo.REQUIRED_WEB_EXPORTS);
  const fullCand = await demo.tryCompileAndValidateWebWasm(fullBytes, demo.REQUIRED_WEB_EXPORTS);
  const W = new demo.AlienWasm(webCand.inst.exports), I = new demo.AlienWasm(new WebAssembly.Instance(imgMod, {}).exports);
  const M = new demo.AlienWasm(new WebAssembly.Instance(mediaMod, {}).exports), F = new demo.AlienWasm(fullCand.inst.exports);
  const pngBytes = fs.readFileSync("tests/data/image/png_adam7_rgb8.png");
  const mediaRej = demo.decodeImageViaMediaWasm(M, pngBytes, false) === null;
  const decPng = demo.decodeImageViaImgdecWasm(I, pngBytes, false);
  const bigPngs = [];
  for (const adam7 of [false, true]) {
    const bi = new demo.AlienWasm(new WebAssembly.Instance(imgMod, {}).exports);
    const bd = demo.decodeImageViaImgdecWasm(bi, mkRgbPng(1024, 1024, adam7), false);
    const off = (17 * 1024 + 29) * 4;
    bigPngs.push({ ok: Boolean(bd && bd.w === 1024 && bd.h === 1024 && bd.rgba.length === 1024 * 1024 * 4), px: bd ? [bd.rgba[off], bd.rgba[off + 1], bd.rgba[off + 2], bd.rgba[off + 3]] : [] });
  }
  const redSvg = '<svg width="24" height="24"><rect width="24" height="24" fill="#ff0000"/></svg>';
  const decSvg = demo.decodeImageViaImgdecWasm(I, TE.encode(redSvg), false);
  const greenSvg = '<svg width="16" height="16"><rect width="16" height="16" fill="#00ff00"/></svg>';
  const dataUri = "data:image/svg+xml;base64," + Buffer.from(greenSvg, "utf8").toString("base64");
  const decData = demo.decodeImageViaImgdecWasm(I, TE.encode(dataUri), true);
  const html = `<!doctype html><html><body style="margin:0;padding:0;background:#101010"><div style="margin:0;padding:0"><img src="https://v12.example.com/p.png" width="16" height="16"><img src="${dataUri}" width="16" height="16">${redSvg}</div></body></html>`;
  const fbCap = 128 * 128 * 4;
  const r0 = W.withStrings(["https://v12.example.com/", html], (u, h) => W.callRawBytes("browser_render_web_rgba", [...u, ...h, 128n, 128n, 16n, 0n, 0n], W.frame, fbCap, fbCap));
  const hasInline = Number(W.e.browser_web_has_inline_media());
  const inlineItems = demo.extractInlineMediaViaImgdecWasm(I, html, 24);
  const spoofHtml = `<script>var x="</scriptX><img src='${dataUri}'>";</script><textarea><img src='${dataUri}'></textarea><template><template></template><img src='${dataUri}'></template><div title="<img src='${dataUri}'>">ok</div><!--><img/src=" ${dataUri} ">--><svg width="8" height="8"><rect title="<svg>"/></svg >`;
  const spoofItems = demo.extractInlineMediaViaImgdecWasm(I, spoofHtml, 24);
  const unclosedLen = demo.extractInlineMediaViaImgdecWasm(I, `<img src="${dataUri}"`, 24).length;

  const manyAml = `(aml 1 (head (title "ManyFindings") (caps none)) (view (page ${Array.from({ length: 80 }, (_, k) => `(img :src "http://127.0.0.1/${k}.png")`).join(" ")})))`;
  const audM = M.withStrings([manyAml], (s) => M.callJson("browser_audit_aml_json", [...s], 65536));
  const audF = F.withStrings([manyAml], (s) => F.callJson("browser_audit_aml_json", [...s], 65536));
  const dataUriFlags = [
    demo.isInlineMediaDataUri({ key: "iseq:0", kind: "svg", payload: redSvg }),
    demo.isInlineMediaDataUri({ key: "iseq:1", payload: redSvg }),
    demo.isInlineMediaDataUri({ key: "idata:0", kind: "data", payload: dataUri }),
    demo.isInlineMediaDataUri({ key: "idata:1", payload: "opaque" }),
    demo.isInlineMediaDataUri({ key: "custom", payload: dataUri }),
    demo.isInlineMediaDataUri(null),
  ];
  const putRcs = [demo.putImageRgbaOnWasm(W, "https://v12.example.com/p.png", decPng.w, decPng.h, decPng.rgba)];
  for (const it of inlineItems) { const d = demo.decodeImageViaImgdecWasm(I, TE.encode(it.payload), demo.isInlineMediaDataUri(it)); putRcs.push(d ? demo.putImageRgbaOnWasm(W, it.key, d.w, d.h, d.rgba) : -99); }
  const painted = W.withStrings(["https://v12.example.com/", html], (u, h) => W.callRawBytes("browser_render_web_rgba", [...u, ...h, 128n, 128n, 16n, 0n, 0n], W.frame, fbCap, fbCap));
  let sawPng = false, sawRed = false, sawGreen = false;
  for (let y = 0; y < 24; y++) for (let x = 0; x < 24; x++) {
    const o = (y * 128 + x) * 4, r = painted[o], g = painted[o + 1], b = painted[o + 2];
    if (!(r === 16 && g === 16 && b === 16) && !(r >= 240 && g <= 15 && b <= 15) && !(r <= 15 && g >= 240 && b <= 15) &&
        Math.abs(r - decPng.rgba[0]) <= 16 && Math.abs(g - decPng.rgba[1]) <= 16 && Math.abs(b - decPng.rgba[2]) <= 16) sawPng = true;
  }
  for (let i = 0; i < painted.length; i += 4) { if (painted[i] >= 240 && painted[i + 1] <= 15 && painted[i + 2] <= 15) sawRed = true; if (painted[i] <= 15 && painted[i + 1] >= 240 && painted[i + 2] <= 15) sawGreen = true; }
  const sm = new Uint8Array(16);
  const negPut = [
    demo.putImageRgbaOnWasm(W, "https://v12.example.com/bad0", 0, 2, sm),
    W.withStrings(["https://v12.example.com/bad1", sm], (k, r) => Number(W.e.browser_web_put_image_rgba(k[0].v, k[1], 4097n, 1n, r[0].v, BigInt(4097 * 4)))),
    W.withStrings(["https://v12.example.com/bad2", sm], (k, r) => Number(W.e.browser_web_put_image_rgba(k[0].v, k[1], 2n, 2n, r[0].v, 12n))),
    W.withStrings(["https://v12.example.com/bad3", sm], (k, r) => Number(W.e.browser_web_put_image_rgba(k[0].v, k[1], 2049n, 2048n, r[0].v, BigInt(2049 * 2048 * 4)))),
  ];

  const formHtml = `<!doctype html><html><body style="margin:0;padding:8px"><details id="d1" open><summary>More info</summary><p>Hidden body</p></details><form action="/go"><select id="sel1" name="choice"><option value="a">Alpha</option><option value="b">Beta</option><option value="c">Gamma</option></select><button id="sub1" type="submit">Go</button></form></body></html>`;
  const formRes = [];
  for (const [label, inst] of [["lean-web", webCand.inst], ["full", fullCand.inst]]) {
    const A = new demo.AlienWasm(inst.exports), cap = 400 * 300 * 4;
    const fr0 = A.withStrings(["https://v12.example.com/form", formHtml], (u, h) => A.callRawBytes("browser_render_web_rgba", [...u, ...h, 400n, 300n, 16n, 0n, 0n], A.frame, cap, cap));
    const ctls = [-1n, 0n, 1n].map((i) => A.callJson("browser_web_focus_next_json", [i, 1n]));
    const det = ctls.find((c) => c?.kind === "summary"), sel = ctls.find((c) => c?.kind === "select"), sub = ctls.find((c) => c?.kind === "submit");
    const bareRej = demo.isUnknownControlReply(A.withStrings(["sel1", "b"], (k, v) => A.callJson("browser_web_set_input_json", [...k, ...v, 0n])));
    const setDet = A.withStrings([det.ctl, "open"], (k, v) => A.callJson("browser_web_set_input_json", [...k, ...v, 0n]));
    const setSel = A.withStrings([sel.ctl, "b"], (k, v) => A.callJson("browser_web_set_input_json", [...k, ...v, 0n]));
    A.callRawBytes("browser_web_scroll_rgba", [0n, 400n, 300n, 16n], A.frame, cap, cap);
    let sumPt = null, selPt = null;
    for (let y = 8; y < 220 && !sumPt; y += 8) for (let x = 12; x < 300 && !sumPt; x += 24) {
      const hit = A.callJson("browser_web_click_json", [BigInt(x), BigInt(y), 0n]);
      if (hit?.kind === "summary" && hit.info) sumPt = { x: Math.floor(hit.info.x + hit.info.w / 2), y: Math.floor(hit.info.y + hit.info.h / 2), hit };
    }
    const detRe = A.callJson("browser_web_click_json", [BigInt(sumPt.x), BigInt(sumPt.y), 0n]);
    for (let y = sumPt.y + 16; y < 260 && !selPt; y += 8) for (let x = 12; x < 300 && !selPt; x += 20) {
      const hit = A.callJson("browser_web_click_json", [BigInt(x), BigInt(y), 0n]);
      if (hit?.kind === "select" && hit.info) { selPt = { hit }; break; }
    }
    const subR = A.withStrings([sub.ctl, ""], (k, v) => A.callJson("browser_web_set_input_json", [...k, ...v, 1n]));
    const ovCap = 160 * 120 * 4;
    const ovPx = A.withStrings(["https://v13.example.com/ov", `<!doctype html><html><body style="margin:0;padding:0;background:#000000"><div style="width:120px;height:30px;overflow:hidden;background:#000000"><div style="width:120px;height:140px;background:#ff0000"></div></div></body></html>`], (u, h) => A.callRawBytes("browser_render_web_rgba", [...u, ...h, 160n, 120n, 16n, 0n, 0n], A.frame, ovCap, ovCap));
    const absPx = A.withStrings(["https://v13.example.com/abs", `<!doctype html><html><body style="margin:0;padding:0;background:#000000"><div style="position:absolute;top:10px;left:10px;width:60px;height:60px;z-index:10;background:#00ff00"></div><div style="position:absolute;top:10px;left:10px;width:60px;height:60px;z-index:1;background:#ff0000"></div></body></html>`], (u, h) => A.callRawBytes("browser_render_web_rgba", [...u, ...h, 160n, 120n, 16n, 0n, 0n], A.frame, ovCap, ovCap));
    let omni = null;
    if (typeof A.e.browser_omnibox_search_json === "function") {
      const oj = `[{"id":1e308,"kind":"bookmark","url":"https://alien.org","title":"Alien","visits":1e308},{"id":2,"kind":"tab","url":"https://x.org/${"a".repeat(2100)}","title":"TooLong","visits":5}]`;
      omni = A.withStrings([oj, "ali"], (d, q) => A.callJson("browser_omnibox_search_json", [...d, ...q]));
    }
    formRes.push({ label, fr0Ok: fr0?.length === cap, bareRej, setDetOk: Boolean(setDet?.ok), setSelOk: Boolean(setSel?.ok), sumCh: sumPt?.hit?.changed, sumV: sumPt?.hit?.info?.value, reCh: detRe?.changed, reV: detRe?.info?.value, selCh: selPt?.hit?.changed, selV: selPt?.hit?.info?.value, subOk: Boolean(subR?.ok), subAct: subR?.action, subUrl: subR?.url, ovIn: ovPx[(15 * 160 + 40) * 4], ovOut: ovPx[(80 * 160 + 40) * 4], absG: absPx[(25 * 160 + 25) * 4 + 1], absR: absPx[(25 * 160 + 25) * 4], omni });
  }
  const omniM = M.withStrings([`[{"id":1e308,"kind":"bookmark","url":"https://alien.org","title":"Alien","visits":1e308},{"id":2,"kind":"tab","url":"https://x.org/${"a".repeat(2100)}","title":"TooLong","visits":5}]`, "ali"], (d, q) => M.callJson("browser_omnibox_search_json", [...d, ...q]));
  const mediaVal = [
    (await demo.tryCompileAndValidateMediaWasm(new Uint8Array([0, 1, 2, 3]))) === null,
    (await demo.tryCompileAndValidateMediaWasm(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]))) === null,
    Boolean(await demo.tryCompileAndValidateMediaWasm(mediaBytes)),
  ];
  const wav = new Uint8Array(108), wv = new DataView(wav.buffer);
  wav.set(TE.encode("RIFF"), 0); wv.setUint32(4, 100, true); wav.set(TE.encode("WAVEfmt "), 8); wv.setUint32(16, 16, true);
  wv.setUint16(20, 1, true); wv.setUint16(22, 1, true); wv.setUint32(24, 22050, true); wv.setUint32(28, 44100, true);
  wv.setUint16(32, 2, true); wv.setUint16(34, 16, true); wav.set(TE.encode("data"), 36); wv.setUint32(40, 64, true);
  const pcmSmall = M.withStrings([wav], (b) => Number(M.e.browser_media_decode_audio_pcm(b[0].v, b[1], 16, 16n)));
  const pcmOut = M.withStrings([wav], (b) => M.callRawBytes("browser_media_decode_audio_pcm", b, M.pcm, 16, 4096));
  const hasScrFn = typeof W.e.browser_web_has_scripts === "function";
  const hasScr = hasScrFn ? [demo.homeHtml(), "<!doctype html><html><body><p id=\"n\">0</p><script>let x=1;</script></body></html>", "<!doctype html><html><body><!--><script>let x=1;</script></body></html>", "<!doctype html><html><body><button title=\"a > b\" onclick=\"go()\">ok</button></body></html>"].map((h) => W.withStrings([h], ([p, l]) => Number(W.e.browser_web_has_scripts(p.v, l)))) : [];
  return {
    webCandOk: Boolean(webCand), fullCandOk: Boolean(fullCand), imgCeil: demo.validateWasmMemoryCeiling(imgBytes, 1024, true),
    mediaRej, decPngOk: Boolean(decPng && decPng.w > 0 && decPng.h > 0 && decPng.rgba.length === decPng.w * decPng.h * 4), bigPngs,
    decSvg: decSvg ? [decSvg.w, decSvg.h, decSvg.rgba[0], decSvg.rgba[1], decSvg.rgba[2]] : [],
    decData: decData ? [decData.w, decData.h, decData.rgba[0], decData.rgba[1], decData.rgba[2]] : [],
    r0Ok: r0?.length === fbCap, hasInline, inlineLen: inlineItems?.length || 0,
    spoof: spoofItems.map((x) => ({ k: x.key, eqUri: x.payload === dataUri })), unclosedLen,
    audMOk: audM?.ok === false && (audM.findings?.length || 0) >= 80, audFOk: audF?.ok === false && (audF.findings?.length || 0) >= 80,
    dataUriFlags, putRcs, sawPng, sawRed, sawGreen, negPut, formRes, omniM, mediaVal, pcmSmall, pcmLen: pcmOut?.length || 0, hasScrFn, hasScr,
  };
}

async function runJsWorker(c) {
  if (!jsPath || !fs.existsSync(jsPath)) return { skipped: true };
  const jsBytes = fs.readFileSync(jsPath);
  const val = [
    (await demo.tryCompileAndValidateJsWasm(new Uint8Array([0, 1, 2, 3]))) === null,
    (await demo.tryCompileAndValidateJsWasm(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0]))) === null,
  ];
  const jsCand = await demo.tryCompileAndValidateJsWasm(jsBytes);
  const J = new demo.AlienWasm(jsCand.inst.exports);
  const exec = (h, u, st = "", ck = "", ev = "", fc = "", cs = "'self'") => J.withStrings([h, u, st, ck, ev, fc, cs], (a, b, d, e, f, g, k) => J.callJson("browser_js_exec_page_json", [...a, ...b, ...d, ...e, ...f, ...g, ...k]));
  const r1 = exec(c.pageHtml, "https://app.example/");
  const rLate = exec(c.lateHtml, "https://app.example/");
  const capRes = c.capCases.map((h) => { const r = exec(h, "https://app.example/"); return { ok: Boolean(r?.ok), logs: r?.logs || [] }; });
  const repl = J.withStrings([c.pageHtml, "https://app.example/", JSON.stringify(r1.state || {}), "1 + 2 * 3"], (a, b, d, e) => J.callJson("browser_js_eval_repl_json", [...a, ...b, ...d, ...e]));
  const kInit = exec(c.keyHtml, "https://app.example/");
  const kEv = exec(c.keyHtml, "https://app.example/", JSON.stringify(kInit.state || {}), "inp", "keydown:Enter");
  const iEv = exec(c.keyHtml, "https://app.example/", JSON.stringify(kInit.state || {}), "inp", "input:new");
  const callV15 = (fn, args) => {
    let cap = 65536, p = J.e.alien_wasm_alloc(cap);
    try {
      const ua = args.map((x) => (x && typeof x === "object" && "v" in x) ? x.v : x);
      let rc = Number(fn(...ua, p, BigInt(cap)));
      if (rc <= -2) { J.e.alien_wasm_free(p, cap); cap = -2 - rc; p = J.e.alien_wasm_alloc(cap); rc = Number(J.e.browser_js_realm_read_last_out_v15(p, BigInt(cap))); }
      return JSON.parse(TD.decode(new Uint8Array(J.e.memory.buffer, p, rc)));
    } finally { J.e.alien_wasm_free(p, cap); }
  };
  const v15I = J.withStrings([`<!doctype html><html><body><input id="inp" value="old"><div id="out"></div></body></html>`, "https://app.example/v15", "tok15", "{}"], (h, u, n, p) => callV15(J.e.browser_js_realm_init_v15, [...h, ...u, 1n, ...n, 1n, ...p]));
  const v15Reg = J.withStrings([`let last=""; document.getElementById("inp").addEventListener("keydown", function(e){ last="k="+e.key+"|v="+e.target.value; }); document.getElementById("inp").addEventListener("input", function(e){ last="i="+e.key+"|v="+e.target.value; });`], (s) => callV15(J.e.browser_js_realm_exec_v15, [...s]));
  const v15Kd = J.withStrings(["inp", "keydown", "Enter"], (n, e, d) => callV15(J.e.browser_js_realm_event_v15, [BigInt(v15I.realm_incarnation), BigInt(v15Reg.dom_rev), ...n, ...e, ...d]));
  const v15R1 = J.withStrings(["last"], (s) => callV15(J.e.browser_js_realm_exec_v15, [...s]));
  const v15In = J.withStrings(["inp", "input", "typed"], (n, e, d) => callV15(J.e.browser_js_realm_event_v15, [BigInt(v15I.realm_incarnation), BigInt(v15Kd.dom_rev), ...n, ...e, ...d]));
  const v15R2 = J.withStrings(["last"], (s) => callV15(J.e.browser_js_realm_exec_v15, [...s]));
  let fatigued = false, cFat = null;
  if (J.e.browser_js_canvas_draw_v17_json) {
    for (let i = 0; i < 64 && !fatigued; i++) {
      const fr = J.withStrings(["while(1){}"], (s) => callV15(J.e.browser_js_realm_exec_v15, [...s]));
      if (fr?.error && String(fr.error).includes("ERR_LIMIT_TAB_FUEL")) fatigued = true;
    }
    cFat = J.withStrings(["F 16 185 129 255; R 0 0 8 8"], (cmd) => callV15(J.e.browser_js_canvas_draw_v17_json, [1n, 1n, 8n, 8n, ...cmd]));
  }
  J.e.browser_js_realm_reset_v15();

  const jw = new demo.AlienWasm(new WebAssembly.Instance(new WebAssembly.Module(jsBytes), {}).exports);
  const es6 = jw.e.browser_js_v18_eval_es6_json ? jw.withStrings(["const add = (a,b) => a+b; console.log(`v18=${add(9,9)}`);", "https://v18.example"], (s, o) => jw.callJson("browser_js_v18_eval_es6_json", [...s, ...o])) : null;
  const ri = jw.withStrings(["<!doctype html><body><div id='out'>init</div></body>", "https://v18.example/", "tokr56", '{"v16_promises":true}'], (h, u, t, p) => jw.callJson("browser_js_realm_init_v15", [...h, ...u, 1n, ...t, 1n, ...p]));
  const rs = jw.withStrings(["var __v16_raf_n = 123; var __v16_raf_run = 'mine'; var seen = ''; requestAnimationFrame(function(ts){ seen = (typeof __v16_raf_n) + ':' + __v16_raf_n + ':' + __v16_raf_run + ':' + ts; });"], (s) => jw.callJson("browser_js_realm_exec_v15", [...s]));
  const rf = jw.callJson("browser_js_raf_v16_json", [33n]);
  const rc = jw.withStrings(["seen + '|' + (typeof __v16_raf_n) + ':' + __v16_raf_n + ':' + __v16_raf_run"], (s) => jw.callJson("browser_js_realm_exec_v15", [...s]));
  const e500 = "calc(1" + " + 1".repeat(499) + ")";
  const r95o3 = jw.withStrings([`<!doctype html><div id='a'></div><script>var a=document.getElementById('a'),s='${e500}';for(var i=0;i<3;i++){a.style.zIndex=s;}console.log('W3='+a.style.zIndex.length);</script>`, "https://t.local/", "{}", "", "", "", ""], (a, b, d, e, f, g, k) => jw.callJson("browser_js_exec_page_json", [...a, ...b, ...d, ...e, ...f, ...g, ...k]));
  const tF0 = performance.now();
  const r95o10k = jw.withStrings([`<!doctype html><div id='a'></div><script>var a=document.getElementById('a'),s='${e500}';for(var i=0;i<10000;i++){a.style.zIndex=s;}console.log('DONE10K');</script>`, "https://t.local/", "{}", "", "", "", ""], (a, b, d, e, f, g, k) => jw.callJson("browser_js_exec_page_json", [...a, ...b, ...d, ...e, ...f, ...g, ...k]));
  return {
    skipped: false, size: jsBytes.length, val, candOk: Boolean(jsCand), ver: Number(J.e.browser_js_version()),
    r1, rLate, capRes, repl, kInitOk: Boolean(kInit?.ok), kEv, iEv,
    v15: { iOk: Boolean(v15I?.ok), rOk: Boolean(v15Reg?.ok), kdOk: Boolean(v15Kd?.ok), r1: v15R1?.value, inOk: Boolean(v15In?.ok), r2: v15R2?.value, hasCanvas: Boolean(J.e.browser_js_canvas_draw_v17_json), fatigued, cFat },
    v18Js: { es6, riOk: Boolean(ri?.ok), rsOk: Boolean(rs?.ok), rf, rcVal: rc?.value, e500Len: e500.length, r95o3, r95o10k, dtFuel: performance.now() - tF0 },
  };
}

async function runAlienFsAndReaderAi() {
  const mw = new demo.AlienWasm(new WebAssembly.Instance(mediaMod, {}).exports);
  const pmod = await import(pathToFileURL(path.resolve("examples/alien_browser/web/browser_persist_alienfs.mjs")).href);
  pmod.setPersistMediaWasm(mw);
  const be = new pmod.MemAbPersistBackend(mw);
  await be.save(TE.encode('{"v":1}')); await be.save(TE.encode('{"v":2}'));
  const fr2 = await be.load();
  const faults = [];
  for (const fm of ["truncate", "flip-crc", "flip-payload"]) { await be.save(TE.encode('{"v":3}'), { faultMode: fm }); const r = await be.load(); faults.push({ gen: r?.gen, txt: r ? TD.decode(r.payload) : "" }); }
  await be.save(TE.encode('{"v":3}')); const fr3 = await be.load();

  const ai = await import(pathToFileURL(path.resolve("examples/alien_browser/web/browser_reader_ai.mjs")).href);
  ai.setReaderAiMediaWasm(mw);
  const bigAmpk = new Uint8Array(1153); bigAmpk.set([0x41, 0x4d, 0x50, 0x4b], 0);
  const pdf = mw.callRawBytes("browser_media_sample_pdf", [], mw.json, 4096, 65536);
  const wav = mw.callRawBytes("browser_media_demo_wav", [], mw.json, 65536, 131072);
  const jinaErrs = ["Title: Error 502\nMarkdown Content:\nfail", "Title: Error 502 Bad gateway\nMarkdown Content:\nfail", "Title: Error\nMarkdown Content:\nfail", "Title: Error handling in Rust\nMarkdown Content:\nreal article", "Title: Errors\nMarkdown Content:\nreal article", "Title: OK\nMarkdown Content:\nMentions ERR_SSL in body"].map((s) => mw.withStrings([s], (r) => Number(mw.e.browser_media_is_jina_error(r[0].v, r[1]))));
  const jHtml = mw.withStrings(["Title: Hi\nMarkdown Content:\n# Head\n\n**Bold** `code` [go](https://example.com/) [xss](javascript:alert(1))", "https://example.com/"], (r, u) => mw.callText("browser_media_jina_to_html", [...r, ...u, 0], 4096, 65536));
  const tMd0 = performance.now();
  const mdSt = mw.withStrings(["Title: Stress\nMarkdown Content:\n" + "[a](".repeat(16000), "https://example.com/"], (r, u) => mw.callText("browser_media_jina_to_html", [...r, ...u, 0], 65536, 4 * 1024 * 1024));
  const dtMd = performance.now() - tMd0;
  const combSub = mw.withStrings(["report-uri /x-connect-src; connect-src 'none'", ""], (h, s) => mw.callText("browser_media_combine_csp", [...h, ...s], 4096, 65536));
  const tM0 = performance.now();
  const mSt = mw.withStrings(["", '<meta name="x" content="y">'.repeat(16000) + '<meta http-equiv="Content-Security-Policy" content="connect-src https://api.example.com">'], (h, s) => mw.callText("browser_media_combine_csp", [...h, ...s], 4096, 65536));
  const dtM = performance.now() - tM0;
  const tMx0 = performance.now();
  const mxSt = mw.withStrings(["", "<metaX".repeat(32000) + ">"], (h, s) => mw.callText("browser_media_combine_csp", [...h, ...s], 4096, 65536));
  const dtMx = performance.now() - tMx0;
  const u8Sum = ai.summarizeReaderText("<p>" + "\u00e9".repeat(300) + ". Second clean sentence here.</p>", { maxBullets: 3, title: "UTF8", wasm: mw });
  const hugeSum = ai.summarizeReaderText("<p>Alien browser runs fast. ".repeat(10000) + "</p>", { maxBullets: 2, title: "Huge", wasm: mw });
  const w2a = await runWave2aMediaShellChecks(mw, wav, pmod);
  return {
    fs: {
      crc: pmod.crc32c(TE.encode("123456789")),
      errs: [trySync(() => pmod.crc32c(TE.encode("a"), 0, Infinity)), trySync(() => pmod.crc32c(TE.encode("a"), 0, 5)), await tryAsync(() => pmod.createAlienFsPersist("../bad")), trySync(() => pmod.assertSafeU52(-1)), trySync(() => pmod.assertSafeU52(pmod.ACC_MAX_ID + 1)), trySync(() => pmod.assertSafeU52(1.5))],
      fr2: { gen: fr2?.gen, txt: fr2 ? TD.decode(fr2.payload) : "" }, faults, fr3: { gen: fr3?.gen, txt: fr3 ? TD.decode(fr3.payload) : "" },
    },
    ai: {
      tier: ai.detectAmpkWasmTier(), ceil: ai.defaultAmpkCeilingBytes(),
      badAmpk: ai.inspectAmpkPrefix(new Uint8Array(16)).ok, bigAmpk: ai.inspectAmpkPrefix(bigAmpk).ok,
      goodAmpk: ai.inspectAmpkPrefix(new Uint8Array([0x41, 0x4d, 0x50, 0x4b, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])),
      wmErrs: [trySync(() => ai.parseWasmInitialMemoryBytes(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 1, 1]))), trySync(() => ai.parseWasmInitialMemoryBytes(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 4, 1, 0, 1, 0])))],
      wmOk: ai.parseWasmInitialMemoryBytes(new Uint8Array([0, 97, 115, 109, 1, 0, 0, 0, 5, 3, 1, 0, 4])),
      sNan: ai.summarizeReaderText("AlienBrowser V14 runs clean offline summaries with bounded memory.", { maxBullets: Number.NaN }),
      sHtml: ai.summarizeReaderText("<html><head><script>alert(1)</script><style>p{color:red}</style></head><body>AlienBrowser compiles into sub-900 KiB cold Wasm32 with zero host imports. AlienFS provides crash-atomic A/B OPFS persistence with Castagnoli CRC-32C verification. Lean 4 proves 543 public browser security invariants with zero sorry.</body></html>", { maxBullets: 2, title: "V14" }),
      pdfHdr: pdf ? TD.decode(pdf.subarray(0, 9)) : "", wavLen: wav?.length || 0,
      audioPg: mw.callText("browser_media_builtin_page", [0, 1], 4096, 65536), amlPg: mw.callText("browser_media_builtin_page", [1, 0], 4096, 65536),
      jinaErrs, jHtml, mdHas: Boolean(mdSt?.includes("[a](")), dtMd,
      csp: [["https://example.com/api", "'self'", mw], ["https://evil.com/api", "'self'", mw], ["https://127.0.0.1/api", "https:", mw], ["https://printer.local/api", "https:", mw], ["https://PRINTER.LOCAL./api", "https:", mw], ["https://example.com/api", "'self'", null], ["https://example.com/api", combSub, mw]].map(([u, c, h]) => demo.anet5CspConnectAllowed(u, "https://example.com/", c, h)),
      combSub, mStHas: Boolean(mSt?.includes("https://api.example.com")), dtM, mxSt, dtMx,
      u8Ok: u8Sum.ok, u8Clean: u8Sum.bullets.every((b) => !b.includes("\ufffd")), hugeOk: hugeSum.ok, hugeLen: hugeSum.bullets.length, w2a,
    },
  };
}

async function runWave2aMediaShellChecks(mw, wav, pmod) {
  const planUrls = ["https://en.wikipedia.org/wiki/Special:Random", "https://en.wikipedia.org/wiki/File:X.png", "https://en.wikipedia.org/wiki/AC/DC", "https://en.wikipedia.org/wiki/%E0%A4", "https://en.wikipedia.org/wiki/Caf%C3%A9_(x)", "https://user:pw@en.m.wikipedia.org/wiki/WebAssembly?x=1", "https://info.cern.ch/hypertext/WWW/TheProject.html"];
  const planEq = planUrls.every((u) => isDeepStrictEqual(demo.planFetchWithWasm(null, new URL(u).href), demo.planFetchWithWasm(mw, new URL(u).href)));
  const libArgs = [[{ bookmarks: [["https://a.test", "A2"], ["https://x.test", "X", 9]], history: [["https://h1.test", "H1"]] }, { bookmarks: [["https://a.test", "A1"], ["https://b.test", "B1"]], history: [] }, { toggle: ["https://c.test", "C1"], histAdd: ["https://h2.test", "H2"] }, 262112], [null, null, { toggle: ["https://x.test/" + "a".repeat(4005), "T"] }, 262112], [{ bookmarks: [["https://a.test", "A"]], history: [["https://h1.test", "x".repeat(500)], ["https://h2.test", "y".repeat(500)]] }, null, null, 700]];
  const libEq = libArgs.every((a) => isDeepStrictEqual(demo.applyLibraryWithFallback(null, ...a), demo.applyLibraryWithFallback(mw, ...a)));
  const dtIn = { kind: "html", os: { version: "18.0", wasm_tier: "4-tier-lazy" }, imgdec_on: true, js_on: false, media_on: true, last_frame_ms: 4.5, frames: [2, 10, 4, 8, 6], meta: { boxes: 12, content_h: 480, console_logs: ["ok"] } };
  const dtEq = isDeepStrictEqual(demo.buildDevtoolsReportWithWasm(null, dtIn), demo.buildDevtoolsReportWithWasm(mw, dtIn));
  const errOk = [mw, null].every((h) => { const ep = demo.errorPageWithWasm(h, "https://example.com/<q>", "Err & <1>", "Details", "E_42"); return ep.includes("Try again") && ep.includes("&lt;q&gt;") && ep.includes("E_42") && !demo.errorPageWithWasm(h, "javascript:alert(1)", "Blocked", "No", "").includes("Try again"); });
  const badLibOk = mw.callStrJson("browser_media_library_apply_json", ["{bad", "", ""], [256n, 262112n]).ok === false;
  const dtEmptyOk = mw.callStrJson("browser_media_devtools_report_json", ["{}"]).ok === true;
  const omniOk = mw.callStrJson("browser_media_omnibox_query_json", [JSON.stringify({ bookmarks: [["https://alien.test", "Alien Docs"]], history: [], tabs: [] }), "webassembly"]).some((h) => h.url.includes("WebAssembly"));
  const f32P = mw.callStrRaw("browser_media_decode_audio_f32_planar", [wav], [], mw.pcm, 26460 * 4, 4 * 1024 * 1024);
  const s16P = mw.callStrRaw("browser_media_decode_audio_pcm", [wav], [], mw.pcm, 26460 * 2, 4 * 1024 * 1024);
  const audInfo = typeof mw.e.browser_media_decode_audio_json === "function" ? mw.callStrJson("browser_media_decode_audio_json", [wav]) : null;
  const rdrInfo = typeof mw.e.browser_media_reader_mode_json === "function" ? mw.callStrJson("browser_media_reader_mode_json", ["<article><h1>Hello</h1><p>Alien browser reader mode test paragraph.</p></article>", "Hello"], [800n, 0n]) : null;
  const pcmF32Ok = f32P.length === 26460 * 4 && Math.abs(new Float32Array(f32P.buffer, 0, 1)[0] - new DataView(s16P.buffer).getInt16(0, true) / 32768) < 1e-6 && audInfo?.dur_text === "0:01" && String(audInfo?.spec_text || "").includes(" Hz \u00b7 ") && rdrInfo?.ok === true && String(rdrInfo?.hud_text || "").startsWith("Reader Mode \u00b7 ");
  const origFetch = globalThis.fetch; let mediaCalls = 0, fetchOk = false;
  try {
    globalThis.fetch = async () => new Response("<!doctype html><title>Hi</title><p>ok</p>", { status: 200, headers: { "content-type": "text/html" } });
    const f = await demo.fetchUrlHtml("https://example.com/", null, null, () => { mediaCalls++; return Promise.reject(new Error("no media")); }, () => null);
    fetchOk = mediaCalls === 0 && f.html.includes("Hi");
  } finally { globalThis.fetch = origFetch; }
  const demoSrc = fs.readFileSync(path.resolve("examples/alien_browser/web/browser_demo.mjs"), "utf8");
  const srcOk = /function errDoc\(/.test(demoSrc) && !/async function errDoc\(/.test(demoSrc) && /function updateDevtools\(/.test(demoSrc) && !/async function updateDevtools\(/.test(demoSrc) && demoSrc.includes("browser_omnibox_search_json") && demoSrc.includes("localStorage.setItem(WAL_STORAGE_KEY");
  const fa = pmod.encodeOpfsFrame(5, 1, TE.encode("A"), mw), fb = pmod.encodeOpfsFrame(5, 1, TE.encode("B"), mw), badB = new Uint8Array(40);
  const opfsAbOk = pmod.selectAbSlot(fa, fb, mw)?.slot === "b" && pmod.selectAbSlot(fa, badB, mw)?.slot === "a" && pmod.selectAbSlot(badB, fb, mw)?.slot === "b" && pmod.selectAbSlot(badB, badB, mw) === null;
  const urlBarEq = [["AML:///Home", "builtin", ""], ["aml://HOM\u00c9", "builtin", ""], ["localhost:8080/a", "direct", "Local"], ["localhost", "", ""], ["hello world", "loading", ""], ["node.js\u3000tutorial", "", ""], ["example.com\u00a0", "", ""], ["\ufeffexample.com", "", ""], ["\x01example.com", "", ""], ["https://example.com/", "direct", ""], ["https://example.com/", "proxy:allorigins", "Ex"], ["http://info.cern.ch/", "direct", ""], ["about:pdf", "builtin", "PDF"], ["file://doc.pdf", "local-pdf", ""], ["  ", "error", ""], ["javascript:alert(1)", "blocked", ""]].every((a) => isDeepStrictEqual(demo.urlBarWithWasm(null, ...a), demo.urlBarWithWasm(mw, ...a)));
  const rekeyEq = [{ "n:13:798": "alice", "__details:n:13:808": "open", "p:13:810": "secret", pw: "x" }, { "n:1:2": "ok", "n:1:3": "bad\ud800" }, { "n:9:5": "stale", "n:10:5": "fresh" }].every((fv) => isDeepStrictEqual(demo.rekeyFormValsForGen(fv, 15, mw), demo.rekeyFormValsForGen(fv, 15, null))) && isDeepStrictEqual(demo.rekeyFormValsForGen({ "n:1:2": "a" }, -1, mw), {});
  const streamEq = [["\u0130<p>ok</p><script>evil()</script><scriptx>keep</scriptx><script>a</script\x01>b</script><script>unclosed", "", 0], ["plain <tag> & text", "text/plain; charset=utf-8", 1], ["\u4e2d".repeat(1000) + "<p>hi</p>", "text/plain", 1], ["<p>html</p>", "text/html", 1], ["\uFEFF\uFEFF <!-- c --><svg viewBox='0 0 1 1'></svg>", "application/octet-stream", 2], ["<png>", "image/svg+xml", 2], ["<png>", "image/png", 2]].every(([r, t, m]) => demo.streamPrepWithWasm(mw, r, t, m) === demo.streamPrepWithWasm(null, r, t, m));
  const streamLinOk = [mw, null].every((h) => ["<script ".repeat(20000), "<script>" + "</scriptX".repeat(10000) + "</script>ok"].every((s) => { const t0 = performance.now(), o = demo.streamPrepWithWasm(h, s, "", 0); return typeof o === "string" && performance.now() - t0 < 500; }));
  return { planEq, libEq, dtEq, errOk, badLibOk, dtEmptyOk, omniOk, pcmF32Ok, fetchOk, srcOk, opfsAbOk, urlBarEq, rekeyEq, streamEq, streamLinOk };
}

function runV17V18Special() {
  const we = new WebAssembly.Instance(webMod, {}).exports;
  const alloc = (s) => { const b = TE.encode(s), p = we.alien_wasm_alloc(Math.max(1, b.length)); new Uint8Array(we.memory.buffer, p, b.length).set(b); return [p, BigInt(b.length)]; };
  const jp = we.alien_wasm_alloc(8192), fb = we.alien_wasm_alloc(320 * 180 * 4), fb2 = we.alien_wasm_alloc(400 * 360 * 4);
  const rd = (n) => JSON.parse(TD.decode(new Uint8Array(we.memory.buffer, jp, Number(n))));
  const u = alloc("https://v17.example/");
  we.browser_render_web_rgba(...u, ...alloc('<!doctype html><html><body style="margin:0"><p>FindTargetAlpha</p><form action="/go"><input id="q" name="q" value="hi"></form><div style="height:260px"></div><a href="https://v17.example/after-scroll">AfterScrollLink</a></body></html>'), 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4));
  const m0 = rd(we.browser_web_meta_json(jp, 8192n));
  const f0 = rd(we.browser_web_find_v12_json(...alloc("FindTargetAlpha"), jp, 8192n));
  we.browser_web_scroll_rgba(240n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4));
  const m1 = rd(we.browser_web_meta_json(jp, 8192n));
  const staleTap = rd(we.browser_web_click_dev_json(BigInt(m0.frame_id), 20n, 20n, jp, 8192n));
  let hitNav = "";
  for (let y = 4; y < 176 && !hitNav; y += 8) { const ck = rd(we.browser_web_click_dev_json(BigInt(m1.frame_id), 24n, BigInt(y), jp, 8192n)); if (ck.ok && ck.nav_url) hitNav = ck.nav_url; }
  we.browser_web_scroll_rgba(0n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4));
  const m2 = rd(we.browser_web_meta_json(jp, 8192n));
  let ctlId = "";
  for (let y = 4; y < 140 && !ctlId; y += 6) { const ck = rd(we.browser_web_click_dev_json(BigInt(m2.frame_id), 30n, BigInt(y), jp, 8192n)); if (ck.ok && ck.info?.ctl) ctlId = ck.info.ctl; }
  const ed = rd(we.browser_web_set_input_json(...alloc(ctlId), ...alloc("edited"), 0n, jp, 8192n));
  we.browser_web_scroll_rgba(0n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4));
  const m3 = rd(we.browser_web_meta_json(jp, 8192n));
  we.browser_render_web_rgba(...u, ...alloc('<!doctype html><html><body><form action="https://v17.example/login"><input id="pw" type="password" name="pw"></form></body></html>'), 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4));
  const kc = (k) => rd(we.browser_web_key_json(...alloc(k), 0n, jp, 8192n));
  const fsr = (q) => rd(we.browser_web_find_v12_json(...alloc(q), jp, 8192n)).count;
  const pw1 = [kc("Tab").ok, kc("a"), kc("b"), fsr("**"), fsr("a"), kc("Backspace"), fsr("**"), fsr("*")];
  we.browser_render_web_rgba(...u, ...alloc("<!doctype html><html><body>" + "<p>line</p>".repeat(80) + "</body></html>"), 320n, 180n, 16n, 180n, 0n, fb, BigInt(320 * 180 * 4));
  const ajs1 = rd(we.browser_web_apply_js_state_json(...alloc(JSON.stringify({ state: {}, logs: [], click_keys: [], scripts_ran: 1, nav_seq: 1, realm_incarnation: 1, state_turn_id: 1 })), jp, 8192n));
  we.browser_web_scroll_root_rgba(999n, 0n, 320n, 180n, 16n, 0n, fb, BigInt(320 * 180 * 4));
  const fbA = new Uint8Array(we.memory.buffer, fb, 320 * 180 * 4).slice();
  we.browser_web_scroll_rgba(0n, 320n, 180n, 16n, fb, BigInt(320 * 180 * 4));
  const diffZ = Buffer.compare(Buffer.from(fbA), Buffer.from(new Uint8Array(we.memory.buffer, fb, 320 * 180 * 4))) !== 0;
  we.browser_render_web_rgba(...u, ...alloc('<!doctype html><html><body><form action="https://v17.example/login"><input id="pw2" type="password" name="pw2"></form></body></html>'), 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4));
  const pw2 = [kc("Tab").ok, kc("x").changed, kc("y").changed, fsr("**"), rd(we.browser_web_apply_js_state_json(...alloc(JSON.stringify({ state: {}, logs: [], click_keys: [], scripts_ran: 1, nav_seq: 1, realm_incarnation: 1, state_turn_id: 2 })), jp, 8192n)).ok, fsr("**"), kc("Backspace").changed, fsr("**"), fsr("*")];
  return { v17: { m0, f0, m1, staleTap, hitNav, ctlLen: ctlId.length, edOk: ed.ok, m3, pw1, ajs1Ok: ajs1.ok, diffZ, pw2 }, ...runV18Special(we, jp, fb, fb2, alloc, rd) };
}

function runV18Special(we, jp, fb, fb2, alloc, rd) {
  const u = alloc("https://v18.example/");
  const stObj = rd(we.browser_web_status_json(jp, 8192n));
  we.browser_render_web_rgba(...u, ...alloc("<!doctype html><html><body><h1>Plain V18</h1></body></html>"), 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4));
  const hasIn0 = Number(we.browser_web_has_inline_media());
  const fid = BigInt(rd(we.browser_web_meta_json(jp, 8192n)).frame_id);
  const fin0 = Number(we.browser_web_finalize_commit_frame(fid));
  const prep1 = Number(we.browser_web_prepare_commit_frame(fid));
  const midC = rd(we.browser_web_click_dev_json(fid, 10n, 10n, jp, 8192n));
  const fin1 = Number(we.browser_web_finalize_commit_frame(fid));
  const postC = rd(we.browser_web_click_dev_json(fid, 10n, 10n, jp, 8192n));
  const ab0 = Number(we.browser_web_abort_frame(0n)), ab1 = Number(we.browser_web_abort_frame(fid)), prep2 = Number(we.browser_web_prepare_commit_frame(fid));
  const cg = BigInt(we.browser_web_dom_tree_rev()), fr = alloc(JSON.stringify({ state: { "n:1:2": "saved", "p:1:3": "secret" }, logs: [], click_keys: [], scripts_ran: 0 }));
  const sfrBad = Number(we.browser_web_stage_form_restore_json(cg + 99n, ...fr)), sfrOk = Number(we.browser_web_stage_form_restore_json(cg, ...fr));
  const webCeil = demo.validateWasmMemoryCeiling(webBytes, 1024, true);
  we.browser_render_web_rgba(...u, ...alloc("<!doctype html><html><body><svg width='24' height='24'><rect width='24' height='24' fill='#0ea5e9'/></svg></body></html>"), 320n, 180n, 16n, 0n, 0n, fb, BigInt(320 * 180 * 4));
  const hasIn1 = Number(we.browser_web_has_inline_media());

  const fxSt = [];
  for (const hSrc of [
    "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:150px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='position:fixed;top:60px;left:0;width:120px;height:40px'><input name='fx' style='width:120px;height:40px'></div><div style='height:400px'></div></body></html>",
    "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:80px'></div><div style='position:sticky;top:60px;width:120px;height:40px'><input name='st' style='width:120px;height:40px'></div><div style='height:30px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='height:400px'></div></body></html>",
  ]) {
    we.browser_render_web_rgba(...u, ...alloc(hSrc), 200n, 200n, 16n, 100n, 0n, fb, BigInt(200 * 200 * 4));
    const fm = rd(we.browser_web_meta_json(jp, 8192n));
    fxSt.push({ dc: rd(we.browser_web_click_dev_json(BigInt(fm.frame_id), 30n, 75n, jp, 8192n)), lc: rd(we.browser_web_click_json(30n, 75n, 100n, jp, 8192n)) });
  }
  const ovSels = [];
  for (const hSrc of [
    "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:160px;height:80px;overflow:auto'><select name='s1'><option value='a1'>A1</option><option value='a2'>A2</option></select><div style='height:130px'></div><select name='s2'><option value='b1'>B1</option><option value='b2'>B2</option></select><div style='height:80px'></div></div></body></html>",
    "<!doctype html><html><body style='margin:0;background:#fff'><div style='width:160px;height:80px;overflow:auto'><div style='height:172px'></div><select name='s2'><option value='b1'>B1</option><option value='b2'>B2</option></select><div style='height:80px'></div></div></body></html>",
  ]) {
    we.browser_render_web_rgba(...u, ...alloc(hSrc), 200n, 120n, 16n, 0n, 0n, fb, BigInt(200 * 120 * 4));
    const f0 = rd(we.browser_web_meta_json(jp, 8192n));
    we.browser_web_scroll_at_dev_rgba(BigInt(f0.frame_id), 80n, 40n, 0n, 172n, 200n, 120n, 16n, 0n, fb, BigInt(200 * 120 * 4));
    const f1 = rd(we.browser_web_meta_json(jp, 8192n));
    ovSels.push(rd(we.browser_web_click_dev_json(BigInt(f1.frame_id), 10n, 10n, jp, 8192n)));
  }
  we.browser_render_web_rgba(...u, ...alloc("<!doctype html><html><body style='margin:0;background:#fff'><div style='height:40px'></div><div style='width:160px;height:80px;overflow:auto'><div style='height:172px'></div><select name='s2' style='width:120px;height:40px'><option value='b1'>B1</option><option value='b2'>B2</option></select><div style='height:80px'></div></div><div style='position:fixed;top:40px;left:0;width:100px;height:40px;background:linear-gradient(to right,#0000ff 0%,#0000ff 50%,transparent 50%,transparent 100%)'></div></body></html>"), 200n, 180n, 32n, 0n, 0n, fb2, BigInt(400 * 360 * 4));
  const sgm0 = rd(we.browser_web_meta_json(jp, 8192n));
  we.browser_web_scroll_at_dev_rgba(BigInt(sgm0.frame_id), 240n, 120n, 0n, 172n, 200n, 180n, 32n, 0n, fb2, BigInt(400 * 360 * 4));
  const sgm1 = rd(we.browser_web_meta_json(jp, 8192n));
  const dpr2 = { bl: rd(we.browser_web_click_dev_json(BigInt(sgm1.frame_id), 100n, 110n, jp, 8192n)), hv: rd(we.browser_web_hover_dev_json(BigInt(sgm1.frame_id), 101n, 110n, jp, 8192n)), ex: rd(we.browser_web_click_dev_json(BigInt(sgm1.frame_id), 101n, 110n, jp, 8192n)) };

  const fSans = fs.readFileSync("examples/alien_browser/web/fonts/sans.ttf"), fBold = fs.readFileSync("examples/alien_browser/web/fonts/bold.ttf"), fMono = fs.readFileSync("examples/alien_browser/web/fonts/mono.ttf");
  const fontPar = [];
  for (const dq of [16n, 32n]) {
    const sc = Number(dq) / 16;
    const mk = () => {
      const i = new WebAssembly.Instance(webMod, {}).exports, j0 = i.alien_wasm_alloc(8192), b0 = i.alien_wasm_alloc(200 * sc * 120 * sc * 4);
      const pb = (buf) => { const p = i.alien_wasm_alloc(buf.length); new Uint8Array(i.memory.buffer, p, buf.length).set(buf); return [p, BigInt(buf.length)]; };
      i.browser_load_font(0n, ...pb(fSans)); i.browser_load_font(1n, ...pb(fBold)); i.browser_load_font(2n, ...pb(fMono));
      i.browser_render_web_rgba(...pb(TE.encode("https://example.com/acc")), ...pb(TE.encode("<!doctype html><html><body style='margin:0;background:#fff'><details><summary>éééééééééééééééé</summary><p>Body</p></details></body></html>")), 200n, 120n, dq, 0n, 0n, b0, BigInt(200 * sc * 120 * sc * 4));
      return { i, j0, b0, rd: (n) => JSON.parse(TD.decode(new Uint8Array(i.memory.buffer, j0, Number(n)))), rp: () => i.browser_web_scroll_rgba(0n, 200n, 120n, dq, b0, BigInt(200 * sc * 120 * sc * 4)) };
    };
    const dI = mk(), lI = mk();
    const dc = dI.rd(dI.i.browser_web_click_dev_json(BigInt(dI.rd(dI.i.browser_web_meta_json(dI.j0, 8192n)).frame_id), BigInt(8 * sc), BigInt(20 * sc), dI.j0, 8192n));
    const lc = lI.rd(lI.i.browser_web_click_json(8n, 20n, 0n, lI.j0, 8192n));
    dI.rp(); lI.rp();
    const dh = dI.rd(dI.i.browser_web_hover_dev_json(BigInt(dI.rd(dI.i.browser_web_meta_json(dI.j0, 8192n)).frame_id), BigInt(dc.info.w * sc), BigInt(20 * sc), dI.j0, 8192n));
    const lh = lI.rd(lI.i.browser_web_hover_dev_json(BigInt(lI.rd(lI.i.browser_web_meta_json(lI.j0, 8192n)).frame_id), BigInt(dc.info.w * sc), BigInt(20 * sc), lI.j0, 8192n));
    fontPar.push({ dq: Number(dq), dCh: dc.changed, lCh: lc.changed, dW: dc.info.w, lW: lc.info.w, dInt: dh.interactive, lInt: lh.interactive });
  }
  return { v18Core: { stObj, hasIn0, fin0, prep1, midC, fin1, postC, ab0, ab1, prep2, sfrBad, sfrOk, webCeil, hasIn1, fxSt, ovSels, dpr2, fontPar }, ...runV18Extras() };
}

function runV18Extras() {
  const r69 = new WebAssembly.Instance(webMod, {}).exports, rFb = r69.alien_wasm_alloc(300 * 300 * 4);
  const rPut = (s) => { const b = TE.encode(s), p = r69.alien_wasm_alloc(b.length); new Uint8Array(r69.memory.buffer, p, b.length).set(b); return [p, BigInt(b.length)]; };
  const r74Sfr = Number(r69.browser_web_stage_form_restore_json(BigInt(r69.browser_web_dom_tree_rev()), ...rPut('{\f"q":"x"}')));
  const r74Aj = ['\f{"ok":true,"text":{},"style":{},"attrs":{},"classes":{},"removed":[],"appended":[],"logs":[],"title":""}', '{"ok":true,"text":{},"style":{},"attrs":{},"classes":{},"removed":[],"appended":[],"logs":[],"title":""}\f'].map((e) => JSON.parse(TD.decode(new Uint8Array(r69.memory.buffer, rFb, Number(r69.browser_web_apply_js_state_json(...rPut(e), rFb, 1024n))))).ok);

  const mkSp = (N) => `<!doctype html><body style='margin:0;height:200px'>${Array.from({ length: N }, (_, i) => `<div style='position:absolute;top:0;left:0;width:80px;height:40px;overflow:scroll;${i === N - 1 ? "z-index:2" : ""}'>${i === N - 1 ? "<div style='height:24px;background:#ff0000'></div><div style='height:60px;background:#00ff00'></div>" : "<div style='height:80px;background:#0000ff'></div>"}</div>`).join("")}</body>`;
  const actS = { 16: [], 32: [], 64: [] }; let actAllOk = true;
  for (let rd = 0; rd < 4; rd++) for (const N of [16, 32, 64]) {
    r69.browser_render_web_rgba(...rPut(`https://r82.test/act/${N}/${rd}`), ...rPut(mkSp(N)), 96n, 64n, 16n, 0n, 0n, rFb, BigInt(96 * 64 * 4));
    const mj = JSON.parse(TD.decode(new Uint8Array(r69.memory.buffer, rFb, Number(r69.browser_web_meta_json(rFb, 8192n)))));
    r69.browser_web_scroll_at_rgba(BigInt(mj.frame_id), 10n, 10n, 0n, 24n, 96n, 64n, 16n, 0n, rFb, BigInt(96 * 64 * 4));
    const pA = Array.from(new Uint8Array(r69.memory.buffer, rFb + (10 * 96 + 10) * 4, 3));
    for (let k = 0; k < 6; k++) r69.browser_web_scroll_rgba(BigInt((k & 1) * 10), 96n, 64n, 16n, rFb, BigInt(96 * 64 * 4));
    for (let k = 0; k < 16; k++) { const t0 = performance.now(); r69.browser_web_scroll_rgba(BigInt((k & 1) * 10), 96n, 64n, 16n, rFb, BigInt(96 * 64 * 4)); actS[N].push(performance.now() - t0); }
    r69.browser_web_scroll_rgba(0n, 96n, 64n, 16n, rFb, BigInt(96 * 64 * 4));
    const pB = Array.from(new Uint8Array(r69.memory.buffer, rFb + (10 * 96 + 10) * 4, 3));
    if (!mj.frame_complete || pA[0] !== 0 || pA[1] !== 255 || pA[2] !== 0 || pB[0] !== 0 || pB[1] !== 255 || pB[2] !== 0) actAllOk = false;
  }
  const med = (xs) => { xs.sort((a, b) => a - b); return xs[xs.length >> 1]; };

  const runSelCanon = (mod) => {
    const fi = new WebAssembly.Instance(mod, {}).exports, fFb = fi.alien_wasm_alloc(300 * 120 * 4), fJp = fi.alien_wasm_alloc(8192);
    const fP = (s) => { const b = TE.encode(s), p = fi.alien_wasm_alloc(Math.max(1, b.length)); new Uint8Array(fi.memory.buffer, p, b.length).set(b); return [p, BigInt(b.length)]; };
    const fR = (n) => JSON.parse(TD.decode(new Uint8Array(fi.memory.buffer, fJp, Number(n))));
    fi.browser_render_web_rgba(...fP("https://t.local/"), ...fP("<!doctype html><body><form action='https://t.local/go'><select name='choice'><option value='x' selected>X</option><option value='y'>Y</option><option value='z'>Z</option></select><button type='submit'>Go</button></form></body>"), 300n, 120n, 16n, 0n, 0n, fFb, BigInt(300 * 120 * 4));
    const f1 = fR(fi.browser_web_focus_next_json(-1n, 1n, fJp, 8192n)), f2 = fR(fi.browser_web_focus_next_json(0n, 1n, fJp, 8192n));
    const set = (id, v, s) => fR(fi.browser_web_set_input_json(...fP(id), ...fP(v), BigInt(s), fJp, 8192n));
    set(f1.ctl, "bogus", 0); const u1 = set(f2.ctl, "", 1).url;
    const u2 = set(f1.ctl, "y", 1).url, u3 = set(f1.ctl, "bogus", 1).url;
    set(f1.ctl, "y", 0); fi.browser_web_scroll_rgba(0n, 300n, 120n, 16n, fFb, BigInt(300 * 120 * 4));
    fi.browser_web_click_json(30n, 20n, 0n, fJp, 8192n); const u4 = set(f2.ctl, "", 1).url;
    return [u1, u2, u3, u4];
  };
  const fw = new demo.AlienWasm(new WebAssembly.Instance(fullMod, {}).exports);
  const fullFxSt = [];
  for (const hSrc of [
    "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:150px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='position:fixed;top:60px;left:0;width:120px;height:40px'><input name='fx' style='width:120px;height:40px'></div><div style='height:400px'></div></body></html>",
    "<!doctype html><html><body style='margin:0;background:#fff'><div style='height:80px'></div><div style='position:sticky;top:60px;width:120px;height:40px'><input name='st' style='width:120px;height:40px'></div><div style='height:30px'></div><textarea name='bg' style='width:120px;height:80px'></textarea><div style='height:400px'></div></body></html>",
  ]) {
    fw.withStrings(["https://v18.example/", hSrc], (u, b) => fw.call("browser_render_web_rgba", [...u, ...b, 200, 200, 16, 100, 0], fw.frame, 200 * 200 * 4, false));
    fullFxSt.push({ lc: fw.callJson("browser_web_click_json", [30, 75, 100]), hv: fw.callJson("browser_web_hover_info_json", [30, 175]) });
  }
  const iw = new demo.AlienWasm(new WebAssembly.Instance(imgMod, {}).exports);
  const ist = iw.callJson("browser_imgdec_status_json", []);
  const iItems = demo.extractInlineMediaViaImgdecWasm(iw, "<html><body><svg width='16' height='16'><rect width='16' height='16' fill='#00e5ff'/></svg></body></html>", 8);
  const iDec = demo.decodeImageViaImgdecWasm(iw, TE.encode(iItems[0].payload), false);
  const gifTr = new Uint8Array([71, 73, 70, 56, 57, 97, 1, 0, 1, 0, 0, 0, 0, 33, 249, 4, 1, 0, 0, 0, 0, 44, 0, 0, 0, 0, 1, 0, 1, 0, 0, 2, 2, 68, 1, 0, 59]);
  const gifNt = new Uint8Array(gifTr); gifNt[16] = 0;
  const gInfo = (bs) => { const p = iw.e.alien_wasm_alloc(bs.length), j = iw.e.alien_wasm_alloc(1024); new Uint8Array(iw.e.memory.buffer, p, bs.length).set(bs); const n = Number(iw.e.browser_imgdec_gif_info_json(p, BigInt(bs.length), j, 1024n)); const r = JSON.parse(TD.decode(new Uint8Array(iw.e.memory.buffer, j, n))); iw.e.alien_wasm_free(p, bs.length); iw.e.alien_wasm_free(j, 1024); return r; };
  return {
    r74Sfr, r74Aj, actAllOk, actRatio: med(actS[64]) / med(actS[32]),
    selCold: runSelCanon(webMod), selFull: runSelCanon(fullMod), fullFxSt,
    imgdec: { st: ist, len: iItems.length, key: iItems[0]?.key, decOk: Boolean(iDec && iDec.w === 16 && iDec.h === 16 && iDec.rgba.length === 1024), gi1: gInfo(gifTr), gi0: gInfo(gifNt) },
  };
}

const out = [];
for (const c of JSON.parse(fs.readFileSync(0, "utf8"))) {
  if (c.op === "shell_guards") out.push(await runProxyAndShellGuards());
  else if (c.op === "render_batch") out.push(runRenderBatch(c.ops));
  else if (c.op === "media_forms") out.push(await runMediaAndForms());
  else if (c.op === "js_worker") out.push(await runJsWorker(c));
  else if (c.op === "alienfs_reader") out.push(await runAlienFsAndReaderAi());
  else if (c.op === "v17_v18_special") out.push(runV17V18Special());
  else throw new Error(`unknown op: ${c.op}`);
}
process.stdout.write(JSON.stringify(out));
