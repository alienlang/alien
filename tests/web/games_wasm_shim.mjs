// tests/web/games_wasm_shim.mjs -- Thin Node V8 Wasm32 & ext/game/web/*.mjs execution bridge for tests/game/test_games_wasm_e2e.aln.
import fs from 'node:fs';
import {
  AlienGameHost, SlabRegistry, FramePacer, AG_ABI_VERSION, AG_ERR_BUF_TOO_SMALL, AG_ERR_CORRUPT,
  AG_ERR_BAD_INPUT, AG_ERR_LIMIT, AG_MAX_RECOVERIES, AG_MAX_RELOAD_WASM_BYTES, AG_PROBATION_TICKS,
  encodeAgin, validateAgdl, encodeAgmpShareUrl, decodeAgmpFromLocation,
} from '../../ext/game/web/alien_game_host.mjs';
import { encodeReplayShareUrl, decodeReplayFromLocation } from '../../ext/game/web/game_share.mjs';
import { AgmpLiveEngine } from '../../ext/game/web/game_mutator_worker.mjs';
import { AlienAudioRtEngine } from '../../ext/game/web/game_audio.mjs';
import { AlienGameStore, probeStorageBackend } from '../../ext/game/web/game_store.mjs';
import { AlienWebGL2Renderer, AlienCompositeRenderer, renderAgdlToCanvas2D } from '../../ext/game/web/game_render_gl.mjs';
import { AlienRollbackSession, SimulatedNetworkLink, combinePeerInputs, hashBytes32, inputEqual, rbSlot, rbTargetClamped, sanitizeInput } from '../../ext/game/web/game_rollback_net.mjs';
import { Agmp1StreamGate, buildAgmp1CanonicalMsg } from '../../ext/game/web/game_remote_stream.mjs';

const eqB = (a, b) => a && b && a.length === b.length && a.every((v, i) => v === b[i]);
const fnv1a = (b) => { let h = 0x811c9dc5; for (let i = 0; i < b.length; i++) { h ^= b[i]; h = Math.imul(h, 0x01000193) >>> 0; } return h.toString(16).padStart(8, '0'); };
const countOps = (f) => {
  const c = {}, dv = f.dv; let off = 40, z16 = 0;
  const end = Math.min(f.totalBytes, dv.byteLength);
  while (off + 4 <= end) {
    const h = dv.getUint32(off, true), op = h & 255; c[op] = (c[op] || 0) + 1;
    if (op === 5 && ((h >>> 16) & 65535) > 0) z16++;
    if (op === 1) off += 8; else if (op === 2 || op === 4 || op === 8) off += 28; else if (op === 3) off += 24;
    else if (op === 5) off += 32; else if (op === 6) off += 24 + ((((h >>> 16) & 65535) + 3) & ~3);
    else if (op === 7 || op === 10 || op === 12) off += 20; else if (op === 9) off += 36; else if (op === 11) off += 12; else break;
  }
  return { counts: c, z16 };
};
const mkInp = (pat, i, vw, vh) => {
  if (pat === 'sb300') return encodeAgin({ keysDown: i === 0 ? 4 : (i % 40 < 20 ? 2 : 1), keysPressed: i === 0 ? 4 : 0, ptrX: 180 + Math.sin(i * 0.1) * 90, ptrY: 560, ptrFlags: i % 3 === 0 ? 1 : 0, vw, vh, dprQ16: 131072 });
  if (pat === 'nd240') return { keysDown: 0, keysPressed: (i % 30 === 5) ? 16 : 0, ptrX: 180, ptrY: 90, ptrFlags: 0, vw, vh };
  if (pat === 'sg180') return { keysDown: i < 90 ? 2 : 1, keysPressed: 0, ptrX: 180, ptrY: 320, ptrFlags: 0, vw, vh };
  if (pat === 'kd150') return { keysDown: i < 50 ? 2 : (i < 100 ? 4 : 1), keysPressed: i === 30 ? 16 : 0, ptrX: 180, ptrY: 320, ptrFlags: 0, vw, vh };
  if (pat === 'td180') return { keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 320, ptrFlags: 0, vw, vh, touches: [] };
  if (pat === 'flag120') return { keysDown: i % 30 < 15 ? 8 : 4, keysPressed: i === 20 ? 16 : 0, ptrX: 180, ptrY: 420, ptrFlags: 0, vw, vh, touches: [] };
  if (pat === 'lock45') { const t = i + 1; return encodeAgin({ tick: t, dtUs: 16667, keysDown: (t % 20) < 10 ? 8 : 4, keysPressed: (t % 15) === 0 ? 16 : 0, ptrX: 80 + ((t * 17) % 200), ptrY: 380, ptrFlags: (t % 3) === 0 ? 1 : 0, vw, vh }); }
  if (pat === 'xisa60') { const t = i + 1; return encodeAgin({ tick: t, dtUs: 16667, keysDown: (t % 30) < 15 ? 8 : 4, keysPressed: (t % 20) === 0 ? 16 : 0, ptrX: 180, ptrY: 480, ptrFlags: 0, vw, vh }); }
  return { keysDown: 8, keysPressed: 0, ptrX: 180, ptrY: 460, ptrFlags: 0, vw, vh, touches: [] };
};

let sharedLivec = null;
let sharedLivecPath = null;
let sharedLivecInitVer = 0;
async function getLivec(p) {
  if (!sharedLivec || sharedLivecPath !== p) {
    sharedLivec = new AgmpLiveEngine();
    sharedLivecInitVer = await sharedLivec.init(new Uint8Array(fs.readFileSync(p)));
    sharedLivecPath = p;
  }
  return sharedLivec;
}

async function verifyGame(c) {
  const bytes = new Uint8Array(fs.readFileSync(c.wasm));
  const mod = await WebAssembly.compile(bytes);
  const imports = WebAssembly.Module.imports(mod).length;
  const exports = WebAssembly.Module.exports(mod).map((e) => e.name);
  const vw = c.vw || 360, vh = c.vh || 640;
  const h1 = new AlienGameHost({ seed: c.seed, vw, vh, virtualW: vw, virtualH: vh, replayEnabled: !!c.replay });
  const h2 = new AlienGameHost({ seed: c.seed, vw, vh, virtualW: vw, virtualH: vh });
  const f0a = await h1.boot(bytes, `${c.id}-a`), f0b = await h2.boot(bytes, `${c.id}-b`);
  const res = {
    id: h1.gameId, imports, exports, abi: h1.ex.ag_abi_version(), schemaLen: h1.schemaHash.byteLength,
    fixedDt: h1.fixedDtUs, state: h1.lifecycleState, bootCkptLen: h1.checkpoint ? h1.checkpoint.bytes.byteLength : 0,
    bootEq: eqB(f0a.bytes, f0b.bytes), validAgdl: true,
  };
  const tel0 = h1.readTelemetry();
  res.tel0Len = tel0 instanceof Float64Array ? tel0.length : -1;
  if (c.tap) { await h1.stepAndRender(c.tap, 16667); await h2.stepAndRender(c.tap, 16667); }
  let f1 = f0a, f2 = f0b;
  const rec = [];
  for (let i = 0; i < c.ticks; i++) {
    const inp = mkInp(c.pat, i, vw, vh);
    if (c.ghost) rec.push([inp.keysDown, inp.keysPressed, inp.ptrX, inp.ptrY, 16667]);
    f1 = await h1.stepAndRender(inp, 16667);
    f2 = await h2.stepAndRender(inp, 16667);
    if (!f1 || !f2 || !validateAgdl(f1.bytes)) res.validAgdl = false;
  }
  const snap1 = h1.snapshot(), snap2 = h2.snapshot();
  res.frameEq = eqB(f1.bytes, f2.bytes);
  res.snapEq = eqB(snap1, snap2);
  res.snapLen = snap1 ? snap1.byteLength : 0;
  res.snapFnv = snap1 ? fnv1a(snap1) : '';
  res.cmdCount = f1 ? f1.cmdCount : 0;
  res.lastTick = h1.lastTick;
  res.ckptTick = h1.checkpoint ? h1.checkpoint.tick : 0;
  res.replayLen = h1.replayRecords.length;
  res.tel = Array.from(h1.readTelemetry() || []).slice(0, 8);
  if (c.countOps && f1) res.ops = countOps(f1);
  if (c.rawSnapRestore) {
    const rawSnap = h1._readExportBytes(h1.ex, h1.slabs, 'snap', h1.ex.ag_snapshot, 262144);
    res.rawSnapRc = rawSnap.rc;
    const hr = new AlienGameHost({ seed: (c.seed || 0) + 1, vw, vh, virtualW: vw, virtualH: vh });
    await hr.boot(bytes, `${c.id}-r`);
    const inS = hr.slabs.ensure('in', rawSnap.bytes.byteLength);
    new Uint8Array(hr.ex.memory.buffer, inS.ptr, rawSnap.bytes.byteLength).set(rawSnap.bytes);
    res.restoreRc = hr.ex.ag_restore(inS.ptr, rawSnap.bytes.byteLength);
    let ra = null, rb = null;
    for (let i = 0; i < c.restoreTicks; i++) {
      const rinp = { keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 320, ptrFlags: 0, vw, vh, touches: [] };
      ra = await h1.stepAndRender(rinp, 16667);
      rb = await hr.stepAndRender(rinp, 16667);
    }
    res.restoreFrameEq = ra && rb && eqB(ra.bytes, rb.bytes);
    hr.destroy();
  } else if (c.restoreTicks) {
    const hr = new AlienGameHost({ seed: (c.seed || 0) + 1, vw, vh, virtualW: vw, virtualH: vh });
    await hr.boot(bytes, `${c.id}-r`);
    res.restoreRc = hr.restore(snap1);
    let ra = null, rb = null;
    for (let i = 0; i < c.restoreTicks; i++) {
      const rinp = c.restorePat === 'nd60'
        ? { keysDown: 0, keysPressed: (i === 10 || i === 40) ? 16 : 0, ptrX: 180, ptrY: 90, ptrFlags: 0, vw, vh }
        : { keysDown: c.restorePat === 'sg45' ? 4 : (c.restorePat === 'kd30' ? 2 : 0), keysPressed: 0, ptrX: 180, ptrY: 420, ptrFlags: 0, vw, vh, touches: [] };
      ra = await h1.stepAndRender(rinp, 16667);
      rb = await hr.stepAndRender(rinp, 16667);
    }
    res.restoreSnapEq = eqB(h1.snapshot(), hr.snapshot());
    res.restoreFrameEq = ra && rb && eqB(ra.bytes, rb.bytes);
    hr.destroy();
  }
  if (c.ghost) {
    const url = encodeReplayShareUrl(`https://alienlang.github.io/alien/games/${c.id}/`, c.seed, rec);
    const dec = decodeReplayFromLocation(new URL(url).search);
    const gh = new AlienGameHost({ seed: dec.seed, vw, vh });
    await gh.boot(bytes, `${c.id}-g`);
    let gf = null;
    for (const gi of dec.inputs) gf = await gh.stepAndRender({ keysDown: gi.keysDown, keysPressed: gi.keysPressed, ptrX: gi.ptrX, ptrY: gi.ptrY, ptrFlags: 0, vw, vh, touches: [] }, gi.dtUs);
    res.ghostLen = dec.inputs.length;
    res.ghostSeed = dec.seed;
    res.ghostEq = eqB(gf.bytes, f1.bytes);
    gh.destroy();
  }
  if (c.presets && c.presets.length) {
    const livec = await getLivec(c.livec);
    res.presetOk = [];
    for (let i = 0; i < c.presets.length; i++) {
      const cr = await livec.compileSource(c.presets[i]);
      let ok = !!cr.ok;
      if (ok && c.runEachPreset) {
        const rr = livec.runActive(h1.readTelemetry(), h1.params, c.mutGen + i);
        const fm = rr.ok ? await h1.stepAndRender({ keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 320, ptrFlags: 0, vw, vh, touches: [] }, 16667, rr.agov) : null;
        ok = !!(rr.ok && fm && fm.mutatorGen === c.mutGen + i);
      }
      res.presetOk.push(ok);
    }
    if (!c.runEachPreset) {
      const rr = livec.runActive(h1.readTelemetry(), h1.params, c.mutGen);
      const fm = rr.ok ? await h1.stepAndRender({ keysDown: 0, keysPressed: 0, vw, vh }, 16667, rr.agov) : null;
      res.mutGen = fm ? fm.mutatorGen : -1;
      res.mutTick = fm ? fm.tick : -1;
    }
  }
  if (c.bigTouch) {
    const fb = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, vw, vh, touches: [{ id: 1, phase: 0, coalesced: false, x: 1e30, y: -1e30 }] }, 16667);
    res.bigTouchCmds = fb ? fb.cmdCount : 0;
    res.bigTouchRec = h1.totalRecoveries;
    res.bigTouchTick = fb ? fb.tick : -1;
  }
  if (c.setParamMax) {
    res.setParamOk = h1.setParam(0, h1.contract.slots[0].max);
    const fm = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 420, ptrFlags: 0, vw, vh, touches: [] }, 16667);
    res.paramMutGen = fm ? fm.mutatorGen : -1;
  }
  if (c.vsHotReload) {
    const hr = await h1.hotReload(bytes, 'vs-v2');
    const fa = await h1.stepAndRender({ keysDown: 0, keysPressed: 0, ptrX: 180, ptrY: 460, ptrFlags: 0, vw, vh, touches: [] }, 16667);
    const rf = await h1.recoverFromFault('synthetic-fault-test');
    res.vsHrOk = !!hr.ok; res.vsHrTick = fa ? fa.tick : -1; res.vsRecOk = !!rf;
  }
  if (c.sbCoreChecks) {
    const tiny = h1.slabs.alloc('tiny', 16);
    res.rcSmall = h1.ex.ag_render(tiny.ptr, 16);
    res.need1 = h1.ex.ag_last_needed(); res.need2 = h1.ex.ag_last_needed();
    h1.slabs.free('tiny');
    res.setParam0 = h1.setParam(0, 460.0);
    const ft = await h1.stepAndRender(encodeAgin({ vw, vh }), 16667);
    res.tunedGen = ft.mutatorGen;
    const st = h1.snapshot(); res.tunedSnapLen = st.byteLength;
    const bs = new Uint8Array(st); bs[bs.byteLength - 1] ^= 0xff;
    res.corruptRc = h1.restore(bs); res.goodRc = h1.restore(st);
    const rf = await h1.recoverFromFault('synthetic-fault-1');
    res.recOk = !!rf; res.recState = h1.lifecycleState; res.recCnt = h1.totalRecoveries;
    let fatal = false; h1.onFatal = () => { fatal = true; };
    for (let k = 0; k < AG_MAX_RECOVERIES; k++) await h1.recoverFromFault(`burst-${k}`);
    res.haltedState = h1.lifecycleState; res.fatalHit = fatal;
  }
  if (c.aether600) {
    const ag = encodeAgin({ vw, vh });
    for (let t = 0; t < 600; t++) await h1.stepAndRender(ag, 16667);
    res.tel600 = Array.from(h1.readTelemetry() || []).slice(0, 8);
    const s6 = h1.snapshot();
    res.snap600Len = s6 ? s6.byteLength : 0;
    res.restore600Rc = h1.restore(s6);
  }
  h1.destroy(); h2.destroy();
  res.cacheAfterDestroy = h1.wasmCache.size;
  return res;
}

async function livecBatch(c) {
  const livec = await getLivec(c.livec);
  const audits = (c.audits || []).map((h) => livec.auditRawWasm(h ? Uint8Array.from(Buffer.from(h, 'hex')) : new Uint8Array(0)));
  const compiles = [];
  for (const item of (c.compiles || [])) {
    const cr = await livec.compileSource(item.nonStr ? 12345 : item.src);
    const entry = { ok: !!cr.ok, code: cr.code || 0, wasmLen: cr.wasmBytes ? cr.wasmBytes.byteLength : 0 };
    if (cr.ok && item.audit) entry.auditRc = livec.auditRawWasm(cr.wasmBytes);
    if (cr.ok && item.run) {
      const tel = new Float64Array(item.telLen || 64);
      const prm = new Float64Array(64);
      if (item.tel) for (let i = 0; i < item.tel.length; i++) tel[i] = item.tel[i];
      if (item.prm) for (let i = 0; i < item.prm.length; i++) prm[i] = item.prm[i];
      const rr = livec.runActive(tel, prm, item.gen || 1);
      entry.runOk = !!rr.ok; entry.runCode = rr.code || 0;
      entry.agovLen = rr.agov ? rr.agov.byteLength : 0;
      if (rr.ok && rr.agov) {
        const dv = new DataView(rr.agov.buffer, rr.agov.byteOffset, rr.agov.byteLength);
        if (item.readSlots) entry.slots = Array.from({ length: item.readSlots }, (_, k) => dv.getFloat64(16 + k * 8, true));
        if (item.readBits) entry.bits = Array.from({ length: item.readBits }, (_, k) => dv.getBigUint64(16 + k * 8, true).toString(16));
      }
    }
    compiles.push(entry);
  }
  return { audits, compiles };
}

async function hotreloadProbes(c) {
  const gameBytes = new Uint8Array(fs.readFileSync(c.game));
  const livec = await getLivec(c.livec);
  const out = { livecInit: sharedLivecInitVer };
  const mutSrc = `(mutate (let ((combo (tel 4)) (t (tel 0))) (set-param 0 (clamp (+ 300.0 (* combo 25.0)) 200.0 460.0)) (set-param 4 (* (sin (* t 0.1)) 60.0)) (spawn 1 0 180.0 420.0 -140.0 -260.0 0.0) (fx 1 4121044479 180.0 420.0 16.0)))`;
  const cr = await livec.compileSource(mutSrc);
  out.mutOk = cr.ok; out.mutLen = cr.wasmBytes.byteLength; out.mutAudit = livec.auditRawWasm(cr.wasmBytes);
  const host = new AlienGameHost({ seed: 20261209, vw: 360, vh: 640, replayEnabled: true });
  await host.boot(gameBytes, 'sb-v1');
  await host.stepAndRender(encodeAgin({ keysDown: 4, keysPressed: 4, vw: 360, vh: 640 }), 16667);
  const runRes = livec.runActive(host.readTelemetry(), host.params, 42);
  out.agovLen = runRes.agov.byteLength;
  out.mutGen = (await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667, runRes.agov)).mutatorGen;

  const rHuge = await host.hotReload(new Uint8Array(AG_MAX_RELOAD_WASM_BYTES + 16), 'huge-cand');
  out.hugeCode = rHuge.code; out.hugeState = host.lifecycleState;
  host.wasmCache.set('pinned-test-pad', { bytes: new Uint8Array(15 * 1024 * 1024 + 900 * 1024), refCount: 1 });
  const rCap = await host.hotReload(gameBytes, 'sb-over-cache-cap');
  out.capCode = rCap.code; out.capState = host.lifecycleState;
  host.wasmCache.delete('pinned-test-pad');

  const origEx = host.ex, tickBefore = host.lastTick;
  host.ex = { ...origEx, ag_snapshot: () => -1 };
  const rSnapFail = await host.hotReload(gameBytes, 'sb-v2-aborted');
  host.ex = origEx;
  out.snapFailOk = rSnapFail.ok; out.snapFailState = host.lifecycleState; out.snapFailCid = host.activeExecCid; out.snapFailTickSame = host.lastTick === tickBefore;

  const rSwap = await host.hotReload(gameBytes, 'sb-v2');
  out.postSwapState = host.lifecycleState; out.postSwapCid = host.activeExecCid;
  const q1 = await host.hotReload(gameBytes, 'sb-v3'), q2 = await host.hotReload(gameBytes, 'sb-v4');
  out.swapOk = rSwap.ok; out.qCoalesced = q1.queued && q2.queued && host.pendingCandidate.execCid === 'sb-v4';
  let probAllFrames = true;
  for (let i = 0; i < AG_PROBATION_TICKS; i++) if (!(await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667))) probAllFrames = false;
  out.probAllFrames = probAllFrames; out.afterProbCid = host.activeExecCid; out.afterProbState = host.lifecycleState;

  const logLenBefore = host.probation.prevLogCursor;
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  host.ex = { ...host.ex, ag_step: () => -1 };
  const fRb = await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.rbOk = !!fRb; out.rbState = host.lifecycleState; out.rbCid = host.activeExecCid; out.rbCount = host.rollbackCount;
  out.rbLogRewound = host.replayRecords.length === logLenBefore; out.rbV4Evicted = !host.wasmCache.has('sb-v4');

  host.replayBytes = 8 * 1024 * 1024 + 64;
  out.cpCursorPos = host.checkpoint.logCursor > 0;
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.cpTrimCursor = host.checkpoint.logCursor; out.cpV2Ref = host.wasmCache.get('sb-v2').refCount;

  // Livec boundary pins
  const savedEx = livec.ex; livec.ex = { ...savedEx, agmp_livec_compile: () => livec.outCap + 1 };
  out.oversizeCode = (await livec.compileSource('(set-param 0 1.0)')).code;
  livec.ex = savedEx;
  const savedMut = livec.activeMutInst;
  const agovHdr = (buf) => { const d = new DataView(buf); d.setUint32(1024, 0x564f4741, true); d.setUint16(1028, 1, true); return buf; };
  livec.activeMutInst = { exports: { memory: { buffer: agovHdr(new ArrayBuffer(4096)) }, agmp_mutate: () => 528 } };
  out.tinyMemCode = livec.runActive(new Float64Array(64), new Float64Array(64), 13).code;
  livec.activeMutInst = { exports: { memory: { buffer: agovHdr(new ArrayBuffer(8192)) }, agmp_mutate: () => 16 } };
  out.shortAgovCode = livec.runActive(new Float64Array(64), new Float64Array(64), 14).code;
  livec.activeMutInst = { exports: { memory: { buffer: new ArrayBuffer(8192) }, agmp_mutate: () => 528 } };
  out.badMagicCode = livec.runActive(new Float64Array(64), new Float64Array(64), 15).code;
  livec.activeMutInst = savedMut;

  // Probation tick-regression / jump / wraparound / collision / steady backward tick / negative AGDL / revert catch / boot-cp
  const p0Saved = host.params[0];
  await host.hotReload(gameBytes, 'sb-tick-regress');
  out.probTelOk = host.readTelemetry() instanceof Float64Array;
  out.probSnapOk = host.snapshot() instanceof Uint8Array;
  out.colCode = (await host.hotReload(new Uint8Array([0, 1, 2, 3]), 'sb-v2')).code;
  host.setParam(0, 415.0);
  const origR = host.ex.ag_render;
  host.ex = { ...host.ex, ag_render: (ptr, cap) => { const n = origR(ptr, cap); if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, 0, true); return n; } };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.regReverted = host.lifecycleState === 'running' && host.activeExecCid === 'sb-v2' && host.params[0] === p0Saved && !host.paramsDirty;

  await host.hotReload(gameBytes, 'sb-tick-jump');
  const origR2 = host.ex.ag_render, startT = host.probation.startTick;
  host.ex = { ...host.ex, ag_render: (ptr, cap) => { const n = origR2(ptr, cap); if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, (startT + 200) >>> 0, true); return n; } };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.jumpStillProb = host.lifecycleState === 'probation';
  host.probation.healthyTicks = 119; host.lastTick = (startT - 10) >>> 0;
  host.ex = { ...host.ex, ag_render: (ptr, cap) => { const n = origR2(ptr, cap); if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, (startT - 5) >>> 0, true); return n; } };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.wrapStillProb = host.lifecycleState === 'probation';
  host.ex = { ...host.ex, ag_step: () => -1 };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.wrapReverted = host.lifecycleState === 'running';

  const cpTickSaved = host.checkpoint.tick, cpParam0Saved = host.checkpoint.params[0], origR3 = host.ex.ag_render;
  host.ex = { ...host.ex, ag_render: (ptr, cap) => { const n = origR3(ptr, cap); if (n > 40) new DataView(host.ex.memory.buffer, ptr, n).setUint32(28, (cpTickSaved - 1) >>> 0, true); return n; } };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.backTickKeptCp = host.checkpoint.tick === cpTickSaved;
  host.setParam(0, cpParam0Saved + 77.0);
  host.ex = { ...host.ex, ag_render: origR3, ag_step: () => -1 };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.runFaultRestoredParams = host.lifecycleState === 'running' && host.params[0] === cpParam0Saved;

  const mkBad = (sz, op, v52) => {
    const b = new ArrayBuffer(sz), d = new DataView(b);
    d.setUint32(0, 0x4c444741, true); d.setUint16(4, 1, true); d.setUint32(8, 1, true); d.setUint32(12, sz, true);
    d.setUint32(16, 360, true); d.setUint32(20, 640, true); d.setUint32(28, 1, true); d.setUint32(40, op, true);
    d.setFloat32(44, 100, true); d.setFloat32(48, 100, true); d.setFloat32(52, v52, true); d.setFloat32(56, 20, true);
    return validateAgdl(new Uint8Array(b)) === null;
  };
  out.badQuadRej = mkBad(76, 9, -10); out.badRingRej = mkBad(68, 8, -5);

  await host.hotReload(gameBytes, 'sb-revert-catch');
  host.wasmCache.get('sb-v2').bytes = new Uint8Array([0, 1, 2, 3]);
  host.ex = { ...host.ex, ag_step: () => -1 };
  await host.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.revertCatchHalted = host.lifecycleState === 'halted' && host.activeExecCid === null && host.wasmCache.get('sb-v2').refCount === 1;
  host.destroy(); out.hostCacheZero = host.wasmCache.size === 0;

  const h2 = new AlienGameHost({ seed: 20261210, vw: 360, vh: 640 });
  await h2.boot(gameBytes, 'sb-boot-cp');
  const bp0 = h2.params[0]; h2.setParam(0, bp0 + 55.0); h2.ex = { ...h2.ex, ag_step: () => -1 };
  await h2.stepAndRender(encodeAgin({ vw: 360, vh: 640 }), 16667);
  out.bootCpOk = h2.lifecycleState === 'running' && h2.params[0] === bp0;
  h2.destroy();
  return out;
}

async function hostSubsystemsProbes(c) {
  const out = {};
  // SlabRegistry + _readExportBytes + share URLs + Canvas2D hardening + Z-order + FramePacer + CompositeRenderer
  const smallMem = new WebAssembly.Memory({ initial: 1 });
  const badSlabs = new SlabRegistry({ memory: smallMem, alien_wasm_alloc: (cap) => (cap === 32 ? smallMem.buffer.byteLength - 8 : -2147483648), alien_wasm_free: () => {} });
  const throwsRe = (fn, re) => { try { fn(); return false; } catch (e) { return re.test(String(e && e.message || e)); } };
  out.slabThrows = throwsRe(() => badSlabs.alloc('neg', -1), /invalid size/)
    && throwsRe(() => badSlabs.alloc('oob', 32), /alloc failed/)
    && throwsRe(() => badSlabs.alloc('hiptr', 16), /alloc failed/);
  const okSlabs = new SlabRegistry({ memory: smallMem, alien_wasm_alloc: () => 64, alien_wasm_free: () => {} });
  okSlabs.alloc('meta', 32);
  const overRes = (new AlienGameHost())._readExportBytes({ memory: smallMem }, okSlabs, 'meta', () => 128, 256);
  out.overRc = overRes.rc; out.overNull = overRes.bytes === null;

  const su = encodeReplayShareUrl('https://example.com/', 42, [[0, 0, 10, 20, NaN]]);
  out.nanDt = decodeReplayFromLocation(new URL(su).search).inputs[0].dtUs;
  const rUrl = encodeReplayShareUrl('https://alienlang.github.io/alien/games/titan_defense/', 1337, [[0, 16, 144, 258, 16670], [1, 0, 180, 320, 16670]]);
  const rDec = decodeReplayFromLocation(new URL(rUrl).search);
  out.repRoundTrip = rDec.seed === 1337 && rDec.inputs.length === 2 && rDec.inputs[0].keysPressed === 16;
  const mSample = '(agmp-mutator 1 (set-param 0 1.45) (set-param 1 1.65))';
  const tdSample = '(progn (set-param 0 6.5) (set-param 1 210.0) (set-param 4 5.0) (set-param 8 2.2))';
  out.agmpRoundTrip = decodeAgmpFromLocation(new URL(encodeAgmpShareUrl('https://alienlang.github.io/alien/games/studio/?game=hyperion_3d', mSample)).search) === mSample;
  out.titanAgmpRoundTrip = decodeAgmpFromLocation(new URL(encodeAgmpShareUrl('https://alienlang.github.io/alien/games/titan_defense/', tdSample)).search) === tdSample;
  out.hyperionAgmpRoundTrip = decodeAgmpFromLocation(new URL(encodeAgmpShareUrl('https://alienlang.github.io/alien/games/hyperion_3d/', mSample)).search) === mSample;

  let badDraws = 0, fillCalls = 0; const drawnColors = [];
  const mkCtx = () => ({ fillStyle: '', strokeStyle: '', lineWidth: 1, font: '', textAlign: '', textBaseline: '', globalCompositeOperation: 'source-over',
    beginPath() {}, roundRect() { badDraws++; }, rect() { badDraws++; }, moveTo() {}, lineTo() {}, closePath() {}, arc() {}, ellipse() {},
    fill() { drawnColors.push(this.fillStyle); }, stroke() {}, save() {}, restore() {}, translate() {}, rotate() {}, fillText() {},
    fillRect() { badDraws++; fillCalls++; }, createLinearGradient() { return { addColorStop() {} }; }, createRadialGradient() { return { addColorStop() {} }; } });
  const r2 = new Uint8Array(68), d2 = new DataView(r2.buffer); d2.setUint32(40, 2 | (160 << 16), true); d2.setFloat32(44, NaN, true); d2.setFloat32(52, 10, true); d2.setFloat32(56, 10, true);
  renderAgdlToCanvas2D(mkCtx(), { dv: d2, bytes: r2, cmdCount: 1, vw: 360, vh: 640, totalBytes: 68, commitSeq: 1 });
  const r7 = new Uint8Array(60); new DataView(r7.buffer).setUint32(40, 7 | (4 << 16), true);
  renderAgdlToCanvas2D(mkCtx(), { dv: new DataView(r7.buffer), bytes: r7, cmdCount: 1, vw: 360, vh: 0, totalBytes: 60, commitSeq: 2 });
  out.badDraws = badDraws;
  const tr = new Uint8Array(48); new DataView(tr.buffer).setUint32(40, 2, true);
  renderAgdlToCanvas2D(mkCtx(), { dv: new DataView(tr.buffer), bytes: tr, cmdCount: 1, totalBytes: 48, vw: 360, vh: 640, commitSeq: 1 });
  const uk = new Uint8Array(48); new DataView(uk.buffer).setUint32(40, 99, true);
  renderAgdlToCanvas2D(mkCtx(), { dv: new DataView(uk.buffer), bytes: uk, cmdCount: 1000, totalBytes: 48, vw: 360, vh: 640, commitSeq: 2 });
  fillCalls = 0; const sb = new Uint8Array(60); new DataView(sb.buffer).setUint32(40, 7 | (65535 << 16), true);
  renderAgdlToCanvas2D(mkCtx(), { dv: new DataView(sb.buffer), bytes: sb, cmdCount: 1, totalBytes: 60, vw: 360, vh: 640, commitSeq: 3 });
  out.starCap = fillCalls;
  drawnColors.length = 0;
  const zb = new Uint8Array(104), zdv = new DataView(zb.buffer);
  zdv.setUint32(40, 5 | (10000 << 16), true); zdv.setFloat32(44, 10, true); zdv.setFloat32(48, 10, true); zdv.setFloat32(52, 50, true); zdv.setFloat32(56, 10, true); zdv.setFloat32(60, 30, true); zdv.setFloat32(64, 50, true); zdv.setUint32(68, 0xFF0000FF, true);
  zdv.setUint32(72, 5 | (50000 << 16), true); zdv.setFloat32(76, 10, true); zdv.setFloat32(80, 10, true); zdv.setFloat32(84, 50, true); zdv.setFloat32(88, 10, true); zdv.setFloat32(92, 30, true); zdv.setFloat32(96, 50, true); zdv.setUint32(100, 0x0000FFFF, true);
  renderAgdlToCanvas2D(mkCtx(), { dv: zdv, bytes: zb, cmdCount: 2, totalBytes: 104, vw: 360, vh: 640, commitSeq: 99 });
  out.zColors = drawnColors.slice();

  const hud = { width: 360, height: 640, getContext: () => ({ clearRect() {}, save() {}, scale() {}, restore() {} }) };
  const comp = new AlienCompositeRenderer(hud, { webgl2: false }); comp.glCanvas = { width: 360, height: 640 };
  hud.width = 720; hud.height = 1280; comp.render({ dv: new DataView(new ArrayBuffer(40)), totalBytes: 40, vw: 360, vh: 640, commitSeq: 1 }, () => {});
  out.glSync = comp.glCanvas.width === 720 && comp.glCanvas.height === 1280 && typeof AlienWebGL2Renderer === 'function';
  const fp = new FramePacer(64); for (let i = 0; i < 64; i++) fp.record(i % 16 === 0 ? 24.5 : 16.6);
  const fpm = new FramePacer(32);
  out.fpStats = fp.stats(); out.fpMono = [fpm.tick(100), fpm.tick(116.5), fpm.tick(110), fpm.stats().samples];

  // Audio DSP + commit_seq dedup + AudioWorklet + single-flight mute/unmute
  const sfxBytes = new Uint8Array(fs.readFileSync(c.sfx));
  const au = new AlienAudioRtEngine(), di = await au.initWasm(sfxBytes);
  const pcm = au.renderCuePcm(14, 1.0);
  let peak = 0, fin = true;
  for (let i = 0; i < pcm.frames; i++) { if (!Number.isFinite(pcm.left[i]) || !Number.isFinite(pcm.right[i])) fin = false; peak = Math.max(peak, Math.abs(pcm.left[i])); }
  const mkSfx = (cs, id) => { const b = new ArrayBuffer(60), d = new DataView(b); d.setUint32(40, 10 | ((id & 255) << 8), true); d.setFloat32(44, 1, true); d.setFloat32(48, 0.5, true); return { dv: d, totalBytes: 60, commitSeq: cs }; };
  const f42 = mkSfx(42, 12);
  const dedupCounts = [];
  au.dispatchFrame(f42, 1, 1); dedupCounts.push(au.dispatchedCount);
  au.dispatchFrame(f42, 1, 1); dedupCounts.push(au.dispatchedCount);
  au.dispatchFrame(f42, 1, 0); dedupCounts.push(au.dispatchedCount);
  au.dispatchFrame(mkSfx(43, 13), 1, 1); dedupCounts.push(au.dispatchedCount);
  au.dispatchFrame(f42, 2, 1); dedupCounts.push(au.dispatchedCount);
  const tb = new ArrayBuffer(80), td = new DataView(tb); td.setUint32(40, 12, true); td.setUint32(60, 10 | (15 << 8), true); td.setFloat32(64, 1, true); td.setFloat32(68, 0.5, true);
  au.dispatchFrame({ dv: td, totalBytes: 80, commitSeq: 44 }, 2, 1); dedupCounts.push(au.dispatchedCount);
  const tf = { dv: new DataView(new ArrayBuffer(52)), totalBytes: 120, commitSeq: 45 }; tf.dv.setUint32(40, 10 | (14 << 8), true);
  const truncRc = au.dispatchFrame(tf, 2, 1);
  au.dispatchAgdl({ commitSeq: 1, mutatorGen: 3, totalBytes: 40 });
  const auRb = new AlienAudioRtEngine(); await auRb.initWasm(sfxBytes);
  auRb.setMusicEnabled(true); auRb.setMutatorGen(1);
  const badAu = new AlienAudioRtEngine();
  badAu.dspEx = { memory: new WebAssembly.Memory({ initial: 1 }), max_frames: () => 0, init() {}, param_set() {}, process() {}, io_out_offset: () => 0 };
  const bad0 = badAu.renderCuePcm(10, 1) === null;
  badAu.dspEx.max_frames = () => 128; badAu.dspEx.io_out_offset = () => 65536;
  const badOob = badAu.renderCuePcm(10, 1) === null;
  out.audio = { maxFrames: di.maxFrames, chOut: di.channelsOut, unlockNull: au.unlock(null), frames: pcm.frames, fin, peak, dedupCounts, truncRc, mutGen: au.lastMutatorGen, rbMusicEnabled: auRb.musicEnabled, rbLastMutGen: auRb.lastMutatorGen, bad0, badOob };

  // AudioWorklet processor + single-flight _initWorklet
  let Reg = null; const pA = globalThis.AudioWorkletProcessor, pR = globalThis.registerProcessor, pS = globalThis.sampleRate, pN = globalThis.AudioWorkletNode;
  try {
    globalThis.sampleRate = 48000;
    globalThis.AudioWorkletProcessor = class { constructor() { this.port = { onmessage: null, postMessage() {} }; } };
    globalThis.registerProcessor = (_n, Cls) => { Reg = Cls; };
    await import(`../../ext/game/web/game_audio_worklet.mjs?t=${Date.now()}`);
    const proc = new Reg();
    await proc.port.onmessage({ data: { type: 'init', module: await WebAssembly.compile(sfxBytes) } });
    await proc.port.onmessage({ data: { type: 'gain', value: 0 } });
    await proc.port.onmessage({ data: { type: 'cue', freq: 440, dur: 0.1, gain: 0.9 } });
    const oL = new Float32Array(128), oR = new Float32Array(128); proc.process([], [[oL, oR]]);
    proc.voiceTtl[14] = 9999; await proc.port.onmessage({ data: { type: 'mut_gen', gen: 1 } });
    const shimmer = proc.voiceTtl[14] === 9999 && proc.shimmerTtl > 0;
    const realMax = proc.ex.max_frames; proc.ex = { ...proc.ex, max_frames: () => 0 };
    const max0Ok = proc.process([], [[oL, oR]]) === true; proc.ex = { ...proc.ex, max_frames: realMax };
    let created = 0; const posted = [];
    globalThis.AudioWorkletNode = class { constructor() { created++; this.port = { onmessage: null, postMessage: (m) => posted.push(m) }; } connect() {} };
    const au2 = new AlienAudioRtEngine(); await au2.initWasm(sfxBytes);
    au2.ctx = { state: 'running', sampleRate: 48000, destination: {}, audioWorklet: { addModule: async () => new Promise((r) => setTimeout(r, 10)) } };
    await Promise.all([au2._initWorklet(), au2._initWorklet()]);
    au2.setMusicEnabled(true); au2.setMuted(true);
    const muteOk = posted.some((m) => m.type === 'gain' && m.value === 0) && posted.some((m) => m.type === 'music' && m.enabled === false);
    posted.length = 0; au2.muted = false;
    const unmuteOk = posted.some((m) => m.type === 'gain' && m.value === 0.42) && posted.some((m) => m.type === 'music' && m.enabled === true);
    out.worklet = { ready: proc.ready, gain0: proc.masterGain === 0, silent: oL.every((v) => v === 0) && oR.every((v) => v === 0), shimmer, max0Ok, created, muteOk, unmuteOk };
  } finally { globalThis.AudioWorkletProcessor = pA; globalThis.registerProcessor = pR; globalThis.sampleRate = pS; globalThis.AudioWorkletNode = pN; }

  // AlienGameStore probes (OPFS no WebLocks, localStorage quota demotion, OPFS writable abort)
  const pNoL = await probeStorageBackend({ WebAssembly, navigator: { storage: { getDirectory: async () => ({ getFileHandle: async () => {} }) } } });
  const lsData = new Map(); let lsFail = false;
  const qLS = { setItem(k, v) { if (k !== '__alien_games_probe__' && lsFail) throw new Error('QuotaExceededError'); lsData.set(k, String(v)); }, removeItem(k) { lsData.delete(k); }, getItem(k) { return lsData.has(k) ? lsData.get(k) : null; } };
  const st = new AlienGameStore('test_w3', { WebAssembly, localStorage: qLS });
  const open1 = await st.open(), rec0 = await st.recordHighScore('nebula_drop', 100, { bestTier: 2 });
  lsFail = true; const rec1 = await st.recordHighScore('nebula_drop', 1234, { bestTier: 5 });
  const rb1 = await st.getJson('hi_nebula_drop');
  lsData.set('test_w3:hi_saucer_breaker', JSON.stringify({ bestScore: 777, runs: 3, updatedAt: 1 }));
  const oth = await st.getJson('hi_saucer_breaker', null), recO = await st.recordHighScore('saucer_breaker', 10);
  let opfsAborted = false;
  const opfsSt = new AlienGameStore('test_opfs', { WebAssembly, navigator: { locks: { request: async () => {} }, storage: { getDirectory: async () => ({ getFileHandle: async () => ({}), getDirectoryHandle: async () => ({ getFileHandle: async () => ({ createWritable: async () => ({ write: async () => { throw new Error('QuotaExceededError'); }, close: async () => {}, abort: async () => { opfsAborted = true; } }) }) }) }) } } });
  const opfsOpen = await opfsSt.open(), resU = await opfsSt.setJson('k', undefined), resO = await opfsSt.setJson('hi_nd', { bestScore: 77 });
  await opfsSt.setJson('hi_corrupt', { bestScore: -50, runs: -9 });
  const san = await opfsSt.recordHighScore('corrupt', 42);
  out.store = { noLocksSel: pNoL.selected, noLocksOpfs: pNoL.opfs, noLocksWebLocks: pNoL.webLocks, open1, r0: rec0.bestScore, r1: rec1.bestScore, runs1: rec1.runs, demoted: st.backend, rb1: rb1.bestScore, oth: oth && oth.bestScore, recORuns: recO.runs, lsUnchanged: lsData.get('test_w3:hi_saucer_breaker') === JSON.stringify({ bestScore: 777, runs: 3, updatedAt: 1 }), opfsOpen, undefOk: resU.ok, resOBack: resO.backend, opfsAborted, safeKey: opfsSt._safeKey('..'), sanScore: san.bestScore, sanRuns: san.runs };

  // Ed25519 Agmp1StreamGate + live Saucer Breaker apply
  const kp = await globalThis.crypto.subtle.generateKey({ name: 'Ed25519' }, true, ['sign', 'verify']);
  const gate = new Agmp1StreamGate('saucer_breaker', kp.publicKey);
  const src1 = '(progn (set-param 0 430.0) (set-param 1 140.0))';
  const sig1 = new Uint8Array(await globalThis.crypto.subtle.sign({ name: 'Ed25519' }, kp.privateKey, buildAgmp1CanonicalMsg('saucer_breaker', gate.clientSessionId, 1n, src1)));
  const e1 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 1n, src: src1, sig: sig1 });
  const eRep = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 1n, src: src1, sig: sig1 });
  const eWs = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId + 1n, seq: 2n, src: src1, sig: sig1 });
  const eWg = await gate.verifyEnvelope({ game_id: 'kepler_dash', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: sig1 });
  const bSig = new Uint8Array(sig1); bSig[0] ^= 0xff;
  const msg2 = buildAgmp1CanonicalMsg('saucer_breaker', gate.clientSessionId, 2n, src1);
  const eBad = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: bSig });
  const sig2 = new Uint8Array(await globalThis.crypto.subtle.sign({ name: 'Ed25519' }, kp.privateKey, msg2));
  const e2 = await gate.verifyEnvelope({ game_id: 'saucer_breaker', session_id: gate.clientSessionId, seq: 2n, src: src1, sig: sig2 });
  const livec = await getLivec(c.livec);
  const cr2 = await livec.compileSource(e2.src);
  const hs = new AlienGameHost({ virtualW: 360, virtualH: 640 });
  await hs.boot(new Uint8Array(fs.readFileSync(c.sbWasm)), 'sb-w6');
  await hs.stepAndRender({ keysDown: 0, keysPressed: 16, vw: 360, vh: 640 }, 16667);
  const rr2 = livec.runActive(hs.readTelemetry(), hs.params, 42);
  const fm2 = await hs.stepAndRender({ keysDown: 0, keysPressed: 0, vw: 360, vh: 640 }, 16667, rr2.agov);
  hs.destroy();
  out.ed25519 = { ok1: e1.ok, seq: Number(gate.lastAcceptedSeq), repR: eRep.reason, wsR: eWs.reason, wgR: eWg.reason, badR: eBad.reason, ok2: e2.ok, crOk: cr2.ok, mutGen: fm2.mutatorGen };
  return out;
}

async function rollbackProbes(c) {
  const conv = [];
  for (const g of c.games) {
    const bytes = new Uint8Array(fs.readFileSync(g.wasm));
    const hA = new AlienGameHost({ seed: 20261210, vw: 360, vh: 640 }), hB = new AlienGameHost({ seed: 20261210, vw: 360, vh: 640 });
    await hA.boot(bytes, `${g.id}-a`); await hB.boot(bytes, `${g.id}-b`);
    const sA = new AlienRollbackSession(hA, 0), sB = new AlienRollbackSession(hB, 1);
    sA.captureBootSnapshot(); sB.captureBootSnapshot();
    const lAB = new SimulatedNetworkLink({ latencyTicks: 5, jitterTicks: 2, lossPct: 15, seed: 404 });
    const lBA = new SimulatedNetworkLink({ latencyTicks: 6, jitterTicks: 2, lossPct: 15, seed: 505 });
    let mono = true, pA = 0, pB = 0;
    for (let t = 0; t < 80; t++) {
      const aR = await sA.stepLocal({ keysDown: (t % 20) < 10 ? 8 : 4, keysPressed: (t % 17) === 0 ? 16 : 0, ptrX: 100 + (t * 7) % 160, ptrY: 480, ptrFlags: (t % 9) === 0 ? 1 : 0 });
      const bR = await sB.stepLocal({ keysDown: (t % 14) < 7 ? 4 : 8, keysPressed: (t % 13) === 0 ? 16 : 0, ptrX: 240 - (t * 5) % 140, ptrY: 460, ptrFlags: (t % 11) === 0 ? 1 : 0 });
      lAB.send(aR.tick, aR.input, t); lBA.send(bR.tick, bR.input, t);
      for (const b of lAB.deliver(t)) await sB.receiveRemoteBundle(b);
      for (const b of lBA.deliver(t)) await sA.receiveRemoteBundle(b);
      if (sA.confirmedTick < pA || sB.confirmedTick < pB) mono = false;
      pA = sA.confirmedTick; pB = sB.confirmedTick;
    }
    for (const b of lAB.flushAll()) await sB.receiveRemoteBundle(b);
    for (const b of lBA.flushAll()) await sA.receiveRemoteBundle(b);
    const aBef = sA.remoteAuth.size;
    await sA.receiveRemoteBundle([{ tick: 1 }, { tick: 999999999, input: { keysDown: 1 } }, null]);
    const snA = hA.snapshot(), snB = hB.snapshot();
    hA.destroy(); hB.destroy();
    conv.push({ id: g.id, mono, badIgn: sA.remoteAuth.size === aBef, snapLen: snA.byteLength, hashEq: hashBytes32(snA) === hashBytes32(snB), bytesEq: eqB(snA, snB), totalRb: sA.rollbackCount + sB.rollbackCount, maxResim: Math.max(sA.maxResimSteps, sB.maxResimSteps), dropped: lAB.packetsDropped + lBA.packetsDropped });
  }
  const bad = sanitizeInput({ ptrX: NaN, ptrY: Infinity, keysDown: -1, ptrFlags: 'bad' });
  const bl = combinePeerInputs({ ptrX: 180, ptrY: 480 }, { ptrX: NaN, ptrY: Infinity });
  let fb = 0;
  const fH = { ex: { memory: { buffer: new ArrayBuffer(4096) }, ag_step: () => -2 }, slabs: { ensure: () => ({ ptr: 64, cap: 256 }) }, snapshot: () => new Uint8Array(64), restore: () => 0, stepAndRender: async () => { await new Promise((r) => setTimeout(r, 2)); fb++; return { tick: fb }; } };
  const s = new AlienRollbackSession(fH, 0); s.captureBootSnapshot();
  await Promise.all([s.stepLocal({ keysDown: 1 }), s.stepLocal({ keysDown: 2 })]);
  const curTickAfterStep = s.currentTick;
  await s.receiveRemoteBundle([{ tick: 8, input: { keysDown: 8, ptrX: 220, ptrY: 410 } }]);
  await s.receiveRemoteBundle([{ tick: 0, input: { keysDown: 4, ptrX: 100, ptrY: 300 } }]);

  // 100,000-iteration randomized SimulatedNetworkLink + rbSlot + rbTargetClamped fuzzer
  let rng = 0x1337c0de, deliv = 0, fuzzOk = true;
  const nxt = () => { rng ^= (rng << 13) >>> 0; rng ^= (rng >>> 17) >>> 0; rng ^= (rng << 5) >>> 0; return rng >>> 0; };
  const lnk = new SimulatedNetworkLink({ seed: 42, latencyTicks: 4, jitterTicks: 2, lossPct: 18 });
  for (let t = 0; t < 100000; t++) {
    lnk.send(t, sanitizeInput({ keysDown: nxt() & 31, keysPressed: nxt() & 16, ptrX: nxt() % 360, ptrY: nxt() % 640, ptrFlags: nxt() & 1 }), t);
    const sl = rbSlot(t), tg = rbTargetClamped(Math.max(0, t - 12), t, Math.max(0, t - (nxt() % 20)));
    if (sl < 0 || sl >= 16 || tg < Math.max(0, t - 12) || tg > t) fuzzOk = false;
    for (const b of lnk.deliver(t)) {
      if (!Array.isArray(b) || b.length > 16 || b.some((p) => p.tick > t)) fuzzOk = false;
      deliv++;
    }
  }
  return { conv, edge: { sanOk: bad.ptrX === 180 && bad.ptrY === 480 && bad.keysDown === 0xffffffff && Number.isFinite(bl.ptrX) && Number.isFinite(bl.ptrY) && !inputEqual({ ptrX: NaN, ptrY: 480 }, { ptrX: 0, ptrY: 480 }) && inputEqual({ ptrX: NaN, ptrY: 480 }, { ptrX: 180, ptrY: 480 }), curTick: curTickAfterStep, lastRem: s.lastKnownRemote.keysDown, hiRem: s.highestRemoteTick, fb }, fuzz: { ok: fuzzOk, deliv } };
}

const out = [];
for (const cmd of JSON.parse(fs.readFileSync(0, 'utf8'))) {
  if (cmd.op === 'verify_game') out.push(await verifyGame(cmd));
  else if (cmd.op === 'livec_batch') out.push(await livecBatch(cmd));
  else if (cmd.op === 'hotreload') out.push(await hotreloadProbes(cmd));
  else if (cmd.op === 'subsystems') out.push(await hostSubsystemsProbes(cmd));
  else if (cmd.op === 'rollback') out.push(await rollbackProbes(cmd));
}
process.stdout.write(JSON.stringify(out));
