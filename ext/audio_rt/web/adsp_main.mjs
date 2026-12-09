// Alien audio_rt main-thread Web Audio loader, retirement controller, and §8.5 capture controller
// (docs/ALIEN-AUDIO-DSP-DESIGN.md §§5.6, 8.3, 8.5).

import {
  GEN_MAX,
  GEN_MIN,
  SharedRingProducer,
  UnsharedGrantProducer,
} from "./adsp_ring.mjs";
import { resolveBusLayout } from "./adsp_processor.mjs";

// Compute lowercase hex SHA-256 digest of a Uint8Array using WebCrypto (`globalThis.crypto.subtle`).
export async function sha256Hex(bytes) {
  const subtle = globalThis.crypto && globalThis.crypto.subtle;
  if (!subtle) throw new Error("WebCrypto crypto.subtle unavailable for SHA-256 verification");
  const digest = await subtle.digest("SHA-256", bytes);
  const view = new Uint8Array(digest);
  let out = "";
  for (let i = 0; i < view.length; i++) {
    out += view[i].toString(16).padStart(2, "0");
  }
  return out;
}

// Probe WebAssembly SIMD128 + SharedArrayBuffer support and pick `shared` vs `unshared` (§8.3).
export function detectVariant(bytesShared, bytesUnshared, options = {}) {
  const isolated = options.crossOriginIsolated !== undefined
    ? Boolean(options.crossOriginIsolated)
    : Boolean(globalThis.crossOriginIsolated);
  const canShared =
    isolated &&
    typeof SharedArrayBuffer !== "undefined" &&
    bytesShared instanceof Uint8Array &&
    WebAssembly.validate(bytesShared);
  if (canShared && options.forceVariant !== "unshared") {
    return { variant: "shared", bytes: bytesShared };
  }
  if (
    options.forceVariant !== "shared" &&
    bytesUnshared instanceof Uint8Array &&
    WebAssembly.validate(bytesUnshared)
  ) {
    return { variant: "unshared", bytes: bytesUnshared };
  }
  return null;
}

// Build §8.3 AudioWorkletNodeOptions from manifest and validated bus layout.
export function buildWorkletNodeOptions(manifest, busLayout, processorOptions) {
  const bus = resolveBusLayout(manifest, busLayout);
  if (!bus) throw new Error("busLayout missing or disagrees with manifest");

  const nIn = bus.inBusWidths.length;
  const outCounts = Array.from(bus.outBusWidths);
  const opts = {
    numberOfInputs: nIn,
    numberOfOutputs: outCounts.length,
    outputChannelCount: outCounts,
    processorOptions,
  };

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
  const keys = Object.keys(obj);
  for (let i = 0; i < keys.length; i++) deepFreeze(obj[keys[i]]);
  return obj;
}

// §8.5 Capture-generation controller: strict separation between track attachments (own listeners)
// and Web Audio capture chains (fresh generation `g` in [2^23, 2^24) per connection).
export class CaptureController {
  constructor(audioCtx, workletNode, captureBusIndex, captureWidth, options = {}) {
    this._ctx = audioCtx;
    this._node = workletNode;
    this._lastRetiredRef = null;
    this._busIdx = captureBusIndex | 0;
    this._width = captureWidth | 0;
    this._onGenExhausted = options.onGenerationExhausted || null;
    this._createMediaSource = options.createMediaStreamSource ||
      ((ctx, stream) => ctx.createMediaStreamSource(stream));
    this._createStream = options.createMediaStream ||
      ((track) => new MediaStream([track]));

    this._nextGen = GEN_MIN;
    this._exhausted = false;
    this._nodeTerminal = false;
    this._disposed = false;
    this._attachment = null;
    this._chain = null;
    this.retiredChains = 0;
    this.exhaustionEvents = 0;
  }

  get activeGeneration() {
    return this._chain ? this._chain.gen : -1;
  }

  get hasActiveChain() {
    return this._chain !== null;
  }

  get hasAttachment() {
    return this._attachment !== null;
  }

  get currentNode() {
    return this._node;
  }

  _predicateHolds(att) {
    if (!att || !att.wantsCapture || this._nodeTerminal || this._disposed || !this._node) return false;
    const t = att.track;
    return Boolean(t && t.readyState === "live" && !t.muted && t.enabled);
  }

  // Retire the active chain: disconnect merger edge FIRST, then stop ConstantSourceNode and drop node refs.
  retireChain() {
    const ch = this._chain;
    if (!ch) return;
    this._chain = null;
    ch.retired = true;
    const target = ch.targetNode;
    ch.targetNode = null;
    try { if (target) ch.merger.disconnect(target); } catch (_) {}
    try { ch.constSrc.stop(); } catch (_) {}
    try { ch.constSrc.disconnect(); } catch (_) {}
    try { ch.splitter.disconnect(); } catch (_) {}
    try { ch.gain.disconnect(); } catch (_) {}
    try { ch.source.disconnect(); } catch (_) {}
    this.retiredChains++;
  }

  _connectFreshChain() {
    const att = this._attachment;
    if (!this._predicateHolds(att)) return false;
    if (this._nextGen >= GEN_MAX) {
      if (!this._exhausted) {
        this._exhausted = true;
        this.exhaustionEvents++;
        if (typeof this._onGenExhausted === "function") {
          this._onGenExhausted(this);
        }
      }
      return false;
    }
    const gen = this._nextGen++;
    const ctx = this._ctx;
    const w = this._width;
    let source = null;
    let gain = null;
    let splitter = null;
    let merger = null;
    let constSrc = null;
    let started = false;
    try {
      const stream = this._createStream(att.track);
      source = this._createMediaSource(ctx, stream);
      gain = ctx.createGain();
      gain.channelCountMode = "explicit";
      gain.channelCount = w;
      gain.channelInterpretation = "speakers";

      splitter = ctx.createChannelSplitter(w);
      merger = ctx.createChannelMerger(w + 1);
      constSrc = ctx.createConstantSource();
      constSrc.offset.value = gen;

      source.connect(gain);
      gain.connect(splitter);
      for (let c = 0; c < w; c++) {
        splitter.connect(merger, c, c);
      }
      constSrc.connect(merger, 0, w);
      // §8.5 chain-local ordering: start ConstantSourceNode BEFORE connecting merger to worklet.
      constSrc.start(0);
      started = true;
      merger.connect(this._node, 0, this._busIdx);
    } catch (_) {
      try { if (merger && this._node) merger.disconnect(this._node); } catch (_e) {}
      try { if (constSrc && started) constSrc.stop(); } catch (_e) {}
      try { if (constSrc) constSrc.disconnect(); } catch (_e) {}
      try { if (splitter) splitter.disconnect(); } catch (_e) {}
      try { if (gain) gain.disconnect(); } catch (_e) {}
      try { if (source) source.disconnect(); } catch (_e) {}
      return false;
    }

    this._chain = {
      gen,
      source,
      gain,
      splitter,
      merger,
      constSrc,
      targetNode: this._node,
      retired: false,
    };
    return true;
  }

  _reconcile() {
    const want = this._predicateHolds(this._attachment);
    if (!want) {
      if (this._chain) this.retireChain();
      return;
    }
    if (!this._chain) {
      this._connectFreshChain();
    }
  }

  _retireAttachment() {
    const att = this._attachment;
    if (!att) return;
    this._attachment = null;
    att.retired = true;
    this.retireChain();
    if (att.track && typeof att.track.removeEventListener === "function") {
      att.track.removeEventListener("ended", att.onEnded);
      att.track.removeEventListener("mute", att.onMute);
      att.track.removeEventListener("unmute", att.onUnmute);
    }
  }

  // Attach a capture track (replaces any prior attachment cleanly; registers listeners once).
  attach(track) {
    if (this._disposed || !track) return false;
    this._retireAttachment();
    const att = {
      track,
      wantsCapture: true,
      retired: false,
      onEnded: null,
      onMute: null,
      onUnmute: null,
    };
    const handleEv = () => {
      if (att.retired || this._attachment !== att || this._disposed) return;
      this._reconcile();
    };
    att.onEnded = handleEv;
    att.onMute = handleEv;
    att.onUnmute = handleEv;
    this._attachment = att;
    if (typeof track.addEventListener === "function") {
      track.addEventListener("ended", att.onEnded);
      track.addEventListener("mute", att.onMute);
      track.addEventListener("unmute", att.onUnmute);
    }
    if (!this._nodeTerminal) {
      this._reconcile();
    }
    return true;
  }

  // Detach current capture track and remove its listeners.
  detach() {
    this._retireAttachment();
  }

  // Reconnect the current attached track through a brand-new generation chain (disconnect old first).
  reconnect() {
    if (this._disposed || this._nodeTerminal || !this._attachment) return false;
    this.retireChain();
    if (this._predicateHolds(this._attachment)) {
      return this._connectFreshChain();
    }
    return false;
  }

  // Application enable/disable (§8.5: disable disconnects BEFORE track.enabled=false; enable sets BEFORE connect).
  setEnabled(enabled) {
    const att = this._attachment;
    if (!att || this._disposed) return false;
    if (!enabled) {
      this.retireChain();
      att.track.enabled = false;
      this._reconcile();
      return true;
    }
    att.track.enabled = true;
    this._reconcile();
    return true;
  }

  // Application stop (§8.5: disconnect chain first, stop track, reconcile immediately; stop fires no `ended`).
  stopTrack() {
    const att = this._attachment;
    if (!att || this._disposed) return false;
    this._retireAttachment();
    if (typeof att.track.stop === "function") att.track.stop();
    return true;
  }

  // Mark the specified worklet node terminal before disposal (§8.3 step 2 & §8.5).
  // No-op if `expectedNode` is supplied and does not match the controller's active node.
  markNodeTerminal(expectedNode = undefined) {
    if (expectedNode !== undefined && expectedNode !== this._node) return false;
    this._lastRetiredRef = this._node && typeof WeakRef === "function" ? new WeakRef(this._node) : null;
    this._nodeTerminal = true;
    this.retireChain();
    this._node = null;
    return true;
  }

  // Move live attachment (keeping listeners intact!) onto a distinct, compatible replacement worklet node.
  // Requires the old node to have been marked terminal first, and resets generation to 2^23 on the fresh node.
  replaceNode(newWorkletNode, expectedBusIdx = this._busIdx, expectedWidth = this._width) {
    if (this._disposed || !newWorkletNode) return false;
    if (!this._nodeTerminal) return false;
    const prevRetired = this._lastRetiredRef ? this._lastRetiredRef.deref() : null;
    if (newWorkletNode === this._node || (prevRetired && newWorkletNode === prevRetired)) return false;
    if ((expectedBusIdx | 0) !== this._busIdx || (expectedWidth | 0) !== this._width) return false;
    this.retireChain();
    this._lastRetiredRef = null;
    this._node = newWorkletNode;
    this._nextGen = GEN_MIN;
    this._exhausted = false;
    this._nodeTerminal = false;
    this._reconcile();
    return true;
  }

  // Permanently dispose the controller and any attachment/listeners (scoped to `expectedNode` when provided).
  dispose(expectedNode = undefined) {
    if (expectedNode !== undefined && expectedNode !== this._node && this._node !== null) return false;
    this._disposed = true;
    this._nodeTerminal = true;
    this._retireAttachment();
    this._node = null;
    this._lastRetiredRef = null;
    return true;
  }
}

function cleanupFailedNode(node) {
  if (!node) return;
  try { if (node.port) node.port.postMessage({ type: "dispose" }); } catch (_) {}
  try { node.disconnect(); } catch (_) {}
  try {
    if (node.port) {
      node.port.onmessage = null;
      if (typeof node.port.close === "function") node.port.close();
    }
  } catch (_) {}
}

// Create, verify, wire, and start an Alien audio_rt AudioWorkletNode handle (§8.3).
export async function createAdspWorklet(audioCtx, manifestInput, artifacts, options = {}) {
  if (!manifestInput || manifestInput.schema !== "adsp-wasm32-bundle-v1") {
    throw new Error("invalid adsp-wasm32-bundle-v1 manifest");
  }
  // Deep-freeze one immutable manifest snapshot used identically by main thread and processor.
  const manifest = deepFreeze(JSON.parse(JSON.stringify(manifestInput)));
  const busPre = resolveBusLayout(manifest, options.busLayout || null);
  if (!busPre) {
    throw new Error("manifest buses missing or disagree with caller busLayout");
  }
  if (options.reuseCaptureController) {
    const cc = options.reuseCaptureController;
    if (!busPre.hasCapture) {
      throw new Error("cannot reuse CaptureController on a kernel without capture bus");
    }
    if (!cc._nodeTerminal || cc._busIdx !== busPre.capBusIdx || cc._width !== busPre.capWidth) {
      throw new Error("reused CaptureController must have retired old node and match capture bus shape");
    }
  }

  const picked = detectVariant(artifacts.wasmShared, artifacts.wasmUnshared, options);
  if (!picked) {
    throw new Error("no supported SIMD128 wasm32 variant available");
  }
  const variant = picked.variant;
  // Private copy before hashing closes any TOCTOU mutation window across await boundaries.
  const bytesCopy = picked.bytes.slice();
  const expectedSha = variant === "shared"
    ? manifest.artifacts.wasm_shared.sha256
    : manifest.artifacts.wasm_unshared.sha256;
  const actualSha = await sha256Hex(bytesCopy);
  if (actualSha !== expectedSha) {
    throw new Error(`wasm object SHA-256 mismatch: got=${actualSha} want=${expectedSha}`);
  }

  const mod = await WebAssembly.compile(bytesCopy);
  // Prefer the context's actual renderQuantumSize whenever exposed (§8.3).
  const ctxQ = Number.isInteger(audioCtx.renderQuantumSize) && audioCtx.renderQuantumSize > 0
    ? audioCtx.renderQuantumSize
    : 0;
  const renderQuantumSize = ctxQ > 0
    ? ctxQ
    : (Number.isInteger(options.renderQuantumSize) && options.renderQuantumSize > 0 ? options.renderQuantumSize : 128);
  const procName = options.processorName || "adsp-audio-worklet";
  const baseProcOpts = {
    manifest,
    variant,
    renderQuantumSize,
    busLayout: options.busLayout || null,
    setupParams: options.setupParams || null,
    setupTables: options.setupTables || null,
    setupBanks: options.setupBanks || null,
  };

  const makeNode = options.createWorkletNode ||
    ((ctx, name, nodeOpts) => new AudioWorkletNode(ctx, name, nodeOpts));

  let node = null;
  let bus = null;
  try {
    const built = buildWorkletNodeOptions(manifest, options.busLayout, {
      ...baseProcOpts,
      wasmModule: mod,
    });
    bus = built.bus;
    node = makeNode(audioCtx, procName, built.opts);
  } catch (err) {
    if (!err || err.name !== "DataCloneError") throw err;
    // §8.3 fallback where a browser refuses to clone WebAssembly.Module: pass private bytes copy.
    const built = buildWorkletNodeOptions(manifest, options.busLayout, {
      ...baseProcOpts,
      wasmBytes: bytesCopy,
    });
    bus = built.bus;
    node = makeNode(audioCtx, procName, built.opts);
  }

  const startupTimeoutMs = options.startupTimeoutMs ?? 5000;
  let producer = null;
  let disposedAck = false;
  let resolveDispose = null;
  let nextProbeId = 1;
  const pendingProbes = new Map();

  let readyInfo;
  try {
    readyInfo = await new Promise((resolve, reject) => {
      let settled = false;
      const failOnce = (err) => {
        if (settled) return;
        settled = true;
        clearTimeout(timer);
        reject(err);
      };
      const timer = setTimeout(() => {
        failOnce(new Error("AudioWorklet startup timed out"));
      }, startupTimeoutMs);

      if (typeof node.addEventListener === "function") {
        node.addEventListener("processorerror", (ev) => {
          failOnce(new Error(`AudioWorklet processorerror: ${ev && ev.message ? ev.message : "unknown"}`));
        });
      }

      node.port.onmessage = (ev) => {
        const msg = ev.data;
        if (!msg || typeof msg !== "object") return;
        if (msg.type === "ready") {
          if (settled) return;
          try {
            if (msg.variant === "shared") {
              producer = new SharedRingProducer(msg.memoryBuffer, manifest);
            } else {
              producer = new UnsharedGrantProducer(node.port, manifest, options);
            }
            settled = true;
            clearTimeout(timer);
            resolve(msg);
          } catch (e) {
            failOnce(e);
          }
        } else if (msg.type === "error") {
          failOnce(new Error(`AudioWorklet startup error [${msg.code}]: ${msg.message}`));
        } else if (msg.type === "grant") {
          if (producer && typeof producer.onGrant === "function") producer.onGrant();
        } else if (msg.type === "disposed") {
          disposedAck = true;
          if (resolveDispose) {
            const fn = resolveDispose;
            resolveDispose = null;
            fn(true);
          }
        } else if (msg.type === "probe_reply") {
          const id = msg.probeId ?? 0;
          const fn = pendingProbes.get(id);
          if (fn) {
            pendingProbes.delete(id);
            fn(msg);
          }
        }
      };
    });
  } catch (err) {
    cleanupFailedNode(node);
    node = null;
    producer = null;
    throw err;
  }

  // Create and wire per-bus GainNodes & CaptureController ONLY after processor reports ready (§8.3).
  const inputGains = new Array(bus.inBusWidths.length).fill(null);
  let captureController = null;
  try {
    for (let b = 0; b < bus.inBusWidths.length; b++) {
      if (bus.inBusIsCap[b]) continue;
      const g = audioCtx.createGain();
      g.channelCountMode = "explicit";
      g.channelCount = bus.inBusWidths[b];
      g.channelInterpretation = "speakers";
      g.connect(node, 0, b);
      inputGains[b] = g;
    }
    if (bus.hasCapture) {
      if (options.reuseCaptureController) {
        const ok = options.reuseCaptureController.replaceNode(node, bus.capBusIdx, bus.capWidth);
        if (!ok) throw new Error("CaptureController.replaceNode rejected replacement node");
        captureController = options.reuseCaptureController;
      } else {
        captureController = new CaptureController(audioCtx, node, bus.capBusIdx, bus.capWidth, options);
      }
    }
  } catch (err) {
    if (producer) producer.stop();
    cleanupFailedNode(node);
    for (let i = 0; i < inputGains.length; i++) {
      if (inputGains[i]) { try { inputGains[i].disconnect(); } catch (_) {} }
    }
    node = null;
    producer = null;
    throw err;
  }

  let retirePromise = null;
  const handle = {
    variant: readyInfo.variant,
    manifest,
    bus,
    node,
    inputGains,
    producer,
    captureController,
    retired: false,
    retainedOnTimeout: false,

    probe(timeoutMs = 200) {
      if (!handle.node) return Promise.resolve(null);
      const id = nextProbeId++;
      return new Promise((resolve) => {
        const t = setTimeout(() => {
          pendingProbes.delete(id);
          resolve(null);
        }, timeoutMs);
        pendingProbes.set(id, (reply) => {
          clearTimeout(t);
          resolve(reply);
        });
        handle.node.port.postMessage({ type: "probe", probeId: id });
      });
    },

    // §8.3 4-step single-flight retirement sequence.
    retire(retireOpts = {}) {
      if (retirePromise) return retirePromise;
      retirePromise = (async () => {
        const timeoutMs = retireOpts.timeoutMs ?? 500;
        const upstreamDisconnect = retireOpts.disconnectUpstreams || null;
        const keepAttachment = Boolean(retireOpts.keepAttachment);
        const myNode = handle.node;

        // Step 1: stop producer and post dispose.
        if (handle.producer) handle.producer.stop();
        const ackPromise = disposedAck
          ? Promise.resolve(true)
          : new Promise((resolve) => {
            const t = setTimeout(() => {
              resolveDispose = null;
              resolve(false);
            }, timeoutMs);
            resolveDispose = (v) => {
              clearTimeout(t);
              resolve(v);
            };
          });
        if (myNode && myNode.port) {
          myNode.port.postMessage({ type: "dispose" });
        }

        // Step 2: retire capture chain (only if controller owns myNode) & disconnect graph edges exception-safely.
        if (handle.captureController) {
          if (keepAttachment) handle.captureController.markNodeTerminal(myNode);
          else handle.captureController.dispose(myNode);
        }
        if (typeof upstreamDisconnect === "function") {
          try { upstreamDisconnect(); } catch (_) {}
        }
        for (let i = 0; i < handle.inputGains.length; i++) {
          if (handle.inputGains[i]) {
            try { handle.inputGains[i].disconnect(); } catch (_) {}
          }
        }
        if (myNode) {
          try { myNode.disconnect(); } catch (_) {}
        }

        // Step 3: wait for bounded disposal ack; optional 2-point diagnostic probe.
        const acked = await ackPromise;
        let probeReport = null;
        if (acked && retireOpts.runProbe) {
          const pTimeout = retireOpts.probeTimeoutMs ?? 100;
          const pWaitMs = retireOpts.probeIntervalMs ?? 5;
          const p1 = await handle.probe(pTimeout);
          if (p1 && pWaitMs > 0) {
            await new Promise((r) => setTimeout(r, pWaitMs));
          }
          const p2 = p1 ? await handle.probe(pTimeout) : null;
          let status = "probe_timeout";
          if (p1 && p2) {
            if (p2.postDisposeProcessCalls > p1.postDisposeProcessCalls || p2.postDisposeProcessCalls > 0) {
              status = "invoked_after_ack";
            } else if (p2.currentFrame > p1.currentFrame) {
              status = "quiescent";
            } else {
              status = "no_progress";
            }
          }
          probeReport = { status, first: p1, second: p2 };
        }
        if (!acked) {
          handle.retainedOnTimeout = true;
          return { ok: false, acked: false, probe: null };
        }

        // Step 4: close port and drop EVERY reference to node, gains, port handler, and producer.
        handle.retired = true;
        pendingProbes.clear();
        if (myNode && myNode.port) {
          myNode.port.onmessage = null;
          if (typeof myNode.port.close === "function") {
            myNode.port.close();
          }
        }
        node = null;
        producer = null;
        handle.node = null;
        handle.inputGains = [];
        handle.producer = null;
        if (!keepAttachment) handle.captureController = null;
        return { ok: true, acked: true, probe: probeReport };
      })();
      return retirePromise;
    },
  };

  return handle;
}
