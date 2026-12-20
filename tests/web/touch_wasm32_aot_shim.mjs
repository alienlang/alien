// tests/web/touch_wasm32_aot_shim.mjs -- Thin Node/Bun Wasm32 VM+AOT runner for touch_wasm32_aot_test.aln.
import fs from 'node:fs';
import path from 'node:path';
import zlib from 'node:zlib';
import { encodeEvBatch, decodeAmbp, decodeAmmq, encodeAmmr } from '../../ext/touch/web/am_web_codec.mjs';
import { AM_EV_VIEWPORT, AM_EV_TAP, AM_BP_BIND_EVENT, AM_STATUS_MEASURE_PENDING, AM_STATUS_PATCH_PENDING, AM_ERR_INVALID, AM_ERR_OVERFLOW, AM_ERR_DIV_ZERO, AM_ERR_FUEL, AM_ERR_STACK, AM_ERR_OOM, AM_PROFILE_LEGACY_V1, AM_PROFILE_UI_V1 } from '../../ext/touch/web/am_web_protocol.mjs';

const artDir = process.argv[2];
const vmBytes = fs.readFileSync(path.join(artDir, 'alien_touch_vm.wasm'));
const coreBytes = fs.readFileSync(path.join(artDir, 'alien_touch_core.wasm'));
const coreValid = WebAssembly.validate(coreBytes);
const coreExports = WebAssembly.Module.exports(new WebAssembly.Module(coreBytes)).map((e) => e.name);
const hex = (b) => (b ? Buffer.from(b).toString('hex') : null);

function stepRaw(ex, mem, evBytes) {
  new Uint8Array(mem.buffer, ex.am_wasm_buf_ptr(1), evBytes.length).set(evBytes);
  let st = ex.am_wasm_step(evBytes.length);
  const outPtr = ex.am_wasm_out_ptr();
  while (st === AM_STATUS_MEASURE_PENDING) {
    const dv = new DataView(mem.buffer, outPtr, 32), tok = dv.getBigUint64(8, true);
    const q = decodeAmmq(new Uint8Array(mem.buffer, dv.getUint32(16, true), dv.getUint32(20, true)));
    const res = q.reqs.map((r) => ({ id: r.id, w: Math.min(r.maxWQ4 > 0 ? r.maxWQ4 : 6400, Math.max(16, r.text.length * 128)), h: 320 }));
    const ammr = encodeAmmr(dv.getUint32(28, true), tok, dv.getUint32(24, true), res);
    new Uint8Array(mem.buffer, ex.am_wasm_buf_ptr(2), ammr.length).set(ammr);
    st = ex.am_wasm_provide_measures(tok, ammr.length);
  }
  if (st !== AM_STATUS_PATCH_PENDING) return { status: st, patch: null };
  const dv = new DataView(mem.buffer, outPtr, 32), tok = dv.getBigUint64(8, true);
  const copy = new Uint8Array(mem.buffer, dv.getUint32(16, true), dv.getUint32(20, true)).slice();
  if (ex.am_wasm_commit(tok) !== 0) throw new Error('commit failed');
  ex.am_wasm_read_effects(); ex.am_wasm_ack_effects();
  return { status: st, patch: copy };
}
const vpEv = (ex) => encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [{ kind: AM_EV_VIEWPORT, target: 0, handler: 0, ts: 0, arg0: 16n, arg1: 6288, arg2: 13632, arg3: 0, arg4: 0, aux: 1 }]);
const tapEv = (ex, tid) => encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [{ kind: AM_EV_TAP, target: tid, handler: 1, ts: 100, arg0: 0n, arg1: 0, arg2: 0, arg3: ex.am_wasm_committed_view_epoch(), arg4: 0, aux: 0 }]);
const findTap = (patch, prof) => (decodeAmbp(patch, prof).ops.find((o) => o.op === AM_BP_BIND_EVENT && o.ev === AM_EV_TAP && o.handler === 1)?.id ?? 0);
const strsOf = (patch, prof) => (patch ? decodeAmbp(patch, prof).ops.filter((o) => o.str !== undefined).map((o) => o.str) : []);

async function runVm(prefix, prof, tier) {
  const ex = (await WebAssembly.instantiate(vmBytes, {})).instance.exports, mem = ex.memory;
  if (ex.am_wasm_init(prof, 0xFFFFFFFF, tier) !== 0) throw new Error('vm init');
  const bc = fs.readFileSync(`${prefix}.ambc`);
  new Uint8Array(mem.buffer, ex.am_wasm_buf_ptr(0), bc.length).set(bc);
  if (ex.am_wasm_load_bytecode(bc.length) !== 0) throw new Error('vm load');
  const p1 = stepRaw(ex, mem, vpEv(ex));
  const p2 = p1.patch ? stepRaw(ex, mem, tapEv(ex, findTap(p1.patch, prof))) : null;
  ex.am_wasm_destroy();
  return { p1: { status: p1.status, patch: hex(p1.patch) }, p2: p2 ? { status: p2.status, patch: hex(p2.patch) } : null, strs: p2 ? strsOf(p2.patch, prof) : [] };
}

async function runAot(prefix, prof, tier, restart, hookMode) {
  const appBytes = fs.readFileSync(`${prefix}.aot.wasm`), valid = WebAssembly.validate(appBytes);
  let appExp = null, armed = false, fired = false, constCalls = 0;
  const ex = (await WebAssembly.instantiate(coreBytes, { app: { init: (c, o) => appExp.init(c, o), update: (c, s, e, o) => appExp.update(c, s, e, o), view: (c, s, o) => appExp.view(c, s, o), render_row: (c, s, l, i, o) => appExp.render_row(c, s, l, i, o), meta: (w) => appExp.meta(w) } })).instance.exports;
  const mem = ex.memory, uninitRc = ex.am_wasm_register_aot();
  const roGlobal = new WebAssembly.Global({ value: 'i32', mutable: false }, ex.am_wasm_rodata_base());
  const spGlobal = new WebAssembly.Global({ value: 'i32', mutable: true }, ex.am_wasm_argstack_base());
  const env = Object.assign({}, ex, { memory: mem, rodata_base: roGlobal, aot_sp: spGlobal });
  if (hookMode) for (const [nm, fn] of Object.entries(ex)) if (typeof fn === 'function') env[nm] = (...args) => {
    if (hookMode === 'fuel_zero' && armed && nm.startsWith('am_rt_')) { new DataView(mem.buffer).setBigInt64(args[0] + 48, 0n, true); armed = false; fired = true; }
    else if (hookMode === 'tail_fuel1' && armed && nm === 'am_rt_const_str') { constCalls++; if (constCalls === 1) new DataView(mem.buffer).setBigInt64(args[0] + 48, 1n, true); }
    return fn(...args);
  };
  appExp = (await WebAssembly.instantiate(appBytes, { env })).instance.exports;
  const turn = () => {
    if (ex.am_wasm_init(prof, 0xFFFFFFFF, tier) !== 0 || ex.am_wasm_register_aot() !== 0) throw new Error('aot init');
    const p1 = stepRaw(ex, mem, vpEv(ex));
    if (p1.patch && hookMode) armed = true;
    const p2 = p1.patch ? stepRaw(ex, mem, tapEv(ex, findTap(p1.patch, prof))) : null;
    ex.am_wasm_destroy();
    const leaked = spGlobal.value !== ex.am_wasm_argstack_base();
    return { p1: { status: p1.status, patch: hex(p1.patch) }, p2: p2 ? { status: p2.status, patch: hex(p2.patch) } : null, leaked };
  };
  const first = turn(), second = restart ? turn() : null;
  return { valid, uninitRc, first, second, fired, constCalls };
}

const out = [];
for (const c of JSON.parse(fs.readFileSync(0, 'utf8'))) {
  if (c.op === 'pair') {
    const vm = c.noVm ? null : await runVm(c.prefix, c.prof, c.tier ?? 2);
    const aot = await runAot(c.prefix, c.prof, c.tier ?? 2, !!c.restart, c.hook || null);
    out.push({ vm, aot });
  } else if (c.op === 'imports') {
    const m = new WebAssembly.Module(fs.readFileSync(c.path));
    out.push({ imps: WebAssembly.Module.imports(m).filter((i) => i.module === 'env' && i.kind === 'function').map((i) => i.name) });
  }
}
const coreGz9 = zlib.gzipSync(coreBytes, { level: 9 }).length;
const picPath = path.join(artDir, 'alienpic.aot.wasm');
const picGz9 = fs.existsSync(picPath) ? zlib.gzipSync(fs.readFileSync(picPath), { level: 9 }).length : -1;
const proto = { profLegacy: AM_PROFILE_LEGACY_V1, profUi: AM_PROFILE_UI_V1, stPatch: AM_STATUS_PATCH_PENDING, errInvalid: AM_ERR_INVALID, errOverflow: AM_ERR_OVERFLOW, errDivZero: AM_ERR_DIV_ZERO, errFuel: AM_ERR_FUEL, errStack: AM_ERR_STACK, errOom: AM_ERR_OOM };
const runtime = typeof Bun !== 'undefined' ? `Bun ${Bun.version}` : `Node ${process.version}`;
process.stdout.write(JSON.stringify({ runtime, coreValid, coreExports, coreGz9, picGz9, proto, out }));
