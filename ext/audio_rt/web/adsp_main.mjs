// Alien audio_rt main-thread Web Audio loader and section 8.5 capture controller
// (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 8.3, 8.5).
import { GEN_MAX, GEN_MIN, SharedRingProducer, UnsharedGrantProducer } from "./adsp_ring.mjs";
import { resolveBusLayout } from "./adsp_processor.mjs";
const safe = (fn) => { try { fn(); } catch (_) {} };
const isFn = (fn) => typeof fn === "function";
const must = (cond, msg) => { if (!cond) throw new Error(msg); };
const disc = (n) => { if (n) safe(() => n.disconnect()); };
const closePort = (p) => { p.onmessage = null; if (isFn(p.close)) p.close(); };
const owns = (self, n) => n === undefined || n === self._node; // module-private: subclasses cannot shadow it
const listen = (t, add, fn) => {
  for (const e of ["ended", "mute", "unmute"]) t[add ? "addEventListener" : "removeEventListener"](e, fn);
};
const explicitGain = (g, w) => { g.channelCountMode = "explicit"; g.channelCount = w; g.channelInterpretation = "speakers"; };
const probeStatus = (p1, p2) => !p1 || !p2 ? "probe_timeout"
  : p2.postDisposeProcessCalls > p1.postDisposeProcessCalls || p2.postDisposeProcessCalls > 0 ? "invoked_after_ack"
  : p2.currentFrame > p1.currentFrame ? "quiescent" : "no_progress";
function deepFreeze(o) {
  if (o && typeof o === "object") { Object.freeze(o); for (const k of Object.keys(o)) deepFreeze(o[k]); }
  return o;
}
function teardownChainNodes(merger, target, constSrc, stopConst, splitter, gain, source) {
  if (merger && target) safe(() => merger.disconnect(target));
  if (constSrc && stopConst) safe(() => constSrc.stop());
  [constSrc, splitter, gain, source].forEach(disc);
}
// Lowercase hex SHA-256 via WebCrypto.
export async function sha256Hex(bytes) {
  const subtle = globalThis.crypto && globalThis.crypto.subtle;
  must(subtle, "WebCrypto crypto.subtle unavailable for SHA-256 verification");
  const view = new Uint8Array(await subtle.digest("SHA-256", bytes));
  return [...view].map((b) => b.toString(16).padStart(2, "0")).join("");
}
// Pick the `shared` or `unshared` SIMD128 wasm32 variant (section 8.3).
export function detectVariant(bytesShared, bytesUnshared, options = {}) {
  const isolated = options.crossOriginIsolated !== undefined
    ? Boolean(options.crossOriginIsolated) : Boolean(globalThis.crossOriginIsolated);
  if (isolated && typeof SharedArrayBuffer !== "undefined" && bytesShared instanceof Uint8Array
      && WebAssembly.validate(bytesShared) && options.forceVariant !== "unshared")
    return { variant: "shared", bytes: bytesShared };
  return options.forceVariant !== "shared" && bytesUnshared instanceof Uint8Array
    && WebAssembly.validate(bytesUnshared) ? { variant: "unshared", bytes: bytesUnshared } : null;
}
// Section 8.3 AudioWorkletNodeOptions from the manifest and validated bus layout.
export function buildWorkletNodeOptions(manifest, busLayout, processorOptions) {
  const bus = resolveBusLayout(manifest, busLayout);
  must(bus, "busLayout missing or disagrees with manifest");
  const nIn = bus.inBusWidths.length, out = Array.from(bus.outBusWidths);
  const opts = { numberOfInputs: nIn, numberOfOutputs: out.length, outputChannelCount: out, processorOptions };
  if (nIn > 0) {
    opts.channelCountMode = "explicit"; opts.channelInterpretation = "discrete";
    opts.channelCount = bus.inBusWidths.reduce((m, w, i) => Math.max(m, w + (bus.inBusIsCap[i] ? 1 : 0)), 0);
  }
  return { opts, bus };
}
// Section 8.5: attachments own track listeners; each capture chain gets a fresh generation in
// [2^23, 2^24), starts its constant before connecting, and disconnects before stopping it.
export class CaptureController {
  constructor(audioCtx, workletNode, captureBusIndex, captureWidth, options = {}) {
    this._ctx = audioCtx; this._node = workletNode; this._lastRetiredRef = null;
    this._busIdx = captureBusIndex | 0; this._width = captureWidth | 0;
    this._onGenExhausted = options.onGenerationExhausted || null;
    this._createMediaSource = options.createMediaStreamSource || ((ctx, s) => ctx.createMediaStreamSource(s));
    this._createStream = options.createMediaStream || ((t) => new MediaStream([t]));
    this._nextGen = GEN_MIN; this._exhausted = this._nodeTerminal = this._disposed = false;
    this._attachment = this._chain = null; this.retiredChains = this.exhaustionEvents = 0;
  }
  get activeGeneration() { return this._chain ? this._chain.gen : -1; }
  get hasActiveChain() { return this._chain !== null; }
  get hasAttachment() { return this._attachment !== null; }
  get currentNode() { return this._node; }
  _predicateHolds(att) {
    if (!att || this._nodeTerminal || this._disposed || !this._node) return false; // before reading att.track
    const t = att.track;
    return Boolean(t && t.readyState === "live" && !t.muted && t.enabled);
  }
  retireChain() {
    const ch = this._chain;
    if (!ch) return;
    this._chain = null;
    const target = ch.targetNode; ch.targetNode = null;
    teardownChainNodes(ch.merger, target, ch.constSrc, true, ch.splitter, ch.gain, ch.source);
    this.retiredChains++;
  }
  _connectFreshChain() {
    const att = this._attachment;
    if (!this._predicateHolds(att)) return false;
    if (this._nextGen >= GEN_MAX) {
      if (!this._exhausted) {
        this._exhausted = true; this.exhaustionEvents++;
        if (isFn(this._onGenExhausted)) this._onGenExhausted(this);
      }
      return false;
    }
    const gen = this._nextGen++, ctx = this._ctx, w = this._width;
    let source = null, gain = null, splitter = null, merger = null, constSrc = null, started = false;
    try {
      source = this._createMediaSource(ctx, this._createStream(att.track));
      gain = ctx.createGain(); explicitGain(gain, w);
      splitter = ctx.createChannelSplitter(w); merger = ctx.createChannelMerger(w + 1);
      constSrc = ctx.createConstantSource(); constSrc.offset.value = gen;
      source.connect(gain); gain.connect(splitter);
      for (let c = 0; c < w; c++) splitter.connect(merger, c, c);
      constSrc.connect(merger, 0, w);
      constSrc.start(0); started = true; merger.connect(this._node, 0, this._busIdx);
    } catch (_) {
      teardownChainNodes(merger, this._node, constSrc, started, splitter, gain, source);
      return false;
    }
    this._chain = { gen, source, gain, splitter, merger, constSrc, targetNode: this._node };
    return true;
  }
  _reconcile() {
    if (!this._predicateHolds(this._attachment)) { if (this._chain) this.retireChain(); return; }
    if (!this._chain) this._connectFreshChain();
  }
  _retireAttachment() {
    const att = this._attachment;
    if (!att) return;
    this._attachment = null; this.retireChain();
    if (att.track && isFn(att.track.removeEventListener)) listen(att.track, false, att.onEv);
  }
  attach(track) {
    if (this._disposed || !track) return false;
    this._retireAttachment();
    const att = { track, onEv: null };
    att.onEv = () => { if (this._attachment === att && !this._disposed) this._reconcile(); };
    this._attachment = att;
    if (isFn(track.addEventListener)) listen(track, true, att.onEv);
    if (!this._nodeTerminal) this._reconcile();
    return true;
  }
  detach() { this._retireAttachment(); }
  reconnect() {
    if (this._disposed || this._nodeTerminal || !this._attachment) return false;
    this.retireChain();
    return this._predicateHolds(this._attachment) ? this._connectFreshChain() : false;
  }
  setEnabled(enabled) {
    const att = this._attachment;
    if (!att || this._disposed) return false;
    if (!enabled) this.retireChain(); // retire before mutating track.enabled
    att.track.enabled = Boolean(enabled); this._reconcile();
    return true;
  }
  stopTrack() {
    const att = this._attachment;
    if (!att || this._disposed) return false;
    this._retireAttachment(); // retire the chain before track.stop
    if (isFn(att.track.stop)) att.track.stop();
    return true;
  }
  markNodeTerminal(expectedNode = undefined) {
    if (!owns(this, expectedNode)) return false;
    this._lastRetiredRef = this._node && typeof WeakRef === "function" ? new WeakRef(this._node) : null;
    this._nodeTerminal = true; this.retireChain(); this._node = null;
    return true;
  }
  replaceNode(newWorkletNode, expectedBusIdx = this._busIdx, expectedWidth = this._width) {
    if (this._disposed || !newWorkletNode || !this._nodeTerminal) return false;
    const prev = this._lastRetiredRef ? this._lastRetiredRef.deref() : null;
    if (newWorkletNode === this._node || (prev && newWorkletNode === prev)
        || (expectedBusIdx | 0) !== this._busIdx || (expectedWidth | 0) !== this._width) return false;
    this.retireChain();
    this._lastRetiredRef = null; this._node = newWorkletNode;
    this._nextGen = GEN_MIN; this._exhausted = this._nodeTerminal = false;
    this._reconcile();
    return true;
  }
  dispose(expectedNode = undefined) {
    if (!owns(this, expectedNode)) return false;
    this._disposed = this._nodeTerminal = true; this._retireAttachment();
    this._node = this._lastRetiredRef = null;
    return true;
  }
}
function cleanupFailedNode(node) {
  if (!node) return;
  if (node.port) safe(() => node.port.postMessage({ type: "dispose" }));
  disc(node);
  if (node.port) safe(() => closePort(node.port));
}
function awaitWorkletReady(node, manifest, options, state) {
  return new Promise((resolve, reject) => {
    let settled = false;
    const failOnce = (err) => { if (!settled) { settled = true; clearTimeout(timer); reject(err); } };
    const timer = setTimeout(() => failOnce(new Error("AudioWorklet startup timed out")), options.startupTimeoutMs ?? 5000);
    if (isFn(node.addEventListener))
      node.addEventListener("processorerror", (ev) =>
        failOnce(new Error(`AudioWorklet processorerror: ${ev && ev.message ? ev.message : "unknown"}`)));
    node.port.onmessage = (ev) => {
      const msg = ev.data;
      if (!msg || typeof msg !== "object") return;
      if (msg.type === "ready") {
        if (settled) return;
        try {
          state.producer = msg.variant === "shared"
            ? new SharedRingProducer(msg.memoryBuffer, manifest) : new UnsharedGrantProducer(node.port, manifest, options);
          settled = true; clearTimeout(timer); resolve(msg);
        } catch (e) { failOnce(e); }
      } else if (msg.type === "error") failOnce(new Error(`AudioWorklet startup error [${msg.code}]: ${msg.message}`));
      else if (msg.type === "grant") { if (state.producer && isFn(state.producer.onGrant)) state.producer.onGrant(); }
      else if (msg.type === "disposed") {
        state.disposedAck = true;
        if (state.resolveDispose) { const fn = state.resolveDispose; state.resolveDispose = null; fn(true); }
      } else if (msg.type === "probe_reply") {
        const id = msg.probeId ?? 0, fn = state.pendingProbes.get(id);
        if (fn) { state.pendingProbes.delete(id); fn(msg); }
      }
    };
  });
}
function createWorkletHandle(readyInfo, manifest, bus, node, inputGains, captureController, state) {
  let retirePromise = null, nextProbeId = 1;
  const handle = {
    variant: readyInfo.variant, manifest, bus, node, inputGains, producer: state.producer, captureController,
    retired: false, retainedOnTimeout: false,
    probe(timeoutMs = 200) {
      if (!handle.node) return Promise.resolve(null);
      const id = nextProbeId++;
      return new Promise((resolve) => {
        const t = setTimeout(() => { state.pendingProbes.delete(id); resolve(null); }, timeoutMs);
        state.pendingProbes.set(id, (reply) => { clearTimeout(t); resolve(reply); });
        handle.node.port.postMessage({ type: "probe", probeId: id });
      });
    },
    retire(retireOpts = {}) { // section 8.3 four-step, single-flight retirement
      if (retirePromise) return retirePromise;
      retirePromise = (async () => {
        const timeoutMs = retireOpts.timeoutMs ?? 500, keep = Boolean(retireOpts.keepAttachment), myNode = handle.node;
        if (handle.producer) handle.producer.stop();
        const ackPromise = state.disposedAck ? Promise.resolve(true) : new Promise((resolve) => {
          const t = setTimeout(() => { state.resolveDispose = null; resolve(false); }, timeoutMs);
          state.resolveDispose = (v) => { clearTimeout(t); resolve(v); };
        });
        if (myNode && myNode.port) myNode.port.postMessage({ type: "dispose" });
        const cc = handle.captureController;
        if (cc) keep ? cc.markNodeTerminal(myNode) : cc.dispose(myNode);
        if (isFn(retireOpts.disconnectUpstreams)) safe(retireOpts.disconnectUpstreams);
        handle.inputGains.forEach(disc); disc(myNode);
        const acked = await ackPromise;
        let probe = null;
        if (acked && retireOpts.runProbe) {
          const pTimeout = retireOpts.probeTimeoutMs ?? 100, pWait = retireOpts.probeIntervalMs ?? 5;
          const p1 = await handle.probe(pTimeout);
          if (p1 && pWait > 0) await new Promise((r) => setTimeout(r, pWait));
          const p2 = p1 ? await handle.probe(pTimeout) : null;
          probe = { status: probeStatus(p1, p2), first: p1, second: p2 };
        }
        if (!acked) { handle.retainedOnTimeout = true; return { ok: false, acked: false, probe: null }; }
        handle.retired = true; state.pendingProbes.clear();
        if (myNode && myNode.port) closePort(myNode.port);
        state.producer = handle.node = handle.producer = null; handle.inputGains = [];
        if (!keep) handle.captureController = null;
        return { ok: true, acked: true, probe };
      })();
      return retirePromise;
    },
  };
  return handle;
}
// Create, verify, wire, and start an AudioWorkletNode handle (section 8.3).
export async function createAdspWorklet(audioCtx, manifestInput, artifacts, options = {}) {
  must(manifestInput && manifestInput.schema === "adsp-wasm32-bundle-v1", "invalid adsp-wasm32-bundle-v1 manifest");
  const manifest = deepFreeze(JSON.parse(JSON.stringify(manifestInput)));
  const busPre = resolveBusLayout(manifest, options.busLayout || null);
  must(busPre, "manifest buses missing or disagree with caller busLayout");
  if (options.reuseCaptureController) {
    const cc = options.reuseCaptureController;
    must(busPre.hasCapture, "cannot reuse CaptureController on a kernel without capture bus");
    must(cc._nodeTerminal && cc._busIdx === busPre.capBusIdx && cc._width === busPre.capWidth,
      "reused CaptureController must have retired old node and match capture bus shape");
  }
  const picked = detectVariant(artifacts.wasmShared, artifacts.wasmUnshared, options);
  must(picked, "no supported SIMD128 wasm32 variant available");
  // Owning copy before hashing: slice() aliases the pool behind a Node Buffer, so a caller mutating
  // its bytes after handoff could otherwise swap modules between digest, compile, and fallback.
  const variant = picked.variant, bytesCopy = new Uint8Array(picked.bytes);
  const expectedSha = variant === "shared" ? manifest.artifacts.wasm_shared.sha256 : manifest.artifacts.wasm_unshared.sha256;
  const actualSha = await sha256Hex(bytesCopy);
  must(actualSha === expectedSha, `wasm object SHA-256 mismatch: got=${actualSha} want=${expectedSha}`);
  const mod = await WebAssembly.compile(bytesCopy);
  const ctxQ = Number.isInteger(audioCtx.renderQuantumSize) && audioCtx.renderQuantumSize > 0 ? audioCtx.renderQuantumSize : 0;
  const renderQuantumSize = ctxQ > 0 ? ctxQ
    : Number.isInteger(options.renderQuantumSize) && options.renderQuantumSize > 0 ? options.renderQuantumSize : 128;
  const procName = options.processorName || "adsp-audio-worklet", baseProcOpts = {
    manifest, variant, renderQuantumSize, busLayout: options.busLayout || null,
    setupParams: options.setupParams || null, setupTables: options.setupTables || null, setupBanks: options.setupBanks || null,
  };
  const makeNode = options.createWorkletNode || ((ctx, n, o) => new AudioWorkletNode(ctx, n, o));
  let node = null, bus = null;
  const spawn = (extra) => {
    const built = buildWorkletNodeOptions(manifest, options.busLayout, { ...baseProcOpts, ...extra });
    bus = built.bus;
    return makeNode(audioCtx, procName, built.opts);
  };
  try { node = spawn({ wasmModule: mod }); } // only DataCloneError earns the bytes fallback
  catch (err) {
    if (!err || err.name !== "DataCloneError") throw err;
    node = spawn({ wasmBytes: bytesCopy });
  }
  const state = { producer: null, disposedAck: false, resolveDispose: null, pendingProbes: new Map() };
  let readyInfo;
  try { readyInfo = await awaitWorkletReady(node, manifest, options, state); }
  catch (err) { cleanupFailedNode(node); throw err; }
  const inputGains = new Array(bus.inBusWidths.length).fill(null);
  let captureController = null;
  try {
    bus.inBusWidths.forEach((w, b) => {
      if (bus.inBusIsCap[b]) return;
      const g = audioCtx.createGain(); explicitGain(g, w); g.connect(node, 0, b); inputGains[b] = g;
    });
    if (bus.hasCapture) {
      if (options.reuseCaptureController) {
        if (!options.reuseCaptureController.replaceNode(node, bus.capBusIdx, bus.capWidth))
          throw new Error("CaptureController.replaceNode rejected replacement node");
        captureController = options.reuseCaptureController;
      } else captureController = new CaptureController(audioCtx, node, bus.capBusIdx, bus.capWidth, options);
    }
  } catch (err) {
    if (state.producer) state.producer.stop();
    cleanupFailedNode(node); inputGains.forEach(disc);
    throw err;
  }
  return createWorkletHandle(readyInfo, manifest, bus, node, inputGains, captureController, state);
}
