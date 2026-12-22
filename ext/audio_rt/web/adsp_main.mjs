// Alien audio_rt main-thread Web Audio loader, retirement controller, and section 8.5 capture controller
// (docs/ALIEN-AUDIO-DSP-DESIGN.md sections 5.6, 8.3, 8.5).

import { GEN_MAX, GEN_MIN, SharedRingProducer, UnsharedGrantProducer } from "./adsp_ring.mjs";
import { resolveBusLayout } from "./adsp_processor.mjs";

const safe = (fn) => { try { fn(); } catch (_) {} };

// Compute lowercase hex SHA-256 digest of a Uint8Array using WebCrypto (`globalThis.crypto.subtle`).
export async function sha256Hex(bytes) {
  const subtle = globalThis.crypto && globalThis.crypto.subtle;
  if (!subtle) throw new Error("WebCrypto crypto.subtle unavailable for SHA-256 verification");
  const view = new Uint8Array(await subtle.digest("SHA-256", bytes));
  let out = "";
  for (let i = 0; i < view.length; i++) out += view[i].toString(16).padStart(2, "0");
  return out;
}

// Probe WebAssembly SIMD128 + SharedArrayBuffer support and pick `shared` vs `unshared` (section 8.3).
export function detectVariant(bytesShared, bytesUnshared, options = {}) {
  const isolated = options.crossOriginIsolated !== undefined ? Boolean(options.crossOriginIsolated) : Boolean(globalThis.crossOriginIsolated);
  if (isolated && typeof SharedArrayBuffer !== "undefined" && bytesShared instanceof Uint8Array &&
      WebAssembly.validate(bytesShared) && options.forceVariant !== "unshared")
    return { variant: "shared", bytes: bytesShared };
  if (options.forceVariant !== "shared" && bytesUnshared instanceof Uint8Array && WebAssembly.validate(bytesUnshared))
    return { variant: "unshared", bytes: bytesUnshared };
  return null;
}

// Build section 8.3 AudioWorkletNodeOptions from manifest and validated bus layout.
export function buildWorkletNodeOptions(manifest, busLayout, processorOptions) {
  const bus = resolveBusLayout(manifest, busLayout);
  if (!bus) throw new Error("busLayout missing or disagrees with manifest");
  const nIn = bus.inBusWidths.length, outCounts = Array.from(bus.outBusWidths);
  const opts = { numberOfInputs: nIn, numberOfOutputs: outCounts.length, outputChannelCount: outCounts, processorOptions };
  if (nIn > 0) {
    let maxW = 0;
    for (let i = 0; i < nIn; i++) {
      const w = bus.inBusIsCap[i] ? bus.inBusWidths[i] + 1 : bus.inBusWidths[i];
      if (w > maxW) maxW = w;
    }
    opts.channelCountMode = "explicit";
    opts.channelInterpretation = "discrete";
    opts.channelCount = maxW;
  }
  return { opts, bus };
}

function deepFreeze(obj) {
  if (!obj || typeof obj !== "object") return obj;
  Object.freeze(obj);
  for (const k of Object.keys(obj)) deepFreeze(obj[k]);
  return obj;
}

function teardownChainNodes(merger, target, constSrc, stopConst, splitter, gain, source) {
  if (merger && target) safe(() => merger.disconnect(target));
  if (constSrc && stopConst) safe(() => constSrc.stop());
  if (constSrc) safe(() => constSrc.disconnect());
  if (splitter) safe(() => splitter.disconnect());
  if (gain) safe(() => gain.disconnect());
  if (source) safe(() => source.disconnect());
}

// Section 8.5 Capture-generation controller: strict separation between track attachments (own listeners)
// and Web Audio capture chains (fresh generation `g` in [2^23, 2^24) per connection).
export class CaptureController {
  constructor(audioCtx, workletNode, captureBusIndex, captureWidth, options = {}) {
    this._ctx = audioCtx; this._node = workletNode; this._lastRetiredRef = null;
    this._busIdx = captureBusIndex | 0; this._width = captureWidth | 0;
    this._onGenExhausted = options.onGenerationExhausted || null;
    this._createMediaSource = options.createMediaStreamSource || ((ctx, stream) => ctx.createMediaStreamSource(stream));
    this._createStream = options.createMediaStream || ((track) => new MediaStream([track]));
    this._nextGen = GEN_MIN; this._exhausted = false; this._nodeTerminal = false; this._disposed = false;
    this._attachment = null; this._chain = null; this.retiredChains = 0; this.exhaustionEvents = 0;
  }

  get activeGeneration() { return this._chain ? this._chain.gen : -1; }
  get hasActiveChain() { return this._chain !== null; }
  get hasAttachment() { return this._attachment !== null; }
  get currentNode() { return this._node; }

  _predicateHolds(att) {
    if (!att || !att.wantsCapture || this._nodeTerminal || this._disposed || !this._node) return false;
    const t = att.track;
    return Boolean(t && t.readyState === "live" && !t.muted && t.enabled);
  }

  // Retire active chain: disconnect merger edge FIRST, then stop ConstantSourceNode and drop node refs.
  retireChain() {
    const ch = this._chain;
    if (!ch) return;
    this._chain = null; ch.retired = true;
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
        if (typeof this._onGenExhausted === "function") this._onGenExhausted(this);
      }
      return false;
    }
    const gen = this._nextGen++, ctx = this._ctx, w = this._width;
    let source = null, gain = null, splitter = null, merger = null, constSrc = null, started = false;
    try {
      source = this._createMediaSource(ctx, this._createStream(att.track));
      gain = ctx.createGain();
      gain.channelCountMode = "explicit"; gain.channelCount = w; gain.channelInterpretation = "speakers";
      splitter = ctx.createChannelSplitter(w);
      merger = ctx.createChannelMerger(w + 1);
      constSrc = ctx.createConstantSource();
      constSrc.offset.value = gen;
      source.connect(gain); gain.connect(splitter);
      for (let c = 0; c < w; c++) splitter.connect(merger, c, c);
      constSrc.connect(merger, 0, w);
      constSrc.start(0); started = true;
      merger.connect(this._node, 0, this._busIdx);
    } catch (_) {
      teardownChainNodes(merger, this._node, constSrc, started, splitter, gain, source);
      return false;
    }
    this._chain = { gen, source, gain, splitter, merger, constSrc, targetNode: this._node, retired: false };
    return true;
  }

  _reconcile() {
    if (!this._predicateHolds(this._attachment)) { if (this._chain) this.retireChain(); return; }
    if (!this._chain) this._connectFreshChain();
  }

  _retireAttachment() {
    const att = this._attachment;
    if (!att) return;
    this._attachment = null; att.retired = true;
    this.retireChain();
    if (att.track && typeof att.track.removeEventListener === "function") {
      for (const ev of ["ended", "mute", "unmute"]) att.track.removeEventListener(ev, att.onEv);
    }
  }

  attach(track) {
    if (this._disposed || !track) return false;
    this._retireAttachment();
    const att = { track, wantsCapture: true, retired: false, onEv: null };
    att.onEv = () => { if (!att.retired && this._attachment === att && !this._disposed) this._reconcile(); };
    this._attachment = att;
    if (typeof track.addEventListener === "function") {
      for (const ev of ["ended", "mute", "unmute"]) track.addEventListener(ev, att.onEv);
    }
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
    if (!enabled) this.retireChain();
    att.track.enabled = Boolean(enabled);
    this._reconcile();
    return true;
  }

  stopTrack() {
    const att = this._attachment;
    if (!att || this._disposed) return false;
    this._retireAttachment();
    if (typeof att.track.stop === "function") att.track.stop();
    return true;
  }

  markNodeTerminal(expectedNode = undefined) {
    if (expectedNode !== undefined && expectedNode !== this._node) return false;
    this._lastRetiredRef = this._node && typeof WeakRef === "function" ? new WeakRef(this._node) : null;
    this._nodeTerminal = true; this.retireChain(); this._node = null;
    return true;
  }

  replaceNode(newWorkletNode, expectedBusIdx = this._busIdx, expectedWidth = this._width) {
    if (this._disposed || !newWorkletNode || !this._nodeTerminal) return false;
    const prevRetired = this._lastRetiredRef ? this._lastRetiredRef.deref() : null;
    if (newWorkletNode === this._node || (prevRetired && newWorkletNode === prevRetired)) return false;
    if ((expectedBusIdx | 0) !== this._busIdx || (expectedWidth | 0) !== this._width) return false;
    this.retireChain();
    this._lastRetiredRef = null; this._node = newWorkletNode;
    this._nextGen = GEN_MIN; this._exhausted = false; this._nodeTerminal = false;
    this._reconcile();
    return true;
  }

  dispose(expectedNode = undefined) {
    if (expectedNode !== undefined && expectedNode !== this._node) return false;
    this._disposed = true; this._nodeTerminal = true; this._retireAttachment();
    this._node = null; this._lastRetiredRef = null;
    return true;
  }
}

function cleanupFailedNode(node) {
  if (!node) return;
  if (node.port) safe(() => node.port.postMessage({ type: "dispose" }));
  safe(() => node.disconnect());
  if (node.port) safe(() => { node.port.onmessage = null; if (typeof node.port.close === "function") node.port.close(); });
}

function awaitWorkletReady(node, manifest, options, state) {
  const startupTimeoutMs = options.startupTimeoutMs ?? 5000;
  return new Promise((resolve, reject) => {
    let settled = false;
    const failOnce = (err) => { if (!settled) { settled = true; clearTimeout(timer); reject(err); } };
    const timer = setTimeout(() => failOnce(new Error("AudioWorklet startup timed out")), startupTimeoutMs);
    if (typeof node.addEventListener === "function")
      node.addEventListener("processorerror", (ev) => failOnce(new Error(`AudioWorklet processorerror: ${ev && ev.message ? ev.message : "unknown"}`)));
    node.port.onmessage = (ev) => {
      const msg = ev.data;
      if (!msg || typeof msg !== "object") return;
      if (msg.type === "ready") {
        if (settled) return;
        try {
          state.producer = msg.variant === "shared"
            ? new SharedRingProducer(msg.memoryBuffer, manifest)
            : new UnsharedGrantProducer(node.port, manifest, options);
          settled = true; clearTimeout(timer); resolve(msg);
        } catch (e) { failOnce(e); }
      } else if (msg.type === "error") failOnce(new Error(`AudioWorklet startup error [${msg.code}]: ${msg.message}`));
      else if (msg.type === "grant") { if (state.producer && typeof state.producer.onGrant === "function") state.producer.onGrant(); }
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

    // Section 8.3 4-step single-flight retirement sequence.
    retire(retireOpts = {}) {
      if (retirePromise) return retirePromise;
      retirePromise = (async () => {
        const timeoutMs = retireOpts.timeoutMs ?? 500, keepAttachment = Boolean(retireOpts.keepAttachment), myNode = handle.node;
        if (handle.producer) handle.producer.stop();
        const ackPromise = state.disposedAck ? Promise.resolve(true) : new Promise((resolve) => {
          const t = setTimeout(() => { state.resolveDispose = null; resolve(false); }, timeoutMs);
          state.resolveDispose = (v) => { clearTimeout(t); resolve(v); };
        });
        if (myNode && myNode.port) myNode.port.postMessage({ type: "dispose" });

        if (handle.captureController) {
          if (keepAttachment) handle.captureController.markNodeTerminal(myNode);
          else handle.captureController.dispose(myNode);
        }
        if (typeof retireOpts.disconnectUpstreams === "function") safe(retireOpts.disconnectUpstreams);
        for (const g of handle.inputGains) if (g) safe(() => g.disconnect());
        if (myNode) safe(() => myNode.disconnect());

        const acked = await ackPromise;
        let probeReport = null;
        if (acked && retireOpts.runProbe) {
          const pTimeout = retireOpts.probeTimeoutMs ?? 100, pWaitMs = retireOpts.probeIntervalMs ?? 5;
          const p1 = await handle.probe(pTimeout);
          if (p1 && pWaitMs > 0) await new Promise((r) => setTimeout(r, pWaitMs));
          const p2 = p1 ? await handle.probe(pTimeout) : null;
          let status = "probe_timeout";
          if (p1 && p2) {
            if (p2.postDisposeProcessCalls > p1.postDisposeProcessCalls || p2.postDisposeProcessCalls > 0) status = "invoked_after_ack";
            else if (p2.currentFrame > p1.currentFrame) status = "quiescent";
            else status = "no_progress";
          }
          probeReport = { status, first: p1, second: p2 };
        }
        if (!acked) { handle.retainedOnTimeout = true; return { ok: false, acked: false, probe: null }; }

        handle.retired = true; state.pendingProbes.clear();
        if (myNode && myNode.port) { myNode.port.onmessage = null; if (typeof myNode.port.close === "function") myNode.port.close(); }
        state.producer = null; handle.node = null; handle.inputGains = []; handle.producer = null;
        if (!keepAttachment) handle.captureController = null;
        return { ok: true, acked: true, probe: probeReport };
      })();
      return retirePromise;
    },
  };
  return handle;
}

// Create, verify, wire, and start an Alien audio_rt AudioWorkletNode handle (section 8.3).
export async function createAdspWorklet(audioCtx, manifestInput, artifacts, options = {}) {
  if (!manifestInput || manifestInput.schema !== "adsp-wasm32-bundle-v1") throw new Error("invalid adsp-wasm32-bundle-v1 manifest");
  const manifest = deepFreeze(JSON.parse(JSON.stringify(manifestInput)));
  const busPre = resolveBusLayout(manifest, options.busLayout || null);
  if (!busPre) throw new Error("manifest buses missing or disagree with caller busLayout");
  if (options.reuseCaptureController) {
    const cc = options.reuseCaptureController;
    if (!busPre.hasCapture) throw new Error("cannot reuse CaptureController on a kernel without capture bus");
    if (!cc._nodeTerminal || cc._busIdx !== busPre.capBusIdx || cc._width !== busPre.capWidth)
      throw new Error("reused CaptureController must have retired old node and match capture bus shape");
  }

  const picked = detectVariant(artifacts.wasmShared, artifacts.wasmUnshared, options);
  if (!picked) throw new Error("no supported SIMD128 wasm32 variant available");
  const variant = picked.variant, bytesCopy = picked.bytes.slice();
  const expectedSha = variant === "shared" ? manifest.artifacts.wasm_shared.sha256 : manifest.artifacts.wasm_unshared.sha256;
  const actualSha = await sha256Hex(bytesCopy);
  if (actualSha !== expectedSha) throw new Error(`wasm object SHA-256 mismatch: got=${actualSha} want=${expectedSha}`);

  const mod = await WebAssembly.compile(bytesCopy);
  const ctxQ = Number.isInteger(audioCtx.renderQuantumSize) && audioCtx.renderQuantumSize > 0 ? audioCtx.renderQuantumSize : 0;
  const renderQuantumSize = ctxQ > 0 ? ctxQ : (Number.isInteger(options.renderQuantumSize) && options.renderQuantumSize > 0 ? options.renderQuantumSize : 128);
  const procName = options.processorName || "adsp-audio-worklet";
  const baseProcOpts = {
    manifest, variant, renderQuantumSize, busLayout: options.busLayout || null,
    setupParams: options.setupParams || null, setupTables: options.setupTables || null, setupBanks: options.setupBanks || null,
  };
  const makeNode = options.createWorkletNode || ((ctx, name, nodeOpts) => new AudioWorkletNode(ctx, name, nodeOpts));

  let node = null, bus = null;
  const spawn = (extra) => {
    const built = buildWorkletNodeOptions(manifest, options.busLayout, { ...baseProcOpts, ...extra });
    bus = built.bus;
    return makeNode(audioCtx, procName, built.opts);
  };
  try { node = spawn({ wasmModule: mod }); }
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
    for (let b = 0; b < bus.inBusWidths.length; b++) {
      if (bus.inBusIsCap[b]) continue;
      const g = audioCtx.createGain();
      g.channelCountMode = "explicit"; g.channelCount = bus.inBusWidths[b]; g.channelInterpretation = "speakers";
      g.connect(node, 0, b);
      inputGains[b] = g;
    }
    if (bus.hasCapture) {
      if (options.reuseCaptureController) {
        if (!options.reuseCaptureController.replaceNode(node, bus.capBusIdx, bus.capWidth))
          throw new Error("CaptureController.replaceNode rejected replacement node");
        captureController = options.reuseCaptureController;
      } else captureController = new CaptureController(audioCtx, node, bus.capBusIdx, bus.capWidth, options);
    }
  } catch (err) {
    if (state.producer) state.producer.stop();
    cleanupFailedNode(node);
    for (const g of inputGains) if (g) safe(() => g.disconnect());
    throw err;
  }

  return createWorkletHandle(readyInfo, manifest, bus, node, inputGains, captureController, state);
}
