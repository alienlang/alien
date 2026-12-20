// tests/web/slice_w_wasm_shim.mjs -- Thin Node Wasm32 ABI + am_web_anim shim for slice_w_wasm_test.aln.
import fs from 'node:fs';
import zlib from 'node:zlib';
import { decodeAmbp } from '../../ext/touch/web/am_web_codec.mjs';
import { AlienWebPhysics, AlienWebAmbsTransport, AlienWebVarList } from '../../ext/touch/web/am_web_anim.mjs';

const toVal = (x) => (typeof x === 'string' && /^-?\d+n$/.test(x) ? BigInt(x.slice(0, -1)) : x);
const fromHex = (h) => Buffer.from(h, 'hex');
const toHex = (b) => Buffer.from(b).toString('hex');
const readOut = (w) => {
  const d = new DataView(w.memory.buffer, w.am_wasm_out_ptr() >>> 0, 32);
  const ptr = d.getUint32(16, true), len = d.getUint32(20, true);
  if ((ptr === 0) !== (len === 0) || ptr + len > w.memory.buffer.byteLength) throw new Error(`bad out ptr=${ptr} len=${len}`);
  const b = Buffer.from(new Uint8Array(w.memory.buffer, ptr, len));
  return { status: d.getInt32(0, true), flags: d.getUint32(4, true), token: `${d.getBigUint64(8, true)}n`, ptr, len, meta0: d.getUint32(24, true), meta1: d.getUint32(28, true), borrowed: toHex(b) };
};
const snap = (w) => {
  const o = readOut(w);
  return JSON.stringify([toHex(new Uint8Array(w.memory.buffer, w.am_wasm_out_ptr() >>> 0, 32)), o.borrowed, w.am_wasm_turn_state(), w.am_wasm_instance_gen(), w.am_wasm_committed_view_epoch(), w.am_wasm_committed_code_epoch(), w.am_wasm_committed_frame_seq(), w.memory.buffer.byteLength, [0, 1, 2].map((k) => [w.am_wasm_buf_ptr(k), w.am_wasm_buf_cap(k)])]);
};
const stageBytes = (w, kind, buf) => {
  const ptr = w.am_wasm_buf_ptr(kind) >>> 0, cap = w.am_wasm_buf_cap(kind);
  if (!(ptr > 0 && buf.length <= cap && ptr + buf.length <= w.memory.buffer.byteLength)) throw new Error(`stage oob k=${kind} len=${buf.length} cap=${cap}`);
  new Uint8Array(w.memory.buffer).set(buf, ptr);
  return buf.length;
};
const makeMeasure = (w) => {
  const o = readOut(w), q = fromHex(o.borrowed), count = q.readUInt32LE(20);
  if (q.toString('ascii', 0, 4) !== 'AMMQ' || q.readUInt16LE(4) !== 1 || q.readBigUInt64LE(8) !== toVal(o.token) || q.readUInt32LE(16) !== o.meta0 || q.readUInt16LE(6) !== o.meta1 || count <= 0) throw new Error('bad AMMQ');
  const b = Buffer.alloc(24 + 12 * count); q.copy(b, 0, 0, 24); b.write('AMMR');
  let p = 24;
  for (let i = 0; i < count; i++) {
    const max = Math.max(1, q.readInt32LE(p + 12)), len = q.readUInt16LE(p + 18);
    b.writeUInt32LE(q.readUInt32LE(p), 24 + i * 12);
    b.writeInt32LE(Math.min(max, len * 160), 28 + i * 12);
    b.writeInt32LE(Math.max(1, Math.ceil((len * 160) / max)) * 320, 32 + i * 12);
    p += 20 + len;
  }
  if (p !== q.length) throw new Error('AMMQ trailing');
  return b;
};

let inst = null, w = null, lastRc = 0, savedMeas = null, savedTok = 0n, phys = null, physH = {}, physLog = {}, rafQ = [], xport = null, xApplied = 0, xFailNext = false, xReenterRc = 0, vl = null;
const out = [];
for (const c of JSON.parse(fs.readFileSync(0, 'utf8'))) {
  if (c.op === 'validate') out.push({ ok: WebAssembly.validate(fs.readFileSync(c.path)) });
  else if (c.op === 'meta') {
    const buf = fs.readFileSync(c.path);
    const m = new WebAssembly.Module(buf);
    out.push({ imps: WebAssembly.Module.imports(m).length, exps: WebAssembly.Module.exports(m).map((e) => [e.name, e.kind]).sort(), gz6: zlib.gzipSync(buf, { level: 6 }).length, nodeMajor: parseInt(process.versions.node.split('.')[0], 10) });
  } else if (c.op === 'inst') {
    const r = await WebAssembly.instantiate(fs.readFileSync(c.path), {}); inst = r.instance; w = inst.exports;
    out.push({ mem: w.memory.buffer.byteLength });
  } else if (c.op === 'stage') out.push({ len: stageBytes(w, c.kind, fromHex(c.hex)) });
  else if (c.op === 'call') {
    const tok = toVal(readOut(w).token) || savedTok;
    const args = (c.args || []).map((a) => (a === '$TOK' ? tok : a === '$TOK_LO' ? (tok & 0xffffffffn) : a === '$TOK_FLIP' ? (tok ^ (1n << 48n)) : a === '$MEAS_LEN' ? savedMeas.length : a === '$CAP0_1' ? w.am_wasm_buf_cap(0) + 1 : a === '$CAP1_1' ? w.am_wasm_buf_cap(1) + 1 : a === '$CAP2_1' ? w.am_wasm_buf_cap(2) + 1 : toVal(a)));
    const before = c.chk ? snap(w) : null;
    const rc = w[`am_wasm_${c.fn}`](...args);
    if (typeof rc === 'number') lastRc = rc;
    out.push({ rc: typeof rc === 'bigint' ? `${rc}n` : rc, same: c.chk ? snap(w) === before : true, mem: w.memory.buffer.byteLength });
  } else if (c.op === 'state') {
    out.push({ out: readOut(w), ts: w.am_wasm_turn_state(), gen: w.am_wasm_instance_gen(), ve: w.am_wasm_committed_view_epoch(), ce: w.am_wasm_committed_code_epoch(), fs: w.am_wasm_committed_frame_seq(), mem: w.memory.buffer.byteLength, ptrs: [0, 1, 2].map((k) => w.am_wasm_buf_ptr(k)), caps: [0, 1, 2].map((k) => w.am_wasm_buf_cap(k)) });
  } else if (c.op === 'measure_reply') {
    if (c.save) { savedMeas = makeMeasure(w); savedTok = toVal(readOut(w).token); out.push({ len: savedMeas.length }); }
    else {
      const b = Buffer.from(savedMeas);
      if (c.corruptMeta0) b.writeUInt32LE(b.readUInt32LE(16) + 1, 16);
      out.push({ len: stageBytes(w, 2, b) });
    }
  } else if (c.op === 'until_patch') {
    let st = c.status === '$LAST' ? lastRc : c.status;
    for (let r = 0; st === 1 && r < 32; r++) st = w.am_wasm_provide_measures(toVal(readOut(w).token), stageBytes(w, 2, makeMeasure(w)));
    const o = readOut(w), patch = fromHex(o.borrowed);
    if (toVal(o.token)) savedTok = toVal(o.token);
    const dec = st === 2 ? decodeAmbp(patch, c.prof ?? 0).ops : [];
    out.push({ st, out: o, ts: w.am_wasm_turn_state(), patchHex: o.borrowed, labels: dec.filter((x) => x.op === 9).map((x) => x.str), tapId: dec.find((x) => x.op === 11 && x.ev === 2 && x.handler === 1)?.id ?? 0 });
  } else if (c.op === 'poison') {
    const trap = new WebAssembly.Instance(new WebAssembly.Module(Uint8Array.of(0, 97, 115, 109, 1, 0, 0, 0, 1, 4, 1, 96, 0, 0, 3, 2, 1, 0, 7, 8, 1, 4, 116, 114, 97, 112, 0, 0, 10, 5, 1, 3, 0, 0, 11))).exports.trap;
    const res = [];
    for (const [fn, kind] of [[trap, 'RuntimeError'], [() => { throw new RangeError('x'); }, 'RangeError']]) {
      let live = { ...w, am_wasm_step() { calls++; fn(); }, am_wasm_destroy() { calls++; throw new Error('must not call'); } }, calls = 0, caught = '';
      const inv = (n, ...a) => { if (!live) return 'FAULTED'; try { return live[n](...a); } catch (e) { live = null; throw e; } };
      try { inv('am_wasm_step', 0); } catch (e) { caught = e.name; }
      res.push({ kind, caught, after: inv('am_wasm_destroy'), calls });
    }
    out.push({ res });
  } else if (c.op === 'phys_new') {
    rafQ = []; physH = {}; physLog = {};
    phys = new AlienWebPhysics(w, { raf: c.useRaf ? (f) => { rafQ.push(f); return rafQ.length + 1000; } : () => 0 });
    out.push({ ok: true });
  } else if (c.op === 'phys_start') {
    const tag = c.tag; physLog[tag] = []; let fired = 0;
    const h = phys.startSpring(c.node, c.prop, c.unit, c.cur, c.vel, c.tgt, c.stiff, c.damp, (v, d) => {
      physLog[tag].push([v, d]); fired++;
      for (const act of c.hooks || []) {
        if ((act.on === 'first' && fired === 1) || (act.on === 'done' && d) || (act.on === 'le5' && fired <= 5)) {
          if (act.kind === 'cancel') phys.cancel(physH[act.ref]);
          else if (act.kind === 'start') physH[act.tag] = phys.startSpring(act.node + (act.inc ? fired : 0), act.prop, 1, act.cur, 0, act.tgt, act.stiff, act.damp, (v2, d2) => (physLog[act.tag] ||= []).push([v2, d2]));
        }
      }
    });
    physH[tag] = h; out.push({ h });
  } else if (c.op === 'phys_act') {
    if (c.act === 'retarget') out.push({ ok: phys.retargetSpring(physH[c.tag], c.tgt) });
    else if (c.act === 'cancel') out.push({ ok: phys.cancel(physH[c.tag]) });
    else if (c.act === 'tick') { for (let i = 0; i < (c.n || 1); i++) { if (c.untilIdle && phys.activeCount() === 0) break; phys.tick(c.dt === 'NaN' ? Number.NaN : c.dt); } out.push({ active: phys.activeCount(), cbs: phys._cbs.size, log: structuredClone(physLog), hs: { ...physH } }); }
    else if (c.act === 'chain') {
      let frame = 0, sf = 0, maxPer = 0, calls = 0, nestSettle = -1, maxNest = 0; const links = [];
      const go = (k) => { sf = frame; phys.startSpring(100 + k, 23, 1, 0, 0, 100, 300, 26, (_v, d) => { if (d) { links.push(frame - sf); if (k < 4) go(k + 1); } }); };
      go(0);
      for (frame = 1; frame <= 2000 && rafQ.length; frame++) { const fs = rafQ.splice(0); maxPer = Math.max(maxPer, fs.length); for (const f of fs) f(1000 + frame * 8.333); }
      const sched1 = phys._scheduled;
      phys.startSpring(200, 23, 1, 0, 0, 100, 300, 26, (_v, d) => { calls++; if (calls <= 5) phys.startSpring(210 + calls, 24, 1, 0, 0, 1, 300, 26, () => {}); if (d && nestSettle < 0) nestSettle = frame; });
      for (frame = 1; frame <= 400 && rafQ.length; frame++) { const fs = rafQ.splice(0); maxNest = Math.max(maxNest, fs.length); for (const f of fs) f(5000 + frame * 8.333); }
      out.push({ maxPer, links, sched1, maxNest, nestSettle, sched2: phys._scheduled });
    }
  } else if (c.op === 'ambs_new') {
    xApplied = 0; xFailNext = false; xReenterRc = 0;
    if (c.mode === 'reenter') xport = new AlienWebAmbsTransport(inst, () => { xReenterRc = xport.applyDirectGated(fromHex(c.reBp)); return true; });
    else if (c.mode === 'cross') { const xb = new AlienWebAmbsTransport(inst, () => true); xport = new AlienWebAmbsTransport(inst, () => { xReenterRc = xb.applyDirectGated(fromHex(c.reBp)); return true; }); }
    else xport = new AlienWebAmbsTransport(inst, () => { if (xFailNext) { xFailNext = false; return false; } xApplied++; return true; });
    out.push({ ok: true });
  } else if (c.op === 'ambs') {
    if (c.failNext) xFailNext = true;
    const rc = c.kind === 'direct' ? xport.applyDirectGated(fromHex(c.hex)) : xport.applyChunk(fromHex(c.hex));
    out.push({ rc, applied: xApplied, reenterRc: xReenterRc });
  } else if (c.op === 'vl') {
    if (!vl || c.fresh) vl = new AlienWebVarList(inst);
    const bi = (x) => (typeof x === 'string' && /^-?\d+n$/.test(x) ? BigInt(x.slice(0, -1)) : x);
    let r;
    if (c.fn === 'sticky') r = vl.stickyHeader(c.hs.map((h) => ({ id: h.id, top: bi(h.top), height: h.height })), bi(c.y));
    else if (c.fn === 'init') r = { rc: vl.init(c.cnt, c.defH), pages: w.memory.buffer.byteLength / 65536 };
    else if (c.fn === 'setH') r = vl.setHeightAnchored(c.idx, c.h, c.anchor, bi(c.scroll), c.vp);
    else if (c.fn === 'win') r = { ...vl.window(bi(c.scroll), c.vp, c.over), raw: Array.from(new BigInt64Array(w.memory.buffer, w.am_wasm_varlist_out_ptr(), 6)).map((v) => `${v}n`) };
    else if (c.fn === 'pull') r = { v: `${vl.pullStep(bi(c.st), c.ev, c.dy)}n` };
    else if (c.fn === 'swipe') { const s1 = vl.swipeStep(bi(c.st), c.ev, c.dx, c.w, c.thr); r = { v: `${s1}n`, reset: `${vl.swipeStep(s1, 7, 0, c.w, c.thr)}n` }; }
    else if (c.fn === 'sheet') r = { v: `${vl.sheetStep(bi(c.st), c.ev, c.dy, c.vy, c.vh, c.d0, c.d1, c.d2, c.allow)}n` };
    out.push(JSON.parse(JSON.stringify(r, (_k, v) => (typeof v === 'bigint' ? `${v}n` : v))));
  }
}
process.stdout.write(JSON.stringify(out));
