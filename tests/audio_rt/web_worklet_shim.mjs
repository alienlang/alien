// tests/audio_rt/web_worklet_shim.mjs -- Thin Node(V8)/Bun(JSC) host & --trace-gc shim for tests/audio_rt/web_worklet_checks.aln.
import fs from "node:fs";
import { webcrypto } from "node:crypto";
import { pathToFileURL } from "node:url";
import { ADSP_ERR_FULL, ADSP_EV_STRIDE, EV_FLAG_HEAD, EV_FLAG_MEMBER, EV_FLAG_SINGLE, EV_PARAM, EV_PARAM_GROUP, GEN_MAX, GEN_MIN, MAX_REL_OFFSET, UnsharedGrantProducer, writeEventRecord } from "../../ext/audio_rt/web/adsp_ring.mjs";
import { createAdspProcessorClass } from "../../ext/audio_rt/web/adsp_processor.mjs";
import { createAdspWorklet } from "../../ext/audio_rt/web/adsp_main.mjs";

if (!globalThis.crypto || !globalThis.crypto.subtle) globalThis.crypto = webcrypto;
const engine = typeof Bun !== "undefined" ? `bun-${Bun.version}` : `node-${process.version}`;
const loadB = (e) => ({ manifest: JSON.parse(fs.readFileSync(e.manifest, "utf8")), wasmUnshared: new Uint8Array(fs.readFileSync(e.unshared)), wasmShared: new Uint8Array(fs.readFileSync(e.shared)) });
const flushMt = async (n = 10) => { for (let i = 0; i < n; i++) await Promise.resolve(); };
const catchStr = async (fn) => { try { await fn(); return ""; } catch (e) { return String(e); } };
const f32a = (n, v = 0) => new Float32Array(n).fill(v);

export function makePortPair() {
  let closed = false;
  const mk = (other) => {
    const q = []; let hd = 0, h = null, sch = false;
    const drain = () => { sch = false; while (!closed && h && hd < q.length) { const m = q[hd]; q[hd++] = undefined; if (hd === q.length) { q.length = 0; hd = 0; } else if (hd >= 64 && hd * 2 >= q.length) { q.splice(0, hd); hd = 0; } h({ data: m }); } };
    return {
      get onmessage() { return h; }, set onmessage(fn) { h = fn; if (fn && hd < q.length && !sch) { sch = true; queueMicrotask(drain); } },
      postMessage(d) { if (!closed) other()._e(d); }, _e(d) { if (!closed) { q.push(d); if (h && !sch) { sch = true; queueMicrotask(drain); } } },
      close() { closed = true; q.length = 0; hd = 0; }, get isClosed() { return closed; },
    };
  };
  let b; const a = mk(() => b); b = mk(() => a); return [a, b];
}

export function validateGcStats(p, out0) {
  if (!p || typeof p !== "object") return "missing processor stats";
  for (const k of ["viewResizeCount", "shapeErrors", "kernelErrors"]) { const v = p[k]; if (typeof v !== "number" || !Number.isFinite(v) || v !== 0) return `${k}=${String(v)} (expected 0)`; }
  return (typeof out0 !== "number" || !Number.isFinite(out0) || Math.abs(out0 - 0.5) > 1e-6) ? `out0=${String(out0)} (expected 0.5+/-1e-6)` : "";
}

class FakeTrack {
  constructor(sv = 0.25, o = {}, log = null) { this.readyState = o.readyState || "live"; this.muted = Boolean(o.muted); this._en = o.enabled !== undefined ? Boolean(o.enabled) : true; this.sampleValue = sv; this._ls = new Map(); this.stopCalls = 0; this._log = log; }
  get enabled() { return this._en; } set enabled(v) { this._en = Boolean(v); this._log?.push(`track.enabled=${this._en}`); }
  addEventListener(t, fn) { if (!this._ls.has(t)) this._ls.set(t, new Set()); this._ls.get(t).add(fn); }
  removeEventListener(t, fn) { this._ls.get(t)?.delete(fn); }
  emit(t) { for (const fn of [...(this._ls.get(t) || [])]) fn({ type: t, target: this }); }
  setMuted(v) { this.muted = Boolean(v); this.emit(this.muted ? "mute" : "unmute"); }
  endTrack() { this.readyState = "ended"; this.emit("ended"); }
  stop() { this._log?.push("track.stop"); this.stopCalls++; this.readyState = "ended"; }
}

class FakeNode {
  constructor(k, log = null) { this.kind = k; this.outgoing = []; this.incoming = new Map(); this.disconnected = false; this._log = log; this.channelCountMode = "max"; this.channelCount = 2; this.channelInterpretation = "speakers"; }
  connect(d, oi = 0, ii = 0) { if (this._log && this.kind === "merger" && d?.kind === "worklet") this._log.push("merger.connect"); this.outgoing.push({ dest: d, outIdx: oi, inIdx: ii }); d?._addIn?.(this, oi, ii); return d; }
  disconnect(d) { if (this._log && this.kind === "merger" && d?.kind === "worklet") this._log.push("merger.disconnect"); if (!d) { for (const e of this.outgoing) e.dest?._remIn?.(this, e.inIdx); this.outgoing = []; this.disconnected = true; return; } this.outgoing = this.outgoing.filter((e) => e.dest === d ? (d._remIn?.(this, e.inIdx), false) : true); }
  _addIn(s, oi, ii) { this.incoming.set(ii, { src: s, outIdx: oi }); } _remIn(s, ii) { if (this.incoming.get(ii)?.src === s) this.incoming.delete(ii); }
}

class FakeCtx {
  constructor(sr = 48000, rq = 128, log = null) { this.sampleRate = sr; this.renderQuantumSize = rq; this.currentFrame = 0; this.state = "running"; this.lastCreatedNode = null; this._log = log; }
  createGain() { return new FakeNode("gain", this._log); }
  createChannelSplitter(n) { const x = new FakeNode("splitter", this._log); x.n = n; return x; }
  createChannelMerger(n) { const x = new FakeNode("merger", this._log); x.n = n; return x; }
  createMediaStreamSource(st) { const x = new FakeNode("media", this._log); x.stream = st; x.track = st.tracks[0]; return x; }
  createConstantSource() { const x = new FakeNode("const", this._log); x.offset = { value: 1 }; x.started = x.stopped = false; x.start = () => { x.started = true; this._log?.push("const.start"); }; x.stop = () => { x.stopped = true; this._log?.push("const.stop"); }; return x; }
  createWorkletNode(_n, opts, { rejectModuleClone = false, throwOther = null, deferDispose = null, dropDispose = false } = {}) {
    if (throwOther) throw throwOther;
    if (rejectModuleClone && opts.processorOptions?.wasmModule) { const e = new Error("cannot clone WebAssembly.Module"); e.name = "DataCloneError"; throw e; }
    const [mp, wp] = makePortPair(), ProcCls = createAdspProcessorClass(class { constructor() { this.port = wp; } }, () => this.sampleRate, () => this.currentFrame), proc = new ProcCls(opts);
    if (dropDispose || deferDispose) { const orig = wp.onmessage; wp.onmessage = (ev) => ev.data?.type === "dispose" ? (deferDispose && (deferDispose.release = () => orig(ev))) : orig(ev); }
    const node = new FakeNode("worklet", this._log);
    Object.assign(node, { port: mp, opts, processor: proc, incomingByBus: new Map() });
    node._addIn = (s, oi, ii) => { if (!node.incomingByBus.has(ii)) node.incomingByBus.set(ii, []); node.incomingByBus.get(ii).push({ src: s, outIdx: oi }); };
    node._remIn = (s, ii) => { const a = node.incomingByBus.get(ii); if (a) node.incomingByBus.set(ii, a.filter((e) => e.src !== s)); };
    return (this.lastCreatedNode = node);
  }
}

function renderCap(ms, w, fr) {
  if (!ms?.length) return [];
  const out = Array.from({ length: w + 1 }, () => f32a(fr));
  for (const m of ms) { const cs = m.incoming.get(w)?.src, gv = cs && cs.started && !cs.stopped ? cs.offset.value : 0, sv = m.incoming.get(0)?.src?.incoming.get(0)?.src?.incoming.get(0)?.src?.track?.sampleValue ?? 0; for (let c = 0; c < w; c++) out[c].fill(out[c][0] + sv); for (let f = 0; f < fr; f++) out[w][f] += gv; }
  return out;
}

const natPush = (ex, man, evs) => { const dv = new DataView(ex.memory.buffer), mb = man.wasm_offsets.mailbox >>> 0; evs.forEach((e, i) => writeEventRecord(dv, mb + i * ADSP_EV_STRIDE, e.kind, e.flags, e.target, e.when, e.group, e.value)); return ex.ring_push_n(evs.length) | 0; };
const hydrateB = (b) => b.map((e) => e === null ? null : { ...e, value: e.value === "__NAN__" ? Number.NaN : e.value === "__BIGINT__" ? 1n : e.value });

async function runFunctional(spec, cases) {
  const [bGain, bGainR7, bGain64, bBiq, bWhole, bSynth, bTwoBus, bDuplex] = ["gain_mix", "gain_mix_r7", "gain_mix_64", "biquad8", "whole_bank", "synth64", "two_bus", "duplex"].map((k) => loadB(spec[k]));
  const mkN = (c, n, o) => c.createWorkletNode(n, o);
  const mkW = (ctx, b, ex = {}) => createAdspWorklet(ctx, b.manifest, { wasmShared: b.wasmShared, wasmUnshared: b.wasmUnshared }, { createWorkletNode: mkN, ...ex });

  // 1. Startup fail-closed
  const ctx1 = new FakeCtx(), tampered = bGain.wasmUnshared.slice(); tampered[tampered.length - 1] ^= 1;
  const errSha = await catchStr(() => createAdspWorklet(ctx1, bGain.manifest, { wasmUnshared: tampered }, { forceVariant: "unshared", createWorkletNode: mkN }));
  const mutBuf = bGain.wasmUnshared.slice(), pMut = createAdspWorklet(ctx1, bGain.manifest, { wasmUnshared: mutBuf }, { forceVariant: "unshared", createWorkletNode: (c, n, o) => c.createWorkletNode(n, o, { rejectModuleClone: true }) });
  mutBuf.fill(0); const hMut = await pMut, mutVar = hMut.variant; await hMut.retire();
  const badMan = structuredClone(bGain.manifest); badMan.artifacts.wasm_unshared.sha256 = bGainR7.manifest.artifacts.wasm_unshared.sha256;
  const errLayout = await catchStr(() => createAdspWorklet(ctx1, badMan, { wasmUnshared: bGainR7.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkN }));
  const failPortClosed = ctx1.lastCreatedNode.port.isClosed, mutErrs = [];
  for (const fn of [(m) => { m.wasm_offsets.io_in[0] += 4; }, (m) => { m.wasm_offsets.table_stage[0] += 4; m.tables[0].stage_offset += 4; }, (m) => { m.wasm_offsets.bank_stage[0] += 8; }, (m) => { m.wasm_offsets.ring = m.wasm_offsets.io_in[0]; }, (m) => { m.header_offsets.prod = 132; }]) {
    const mb = structuredClone(bWhole.manifest); fn(mb);
    mutErrs.push(await catchStr(() => createAdspWorklet(ctx1, mb, { wasmUnshared: bWhole.wasmUnshared }, { forceVariant: "unshared", createWorkletNode: mkN })));
  }
  const errQ64 = await catchStr(() => mkW(ctx1, bGain64, { forceVariant: "unshared", renderQuantumSize: 64 }));
  const [mp0, wp0] = makePortPair(), P0 = createAdspProcessorClass(class { constructor() { this.port = wp0; } }, () => 12345, () => 0);
  const bp0 = new P0({ processorOptions: { manifest: bGain.manifest, variant: "unshared", wasmBytes: bGain.wasmUnshared, renderQuantumSize: 128 } }), sOut = [[f32a(128, 9), f32a(128, 9)]];
  const badSrOk = bp0.process([], sOut, {}) === true && sOut[0][0][0] === 0; mp0.close();
  let otherCalls = 0;
  const errOther = await catchStr(() => mkW(ctx1, bGain, { forceVariant: "unshared", createWorkletNode: (c, n, o) => { otherCalls++; const e = new Error("NotSupported"); e.name = "NotSupportedError"; return c.createWorkletNode(n, o, { throwOther: e }); } }));
  const g1 = { errSha, mutVar, errLayout, failPortClosed, mutErrs, errQ64, badSrOk, otherCalls, errOther };

  // 2. _applySetup & 3. Synth64 / Two-bus
  const ctx2 = new FakeCtx(), hGood = await mkW(ctx2, bWhole, { forceVariant: "unshared", setupTables: [{ id: 0, values: f32a(16, 0.5) }], setupBanks: [{ id: 0, coeffs: [1, 0, 0, 0, 0, 1, 0, 0, 0, 0] }] });
  const goodVar = hGood.variant; await hGood.retire();
  const [mp2, wp2] = makePortPair(), msgs2 = []; mp2.onmessage = (ev) => msgs2.push(ev.data);
  const P2 = createAdspProcessorClass(class { constructor() { this.port = wp2; } }, () => 48000, () => 0);
  const bp2 = new P2({ processorOptions: { manifest: bWhole.manifest, variant: "unshared", wasmModule: new WebAssembly.Module(bWhole.wasmUnshared), renderQuantumSize: 128, setupTables: [{ id: 0, values: f32a(32, 99) }] } });
  await flushMt(); const overTblRej = !bp2._ready && msgs2.some((x) => x.type === "error" && x.code === "SETUP_TABLE"); msgs2.length = 0;
  new P2({ processorOptions: { manifest: bGain.manifest, variant: "unshared", wasmBytes: bGain.wasmUnshared, renderQuantumSize: 128, setupParams: [{ id: 4294967296, value: 0.25 }] } });
  await flushMt(); const aliasIdRej = msgs2.some((x) => x.type === "error" && x.code === "SETUP_PARAM"); mp2.close();
  const g2 = { goodVar, overTblRej, aliasIdRej };
  const ctx3 = new FakeCtx(), hSyn = await mkW(ctx3, bSynth, { crossOriginIsolated: true });
  const synNoIn = hSyn.node.opts.numberOfInputs === 0 && !("channelCount" in hSyn.node.opts) && hSyn.inputGains.length === 0;
  const sOut3 = [[f32a(128), f32a(128)]]; hSyn.node.processor.process([], sOut3, {});
  const synMax = Math.max(...Array.from(sOut3[0][0], Math.abs)); await hSyn.retire();
  const h2b = await mkW(ctx3, bTwoBus, { forceVariant: "unshared" }), twoCh = [h2b.inputGains[0].channelCount, h2b.inputGains[1].channelCount];
  const out2 = [[f32a(128)], Array.from({ length: 6 }, () => f32a(128))];
  h2b.node.processor.process([[f32a(128, 1)], Array.from({ length: 6 }, (_, c) => f32a(128, c + 2))], out2, {});
  const twoVals = [out2[0][0][0], ...out2[1].map((a) => a[0])]; await h2b.retire();
  const errBus = await catchStr(() => mkW(ctx3, bTwoBus, { forceVariant: "unshared", busLayout: { inputs: [{ kind: "audio", width: 7 }], outputs: [{ kind: "audio", width: 7 }] } }));
  const g3 = { synNoIn, synMax, synFin: Number.isFinite(synMax), twoCh, twoVals, errBus };

  // 4. SharedRingProducer vs Wasm differential conformance (batches authored in Pure Alien!)
  const ctx4 = new FakeCtx(), hJs = await mkW(ctx4, bBiq, { crossOriginIsolated: true, forceVariant: "shared" });
  const exNat = new WebAssembly.Instance(new WebAssembly.Module(bBiq.wasmUnshared)).exports, natBiqInit = exNat.init(48000);
  const diffBiq = cases.biqBatches.map((b) => { const hb = hydrateB(b); return [hJs.producer.pushBatch(hb), natPush(exNat, bBiq.manifest, hb)]; });
  const rOff = bBiq.manifest.wasm_offsets.ring, snap0 = new Uint8Array(hJs.node.processor._memBuf.slice(rOff, rOff + 192));
  const rcNull = hJs.producer.pushBatch(hydrateB(cases.nullBatch)), rcBig = hJs.producer.pushBatch(hydrateB(cases.bigBatch));
  const snap1 = new Uint8Array(hJs.node.processor._memBuf.slice(rOff, rOff + 192));
  const slabUnch = snap0.every((v, i) => v === snap1[i]); await hJs.retire();
  const hW = await mkW(ctx4, bWhole, { crossOriginIsolated: true, forceVariant: "shared" });
  const exW = new WebAssembly.Instance(new WebAssembly.Module(bWhole.wasmUnshared)).exports, natWInit = exW.init(48000);
  const oneS = hydrateB(cases.wholeOne), fullW = hydrateB(cases.wholeFull);
  const wholePart = [hW.producer.pushBatch(oneS), natPush(exW, bWhole.manifest, oneS)], wholeFull = [hW.producer.pushBatch(fullW), natPush(exW, bWhole.manifest, fullW)];
  const wOut = [[f32a(128)]]; hW.node.processor.process([[f32a(128, 1)]], wOut, {}); const wholeVal = wOut[0][0][0]; await hW.retire();
  const hg = await mkW(ctx4, bGain, { crossOriginIsolated: true, forceVariant: "shared" }), exG = new WebAssembly.Instance(new WebAssembly.Module(bGain.wasmUnshared)).exports; exG.init(48000);
  const pg3 = hydrateB(cases.pg3), pg1 = hydrateB(cases.pg1);
  const diffPg3 = [hg.producer.pushBatch(pg3), natPush(exG, bGain.manifest, pg3)], diffPg1 = [hg.producer.pushBatch(pg1), natPush(exG, bGain.manifest, pg1)];
  const gOut = [[f32a(128), f32a(128)]]; hg.node.processor.process([[f32a(128, 1), f32a(128, 1)]], gOut, {});
  const pgVals = [gOut[0][0][2], gOut[0][1][2]]; hg.producer.stop(); const stopPos = hg.producer.position(); await hg.retire();
  const g4 = { natBiqInit, diffBiq, rcNull, rcBig, slabUnch, natWInit, wholePart, wholeFull, wholeVal, diffPg3, diffPg1, pgVals, stopPos };

  // 5. Unshared single-grant & 6. Retirement
  const badNan = (() => { try { new UnsharedGrantProducer({}, bGain.manifest, { maxQueuedUnits: NaN }); return false; } catch { return true; } })();
  const badInf = (() => { try { new UnsharedGrantProducer({}, bGain.manifest, { maxQueuedUnits: Infinity }); return false; } catch { return true; } })();
  const ctx5 = new FakeCtx(), hu = await mkW(ctx5, bGain, { forceVariant: "unshared", maxQueuedUnits: 2 }); await flushMt();
  const initG = [hu.producer.grantsReceived, hu.producer.hasGrant], rcPgEnq = hu.producer.enqueueUnit(hydrateB(cases.unshPg)); await flushMt();
  const lead200 = [hu.node.processor._lead, hu.producer.grantsReceived], origP = hu.node.processor._ex.process;
  hu.node.processor._ex = { ...hu.node.processor._ex, process: () => -2 };
  const in1 = [[f32a(128, 1), f32a(128, 1)]], out1 = [[f32a(128, 9), f32a(128, 9)]]; hu.node.processor.process(in1, out1, {});
  const kernRej = [hu.node.processor.kernelErrors, hu.node.processor._lead, out1[0][0][0]]; hu.node.processor._ex = { ...hu.node.processor._ex, process: origP };
  const rcEnq2 = hu.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 0, group: 0, value: 0.75 }]); await flushMt();
  const raisedSt = hu.node.processor.raisedStamps; hu.node.processor.process(in1, out1, {}); hu.node.processor.process(in1, out1, {});
  const unshVals = [out1[0][0][127], out1[0][1][127]], badRegrants = [];
  const origPush = hu.node.processor._ex.ring_push_n; let badPushCalls = 0;
  const memSnapB = new Uint8Array(hu.node.processor._memBuf.slice(0)); let badRegrantNoMut = true;
  hu.node.processor._ex = { ...hu.node.processor._ex, ring_push_n: (n) => { badPushCalls++; return origPush(n); } };
  for (const bev of cases.badRegrants) { const gb = hu.producer.grantsReceived; hu.producer.hasGrant = false; hu.node.port.postMessage({ type: "answer", events: hydrateB(bev) }); await flushMt(); badRegrants.push(hu.producer.grantsReceived === gb + 1 && hu.producer.hasGrant); const cur = new Uint8Array(hu.node.processor._memBuf); if (badPushCalls !== 0 || cur.length !== memSnapB.length || !memSnapB.every((v, i) => v === cur[i])) badRegrantNoMut = false; }
  hu.node.processor._ex = { ...hu.node.processor._ex, ring_push_n: () => ADSP_ERR_FULL };
  hu.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 50, group: 0, value: 0.5 }]); await flushMt();
  const pushFailLead = hu.node.processor._lead; hu.node.processor._ex = { ...hu.node.processor._ex, ring_push_n: origPush };
  new Uint32Array(hu.node.processor._memBuf)[((bGain.manifest.slab_offset >>> 0) + (bGain.manifest.header_offsets.pos >>> 0)) >>> 2] = 0xffffffc0 >>> 0;
  hu.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 80, group: 0, value: 0.125 }]); await flushMt();
  hu.node.processor.process(in1, out1, {}); const wrapVals = [out1[0][0][79], out1[0][0][80]];
  const gCap = bGain.manifest.group_cap, rCap = bGain.manifest.ring_cap;
  for (let k = 0; k < rCap / gCap; k++) { hu.producer.enqueueUnit([{ kind: EV_PARAM_GROUP, flags: EV_FLAG_HEAD, target: 0, offset: 0, group: gCap, value: 0 }, ...Array.from({ length: gCap - 1 }, () => ({ kind: EV_PARAM, flags: EV_FLAG_MEMBER, target: 0, offset: 0, group: 0, value: 0.5 }))]); await flushMt(); }
  const depletedNoG = !hu.producer.hasGrant, gBeforeDrain = hu.producer.grantsReceived, u3 = hydrateB(cases.unshU3);
  const qRcs = [hu.producer.enqueueUnit(u3), hu.producer.enqueueUnit(u3), hu.producer.enqueueUnit(u3), hu.producer.droppedUnits];
  hu.node.processor.process(in1, out1, {}); await flushMt(); const regrantDrain = hu.producer.grantsReceived > gBeforeDrain; await hu.retire();
  const huMax = await mkW(ctx5, bGain, { forceVariant: "unshared" }); await flushMt();
  const opM = huMax.node.processor._ex.ring_push_n; let okMaxCalls = 0;
  huMax.node.processor._ex = { ...huMax.node.processor._ex, ring_push_n: (n) => { okMaxCalls++; return opM(n); } };
  huMax.node.port.postMessage({ type: "answer", events: hydrateB(cases.okMaxRel) }); await flushMt();
  const okMaxRelAcc = okMaxCalls === 1 && huMax.node.processor._lead === 1073741823; await huMax.retire();
  const gcStatNegOk = [[{ viewResizeCount: 0, shapeErrors: 0, kernelErrors: 0 }, 0.5, ""], [{ viewResizeCount: undefined, shapeErrors: 0, kernelErrors: 0 }, 0.5, "viewResizeCount"], [{ viewResizeCount: NaN, shapeErrors: 0, kernelErrors: 0 }, 0.5, "viewResizeCount"], [{ viewResizeCount: 0, shapeErrors: 1, kernelErrors: 0 }, 0.5, "shapeErrors"], [{ viewResizeCount: 0, shapeErrors: 0, kernelErrors: NaN }, 0.5, "kernelErrors"], [{ viewResizeCount: 0, shapeErrors: 0, kernelErrors: 0 }, NaN, "out0"]].every(([p, o, s]) => s ? validateGcStats(p, o).includes(s) : validateGcStats(p, o) === "");
  const g5 = { maxRelOffset: MAX_REL_OFFSET, badRegrantNoMut, okMaxRelAcc, gcStatNegOk, badNan, badInf, initG, rcPgEnq, lead200, kernRej, rcEnq2, raisedSt, unshVals, badRegrants, pushFailLead, wrapVals, depletedNoG, qRcs, regrantDrain };

  const ctx6 = new FakeCtx(), hr = await mkW(ctx6, bGain, { forceVariant: "unshared" }), pr = hr.node.processor, out6 = [[f32a(128), f32a(128)]];
  pr.process([[f32a(128, 0.5), f32a(128, 0.5)]], out6, {}); ctx6.currentFrame += 128; const snapR = new Uint8Array(pr._memBuf.slice(0));
  setTimeout(() => { ctx6.currentFrame += 128; }, 2);
  const [r1, r2] = await Promise.all([hr.retire({ runProbe: true, probeIntervalMs: 10 }), hr.retire({ runProbe: true, probeIntervalMs: 10 })]);
  const postAck = pr.process([], out6, {}) === false && pr.postDisposeProcessCalls === 1;
  const memR = new Uint8Array(pr._memBuf), slabZeroDiff = snapR.every((v, i) => v === memR[i]);
  const hSusp = await mkW(ctx6, bGain, { forceVariant: "unshared" }), rSusp = await hSusp.retire({ runProbe: true, probeIntervalMs: 5 });
  const hInv = await mkW(ctx6, bGain, { forceVariant: "unshared" }), invP = hInv.node.processor, invSnap = new Uint8Array(invP._memBuf.slice(0));
  setTimeout(() => { invP.process([], out6, {}); }, 2); const rInv = await hInv.retire({ runProbe: true, probeIntervalMs: 12 });
  const invMem = new Uint8Array(invP._memBuf), invSlabUnch = invSnap.every((v, i) => v === invMem[i]);
  const hDrop = await mkW(ctx6, bGain, { forceVariant: "unshared", createWorkletNode: (c, n, o) => c.createWorkletNode(n, o, { dropDispose: true }) }), rDrop = await hDrop.retire({ timeoutMs: 25 });
  const g6 = { sfSame: r1 === r2, sfOk: r1.ok && r1.acked, sfStatus: r1.probe.status, postAck, slabZeroDiff, suspOk: rSusp.ok, suspStatus: rSusp.probe.status, invOk: rInv.ok, invStatus: rInv.probe.status, invCalls: invP.kernelCalls, invSlabUnch, dropRetained: !rDrop.ok && hDrop.retainedOnTimeout && hDrop.node !== null };

  // 7. Section 8.5 Capture-Generation Controller
  const log = [], ctx7 = new FakeCtx(48000, 128, log); let genExh = 0;
  const mkDup = (ex = {}) => mkW(ctx7, bDuplex, { forceVariant: "unshared", createMediaStream: (t) => ({ tracks: [t] }), onGenerationExhausted: () => { genExh++; }, createWorkletNode: (c, n, o) => c.createWorkletNode(n, o, ex.nodeOpts || {}), ...ex });
  const runDup = (nd, cm = null, fv = 0.5) => { const o = [[f32a(128)], [f32a(128)]]; nd.processor.process([renderCap(cm ?? (nd.incomingByBus.get(0) || []).map((e) => e.src), 1, 128), [f32a(128, fv)]], o, {}); return { spk: o[0][0], val: o[1][0] }; };
  const h0 = await mkDup(); log.length = 0; h0.captureController.attach(new FakeTrack(0, {}, log));
  const ordStartConn = log.indexOf("const.start") >= 0 && log.indexOf("merger.connect") > log.indexOf("const.start");
  const r0a = runDup(h0.node, null, 0), r0b = runDup(h0.node, null, 0); await h0.retire();
  const hd = await mkDup(), cc = hd.captureController, manNoVal = hd.node.opts.numberOfInputs === 2 && hd.inputGains[0] === null && hd.node.opts.channelCount === 2;
  const rPre = runDup(hd.node), tSil = new FakeTrack(0, {}, log); cc.attach(tSil); runDup(hd.node);
  const rLiveS = runDup(hd.node, null, 0); tSil.setMuted(true); const rMutS = runDup(hd.node, null, 0); tSil.setMuted(false);
  log.length = 0; cc.setEnabled(false); const ordDis = log.indexOf("merger.disconnect") < log.indexOf("const.stop") && log.indexOf("const.stop") < log.indexOf("track.enabled=false");
  log.length = 0; cc.setEnabled(true); const ordEn = log.indexOf("track.enabled=true") < log.indexOf("const.start") && log.indexOf("const.start") < log.indexOf("merger.connect");
  cc.attach(new FakeTrack(0.2, { enabled: false }, log)); const disDet = !cc.hasActiveChain;
  const tEnd = new FakeTrack(0.25, {}, log); cc.attach(tEnd); const endAtt = cc.hasActiveChain; tEnd.endTrack(); const endDet = !cc.hasActiveChain;
  const [tA, tB, tC] = [0.1, 0.2, 0.3].map((v) => new FakeTrack(v, {}, log)); cc.attach(tA); runDup(hd.node); runDup(hd.node);
  const { merger: mA, constSrc: cA, splitter: sA } = cc._chain, gBR = cc.activeGeneration, recOk = cc.reconnect() && cc.activeGeneration === gBR + 1, rSim = runDup(hd.node);
  cc.attach(tB); const mB = cc._chain.merger, rDisc = runDup(hd.node, [mB]);
  cA.stopped = false; mA.incoming.set(0, { src: sA, outIdx: 0 }); mA.incoming.set(1, { src: cA, outIdx: 0 });
  const rOv1 = runDup(hd.node, [mA, mB]), rOv2 = runDup(hd.node, [mA, mB]);
  cc.attach(tC); const r3rd = runDup(hd.node), realSamp = runDup(hd.node, null, 0).spk[0];
  const midC = [f32a(128, 0.3), f32a(128, cc.activeGeneration)], midO = [[f32a(128)], [f32a(128)]]; midC[1][64] = cc.activeGeneration + 1;
  hd.node.processor.process([midC, [f32a(128)]], midO, {}); const postMid0 = runDup(hd.node).val[0]; await flushMt();
  const rcFut = hd.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 128, group: 0, value: 0.25 }]); await flushMt();
  const lead128 = hd.node.processor._lead; runDup(hd.node, [], 1); const leadAbs = hd.node.processor._lead;
  const rcImm = hd.producer.enqueueUnit([{ kind: EV_PARAM, flags: EV_FLAG_SINGLE, target: 0, offset: 0, group: 0, value: 0.75 }]); await flushMt();
  const immSpk0 = runDup(hd.node, [], 1).spk[0], deferAck = { release: null };
  const hPend = await mkDup({ nodeOpts: { deferDispose: deferAck } }), ccP = hPend.captureController; ccP.attach(new FakeTrack(0.4, {}, log));
  const pendAtt = ccP.hasActiveChain, oldPN = hPend.node, retP = hPend.retire({ keepAttachment: true, timeoutMs: 2000 }); await flushMt();
  const tDur = new FakeTrack(0.5, {}, log); ccP.attach(tDur);
  const attWhilePend0 = !ccP.hasActiveChain && (oldPN.incomingByBus.get(0) || []).length === 0, sameNodeRej = ccP.replaceNode(oldPN) === false;
  deferAck.release(); const rPend = await retP, hRep1 = await mkDup({ reuseCaptureController: ccP }), rep1Live = ccP.hasActiveChain && ccP.activeGeneration === GEN_MIN;
  tDur.setMuted(true); await hRep1.retire({ keepAttachment: true }); const hRep2 = await mkDup({ reuseCaptureController: ccP }), rep2Mut = !ccP.hasActiveChain;
  tDur.setMuted(false); const rep2Unm = ccP.hasActiveChain && ccP.activeGeneration === GEN_MIN;
  ccP._nextGen = GEN_MAX; ccP.reconnect(); ccP.reconnect(); const genExhOnce = genExh === 1 && !ccP.hasActiveChain;
  ccP._nextGen = GEN_MIN; ccP._exhausted = false; ccP.reconnect(); log.length = 0; ccP.stopTrack();
  const ordStop = log.indexOf("merger.disconnect") < log.indexOf("const.stop") && log.indexOf("const.stop") < log.indexOf("track.stop");
  await hd.retire(); await hRep2.retire();
  const g7 = { ordStartConn, r0a: [r0a.val[0], r0a.val[1], r0a.val[127], r0a.spk[0]], r0b: [r0b.val[0], r0b.val[127], r0b.spk[0]], manNoVal, rPre: [rPre.val[0], rPre.val[127]], mutDiff: rLiveS.spk[0] === 0 && rMutS.spk[0] === 0 && rLiveS.val[1] === 1 && rMutS.val[1] === 0, ordDis, ordEn, disDet, endAtt, endDet, recOk, rSim: [rSim.val[0], rSim.val[1]], rDisc: [rDisc.val[0], rDisc.val[1]], ovZero: rOv1.val[0] === 0 && rOv1.val[127] === 0 && rOv2.val[0] === 0 && rOv2.val[127] === 0, r3rd: [r3rd.val[0], r3rd.val[1]], realSamp, midZero: midO[1][0][0] === 0 && midO[1][0][127] === 0, postMid0, rcFut, lead128, leadAbs, rcImm, immSpk0, pendAtt, attWhilePend0, sameNodeRej, pendAck: rPend.ok && rPend.acked, rep1Live, rep2Mut, rep2Unm, genExhOnce, ordStop };
  process.stdout.write(JSON.stringify({ engine, g1, g2, g3, g4, g5, g6, g7 }) + "\n");
}

async function runGc(spec, variant, quanta, inject) {
  const b = loadB(spec.gain_mix), ctx = new FakeCtx();
  const h = await createAdspWorklet(ctx, b.manifest, { wasmShared: b.wasmShared, wasmUnshared: b.wasmUnshared }, { crossOriginIsolated: variant === "shared", forceVariant: variant, createWorkletNode: (c, n, o) => c.createWorkletNode(n, o) });
  await flushMt();
  const proc = h.node.processor, ins = [[f32a(128, 0.5), f32a(128, -0.25)]], outs = [[f32a(128), f32a(128)]], p = {};
  for (let i = 0; i < 5000; i++) proc.process(ins, outs, p);
  let sink = null; for (let i = 0; i < 40000; i++) sink = new Float32Array(64);
  if (!sink || sink.length !== 64) { fs.writeSync(2, `[FAIL] gc_gate[${variant}]: warmup sink mismatch\n`); process.exit(1); } sink = null;
  const t0 = performance.now(); fs.writeSync(1, `GC_WINDOW_START ${variant}\n`);
  if (inject) { for (let i = 0; i < 60000; i++) { proc.process(ins, outs, p); sink = new Float32Array(64); } }
  else { for (let i = 0; i < quanta; i++) proc.process(ins, outs, p); }
  const ms = performance.now() - t0; fs.writeSync(1, `GC_WINDOW_END ${variant}\n`);
  const statErr = validateGcStats(proc, outs[0][0][0]);
  if (statErr) { fs.writeSync(2, `[FAIL] gc_gate[${variant}]: ${statErr}\n`); process.exit(1); }
  fs.writeSync(1, `[OK] gc_gate[${variant}]: ${inject ? 60000 : quanta} quanta in ${ms.toFixed(1)} ms (viewResizes=0)\n`);
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const [, , mode, specPath, arg4, arg5] = process.argv, spec = JSON.parse(fs.readFileSync(specPath, "utf8"));
  if (mode === "--functional") await runFunctional(spec, JSON.parse(fs.readFileSync(0, "utf8")));
  else if (mode === "--gc-gate") await runGc(spec, arg4 || "shared", parseInt(arg5 || "1000000", 10), false);
  else if (mode === "--gc-neg") await runGc(spec, "shared", 60000, true);
  else process.exit(2);
}
