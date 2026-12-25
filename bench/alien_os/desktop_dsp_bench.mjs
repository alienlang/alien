#!/usr/bin/env node
// bench/alien_os/desktop_dsp_bench.mjs -- V8, AudioWorklet and Playwright bridge for desktop_dsp_bench.aln.
//
// Usage: node desktop_dsp_bench.mjs <request.json>, normally spawned by the .aln runner. Runs request.jobs in order
// and prints {node_version, results}. Jobs report raw observations only: every fixture, limit, digest, pin and
// verdict lives in desktop_dsp_bench.aln, and JSON.stringify turns NaN, Infinity and array holes into null.

import fs from 'node:fs';

const WEB = new URL('../../examples/alien_os/desktop/web/', import.meta.url);
const QUANTUM = 128;
const LANES = 18;

const readF32 = (file) => new Float32Array(new Uint8Array(fs.readFileSync(file)).buffer);
const isZeroed = (buffer) => new Uint8Array(buffer).every((byte) => byte === 0);

// Keep the newest Wasm memory reachable, so scrubbing stays observable after a controller drops its instance.
let newestMemory = null;
WebAssembly.Instance = class extends WebAssembly.Instance {
  constructor(mod, imports) {
    super(mod, imports);
    newestMemory = this.exports.memory?.buffer;
  }
};

// What a controller still holds. Captured at every post, which makes scrub-before-ack ordering checkable.
const custody = (node) => ({
  detached: node.ctrl.wasm === null,
  memory_zero: node.memory ? isZeroed(node.memory) : null,
  guard_zero: node.guard ? isZeroed(node.guard.buffer) : null,
});

// Minimal AudioWorkletGlobalScope, so Node runs the shipped processor classes themselves and not copies of them.
const processors = {};
globalThis.registerProcessor = (name, cls) => {
  processors[name] = cls;
};
globalThis.AudioWorkletProcessor = class {
  constructor() {
    this.posts = [];
    this.port = { postMessage: (msg) => this.onPost(msg) };
  }

  onPost(msg) {
    const pcm = msg.pcm ? Array.from(new Int16Array(msg.pcm)) : undefined;
    this.posts.push({ msg: { ...msg, pcm }, ...custody(this) });
    if (pcm && this.autoCredit) this.port.onmessage({ data: { type: 'return_credit', epoch: msg.epoch } });
  }
};
const { instantiateDesktopAdspWasm } = await import(new URL('desktop_adsp_processor.mjs', WEB));
await import(new URL('desktop_worklet.mjs', WEB));

// Time each kernel call, replaying the fixture from its start after warmup, and record input energy and lane tails.
function trace({ wasm, fixture, rate, warmup, blocks }) {
  const audio = readF32(fixture);
  const { ex, inView, outViews } = instantiateDesktopAdspWasm(fs.readFileSync(wasm), rate);
  const quanta = Math.floor(audio.length / QUANTUM);
  const rc = new Array(blocks).fill(null);
  const us = new Array(blocks).fill(0);
  const energy = new Array(blocks).fill(0);
  const lanes = new Float32Array(blocks * LANES);
  for (let i = 0; i < blocks; i++) {
    const off = ((i < warmup ? i : i - warmup) % quanta) * QUANTUM;
    inView.set(audio.subarray(off, off + QUANTUM));
    energy[i] = inView.reduce((sum, x) => sum + x * x, 0);
    const t0 = performance.now();
    rc[i] = ex.process(QUANTUM);
    us[i] = (performance.now() - t0) * 1000;
    for (let ch = 0; ch < LANES; ch++) lanes[i * LANES + ch] = outViews[ch][QUANTUM - 1];
  }
  return { rc, us, energy, lanes: Array.from(lanes) };
}

// One step of a runner script against live processors: open, feed quanta, message, reattach or detach views.
function runStep(nodes, audio, step) {
  const { op, id, wasm, from, count, empty, outs, msg } = step;
  const wasmBytes = wasm ? new Uint8Array(fs.readFileSync(wasm)) : undefined;
  if (op === 'open') {
    nodes[id] = new processors[step.processor]({ processorOptions: { ...step.options, wasmBytes } });
    Object.assign(nodes[id], { memory: wasm ? newestMemory : null, autoCredit: step.auto_credit });
  }
  const node = nodes[id];
  if (op !== 'open') node.posts = [];
  const lanes = outs?.map(([length, value]) => new Float32Array(length).fill(value));
  let ret = null;
  for (let q = from; op === 'feed' && q < from + count; q++) {
    globalThis.currentFrame = q * QUANTUM;
    const chunk = audio.subarray(q * QUANTUM, empty ? q * QUANTUM : (q + 1) * QUANTUM);
    ret = node.process([[chunk]], [lanes]);
  }
  if (op === 'message') node.port.onmessage({ data: { ...msg, wasmBytes } });
  if (op === 'attach') node.ctrl.attachWasm(wasmBytes, sampleRate);
  if (op === 'detach') {
    const gone = new Float32Array(QUANTUM);
    structuredClone(gone.buffer, { transfer: [gone.buffer] });
    node.guard = new Float32Array(QUANTUM).fill(0.75);
    Object.assign(node.ctrl.wasm, { inView: gone, outViews: [gone, node.guard] });
  }
  return { ret, outs: lanes?.map((lane) => Array.from(lane)) };
}

// Replay a script and report the result, thrown error, posts and controller state after every step.
function drive({ fixture, rate, steps }) {
  const audio = readF32(fixture);
  const nodes = {};
  globalThis.sampleRate = rate;
  return steps.map((step) => {
    let result = {};
    try {
      result = runStep(nodes, audio, step);
    } catch (err) {
      result = { error: String(err?.message ?? err) };
    }
    const node = nodes[step.id];
    return { ...result, posts: node.posts, state: { ...node.ctrl, wasm: null }, ...custody(node) };
  });
}

// Runs inside Chromium: Metric 2 offline render, then Metric 3 real-time startup until dsp_ready.
async function renderInPage({ rate, audio, source, wasm }) {
  const url = URL.createObjectURL(new Blob([source], { type: 'application/javascript' }));
  const attach = async (ctx, epoch) => {
    await ctx.audioWorklet.addModule(url);
    const processorOptions = { epoch, wasmBytes: Uint8Array.from(wasm) };
    return new AudioWorkletNode(ctx, 'alien-desktop-adsp', { outputChannelCount: [18], processorOptions });
  };
  const offline = new OfflineAudioContext(1, rate, rate);
  const buffer = offline.createBuffer(1, rate, rate);
  buffer.copyToChannel(Float32Array.from(audio), 0);
  const src = new AudioBufferSourceNode(offline, { buffer });
  const node = await attach(offline, 1);
  let snapshots = 0;
  node.port.onmessage = ({ data: { type, epoch, seq } }) => {
    if (type !== 'meter_snapshot') return;
    snapshots++;
    node.port.postMessage({ type: 'meter_ack', epoch, seq });
  };
  src.connect(node).connect(offline.destination);
  src.start(0);
  const t0 = performance.now();
  const rendered = await offline.startRendering();
  const offlineMs = performance.now() - t0;

  const live = new AudioContext({ sampleRate: rate });
  const { port } = await attach(live, 2);
  const rtReady = await new Promise((resolve) => {
    setTimeout(resolve, 3000, false);
    port.onmessage = ({ data }) => data.type === 'dsp_ready' && resolve(true);
  });
  await live.close();
  return { sampleRate: rate, offlineMs, renderedFrames: rendered.length, snapshots, rtReady };
}

// Without an executable, report which Chromium Playwright would use; otherwise launch it and render each run.
async function browse({ playwright, locate, executable, wasm, runs }) {
  const modules = await Promise.all(playwright.map((spec) => import(spec).catch(() => null)));
  const chromium = modules.map((mod) => mod?.chromium ?? mod?.default?.chromium).find(Boolean);
  if (!executable) return { found: Boolean(chromium), executable: locate ? chromium?.executablePath() : null };
  const args = ['--autoplay-policy=no-user-gesture-required'];
  const browser = await chromium.launch({ executablePath: executable, headless: true, args });
  try {
    const page = await browser.newPage();
    await page.route('**/*', (route) => route.fulfill({ contentType: 'text/html', body: '<!doctype html>' }));
    await page.goto('http://localhost/');
    const source = fs.readFileSync(new URL('desktop_adsp_processor.mjs', WEB), 'utf8');
    const rates = [];
    for (const { rate, fixture } of runs) {
      const input = { rate, source, audio: Array.from(readF32(fixture)), wasm: Array.from(fs.readFileSync(wasm)) };
      rates.push(await page.evaluate(renderInPage, input));
    }
    return { version: browser.version(), rates };
  } finally {
    await browser.close();
  }
}

const request = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'));
const results = [];
for (const job of request.jobs) results.push(await { trace, drive, browse }[job.op](job));
process.stdout.write(JSON.stringify({ node_version: process.version, results }));
