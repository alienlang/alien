// tests/audio_rt/web_worklet_shim.mjs -- Thin Node(V8)/Bun(JSC) host & --trace-gc shim for tests/audio_rt/web_worklet_checks.aln.
import fs from "node:fs";
import { webcrypto } from "node:crypto";
import {
  ADSP_ERR_FULL, ADSP_EV_STRIDE, EV_BANK, EV_BANK_COEF, EV_FLAG_HEAD, EV_FLAG_MEMBER,
  EV_FLAG_SINGLE, EV_PARAM, EV_PARAM_GROUP, GEN_MAX, GEN_MIN, MAX_REL_OFFSET,
  UnsharedGrantProducer, writeEventRecord,
} from "../../ext/audio_rt/web/adsp_ring.mjs";
import { createAdspProcessorClass } from "../../ext/audio_rt/web/adsp_processor.mjs";
import { createAdspWorklet } from "../../ext/audio_rt/web/adsp_main.mjs";

if (!globalThis.crypto || !globalThis.crypto.subtle) globalThis.crypto = webcrypto;
const engine = typeof Bun !== "undefined" ? `bun-${Bun.version}` : `node-${process.version}`;
const loadBundle = (e) => ({ manifest: JSON.parse(fs.readFileSync(e.manifest, "utf8")), wasmUnshared: new Uint8Array(fs.readFileSync(e.unshared)), wasmShared: new Uint8Array(fs.readFileSync(e.shared)) });
const flushMt = async (n = 10) => { for (let i = 0; i < n; i++) await Promise.resolve(); };
const catchStr = async (fn) => { try { await fn(); return ""; } catch (e) { return String(e); } };

function makePortPair() {
  let closed = false;
  const mk = (other) => {
    const q = []; let h = null, sch = false;
    const drain = () => { sch = false; while (!closed && h && q.length) h({ data: q.shift() }); };
    return {
      get onmessage() { return h; },
      set onmessage(fn) { h = fn; if (fn && q.length && !sch) { sch = true; queueMicrotask(drain); } },
      postMessage(d) { if (!closed) other()._enq(d); },
      _enq(d) { if (!closed) { q.push(d); if (h && !sch) { sch = true; queueMicrotask(drain); } } },
      close() { closed = true; }, get isClosed() { return closed; },
    };
  };
  let b; const a = mk(() => b); b = mk(() => a); return [a, b];
}

class FakeTrack {
  constructor(sv = 0.25, opts = {}, log = null) {
    this.readyState = opts.readyState || "live"; this.muted = Boolean(opts.muted);
    this._enabled = opts.enabled !== undefined ? Boolean(opts.enabled) : true;
    this.sampleValue = sv; this._ls = new Map(); this.stopCalls = 0; this._log = log;
  }
  get enabled() { return this._enabled; }
  set enabled(v) { this._enabled = Boolean(v); if (this._log) this._log.push(`track.enabled=${this._enabled}`); }
  addEventListener(t, fn) { if (!this._ls.has(t)) this._ls.set(t, new Set()); this._ls.get(t).add(fn); }
  removeEventListener(t, fn) { this._ls.get(t)?.delete(fn); }
  emit(t) { for (const fn of Array.from(this._ls.get(t) || [])) fn({ type: t, target: this }); }
  setMuted(v) { this.muted = Boolean(v); this.emit(this.muted ? "mute" : "unmute"); }
  endTrack() { this.readyState = "ended"; this.emit("ended"); }
  stop() { if (this._log) this._log.push("track.stop"); this.stopCalls++; this.readyState = "ended"; }
}

class FakeAudioNode {
  constructor(kind, log = null) {
    this.kind = kind; this.outgoing = []; this.incoming = new Map();
    this.channelCountMode = "max"; this.channelCount = 2; this.channelInterpretation = "speakers";
    this.disconnected = false; this._log = log;
  }
  connect(dest, outIdx = 0, inIdx = 0) {
    if (this._log && this.kind === "merger" && dest?.kind === "worklet") this._log.push("merger.connect");
    this.outgoing.push({ dest, outIdx, inIdx }); dest?._addIncoming?.(this, outIdx, inIdx); return dest;
  }
  disconnect(dest) {
    if (this._log && this.kind === "merger" && dest?.kind === "worklet") this._log.push("merger.disconnect");
    if (!dest) { for (const e of this.outgoing) e.dest?._removeIncoming?.(this, e.inIdx); this.outgoing = []; this.disconnected = true; return; }
    this.outgoing = this.outgoing.filter((e) => { if (e.dest === dest) { dest._removeIncoming?.(this, e.inIdx); return false; } return true; });
  }
  _addIncoming(src, outIdx, inIdx) { this.incoming.set(inIdx, { src, outIdx }); }
  _removeIncoming(src, inIdx) { if (this.incoming.get(inIdx)?.src === src) this.incoming.delete(inIdx); }
}

class FakeAudioContext {
  constructor(sr = 48000, rq = 128, log = null) { this.sampleRate = sr; this.renderQuantumSize = rq; this.currentFrame = 0; this.state = "running"; this.lastCreatedNode = null; this._log = log; }
  createGain() { return new FakeAudioNode("gain", this._log); }
  createChannelSplitter(n) { const x = new FakeAudioNode("splitter", this._log); x.n = n; return x; }
  createChannelMerger(n) { const x = new FakeAudioNode("merger", this._log); x.n = n; return x; }
  createConstantSource() {
    const x = new FakeAudioNode("const", this._log); x.offset = { value: 1 }; x.started = false; x.stopped = false;
    x.start = () => { x.started = true; if (this._log) this._log.push("const.start"); };
    x.stop = () => { x.stopped = true; if (this._log) this._log.push("const.stop"); }; return x;
  }
  createMediaStreamSource(stream) { const x = new FakeAudioNode("media", this._log); x.stream = stream; x.track = stream.tracks[0]; return x; }
  createWorkletNode(_n, opts, { rejectModuleClone = false, throwOther = null, deferDispose = null, dropDispose = false } = {}) {
    if (throwOther) throw throwOther;
    if (rejectModuleClone && opts.processorOptions?.wasmModule) { const e = new Error("cannot clone WebAssembly.Module"); e.name = "DataCloneError"; throw e; }
    const [mp, wp] = makePortPair();
    const ProcCls = createAdspProcessorClass(class { constructor() { this.port = wp; } }, () => this.sampleRate, () => this.currentFrame);
    const proc = new ProcCls(opts);
    if (dropDispose || deferDispose) {
      const orig = wp.onmessage;
      wp.onmessage = (ev) => { if (ev.data?.type === "dispose") { if (deferDispose) deferDispose.release = () => orig(ev); return; } orig(ev); };
    }
    const node = new FakeAudioNode("worklet", this._log);
    node.port = mp; node.opts = opts; node.processor = proc; node.incomingByBus = new Map();
    node._addIncoming = (src, outIdx, inIdx) => { if (!node.incomingByBus.has(inIdx)) node.incomingByBus.set(inIdx, []); node.incomingByBus.get(inIdx).push({ src, outIdx }); };
    node._removeIncoming = (src, inIdx) => { const a = node.incomingByBus.get(inIdx); if (a) node.incomingByBus.set(inIdx, a.filter((e) => e.src !== src)); };
    this.lastCreatedNode = node; return node;
  }
}

function renderCapture(mergers, capW, frames) {
  if (!mergers?.length) return [];
  const out = Array.from({ length: capW + 1 }, () => new Float32Array(frames));
  for (const m of mergers) {
    const cSrc = m.incoming.get(capW)?.src;
    const gv = cSrc && cSrc.started && !cSrc.stopped ? cSrc.offset.value : 0;
    const sv = m.incoming.get(0)?.src?.incoming.get(0)?.src?.incoming.get(0)?.src?.track?.sampleValue ?? 0;
    for (let c = 0; c < capW; c++) out[c].fill(out[c][0] + sv);
    for (let f = 0; f < frames; f++) out[capW][f] += gv;
  }
  return out;
}

const wasmNativePush = (ex, man, evs) => {
  const dv = new DataView(ex.memory.buffer), mb = man.wasm_offsets.mailbox >>> 0;
  for (let i = 0; i < evs.length; i++) { const e = evs[i]; writeEventRecord(dv, mb + i * ADSP_EV_STRIDE, e.kind, e.flags, e.target, e.when, e.group, e.value); }
  return ex.ring_push_n(evs.length) | 0;
};

async function runFunctional(spec) {
  const bGain = loadBundle(spec.gain_mix), bGainR7 = loadBundle(spec.gain_mix_r7), bGain64 = loadBundle(spec.gain_mix_64);
  const bBiq = loadBundle(spec.biquad8), bWhole = loadBundle(spec.whole_bank), bSynth = loadBundle(spec.synth64);
  const bTwoBus = loadBundle(spec.two_bus), bDuplex = loadBundle(spec.duplex);
  const mkNode = (c, n, o) => c.createWorkletNode(n, o);

  // 1. Startup fail-closed
  const ctx1 = new FakeAudioContext(48000, 128);
  const tampered = bGain.wasmUnshared.slice(); tampered[tampered.length - 1] ^= 1;
  const errSha = await catchStr(() => createAdspWorklet(ctx1, bGain.manifest, { wasmUnshared: tampered }, { forceVariant: "unshared", createWorkletNode: mkNode }));
  const mutBuf = bGain.wasmUnshared.slice();
  const pMut = createAdspWorklet(ctx1, bGain.manifest, { wasmUnshared: mutBuf }, { forceVariant: "unshared", createWorkletNode: (c, n, o) => c.createWorkletNode(n, o, { rejectModuleClone: true }) });
  mutBuf.fill(0); const hMut = await pMut; const mutVar = hMut.variant; await hMut.retire();
  const badMan = JSON.parse(JSON.stringify(bGain.manifest)); badMan.artifacts.wasm_unshared.sha256 = bGainR7.manifest.artifacts.wasm_unshared.sha256;
  const errLayout = await catchStr(() => createAdspWorklet(ctx1, badMan, { wasmUnshared: bGainR7.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkNode }));
  const failPortClosed = ctx1.lastCreatedNode.port.isClosed;
  const mutErrs = [];
  for (const fn of [(m) => { m.wasm_offsets.io_in[0] += 4; }, (m) => { m.wasm_offsets.table_stage[0] += 4; m.tables[0].stage_offset += 4; },
    (m) => { m.wasm_offsets.bank_stage[0] += 8; }, (m) => { m.wasm_offsets.ring = m.wasm_offsets.io_in[0]; }, (m) => { m.header_offsets.prod = 132; }]) {
    const mb = JSON.parse(JSON.stringify(bWhole.manifest)); fn(mb);
    mutErrs.push(await catchStr(() => createAdspWorklet(ctx1, mb, { wasmUnshared: bWhole.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkNode })));
  }
  const errQ64 = await catchStr(() => createAdspWorklet(ctx1, bGain64.manifest, { wasmUnshared: bGain64.wasmUnshared }, { forceVariant: "unshared", renderQuantumSize: 64, createWorkletNode: mkNode }));
  const [mp0, wp0] = makePortPair();
  const P0 = createAdspProcessorClass(class { constructor() { this.port = wp0; } }, () => 12345, () => 0);
  const bp0 = new P0({ processorOptions: { manifest: bGain.manifest, variant: "unshared", wasmBytes: bGain.wasmUnshared, renderQuantumSize: 128 } });
  const sOut = [[new Float32Array(128).fill(9.0), new Float32Array(128).fill(9.0)]];
  const badSrOk = bp0.process([], sOut, {}) === true && sOut[0][0][0] === 0; mp0.close();
  let otherCalls = 0;
  const errOther = await catchStr(() => createAdspWorklet(ctx1, bGain.manifest, { wasmUnshared: bGain.wasmUnshared }, {
    forceVariant: "unshared", createWorkletNode: (c, n, o) => { otherCalls++; const e = new Error("NotSupported"); e.name = "NotSupportedError"; return c.createWorkletNode(n, o, { throwOther: e }); },
  }));
  const g1 = { errSha, mutVar, errLayout, failPortClosed, mutErrs, errQ64, badSrOk, otherCalls, errOther };

  // 2. _applySetup
  const ctx2 = new FakeAudioContext(48000, 128);
  const hGood = await createAdspWorklet(ctx2, bWhole.manifest, { wasmUnshared: bWhole.wasmUnshared }, {
    forceVariant: "unshared", setupTables: [{ id: 0, values: new Float32Array(16).fill(0.5) }],
    setupBanks: [{ id: 0, coeffs: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0] }], createWorkletNode: mkNode,
  });
  const goodVar = hGood.variant; await hGood.retire();
  const [mp2, wp2] = makePortPair(); const msgs2 = []; mp2.onmessage = (ev) => msgs2.push(ev.data);
  const P2 = createAdspProcessorClass(class { constructor() { this.port = wp2; } }, () => 48000, () => 0);
  const bp2 = new P2({ processorOptions: { manifest: bWhole.manifest, variant: "unshared", wasmModule: new WebAssembly.Module(bWhole.wasmUnshared), renderQuantumSize: 128, setupTables: [{ id: 0, values: new Float32Array(32).fill(99.0) }] } });
  await flushMt();
  const overTblRej = !bp2._ready && msgs2.some((x) => x.type === "error" && x.code === "SETUP_TABLE");
  msgs2.length = 0;
  new P2({ processorOptions: { manifest: bGain.manifest, variant: "unshared", wasmBytes: bGain.wasmUnshared, renderQuantumSize: 128, setupParams: [{ id: 4294967296, value: 0.25 }] } });
  await flushMt();
  const aliasIdRej = msgs2.some((x) => x.type === "error" && x.code === "SETUP_PARAM"); mp2.close();
  const g2 = { goodVar, overTblRej, aliasIdRej };

  // 3. Synth64 & Two-bus
  const ctx3 = new FakeAudioContext(48000, 128);
  const hSyn = await createAdspWorklet(ctx3, bSynth.manifest, { wasmShared: bSynth.wasmShared, wasmUnshared: bSynth.wasmUnshared }, { crossOriginIsolated: true, createWorkletNode: mkNode });
  const synNoIn = hSyn.node.opts.numberOfInputs === 0 && !("channelCount" in hSyn.node.opts) && hSyn.inputGains.length === 0;
  const sOut3 = [[new Float32Array(128), new Float32Array(128)]]; hSyn.node.processor.process([], sOut3, {});
  let synMax = 0; for (let i = 0; i < 128; i++) synMax = Math.max(synMax, Math.abs(sOut3[0][0][i])); await hSyn.retire();
  const h2b = await createAdspWorklet(ctx3, bTwoBus.manifest, { wasmUnshared: bTwoBus.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkNode });
  const twoCh = [h2b.inputGains[0].channelCount, h2b.inputGains[1].channelCount];
  const out2 = [[new Float32Array(128)], Array.from({ length: 6 }, () => new Float32Array(128))];
  h2b.node.processor.process([[new Float32Array(128).fill(1.0)], Array.from({ length: 6 }, (_, c) => new Float32Array(128).fill(c + 2))], out2, {});
  const twoVals = [out2[0][0][0], ...out2[1].map((a) => a[0])]; await h2b.retire();
  const errBus = await catchStr(() => createAdspWorklet(ctx3, bTwoBus.manifest, { wasmUnshared: bTwoBus.wasmUnshared }, { forceVariant: "unshared", busLayout: { inputs: [{ kind: "audio", width: 7 }], outputs: [{ kind: "audio", width: 7 }] }, createWorkletNode: mkNode }));
  const g3 = { synNoIn, synMax, synFin: Number.isFinite(synMax), twoCh, twoVals, errBus };

  // 4. SharedRingProducer vs Wasm differential conformance
  const ctx4 = new FakeAudioContext(48000, 128);
  const hJs = await createAdspWorklet(ctx4, bBiq.manifest, { wasmShared: bBiq.wasmShared }, { crossOriginIsolated: true, forceVariant: "shared", createWorkletNode: mkNode });
  const exNat = new WebAssembly.Instance(new WebAssembly.Module(bBiq.wasmUnshared)).exports;
  const natBiqInit = exNat.init(48000);
  const mkSec = (base, wh) => [{ kind: EV_BANK, flags: EV_FLAG_HEAD, target: 0, when: wh, group: 6, value: 0 }, ...Array.from({ length: 5 }, (_, j) => ({ kind: EV_BANK_COEF, flags: EV_FLAG_MEMBER, target: base + j, when: wh, group: 0, value: j === 0 ? 1.0 : 0.0 }))];
  const goodB = mkSec(0, 4), dupB = mkSec(0, 4), decB = mkSec(5, 4), splB = mkSec(0, 4).slice(0, 4), badF = mkSec(0, 4), nanB = mkSec(0, 8);
  dupB[2].target = 0; decB[2].target = 4; splB[0].group = 4; badF[5].when = 9; nanB[1].value = Number.NaN;
  const batches = [goodB, dupB, decB, splB, badF, [{ kind: EV_BANK, flags: EV_FLAG_HEAD, target: 0, when: 4, group: 0, value: 0 }, ...mkSec(0, 4)], [{ kind: EV_BANK, flags: EV_FLAG_HEAD, target: 0, when: 4, group: bBiq.manifest.group_cap + 1, value: 0 }, ...mkSec(0, 4)], nanB];
  const diffBiq = batches.map((b) => [hJs.producer.pushBatch(b), wasmNativePush(exNat, bBiq.manifest, b)]);
  const ringOff = bBiq.manifest.wasm_offsets.ring, snap0 = new Uint8Array(hJs.node.processor._memBuf.slice(ringOff, ringOff + 192));
  const rcNull = hJs.producer.pushBatch([goodB[0], null]);
  const bigB = goodB.map((e) => ({ ...e })); bigB[0].value = 1n;
  const rcBig = hJs.producer.pushBatch(bigB);
  const slabUnch = snap0.every((v, i) => v === new Uint8Array(hJs.node.processor._memBuf.slice(ringOff, ringOff + 192))[i]);
  await hJs.retire();
  const hW = await createAdspWorklet(ctx4, bWhole.manifest, { wasmShared: bWhole.wasmShared }, { crossOriginIsolated: true, forceVariant: "shared", createWorkletNode: mkNode });
  const exW = new WebAssembly.Instance(new WebAssembly.Module(bWhole.wasmUnshared)).exports;
  const natWInit = exW.init(48000), oneS = mkSec(0, 0);
  const wholePart = [hW.producer.pushBatch(oneS), wasmNativePush(exW, bWhole.manifest, oneS)];
  const fullW = [{ kind: EV_BANK, flags: EV_FLAG_HEAD, target: 0, when: 0, group: 11, value: 0 }, ...Array.from({ length: 10 }, (_, j) => ({ kind: EV_BANK_COEF, flags: EV_FLAG_MEMBER, target: j, when: 0, group: 0, value: j % 5 === 0 ? 0.5 : 0.0 }))];
  const wholeFull = [hW.producer.pushBatch(fullW), wasmNativePush(exW, bWhole.manifest, fullW)];
  const wOut = [[new Float32Array(128)]]; hW.node.processor.process([[new Float32Array(128).fill(1.0)]], wOut, {});
  const wholeVal = wOut[0][0][0]; await hW.retire();
  const hg = await createAdspWorklet(ctx4, bGain.manifest, { wasmShared: bGain.wasmShared }, { crossOriginIsolated: true, forceVariant: "shared", createWorkletNode: mkNode });
  const exG = new WebAssembly.Instance(new WebAssembly.Module(bGain.wasmUnshared)).exports; exG.init(48000);
  const pg3 = [{ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: 0, when: 2, group: 3, value: 0 }, { kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 0, when: 2, group: 0, value: 0.25 }, { kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 1, when: 2, group: 0, value: 0.75 }];
  const pg1 = [{ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: 0, when: 2, group: 1, value: 0 }];
  const diffPg3 = [hg.producer.pushBatch(pg3), wasmNativePush(exG, bGain.manifest, pg3)];
  const diffPg1 = [hg.producer.pushBatch(pg1), wasmNativePush(exG, bGain.manifest, pg1)];
  const gOut = [[new Float32Array(128), new Float32Array(128)]]; hg.node.processor.process([[new Float32Array(128).fill(1.0), new Float32Array(128).fill(1.0)]], gOut, {});
  const pgVals = [gOut[0][0][2], gOut[0][1][2]]; hg.producer.stop(); const stopPos = hg.producer.position(); await hg.retire();
  const g4 = { natBiqInit, diffBiq, rcNull, rcBig, slabUnch, natWInit, wholePart, wholeFull, wholeVal, diffPg3, diffPg1, pgVals, stopPos };

  // 5. Unshared single-grant protocol
  const badNan = (() => { try { new UnsharedGrantProducer({}, bGain.manifest, { maxQueuedUnits: NaN }); return false; } catch (_) { return true; } })();
  const badInf = (() => { try { new UnsharedGrantProducer({}, bGain.manifest, { maxQueuedUnits: Infinity }); return false; } catch (_) { return true; } })();
  const ctx5 = new FakeAudioContext(48000, 128);
  const hu = await createAdspWorklet(ctx5, bGain.manifest, { wasmUnshared: bGain.wasmUnshared }, { forceVariant: "unshared", maxQueuedUnits: 2, createWorkletNode: mkNode });
  await flushMt();
  const initG = [hu.producer.grantsReceived, hu.producer.hasGrant];
  const rcPgEnq = hu.producer.enqueueUnit([{ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: 0, offset: 200, group: 3, value: 0 }, { kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 0, offset: 200, group: 0, value: 0.25 }, { kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 1, offset: 200, group: 0, value: 0.5 }]);
  await flushMt();
  const lead200 = [hu.node.processor._lead, hu.producer.grantsReceived];
  const origP = hu.node.processor._ex.process; hu.node.processor._ex = { ...hu.node.processor._ex, process: () => -2 };
  const in1 = [[new Float32Array(128).fill(1.0), new Float32Array(128).fill(1.0)]], out1 = [[new Float32Array(128).fill(9.0), new Float32Array(128).fill(9.0)]];
  hu.node.processor.process(in1, out1, {});
  const kernRej = [hu.node.processor.kernelErrors, hu.node.processor._lead, out1[0][0][0]];
  hu.node.processor._ex = { ...hu.node.processor._ex, process: origP };
  const rcEnq2 = hu.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 0, group: 0, value: 0.75 }]);
  await flushMt(); const raisedSt = hu.node.processor.raisedStamps;
  hu.node.processor.process(in1, out1, {}); hu.node.processor.process(in1, out1, {});
  const unshVals = [out1[0][0][127], out1[0][1][127]];
  const badRegrants = [];
  for (const bev of [[{ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: 0, offset: 0, group: 2, value: 0 }, null], [{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 0, group: 0, value: 1n }], [{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: MAX_REL_OFFSET, group: 0, value: 0.5 }], [{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 10, group: 0, value: 0.5 }, { kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 5, group: 0, value: 0.5 }]]) {
    const gb = hu.producer.grantsReceived; hu.producer.hasGrant = false; hu.node.port.postMessage({ type: "answer", events: bev }); await flushMt();
    badRegrants.push(hu.producer.grantsReceived === gb + 1 && hu.producer.hasGrant);
  }
  const origPush = hu.node.processor._ex.ring_push_n; hu.node.processor._ex = { ...hu.node.processor._ex, ring_push_n: () => ADSP_ERR_FULL };
  hu.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 50, group: 0, value: 0.5 }]); await flushMt();
  const pushFailLead = hu.node.processor._lead; hu.node.processor._ex = { ...hu.node.processor._ex, ring_push_n: origPush };
  new Uint32Array(hu.node.processor._memBuf)[((bGain.manifest.slab_offset >>> 0) + (bGain.manifest.header_offsets.pos >>> 0)) >>> 2] = 0xffffffc0 >>> 0;
  hu.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 80, group: 0, value: 0.125 }]); await flushMt();
  hu.node.processor.process(in1, out1, {}); const wrapVals = [out1[0][0][79], out1[0][0][80]];
  const gCap = bGain.manifest.group_cap, rCap = bGain.manifest.ring_cap;
  for (let k = 0; k < rCap / gCap; k++) {
    hu.producer.enqueueUnit([{ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: 0, offset: 0, group: gCap, value: 0 }, ...Array.from({ length: gCap - 1 }, () => ({ kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 0, offset: 0, group: 0, value: 0.5 }))]);
    await flushMt();
  }
  const depletedNoG = !hu.producer.hasGrant, gBeforeDrain = hu.producer.grantsReceived;
  const u3 = [{ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: 0, offset: 0, group: 3, value: 0 }, { kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 0, offset: 0, group: 0, value: 0.5 }, { kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 1, offset: 0, group: 0, value: 0.5 }];
  const qRcs = [hu.producer.enqueueUnit(u3), hu.producer.enqueueUnit(u3), hu.producer.enqueueUnit(u3), hu.producer.droppedUnits];
  hu.node.processor.process(in1, out1, {}); await flushMt();
  const regrantDrain = hu.producer.grantsReceived > gBeforeDrain; await hu.retire();
  const g5 = { badNan, badInf, initG, rcPgEnq, lead200, kernRej, rcEnq2, raisedSt, unshVals, badRegrants, pushFailLead, wrapVals, depletedNoG, qRcs, regrantDrain };

  // 6. Retirement
  const ctx6 = new FakeAudioContext(48000, 128);
  const hr = await createAdspWorklet(ctx6, bGain.manifest, { wasmUnshared: bGain.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkNode });
  const pr = hr.node.processor, out6 = [[new Float32Array(128), new Float32Array(128)]];
  pr.process([[new Float32Array(128).fill(0.5), new Float32Array(128).fill(0.5)]], out6, {}); ctx6.currentFrame += 128;
  const snapR = new Uint8Array(pr._memBuf.slice(0));
  setTimeout(() => { ctx6.currentFrame += 128; }, 2);
  const [r1, r2] = await Promise.all([hr.retire({ runProbe: true, probeIntervalMs: 10 }), hr.retire({ runProbe: true, probeIntervalMs: 10 })]);
  const postAck = pr.process([], out6, {}) === false && pr.postDisposeProcessCalls === 1;
  const slabZeroDiff = snapR.every((v, i) => v === new Uint8Array(pr._memBuf)[i]);
  const hSusp = await createAdspWorklet(ctx6, bGain.manifest, { wasmUnshared: bGain.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkNode });
  const rSusp = await hSusp.retire({ runProbe: true, probeIntervalMs: 5 });
  const hInv = await createAdspWorklet(ctx6, bGain.manifest, { wasmUnshared: bGain.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkNode });
  const invP = hInv.node.processor, invSnap = new Uint8Array(invP._memBuf.slice(0));
  setTimeout(() => { invP.process([], out6, {}); }, 2);
  const rInv = await hInv.retire({ runProbe: true, probeIntervalMs: 12 });
  const invSlabUnch = invSnap.every((v, i) => v === new Uint8Array(invP._memBuf)[i]);
  const hDrop = await createAdspWorklet(ctx6, bGain.manifest, { wasmUnshared: bGain.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: (c, n, o) => c.createWorkletNode(n, o, { dropDispose: true }) });
  const rDrop = await hDrop.retire({ timeoutMs: 25 });
  const g6 = {
    sfSame: r1 === r2, sfOk: r1.ok && r1.acked, sfStatus: r1.probe.status, postAck, slabZeroDiff,
    suspOk: rSusp.ok, suspStatus: rSusp.probe.status, invOk: rInv.ok, invStatus: rInv.probe.status,
    invCalls: invP.kernelCalls, invSlabUnch, dropRetained: !rDrop.ok && hDrop.retainedOnTimeout && hDrop.node !== null,
  };

  // 7. §8.5 Capture-Generation Controller
  const log = []; const ctx7 = new FakeAudioContext(48000, 128, log); let genExh = 0;
  const mkDup = (ex = {}) => createAdspWorklet(ctx7, bDuplex.manifest, { wasmUnshared: bDuplex.wasmUnshared }, { forceVariant: "unshared", createMediaStream: (t) => ({ tracks: [t] }), onGenerationExhausted: () => { genExh++; }, createWorkletNode: (c, n, o) => c.createWorkletNode(n, o, ex.nodeOpts || {}), ...ex });
  const runDup = (nodeObj, customM = null, farVal = 0.5) => {
    const ms = customM !== null ? customM : (nodeObj.incomingByBus.get(0) || []).map((e) => e.src);
    const out = [[new Float32Array(128)], [new Float32Array(128)]];
    nodeObj.processor.process([renderCapture(ms, 1, 128), [new Float32Array(128).fill(farVal)]], out, {});
    return { spk: out[0][0], val: out[1][0] };
  };
  const h0 = await mkDup(); const t0 = new FakeTrack(0.0, {}, log); log.length = 0; h0.captureController.attach(t0);
  const ordStartConn = log.indexOf("const.start") >= 0 && log.indexOf("merger.connect") > log.indexOf("const.start");
  const r0a = runDup(h0.node, null, 0.0), r0b = runDup(h0.node, null, 0.0); await h0.retire();
  const hd = await mkDup(), cc = hd.captureController;
  const manNoVal = hd.node.opts.numberOfInputs === 2 && hd.inputGains[0] === null && hd.node.opts.channelCount === 2;
  const rPre = runDup(hd.node);
  const tSil = new FakeTrack(0.0, {}, log); cc.attach(tSil); runDup(hd.node);
  const rLiveS = runDup(hd.node, null, 0.0); tSil.setMuted(true); const rMutS = runDup(hd.node, null, 0.0); tSil.setMuted(false);
  log.length = 0; cc.setEnabled(false);
  const ordDis = log.indexOf("merger.disconnect") < log.indexOf("const.stop") && log.indexOf("const.stop") < log.indexOf("track.enabled=false");
  log.length = 0; cc.setEnabled(true);
  const ordEn = log.indexOf("track.enabled=true") < log.indexOf("const.start") && log.indexOf("const.start") < log.indexOf("merger.connect");
  cc.attach(new FakeTrack(0.2, { enabled: false }, log)); const disDet = !cc.hasActiveChain;
  const tEnd = new FakeTrack(0.25, {}, log); cc.attach(tEnd); const endAtt = cc.hasActiveChain; tEnd.endTrack(); const endDet = !cc.hasActiveChain;
  const tA = new FakeTrack(0.1, {}, log), tB = new FakeTrack(0.2, {}, log), tC = new FakeTrack(0.3, {}, log);
  cc.attach(tA); runDup(hd.node); runDup(hd.node);
  const mA = cc._chain.merger, cA = cc._chain.constSrc, sA = cc._chain.splitter;
  const gBR = cc.activeGeneration, recOk = cc.reconnect() && cc.activeGeneration === gBR + 1;
  const rSim = runDup(hd.node);
  cc.attach(tB); const mB = cc._chain.merger, rDisc = runDup(hd.node, [mB]);
  cA.stopped = false; mA.incoming.set(0, { src: sA, outIdx: 0 }); mA.incoming.set(1, { src: cA, outIdx: 0 });
  const rOv1 = runDup(hd.node, [mA, mB]), rOv2 = runDup(hd.node, [mA, mB]);
  cc.attach(tC); const r3rd = runDup(hd.node), realSamp = runDup(hd.node, null, 0.0).spk[0];
  const midC = [new Float32Array(128).fill(0.3), new Float32Array(128).fill(cc.activeGeneration)]; midC[1][64] = cc.activeGeneration + 1;
  const midO = [[new Float32Array(128)], [new Float32Array(128)]]; hd.node.processor.process([midC, [new Float32Array(128)]], midO, {});
  const postMid0 = runDup(hd.node).val[0];
  await flushMt();
  const rcFut = hd.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 128, group: 0, value: 0.25 }]); await flushMt();
  const lead128 = hd.node.processor._lead; runDup(hd.node, [], 1.0); const leadAbs = hd.node.processor._lead;
  const rcImm = hd.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 0, group: 0, value: 0.75 }]); await flushMt();
  const immSpk0 = runDup(hd.node, [], 1.0).spk[0];
  const deferAck = { release: null }; const hPend = await mkDup({ nodeOpts: { deferDispose: deferAck } }); const ccP = hPend.captureController;
  ccP.attach(new FakeTrack(0.4, {}, log)); const pendAtt = ccP.hasActiveChain, oldPN = hPend.node;
  const retP = hPend.retire({ keepAttachment: true, timeoutMs: 2000 }); await flushMt();
  const tDur = new FakeTrack(0.5, {}, log); ccP.attach(tDur);
  const attWhilePend0 = !ccP.hasActiveChain && (oldPN.incomingByBus.get(0) || []).length === 0;
  const sameNodeRej = ccP.replaceNode(oldPN) === false; deferAck.release(); const rPend = await retP;
  const hRep1 = await mkDup({ reuseCaptureController: ccP }); const rep1Live = ccP.hasActiveChain && ccP.activeGeneration === GEN_MIN;
  tDur.setMuted(true); await hRep1.retire({ keepAttachment: true });
  const hRep2 = await mkDup({ reuseCaptureController: ccP }); const rep2Mut = !ccP.hasActiveChain;
  tDur.setMuted(false); const rep2Unm = ccP.hasActiveChain && ccP.activeGeneration === GEN_MIN;
  ccP._nextGen = GEN_MAX; ccP.reconnect(); ccP.reconnect();
  const genExhOnce = genExh === 1 && !ccP.hasActiveChain;
  ccP._nextGen = GEN_MIN; ccP._exhausted = false; ccP.reconnect(); log.length = 0; ccP.stopTrack();
  const ordStop = log.indexOf("merger.disconnect") < log.indexOf("const.stop") && log.indexOf("const.stop") < log.indexOf("track.stop");
  await hd.retire(); await hRep2.retire();
  const g7 = {
    ordStartConn, r0a: [r0a.val[0], r0a.val[1], r0a.val[127], r0a.spk[0]], r0b: [r0b.val[0], r0b.val[127], r0b.spk[0]],
    manNoVal, rPre: [rPre.val[0], rPre.val[127]], mutDiff: rLiveS.spk[0] === 0 && rMutS.spk[0] === 0 && rLiveS.val[1] === 1 && rMutS.val[1] === 0,
    ordDis, ordEn, disDet, endAtt, endDet, recOk, rSim: [rSim.val[0], rSim.val[1]], rDisc: [rDisc.val[0], rDisc.val[1]],
    ovZero: rOv1.val[0] === 0 && rOv1.val[127] === 0 && rOv2.val[0] === 0 && rOv2.val[127] === 0,
    r3rd: [r3rd.val[0], r3rd.val[1]], realSamp, midZero: midO[1][0][0] === 0 && midO[1][0][127] === 0, postMid0,
    rcFut, lead128, leadAbs, rcImm, immSpk0, pendAtt, attWhilePend0, sameNodeRej, pendAck: rPend.ok && rPend.acked,
    rep1Live, rep2Mut, rep2Unm, genExhOnce, ordStop,
  };
  process.stdout.write(JSON.stringify({ engine, g1, g2, g3, g4, g5, g6, g7 }) + "\n");
}

async function runGc(spec, variant, quanta, injectAlloc) {
  const b = loadBundle(spec.gain_mix), ctx = new FakeAudioContext(48000, 128);
  const h = await createAdspWorklet(ctx, b.manifest, { wasmShared: b.wasmShared, wasmUnshared: b.wasmUnshared }, {
    crossOriginIsolated: variant === "shared", forceVariant: variant, createWorkletNode: (c, n, o) => c.createWorkletNode(n, o),
  });
  await flushMt();
  const proc = h.node.processor, inB = [new Float32Array(128).fill(0.5), new Float32Array(128).fill(-0.25)], outB = [new Float32Array(128), new Float32Array(128)];
  const ins = [inB], outs = [outB], params = {};
  for (let i = 0; i < 5000; i++) proc.process(ins, outs, params);
  let sink = null; for (let i = 0; i < 40000; i++) sink = new Float32Array(64);
  if (!sink || sink.length !== 64) { fs.writeSync(2, "[FAIL] gc_gate warmup sink check failed\n"); process.exit(1); } sink = null;
  const t0 = performance.now();
  fs.writeSync(1, `GC_WINDOW_START ${variant}\n`);
  if (injectAlloc) { for (let i = 0; i < 60000; i++) { proc.process(ins, outs, params); sink = new Float32Array(64); } }
  else { for (let i = 0; i < quanta; i++) proc.process(ins, outs, params); }
  const ms = performance.now() - t0;
  fs.writeSync(1, `GC_WINDOW_END ${variant}\n`);
  if (proc.viewResizeCount !== 0) { fs.writeSync(2, `[FAIL] gc_gate[${variant}]: unexpected viewResizeCount=${proc.viewResizeCount}\n`); process.exit(1); }
  if (proc.shapeErrors !== 0 || proc.kernelErrors !== 0) { fs.writeSync(2, `[FAIL] gc_gate[${variant}]: shapeErrors=${proc.shapeErrors} kernelErrors=${proc.kernelErrors}\n`); process.exit(1); }
  if (!(Math.abs(outB[0][0] - 0.5) <= 1e-6)) { fs.writeSync(2, `[FAIL] gc_gate[${variant}]: audio level mismatch out[0]=${outB[0][0]}\n`); process.exit(1); }
  fs.writeSync(1, `[OK] gc_gate[${variant}]: ${injectAlloc ? 60000 : quanta} quanta in ${ms.toFixed(1)} ms (viewResizes=0)\n`);
}

const [, , mode, specPath, arg4, arg5] = process.argv;
const spec = JSON.parse(fs.readFileSync(specPath, "utf8"));
if (mode === "--functional") await runFunctional(spec);
else if (mode === "--gc-gate") await runGc(spec, arg4 || "shared", parseInt(arg5 || "1000000", 10), false);
else if (mode === "--gc-neg") await runGc(spec, "shared", 60000, true);
else process.exit(2);
