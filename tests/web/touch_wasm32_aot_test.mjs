// tests/web/touch_wasm32_aot_test.mjs -- First-class Wasm32 Direct AOT parity,
// validation, budget & error-path test suite (Node.js & Bun).
import fs from "node:fs";
import path from "node:path";
import zlib from "node:zlib";
import assert from "node:assert/strict";
import { encodeEvBatch, decodeAmbp, decodeAmmq, encodeAmmr } from "../../ext/touch/web/am_web_codec.mjs";
import {
  AM_EV_VIEWPORT, AM_EV_TAP, AM_BP_BIND_EVENT,
  AM_STATUS_MEASURE_PENDING, AM_STATUS_PATCH_PENDING,
  AM_PROFILE_LEGACY_V1, AM_PROFILE_UI_V1, AM_ERR_INVALID,
} from "../../ext/touch/web/am_web_protocol.mjs";

const artDir = process.argv[2];
assert.ok(artDir, "usage: node tests/web/touch_wasm32_aot_test.mjs <artifacts_dir>");

const vmBytes = fs.readFileSync(path.join(artDir, "alien_touch_vm.wasm"));
const coreBytes = fs.readFileSync(path.join(artDir, "alien_touch_core.wasm"));
assert.ok(WebAssembly.validate(coreBytes), "alien_touch_core.wasm must validate");

function stepInst(ex, mem, evBytes) {
  new Uint8Array(mem.buffer, ex.am_wasm_buf_ptr(1), evBytes.length).set(evBytes);
  let st = ex.am_wasm_step(evBytes.length);
  const outPtr = ex.am_wasm_out_ptr();
  while (st === AM_STATUS_MEASURE_PENDING) {
    const dv = new DataView(mem.buffer, outPtr, 32);
    const tok = dv.getBigUint64(8, true);
    const q = decodeAmmq(new Uint8Array(mem.buffer, dv.getUint32(16, true), dv.getUint32(20, true)));
    const res = q.reqs.map((r) => ({
      id: r.id,
      w: Math.min(r.maxWQ4 > 0 ? r.maxWQ4 : 400 * 16, Math.max(16, r.text.length * 8 * 16)),
      h: 20 * 16,
    }));
    const ammr = encodeAmmr(dv.getUint32(28, true), tok, dv.getUint32(24, true), res);
    new Uint8Array(mem.buffer, ex.am_wasm_buf_ptr(2), ammr.length).set(ammr);
    st = ex.am_wasm_provide_measures(tok, ammr.length);
  }
  assert.equal(st, AM_STATUS_PATCH_PENDING, `expected PATCH_PENDING, got ${st}`);
  const dv = new DataView(mem.buffer, outPtr, 32);
  const tok = dv.getBigUint64(8, true);
  const copy = new Uint8Array(mem.buffer, dv.getUint32(16, true), dv.getUint32(20, true)).slice();
  assert.equal(ex.am_wasm_commit(tok), 0, "commit failed");
  ex.am_wasm_read_effects();
  ex.am_wasm_ack_effects();
  return copy;
}

function findTapTarget(patchBytes, prof) {
  const dec = decodeAmbp(patchBytes, prof);
  for (const op of dec.ops) {
    if (op.op === AM_BP_BIND_EVENT && op.ev === AM_EV_TAP && op.handler === 1) return op.id;
  }
  return 0;
}

async function runVm(name, prof) {
  const { instance } = await WebAssembly.instantiate(vmBytes, {});
  const ex = instance.exports;
  const mem = ex.memory;
  assert.equal(ex.am_wasm_init(prof, 0xFFFFFFFF, 2), 0);
  const bc = fs.readFileSync(path.join(artDir, `${name}.ambc`));
  new Uint8Array(mem.buffer, ex.am_wasm_buf_ptr(0), bc.length).set(bc);
  assert.equal(ex.am_wasm_load_bytecode(bc.length), 0);
  const vp = encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [
    { kind: AM_EV_VIEWPORT, target: 0, handler: 0, ts: 0, arg0: 16n, arg1: 393 * 16, arg2: 852 * 16, arg3: 0, arg4: 0, aux: 1 },
  ]);
  const p1 = stepInst(ex, mem, vp);
  const tid = findTapTarget(p1, prof);
  const tap = encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [
    { kind: AM_EV_TAP, target: tid, handler: 1, ts: 100, arg0: 0n, arg1: 0, arg2: 0, arg3: ex.am_wasm_committed_view_epoch(), arg4: 0, aux: 0 },
  ]);
  const p2 = stepInst(ex, mem, tap);
  ex.am_wasm_destroy();
  return { p1, p2 };
}

async function runAot(name, prof) {
  const appBytes = fs.readFileSync(path.join(artDir, `${name}.aot.wasm`));
  assert.ok(WebAssembly.validate(appBytes), `${name}.aot.wasm must validate`);
  let appExp = null;
  const { instance: coreInst } = await WebAssembly.instantiate(coreBytes, {
    app: {
      init: (c, o) => appExp.init(c, o),
      update: (c, s, e, o) => appExp.update(c, s, e, o),
      view: (c, s, o) => appExp.view(c, s, o),
      render_row: (c, s, l, i, o) => appExp.render_row(c, s, l, i, o),
      meta: (w) => appExp.meta(w),
    },
  });
  const ex = coreInst.exports;
  const mem = ex.memory;
  // Uninitialized register_aot must fail closed with AM_ERR_INVALID.
  assert.equal(ex.am_wasm_register_aot(), AM_ERR_INVALID);
  const roGlobal = new WebAssembly.Global({ value: "i32", mutable: false }, ex.am_wasm_rodata_base());
  const spGlobal = new WebAssembly.Global({ value: "i32", mutable: true }, ex.am_wasm_argstack_base());
  const envImports = Object.assign({}, ex, { memory: mem, rodata_base: roGlobal, aot_sp: spGlobal });
  const { instance: appInst } = await WebAssembly.instantiate(appBytes, { env: envImports });
  appExp = appInst.exports;
  assert.equal(ex.am_wasm_init(prof, 0xFFFFFFFF, 2), 0);
  assert.equal(ex.am_wasm_register_aot(), 0);
  const vp = encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [
    { kind: AM_EV_VIEWPORT, target: 0, handler: 0, ts: 0, arg0: 16n, arg1: 393 * 16, arg2: 852 * 16, arg3: 0, arg4: 0, aux: 1 },
  ]);
  const p1 = stepInst(ex, mem, vp);
  const tid = findTapTarget(p1, prof);
  const tap = encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [
    { kind: AM_EV_TAP, target: tid, handler: 1, ts: 100, arg0: 0n, arg1: 0, arg2: 0, arg3: ex.am_wasm_committed_view_epoch(), arg4: 0, aux: 0 },
  ]);
  const p2 = stepInst(ex, mem, tap);
  ex.am_wasm_destroy();
  return { p1, p2 };
}

for (const [name, prof] of [
  ["counter", AM_PROFILE_LEGACY_V1],
  ["w1_flex500", AM_PROFILE_LEGACY_V1],
  ["w4_bump10k", AM_PROFILE_LEGACY_V1],
  ["w5_chat60", AM_PROFILE_LEGACY_V1],
  ["alienpic", AM_PROFILE_UI_V1],
]) {
  const vm = await runVm(name, prof);
  const aot = await runAot(name, prof);
  assert.deepEqual(aot.p1, vm.p1, `${name} frame 1 AMBP mismatch`);
  assert.deepEqual(aot.p2, vm.p2, `${name} frame 2 AMBP mismatch`);
}

// Validate w2_diff1k compiles & validates cleanly too.
const w2Bytes = fs.readFileSync(path.join(artDir, "w2_diff1k.aot.wasm"));
assert.ok(WebAssembly.validate(w2Bytes), "w2_diff1k.aot.wasm must validate");

// Verify sub-50 KiB combined gzip-9 Wasm budget for 3-screen AlienPic AOT!
const coreGz = zlib.gzipSync(coreBytes, { level: 9 }).length;
const picGz = zlib.gzipSync(fs.readFileSync(path.join(artDir, "alienpic.aot.wasm")), { level: 9 }).length;
assert.ok(coreGz + picGz <= 50 * 1024, `AlienPic AOT Wasm gzip ${coreGz + picGz} > 50 KiB`);
console.log(`[PASS] touch_wasm32_aot_test (${typeof Bun !== "undefined" ? "Bun " + Bun.version : "Node " + process.version}): 6/6 validated, 5/5 byte-exact AMBP parity, core+alienpic=${coreGz}+${picGz}=${coreGz + picGz} B gz9 (<= 50 KiB)`);
