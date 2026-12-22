// tests/web/games_html_vm_shim.mjs -- Thin Node vm.runInContext FakeDOM/FakeWorker harness for AlienGames HTML <script type="module"> pages.
// Invoked by tests/game/test_games_wasm_e2e.aln; exercises real browser JS scripts from generated build/games-site/*/index.html pages.
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import vm from 'node:vm';
import { pathToFileURL } from 'node:url';

async function runScenario(html, fn, opts = {}) {
  const m = html.match(/<script type="module">([\s\S]*?)<\/script>/);
  assert.ok(m, 'game page must have a module script');
  const body = m[1].replace(/^\s*import\s[\s\S]*?from\s*['"][^'"]*['"];?[ \t]*$/mg, '');
  let now = 0, tid = 0;
  const timers = new Map(), rafs = [], workers = [], els = {}, hosts = [];
  const presetBtn = { dataset: { preset: opts.preset }, listeners: {}, addEventListener(t, f) { (this.listeners[t] ||= []).push(f); } };
  const el = (id) => (els[id] ||= {
    id, textContent: '', value: '', hidden: true, innerHTML: '', className: '', listeners: {},
    classList: { add() {}, remove() {}, toggle() {} }, addEventListener(t, f) { (this.listeners[t] ||= []).push(f); },
    appendChild() {}, querySelectorAll(s) { return (opts.preset && s === '[data-preset]') ? [presetBtn] : []; },
    getBoundingClientRect() { return { left: 0, top: 0, width: 360, height: 640 }; }, getContext() { return null; },
  });
  class FakeWorker {
    constructor(url) { this.url = url; this.sent = []; this.terminated = false; this.onmessage = null; this.onerror = null; workers.push(this); }
    postMessage(msg) {
      if (this.terminated) return;
      this.sent.push(msg);
      if (msg.type === 'init') {
        if (!(msg.livecBytes && new Uint8Array(msg.livecBytes).byteLength > 0)) { queueMicrotask(() => this.reply({ type: 'error', id: msg.id, error: 'CompileError: missing livecBytes' })); return; }
        if (opts.autoReady !== false) queueMicrotask(() => this.reply({ type: 'init_ok', id: msg.id, version: 1 }));
      }
    }
    reply(data) { if (!this.terminated && this.onmessage) this.onmessage({ data }); }
    fail(message) { if (!this.terminated && this.onerror) this.onerror({ message }); }
    terminate() { this.terminated = true; }
  }
  class FakeHost {
    constructor() {
      this.mutatorGen = 0; this.params = new Float64Array(64); this.lastTick = 0; this.lastFrame = null; this.historyEpoch = 0;
      this.audio = { muted: true }; this.lifecycleState = 'running';
      this.contract = { slots: Array.from({ length: 16 }, () => ({ min: 0, max: 500, def: 100 })) };
      this.ovrs = []; hosts.push(this);
    }
    async boot() { return { tick: 0, commitSeq: 0 }; }
    async stepAndRender(_a, _d, ovr) { if (ovr) this.ovrs.push(ovr); this.lastTick++; this.lastFrame = { commitSeq: this.lastTick }; return { tick: this.lastTick, commitSeq: this.lastTick }; }
    render() {} destroy() {} setParam() {} resetParams() {} readTelemetry() { return new Float64Array(64); } resetParamsToDefault() {}
  }
  const ctx = {
    document: { getElementById: el, activeElement: null, querySelectorAll: () => [], createElement: () => ({ className: '', textContent: '', innerHTML: '', type: '', min: '', max: '', step: '', value: '', classList: { add() {}, remove() {}, toggle() {} }, addEventListener() {}, appendChild() {} }) },
    window: { addEventListener() {}, devicePixelRatio: 1, location: { href: '', search: '' } }, console,
    setTimeout: (f, ms) => { const id = ++tid; timers.set(id, { f, at: now + ms }); return id; }, clearTimeout: (id) => { timers.delete(id); },
    requestAnimationFrame: (f) => { rafs.push(f); return rafs.length; }, performance: { now: () => now },
    fetch: async (url) => { if (opts.fetchThrow && String(url).includes('livec')) throw new TypeError('Failed to fetch'); return { ok: !(opts.fetchOk === false && String(url).includes('livec')), status: (opts.fetchOk === false && String(url).includes('livec')) ? 404 : 200, arrayBuffer: async () => new ArrayBuffer(8) }; },
    Worker: FakeWorker, AlienGameHost: FakeHost,
    FramePacer: class { tick() { return 16.67; } record() {} formatBadge() { return '60 FPS'; } },
    pollGamepadMask: () => 0, prefersReducedMotion: () => false,
    AlienAudio: class { constructor() { this.muted = true; } unlock() {} setMusicEnabled() {} },
    AlienAudioRtEngine: class { constructor() { this.muted = true; } unlock() {} setMusicEnabled() {} async initWasm() {} async loadWasm() {} dispatchFrame() {} dispatchAgdl() {} },
    AlienGameStore: class { async init() { return 'memory'; } async open() { return 'memory'; } async getJson(_k, d) { return d; } recordHighScore() {} },
    Agmp1StreamGate: class {}, buildAgmp1CanonicalMsg: () => new Uint8Array(0), encodeAgin: () => new Uint8Array(0), renderAgdlToCanvas2D: () => {},
    encodeAgmpShareUrl: () => '', decodeAgmpFromLocation: () => null, encodeReplayShareUrl: () => '', decodeReplayFromLocation: () => null, crypto: {},
    URLSearchParams, Uint8Array, Float64Array, ArrayBuffer, BigInt, Math, Error, Promise, Map, Set, Number, String, parseFloat, queueMicrotask,
  };
  vm.createContext(ctx); vm.runInContext(body, ctx);
  const flush = async () => { for (let i = 0; i < 20; i++) await new Promise((r) => setImmediate(r)); };
  const advance = async (ms) => {
    const end = now + ms;
    for (;;) {
      let nx = null; for (const [id, t] of timers) if (t.at <= end && (!nx || t.at < nx[1].at)) nx = [id, t];
      if (!nx) break;
      now = nx[1].at; timers.delete(nx[0]); nx[1].f(); await flush();
    }
    now = end; await flush();
  };
  const frame = async () => { const fs2 = rafs.splice(0); for (const f of fs2) await f(now); await flush(); };
  const click = async (id) => { for (const f of (el(id).listeners.click || [])) f(); await flush(); };
  const clickPreset = async () => { for (const f of (presetBtn.listeners.click || [])) f(); await flush(); };
  await flush();
  await fn({ el, workers, hosts, advance, frame, click, flush, clickPreset });
}
const cid = (w) => [...w.sent].reverse().find((x) => x.type === 'compile').id;

let pagesVerified = 0;

// 1. live-remote/index.html watchdogs, error replies, Clear unwedge, init timeout/error/404/onerror
const remoteHtml = fs.readFileSync('build/games-site/live-remote/index.html', 'utf8');
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); const w = h.workers[0]; assert.ok(w && w.sent.some((x) => x.type === 'compile')); await h.advance(99); assert.equal(w.terminated, false); await h.advance(2); assert.equal(w.terminated, true); });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); assert.ok(h.el('agmpStatus').textContent.includes('1200 B Wasm')); for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame(); assert.ok(w.sent.some((x) => x.type === 'run')); await h.advance(101); assert.equal(w.terminated, true); });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame(); await h.advance(10); w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) }); await h.flush(); await h.advance(500); assert.equal(w.terminated, false); });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame(); w.reply({ type: 'error', error: 'boom' }); await h.flush(); await h.advance(500); assert.equal(w.terminated, false); const n = w.sent.filter((x) => x.type === 'run').length; for (let i = 0; i < 8; i++) await h.frame(); assert.ok(w.sent.filter((x) => x.type === 'run').length > n); });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); for (let i = 0; i < 4 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame(); await h.click('btnClear'); await h.click('btnGen'); w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); const n = w.sent.filter((x) => x.type === 'run').length; for (let i = 0; i < 8; i++) await h.frame(); assert.ok(w.sent.filter((x) => x.type === 'run').length > n); });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); await h.advance(2500); assert.equal(h.workers[0].terminated, true); }, { autoReady: false });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); h.workers[0].reply({ type: 'error', id: 1, error: 'CompileError: bad livec' }); await h.flush(); assert.equal(h.workers[0].terminated, true); assert.ok(h.el('agmpStatus').textContent.startsWith('Error: CompileError')); await h.click('btnGen'); assert.equal(h.workers.length, 2); }, { autoReady: false });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); assert.ok(h.el('agmpStatus').textContent.includes('404')); }, { fetchOk: false });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); await h.advance(2500); assert.equal(w.terminated, false); });
await runScenario(remoteHtml, async (h) => { await h.click('btnGen'); h.workers[0].fail('worker script failed'); await h.flush(); assert.equal(h.workers[0].terminated, true); }, { autoReady: false });
pagesVerified++;

// 2. 6 sibling game pages: handshake, timeout, error respawn, post-init crash, 404/fetchThrow, preset unhandledRejection guard
const siblings = [
  ['build/games-site/kepler_dash/index.html', 'btnAgmpApply', 'agmpMs', 'agmpStatus', false],
  ['build/games-site/nebula_drop/index.html', 'btnAgmpApply', 'agmpMs', 'agmpStatus', false],
  ['build/games-site/swarm_gliese/index.html', 'btnAgmpApply', 'agmpMs', 'agmpStatus', false],
  ['build/games-site/titan_defense/index.html', 'btnApply', 'agmpMs', 'agmpStatus', true],
  ['build/games-site/plasma_rift/index.html', 'btn-apply', 'agmp-ms', 'agmp-status', true],
  ['build/games-site/hyperion_3d/index.html', 'btn-apply', 'agmp-ms', 'agmp-status', true],
];
for (const [page, applyId, msId, statusId, postInit] of siblings) {
  const html = fs.readFileSync(page, 'utf8');
  await runScenario(html, async (h) => { await h.click(applyId); const w = h.workers[0]; assert.ok(w && w.sent.some((x) => x.type === 'compile')); w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); assert.ok(h.el(msId).textContent.includes('(1200 B)')); w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) }); await h.flush(); await h.advance(2500); assert.equal(w.terminated, false); });
  await runScenario(html, async (h) => { await h.click(applyId); await h.advance(2500); assert.equal(h.workers[0].terminated, true); assert.equal(h.el(msId).textContent, 'Timeout'); }, { autoReady: false });
  await runScenario(html, async (h) => { await h.click(applyId); h.workers[0].reply({ type: 'error', id: 1, error: 'CompileError: bad livec' }); await h.flush(); assert.equal(h.workers[0].terminated, true); assert.ok(h.el(statusId).textContent.includes('Error: CompileError: bad livec')); await h.click(applyId); assert.equal(h.workers.length, 2); }, { autoReady: false });
  await runScenario(html, async (h) => { await h.click(applyId); h.workers[0].fail('worker script failed'); await h.flush(); assert.equal(h.workers[0].terminated, true); }, { autoReady: false });
  if (postInit) {
    await runScenario(html, async (h) => { await h.click(applyId); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); assert.ok(h.el(statusId).textContent.includes('(1200 B audited Wasm)')); w.fail('crash'); await h.flush(); assert.equal(w.terminated, true); await h.click(applyId); assert.equal(h.workers.length, 2); assert.ok(h.workers[1].sent.some((x) => x.type === 'compile')); });
    await runScenario(html, async (h) => { await h.click(applyId); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); for (let i = 0; i < 8 && !w.sent.some((x) => x.type === 'run'); i++) await h.frame(); w.reply({ type: 'error', error: 'boom' }); await h.flush(); const n = w.sent.filter((x) => x.type === 'run').length; for (let i = 0; i < 8; i++) await h.frame(); assert.ok(w.sent.filter((x) => x.type === 'run').length > n && !w.terminated); });
    await runScenario(html, async (h) => { await h.click(applyId); assert.ok(h.el(statusId).textContent.includes('HTTP 404') && h.workers[0].terminated); }, { fetchOk: false });
    await runScenario(html, async (h) => { await h.click(applyId); assert.ok(h.el(statusId).textContent.includes('Failed to fetch')); await h.click(applyId); assert.ok(h.workers.length === 2 && h.workers[0].terminated); }, { fetchThrow: true });
  }
  const preset = (html.match(/const PRESETS = \{\s*([A-Za-z_]+):/) || [])[1]; assert.ok(preset);
  const unh = []; const onU = (e) => unh.push(String((e && e.message) || e)); process.on('unhandledRejection', onU);
  try { await runScenario(html, async (h) => { await h.clickPreset(); h.workers[0].reply({ type: 'error', id: 1, error: 'CompileError: bad livec' }); await h.flush(); assert.ok(h.workers[0].terminated && h.el(statusId).textContent.includes('Error: CompileError: bad livec')); }, { autoReady: false, preset }); }
  finally { process.off('unhandledRejection', onU); }
  assert.deepEqual(unh, []);
  pagesVerified++;
}

// 3. saucer_breaker/index.html handshake, timeout, crash respawn, Stop Loop, single-flight Apply, and epoch gating
const sbHtml = fs.readFileSync('build/games-site/saucer_breaker/index.html', 'utf8');
await runScenario(sbHtml, async (h) => { await h.click('btn-agmp-apply'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); assert.ok(h.el('agmp-status').textContent.includes('1200 B Wasm') && w.sent.some((x) => x.type === 'run')); w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) }); await h.flush(); await h.advance(2500); assert.equal(w.terminated, false); });
await runScenario(sbHtml, async (h) => { await h.click('btn-agmp-apply'); await h.advance(2500); assert.ok(h.workers[0].terminated && h.el('agmp-ms').textContent === 'Timeout'); }, { autoReady: false });
await runScenario(sbHtml, async (h) => { await h.click('btn-agmp-apply'); h.workers[0].reply({ type: 'error', id: 1, error: 'CompileError: bad livec' }); await h.flush(); assert.ok(h.workers[0].terminated && h.el('agmp-status').textContent.includes('CompileError: bad livec')); await h.click('btn-agmp-apply'); assert.equal(h.workers.length, 2); }, { autoReady: false });
await runScenario(sbHtml, async (h) => { await h.click('btn-agmp-apply'); h.workers[0].fail('err'); await h.flush(); assert.equal(h.workers[0].terminated, true); }, { autoReady: false });
await runScenario(sbHtml, async (h) => { await h.click('btn-agmp-apply'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); w.reply({ type: 'run_res', ok: true, agov: new Uint8Array(16) }); await h.flush(); w.fail('crash'); await h.flush(); assert.equal(w.terminated, true); await h.click('btn-agmp-apply'); assert.ok(h.workers.length === 2 && h.workers[1].sent.some((x) => x.type === 'compile')); });
await runScenario(sbHtml, async (h) => { await h.click('btn-agmp-apply'); const w = h.workers[0]; w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); w.reply({ type: 'error', error: 'boom' }); await h.flush(); const n = w.sent.filter((x) => x.type === 'run').length; for (let i = 0; i < 8; i++) await h.frame(); assert.ok(w.sent.filter((x) => x.type === 'run').length > n && !w.terminated); await h.click('btn-agmp-stop'); await h.click('btn-agmp-apply'); w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush(); assert.ok(w.sent.filter((x) => x.type === 'run').length > n + 1); });
await runScenario(sbHtml, async (h) => { for (const f of h.el('btn-agmp-apply').listeners.click) { f(); f(); } await h.flush(); assert.equal(h.workers.length, 1); });
await runScenario(sbHtml, async (h) => {
  const app = () => h.hosts[h.hosts.length - 1].ovrs.length, runs = (w) => w.sent.filter((x) => x.type === 'run');
  const nxt = async (w, n) => { for (let i = 0; i < 16 && runs(w).length < n; i++) await h.frame(); return runs(w)[n - 1]; };
  await h.click('btn-agmp-apply'); const w = h.workers[0];
  w.reply({ type: 'compile_res', id: cid(w), ok: true, totalMs: 1, compileMs: 0.5, wasmBytesLen: 1200 }); await h.flush();
  const r1 = await nxt(w, 1); assert.equal(Number.isInteger(r1.epoch), true); w.reply({ type: 'run_res', id: r1.id, epoch: r1.epoch + 1, ok: true, agov: new Uint8Array(16).fill(1).buffer }); await h.flush(); await h.frame(); await h.frame(); assert.equal(app(), 0);
  const r2 = await nxt(w, 2); w.reply({ type: 'run_res', id: r2.id, epoch: r2.epoch, ok: true, agov: new Uint8Array(16).fill(2).buffer }); await h.flush(); await h.frame(); assert.equal(app(), 1);
  const r3 = await nxt(w, 3); await h.click('btn-reboot'); w.reply({ type: 'run_res', id: r3.id, epoch: r3.epoch, ok: true, agov: new Uint8Array(16).fill(3).buffer }); await h.flush(); for (let i = 0; i < 3; i++) await h.frame(); assert.equal(app(), 0);
  const r4 = await nxt(w, 4); assert.equal(r4.epoch, r3.epoch + 1); await h.click('btn-agmp-stop'); w.reply({ type: 'run_res', id: r4.id, epoch: r4.epoch, ok: true, agov: new Uint8Array(16).fill(4).buffer }); await h.flush(); for (let i = 0; i < 3; i++) await h.frame(); assert.equal(app(), 0);
});
pagesVerified++;

// 4. rollback_lab.html rAF tick loop survives Reset during in-flight macrotask tick
const SITE = path.resolve('build/games-site'), dir = fs.mkdtempSync(path.join(os.tmpdir(), 'w9-lab-'));
const g = globalThis, keys = ['document', 'window', 'location', 'requestAnimationFrame', 'fetch', 'RTCPeerConnection'];
const saved = Object.fromEntries(keys.map((k) => [k, g[k]]));
const st = { steps: 0, boots: 0, slow: false, stop: false, h: new Map() };
st.fire = (id, t) => { for (const f of (st.h.get(id + ':' + t) || [])) f({}); }; g.__w9lab = st;
try {
  fs.mkdirSync(path.join(dir, 'assets')); fs.mkdirSync(path.join(dir, 'rollback-lab'));
  fs.copyFileSync(path.join(SITE, 'assets/game_rollback_net.mjs'), path.join(dir, 'assets/game_rollback_net.mjs'));
  fs.writeFileSync(path.join(dir, 'assets/alien_game_host.mjs'), `const st = globalThis.__w9lab; export function encodeAgin() { return new Uint8Array(16); }
export class AlienGameHost { constructor() { this.state = 7; this.tick = 0; }
  async boot() { await new Promise((r) => setTimeout(r, 2)); this.state = 7; this.tick = 0; st.boots++; return true; }
  snapshot() { const b = new Uint8Array(68), d = new DataView(b.buffer); d.setUint32(0, this.state); d.setUint32(4, this.tick); return b; }
  restore(s) { const d = new DataView(s.buffer, s.byteOffset); this.state = d.getUint32(0); this.tick = d.getUint32(4); return 0; }
  async stepAndRender(a) { if (st.slow) { st.slow = false; setTimeout(() => st.fire('btn-reset', 'click'), 1); await new Promise((r) => setTimeout(r, 20)); }
    this.state = Math.imul(this.state ^ (a.keysDown | 0) ^ (a.ptrX | 0), 16777619) >>> 0; this.tick++; st.steps++; return { tick: this.tick }; }
  render() {} }`);
  const rbHtml = fs.readFileSync(path.join(SITE, 'rollback-lab/index.html'), 'utf8');
  fs.writeFileSync(path.join(dir, 'rollback-lab/page.mjs'), rbHtml.match(/<script type="module">([\s\S]*?)<\/script>/)[1]);
  const els = new Map();
  g.document = { getElementById: (id) => { if (!els.has(id)) els.set(id, { id, value: id === 'game-select' ? 'plasma_rift' : (id.includes('slider') ? '64' : ''), textContent: '', hidden: true, className: '', addEventListener(t, f) { const k = id + ':' + t; st.h.set(k, [...(st.h.get(k) || []), f]); }, getBoundingClientRect: () => ({ left: 0, top: 0, width: 360, height: 640 }) }); return els.get(id); } };
  g.window = { addEventListener() {} }; g.location = { search: '' }; g.requestAnimationFrame = (cb) => (st.stop ? 0 : setTimeout(() => cb(0), 2));
  g.fetch = async () => ({ ok: true, arrayBuffer: async () => new ArrayBuffer(8) }); g.RTCPeerConnection = class {};
  const until = async (p, ms) => { const t0 = Date.now(); while (!p()) { if (Date.now() - t0 > ms) return false; await new Promise((r) => setTimeout(r, 5)); } return true; };
  await import(pathToFileURL(path.join(dir, 'rollback-lab/page.mjs')).href);
  assert.ok(await until(() => st.steps >= 20, 10000)); const b0 = st.boots; st.slow = true;
  assert.ok(await until(() => st.boots >= b0 + 2, 10000)); const s1 = st.steps;
  assert.ok(await until(() => st.steps >= s1 + 20, 10000));
  pagesVerified++;
} finally {
  st.stop = true; await new Promise((r) => setTimeout(r, 50));
  for (const k of keys) { if (saved[k] === undefined) delete g[k]; else g[k] = saved[k]; }
  delete g.__w9lab; fs.rmSync(dir, { recursive: true, force: true });
}
process.stdout.write(JSON.stringify({ ok: true, pages: pagesVerified }));
process.exit(0);
