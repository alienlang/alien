// tests/web/touch_wasm32_aot_test.mjs -- First-class Wasm32 Direct AOT parity,
// validation, budget & error-path test suite (Node.js & Bun).
import fs from "node:fs";
import os from "node:os";
import path from "node:path";
import zlib from "node:zlib";
import assert from "node:assert/strict";
import { spawnSync } from "node:child_process";
import { fileURLToPath } from "node:url";
import { encodeEvBatch, decodeAmbp, decodeAmmq, encodeAmmr } from "../../ext/touch/web/am_web_codec.mjs";
import {
  AM_EV_VIEWPORT, AM_EV_TAP, AM_BP_BIND_EVENT,
  AM_STATUS_MEASURE_PENDING, AM_STATUS_PATCH_PENDING,
  AM_PROFILE_LEGACY_V1, AM_PROFILE_UI_V1, AM_ERR_INVALID, AM_ERR_OVERFLOW,
  AM_ERR_DIV_ZERO, AM_ERR_FUEL, AM_ERR_STACK, AM_ERR_OOM,
} from "../../ext/touch/web/am_web_protocol.mjs";

const artDir = process.argv[2];
assert.ok(artDir, "usage: node tests/web/touch_wasm32_aot_test.mjs <artifacts_dir>");

const vmBytes = fs.readFileSync(path.join(artDir, "alien_touch_vm.wasm"));
const coreBytes = fs.readFileSync(path.join(artDir, "alien_touch_core.wasm"));
assert.ok(WebAssembly.validate(coreBytes), "alien_touch_core.wasm must validate");

// One step as an outcome: error steps stay {status, patch:null} (no commit /
// effects to drain), a patch-pending step is committed so the next step can run.
function stepRaw(ex, mem, evBytes) {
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
  if (st !== AM_STATUS_PATCH_PENDING) return { status: st, patch: null };
  const dv = new DataView(mem.buffer, outPtr, 32);
  const tok = dv.getBigUint64(8, true);
  const copy = new Uint8Array(mem.buffer, dv.getUint32(16, true), dv.getUint32(20, true)).slice();
  assert.equal(ex.am_wasm_commit(tok), 0, "commit failed");
  ex.am_wasm_read_effects();
  ex.am_wasm_ack_effects();
  return { status: st, patch: copy };
}

function viewportEvent(ex) {
  return encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [
    { kind: AM_EV_VIEWPORT, target: 0, handler: 0, ts: 0, arg0: 16n, arg1: 393 * 16, arg2: 852 * 16, arg3: 0, arg4: 0, aux: 1 },
  ]);
}

function tapEvent(ex, tid) {
  return encodeEvBatch(0, ex.am_wasm_committed_view_epoch(), ex.am_wasm_committed_frame_seq(), [
    { kind: AM_EV_TAP, target: tid, handler: 1, ts: 100, arg0: 0n, arg1: 0, arg2: 0, arg3: ex.am_wasm_committed_view_epoch(), arg4: 0, aux: 0 },
  ]);
}

function findTapTarget(patchBytes, prof) {
  const dec = decodeAmbp(patchBytes, prof);
  for (const op of dec.ops) {
    if (op.op === AM_BP_BIND_EVENT && op.ev === AM_EV_TAP && op.handler === 1) return op.id;
  }
  return 0;
}

async function runVm(prefix, prof, { tier = 2, beforeTap = null } = {}) {
  const { instance } = await WebAssembly.instantiate(vmBytes, {});
  const ex = instance.exports;
  const mem = ex.memory;
  assert.equal(ex.am_wasm_init(prof, 0xFFFFFFFF, tier), 0);
  const bc = fs.readFileSync(`${prefix}.ambc`);
  new Uint8Array(mem.buffer, ex.am_wasm_buf_ptr(0), bc.length).set(bc);
  assert.equal(ex.am_wasm_load_bytecode(bc.length), 0);
  const p1 = stepRaw(ex, mem, viewportEvent(ex));
  if (!p1.patch) { ex.am_wasm_destroy(); return { p1, p2: null }; }
  if (beforeTap) beforeTap();
  const p2 = stepRaw(ex, mem, tapEvent(ex, findTapTarget(p1.patch, prof)));
  ex.am_wasm_destroy();
  return { p1, p2 };
}

// hook (fuel=0 case only) wraps the core imports given to the app module.
async function runAot(prefix, prof, { tier = 2, beforeTap = null, hook = null, restart = false } = {}) {
  const appBytes = fs.readFileSync(`${prefix}.aot.wasm`);
  assert.ok(WebAssembly.validate(appBytes), `${prefix}.aot.wasm must validate`);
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
  if (hook) for (const [name, fn] of Object.entries(ex)) if (typeof fn === "function")
    envImports[name] = (...args) => { hook(name, args, mem); return fn(...args); };
  const { instance: appInst } = await WebAssembly.instantiate(appBytes, { env: envImports });
  appExp = appInst.exports;
  const turn = () => {
    assert.equal(ex.am_wasm_init(prof, 0xFFFFFFFF, tier), 0);
    assert.equal(ex.am_wasm_register_aot(), 0);
    const p1 = stepRaw(ex, mem, viewportEvent(ex));
    if (p1.patch && beforeTap) beforeTap();
    const p2 = p1.patch ? stepRaw(ex, mem, tapEvent(ex, findTapTarget(p1.patch, prof))) : null;
    ex.am_wasm_destroy();
    assert.equal(spGlobal.value, ex.am_wasm_argstack_base(), "wrapper leaked scratch storage");
    return { p1, p2 };
  };
  const first = turn();
  // Reuse both Wasm instances. Old interned AmVals must not survive code-slot reuse.
  if (restart) assert.deepEqual(turn(), first, `${prefix}: AMBP drift after re-registering`);
  return first;
}

for (const [name, prof] of [
  ["counter", AM_PROFILE_LEGACY_V1],
  ["w1_flex500", AM_PROFILE_LEGACY_V1],
  ["w4_bump10k", AM_PROFILE_LEGACY_V1],
  ["w5_chat60", AM_PROFILE_LEGACY_V1],
  ["alienpic", AM_PROFILE_UI_V1],
]) {
  const vm = await runVm(path.join(artDir, name), prof);
  const aot = await runAot(path.join(artDir, name), prof, { restart: name === "alienpic" });
  assert.equal(vm.p1.status, AM_STATUS_PATCH_PENDING, `${name} VM frame 1`);
  assert.equal(vm.p2.status, AM_STATUS_PATCH_PENDING, `${name} VM frame 2`);
  assert.deepEqual(aot, vm, `${name} status/AMBP mismatch`);
}

// Adversarial parity: fixtures are generated at test runtime (never tracked)
// with the checked touch emitters, then each is run through BOTH the VM
// (.ambc) and the direct AOT module (.aot.wasm) in a fresh instance. Every
// fixture has a benign init/view and computes only on the handler-1 tap, from
// operands held in committed State fields, so compile-time constant folding
// cannot pre-empt the runtime path under test (literal divisors, bounds and
// indices deliberately remain literal, where specialisations live). Outcomes
// must match byte-for-byte, including the initial patch and a null patch on
// error, AND match the independently stated status / rendered text, so a bug
// shared by both engines still fails.
const I59_MIN = "-288230376151711744"; // -2^58
const I59_MAX = "288230376151711743"; // 2^58 - 1
// "r=<e0>/<e1>/..." label for one or more i59 source expressions.
const intLabel = (...es) => {
  let s = `(int->str ${es[es.length - 1]})`;
  for (let i = es.length - 2; i >= 0; i--) s = `(str-cat (int->str ${es[i]}) (str-cat "/" ${s}))`;
  return `(str-cat "r=" ${s})`;
};
// Bitmask label: bit i is set iff condition i has its expected truth value,
// so one exact rendered integer pins every sub-check.
const bitLabel = (pairs) => {
  let s = `(bit ${pairs[pairs.length - 1][0]} ${pairs[pairs.length - 1][1]})`;
  for (let i = pairs.length - 2; i >= 0; i--) s = `(+ (bit ${pairs[i][0]} ${pairs[i][1]}) ${s})`;
  return `(str-cat "r=" (int->str ${s}))`;
};
const BIT = "(def- bit ((c bool) (v i64)) -> i64 (if c v 0))\n";
const LIST_DEFS = BIT + `
(def- mk-list-loop ((n i64) (acc (list i64))) -> (list i64)
  (if (<= n 0) acc (mk-list-loop (- n 1) (cons 7 acc))))
(def- mk-list ((n i64) (tail i64)) -> (list i64) (mk-list-loop n (cons tail nil)))
(def- grow-vec ((n i64) (v (vec i64)) (x i64)) -> (vec i64)
  (if (<= n 0) v (grow-vec (- n 1) (vec-push v x) x)))
`;
const REC = "(def- rec ((n i64)) -> i64 (if (<= n 0) 0 (+ 1 (rec (- n 1)))))";
// Equality work cases: the 1,000,000-unit per-turn work budget is the only
// externally visible work meter. A 1001-pair list equality charges 1 per
// pair, per int car and for the closing nil (2003), so 550 repeats need
// ~1.10M; an 8192-byte string equality charges 1 + 8192/16 = 513, so 2100
// repeats need ~1.08M (construction is only a few thousand either way). An
// equality that compares for free, or only compares identity, therefore
// returns a label instead of AM_ERR_FUEL. The loop runs its full count
// whatever the comparison answers, so a wrong `false` cannot skip the charge
// a correct engine makes.
const eqWorkStr = (op) => ({
  a: 2100, b: 0, err: AM_ERR_FUEL,
  defs: `
(def- dbl ((n i64) (s str)) -> str (if (<= n 0) s (dbl (- n 1) (str-cat s s))))
(def- eqs-loop ((n i64) (x str) (y str) (acc i64)) -> i64
  (if (<= n 0) acc (eqs-loop (- n 1) x y (+ acc (if (${op} x y) 1 0)))))`,
  expr: `(let* ((x (dbl 9 "0123456789abcdef")) (y (dbl 9 "0123456789abcdef")))
           (str-cat "r=" (int->str (eqs-loop a x y 0))))`,
});

// a/b seed State; `err` is the expected tap status, otherwise success with
// `text` in the tap patch. tier 0 is the 32 KiB-frame WIDGET slab: the OOM
// loops exhaust that arena orders of magnitude before fuel or work.
const ADVERSARIAL = [
  { name: "i59_bounds", a: I59_MIN, b: I59_MAX,
    expr: intLabel("(mob-min a b)", "(mob-max a b)", `(mob-min b ${I59_MAX})`,
      `(mob-max a ${I59_MIN})`, `(mob-clamp a ${I59_MIN} ${I59_MAX})`,
      `(mob-clamp b ${I59_MIN} ${I59_MAX})`, "(mob-abs (+ a 1))", "(+ a 0)", "(- b 0)"),
    text: `r=${I59_MIN}/${I59_MAX}/${I59_MAX}/${I59_MIN}/${I59_MIN}/${I59_MAX}/${I59_MAX}/${I59_MIN}/${I59_MAX}` },
  { name: "i59_max_plus1", a: 0, b: I59_MAX, expr: intLabel("(+ b 1)"), err: AM_ERR_OVERFLOW },
  { name: "i59_min_minus1", a: I59_MIN, b: 0, expr: intLabel("(- a 1)"), err: AM_ERR_OVERFLOW },
  { name: "i59_min_mul_neg1", a: I59_MIN, b: -1, expr: intLabel("(* a b)"), err: AM_ERR_OVERFLOW },
  { name: "div_zero", a: 1, b: 0, expr: intLabel("(/ a b)"), err: AM_ERR_DIV_ZERO },
  { name: "rem_zero", a: 1, b: 0, expr: intLabel("(% a b)"), err: AM_ERR_DIV_ZERO },
  { name: "min_div_neg1", a: I59_MIN, b: -1, expr: intLabel("(/ a b)"), err: AM_ERR_OVERFLOW },
  // MIN % -1 is 0, not the overflow its quotient is: no div_s may be issued.
  { name: "min_rem_neg1", a: I59_MIN, b: -1, expr: intLabel("(% a b)"), text: "r=0" },
  { name: "abs_min", a: I59_MIN, b: 0, expr: intLabel("(mob-abs a)"), err: AM_ERR_OVERFLOW },
  { name: "clamp_lo_gt_hi", a: 5, b: 10, expr: intLabel("(mob-clamp a b 2)"), err: AM_ERR_INVALID },
  // Truncating, not floor, signed division/remainder by a literal power of
  // two (and its negation): -29/8 = -3 r -5, an exact multiple stays exact,
  // and |a| < 1024 gives quotient 0 with the dividend as remainder. A shift
  // or mask lowering without sign correction fails the first two numbers.
  { name: "neg_pow2_div_rem", a: -29, b: 0,
    expr: intLabel("(/ a 8)", "(% a 8)", "(/ (- a 3) 8)", "(% (- a 3) 8)",
      "(/ a -8)", "(% a -8)", "(/ a 1024)", "(% a 1024)"),
    text: "r=-3/-5/-4/0/3/-5/0/-29" },
  // An empty `or` is nil, as bytecode's LOAD_NIL and aot_c11 have it (an empty
  // `and` is t), never the false a truthiness-only check cannot tell apart.
  { name: "or_and_empty", a: 0, b: 0,
    expr: intLabel("(if (nilp (or)) 1 0)", "(if (= (or) false) 1 0)", "(if (= (and) t) 1 0)"),
    text: "r=1/0/1" },
  // The VM range-checks an effect kind over all of I_MOB; the core import takes
  // a u32, so 2^32 + 2 or -2^32 + 2 must not be truncated to LOG (2), which the
  // declared log capability would then admit. Kind 2 itself is the benign control.
  { name: "effect_kind_wide", a: "4294967298", b: 0, defs: "(caps log)",
    expr: '(progn (make-effect a "x") "r=ok")', err: AM_ERR_INVALID },
  { name: "effect_kind_wide_neg", a: "-4294967294", b: 0, defs: "(caps log)",
    expr: '(progn (make-effect a "x") "r=ok")', err: AM_ERR_INVALID },
  { name: "effect_kind_log", a: 2, b: 0, defs: "(caps log)",
    expr: '(progn (make-effect a "x") "r=ok")', text: "r=ok" },
  { name: "vec_get_negative", a: -1, b: 0,
    expr: intLabel("(vec-get (vec-push (vec 10 20) 30) a)"), err: AM_ERR_INVALID },
  { name: "vec_get_at_len", a: 3, b: 0,
    expr: intLabel("(vec-get (vec-push (vec 10 20) 30) a)"), err: AM_ERR_INVALID },
  { name: "case_and_adt", a: 7, b: 0, text: "r=31",
    defs: BIT + "(data Choice (Absent) (Present (v i64)))",
    expr: `(let ((v (Present a))) ${bitLabel([
      ["(Choice-p v)", 1], ["(Present-p v)", 2], ["(not (Absent-p v))", 4],
      ["(= (match v ((Absent) 0) (other (match other ((Present x) x) (_ 0)))) a)", 8],
      ["(= (case a ((1 7 8) 9) (else 0)) 9)", 16],
    ])})` },
  { name: "depth_200_ok", a: 200, b: 0, defs: REC, expr: intLabel("(rec a)"), text: "r=200" },
  // 400 non-tail calls pass the 256 call-depth cap well before fuel.
  { name: "depth_over_256", a: 400, b: 0, defs: REC, expr: intLabel("(rec a)"), err: AM_ERR_STACK },
  // Infinite self-tail loop: only backedge fuel metering can stop it, and
  // 500k iterations cannot overflow i59 first.
  { name: "self_tco_fuel", a: 0, b: 0,
    defs: "(def- spin ((n i64)) -> i64 (spin (+ n 1)))",
    expr: intLabel("(spin a)"), err: AM_ERR_FUEL },
  { name: "oom_pair", a: 100000, b: 0, tier: 0, err: AM_ERR_OOM,
    defs: "(def- loop-pairs ((n i64) (acc (list i64))) -> i64 (if (<= n 0) 0 (loop-pairs (- n 1) (cons n acc))))",
    expr: intLabel("(loop-pairs a nil)") },
  // Runtime elements (no constant vec to share); the vec is used (its length
  // accumulated) but not retained: arena bump allocation must still run out,
  // with no per-turn reclamation to save it.
  { name: "oom_vec", a: 100000, b: 0, tier: 0, err: AM_ERR_OOM,
    defs: "(def- loop-vecs ((n i64) (acc i64)) -> i64 (if (<= n 0) acc (let ((v (vec n n n n n n n n n n n n n n n n))) (loop-vecs (- n 1) (+ acc (vec-len v))))))",
    expr: intLabel("(loop-vecs a 0)") },
  // Growing push re-copies the whole vec each step; the copy that no longer
  // fits must be AM_ERR_OOM, not a truncated or aliased vec.
  { name: "oom_vec_push", a: 100000, b: 0, tier: 0, err: AM_ERR_OOM,
    defs: "(def- loop-push ((n i64) (v (vec i64))) -> i64 (if (<= n 0) (vec-len v) (loop-push (- n 1) (vec-push v n))))",
    expr: intLabel("(loop-push a (vec 1))") },
  // Distinct heap objects throughout: identity equality fails bits 1/4/16/
  // 64/256, always-true fails the mismatch bits, and a shallow compare
  // misses the list tail (2), the struct string field (32) and the ADT ctor.
  { name: "eq_structural", a: 7, b: 0, text: "r=1023",
    defs: LIST_DEFS + "(struct Pt (x i64) (s str))\n(data Opt (None) (Some (v i64)))",
    expr: `(let* ((x (mk-list 40 7)) (y (mk-list 40 7)) (z (mk-list 40 8))
              (v (grow-vec 30 (vec a) a)) (w (grow-vec 30 (vec a) a)) (u (grow-vec 29 (vec a) a))
              (p (make-Pt a (str-cat "s" "x"))) (q (make-Pt a (str-cat "sx" ""))) (r (make-Pt a "sy"))
              (s1 (str-cat "alp" "ha")) (s2 (str-cat "alph" "a")))
            ${bitLabel([["(= x y)", 1], ["(not (= x z))", 2], ["(= v w)", 4],
              ["(not (= v u))", 8], ["(= p q)", 16], ["(not (= p r))", 32],
              ["(= (Some a) (Some a))", 64], ["(not (= (Some a) (None)))", 128],
              ["(= s1 s2)", 256], ["(= x x)", 512]])})` },
  { name: "eq_string", a: 0, b: 0, text: "r=255", defs: BIT,
    expr: `(let* ((s (str-cat "alp" "ha")) (y (str-cat "alph" "a")) (u (str-cat "alph" "b"))
              (e (str-cat "" "")) (h (str-cat "hé" "llo")) (h2 (str-cat "hél" "lo")))
            ${bitLabel([["(str-eq s y)", 1], ["(not (str-eq s u))", 2],
              ['(not (str-eq s "alphaX"))', 4], ['(str-eq e "")', 8], ["(= s y)", 16],
              ["(str-eq h h2)", 32], ['(not (str-eq s "Alpha"))', 64], ["(not (= s u))", 128]])})` },
  { name: "eq_work_list", a: 1000, b: 550, err: AM_ERR_FUEL,
    defs: LIST_DEFS + `
(def- eq-loop ((n i64) (x (list i64)) (y (list i64)) (acc i64)) -> i64
  (if (<= n 0) acc (eq-loop (- n 1) x y (+ acc (if (= x y) 1 0)))))`,
    expr: `(let* ((x (mk-list a 7)) (y (mk-list a 7)))
             (str-cat "r=" (int->str (eq-loop b x y 0))))` },
  { name: "eq_work_str_eq", ...eqWorkStr("str-eq") },
  { name: "eq_work_equal_str", ...eqWorkStr("=") },
  // Wave 18A: immediate-let propagation, shadowing, progn dead-imm drop, and let->case cascade.
  { name: "w18a_let_prop", a: 5, b: 2, text: "r=55",
    expr: `(let* ((w 1) (ac 3) (rtl 1) (fl (pack-layout-flags w ac rtl))
                  (cl (mob-clamp (+ fl 10) 0 50)) (k (if (and t (> cl 10)) (+ cl a) 0)))
             (str-cat "r=" (int->str k)))` },
  { name: "w18a_let_shadow", a: 11, b: 3, text: "r=14",
    expr: `(let* ((x 100) (y (+ x 1)) (x (+ a b)) (z (+ x (- y 101))))
             (str-cat "r=" (int->str z)))` },
  { name: "w18a_progn_drop", a: 9, b: 4, text: "r=13",
    expr: `(let ((r (progn 1 t nil (+ a b)))) (str-cat "r=" (int->str r)))` },
  { name: "w18a_case_let", a: 7, b: 0, text: "r=70",
    expr: `(let* ((sel 2) (m (case sel ((1) 5) ((2 3) 10) (else 1))))
             (str-cat "r=" (int->str (* a m))))` },
  // Shared Wasm32 AOT helpers check operand tags themselves: a non-I_MOB operand must trap
  // AM_ERR_INVALID (comparison, vec-set index, int->str), and bit-xor must stay XOR.
  { name: "cmp_non_int", a: 3, b: 0, expr: '(if (< a (State-label s)) "r=Y" "r=N")', err: AM_ERR_INVALID },
  { name: "vec_set_nil_index", a: 0, b: 0,
    expr: intLabel("(vec-len (vec-set (vec-push (vec 1 2) 3) nil 9))"), err: AM_ERR_INVALID },
  { name: "int_to_str_non_int", a: 0, b: 0, expr: '(str-cat "r=" (int->str (State-label s)))', err: AM_ERR_INVALID },
  { name: "bitwise_values", a: 12345, b: -98765,
    expr: intLabel("(bit-xor a b)", "(bit-and a b)", "(bit-or a b)"), text: "r=-111094/12337/-98757" },
  // Only canonical-boolean conditions may use the `== AM_TRUE` test: `and` yields its last operand (2 is truthy).
  { name: "if_and_truthy_int", a: 1, b: 2, expr: '(if (and a b) "r=Y" "r=N")', text: "r=Y" },
];

function adversarialSrc(c) {
  return `(struct State (a i64) (b i64) (label str))
${c.defs || ""}
(def init () -> State (make-State ${c.a} ${c.b} "ready"))
(def update ((s State) (ev Event))
  (cons (if (= (ev-handler-id ev) 1)
          (make-State (State-a s) (State-b s)
            (let ((a (State-a s)) (b (State-b s))) ${c.expr}))
          s)
        nil))
(def view ((s State))
  (v-vstack 1 (default-style)
    (vec (v-text 2 (default-style) (State-label s))
         (v-button 3 (default-style) "Inc" 1))))
`;
}

async function runAdversarial() {
  const repo = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "../..");
  const alienRun = path.join(repo, "build/alien-run");
  if (!fs.existsSync(alienRun)) {
    console.log("[SKIP] touch_wasm32_aot adversarial: build/alien-run not found");
    return 0;
  }
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), "touch-wasm32-aot-adv-"));
  // Compile one fixture to both .ambc and .aot.wasm; returns its prefix.
  const compileFixture = (c) => {
    const prefix = path.join(dir, c.name);
    fs.writeFileSync(`${prefix}.aln`, adversarialSrc(c));
    for (const [script, out] of [["examples/touch/emit_bytecode.aln", `${prefix}.ambc`],
                                 ["examples/touch/emit_wasm.aln", `${prefix}.aot.wasm`]]) {
      const r = spawnSync(alienRun, ["--no-cache", "--lib-dir", "lib", script, `${prefix}.aln`, out],
        { cwd: repo, encoding: "utf8", timeout: 30000 });
      assert.equal(r.status, 0,
        `${c.name}: ${script} failed (${r.status}): ${r.stdout || ""}${r.stderr || ""}${r.error || ""}`);
    }
    return prefix;
  };
  try {
    let count = 0;
    for (const c of ADVERSARIAL) {
      const prefix = compileFixture(c);
      const vm = await runVm(prefix, AM_PROFILE_LEGACY_V1, { tier: c.tier ?? 2 });
      const aot = await runAot(prefix, AM_PROFILE_LEGACY_V1, { tier: c.tier ?? 2 });
      assert.equal(vm.p1.status, AM_STATUS_PATCH_PENDING, `${c.name}: benign init/view must succeed`);
      assert.equal(vm.p2.status, c.err ?? AM_STATUS_PATCH_PENDING, `${c.name}: VM tap status`);
      assert.deepEqual(aot, vm, `${c.name}: AOT != VM status/AMBP`);
      if (c.text !== undefined) {
        const strs = decodeAmbp(vm.p2.patch, AM_PROFILE_LEGACY_V1).ops
          .filter((o) => o.str !== undefined).map((o) => o.str);
        assert.ok(strs.includes(c.text), `${c.name}: rendered ${JSON.stringify(strs)}, want ${c.text}`);
      }
      count++;
    }
    // This array cannot fit the core's 4095-element argument window. Reject
    // it before emitting stores or producing a partial artifact.
    const huge = path.join(dir, "oversize");
    fs.writeFileSync(`${huge}.aln`, adversarialSrc({ a: 7, b: 0,
      expr: intLabel(`(vec-len (vec${" a".repeat(4096)}))`) }));
    const rejected = spawnSync(alienRun, ["--no-cache", "--lib-dir", "lib", "examples/touch/emit_wasm.aln", `${huge}.aln`, `${huge}.aot.wasm`],
      { cwd: repo, encoding: "utf8", timeout: 30000 });
    assert.equal(rejected.status, 1, "oversized scratch array must fail closed");
    assert.match(rejected.stdout, /scratch capacity/);
    assert.ok(!fs.existsSync(`${huge}.aot.wasm`));

    // A unique import disappears only when its caller is unreachable.
    const defs = '(def- count-chars ((s str)) -> i64 (str-codepoints s))';
    for (const [reachable, expr] of [[false, "a"], [true, "(count-chars (State-label s))"]]) {
      const prefix = compileFixture({ name: reachable ? "live" : "dead", a: 7, b: 0,
        expr: intLabel(expr), defs });
      const mod = new WebAssembly.Module(fs.readFileSync(`${prefix}.aot.wasm`));
      assert.equal(WebAssembly.Module.imports(mod).some(({ name }) => name === "am_rt_str_codepoints"),
        reachable, "reachable imports must be preserved and unused imports removed");
    }

    // fuel=0 exactly. No public step lets a host set either engine's fuel,
    // and the engines meter differently (VM per instruction, AOT per entry),
    // so no source program reaches 0 at the same call in both. Inject it on
    // the AOT side only, through the core imports the app is given: armed
    // just before the tap, the first am_rt_* call (materializing the new
    // string literal in this fixture) zeroes ctx->fuel at its pinned
    // wasm32 offset 48 (lib/touch/aot_wasm32.aln,
    // _Static_assert in am_wasm_aot_exports.c).
    // Update itself never re-checks fuel, so the next function entry, view,
    // must trap AM_ERR_FUEL rather than render. The VM run of the same
    // fixture succeeds, proving the fixture is otherwise benign; its
    // fuel-exhaustion status is covered source-level by self_tco_fuel.
    const c = { name: "fuel_zero", a: 0, b: 0, expr: '(str-cat (State-label s) "!")' };
    const prefix = compileFixture(c);
    const vm = await runVm(prefix, AM_PROFILE_LEGACY_V1);
    assert.equal(vm.p2.status, AM_STATUS_PATCH_PENDING, "fuel_zero: VM fixture must be benign");
    let armed = false, fired = false;
    const aot = await runAot(prefix, AM_PROFILE_LEGACY_V1, {
      beforeTap: () => { armed = true; },
      hook: (name, args, mem) => {
        if (armed && name.startsWith("am_rt_")) {
          new DataView(mem.buffer).setBigInt64(args[0] + 48, 0n, true);
          armed = false; fired = true;
        }
      },
    });
    assert.ok(fired, "fuel_zero: am_rt_* hook never fired, injection did not happen");
    assert.deepEqual(aot.p1, vm.p1, "fuel_zero: initial frame must match the VM");
    assert.deepEqual(aot.p2, { status: AM_ERR_FUEL, patch: null }, "fuel_zero: next entry must trap");

    // Wave 14E: Layout v2 dynamic pack-layout-flags + 18-arg make-style parity
    // across Direct Wasm32 AOT and AMBC VM (LTR wrap -> RTL wrap + out-of-range fail-closed).
    const mkLv2Src = (nextBad) => [
      "(struct State (rtl i64) (bad i64))",
      "(def init () -> State (make-State 0 0))",
      "(def update ((s State) (ev Event)) -> (pair State (list Effect))",
      "  (case (ev-kind ev)",
      `    (2 (cons (make-State (if (= (State-rtl s) 0) 1 0) ${nextBad}) nil))`,
      "    (t (cons s nil))))",
      "(def box-item ((k i64) (w i64) (h i64)) -> VNode",
      "  (v-node 0 k nil nil nil",
      "    (make-style w h 0 536870911 0 536870911 0 0 0 0 0 0 1 -1 0 0 255) nil))",
      "(def view ((s State)) -> VNode",
      "  (let* ((wmode (if (= (State-bad s) 0) 1 (State-bad s)))",
      "         (fl (pack-layout-flags wmode 0 (State-rtl s))))",
      "    (v-node 2 1 nil (vec (make-bind 2 1))",
      "      (vec (box-item 10 1600 480) (box-item 11 1600 480) (box-item 12 1600 480))",
      "      (make-style 3200 1600 0 536870911 0 536870911 0 0 0 0 0 0 1 -1 0 0 255 fl)",
      "      nil)))",
    ].join("\n");
    const compileLv2 = (nm, bad) => {
      const pfx = path.join(dir, nm);
      fs.writeFileSync(`${pfx}.aln`, mkLv2Src(bad));
      for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
        const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${pfx}.aln`, `${pfx}.${ext}`], { encoding: "utf8" });
        assert.equal(r.status, 0, `${tool} ${nm} failed: ${r.stderr}`);
      }
      return pfx;
    };
    const lv2OkPfx = compileLv2("layout_v2_dyn", 0);
    const lv2Vm = await runVm(lv2OkPfx, AM_PROFILE_UI_V1);
    const lv2Aot = await runAot(lv2OkPfx, AM_PROFILE_UI_V1);
    assert.equal(lv2Vm.p1.status, AM_STATUS_PATCH_PENDING, "layout_v2_dyn: VM LTR must succeed");
    assert.equal(lv2Vm.p2.status, AM_STATUS_PATCH_PENDING, "layout_v2_dyn: VM RTL tap must succeed");
    assert.deepEqual(lv2Aot.p1, lv2Vm.p1, "layout_v2_dyn: Direct Wasm32 AOT LTR patch must match VM byte-for-byte");
    assert.deepEqual(lv2Aot.p2, lv2Vm.p2, "layout_v2_dyn: Direct Wasm32 AOT RTL patch must match VM byte-for-byte");
    // Out-of-range dynamic pack-layout-flags (wmode=3) must fail closed in both VM and Direct AOT!
    const lv2BadPfx = compileLv2("layout_v2_bad", 3);
    const lv2BadVm = await runVm(lv2BadPfx, AM_PROFILE_UI_V1);
    const lv2BadAot = await runAot(lv2BadPfx, AM_PROFILE_UI_V1);
    assert.deepEqual(lv2BadVm.p2, { status: AM_ERR_INVALID, patch: null }, "layout_v2_bad: VM must reject out-of-range dynamic pack-layout-flags");
    assert.deepEqual(lv2BadAot.p2, { status: AM_ERR_INVALID, patch: null }, "layout_v2_bad: Direct AOT must reject out-of-range dynamic pack-layout-flags");

    // Wave 16D: constant-folding parity for pack-layout-flags, mob-clamp, mob-abs, mob-min/max, div/mod, and/or, const case!
    const cfPfx = path.join(dir, "w16d_cfold");
    fs.writeFileSync(`${cfPfx}.aln`, [
      "(struct State (n i64))",
      "(def init () -> State (make-State (+ (mob-clamp 99 0 10) (+ (mob-abs -7) (+ (mob-min 5 9) (+ (mob-max 3 8) (+ (/ 29 5) (% 29 5))))))))",
      "(def update ((s State) (ev Event))",
      "  (let* ((a (if (and t (or nil t)) (case 2 (1 10) (2 20) (t 30)) 0))",
      "         (b (pack-layout-flags 1 2 1)))",
      "    (cons (make-State (+ (State-n s) (+ a b))) nil)))",
      "(def view ((s State))",
      "  (v-node 5 1 (vec (make-prop 100 (int->str (State-n s)))) (vec (make-bind 2 1)) nil (default-style) nil))",
    ].join("\n"));
    for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
      const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${cfPfx}.aln`, `${cfPfx}.${ext}`], { encoding: "utf8" });
      assert.equal(r.status, 0, `${tool} w16d_cfold failed: ${r.stderr}`);
    }
    const cfVm = await runVm(cfPfx, AM_PROFILE_UI_V1);
    const cfAot = await runAot(cfPfx, AM_PROFILE_UI_V1);
    assert.equal(cfVm.p1.status, AM_STATUS_PATCH_PENDING, "w16d_cfold: VM boot succeeds");
    assert.deepEqual(cfAot.p1, cfVm.p1, "w16d_cfold: Direct Wasm32 AOT boot matches VM byte-for-byte");
    assert.deepEqual(cfAot.p2, cfVm.p2, "w16d_cfold: Direct Wasm32 AOT tap matches VM byte-for-byte");

    // Wave 17A: constant str-byte-len folding & spaces[0]-peeled obj-ptr parity.
    const w17Pfx = path.join(dir, "w17a_cfold");
    fs.writeFileSync(`${w17Pfx}.aln`, [
      "(struct State (n i64) (tag str))",
      "(def init () -> State (make-State (+ (str-byte-len \"AlienTouch\") (- 0 -15)) \"ok\"))",
      "(def update ((s State) (ev Event))",
      "  (let* ((k (+ (str-byte-len \"\") (str-byte-len \"Kepler-442b\")))",
      "         (d (- 0 3)))",
      "    (cons (make-State (+ (State-n s) (+ k d)) (str-cat (State-tag s) \"!\")) nil)))",
      "(def view ((s State))",
      "  (v-node 5 1 (vec (make-prop 100 (str-cat (State-tag s) (int->str (State-n s))))) (vec (make-bind 2 1)) nil (default-style) nil))",
    ].join("\n"));
    for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
      const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${w17Pfx}.aln`, `${w17Pfx}.${ext}`], { encoding: "utf8" });
      assert.equal(r.status, 0, `${tool} w17a_cfold failed: ${r.stderr}`);
    }
    const w17Vm = await runVm(w17Pfx, AM_PROFILE_UI_V1);
    const w17Aot = await runAot(w17Pfx, AM_PROFILE_UI_V1);
    assert.equal(w17Vm.p1.status, AM_STATUS_PATCH_PENDING, "w17a_cfold: VM boot succeeds");
    assert.deepEqual(w17Aot.p1, w17Vm.p1, "w17a_cfold: Direct Wasm32 AOT boot matches VM byte-for-byte");
    assert.deepEqual(w17Aot.p2, w17Vm.p2, "w17a_cfold: Direct Wasm32 AOT tap matches VM byte-for-byte");

    // Wave 19A: inline __w_mk_effect (cap-granted & cap-denied), __w_freeze (scalar/vnode/str), and ADT type-wide pred parity.
    const w19Cases = [
      ["w19a_eff_ok", [
        "(caps log haptic)",
        "(struct State (n i64))",
        "(def init () -> State (make-State 1))",
        "(def update ((s State) (ev Event)) (cons (make-State (+ (State-n s) 1)) (vec (make-effect 2 \"hello\") (make-effect 3 \"light\"))))",
        "(def view ((s State)) (v-node 5 1 (vec (make-prop 100 (int->str (State-n s)))) (vec (make-bind 2 1)) nil (default-style) nil))",
      ]],
      ["w19a_eff_deny", [
        "(struct State (n i64))",
        "(def init () -> State (make-State 1))",
        "(def update ((s State) (ev Event)) (cons (make-State (+ (State-n s) 1)) (vec (make-effect 2 \"denied\"))))",
        "(def view ((s State)) (v-node 5 1 (vec (make-prop 100 (int->str (State-n s)))) (vec (make-bind 2 1)) nil (default-style) nil))",
      ]],
      ["w19a_eff_cross_deny", [
        "(caps haptic)",
        "(struct State (n i64))",
        "(def init () -> State (make-State 1))",
        "(def update ((s State) (ev Event)) (cons (make-State (+ (State-n s) 1)) (vec (make-effect 2 \"wrong-cap\"))))",
        "(def view ((s State)) (v-node 5 1 (vec (make-prop 100 (int->str (State-n s)))) (vec (make-bind 2 1)) nil (default-style) nil))",
      ]],
      ["w19a_freeze", [
        "(struct State (n i64) (s str))",
        "(def init () -> State (make-State (freeze 42) (freeze \"abc\")))",
        "(def update ((s State) (ev Event)) (let ((b (freeze t)) (z (freeze nil))) (cons (make-State (+ (State-n s) (if b (if z 0 1) 0)) (freeze (str-cat (State-s s) \"x\"))) nil)))",
        "(def view ((s State)) (freeze (v-node 5 1 (vec (make-prop 100 (str-cat (State-s s) (int->str (State-n s))))) (vec (make-bind 2 1)) nil (default-style) nil)))",
      ]],
      ["w19a_adt_pred", [
        "(data Act (Inc (d i64)) (Reset))",
        "(struct State (n i64))",
        "(def init () -> State (make-State 0))",
        "(def update ((s State) (ev Event)) (let ((a (Inc 7)) (r (Reset))) (cons (make-State (+ (State-n s) (+ (if (act-p a) 10 0) (+ (if (Inc-p a) 5 0) (if (Inc-p r) 99 (if (act-p 123) 99 1)))))) nil)))",
        "(def view ((s State)) (v-node 5 1 (vec (make-prop 100 (int->str (State-n s)))) (vec (make-bind 2 1)) nil (default-style) nil))",
      ]],
    ];
    for (const [nm, lines] of w19Cases) {
      const pfx = path.join(dir, nm);
      fs.writeFileSync(`${pfx}.aln`, lines.join("\n"));
      for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
        const r = spawnSync(alienRun, ["--no-cache", "--lib-dir", "lib", tool, `${pfx}.aln`, `${pfx}.${ext}`],
          { cwd: repo, encoding: "utf8", timeout: 30000 });
        assert.equal(r.status, 0, `${tool} ${nm} failed: ${r.stdout || ""}${r.stderr || ""}${r.error || ""}`);
      }
      const vm = await runVm(pfx, AM_PROFILE_UI_V1);
      const aot = await runAot(pfx, AM_PROFILE_UI_V1);
      assert.deepEqual(aot.p1, vm.p1, `${nm}: Direct Wasm32 AOT boot matches VM byte-for-byte`);
      assert.deepEqual(aot.p2, vm.p2, `${nm}: Direct Wasm32 AOT tap matches VM byte-for-byte`);
    }

    // Wave 19D: self-tail backedge at fuel==1 must trap AM_ERR_FUEL immediately before reaching n==0.
    // Under buggy fuel<=0, the backedge decrements 1->0 and reaches n==0 ("DONE"), incrementing constStrCalls to 2!
    const tfPfx = compileFixture({
      name: "w19d_tail_fuel1", a: 1, b: 0,
      defs: '(def- spin ((n i64) (s str)) -> str (if (<= n 0) (str-cat s "DONE") (spin (- n 1) (str-cat s "!"))))',
      expr: '(spin a (State-label s))',
    });
    let tfArmed = false, tfConstCalls = 0;
    const tfAot = await runAot(tfPfx, AM_PROFILE_LEGACY_V1, {
      beforeTap: () => { tfArmed = true; },
      hook: (name, args, mem) => {
        if (tfArmed && name === "am_rt_const_str") {
          tfConstCalls++;
          if (tfConstCalls === 1) {
            new DataView(mem.buffer).setBigInt64(args[0] + 48, 1n, true);
          }
        }
      },
    });
    assert.equal(tfConstCalls, 1, "w19d_tail_fuel1: backedge at fuel==1 must trap before reaching n==0 base case");
    assert.equal(tfAot.p2.status, AM_ERR_FUEL, "w19d_tail_fuel1: self-tail backedge at fuel==1 must trap AM_ERR_FUEL");

    // Nested dynamic pack-layout-flags hygiene parity (MED-1) across VM and Direct Wasm32 AOT!
    const nestPfx = path.join(dir, "layout_v2_nested_plf");
    fs.writeFileSync(`${nestPfx}.aln`, [
      "(struct State (w i64) (r i64))",
      "(def init () -> State (make-State 1 0))",
      "(def update ((s State) (ev Event)) -> (pair State (list Effect))",
      "  (case (ev-kind ev) (2 (cons (make-State 2 1) nil)) (t (cons s nil))))",
      "(def box-item ((k i64) (w i64) (h i64)) -> VNode",
      "  (v-node 0 k nil nil nil (make-style w h 0 536870911 0 536870911 0 0 0 0 0 0 1 -1 0 0 255) nil))",
      "(def view ((s State)) -> VNode",
      "  (let* ((inner (pack-layout-flags (State-w s) 0 0))",
      "         (fl (pack-layout-flags (State-w s) (pack-layout-flags (State-w s) 0 0) (State-r s))))",
      "    (v-node 2 1 nil (vec (make-bind 2 1))",
      "      (vec (box-item 10 1600 480) (box-item 11 1600 480) (box-item 12 1600 480))",
      "      (make-style 3200 1600 0 536870911 0 536870911 0 0 0 0 0 0 1 -1 0 0 255 (+ fl (* inner 0)))",
      "      nil)))",
    ].join("\n"));
    for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
      const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${nestPfx}.aln`, `${nestPfx}.${ext}`], { encoding: "utf8" });
      assert.equal(r.status, 0, `${tool} layout_v2_nested_plf failed: ${r.stderr}`);
    }
    const nestVm = await runVm(nestPfx, AM_PROFILE_UI_V1);
    const nestAot = await runAot(nestPfx, AM_PROFILE_UI_V1);
    assert.equal(nestVm.p1.status, AM_STATUS_PATCH_PENDING, "layout_v2_nested_plf: VM LTR must succeed");
    assert.equal(nestVm.p2.status, AM_STATUS_PATCH_PENDING, "layout_v2_nested_plf: VM RTL tap must succeed");
    assert.deepEqual(nestAot.p1, nestVm.p1, "layout_v2_nested_plf: Direct Wasm32 AOT LTR patch must match VM");
    assert.deepEqual(nestAot.p2, nestVm.p2, "layout_v2_nested_plf: Direct Wasm32 AOT RTL patch must match VM");

    // Wave 23B #51: Re-entrant 10-field struct + 10-element vec via FN-LOCAL-STORE4/STORE1 where
    // field #6 invokes a nested user helper that constructs its own 10-field struct!
    const st4Pfx = path.join(dir, "w23b_store4_reentrant");
    fs.writeFileSync(`${st4Pfx}.aln`, [
      "(struct Big (a i64) (b i64) (c i64) (d i64) (e i64) (f i64) (g i64) (h i64) (i i64) (j i64))",
      "(data Choice (C0 (x i64)) (C1 (x i64) (y i64)))",
      "(struct State (acc i64))",
      "(def mk-inner ((k i64)) -> i64",
      "  (let ((b (make-Big k (+ k 1) (+ k 2) (+ k 3) (+ k 4) (+ k 5) (+ k 6) (+ k 7) (+ k 8) (+ k 9))))",
      "    (+ (Big-a b) (+ (* 10 (Big-e b)) (* 100 (Big-j b))))))",
      "(def init () -> State (make-State 1))",
      "(def update ((s State) (ev Event)) -> (pair State (list Effect))",
      "  (let* ((k (State-acc s))",
      "         (b (make-Big (+ k 1) (+ k 2) (+ k 3) (+ k 4) (+ k 5) (mk-inner (+ k 10)) (+ k 7) (+ k 8) (+ k 9) (+ k 10)))",
      "         (v (vec (Big-a b) (Big-b b) (Big-c b) (Big-d b) (Big-e b) (Big-f b) (Big-g b) (Big-h b) (Big-i b) (Big-j b)))",
      "         (c1 (C1 (+ k 3) (+ k 4)))",
      "         (cv (match c1 ((C0 x) x) ((C1 x y) (+ (* 1000 x) y))))",
      "         (sum (+ (vec-get v 0) (+ (* 7 (vec-get v 5)) (+ (* 13 (vec-get v 9)) cv)))))",
      "    (cons (make-State sum) nil)))",
      "(def view ((s State)) -> VNode (v-button 1 (default-style) (int->str (State-acc s)) 1))",
    ].join("\n"));
    for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
      const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${st4Pfx}.aln`, `${st4Pfx}.${ext}`], { encoding: "utf8" });
      assert.equal(r.status, 0, `${tool} w23b_store4_reentrant failed: ${r.stderr}`);
    }
    const st4Vm = await runVm(st4Pfx, AM_PROFILE_LEGACY_V1);
    const st4Aot = await runAot(st4Pfx, AM_PROFILE_LEGACY_V1);
    assert.equal(st4Vm.p2.status, AM_STATUS_PATCH_PENDING, "w23b_store4_reentrant: tap must succeed");
    assert.deepEqual(st4Aot.p1, st4Vm.p1, "w23b_store4_reentrant: init parity");
    assert.deepEqual(st4Aot.p2, st4Vm.p2, "w23b_store4_reentrant: re-entrant store4 + plain/ADT tag parity");

    // Wave 23B #52: Tail-position trap parity (tail div-zero inside nested call via FN-LOCAL-LEAVE).
    const tailTrapPfx = path.join(dir, "w23b_tail_trap");
    fs.writeFileSync(`${tailTrapPfx}.aln`, [
      "(struct State (n i64))",
      "(def tail-div ((a i64) (b i64)) -> i64 (/ a b))",
      "(def wrap-tail ((k i64)) -> i64 (if (= k 0) (tail-div 99 0) (+ k 1)))",
      "(def init () -> State (make-State 0))",
      "(def update ((s State) (ev Event)) -> (pair State (list Effect))",
      "  (cons (make-State (wrap-tail (State-n s))) nil))",
      "(def view ((s State)) -> VNode (v-button 1 (default-style) (int->str (State-n s)) 1))",
    ].join("\n"));
    for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
      const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${tailTrapPfx}.aln`, `${tailTrapPfx}.${ext}`], { encoding: "utf8" });
      assert.equal(r.status, 0, `${tool} w23b_tail_trap failed: ${r.stderr}`);
    }
    const ttVm = await runVm(tailTrapPfx, AM_PROFILE_LEGACY_V1);
    const ttAot = await runAot(tailTrapPfx, AM_PROFILE_LEGACY_V1);
    assert.equal(ttVm.p2.status, AM_ERR_DIV_ZERO, "w23b_tail_trap: VM tail div-zero must trap AM_ERR_DIV_ZERO");
    assert.deepEqual(ttAot.p2, ttVm.p2, "w23b_tail_trap: AOT tail-elided err-check + FN-LOCAL-LEAVE must match VM");

    // Wave 23B #53: Tail-position vec-get OOB trap parity.
    const tailOobPfx = path.join(dir, "w23b_tail_oob");
    fs.writeFileSync(`${tailOobPfx}.aln`, [
      "(struct State (n i64))",
      "(def get-tail ((v (vec i64)) (i i64)) -> i64 (vec-get v i))",
      "(def init () -> State (make-State 0))",
      "(def update ((s State) (ev Event)) -> (pair State (list Effect))",
      "  (cons (make-State (get-tail (vec 10 20) 5)) nil))",
      "(def view ((s State)) -> VNode (v-button 1 (default-style) (int->str (State-n s)) 1))",
    ].join("\n"));
    for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
      const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${tailOobPfx}.aln`, `${tailOobPfx}.${ext}`], { encoding: "utf8" });
      assert.equal(r.status, 0, `${tool} w23b_tail_oob failed: ${r.stderr}`);
    }
    const toVm = await runVm(tailOobPfx, AM_PROFILE_LEGACY_V1);
    const toAot = await runAot(tailOobPfx, AM_PROFILE_LEGACY_V1);
    assert.equal(toVm.p2.status, AM_ERR_INVALID, "w23b_tail_oob: VM tail vec-get OOB must trap AM_ERR_INVALID");
    assert.deepEqual(toAot.p2, toVm.p2, "w23b_tail_oob: AOT tail-elided vec-get OOB must match VM");

    // Wave 24B live parity: compact 2B u16 cstr offset table (empty string "", adjacent strings,
    // strings placed after kvec constant vectors), MK-PAIR-{II,I,ICSTR,CSTR}, and shared tail-fuel/chk-fx2.
    const w24bPfx = path.join(dir, "w24b_cstr_pair_tail");
    fs.writeFileSync(`${w24bPfx}.aln`, [
      "(struct State (n i64) (a str) (b str))",
      "(def- sum-tail ((i i64) (acc i64)) -> i64 (if (<= i 0) acc (sum-tail (- i 1) (+ acc i))))",
      "(def- pair-cstr ((n i64)) -> str (cdr (cons n \"adj2\")))",
      "(def init () -> State (make-State (vec-get (vec 10 20 30) 1) \"\" \"adj1\"))",
      "(def update ((s State) (ev Event)) -> (pair State (list Effect))",
      "  (cons (make-State (sum-tail 4 (State-n s)) (State-b s) (pair-cstr (State-n s))) nil))",
      "(def view ((s State)) -> VNode",
      "  (v-node 4 1 (vec (make-prop 2 255) (make-prop 3 (+ 200 (State-n s)))",
      "                   (make-prop 100 (str-cat (State-a s) (str-cat \":\" (State-b s)))))",
      "          nil nil (default-style) nil))",
    ].join("\n"));
    for (const [tool, ext] of [["examples/touch/emit_bytecode.aln", "ambc"], ["examples/touch/emit_wasm.aln", "aot.wasm"]]) {
      const r = spawnSync("build/alien-run", ["--no-cache", "--lib-dir", "lib", tool, `${w24bPfx}.aln`, `${w24bPfx}.${ext}`], { encoding: "utf8" });
      assert.equal(r.status, 0, `${tool} w24b_cstr_pair_tail failed: ${r.stderr}`);
    }
    const w24Vm = await runVm(w24bPfx, AM_PROFILE_UI_V1);
    const w24Aot = await runAot(w24bPfx, AM_PROFILE_UI_V1);
    assert.deepEqual(w24Aot.p1, w24Vm.p1, "w24b_cstr_pair_tail p1 (empty+adj strings after kvec) byte-exact vs VM");
    assert.deepEqual(w24Aot.p2, w24Vm.p2, "w24b_cstr_pair_tail p2 (pair-cstr + tail loop) byte-exact vs VM");

    return count + 16;
  } finally {
    fs.rmSync(dir, { recursive: true, force: true });
  }
}
const adversarialCount = await runAdversarial();

// Validate w2_diff1k compiles & validates cleanly too, and assert imports(app) subset of exports(core).
const coreExportSet = new Set(WebAssembly.Module.exports(new WebAssembly.Module(coreBytes)).map((e) => e.name));
for (const nm of ["counter", "pulse_feed", "w1_flex500", "w2_diff1k", "w4_bump10k", "w5_chat60", "alienpic"]) {
  const mod = new WebAssembly.Module(fs.readFileSync(path.join(artDir, `${nm}.aot.wasm`)));
  for (const imp of WebAssembly.Module.imports(mod)) {
    if (imp.module === "env" && imp.kind === "function") {
      assert.ok(coreExportSet.has(imp.name), `${nm}.aot.wasm imports missing core export: ${imp.name}`);
    }
  }
}

// Verify sub-50 KiB combined gzip-9 Wasm budget for 3-screen AlienPic AOT!
const coreGz = zlib.gzipSync(coreBytes, { level: 9 }).length;
const picGz = zlib.gzipSync(fs.readFileSync(path.join(artDir, "alienpic.aot.wasm")), { level: 9 }).length;
assert.ok(picGz <= 14500, `AlienPic app Wasm gzip ${picGz} > 14500 B`);
assert.ok(coreGz + picGz <= 50 * 1024, `AlienPic AOT Wasm gzip ${coreGz + picGz} > 50 KiB`);
console.log(`[${adversarialCount ? "PASS" : "PASS-WITH-SKIPS"}] touch_wasm32_aot_test (${typeof Bun !== "undefined" ? "Bun " + Bun.version : "Node " + process.version}): 6/6 validated, 5/5 byte-exact AMBP parity, ${adversarialCount} adversarial VM/AOT cases, core+alienpic=${coreGz}+${picGz}=${coreGz + picGz} B gz9 (<= 50 KiB)`);
