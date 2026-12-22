// tests/ml_mobile/wasm_protocol_shim.mjs -- Razor-thin Node/Bun V8/JSC host shim for tests/ml_mobile/wasm_protocol_test.aln.
import fs from 'node:fs';
import path from 'node:path';
import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const [loaderPath, simdPath, relaxedPath, wasiPath, llamaPath, visionPath, extrasPath] = process.argv.slice(2);
const AmpkWasm = require(path.resolve(loaderPath));
const rd = (p) => new Uint8Array(fs.readFileSync(p));
const [simdBytes, relaxedBytes, wasiBytes] = [simdPath, relaxedPath, wasiPath].map(rd);
const [llamaBytes, visionBytes, extrasBytes] = [llamaPath, visionPath, extrasPath].map(rd);

const errCode = (fn) => { try { fn(); return -1; } catch (e) { return e && typeof e.code === 'number' ? e.code : -2; } };
const errCodeA = async (fn) => { try { await fn(); return -1; } catch (e) { return e && typeof e.code === 'number' ? e.code : -2; } };
const hashF32 = (f32) => {
  const u32 = new Uint32Array(f32.buffer, f32.byteOffset, f32.length);
  let h = 14695981039346656037n;
  const P = 1099511628211n, M = (1n << 64n) - 1n;
  for (let i = 0; i < u32.length; i++) h = ((h ^ BigInt(u32[i])) * P) & M;
  return h.toString(16).padStart(16, '0');
};
const parseReqs = (rt, rp) => {
  const dv = rt._dv(), cnt = dv.getUint32(rp, true), scnt = dv.getUint32(rp + 4, true), reqs = [];
  for (let i = 0; i < cnt; i++) {
    const b = rp + 8 + i * 24;
    reqs.push({ id: dv.getUint32(b, true), stage: dv.getUint32(b + 4, true), offset: Number(dv.getBigUint64(b + 8, true)), length: Number(dv.getBigUint64(b + 16, true)) });
  }
  return { cnt, scnt, reqs };
};

function runPtrGuards() {
  const mem = new WebAssembly.Memory({ initial: 2 });
  const mock = new AmpkWasm.AmpkInstance({
    exports: {
      memory: mem, ampk_wasm_ctl_buf: () => 0, ampk_wasm_stage: () => 4096,
      ampk_logits: (_m, vp) => { new DataView(mem.buffer).setUint32(vp, 4, true); return -2147483648; },
      ampk_token_bytes: (_m, id, pp, lp) => { const dv = new DataView(mem.buffer); dv.setUint32(pp, mem.buffer.byteLength - 2, true); dv.setUint32(lp, 8, true); return id === 0 ? 0 : 1; },
      ampk_prefill: () => 0, ampk_append: () => 0, ampk_sample: () => 0, ampk_reset: () => 0,
    },
  }, 'wasm_simd128', 1 << 30);
  return [
    errCode(() => mock.logits()), errCode(() => mock.tokenBytes(NaN)), errCode(() => mock.tokenBytes(4294967296)),
    errCode(() => mock.tokenBytes(-1)), errCode(() => mock.tokenBytes(1.5)), errCode(() => mock.tokenBytes(0)),
    errCode(() => mock.prefill([NaN])), errCode(() => mock.append(1.5)), errCode(() => mock.budgetPrefix(new Uint8Array(1152), NaN)),
    errCode(() => mock.budgetPrefix(new Uint8Array(1152), -1)), errCode(() => mock.sample({ seed: -1 })), errCode(() => mock.reset(-1)),
  ];
}

async function runFeatureDefaults() {
  const tier = AmpkWasm.detectWasmTier();
  const initExt = AmpkWasm.parseInitialMemoryBytes(simdBytes);
  const tightRt = await AmpkWasm.instantiate({ simd128: simdBytes }, { forceModule: 'simd128', memoryCeiling: initExt });
  return {
    tier, initExt,
    defCeils: [AmpkWasm.defaultCeilingBytes({ deviceMemory: 4 }), AmpkWasm.defaultCeilingBytes({ deviceMemory: 16 }), AmpkWasm.defaultCeilingBytes({}), AmpkWasm.defaultCeilingBytes(null)],
    negCodes: [
      await errCodeA(() => AmpkWasm.instantiate({ relaxed: relaxedBytes, simd128: simdBytes }, { memoryCeiling: 0.5 })),
      await errCodeA(() => AmpkWasm.instantiate({ simd128: simdBytes }, { memoryCeiling: initExt - 65536 })),
      await errCodeA(() => AmpkWasm.instantiate({ simd128: simdBytes }, { memoryCeiling: 0 })),
      await errCodeA(() => AmpkWasm.instantiate({ simd128: simdBytes }, { memoryCeiling: -1 })),
      await errCodeA(() => AmpkWasm.instantiate({ simd128: simdBytes }, { memoryCeiling: Infinity })),
      await errCodeA(() => AmpkWasm.parseInitialMemoryBytes(new Uint8Array([0,0x61,0x73,0x6d,1,0,0,0]))),
      await errCodeA(() => AmpkWasm.parseInitialMemoryBytes(new Uint8Array([0,0x61,0x73,0x6d,1,0,0,0, 2,7,1,1,97,1,98,2,0,1]))),
      await errCodeA(() => AmpkWasm.parseInitialMemoryBytes(new Uint8Array([0,0x61,0x73,0x6d,1,0,0,0, 5,5,2,0,1,0,1]))),
      await errCodeA(() => AmpkWasm.parseInitialMemoryBytes(new Uint8Array([0,0x61,0x73,0x6d,1,0,0,0, 5,3,1,4,1]))),
      await errCodeA(() => tightRt.open(llamaBytes)),
      await errCodeA(() => tightRt.open(llamaBytes, { memoryCeiling: initExt + 1024 * 1024 })),
      await errCodeA(() => tightRt.open(llamaBytes, { forceTier: 'a'.repeat(129) })),
      await errCodeA(() => tightRt.open({ size: llamaBytes.length, readAt: async (o, l) => llamaBytes.subarray(o, o + l) })),
    ],
  };
}

async function runProto(forceMod) {
  const CEIL = 256 * 1024 * 1024;
  const rt = await AmpkWasm.instantiate({ simd128: simdBytes, relaxed: relaxedBytes }, { forceModule: forceMod, memoryCeiling: CEIL });
  const e = rt.e, ctl = rt._ctl, stage = rt._stage, rp = ctl + 512, gp = ctl + 224, mp = ctl + 228, ep = ctl + 64;
  const wOpt = (c, ov) => rt._writeOpts(Object.assign({}, ov || {}), c);
  rt._u8().set(llamaBytes.subarray(0, 1152), stage);
  const rcZeroCeil = e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), wOpt(0), rp, gp, ep);
  const badSzRcs = [1151n, 4294967296n].map((sz) =>
    e.ampk_wasm_open_begin(rt.memoryBytes() - 32, 1152, sz, wOpt(CEIL), rp, gp, ep));
  const metalNull = e.ampk_metal_active_profile(0);
  let op = wOpt(CEIL, { metalProfilePolicy: 2 });
  const polRcs = [
    e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), op, rp, gp, ep),
    e.ampk_wasm_open_begin(stage, 1152, 0n, op, rp, gp, ep),
    e.ampk_wasm_budget_prefix(stage, 1152, BigInt(llamaBytes.length), op, ctl + 128, ep),
    e.ampk_wasm_budget_prefix(stage, 0, 0n, op, ctl + 128, ep),
    await errCodeA(() => rt.budgetPrefix(llamaBytes.subarray(0, 1152), llamaBytes.length, { memoryCeiling: CEIL, metalProfilePolicy: 2 })),
    await errCodeA(() => rt.open(llamaBytes, { memoryCeiling: CEIL, metalProfilePolicy: -1 })),
  ];
  const pol1Tot = rt.budgetPrefix(llamaBytes.subarray(0, 1152), llamaBytes.length, { memoryCeiling: CEIL, metalProfilePolicy: 1 }).totalBytes;
  op = wOpt(CEIL); rt._dv().setUint32(op, 1, true);
  const unsupRcs = [
    e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), op, rp, gp, ep),
    e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), wOpt(CEIL, { backend: 3 }), rp, gp, ep),
    e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), wOpt(CEIL, { forceTier: 'nonexistent' }), rp, gp, ep),
  ];
  op = wOpt(CEIL);
  const b1 = e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), op, rp, gp, ep);
  const gen1 = rt._dv().getUint32(gp, true), p1 = parseReqs(rt, rp);
  const wReq = p1.reqs.find((q) => q.stage === 4), sReq = p1.reqs.find((q) => q.stage === 1), gReq = p1.reqs.find((q) => q.stage === 2);
  const stateRcs = [
    b1, e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), op, rp, gp, ep),
    e.ampk_wasm_open_write(gen1, wReq.id, 0, Math.min(16, wReq.length), ep),
    e.ampk_wasm_open_write(gen1, sReq.id, 1, 1, ep), e.ampk_wasm_open_write(gen1, sReq.id, 0, 0, ep),
    e.ampk_wasm_open_write(gen1, sReq.id, 0, sReq.length + 1, ep), e.ampk_wasm_open_write(gen1, sReq.id, 0, 8 * 1024 * 1024 + 1, ep),
    e.ampk_wasm_open_write(gen1, 999, 0, 1, ep), e.ampk_wasm_open_finish(gen1, BigInt(llamaBytes.length), mp, ep),
    e.ampk_wasm_open_write(gen1, sReq.id, 0, 1, ep),
  ];
  rt._u8().set(llamaBytes.subarray(0, 1152), stage);
  const b2 = e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), op, rp, gp, ep);
  const gen2 = rt._dv().getUint32(gp, true);
  e.ampk_wasm_open_abort(gen2);
  const wAfterAbort = e.ampk_wasm_open_write(gen2, sReq.id, 0, 1, ep);
  rt._u8().set(llamaBytes.subarray(0, 1152), stage);
  const b2b = e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), op, rp, gp, ep);
  const gen2b = rt._dv().getUint32(gp, true);
  const staleIn2b = e.ampk_wasm_open_write(gen2, sReq.id, 0, 1, ep);
  let structAllOk = true;
  for (const q of p1.reqs) if (q.stage === 1) { rt._u8().set(llamaBytes.subarray(q.offset, q.offset + q.length), stage); if (e.ampk_wasm_open_write(gen2b, q.id, 0, q.length, ep) !== 0) structAllOk = false; }
  const finMissBulk = e.ampk_wasm_open_finish(gen2b, BigInt(llamaBytes.length), mp, ep);
  let gapRcs = [0, 2, 1];
  if (gReq) {
    rt._u8().set(llamaBytes.subarray(0, 1152), stage);
    const b3 = e.ampk_wasm_open_begin(stage, 1152, BigInt(llamaBytes.length), op, rp, gp, ep);
    const gen3 = rt._dv().getUint32(gp, true);
    rt._u8().fill(0, stage, stage + gReq.length); rt._u8()[stage] = 0x7f;
    gapRcs = [b3, e.ampk_wasm_open_write(gen3, gReq.id, 0, gReq.length, ep), e.ampk_wasm_open_write(gen3, sReq.id, 0, 1, ep)];
  }
  const memBeforeBad = rt.memoryBytes();
  const badBytes = llamaBytes.slice(); badBytes[sReq.offset] ^= 0xff;
  const badStructCode = await errCodeA(() => rt.open(badBytes, { memoryCeiling: CEIL }));
  const memAfterBad = rt.memoryBytes();
  const truncCode = await errCodeA(() => rt.open({ size: llamaBytes.length, readAt: async (o, l) => llamaBytes.subarray(o, o + l), finalSize: async () => llamaBytes.length - 1 }, { memoryCeiling: CEIL }));
  const extCode = await errCodeA(() => rt.open({ size: llamaBytes.length, readAt: async (o, l) => llamaBytes.subarray(o, o + l), finalSize: async () => llamaBytes.length + 1 }, { memoryCeiling: CEIL }));
  const bud = rt.budgetPrefix(llamaBytes.subarray(0, 1152), llamaBytes.length, { memoryCeiling: CEIL });
  const vBud = rt.budgetPrefix(visionBytes.subarray(0, 1152), visionBytes.length, { memoryCeiling: CEIL });
  await rt.open(llamaBytes, { memoryCeiling: CEIL });
  const metalOpen = rt.metalActiveProfile();
  const openAgainCode = await errCodeA(() => rt.open(llamaBytes, { memoryCeiling: CEIL }));
  const memAfterOpen = rt.memoryBytes();
  const ids = rt.tokenize("hello hi 1234'S jeho<|eot_id|>", true);
  rt.prefill(ids);
  const hash1 = hashF32(rt.logits());
  const t0 = rt.decode({ temperature: 0 }), t1 = rt.decode({ temperature: 0 });
  const tbLen = rt.tokenBytes(t0).length;
  rt.reset(0); rt.prefill(ids);
  const hash2 = hashF32(rt.logits());
  const t0b = rt.decode({ temperature: 0 }), t1b = rt.decode({ temperature: 0 });
  const memAfterInf = rt.memoryBytes();
  const speechCodes = [await errCodeA(() => rt.audioEncode(new Float32Array(16))), await errCodeA(() => rt.vadStep(new Float32Array(512))), await errCodeA(() => rt.vadReset())];
  rt.close();
  const retained = rt.retainedBytes();
  const reopenLowCode = await errCodeA(() => rt.open(llamaBytes, { memoryCeiling: retained - 65536 }));
  await rt.open(llamaBytes, { memoryCeiling: retained });
  const memAfterReopen = rt.memoryBytes();
  rt.close();
  await rt.open(extrasBytes, { memoryCeiling: CEIL });
  rt.close();
  return {
    tier: rt.tier, rcZeroCeil, badSzRcs, metalNull, polRcs, pol1Tot, unsupRcs,
    cnt: p1.cnt, scnt: p1.scnt, hasWS: Boolean(wReq && sReq),
    stateRcs, b2, genDiff: gen2 !== gen1, wAfterAbort, b2b, staleIn2b, structAllOk, finMissBulk, gapRcs,
    badStructCode, memEqBad: memAfterBad === memBeforeBad, truncCode, extCode,
    budEqInit: bud.wasmInitialExtent === rt.initialExtent(), budEqTot: bud.totalBytes === bud.ownedBytes && bud.totalBytes === bud.wasmInitialExtent + bud.slabBytes,
    vBudSlab: vBud.slabBytes, metalOpen, openAgainCode, idLen: ids.length, hash1, hash2, dec: [t0, t1], dec2: [t0b, t1b],
    tbLen, memEqInf: memAfterInf === memAfterOpen, speechCodes, retEq: retained === memAfterOpen, reopenLowCode, memEqReopen: memAfterReopen === retained,
  };
}

async function runWasi() {
  const fds = new Map(); let memory = null;
  const wasiImports = {
    wasi_snapshot_preview1: {
      fd_filestat_get: (fd, p) => {
        const ent = fds.get(fd); if (!ent) return 8;
        const dv = new DataView(memory.buffer); new Uint8Array(memory.buffer, p, 64).fill(0);
        dv.setUint8(p + 16, ent.filetype !== undefined ? ent.filetype : 4);
        const sz = (ent.statSeq && ent.statCalls < ent.statSeq.length) ? ent.statSeq[ent.statCalls++] : ent.statSize;
        dv.setBigUint64(p + 32, BigInt(sz), true); return 0;
      },
      fd_pread: (fd, ip, il, offset, np) => {
        const ent = fds.get(fd); if (!ent) return 8;
        const dv = new DataView(memory.buffer); let tot = 0, off = Number(offset);
        for (let i = 0; i < il; i++) {
          const bp = dv.getUint32(ip + i * 8, true); let bl = dv.getUint32(ip + i * 8 + 4, true);
          if (ent.maxChunk && bl > ent.maxChunk) bl = ent.maxChunk;
          const av = Math.max(0, Math.min(bl, ent.data.length - off));
          if (av > 0) new Uint8Array(memory.buffer, bp, av).set(ent.data.subarray(off, off + av));
          off += av; tot += av;
        }
        dv.setUint32(np, tot, true); return 0;
      },
    },
  };
  const rt = await AmpkWasm.instantiate({ simd128: wasiBytes }, { forceModule: 'simd128', memoryCeiling: 256 * 1024 * 1024, imports: wasiImports });
  memory = rt.e.memory;
  const e = rt.e, ctl = rt._ctl, ep = ctl + 64, mp = ctl + 228, op = rt._writeOpts({}, 256 * 1024 * 1024);
  fds.set(2, { data: llamaBytes, statSize: llamaBytes.length, statSeq: [llamaBytes.length, llamaBytes.length + 1], statCalls: 0 });
  const rcStatChg = e.ampk_wasi_open_fd(2, op, mp, ep);
  fds.set(3, { data: llamaBytes, statSize: llamaBytes.length, maxChunk: 4096 });
  const rcOpenLlama = e.ampk_wasi_open_fd(3, op, mp, ep);
  rt._m = rt._dv().getUint32(mp, true);
  const memBefore = rt.memoryBytes();
  rt.prefill(rt.tokenize("hello hi 1234'S jeho<|eot_id|>", true));
  const whash = hashF32(rt.logits()), memEq = rt.memoryBytes() === memBefore;
  rt.close();
  fds.set(4, { data: visionBytes, statSize: visionBytes.length });
  const rcOpenVis = e.ampk_wasi_open_fd(4, rt._writeOpts({ maxInput: 16 }, 256 * 1024 * 1024), mp, ep);
  const vm = rt._dv().getUint32(mp, true), capPtr = ctl + 256, wPtr = ctl + 260, hPtr = ctl + 264;
  const ingPtr = e.ampk_wasm_image_ingress(capPtr), ingCap = rt._dv().getUint32(capPtr, true);
  const mkRgb = (m, w, h, pay) => {
    const o = new Uint8Array(16 + pay.length);
    for (let i = 0; i < 8; i++) o[i] = m.charCodeAt(i);
    const dv = new DataView(o.buffer); dv.setUint32(8, w, true); dv.setUint32(12, h, true); o.set(pay, 16); return o;
  };
  const resetC = () => { rt._u8().fill(0x5a, ingPtr, ingPtr + ingCap); rt._u8().fill(0xa5, ingPtr - 16, ingPtr); };
  const untouched = () => {
    const u = rt._u8();
    for (let i = 0; i < ingCap; i++) if (u[ingPtr + i] !== 0x5a) return false;
    for (let i = 0; i < 16; i++) if (u[ingPtr - 16 + i] !== 0xa5) return false;
    return true;
  };
  const runNegImg = (fd, m, w, h, payLen, modPtr) => { resetC(); const d = mkRgb(m, w, h, new Uint8Array(payLen)); fds.set(fd, { data: d, statSize: d.length }); return [e.ampk_wasi_load_image_rgb8(fd, modPtr, wPtr, hPtr, ep), untouched()]; };
  const negImgs = [runNegImg(5, 'BADMAGIC', 4, 3, 36, vm), runNegImg(6, 'AMPKRGB8', 17, 1, 51, vm), runNegImg(7, 'AMPKRGB8', 4, 3, 20, vm), runNegImg(10, 'AMPKRGB8', 4, 3, 36, vm + 64)];
  resetC();
  fds.set(8, { data: mkRgb('AMPKRGB8', 4, 3, new Uint8Array(10).fill(0x33)), statSize: 52, maxChunk: 7 });
  const rcMidTrunc = e.ampk_wasi_load_image_rgb8(8, vm, wPtr, hPtr, ep);
  const u = rt._u8();
  const midOk = u.subarray(ingPtr - 16, ingPtr).every((b) => b === 0xa5) && u.subarray(ingPtr, ingPtr + 36).every((b) => b === 0) && u.subarray(ingPtr + 36, ingPtr + ingCap).every((b) => b === 0x5a);
  resetC();
  const goodPay = new Uint8Array(36); for (let i = 0; i < 36; i++) goodPay[i] = (i * 7 + 3) & 0xff;
  const goodImg = mkRgb('AMPKRGB8', 4, 3, goodPay);
  fds.set(9, { data: goodImg, statSize: goodImg.length, maxChunk: 7 });
  const rcGood = e.ampk_wasi_load_image_rgb8(9, vm, wPtr, hPtr, ep);
  const goodDims = [rt._dv().getInt32(wPtr, true), rt._dv().getInt32(hPtr, true)];
  const goodOk = goodPay.every((b, i) => u[ingPtr + i] === b) && u.subarray(ingPtr - 16, ingPtr).every((b) => b === 0xa5) && u.subarray(ingPtr + 36, ingPtr + ingCap).every((b) => b === 0x5a);
  e.ampk_close(vm);
  return { rcStatChg, rcOpenLlama, whash, memEq, rcOpenVis, ingPtr, ingCap, negImgs, rcMidTrunc, midOk, rcGood, goodDims, goodOk };
}

(async () => {
  const ptrGuards = runPtrGuards();
  const feat = await runFeatureDefaults();
  const simd = await runProto('simd128');
  const relaxed = feat.tier === 'relaxed' ? await runProto('relaxed') : null;
  const wasi = await runWasi();
  process.stdout.write(JSON.stringify({ ptrGuards, feat, simd, relaxed, wasi }) + '\n');
})();
