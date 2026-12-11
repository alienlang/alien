// Slice W Part 1: build the actual freestanding engine and drive its wire ABI.
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { accessSync, constants, mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { gzipSync } from 'node:zlib';
import { decodeAmbp } from '../../ext/touch/web/am_web_codec.mjs';
import { AlienWebPhysics, AlienWebAmbsTransport, AlienWebVarList } from '../../ext/touch/web/am_web_anim.mjs';

const root = fileURLToPath(new URL('../../', import.meta.url));
const runner = join(root, 'build/alien-run');
const [UNINIT, NO_CODE, IDLE, MEASURE, PATCH] = [0, 1, 2, 3, 4];
const [INVALID, STACK, OOM, PENDING, EFFECTS, BUSY] = [-1, -6, -7, -16, -17, -21];
const [BC, AMEV, AMMR] = [0, 1, 2];
const [LEGACY, WAVE3, UI] = [0, 1, 2];
const WIDGET = 0;
const [DEEP_LINK, PINCH] = [14, 15];
const bad = 0xffffffff;
const exportNames = [
  'init', 'destroy', 'turn_state', 'instance_gen', 'out_ptr', 'buf_ptr', 'buf_cap',
  'load_bytecode', 'step', 'provide_measures', 'commit', 'abort', 'emit_recovery_reset',
  'read_effects', 'ack_effects', 'committed_view_epoch', 'committed_code_epoch', 'committed_frame_seq',
  'anim_start_spring', 'anim_retarget_spring', 'anim_cancel',
  'anim_active_count', 'anim_tick', 'anim_out_ptr',
  'ambs_admit_direct', 'ambs_commit_direct', 'ambs_feed', 'ambs_commit', 'ambs_abort',
  'varlist_out_ptr', 'varlist_init', 'varlist_set_height_anchored', 'varlist_window',
  'prim_sticky_header', 'prim_pull_step', 'prim_sheet_step', 'prim_swipe_step',
];
const devExportNames = ['hot_reload', 'hot_reload_live', 'apply_delta', 'tape_start', 'tape_stop', 'tape_count',
  'tape_replay_reload'];
const RELOAD_DIFF_AUTO_MIGRATE = 3;

function run(script, ...args) {
  const result = spawnSync(runner, [script, ...args], { cwd: root, encoding: 'utf8', timeout: 120_000 });
  assert.ifError(result.error);
  assert.equal(result.status, 0, `${script}:\n${result.stdout}${result.stderr}`);
  return result.stdout;
}

function fixture(tmp, name, source) {
  const src = source === undefined ? `examples/touch/${name}.aln` : join(tmp, `${name}.aln`);
  if (source !== undefined) writeFileSync(src, source);
  const file = join(tmp, `${name}.ambc`);
  run('examples/touch/emit_bytecode.aln', src, file);
  return readFileSync(file);
}

function stage(w, kind, bytes) {
  const ptr = w.am_wasm_buf_ptr(kind) >>> 0;
  assert(ptr > 0 && bytes.length <= w.am_wasm_buf_cap(kind));
  assert(ptr + bytes.length <= w.memory.buffer.byteLength);
  new Uint8Array(w.memory.buffer).set(bytes, ptr);
  return bytes.length;
}

function out(w) {
  const d = new DataView(w.memory.buffer, w.am_wasm_out_ptr() >>> 0, 32);
  const [ptr, len] = [d.getUint32(16, true), d.getUint32(20, true)];
  assert.equal(ptr === 0, len === 0);
  assert(ptr + len <= w.memory.buffer.byteLength);
  return { status: d.getInt32(0, true), flags: d.getUint32(4, true),
    token: d.getBigUint64(8, true), ptr, len, meta0: d.getUint32(24, true), meta1: d.getUint32(28, true) };
}

const empty = status => ({ status, flags: 0, token: 0n, ptr: 0, len: 0, meta0: 0, meta1: 0 });
function borrowed(w) {
  const { ptr, len } = out(w);
  return Buffer.from(new Uint8Array(w.memory.buffer, ptr, len));
}

function snapshot(w) {
  return [Buffer.from(new Uint8Array(w.memory.buffer, w.am_wasm_out_ptr(), 32)), borrowed(w),
    ...['turn_state', 'instance_gen', 'committed_view_epoch', 'committed_code_epoch',
      'committed_frame_seq'].map(n => w[`am_wasm_${n}`]()), w.memory.buffer.byteLength,
    ...[BC, AMEV, AMMR].flatMap(k => [w.am_wasm_buf_ptr(k), w.am_wasm_buf_cap(k)])];
}

function rejects(w, name, status, ...args) {
  const before = snapshot(w);
  assert.equal(w[`am_wasm_${name}`](...args), status, name);
  assert.deepEqual(snapshot(w), before, `${name} must not admit the call`);
}

function illegalCalls(w, state, dev) {
  const pending = state === MEASURE || state === PATCH;
  const readyError = pending ? PENDING : INVALID;
  if (state !== UNINIT) rejects(w, 'init', BUSY, bad, 0, bad);
  if (state !== NO_CODE) rejects(w, 'load_bytecode', state === UNINIT ? INVALID : BUSY, bad);
  if (state !== IDLE) {
    rejects(w, 'step', readyError, bad);
    rejects(w, 'emit_recovery_reset', readyError);
    rejects(w, 'read_effects', readyError);
    rejects(w, 'ack_effects', readyError);
    if (dev) {
      rejects(w, 'hot_reload', readyError, bad, bad);
      rejects(w, 'hot_reload_live', readyError, bad, bad, 0);
      rejects(w, 'apply_delta', readyError, bad, bad);
      rejects(w, 'tape_start', readyError);
      rejects(w, 'tape_replay_reload', readyError, bad, 0);
    }
  }
  if (state !== MEASURE) rejects(w, 'provide_measures', INVALID, 0n, bad);
  if (state !== PATCH) rejects(w, 'commit', INVALID, 0n);
  if (!pending) rejects(w, 'abort', INVALID, 0n, bad);
}

function batch(w, kind = 0, { gen = 1, stale = false } = {}) {
  const b = Buffer.alloc(kind === 0 ? 20 : 64);
  b.write('AMEV');
  b.writeUInt16LE(1, 4);
  b.writeUInt32LE(stale ? 0 : w.am_wasm_committed_view_epoch(), 8);
  b.writeUInt32LE(stale ? 0 : w.am_wasm_committed_frame_seq(), 12);
  b.writeUInt32LE(Number(kind !== 0), 16);
  if (kind) {
    b[20] = kind;
    if (kind === 1) {
      b.writeBigInt64LE(16n, 36);
      b.writeUInt32LE(5000, 44);
      b.writeInt32LE(10000, 48);
      b.writeUInt32LE(gen, 60);
    } else {
      b.writeUInt32LE(w.am_wasm_committed_view_epoch(), 52);
    }
  }
  return b;
}

function measurement(w) {
  const q = borrowed(w);
  const o = out(w);
  assert.equal(q.toString('ascii', 0, 4), 'AMMQ');
  assert.equal(q.readUInt16LE(4), 1);
  assert.equal(q.readBigUInt64LE(8), o.token);
  assert.equal(q.readUInt32LE(16), o.meta0);
  assert.equal(q.readUInt16LE(6), o.meta1);
  const count = q.readUInt32LE(20);
  assert(count > 0);
  const b = Buffer.alloc(24 + 12 * count);
  q.copy(b, 0, 0, 24);
  b.write('AMMR');
  let p = 24;
  for (let i = 0; i < count; i++) {
    const max = Math.max(1, q.readInt32LE(p + 12));
    const len = q.readUInt16LE(p + 18);
    b.writeUInt32LE(q.readUInt32LE(p), 24 + i * 12);
    b.writeInt32LE(Math.min(max, len * 160), 28 + i * 12);
    b.writeInt32LE(Math.max(1, Math.ceil(len * 160 / max)) * 320, 32 + i * 12);
    p += 20 + len;
  }
  assert.equal(p, q.length);
  return b;
}

function untilPatch(w, status) {
  for (let round = 0; status === 1 && round < 32; round++) {
    const token = out(w).token;
    status = w.am_wasm_provide_measures(token, stage(w, AMMR, measurement(w)));
  }
  assert.equal(status, 2);
  const o = out(w);
  assert.equal(o.flags, 1);
  assert.equal(o.status, 2);
  assert(o.token > 0xffffffffn);
  assert.equal(w.am_wasm_turn_state(), PATCH);
  const bytes = borrowed(w);
  assert.equal(bytes.toString('ascii', 0, 4), 'AMBP');
  assert.equal(bytes.readUInt16LE(4), 1);
  return bytes;
}

function commit(w) {
  const token = out(w).token;
  assert.equal(w.am_wasm_commit(token), 0);
  assert.equal(w.am_wasm_turn_state(), IDLE);
  assert.deepEqual(out(w), empty(0));
}

function exerciseCounter(w, counter, dev, profile = LEGACY) {
  assert.equal(w.am_wasm_turn_state(), UNINIT);
  rejects(w, 'init', INVALID, bad, 0, 0);
  rejects(w, 'init', INVALID, UI + 1, 0, WIDGET);
  rejects(w, 'init', INVALID, UI + 256, 0, WIDGET); // do not truncate to the core's stored byte
  rejects(w, 'init', INVALID, profile, 0, bad);
  illegalCalls(w, UNINIT, dev);
  assert.equal(w.am_wasm_init(profile, 0, WIDGET), 0);
  assert.equal(w.memory.buffer.byteLength, (dev ? 23 : 22) * 65536);
  assert.equal(w.am_wasm_buf_cap(BC), 32 * 1024); // AM_SLAB_WIDGET, not the default slab
  assert.equal(w.am_wasm_turn_state(), NO_CODE);
  assert(w.am_wasm_load_bytecode(0) < 0);
  assert.deepEqual(out(w), empty(out(w).status));
  rejects(w, 'load_bytecode', INVALID, w.am_wasm_buf_cap(BC) + 1);
  illegalCalls(w, NO_CODE, dev);
  assert.equal(w.am_wasm_load_bytecode(stage(w, BC, counter)), 0);
  assert.equal(w.am_wasm_turn_state(), IDLE);
  assert.equal(w.am_wasm_step(0), INVALID); // malformed, but in capacity and admitted
  assert.deepEqual(out(w), empty(INVALID));
  assert.equal(w.am_wasm_step(stage(w, AMEV, batch(w, 10))), INVALID); // permanent wire hole
  assert.deepEqual(out(w), empty(INVALID));
  rejects(w, 'emit_recovery_reset', INVALID);
  rejects(w, 'step', INVALID, w.am_wasm_buf_cap(AMEV) + 1);
  illegalCalls(w, IDLE, dev);
  assert.equal(w.am_wasm_step(stage(w, AMEV, batch(w, 1))), 1);
  assert.equal(w.am_wasm_turn_state(), MEASURE);
  illegalCalls(w, MEASURE, dev);
  assert.equal(out(w).flags, 2);
  const { token, meta0 } = out(w);
  assert(token > 0xffffffffn);
  rejects(w, 'abort', INVALID, token, bad);
  rejects(w, 'provide_measures', INVALID, token & 0xffffffffn, bad);
  rejects(w, 'provide_measures', INVALID, token, w.am_wasm_buf_cap(AMMR) + 1);
  const reply = measurement(w);
  assert.equal(w.am_wasm_provide_measures(token, 0), INVALID);
  assert.equal(w.am_wasm_turn_state(), MEASURE);
  assert.deepEqual(out(w), empty(INVALID));
  const badReply = Buffer.from(reply);
  badReply.writeUInt32LE(meta0 + 1, 16);
  assert.equal(w.am_wasm_provide_measures(token, stage(w, AMMR, badReply)), -15);
  assert.deepEqual(out(w), empty(-15));
  const first = untilPatch(w, w.am_wasm_provide_measures(token, stage(w, AMMR, reply)));
  assert.equal(first.readUInt16LE(6), 1);
  illegalCalls(w, PATCH, dev);
  const patchToken = out(w).token;
  rejects(w, 'commit', INVALID, patchToken & 0xffffffffn);
  rejects(w, 'abort', INVALID, patchToken ^ (1n << 48n), 1);
  rejects(w, 'abort', INVALID, patchToken, bad);
  commit(w);
  assert.equal(w.am_wasm_committed_frame_seq(), first.readUInt32LE(12));
  assert.equal(w.am_wasm_committed_view_epoch(), first.readUInt32LE(8));
  rejects(w, 'commit', INVALID, patchToken);
  assert.equal(w.am_wasm_read_effects(), 0);
  assert.deepEqual(out(w), empty(0));

  const stale = batch(w, 0, { stale: true });
  const recovery = untilPatch(w, w.am_wasm_step(stage(w, AMEV, stale)));
  assert.equal(recovery.readUInt16LE(6), 1);
  commit(w);
  const sequence = w.am_wasm_committed_frame_seq();
  assert.equal(w.am_wasm_step(stage(w, AMEV, stale)), 0);
  assert.equal(w.am_wasm_committed_frame_seq(), sequence);
  untilPatch(w, w.am_wasm_emit_recovery_reset());
  assert.equal(w.am_wasm_abort(out(w).token, 2), 0);
  assert.equal(w.am_wasm_committed_frame_seq(), sequence);

  if (dev) {
    rejects(w, 'hot_reload', INVALID, w.am_wasm_buf_cap(BC) + 1, 0);
    rejects(w, 'hot_reload', INVALID, counter.length, w.am_wasm_buf_cap(AMEV) + 1);
    const epoch = w.am_wasm_committed_code_epoch();
    assert(w.am_wasm_hot_reload(0, 0) < 0);
    assert.deepEqual(out(w), empty(out(w).status));
    assert.equal(w.am_wasm_committed_code_epoch(), epoch);
    untilPatch(w, w.am_wasm_hot_reload(stage(w, BC, counter), 0));
    assert.equal(out(w).meta1, epoch + 1);
    commit(w);
    assert.equal(w.am_wasm_committed_code_epoch(), epoch + 1);
  }
  return first;
}

// Dev-only AmDevTape: only committed step turns are recorded; a replay re-runs them
// through the staged AMBC's update(), and a trap rolls back to the committed frame.
function tapBatch(w, node) {
  const b = batch(w, 2);
  b.writeUInt32LE(node, 24);
  b.writeUInt32LE(1, 28);
  return b;
}

function labels(patch) {
  return decodeAmbp(patch, LEGACY).ops.filter((o) => o.op === 9).map((o) => o.str);
}

function exerciseTape(w, counter, double, trap) {
  assert.equal(w.am_wasm_init(LEGACY, 0, WIDGET), 0);
  const fresh = w.memory.buffer.byteLength;
  assert.equal(w.am_wasm_tape_count(), 0);
  assert.equal(w.am_wasm_load_bytecode(stage(w, BC, counter)), 0);
  const mount = untilPatch(w, w.am_wasm_step(stage(w, AMEV, batch(w, 1))));
  const bind = decodeAmbp(mount, LEGACY).ops.find((o) => o.op === 11 && o.ev === 2 && o.handler === 1);
  assert(bind, 'counter tap binding');
  commit(w);
  const tap = () => untilPatch(w, w.am_wasm_step(stage(w, AMEV, tapBatch(w, bind.id))));
  assert.equal(w.am_wasm_tape_replay_reload(stage(w, BC, double), RELOAD_DIFF_AUTO_MIGRATE), INVALID);
  assert.equal(w.am_wasm_tape_start(), 0);
  assert(w.memory.buffer.byteLength > fresh, 'tape pages grow past the tier budget');
  for (let i = 0; i < 3; i++) { tap(); commit(w); }
  tap();
  assert.equal(w.am_wasm_abort(out(w).token, 1), 0);
  assert.equal(w.am_wasm_tape_count(), 3, 'committed taps only');
  const epoch = w.am_wasm_committed_code_epoch();
  const replay = untilPatch(w, w.am_wasm_tape_replay_reload(stage(w, BC, double), RELOAD_DIFF_AUTO_MIGRATE));
  assert.deepEqual(labels(replay), ['Count: 6'], 'checkpoint 0 + 3 replayed taps of +2');
  commit(w);
  assert.equal(w.am_wasm_committed_code_epoch(), epoch + 1);
  assert.equal(w.am_wasm_tape_count(), 3, 'a replay never re-records its history');
  const seq = w.am_wasm_committed_frame_seq();
  assert.equal(w.am_wasm_tape_replay_reload(stage(w, BC, trap), RELOAD_DIFF_AUTO_MIGRATE), -3);
  const o = out(w);
  assert.equal(o.meta1, 1, 'the first recorded turn trapped');
  assert.equal(w.am_wasm_turn_state(), IDLE);
  assert.equal(w.am_wasm_committed_code_epoch(), epoch + 1);
  assert.equal(w.am_wasm_committed_frame_seq(), seq);
  assert.deepEqual(labels(tap()), ['Count: 8'], 'rolled back to the +2 code');
  commit(w);
  assert.equal(w.am_wasm_tape_count(), 4);
  assert.equal(w.am_wasm_tape_stop(), 0);
  tap(); commit(w);
  assert.equal(w.am_wasm_tape_count(), 4, 'stopped tape records nothing');
  untilPatch(w, w.am_wasm_hot_reload_live(stage(w, BC, counter), 0, RELOAD_DIFF_AUTO_MIGRATE));
  commit(w);
  assert.equal(w.am_wasm_committed_code_epoch(), epoch + 2);
  const identity = Buffer.alloc(84);
  identity.write('AMDP');
  identity.writeUInt16LE(1, 4);
  counter.copy(identity, 8, counter.length - 32);
  counter.copy(identity, 40, counter.length - 32);
  assert.equal(w.am_wasm_apply_delta(0, identity.length), INVALID);
  const both = Buffer.concat([counter, identity]);
  assert.equal(w.am_wasm_apply_delta(counter.length, stage(w, AMEV, both) - counter.length), 0);
  assert.deepEqual(borrowed(w), counter, 'identity AMDP rebuilds the base AMBC');
  identity[50] ^= 1;
  assert(w.am_wasm_apply_delta(counter.length, stage(w, AMEV, Buffer.concat([counter, identity])) - counter.length) < 0);
  w.am_wasm_destroy();
  assert.equal(w.am_wasm_init(LEGACY, 0, WIDGET), 0);
  assert.equal(w.am_wasm_tape_count(), 0, 'destroy drops the tape');
  w.am_wasm_destroy();
}

// Verify profile admission for Wave 3 (DEEP_LINK) and UI (PINCH) wire events.
// Per Wave 3 §A.5.4, DEEP_LINK is a singleton flags-0 batch stamped with
// committed_code_epoch and a canonical route; PINCH accepts REQUEST_RESET=1.
function exerciseProfileEvents(w, profile) {
  const route = Buffer.from('/photo/0', 'utf8');
  const deepLink = Buffer.concat([batch(w, DEEP_LINK), route]);
  deepLink.writeUInt16LE(route.length, 22);
  deepLink.writeUInt32LE(w.am_wasm_committed_code_epoch(), 52);
  const pinch = batch(w, PINCH);
  pinch.writeUInt32LE(1, 24); // node_id
  pinch.writeUInt32LE(1, 28); // handler_id (counter has no pinch binding)
  pinch.writeBigInt64LE(16n, 36); // minimum valid scale
  const malformed = Buffer.from(pinch);
  malformed.writeBigInt64LE(15n, 36);
  const sequence = w.am_wasm_committed_frame_seq();
  for (const [event, admitted, reqReset] of [
    [deepLink, profile !== LEGACY, false],
    [pinch, profile === UI, true],
    [malformed, false, true],
  ]) {
    if (reqReset) event.writeUInt16LE(1, 6); // AM_EV_FLAG_REQUEST_RESET
    const status = w.am_wasm_step(stage(w, AMEV, event));
    if (admitted) {
      const pf = untilPatch(w, status).readUInt16LE(6);
      assert.ok(reqReset ? pf === 1 : (pf === 0 || pf === 1), `unexpected patch flags ${pf}`);
      assert.equal(w.am_wasm_abort(out(w).token, 2), 0);
    } else {
      assert.equal(status, INVALID, `profile ${profile}, event ${event[20]}`);
      assert.deepEqual(out(w), empty(INVALID));
    }
    assert.equal(w.am_wasm_turn_state(), IDLE);
    assert.equal(w.am_wasm_committed_frame_seq(), sequence);
  }
}

const effectSource = `
(caps log)
(def init () -> i64 0)
(def update ((s i64) (ev Event)) (cons s (vec (make-effect 2 "wire log"))))
(def view ((s i64)) (v-spacer 1 (default-style)))
`;

function exerciseEffects(w, bc, dev) {
  assert.equal(w.am_wasm_init(0, 2, 1), 0);
  assert.equal(w.am_wasm_load_bytecode(stage(w, BC, bc)), 0);
  untilPatch(w, w.am_wasm_step(stage(w, AMEV, batch(w, 1))));
  commit(w);
  untilPatch(w, w.am_wasm_step(stage(w, AMEV, batch(w, 7)))); // NAV_POP dispatches update
  commit(w);
  assert.equal(w.am_wasm_read_effects(), 0);
  assert.equal(out(w).flags, 4);
  assert.equal(out(w).meta0, w.am_wasm_committed_code_epoch());
  assert.equal(borrowed(w).toString('ascii', 0, 4), 'AMEF');
  rejects(w, 'step', EFFECTS, bad); // order 2 masks invalid length (order 3)
  rejects(w, 'emit_recovery_reset', EFFECTS);
  if (dev) rejects(w, 'hot_reload', EFFECTS, bad, bad);
  assert.equal(w.am_wasm_ack_effects(), 0);
  assert.equal(w.am_wasm_read_effects(), 0);
  assert.deepEqual(out(w), empty(0));
}

// The VM's view entry adds one live VM frame to the 255 calls to chain.
// Wrapping its result adds a VNode level without adding a VM call frame.
function treeSource(calls, outer) {
  let expr = `(chain ${calls} st)`;
  for (let i = 0; i < outer; i++) expr = `(v-vstack ${300 + i} st (vec ${expr}))`;
  return `
(def init () -> i64 0)
(def update ((s i64) (ev Event)) (cons s nil))
(def- chain ((n i64) (st Style))
  (if (= n 1) (v-spacer 1 st) (v-vstack n st (vec (chain (- n 1) st)))))
(def view ((s i64)) (let ((st (default-style))) ${expr}))
`;
}

function exerciseDepth(w, bc, expected) {
  assert.equal(w.am_wasm_init(0, 0, 2), 0);
  assert.equal(w.am_wasm_load_bytecode(stage(w, BC, bc)), 0);
  const status = w.am_wasm_step(stage(w, AMEV, batch(w, 1)));
  assert.equal(status, expected);
  if (status < 0) {
    assert.deepEqual(out(w), empty(status));
    assert.equal(w.am_wasm_turn_state(), IDLE);
    assert.equal(w.am_wasm_committed_frame_seq(), 0);
    return;
  }
  const patch = untilPatch(w, status);
  // 256 CREATE (6 B) and SET_FRAME (21 B), 255 INSERT (13 B), one
  // SET_ROOT (5 B) and one empty PRESENT_STACK (2 B).
  assert.equal(patch.readUInt32LE(16), 769);
  assert.equal(patch.length, 20 + 256 * (6 + 21) + 255 * 13 + 5 + 2);
  commit(w);
  untilPatch(w, w.am_wasm_step(stage(w, AMEV, batch(w)))); // run recursive diff on the tree too
  commit(w);
}

function readULEB(b, p) {
  let n = 0;
  let factor = 1;
  while (true) {
    const x = b.readUInt8(p++);
    n += (x & 127) * factor;
    if (!(x & 128)) return [n, p];
    factor *= 128;
    assert(factor <= 2 ** 28);
  }
}

function section(bytes, id) {
  for (let p = 8; p < bytes.length;) {
    const [len, first] = readULEB(bytes, p + 1);
    if (bytes[p] === id) return [p, first, first + len];
    p = first + len;
  }
  assert.fail(`expected section ${id}`);
}

function limitMemory(bytes) {
  const [start, first, end] = section(bytes, 5);
  const [min] = readULEB(bytes, first + 2);
  assert.equal(bytes[first], 1);
  assert.equal(bytes[first + 1], 0);
  assert(min < 128);
  const limited = Buffer.from([5, 4, 1, 1, min, min]);
  return Buffer.concat([bytes.subarray(0, start), limited, bytes.subarray(end)]);
}

function uleb(value) {
  const digits = [];
  while (value >= 128) {
    digits.push((value & 127) | 128);
    value = Math.floor(value / 128);
  }
  return Buffer.from([...digits, value]);
}

function replaceSection(bytes, id, body) {
  const [start, , end] = section(bytes, id);
  return Buffer.concat([bytes.subarray(0, start), Buffer.of(id), uleb(body.length), body, bytes.subarray(end)]);
}

function exportEntry(bytes, name) {
  const [, ex] = section(bytes, 7);
  let [count, p] = readULEB(bytes, ex);
  while (count--) {
    const [len, start] = readULEB(bytes, p);
    const indexAt = start + len + 1;
    const [index, end] = readULEB(bytes, indexAt);
    if (bytes.toString('ascii', start, start + len) === name) return [index, indexAt, end];
    p = end;
  }
  assert.fail(`missing export ${name}`);
}

function replaceBody(bytes, id, body) {
  const [, code, codeEnd] = section(bytes, 10);
  let [, p] = readULEB(bytes, code);
  for (let i = 0; i < id; i++) {
    const [len, start] = readULEB(bytes, p);
    p = start + len;
  }
  const [len, start] = readULEB(bytes, p);
  const changed = Buffer.concat([bytes.subarray(code, p), uleb(body.length), body,
    bytes.subarray(start + len, codeEnd)]);
  return replaceSection(bytes, 10, changed);
}

function debugFunctionId(mod, name) {
  const [data] = WebAssembly.Module.customSections(mod, 'name');
  const b = Buffer.from(data);
  for (let p = 0; p < b.length;) {
    const [len, start] = readULEB(b, p + 1);
    if (b[p] === 1) {
      let [n, at] = readULEB(b, start);
      while (n--) {
        const [id, pos] = readULEB(b, at);
        const [size, text] = readULEB(b, pos);
        at = text + size;
        if (b.toString('ascii', text, at) === name) return id;
      }
    }
    p = start + len;
  }
  assert.fail(`missing linked function name ${name}`);
}

function functionArity(bytes, id) {
  const [, fm] = section(bytes, 3);
  let [, p] = readULEB(bytes, fm);
  let type;
  for (let i = 0; i <= id; i++) [type, p] = readULEB(bytes, p);
  const [, ts] = section(bytes, 1);
  [, p] = readULEB(bytes, ts);
  for (let i = 0; i <= type; i++) {
    assert.equal(bytes[p], 0x60);
    const [args, start] = readULEB(bytes, p + 1);
    if (i === type) return args;
    const [results, resultAt] = readULEB(bytes, start + args);
    p = resultAt + results;
  }
  assert.fail('missing linked function type');
}

// Linker substitution is test-only. No invalid module can be published.
function expectAuditRejection(tmp, bytes, problem) {
  assert(WebAssembly.validate(bytes));
  const input = join(tmp, 'rejected.wasm');
  const fakeLd = join(tmp, 'test-linker');
  writeFileSync(input, bytes);
  writeFileSync(fakeLd, `#!${process.execPath}\nconst fs = require('node:fs');\n`
    + `fs.copyFileSync(${JSON.stringify(input)}, process.argv[process.argv.indexOf('-o') + 1]);\n`, { mode: 0o700 });
  const dest = join(tmp, 'reject-output');
  const result = spawnSync(runner, ['ext/touch/web/build_wasm.aln', '--release', '--out-dir', dest], {
    cwd: root, encoding: 'utf8', timeout: 120_000, env: { ...process.env, ALIEN_WASM_LD: fakeLd },
  });
  assert.ifError(result.error);
  assert.notEqual(result.status, 0);
  assert.match(result.stderr, problem);
  assert.throws(() => accessSync(dest), { code: 'ENOENT' });
}

function selfCall(id, arity) {
  const args = Array.from({ length: arity }, (_, i) => Buffer.concat([Buffer.of(32), uleb(i)]));
  return Buffer.concat([Buffer.of(0), ...args, Buffer.of(16), uleb(id), Buffer.of(11)]);
}

function checkAuditRejections(tmp, bytes, mod) {
  const [outId] = exportEntry(bytes, 'am_wasm_out_ptr');
  expectAuditRejection(tmp, replaceBody(bytes, outId, selfCall(outId, 0)), /unaudited recursive edge: am_wasm_out_ptr/u);
  const lay = debugFunctionId(mod, 'lay_fill');
  expectAuditRejection(tmp, replaceBody(bytes, lay, selfCall(lay, functionArity(bytes, lay))), /changed linked recursion witness: lay_fill/u);
  const r1 = debugFunctionId(mod, 'lay_round1_iw');
  expectAuditRejection(tmp, replaceBody(bytes, r1, Buffer.of(0, 65, 0, 11)),
    /changed linked recursion witness: lay_round1_iw/u);
  const [genId] = exportEntry(bytes, 'am_wasm_instance_gen');
  const cycle = replaceBody(replaceBody(bytes, outId, selfCall(genId, 0)), genId, selfCall(outId, 0));
  expectAuditRejection(tmp, cycle, /call cycle at am_wasm_(?:out_ptr|instance_gen)/u);
  // One i32 local, allocate 16 bytes, return 1 without restoring the stack.
  const leak = Buffer.of(1, 1, 127, 35, 0, 65, 16, 107, 34, 0, 36, 0, 65, 1, 11);
  expectAuditRejection(tmp, replaceBody(bytes, outId, leak), /missing stack restore/u);
  const early = Buffer.concat([leak.subarray(0, -1), Buffer.of(12, 0, 32, 0, 65, 16, 106, 36, 0, 65, 1, 11)]);
  expectAuditRejection(tmp, replaceBody(bytes, outId, early), /stack restore bypassed by early exit/u);
  // Explicit `return` (op 15) without restoring stack must still be rejected.
  const earlyRet = Buffer.of(1, 1, 127, 35, 0, 65, 16, 107, 34, 0, 36, 0, 65, 1, 15, 11);
  expectAuditRejection(tmp, replaceBody(bytes, outId, earlyRet), /stack restore bypassed by early exit/u);
  // Restoring stack inside a block and falling through `end` (without `return`) must be rejected.
  const fallThrough = Buffer.of(1, 1, 127, 35, 0, 65, 16, 107, 34, 0, 36, 0, 2, 64, 32, 0, 65, 16, 106, 36, 0, 11, 65, 1, 11);
  expectAuditRejection(tmp, replaceBody(bytes, outId, fallThrough), /control or side effect after stack restore/u);
  const [step] = exportEntry(bytes, 'am_wasm_step');
  const [, indexAt, indexEnd] = exportEntry(bytes, 'am_wasm_commit');
  const [, start, end] = section(bytes, 7);
  const wrongSig = Buffer.concat([bytes.subarray(start, indexAt), uleb(step), bytes.subarray(indexEnd, end)]);
  expectAuditRejection(tmp, replaceSection(bytes, 7, wrongSig), /wrong export signature: am_wasm_commit/u);
}

// Verify an unrelated PATH wasm-ld does not hijack bundled toolchain selection.
function checkBundledToolchainPreference(tmp) {
  const pathDir = join(tmp, 'path-bin');
  mkdirSync(pathDir, { recursive: true });
  const poisonLd = join(pathDir, 'wasm-ld');
  writeFileSync(poisonLd, '#!/bin/sh\necho "HIJACKED_PATH_WASMLD" >&2\nexit 99\n', { mode: 0o700 });
  const env = { ...process.env, PATH: `${pathDir}:${process.env.PATH || ''}` };
  delete env.ALIEN_WASM_CLANG;
  delete env.ALIEN_WASM_LD;
  delete env.CLANG;
  // Run when at least one candidate compiler ships a bundled wasm-ld in its own search dirs.
  const hasBundled = ['clang', 'clang.par'].some((cc) => {
    const r = spawnSync(cc, ['--print-search-dirs'], { encoding: 'utf8', timeout: 10_000, env });
    if (r.status !== 0) return false;
    const line = (r.stdout || '').split('\n').map((l) => l.trim()).find((l) => l.startsWith('programs: ='));
    if (!line) return false;
    return line.slice('programs: ='.length).split(':').some((d) => {
      if (!d) return false;
      try { accessSync(join(d, 'wasm-ld'), constants.X_OK); return true; } catch { return false; }
    });
  });
  if (!hasBundled) return;
  const dest = join(tmp, 'tc-out');
  const res = spawnSync(runner, ['ext/touch/web/build_wasm.aln', '--release', '--out-dir', dest], {
    cwd: root, encoding: 'utf8', timeout: 120_000, env,
  });
  assert.ifError(res.error);
  const combined = `${res.stdout}\n${res.stderr}`;
  assert.doesNotMatch(combined, /HIJACKED_PATH_WASMLD/u, `unrelated PATH wasm-ld hijacked bundled toolchain: ${combined}`);
  assert.equal(res.status, 0, `bundled toolchain build failed with PATH wasm-ld present: ${combined}`);
  accessSync(join(dest, 'alien_touch_vm.wasm'), constants.R_OK);
}

async function memoryLifecycle(bytes, mod, dev) {
  const freshPages = dev ? [23, 59, 116] : [22, 57, 110];
  for (let tier = 0; tier < 3; tier++) {
    const { exports: w } = await WebAssembly.instantiate(mod, {});
    assert.equal(w.am_wasm_init(0, 0, tier), 0);
    const highWater = w.memory.buffer.byteLength;
    assert.equal(highWater, freshPages[tier] * 65536);
    let end = 0;
    for (const kind of [BC, AMEV, AMMR]) {
      const p = w.am_wasm_buf_ptr(kind);
      assert(p > 0 && p >= end && w.am_wasm_buf_cap(kind) > 0);
      end = p + w.am_wasm_buf_cap(kind);
      assert(end <= highWater);
    }
    assert.equal(w.am_wasm_buf_cap(bad), 0);
    const gen = w.am_wasm_instance_gen();
    w.am_wasm_destroy();
    assert.equal(w.am_wasm_instance_gen(), gen + 1);
    assert.equal(w.am_wasm_turn_state(), UNINIT);
    assert.deepEqual(out(w), empty(0));
    assert.equal(w.am_wasm_buf_ptr(BC), 0);
    assert.equal(w.am_wasm_init(0, 0, 0), 0);
    assert.equal(w.memory.buffer.byteLength, highWater);
  }
  const { instance: { exports: w } } = await WebAssembly.instantiate(limitMemory(bytes), {});
  const g = w.am_wasm_instance_gen();
  const before = w.memory.buffer;
  assert.equal(w.am_wasm_init(0, 0, 2), OOM);
  assert.equal(w.memory.buffer, before);
  assert.equal(w.am_wasm_turn_state(), UNINIT);
  assert.equal(w.am_wasm_instance_gen(), g);
  assert.deepEqual(out(w), empty(OOM));
  illegalCalls(w, UNINIT, dev); // reject without erasing the OOM record
  rejects(w, 'init', INVALID, UI + 256, 0, WIDGET);
  rejects(w, 'init', INVALID, UI, 0, bad);
}

// Stand-in for the host's terminal exception boundary. In particular, a fault
// is not ordinary teardown and must not call any export, including destroy.
function poisonBoundary(exports) {
  let live = exports;
  return (name, ...args) => {
    if (live === null) return 'FAULTED';
    try {
      return live[name](...args);
    } catch (cause) {
      live = null;
      throw cause;
    }
  };
}

function exercisePoison(w) {
  // Minimal module whose only export executes `unreachable`.
  const trap = new WebAssembly.Instance(new WebAssembly.Module(Uint8Array.of(
    0, 97, 115, 109, 1, 0, 0, 0, 1, 4, 1, 96, 0, 0, 3, 2, 1, 0,
    7, 8, 1, 4, 116, 114, 97, 112, 0, 0, 10, 5, 1, 3, 0, 0, 11,
  ))).exports.trap;
  function rangeError() { throw new RangeError('synthetic engine exception'); }
  for (const [step, errorType] of [[trap, WebAssembly.RuntimeError], [rangeError, RangeError]]) {
    let calls = 0;
    const invoke = poisonBoundary({
      ...w,
      am_wasm_step() { calls++; step(); },
      am_wasm_destroy() { calls++; assert.fail('poisoned instance must be discarded'); },
    });
    assert.throws(() => invoke('am_wasm_step', 0), errorType);
    assert.equal(invoke('am_wasm_destroy'), 'FAULTED');
    assert.equal(calls, 1);
  }
}

// Drive the same fixed AMMR replies through the LP64 core. Compare the
// emitted AMBP bytes, not native structs or addresses.
const nativeCounter = `
#include <stdio.h>
#include <stdlib.h>
#include "am_runtime.h"

int main(int argc, char **argv) {
    static uint8_t bc[32768], ev[64], mr[AM_AMMR_HDR_SIZE + 12U * AM_MAX_MEASURE_BATCH];
    if (argc != 2 || sizeof(void *) != 8) return 2;
    FILE *f = fopen(argv[1], "rb");
    if (!f) return 3;
    size_t n = fread(bc, 1, sizeof bc, f);
    if (ferror(f) || !feof(f) || fclose(f)) return 4;
    size_t slab_size = am_app_required_bytes_for(&AM_SLAB_WIDGET);
    void *slab = aligned_alloc(16, slab_size);
    if (!slab) return 5;
    AmApp *app = am_app_init_with_config(0, slab, slab_size, &AM_SLAB_WIDGET);
    if (!app || am_app_load_bytecode(app, bc, n)) return 6;
    am_amev_write_header(ev, sizeof ev, 0, 0, 0, 1);
    ev[20] = AM_EV_VIEWPORT;
    am_wr_u64(ev + 36, 16);
    am_wr_u32(ev + 44, 5000);
    am_wr_i32(ev + 48, 10000);
    am_wr_u32(ev + 60, 1);
    AmPatchEnvelope patch;
    AmMeasureEnvelope measure;
    int rc = am_app_step(app, ev, sizeof ev, &patch, &measure);
    for (int i = 0; rc == AM_STATUS_MEASURE_PENDING && i < 32; ++i) {
        const uint8_t *q = measure.ammq_bytes;
        uint32_t count = am_rd_u32(q + 20);
        if (count > AM_MAX_MEASURE_BATCH) return 7;
        am_ammr_write_header(mr, sizeof mr, measure.round, measure.pending_token,
                             measure.measure_env_gen, count);
        size_t pos = 24;
        for (uint32_t j = 0; j < count; ++j) {
            uint8_t *row = mr + 24 + 12 * j;
            uint16_t len = am_rd_u16(q + pos + 18);
            int w = am_rd_i32(q + pos + 12);
            if (w < 1) w = 1;
            int natural = 160 * len;
            int lines = natural ? (natural + w - 1) / w : 1;
            am_wr_u32(row, am_rd_u32(q + pos));
            am_wr_i32(row + 4, natural < w ? natural : w);
            am_wr_i32(row + 8, 320 * lines);
            pos += 20 + len;
        }
        if (pos != measure.ammq_len) return 8;
        rc = am_app_provide_measures(app, measure.pending_token, mr, 24 + 12 * count, &patch, &measure);
    }
    if (rc != AM_STATUS_PATCH_PENDING) return 9;
    size_t written = fwrite(patch.patch_bytes, 1, patch.patch_len, stdout);
    uint32_t expected = patch.patch_len;
    am_app_destroy(app);
    free(slab);
    return written == expected ? 0 : 10;
}
`;

function nativeParity(tmp, patch) {
  const cc = process.env.CC || 'cc';
  const probe = spawnSync(cc, ['--version'], { cwd: root, timeout: 10_000 });
  if (probe.error?.code === 'ENOENT') {
    console.log('[SKIP] LP64 AMBP parity: C compiler not found');
    return;
  }
  assert.ifError(probe.error);
  assert.equal(probe.status, 0, probe.stderr?.toString());
  const src = join(tmp, 'native-counter.c');
  const exe = join(tmp, 'native-counter');
  const core = 'ext/touch/core';
  writeFileSync(src, nativeCounter);
  const ccResult = spawnSync(cc, ['-std=c11', '-O2', '-Wall', '-Wextra', '-Werror',
    '-DALIEN_TOUCH_RELEASE', '-DAM_NO_HOST_ALLOC', '-I', core, src,
    ...['codec', 'layout', 'reconcile', 'runtime', 'vm'].map(n => `${core}/am_${n}.c`), '-o', exe],
  { cwd: root, timeout: 60_000 });
  assert.ifError(ccResult.error);
  assert.equal(ccResult.status, 0, ccResult.stderr?.toString());
  const result = spawnSync(exe, [join(tmp, 'counter.ambc')], { timeout: 10_000 });
  assert.ifError(result.error);
  assert.equal(result.status, 0, result.stderr?.toString());
  assert.deepEqual(patch, result.stdout);
  console.log('PASS byte-for-byte LP64 counter AMBP parity');
}

try {
  accessSync(runner, constants.X_OK);
} catch {
  console.error('[SKIP] Slice W Wasm test: build/alien-run not found');
  process.exit(1);
}
assert(Number(process.versions.node.split('.')[0]) >= 22, 'requires Node 22 or later');
const tmp = mkdtempSync(join(tmpdir(), 'alien-slice-w-'));
try {
  const counter = fixture(tmp, 'counter');
  const counterSource = readFileSync(join(root, 'examples/touch/counter.aln'), 'utf8');
  const double = fixture(tmp, 'counter-double', counterSource.replace('(+ (State-count s) 1)', '(+ (State-count s) 2)'));
  const divTrap = fixture(tmp, 'counter-trap',
    counterSource.replace('(+ (State-count s) 1)', '(/ 1 (- (State-count s) (State-count s)))'));
  const effects = fixture(tmp, 'effects', effectSource);
  const edge = fixture(tmp, 'depth-256', treeSource(255, 1));
  const treeOverflow = fixture(tmp, 'tree-257', treeSource(255, 2));
  const vmOverflow = fixture(tmp, 'vm-257', treeSource(256, 1));
  let firstRelease;
  for (const dev of [false, true]) {
    const log = run('ext/touch/web/build_wasm.aln', dev ? '--dev' : '--release', '--out-dir', tmp);
    const file = dev ? 'alien_touch_vm_dev.wasm' : 'alien_touch_vm.wasm';
    const bytes = readFileSync(join(tmp, file));
    if (!dev) {
      for (const sym of ['hot_reload', 'tape_', 'apply_delta']) assert(!bytes.includes(Buffer.from(sym)), `Release retains ${sym}`);
    }
    const metrics = log.match(/raw=(\d+) gzip=(\d+) stack=(\d+) bytes/u);
    assert(metrics, log);
    assert.equal(Number(metrics[1]), bytes.length);
    assert(Number(metrics[2]) <= (dev ? 60 : 48) * 1024);
    assert(gzipSync(bytes, { level: 6 }).length <= (dev ? 60 : 48) * 1024);
    assert(Number(metrics[3]) > 0 && Number(metrics[3]) <= 192 * 1024);
    const { module: mod, instance } = await WebAssembly.instantiate(bytes, {});
    const expected = exportNames.map(n => [`am_wasm_${n}`, 'function']);
    if (dev) expected.push(...devExportNames.map(n => [`am_wasm_${n}`, 'function']));
    expected.push(['memory', 'memory']);
    assert.deepEqual(WebAssembly.Module.imports(mod), []);
    assert.deepEqual(WebAssembly.Module.exports(mod).map(e => [e.name, e.kind]).sort(), expected.sort());
    const first = exerciseCounter(instance.exports, counter, dev);
    // Wave 12A: verify freestanding 120 Hz am_anim Wasm32 physics exports + AlienWebPhysics controller!
    const phys = new AlienWebPhysics(instance.exports, { raf: () => 0 });
    let lastVal = 0, settled = false;
    const ah = phys.startSpring(7, 23, 1, 1.0, 0.0, 2.4, 300.0, 26.0, (v, done) => { lastVal = v; if (done) settled = true; });
    assert(ah !== 0, 'am_wasm_anim_start_spring handle');
    assert.equal(phys.activeCount(), 1);
    assert.equal(phys.retargetSpring(ah, 2.0), true);
    for (let t = 0; t < 240 && !settled; t++) phys.tick(8333);
    assert(settled && lastVal === 512, `Wasm32 120 Hz spring settles cleanly to target 2.0 (got ${lastVal})`);
    assert.equal(phys.activeCount(), 0);
    assert.equal(phys._cbs.size, 0, 'settled spring cleans up callback map');
    // Negative/NaN dtUs must clamp to 0 (never wrap -1 >>> 0 = 60s jump) and same-(node,prop) slots stay isolated.
    let c1 = 0, c2 = 0, s1 = false, s2 = false;
    const hA = phys.startSpring(9, 23, 1, 0.0, 0.0, 1.0, 300.0, 26.0, () => { c1++; });
    const hB = phys.startSpring(9, 23, 1, 0.0, 0.0, 2.0, 300.0, 26.0, (v, done) => { c2++; if (done) s2 = true; });
    assert(hA !== 0 && hB !== 0 && hA !== hB, 'distinct handles for same (node, prop)');
    phys.tick(-1);
    phys.tick(Number.NaN);
    assert.equal(phys.activeCount(), 2, 'negative/NaN dtUs does not jump 60s or settle springs');
    assert.equal(phys.cancel(hA), true);
    assert.equal(phys._cbs.size, 1, 'cancel cleans up callback map');
    for (let t = 0; t < 240 && !s2; t++) phys.tick(8333);
    assert(s2 && !s1 && c1 > 0 && c2 > c1, 'isolated per-slot callbacks without collision');
    assert.equal(phys._cbs.size, 0, 'all callbacks removed after settle');
    // R1-P1: A (slot 0, running) + B (slot 1, settles now); A's callback starts C in B's freed slot 1.
    // B must still get its settled callback and C must NOT steal B's callback or be evicted from _cbs.
    {
      const p1 = new AlienWebPhysics(instance.exports, { raf: () => 0 });
      const got = { A: [], B: [], C: [] };
      let hC = 0, started = false;
      const hA1 = p1.startSpring(1, 23, 1, 0.0, 0.0, 100.0, 5.0, 1.0, (v, d) => {
        got.A.push([v, d]);
        if (!started) {
          started = true;
          hC = p1.startSpring(3, 23, 1, 10.0, 0.0, 20.0, 300.0, 26.0, (v2, d2) => got.C.push([v2, d2]));
        }
      });
      const hB1 = p1.startSpring(2, 23, 1, 7.0, 0.0, 7.0, 300.0, 26.0, (v, d) => got.B.push([v, d]));
      p1.tick(8333);
      assert.equal(hC & 0xFFFF, hB1 & 0xFFFF, 'R1-P1 C reuses B settled slot');
      assert.deepEqual(got.B, [[1792, true]], 'R1-P1 B receives its settled callback');
      assert.deepEqual(got.C, [], 'R1-P1 C receives no stolen callback on start tick');
      for (let t = 0; t < 240; t++) p1.tick(8333);
      assert(got.C.length > 10, 'R1-P1 C receives its own animation frames');
      assert.deepEqual(got.C.at(-1), [5120, true], 'R1-P1 C settles to target 20.0');
      assert.equal(p1.cancel(hA1), true, 'R1-P1 cancel slow spring A');
      assert.equal(p1.activeCount(), 0, 'R1-P1 engine idle after C settles and A canceled');
      assert.equal(p1._cbs.size, 0, 'R1-P1 callback map clean after settle');
    }
    // R1-P2: B (slot 0) and B2 (slot 1) both settle in one tick; B's callback starts C1 and C2 (slots 0 & 1).
    {
      const p2 = new AlienWebPhysics(instance.exports, { raf: () => 0 });
      const got = { B: [], B2: [], C1: [], C2: [] };
      p2.startSpring(2, 23, 1, 5.0, 0.0, 5.0, 300.0, 26.0, (v, d) => {
        got.B.push([v, d]);
        if (d) {
          p2.startSpring(4, 23, 1, 0.0, 0.0, 30.0, 300.0, 26.0, (x, e) => got.C1.push([x, e]));
          p2.startSpring(5, 23, 1, 0.0, 0.0, 40.0, 300.0, 26.0, (x, e) => got.C2.push([x, e]));
        }
      });
      p2.startSpring(6, 23, 1, 9.0, 0.0, 9.0, 300.0, 26.0, (v, d) => got.B2.push([v, d]));
      p2.tick(8333);
      assert.deepEqual(got.B2, [[2304, true]], 'R1-P2 B2 receives its settled callback');
      assert.deepEqual(got.C1, [], 'R1-P2 C1 not called on start tick');
      assert.deepEqual(got.C2, [], 'R1-P2 C2 not called on start tick');
      for (let t = 0; t < 240 && p2.activeCount() > 0; t++) p2.tick(8333);
      assert.deepEqual(got.C1.at(-1), [7680, true], 'R1-P2 C1 settles cleanly');
      assert.deepEqual(got.C2.at(-1), [10240, true], 'R1-P2 C2 settles cleanly');
      assert.equal(p2._cbs.size, 0, 'R1-P2 callback map clean');
    }
    // R1-P4: A cancels B and starts D in B's slot during the same tick; D must not get B's stale value.
    {
      const p4 = new AlienWebPhysics(instance.exports, { raf: () => 0 });
      const got = { B: [], D: [] };
      let hB4 = 0, done = false;
      p4.startSpring(1, 23, 1, 0.0, 0.0, 50.0, 300.0, 26.0, () => {
        if (!done) {
          done = true;
          p4.cancel(hB4);
          p4.startSpring(4, 23, 1, 1000.0, 0.0, 1000.0, 300.0, 26.0, (v, d) => got.D.push([v, d]));
        }
      });
      hB4 = p4.startSpring(2, 23, 1, 0.0, 0.0, 30.0, 300.0, 26.0, (v, d) => got.B.push([v, d]));
      p4.tick(8333);
      assert.deepEqual(got.D, [], 'R1-P4 D receives no stale callback from canceled B');
      for (let t = 0; t < 240 && p4.activeCount() > 0; t++) p4.tick(8333);
      assert.equal(p4._cbs.size, 0, 'R1-P4 callback map clean');
    }
    // R2: chained springs and nested value-callback starts must keep strictly 1 rAF loop (zero k-x speedup).
    {
      const q = [];
      const chain = new AlienWebPhysics(instance.exports, { raf: (f) => { q.push(f); return q.length + 1000; } });
      let frame = 0, startFrame = 0, maxPer = 0;
      const links = [];
      const startLink = (k) => {
        startFrame = frame;
        chain.startSpring(100 + k, 23, 1, 0.0, 0.0, 100.0, 300.0, 26.0, (_v, d) => {
          if (d) { links.push(frame - startFrame); if (k < 4) startLink(k + 1); }
        });
      };
      startLink(0);
      for (frame = 1; frame <= 2000 && q.length; frame++) {
        const fs = q.splice(0);
        maxPer = Math.max(maxPer, fs.length);
        for (const f of fs) f(1000 + frame * 8.333);
      }
      assert.equal(maxPer, 1, 'R2 chained springs never schedule duplicate rAF loops');
      assert.equal(links.length, 5, 'R2 all 5 chained links completed');
      assert(links.every((n) => n === links[0]), `R2 equal frames per chained link (got ${JSON.stringify(links)})`);
      assert.equal(chain._scheduled, false, 'R2 _scheduled cleared after chain finishes');
      // Also verify nested starts inside a value callback keep maxPer === 1 and match un-nested settle frame.
      let calls = 0, nestedSettle = -1, maxNested = 0;
      chain.startSpring(200, 23, 1, 0.0, 0.0, 100.0, 300.0, 26.0, (_v, d) => {
        calls++;
        if (calls <= 5) chain.startSpring(210 + calls, 24, 1, 0.0, 0.0, 1.0, 300.0, 26.0, () => {});
        if (d && nestedSettle < 0) nestedSettle = frame;
      });
      for (frame = 1; frame <= 400 && q.length; frame++) {
        const fs = q.splice(0);
        maxNested = Math.max(maxNested, fs.length);
        for (const f of fs) f(5000 + frame * 8.333);
      }
      assert.equal(maxNested, 1, 'R2 nested value-callback starts keep single rAF loop');
      assert.equal(nestedSettle, links[0], `R2 nested start settles at same frame ${links[0]} (got ${nestedSettle})`);
      assert.equal(chain._scheduled, false, 'R2 _scheduled cleared after nested starts');
    }
    exerciseProfileEvents(instance.exports, LEGACY);
    if (dev) assert.deepEqual(first, firstRelease);
    else {
      firstRelease = first;
      checkAuditRejections(tmp, bytes, mod);
      checkBundledToolchainPreference(tmp);
    }
    const fresh = async () => (await WebAssembly.instantiate(mod, {})).exports;
    const ui = await fresh();
    exerciseCounter(ui, counter, dev, UI);
    exerciseProfileEvents(ui, UI);
    ui.am_wasm_destroy();
    assert.equal(ui.am_wasm_init(WAVE3, 0, WIDGET), 0);
    assert.equal(ui.am_wasm_load_bytecode(stage(ui, BC, counter)), 0);
    const vpIn = Buffer.alloc(20 + 44 * 2);
    batch(ui, 1).copy(vpIn, 0, 0, 64);
    vpIn.writeUInt32LE(2, 16); // event_count = 2 ([VIEWPORT, INSETS] pair per Wave 3 §A.5.3)
    vpIn[64] = 13; // AM_EV_INSETS
    vpIn.writeUInt32LE(1, 64 + 40); // matching aux_seq = 1
    untilPatch(ui, ui.am_wasm_step(stage(ui, AMEV, vpIn)));
    commit(ui);
    exerciseProfileEvents(ui, WAVE3);
    await memoryLifecycle(bytes, mod, dev);
    exerciseEffects(await fresh(), effects, dev);
    exerciseDepth(await fresh(), edge, 2);
    exerciseDepth(await fresh(), treeOverflow, INVALID);
    exerciseDepth(await fresh(), vmOverflow, STACK);
    exercisePoison(await fresh());
    if (dev) exerciseTape(await fresh(), counter, double, divTrap);
    // Wave 13B: Universal monotonic AMBS v2 chunk + gated direct AMBP transport verification!
    {
      const ambsInst = await WebAssembly.instantiate(mod, {});
      const aw = ambsInst.exports;
      assert.equal(aw.am_wasm_init(UI, 0, WIDGET), 0);
      const applied = [];
      let failNext = false;
      const xport = new AlienWebAmbsTransport(ambsInst, (bp) => {
        if (failNext) { failNext = false; return false; }
        applied.push(Buffer.from(bp));
        return true;
      });
      const mkBp = (flags, epoch, seq) => {
        const b = Buffer.alloc(20);
        b.write('AMBP', 0, 4, 'ascii');
        b.writeUInt16LE(1, 4);
        b.writeUInt16LE(flags, 6);
        b.writeUInt32LE(epoch, 8);
        b.writeUInt32LE(seq, 12);
        b.writeUInt32LE(0, 16);
        return new Uint8Array(b);
      };
      const mkChunk = (flags, epoch, seq, idx, total, payload) => {
        const b = Buffer.alloc(28 + payload.length);
        b.write('AMBS', 0, 4, 'ascii');
        b.writeUInt16LE(2, 4);
        b.writeUInt16LE(flags, 6);
        b.writeUInt32LE(epoch, 8);
        b.writeUInt32LE(seq, 12);
        b.writeUInt16LE(idx, 16);
        b.writeUInt16LE(total, 18);
        b.writeUInt32LE(0, 20);
        b.writeUInt32LE(payload.length, 24);
        Buffer.from(payload).copy(b, 28);
        return new Uint8Array(b);
      };
      // 1. Apply direct (7, 10)
      assert.equal(xport.applyDirectGated(mkBp(1, 7, 10)), 0);
      assert.equal(applied.length, 1);
      // 2. Same-epoch lower-seq FULL_RESET (7, 5) MUST fail closed (-29 = AM_ERR_RELOAD_SEQ)
      assert.equal(xport.applyDirectGated(mkBp(1, 7, 5)), -29);
      assert.equal(applied.length, 1);
      // 3. Start AMBS (7, 12) chunk 0 of 2 (CONTINUES=2)
      const bp12 = mkBp(0, 7, 12);
      assert.equal(xport.applyChunk(mkChunk(2, 7, 12, 0, 2, bp12.subarray(0, 10))), 2);
      // 4. Direct (7, 11) while (7, 12) in flight MUST fail closed without disturbing (7, 12)!
      assert.equal(xport.applyDirectGated(mkBp(0, 7, 11)), -29);
      assert.equal(applied.length, 1);
      // 5. Complete (7, 12) chunk 1 of 2 -> succeeds!
      assert.equal(xport.applyChunk(mkChunk(0, 7, 12, 1, 2, bp12.subarray(10))), 0);
      assert.equal(applied.length, 2);
      // 6. Start AMBS (7, 14) chunk 0, then apply direct (7, 15) -> invalidates (7, 14)!
      const bp14 = mkBp(0, 7, 14);
      assert.equal(xport.applyChunk(mkChunk(2, 7, 14, 0, 2, bp14.subarray(0, 10))), 2);
      assert.equal(xport.applyDirectGated(mkBp(0, 7, 15)), 0);
      assert.equal(applied.length, 3);
      assert.equal(xport.applyChunk(mkChunk(0, 7, 14, 1, 2, bp14.subarray(10))), -29);
      assert.equal(applied.length, 3);
      // 7. Envelope-vs-AMBP header mismatch MUST fail closed (-1 = AM_ERR_INVALID)
      const badBp = mkBp(0, 7, 16);
      assert.equal(xport.applyChunk(mkChunk(0, 7, 17, 0, 1, badBp)), -1);
      assert.equal(applied.length, 3);
      // 8. Reconciler failure aborts without advancing applied watermark
      failNext = true;
      assert.equal(xport.applyChunk(mkChunk(0, 7, 18, 0, 1, mkBp(0, 7, 18))), -1);
      assert.equal(applied.length, 3);
      // 9. New epoch FULL_RESET (8, 0) succeeds and blocks delayed (7, 18)
      assert.equal(xport.applyChunk(mkChunk(1, 8, 0, 0, 1, mkBp(1, 8, 0))), 0);
      assert.equal(applied.length, 4);
      assert.equal(xport.applyDirectGated(mkBp(0, 7, 18)), -29);
      // 10. Direct commit rollback & uncompleted/mismatched AMBS commit MUST fail closed (-29)
      assert.equal(aw.am_wasm_ambs_commit_direct(1, 0), -29);
      assert.equal(aw.am_wasm_ambs_commit(1, 0), -29);
      assert.equal(aw.am_wasm_ambs_commit(9, 0), -29);
      // 11. Stale continuation chunk from superseded (7, 18) must NOT abort active in-flight (8, 2)
      const bp82 = mkBp(0, 8, 2);
      assert.equal(xport.applyChunk(mkChunk(2, 8, 2, 0, 2, bp82.subarray(0, 10))), 2);
      assert.equal(xport.applyChunk(mkChunk(0, 7, 18, 1, 2, bp82.subarray(10))), -29);
      assert.equal(xport.applyChunk(mkChunk(0, 8, 2, 1, 2, bp82.subarray(10))), 0);
      assert.equal(applied.length, 5);
      // 12. Re-entrancy into AlienWebAmbsTransport during apply callback returns AM_ERR_BUSY (-21)
      let reenterRc = 0;
      const rxport = new AlienWebAmbsTransport(ambsInst, () => {
        reenterRc = rxport.applyDirectGated(mkBp(0, 8, 4));
        return true;
      });
      assert.equal(rxport.applyDirectGated(mkBp(0, 8, 3)), 0);
      assert.equal(reenterRc, -21);
      // 13. Re-entrancy across two AlienWebAmbsTransport objects sharing one Wasm instance also returns -21
      let crossReenterRc = 0;
      const xportB = new AlienWebAmbsTransport(ambsInst, () => true);
      const xportA = new AlienWebAmbsTransport(ambsInst, () => {
        crossReenterRc = xportB.applyDirectGated(mkBp(0, 8, 6));
        return true;
      });
      assert.equal(xportA.applyChunk(mkChunk(0, 8, 5, 0, 1, mkBp(0, 8, 5))), 0);
      assert.equal(crossReenterRc, -21);

      // Wave 14C: Variable-Height LazyList (AmVarList) + Sticky Headers + Gesture Reducers!
      const vl = new AlienWebVarList(ambsInst);
      // 1. Sticky header works BEFORE varlist_init (uses always-valid .bss wasm_varlist_out)!
      const sh0 = vl.stickyHeader([
        { id: 10, top: 1000, height: 400 },
        { id: 20, top: 2000, height: 400 },
        { id: 21, top: 2000, height: 400 },
      ], 2100);
      assert.equal(sh0.ok, true);
      assert.equal(sh0.pinned, true);
      assert.equal(sh0.id, 21n);
      assert.equal(sh0.yOffsetQ4, 0n);
      // Push-up offset & unsorted rejection
      const shPush = vl.stickyHeader([
        { id: 10, top: 1000, height: 400 },
        { id: 20, top: 2000, height: 400 },
      ], 1800);
      assert.equal(shPush.id, 10n);
      assert.equal(shPush.yOffsetQ4, -200n);
      assert.equal(vl.stickyHeader([{ id: 1, top: 500, height: 100 }, { id: 2, top: 400, height: 100 }], 450).ok, false);
      // 2. VarList init, anchored height update, window query & AM_ERR_VIEWPORT_ROWS clearing all 6 out fields!
      assert.equal(vl.init(0, 1600), -1);
      assert.equal(vl.init(4097, 1600), -1);
      assert.equal(vl.init(1000, 1600), 0);
      const pagesAfterInit1 = aw.memory.buffer.byteLength / 65536;
      const upd = vl.setHeightAnchored(2, 2400, 5, 8000, 4800);
      assert.equal(upd.ok, true);
      assert.equal(upd.delta, 800n);
      assert.equal(upd.newScrollQ4, 8800n);
      const win = vl.window(8800, 4800, 1);
      assert.equal(win.ok, true);
      assert.equal(win.firstIdx, 4);
      assert.equal(win.endIdx, 9);
      assert.equal(win.contentHQ4, 1600800n);
      // Over-budget visible rows (> 256 = AM_MAX_LAZY_ROWS) -> fails closed & zeroes all 6 wasm_varlist_out fields!
      assert.equal(vl.init(300, 16), 0);
      assert.equal(aw.memory.buffer.byteLength / 65536, pagesAfterInit1, 'same-tier re-init reuses dedicated 64 KiB page');
      const winBad = vl.window(0, 4800, 2);
      assert.equal(winBad.ok, false);
      const rawOut = new BigInt64Array(aw.memory.buffer, aw.am_wasm_varlist_out_ptr(), 6);
      assert.deepEqual(Array.from(rawOut), [0n, 0n, 0n, 0n, 0n, 0n], 'error zeroes all 6 out fields');
      // 3. Gesture reducers (AM_PRIM_DRAG=0, RELEASE=1, CANCEL=2, FINISH=3, SETTLED=4, OPEN=5, INSETS=6, RESET=7)
      const p1 = vl.pullStep(0n, 0, 2048);
      assert.equal(p1 & 7n, 2n);
      assert.equal(p1 / 8n, 1024n);
      assert.equal(vl.swipeStep(vl.swipeStep(0n, 0, 220, 400, 100), 7, 0, 400, 100), 0n);
      const shOpen = vl.sheetStep(0n, 5, 0, 0, 1000, 0, 200, 100, false);
      assert.equal(shOpen / 8n, 800n);
      // 4. Destroy -> re-init same tier reuses dedicated 64 KiB page with zero additional memory.grow!
      // 3b. JS wrapper rejects out-of-range integer arguments fail-closed (no silent u32/i32/i64 wraparound)
      assert.equal(vl.init(4294967297, 1600), -1);
      assert.equal(vl.init(-1, 1600), -1);
      assert.equal(vl.window(0, 4800, -1).ok, false);
      assert.equal(vl.window((1n << 64n) + 100n, 4800, 1).ok, false);
      assert.equal(vl.setHeightAnchored(4294967296, 2400, 0, 0, 4800).ok, false);
      assert.equal(vl.stickyHeader([{ id: 1, top: (1n << 64n) + 100n, height: 100 }], 200).ok, false);
      aw.am_wasm_destroy();
      assert.equal(aw.am_wasm_init(2, 0xffffffff, 0), 0);
      assert.equal(vl.init(50, 1600), 0);
      assert.equal(aw.memory.buffer.byteLength / 65536, pagesAfterInit1, 'init->destroy->init reuses 64 KiB page without growing');
      aw.am_wasm_destroy();
    }
    process.stdout.write(log);
  }
  nativeParity(tmp, firstRelease);
  console.log('PASS Slice W Wasm ABI, profiles, preflight, wire, depth, memory and poison checks');
} finally {
  rmSync(tmp, { recursive: true, force: true });
}
