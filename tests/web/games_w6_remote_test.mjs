// tests/web/games_w6_remote_test.mjs -- Wave 6 E2E & CSP/Security audit:
//   1) Signed AGMP1 Ed25519 remote stream verification (accepts valid seq=1/2, rejects replay, wrong session_id, wrong game_id, tampered sig)
//   2) Verified signed .aln compiles via livec + runs inside Saucer Breaker mid-gameplay
//   3) Static CSP & zero-network worker audit:
//      - game_mutator_worker.mjs has zero outbound network calls (no fetch/XMLHttpRequest/WebSocket/importScripts)
//      - Main game pages stay strictly `connect-src 'self'`
//      - Isolated live_remote.html carries `connect-src 'self' https: wss:`

import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';
import { AlienGameHost } from '../../ext/game/web/alien_game_host.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';
import { Agmp1StreamGate, buildAgmp1CanonicalMsg } from '../../ext/game/web/game_remote_stream.mjs';

async function runLiveRemoteScenario(html, fn, opts = {}) {
  const m = html.match(/<script type="module">([\s\S]*?)<\/script>/);
  assert.ok(m, 'game page must have a module script');
  const body = m[1].replace(/^\s*import\s[\s\S]*?from\s*['"][^'"]*['"];?[ \t]*$/mg, '');
  let now = 0, tid = 0;
  const timers = new Map(), rafs = [], workers = [], els = {}, hosts = [];
  const presetBtn = { dataset: { preset: opts.preset }, listeners: {}, addEventListener(t, f) { (this.listeners[t] ||= []).push(f); } };
  const el = (id) => (els[id] ||= {
    id, textContent: '', value: '', hidden: true, innerHTML: '', className: '', listeners: {},
    classList: { add() {}, remove() {}, toggle() {} },
    addEventListener(t, f) { (this.listeners[t] ||= []).push(f); },
    appendChild() {},
    querySelectorAll(sel) { return (opts.preset && sel === '[data-preset]') ? [presetBtn] : []; },
    getBoundingClientRect() { return { left: 0, top: 0, width: 360, height: 640 }; },
    getContext() { return null; },
  });
  class FakeWorker {
    constructor(url) {
      this.url = url; this.sent = []; this.terminated = false;
      this.onmessage = null; this.onerror = null; workers.push(this);
    }
    postMessage(msg) {
      if (this.terminated) return;
      this.sent.push(msg);
      if (msg.type === 'init') {
        if (!(msg.livecBytes && new Uint8Array(msg.livecBytes).byteLength > 0)) {
          queueMicrotask(() => this.reply({ type: 'error', id: msg.id, error: 'CompileError: missing livecBytes' }));
          return;
        }
        if (opts.autoReady !== false) queueMicrotask(() => this.reply({ type: 'init_ok', id: msg.id, version: 1 }));
      }
    }
    reply(data) { if (!this.terminated && this.onmessage) this.onmessage({ data }); }
    fail(message) { if (!this.terminated && this.onerror) this.onerror({ message }); }
    terminate() { this.terminated = true; }
  }
  class FakeHost {
    constructor() {
      this.mutatorGen = 0; this.params = new Float64Array(64); this.lastTick = 0;
      this.lastFrame = null; this.historyEpoch = 0; this.audio = { muted: true };
      this.lifecycleState = 'running';
      this.contract = { slots: Array.from({ length: 16 }, () => ({ min: 0, max: 500, def: 100 })) };
      this.ovrs = []; hosts.push(this);
    }
    async boot() { return { tick: 0, commitSeq: 0 }; }
    async stepAndRender(_agin, _dt, ovr) { if (ovr) this.ovrs.push(ovr); this.lastTick++; this.lastFrame = { commitSeq: this.lastTick }; return { tick: this.lastTick, commitSeq: this.lastTick }; }
    render() {}
    destroy() {}
    setParam() {}
    resetParams() {}
    readTelemetry() { return new Float64Array(64); }
    resetParamsToDefault() {}
  }
  const ctx = {
    document: {
      getElementById: el, activeElement: null,
      querySelectorAll: () => [],
      createElement: () => ({
        className: '', textContent: '', innerHTML: '', type: '', min: '', max: '', step: '', value: '',
        classList: { add() {}, remove() {}, toggle() {} },
        addEventListener() {}, appendChild() {},
      }),
    },
    window: { addEventListener() {}, devicePixelRatio: 1, location: { href: '', search: '' } },
    console,
    setTimeout: (f, ms) => { const id = ++tid; timers.set(id, { f, at: now + ms }); return id; },
    clearTimeout: (id) => { timers.delete(id); },
    requestAnimationFrame: (f) => { rafs.push(f); return rafs.length; },
    performance: { now: () => now },
    fetch: async (url) => {
      if (opts.fetchThrow && String(url).includes('livec')) throw new TypeError('Failed to fetch');
      return {
      ok: !(opts.fetchOk === false && String(url).includes('livec')),
      status: (opts.fetchOk === false && String(url).includes('livec')) ? 404 : 200,
      arrayBuffer: async () => new ArrayBuffer(8),
      };
    },
    Worker: FakeWorker, AlienGameHost: FakeHost,
    FramePacer: class { tick() { return 16.67; } record() {} formatBadge() { return '60 FPS'; } },
    pollGamepadMask: () => 0,
    prefersReducedMotion: () => false,
    AlienAudio: class { constructor() { this.muted = true; } unlock() {} setMusicEnabled() {} },
    AlienAudioRtEngine: class { constructor() { this.muted = true; } unlock() {} setMusicEnabled() {} async initWasm() {} async loadWasm() {} dispatchFrame() {} dispatchAgdl() {} },
    AlienGameStore: class { async init() { return 'memory'; } async open() { return 'memory'; } async getJson(_k, d) { return d; } recordHighScore() {} },
    Agmp1StreamGate: class {}, buildAgmp1CanonicalMsg: () => new Uint8Array(0),
    encodeAgin: () => new Uint8Array(0), renderAgdlToCanvas2D: () => {},
    encodeAgmpShareUrl: () => '', decodeAgmpFromLocation: () => null,
    encodeReplayShareUrl: () => '', decodeReplayFromLocation: () => null, crypto: {},
    URLSearchParams, Uint8Array, Float64Array, ArrayBuffer, BigInt, Math, Error, Promise, Map, Set, Number, String, parseFloat, queueMicrotask,
  };
  vm.createContext(ctx);
  vm.runInContext(body, ctx);
  const flush = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
  const advance = async (ms) => {
    const end = now + ms;
    for (;;) {
      let next = null;
      for (const [id, t] of timers) if (t.at <= end && (!next || t.at < next[1].at)) next = [id, t];
      if (!next) break;
      now = next[1].at; timers.delete(next[0]); next[1].f(); await flush();
    }
    now = end; await flush();
  };
  const frame = async () => { const fs2 = rafs.splice(0); for (const f of fs2) await f(now); await flush(); };
  const click = async (id) => { for (const f of (el(id).listeners.click || [])) f(); await flush(); };
  const clickPreset = async () => { for (const f of (presetBtn.listeners.click || [])) f(); await flush(); };
  await flush();
  await fn({ el, workers, hosts, advance, frame, click, flush, clickPreset });
}

// Latest compile request id posted to a fake worker (live_remote.html drops compile_res replies for stale ids).
const cid = (w) => [...w.sent].reverse().find((x) => x.type === 'compile').id;

async function main() {
  // 1. Ed25519 signed AGMP1 stream gate tests (Node WebCrypto Ed25519)
  const kp = await globalThis.crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify']);
  const gate = new Agmp1StreamGate('saucer_breaker', kp.publicKey);
  const src1 = '(progn (set-param 0 430.0) (set-param 1 140.0))';
  const msg1 = buildAgmp1CanonicalMsg('saucer_breaker', gate.clientSessionId, 1n, src1);
  const sig1 = new Uint8Array(await globalThis.crypto.subtle.sign({ name: 'Ed25519' }, kp.privateKey, msg1));

  // Valid seq=1 accepts
  const ok1 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 1n, src: src1, sig: sig1 });
  assert.equal(ok1.ok, true, 'Valid signed AGMP1 seq=1 must accept');
  assert.equal(gate.lastAcceptedSeq, 1n);

  // Replay seq=1 rejected
  const rep1 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 1n, src: src1, sig: sig1 });
  assert.equal(rep1.ok, false);
  assert.equal(rep1.reason, 'replay-or-stale-seq');

  // Wrong session_id rejected
  const ws = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId + 1n, seq: 2n, src: src1, sig: sig1 });
  assert.equal(ws.ok, false);
  assert.equal(ws.reason, 'session-id-mismatch');

  // Wrong game_id rejected
  const wg = await gate.verifyEnvelope({ game_id: 'kepler_dash', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: sig1 });
  assert.equal(wg.ok, false);
  assert.equal(wg.reason, 'game-id-mismatch');

  // Tampered signature rejected
  const badSig = new Uint8Array(sig1); badSig[0] ^= 0xff;
  const msg2 = buildAgmp1CanonicalMsg('saucer_breaker', gate.clientSessionId, 2n, src1);
  const ts = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: badSig });
  assert.equal(ts.ok, false);
  assert.equal(ts.reason, 'invalid-ed25519-signature');

  // Valid seq=2 accepts and executes live inside Saucer Breaker!
  const sig2 = new Uint8Array(await globalThis.crypto.subtle.sign({ name: 'Ed25519' }, kp.privateKey, msg2));
  const ok2 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: sig2 });
  assert.equal(ok2.ok, true);

  const livec = new AgmpLiveEngine();
  await livec.init(new Uint8Array(fs.readFileSync('build/games/alien_games_livec.wasm')));
  const cr = await livec.compileSource(ok2.src);
  assert.equal(cr.ok, true, 'Verified remote AGMP1 source compiled & audited');

  const host = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await host.boot(new Uint8Array(fs.readFileSync('build/games/saucer_breaker.wasm')), 'sb-w6');
  await host.stepAndRender({ keysDown: 0, keysPressed: 16, vw: 360, vh: 640 }, 16667);
  const run = livec.runActive(host.readTelemetry(), host.params, 42);
  assert.equal(run.ok, true);
  const f = await host.stepAndRender({ keysDown: 0, keysPressed: 0, vw: 360, vh: 640 }, 16667, run.agov);
  assert.equal(f.mutatorGen, 42, 'Verified remote AGMP1 edit applied cleanly at gen 42');

  // 2. Static zero-network worker audit + CSP isolation audit
  const workerSrc = fs.readFileSync('ext/game/web/game_mutator_worker.mjs', 'utf8');
  for (const forbidden of [/\bfetch\s*\(/, /\bnew\s+XMLHttpRequest\b/, /\bnew\s+WebSocket\b/, /\bimportScripts\s*\(/]) {
    assert.equal(forbidden.test(workerSrc), false, `game_mutator_worker.mjs must not invoke ${forbidden}`);
  }
  for (const page of [
    'ext/game/web/nebula_drop.html', 'ext/game/web/swarm_gliese.html', 'ext/game/web/kepler_dash.html',
    'ext/game/web/titan_defense.html', 'ext/game/web/plasma_rift.html', 'ext/game/web/hyperion_3d.html',
  ]) {
    const html = fs.readFileSync(page, 'utf8');
    assert.ok(html.includes("connect-src 'self';"), `${page} must keep strict static CSP connect-src 'self'`);
    assert.ok(html.includes("m.type === 'init_ok'") && html.includes('livecBytes: livecBytes.buffer'),
      `${page} must speak livecBytes/init_ok handshake with game_mutator_worker.mjs`);
    assert.ok(!html.includes("m.type === 'ready'"), `${page} must not wait on legacy ready reply`);
  }
  const saucerHtml = fs.readFileSync('ext/game/web/saucer_breaker.html', 'utf8');
  assert.ok(saucerHtml.includes("m.type === 'init_ok'") && saucerHtml.includes('livecBytes'),
    'saucer_breaker.html must speak livecBytes/init_ok handshake with game_mutator_worker.mjs');
  assert.ok(!saucerHtml.includes("m.type === 'ready'"), 'saucer_breaker.html must not wait on legacy ready reply');
  assert.ok(saucerHtml.includes('curWorker.onerror'), 'saucer_breaker.html must handle mutator worker errors');
  const remoteHtml = fs.readFileSync('ext/game/web/live_remote.html', 'utf8');
  assert.ok(remoteHtml.includes("connect-src 'self' https: wss:;"), 'live_remote.html must isolate remote CSP');
  assert.ok(remoteHtml.includes('mutWatchdog') && remoteHtml.includes('mutRunTimer') && remoteHtml.includes('killWorker'),
    'live_remote.html must enforce 100 ms compile/run watchdog timers and worker error cleanup');
  assert.ok(remoteHtml.includes('curWorker.onerror'), 'live_remote.html must handle mutator worker errors');
  assert.ok(remoteHtml.includes("m.type === 'init_ok'") && remoteHtml.includes('livecBytes: bytes.buffer'),
    'live_remote.html must speak livecBytes/init_ok handshake with game_mutator_worker.mjs');

  // 3. Behavioural checks for live_remote.html mutator handshake, watchdogs, and error recovery
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    assert.ok(w && w.sent.some((x) => x.type === 'compile'), 'compile message posted after init_ok');
    await h.advance(99);
    assert.equal(w.terminated, false, 'compile watchdog must not fire before 100 ms');
    await h.advance(2);
    assert.equal(w.terminated, true, 'compile watchdog must terminate hung worker at 100 ms');
  });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    assert.ok(h.el('agmpStatus').textContent.includes('1200 B Wasm'), 'status must display m.wasmBytesLen');
    for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame();
    assert.ok(w.sent.some((x) => x.type === 'run'), 'run dispatched on animation frame');
    await h.advance(101);
    assert.equal(w.terminated, true, 'run watchdog must terminate hung worker at 100 ms');
  });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame();
    await h.advance(10);
    w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) });
    await h.flush();
    await h.advance(500);
    assert.equal(w.terminated, false, 'timely run_res must cancel run watchdog');
  });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame();
    w.reply({ type: 'error', error: 'boom' });
    await h.flush();
    await h.advance(500);
    assert.equal(w.terminated, false, 'runtime error reply clears timers without killing worker');
    const runs = w.sent.filter((x) => x.type === 'run').length;
    for (let i = 0; i < 8; i++) await h.frame();
    assert.ok(w.sent.filter((x) => x.type === 'run').length > runs, 'runtime error reply must clear mutBusy');
  });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame();
    await h.click('btnClear');
    await h.click('btnGen');
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    const runs = w.sent.filter((x) => x.type === 'run').length;
    for (let i = 0; i < 8; i++) await h.frame();
    assert.ok(w.sent.filter((x) => x.type === 'run').length > runs, 'Clear must unwedge mutBusy');
  });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    await h.advance(2500);
    assert.equal(w.terminated, true, 'init timeout must terminate hung worker');
  }, { autoReady: false });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    w.reply({ type: 'error', id: 1, error: 'CompileError: bad livec' });
    await h.flush();
    assert.equal(w.terminated, true, 'init error reply must terminate worker and reject');
    await h.click('btnGen');
    assert.equal(h.workers.length, 2, 'retry after init error must spawn a fresh worker');
  }, { autoReady: false });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    assert.ok(h.el('agmpStatus').textContent.includes('404'), 'livec HTTP 404 must surface in status');
  }, { fetchOk: false });

  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    await h.advance(2500);
    assert.equal(w.terminated, false, 'init_ok must clear the 2000 ms init timer so a healthy worker survives');
  });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    h.workers[0].reply({ type: 'error', id: 1, error: 'CompileError: bad livec' });
    await h.flush();
    assert.ok(h.el('agmpStatus').textContent.startsWith('Error: CompileError'), 'init error reply must reject the init promise');
  }, { autoReady: false });
  await runLiveRemoteScenario(remoteHtml, async (h) => {
    await h.click('btnGen');
    const w = h.workers[0];
    w.fail('worker script failed');
    await h.flush();
    assert.equal(w.terminated, true, 'worker onerror during init must terminate the worker');
  }, { autoReady: false });

  // 4. Behavioural checks for the sibling game pages' livecBytes/init_ok handshake, init timeout and init-error recovery
  for (const [page, applyId, msId, statusId] of [
    ['ext/game/web/kepler_dash.html', 'btnAgmpApply', 'agmpMs', 'agmpStatus'],
    ['ext/game/web/nebula_drop.html', 'btnAgmpApply', 'agmpMs', 'agmpStatus'],
    ['ext/game/web/swarm_gliese.html', 'btnAgmpApply', 'agmpMs', 'agmpStatus'],
    ['ext/game/web/titan_defense.html', 'btnApply', 'agmpMs', 'agmpStatus'],
    ['ext/game/web/plasma_rift.html', 'btn-apply', 'agmp-ms', 'agmp-status'],
    ['ext/game/web/hyperion_3d.html', 'btn-apply', 'agmp-ms', 'agmp-status'],
  ]) {
    const html = fs.readFileSync(page, 'utf8');
    await runLiveRemoteScenario(html, async (h) => {
      await h.click(applyId);
      const w = h.workers[0];
      assert.ok(w && w.sent.some((x) => x.type === 'compile'), `${page}: compile posted after init_ok`);
      w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
      await h.flush();
      assert.ok(h.el(msId).textContent.includes('(1200 B)'), `${page}: status must display m.wasmBytesLen`);
      w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) });
      await h.flush();
      await h.advance(2500);
      assert.equal(w.terminated, false, `${page}: init_ok must clear the 2000 ms init timer`);
    });
    await runLiveRemoteScenario(html, async (h) => {
      await h.click(applyId);
      const w = h.workers[0];
      await h.advance(2500);
      assert.equal(w.terminated, true, `${page}: init timeout must terminate a silent worker`);
      assert.equal(h.el(msId).textContent, 'Timeout', `${page}: init timeout must surface`);
    }, { autoReady: false });
    await runLiveRemoteScenario(html, async (h) => {
      await h.click(applyId);
      const w = h.workers[0];
      w.reply({ type: 'error', id: 1, error: 'CompileError: bad livec' });
      await h.flush();
      assert.equal(w.terminated, true, `${page}: init error reply must terminate the worker`);
      assert.ok(h.el(statusId).textContent.includes('Error: CompileError: bad livec'), `${page}: init error must reject`);
      await h.click(applyId);
      assert.equal(h.workers.length, 2, `${page}: retry after init error must spawn a fresh worker`);
    }, { autoReady: false });
    await runLiveRemoteScenario(html, async (h) => {
      await h.click(applyId);
      const w = h.workers[0];
      w.fail('worker script failed');
      await h.flush();
      assert.equal(w.terminated, true, `${page}: worker onerror during init must terminate the worker`);
    }, { autoReady: false });
  }

  // 5. Recovery after init (Titan Defense, Plasma Rift, Hyperion 3D): post-init crash respawn (.finally clears mutInitPromise), runtime error clears mutBusy
  for (const [page, applyId, statusId] of [
    ['ext/game/web/titan_defense.html', 'btnApply', 'agmpStatus'],
    ['ext/game/web/plasma_rift.html', 'btn-apply', 'agmp-status'],
    ['ext/game/web/hyperion_3d.html', 'btn-apply', 'agmp-status'],
  ]) {
    const pHtml = fs.readFileSync(page, 'utf8');
    await runLiveRemoteScenario(pHtml, async (h) => {
      await h.click(applyId);
      const w = h.workers[0];
      w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
      await h.flush();
      assert.ok(h.el(statusId).textContent.includes('(1200 B audited Wasm)'), `${page}: status must display m.wasmBytesLen`);
      w.fail('worker crashed after init');
      await h.flush();
      assert.equal(w.terminated, true, `${page}: post-init onerror must terminate the worker`);
      await h.click(applyId);
      assert.equal(h.workers.length, 2, `${page}: Apply after a post-init crash must spawn a fresh worker`);
      assert.ok(h.workers[1].sent.some((x) => x.type === 'compile'), `${page}: the fresh worker must receive the compile`);
    });
    await runLiveRemoteScenario(pHtml, async (h) => {
      await h.click(applyId);
      const w = h.workers[0];
      w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
      await h.flush();
      for (let i = 0; i < 8 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame();
      assert.ok(w.sent.some((x) => x.type === 'run'), `${page}: run dispatched on animation frame`);
      w.reply({ type: 'error', error: 'boom' });
      await h.flush();
      const runs = w.sent.filter((x) => x.type === 'run').length;
      for (let i = 0; i < 8; i++) await h.frame();
      assert.ok(w.sent.filter((x) => x.type === 'run').length > runs, `${page}: runtime error reply must clear mutBusy`);
      assert.equal(w.terminated, false, `${page}: runtime error reply must not kill the worker`);
    });
    await runLiveRemoteScenario(pHtml, async (h) => {
      await h.click(applyId);
      assert.ok(h.el(statusId).textContent.includes('HTTP 404'), `${page}: livec HTTP 404 must surface in status`);
      assert.equal(h.workers[0].terminated, true, `${page}: livec HTTP error must terminate the new worker`);
    }, { fetchOk: false });
    await runLiveRemoteScenario(pHtml, async (h) => {
      await h.click(applyId);
      assert.ok(h.el(statusId).textContent.includes('Failed to fetch'), `${page}: livec fetch failure must surface in status`);
      await h.click(applyId);
      assert.equal(h.workers.length, 2, `${page}: retry after a fetch failure must spawn a fresh worker`);
      assert.equal(h.workers[0].terminated, true, `${page}: retry must terminate the worker left by the failed fetch`);
    }, { fetchThrow: true });
  }

  // 6. Preset clicks: an init failure must reach the preset handler's .catch (no unhandled rejection)
  for (const [page, statusId] of [
    ['ext/game/web/kepler_dash.html', 'agmpStatus'],
    ['ext/game/web/nebula_drop.html', 'agmpStatus'],
    ['ext/game/web/swarm_gliese.html', 'agmpStatus'],
    ['ext/game/web/titan_defense.html', 'agmpStatus'],
    ['ext/game/web/plasma_rift.html', 'agmp-status'],
    ['ext/game/web/hyperion_3d.html', 'agmp-status'],
  ]) {
    const html = fs.readFileSync(page, 'utf8');
    const preset = (html.match(/const PRESETS = \{\s*([A-Za-z_]+):/) || [])[1];
    assert.ok(preset, `${page}: must define PRESETS`);
    const unhandled = [];
    const onUnhandled = (e) => { unhandled.push(String((e && e.message) || e)); };
    process.on('unhandledRejection', onUnhandled);
    try {
      await runLiveRemoteScenario(html, async (h) => {
        await h.clickPreset();
        const w = h.workers[0];
        assert.ok(w, `${page}: preset click must start the mutator worker`);
        w.reply({ type: 'error', id: 1, error: 'CompileError: bad livec' });
        await h.flush();
        assert.equal(w.terminated, true, `${page}: preset init error must terminate the worker`);
        assert.ok(h.el(statusId).textContent.includes('Error: CompileError: bad livec'), `${page}: preset init error must reach the preset .catch`);
      }, { autoReady: false, preset });
    } finally {
      process.off('unhandledRejection', onUnhandled);
    }
    assert.deepEqual(unhandled, [], `${page}: preset click must not leak an unhandled rejection`);
  }

  // 7. Behavioural checks for saucer_breaker.html mutator handshake, init timeout, init error, onerror respawn, runtime error, and Stop Loop
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    await h.click('btn-agmp-apply');
    const w = h.workers[0];
    assert.ok(w && w.sent.some((x) => x.type === 'compile'), 'saucer_breaker: compile posted after init_ok');
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    assert.ok(h.el('agmp-status').textContent.includes('1200 B Wasm'), 'saucer_breaker: status must display res.wasmBytesLen');
    assert.ok(w.sent.some((x) => x.type === 'run'), 'saucer_breaker: run dispatched immediately on compile_res');
    w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) });
    await h.flush();
    await h.advance(2500);
    assert.equal(w.terminated, false, 'saucer_breaker: init_ok must clear the 2000 ms init timer');
  });
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    await h.click('btn-agmp-apply');
    const w = h.workers[0];
    await h.advance(2500);
    assert.equal(w.terminated, true, 'saucer_breaker: init timeout must terminate a silent worker');
    assert.equal(h.el('agmp-ms').textContent, 'Timeout', 'saucer_breaker: init timeout must surface');
  }, { autoReady: false });
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    await h.click('btn-agmp-apply');
    const w = h.workers[0];
    w.reply({ type: 'error', id: 1, error: 'CompileError: bad livec' });
    await h.flush();
    assert.equal(w.terminated, true, 'saucer_breaker: init error reply must terminate the worker');
    assert.ok(h.el('agmp-status').textContent.includes('CompileError: bad livec'), 'saucer_breaker: init error must surface');
    await h.click('btn-agmp-apply');
    assert.equal(h.workers.length, 2, 'saucer_breaker: retry after init error must spawn a fresh worker');
  }, { autoReady: false });
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    await h.click('btn-agmp-apply');
    const w = h.workers[0];
    w.fail('worker script failed');
    await h.flush();
    assert.equal(w.terminated, true, 'saucer_breaker: worker onerror during init must terminate the worker');
  }, { autoReady: false });
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    await h.click('btn-agmp-apply');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) });
    await h.flush();
    w.fail('worker crashed after init');
    await h.flush();
    assert.equal(w.terminated, true, 'saucer_breaker: post-init onerror must terminate the worker');
    await h.click('btn-agmp-apply');
    assert.equal(h.workers.length, 2, 'saucer_breaker: Apply after a post-init crash must spawn a fresh worker');
    assert.ok(h.workers[1].sent.some((x) => x.type === 'compile'), 'saucer_breaker: fresh worker must receive compile');
  });
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    await h.click('btn-agmp-apply');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    w.reply({ type: 'error', error: 'boom' });
    await h.flush();
    const runs = w.sent.filter((x) => x.type === 'run').length;
    for (let i = 0; i < 8; i++) await h.frame();
    assert.ok(w.sent.filter((x) => x.type === 'run').length > runs, 'saucer_breaker: runtime error must clear mutBusy');
    assert.equal(w.terminated, false, 'saucer_breaker: runtime error must not kill worker');
    await h.click('btn-agmp-stop');
    await h.click('btn-agmp-apply');
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    assert.ok(w.sent.filter((x) => x.type === 'run').length > runs + 1, 'saucer_breaker: Stop Loop must unwedge mutBusy');
  });

  // 7b. Merged epoch / single-flight / Stop guards: two concurrent Apply clicks share ONE worker init, and a run_res
  // reaches host.stepAndRender only for the current mutator epoch while the loop is active (a foreign epoch, a reboot
  // or Stop drops the in-flight result).
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    for (const f of h.el('btn-agmp-apply').listeners.click) { f(); f(); }
    await h.flush();
    assert.equal(h.workers.length, 1, 'saucer_breaker: concurrent Apply clicks must share one mutator worker init');
  });
  await runLiveRemoteScenario(saucerHtml, async (h) => {
    const applied = () => h.hosts[h.hosts.length - 1].ovrs.length;
    const runs = (w) => w.sent.filter((x) => x.type === 'run');
    const nextRun = async (w, n) => { for (let i = 0; i < 16 && runs(w).length < n; i++) await h.frame(); return runs(w)[n - 1]; };
    await h.click('btn-agmp-apply');
    const w = h.workers[0];
    w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1.0, compileMs: 0.5, wasmBytesLen: 1200 });
    await h.flush();
    const r1 = await nextRun(w, 1);
    assert.ok(r1 && Number.isInteger(r1.epoch), 'saucer_breaker: run must carry the mutator epoch');
    w.reply({ type: 'run_res', id: r1.id, epoch: r1.epoch + 1, ok: true, agov: new Uint8Array(16).fill(1).buffer });
    await h.flush(); await h.frame(); await h.frame();
    assert.equal(applied(), 0, 'saucer_breaker: a run_res for another epoch must be dropped');
    const r2 = await nextRun(w, 2);
    w.reply({ type: 'run_res', id: r2.id, epoch: r2.epoch, ok: true, agov: new Uint8Array(16).fill(2).buffer });
    await h.flush(); await h.frame();
    assert.equal(applied(), 1, 'saucer_breaker: a current-epoch run_res must reach host.stepAndRender');
    const r3 = await nextRun(w, 3);
    await h.click('btn-reboot');
    w.reply({ type: 'run_res', id: r3.id, epoch: r3.epoch, ok: true, agov: new Uint8Array(16).fill(3).buffer });
    await h.flush(); for (let i = 0; i < 3; i++) await h.frame();
    assert.equal(applied(), 0, 'saucer_breaker: a run_res from before a reboot must be dropped');
    const r4 = await nextRun(w, 4);
    assert.ok(r4 && r4.epoch === r3.epoch + 1, 'saucer_breaker: a reboot must start a new mutator epoch');
    await h.click('btn-agmp-stop');
    w.reply({ type: 'run_res', id: r4.id, epoch: r4.epoch, ok: true, agov: new Uint8Array(16).fill(4).buffer });
    await h.flush(); for (let i = 0; i < 3; i++) await h.frame();
    assert.equal(applied(), 0, 'saucer_breaker: Stop must drop an in-flight run_res');
  });

  console.log('[PASS] games_w6_remote: Ed25519 AGMP1 signed stream + replay/tamper/session/game-id rejection + live Saucer Breaker apply + CSP/worker audit + live_remote handshake/watchdog checks');
}

main().then(() => process.exit(0)).catch((err) => {
  console.error('[FAIL] games_w6_remote:', err);
  process.exit(1);
});
