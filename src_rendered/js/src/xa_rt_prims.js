// [Alien pure view (js) | 292 fns, 0 structs | 0 effectful]
// integer model: every Alien integer is a BigInt (123n; exact, arbitrary precision); f64 values are Numbers;
// mixing the two throws TypeError as in Alien. String(x) prints an integer without the n suffix.
// Alien semantics helpers used below
const sym = (s) => Symbol.for(s); // an Alien symbol: interned by name, so === / switch compare symbols by name
const al_truthy = (x) => x !== null && x !== undefined && x !== false; // only nil is false (0, "", [] are true)
const al_bool = (x) => (x ? true : null); // Alien predicates return true or null (nil)
function al_equal(a, b) { // equal: structural; returns true or null
  if (a === b) return true;
  if (Array.isArray(a) !== Array.isArray(b)) return null;
  if (a instanceof Map && b instanceof Map) return (a.size === b.size && [...a].every(([k, v]) => b.has(k) && al_equal(v, b.get(k)) === true)) ? true : null;
  if (a && b && typeof a === "object" && typeof b === "object") {
    if (a.constructor !== b.constructor) return null;
    const ka = Object.keys(a), kb = Object.keys(b);
    return (ka.length === kb.length && ka.every((k) => Object.prototype.hasOwnProperty.call(b, k) && al_equal(a[k], b[k]) === true)) ? true : null;
  }
  return null;
}
const al_wrap = (x) => BigInt.asIntN(61, x); // fixnum ops wrap at 61 bits (BigInt operand required)

/**
 * Alien-S ports of runtime routines (were hand-written xa-asm; byte-identical, see xa-sys-selftest).
 * The routines are DATA in one registry: (name params body group). Emission goes through xa-sys-emit-group, and the
 * public xa-sys-fn-onto refuses unregistered names, so xa-sys-selftest machine-checks EVERY routine's
 * (extern ... nogc|fatal) claims. Local labels are NAME.<suffix>; the old hand routines kept global-looking
 * internal labels (rt_len_loop ...), which no other code referenced, so those internal names changed (the emitted
 * bytes did not): the oracle comparison is rename-aware (xa-sys-eq-mod-labels).
 * Builds an Alien-S registry entry for a two-step pair accessor (caar/cadr/cdar/cddr) via call + tail-call.
 */
function xaSysCxrRoutine(lbl, f1, f2) {
  return [lbl, [[sym("p"), sym("rdi")]], [[sym("result"), sym("rax")], [sym("call"), f1], [sym("set"), sym("rdi"), sym("rax")], [sym("tail-call"), f2]], "pairs"];
}

/** Builds an Alien-S predicate routine testing whether the low 3-bit value tag matches a given tag constant. */
function xaSysTagTest(nm, imm) {
  return [nm, null, [[sym("result"), sym("rax")], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), imm], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "preds"];
}

/**
 * the list-copy slow path shared (as text) by reverse and fbip-reverse: cons the elements of rdi onto an accumulator
 * INIT is the accumulator setup: ((set rax 7)) for rt_rev_slow; rt_frev_copy is entered with rax = nil already
 */
function xaSysRevCopyRoutine(nm, group, init) {
  return [nm, null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_sandbox_tick", sym("nogc")], [sym("prologue"), 5n, 0n], [sym("store64"), sym("rbp"), -40n, sym("rdi")], ...init, [sym("store64"), sym("rbp"), -48n, sym("rax")], [sym("loop"), [sym("call"), "rt_sandbox_tick"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("rcx"), sym("r8")], [sym("and"), sym("rcx"), 7n], [sym("break-if"), [sym("ne"), sym("rcx"), 1n]], [sym("set"), sym("rdi"), [sym("load64"), sym("r8"), 7n]], [sym("set"), sym("rdx"), [sym("load64"), sym("r8"), 15n]], [sym("store64"), sym("rbp"), -40n, sym("rdx")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -48n]], [sym("call"), "rt_b_cons"], [sym("store64"), sym("rbp"), -48n, sym("rax")]], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -48n]], [sym("epilogue")]], group];
}

/**
 * Master Alien-S routine registry of (name params body group) entries across pairs, preds, lists, vecs, SHA-256,
 * distributed actor auth/handshake, OS cold paths, Unix sockets, and Eisel-Lemire/Ryu float routines.
 */
function xaSysPortedRoutines() {
  return [["rt_b_cons", [[sym("a"), sym("rdi")], [sym("b"), sym("rsi")]], [[sym("result"), sym("rax")], [sym("clobbers"), sym("heap-ptr")], [sym("may-gc")], [sym("set"), sym("rax"), sym("heap-ptr")], [sym("add"), sym("rax"), 24n], [sym("cmp"), sym("rax"), sym("heap-limit")], [sym("jump-if"), sym("ugt"), "rt_cons_slow"], [sym("set"), sym("rcx"), 6152n], [sym("store64"), sym("heap-ptr"), 0n, sym("rcx")], [sym("store64"), sym("heap-ptr"), 8n, sym("a")], [sym("store64"), sym("heap-ptr"), 16n, sym("b")], [sym("set"), sym("rax"), [sym("lea"), sym("heap-ptr"), 1n]], [sym("add"), sym("heap-ptr"), 24n], [sym("ret")]], "pairs"], ["rt_cons_slow", [[sym("a"), sym("rdi")], [sym("b"), sym("rsi")]], [[sym("result"), sym("rax")], [sym("may-gc")], [sym("prologue"), 5n, 0n], [sym("store64"), sym("rbp"), -40n, sym("a")], [sym("store64"), sym("rbp"), -48n, sym("b")], [sym("set"), sym("rdi"), 24n], [sym("call"), "rt_alloc"], [sym("set"), sym("rcx"), 6152n], [sym("store64"), sym("rax"), 0n, sym("rcx")], [sym("set"), sym("a"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("b"), [sym("load64"), sym("rbp"), -48n]], [sym("store64"), sym("rax"), 8n, sym("a")], [sym("store64"), sym("rax"), 16n, sym("b")], [sym("add"), sym("rax"), 1n], [sym("epilogue")]], "pairs"], ["rt_b_car", [[sym("p"), sym("rdi")]], [[sym("result"), sym("rax")], [sym("cmp"), sym("p"), 7n], [sym("jump-if"), sym("eq"), "rt_ret_nil"], [sym("set"), sym("rax"), sym("p")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_err_pair"], [sym("set"), sym("rax"), [sym("load64"), sym("p"), 7n]], [sym("ret")]], "pairs"], ["rt_b_cdr", [[sym("p"), sym("rdi")]], [[sym("result"), sym("rax")], [sym("cmp"), sym("p"), 7n], [sym("jump-if"), sym("eq"), "rt_ret_nil"], [sym("set"), sym("rax"), sym("p")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_err_pair"], [sym("set"), sym("rax"), [sym("load64"), sym("p"), 15n]], [sym("ret")]], "pairs"], ["rt_ret_nil", null, [[sym("result"), sym("rax")], [sym("set"), sym("rax"), 7n], [sym("ret")]], "pairs"], ["rt_ret_t", null, [[sym("result"), sym("rax")], [sym("set"), sym("rax"), [sym("sym-val"), "rt_val_t"]], [sym("ret")]], "pairs"], ["rt_err_pair", null, [[sym("set"), sym("rdi"), [sym("sym"), "rt_msg_not_pair"]], [sym("tail-call"), "rt_fatal"]], "pairs"], xaSysCxrRoutine("rt_b_cadr", "rt_b_cdr", "rt_b_car"), xaSysCxrRoutine("rt_b_cddr", "rt_b_cdr", "rt_b_cdr"), xaSysCxrRoutine("rt_b_caar", "rt_b_car", "rt_b_car"), xaSysCxrRoutine("rt_b_cdar", "rt_b_car", "rt_b_cdr"), ["rt_b_null", null, [[sym("result"), sym("rax")], [sym("entry"), "rt_b_not"], [sym("cmp"), sym("rdi"), 7n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "preds"], xaSysTagTest("rt_b_pairp", 1n), xaSysTagTest("rt_b_symbolp", 3n), xaSysTagTest("rt_b_stringp", 2n), ["rt_b_numberp", null, [[sym("result"), sym("rax")], [sym("test"), sym("rdi"), 7n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 6n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "preds"], xaSysTagTest("rt_b_functionp", 4n), ["rt_b_eq", null, [[sym("result"), sym("rax")], [sym("cmp"), sym("rdi"), sym("rsi")], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "preds"], ["rt_b_length", [[sym("v"), sym("rdi")]], [[sym("result"), sym("rax")], [sym("extern"), "rt_sandbox_tick", sym("nogc")], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_b_length.chkvec"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), 6n]], [sym("shl"), sym("rax"), 3n], [sym("ret")], [sym("label"), "rt_b_length.chkvec"], [sym("cmp"), sym("rax"), 5n], [sym("jump-if"), sym("ne"), "rt_b_length.lst"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), -5n]], [sym("and"), sym("rax"), 248n], [sym("cmp"), sym("rax"), 104n], [sym("jump-if"), sym("eq"), "rt_b_length.boxed"], [sym("cmp"), sym("rax"), 120n], [sym("jump-if"), sym("eq"), "rt_b_length.raw"], [sym("cmp"), sym("rax"), 152n], [sym("jump-if"), sym("ne"), "rt_b_length.lst"], [sym("label"), "rt_b_length.raw"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), -5n]], [sym("shr"), sym("rax"), 8n], [sym("sub"), sym("rax"), 8n], [sym("ret")], [sym("label"), "rt_b_length.boxed"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), 3n]], [sym("shl"), sym("rax"), 3n], [sym("ret")], [sym("label"), "rt_b_length.lst"], [sym("set"), sym("rax"), 0n], [sym("label"), "rt_b_length.loop"], [sym("set"), sym("rcx"), sym("rdi")], [sym("and"), sym("rcx"), 7n], [sym("cmp"), sym("rcx"), 1n], [sym("jump-if"), sym("ne"), "rt_b_length.done"], [sym("add"), sym("rax"), 8n], [sym("test"), sym("rax"), 504n], [sym("jump-if"), sym("ne"), "rt_b_length.ntk"], [sym("set"), sym("rdx"), sym("rax")], [sym("call"), "rt_sandbox_tick"], [sym("set"), sym("rax"), sym("rdx")], [sym("label"), "rt_b_length.ntk"], [sym("set"), sym("rdi"), [sym("load64"), sym("rdi"), 15n]], [sym("jump"), "rt_b_length.loop"], [sym("label"), "rt_b_length.done"], [sym("ret")]], "length"], ["rt_b_member", [[sym("x"), sym("rdi")], [sym("l"), sym("rsi")]], [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_sandbox_tick", sym("nogc")], [sym("extern"), "rt_equal_bool", sym("gc")], [sym("label"), "rt_b_member.loop"], [sym("call"), "rt_sandbox_tick"], [sym("set"), sym("rcx"), sym("rsi")], [sym("and"), sym("rcx"), 7n], [sym("cmp"), sym("rcx"), 1n], [sym("jump-if"), sym("ne"), "rt_ret_nil"], [sym("set"), sym("r9"), [sym("load64"), sym("rsi"), 7n]], [sym("cmp"), sym("rdi"), sym("r9")], [sym("jump-if"), sym("ne"), "rt_b_member.cmp"], [sym("set"), sym("rcx"), sym("rdi")], [sym("and"), sym("rcx"), 7n], [sym("cmp"), sym("rcx"), 1n], [sym("jump-if"), sym("eq"), "rt_b_member.cmp"], [sym("cmp"), sym("rcx"), 5n], [sym("jump-if"), sym("ne"), "rt_b_member.hit"], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), -5n]], [sym("and"), sym("rcx"), 248n], [sym("cmp"), sym("rcx"), 216n], [sym("jump-if"), sym("eq"), "rt_b_member.cmp"], [sym("cmp"), sym("rcx"), 56n], [sym("jump-if"), sym("eq"), "rt_b_member.cmp"], [sym("cmp"), sym("rcx"), 88n], [sym("jump-if"), sym("eq"), "rt_b_member.cmp"], [sym("cmp"), sym("rcx"), 120n], [sym("jump-if"), sym("eq"), "rt_b_member.cmp"], [sym("cmp"), sym("rcx"), 104n], [sym("jump-if"), sym("eq"), "rt_b_member.cmp"], [sym("cmp"), sym("rcx"), 168n], [sym("jump-if"), sym("ne"), "rt_b_member.hit"], [sym("label"), "rt_b_member.cmp"], [sym("push"), sym("rdi")], [sym("push"), sym("rsi")], [sym("set"), sym("rsi"), sym("r9")], [sym("call"), "rt_equal_bool"], [sym("pop"), sym("rsi")], [sym("pop"), sym("rdi")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_member.next"], [sym("label"), "rt_b_member.hit"], [sym("set"), sym("rax"), sym("rsi")], [sym("ret")], [sym("label"), "rt_b_member.next"], [sym("set"), sym("rsi"), [sym("load64"), sym("rsi"), 15n]], [sym("jump"), "rt_b_member.loop"]], "member"], ["rt_nsec_sha_init", null, [[sym("set"), sym("rsi"), [sym("sym"), "rt_nsec_sha_h0"]], [sym("set"), sym("rcx"), 0n], [sym("label"), "rt_nsec_sha_init.si_l"], [sym("set"), sym("rax"), [sym("load64x"), sym("rsi"), sym("rcx")]], [sym("store64x"), sym("rdi"), sym("rcx"), sym("rax")], [sym("add"), sym("rcx"), 1n], [sym("cmp"), sym("rcx"), 8n], [sym("jump-if"), sym("lt"), "rt_nsec_sha_init.si_l"], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rdi"), 128n, sym("rax")], [sym("store64"), sym("rdi"), 136n, sym("rax")], [sym("ret")]], "sha-core"], ["rt_nsec_sha_block_scalar", null, [[sym("frame-enter"), 640n], [sym("store64"), sym("rbp"), -592n, sym("rdi")], [sym("store64"), sym("rbp"), -600n, sym("rsi")], [sym("set"), sym("r9"), 0n], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -576n]], [sym("label"), "rt_nsec_sha_block_scalar.sb_cp"], [sym("set"), sym("rax"), [sym("load64x"), sym("rdi"), sym("r9")]], [sym("store64x"), sym("r8"), sym("r9"), sym("rax")], [sym("add"), sym("r9"), 1n], [sym("cmp"), sym("r9"), 8n], [sym("jump-if"), sym("lt"), "rt_nsec_sha_block_scalar.sb_cp"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -512n]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_nsec_sha_block_scalar.sb_w1"], [sym("set"), sym("rdx"), sym("r9")], [sym("shl"), sym("rdx"), 2n], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -600n]], [sym("add"), sym("rcx"), sym("rdx")], [sym("set"), sym("rax"), [sym("load32"), sym("rcx"), 0n]], [sym("bswap32"), sym("rax")], [sym("store64x"), sym("r8"), sym("r9"), sym("rax")], [sym("add"), sym("r9"), 1n], [sym("cmp"), sym("r9"), 16n], [sym("jump-if"), sym("lt"), "rt_nsec_sha_block_scalar.sb_w1"], [sym("label"), "rt_nsec_sha_block_scalar.sb_w2"], [sym("set"), sym("rcx"), sym("r9")], [sym("sub"), sym("rcx"), 15n], [sym("set"), sym("rsi"), [sym("load64x"), sym("r8"), sym("rcx")]], [sym("set"), sym("rax"), sym("rsi")], [sym("ror32"), sym("rax"), 7n], [sym("set"), sym("rcx"), sym("rsi")], [sym("ror32"), sym("rcx"), 18n], [sym("xor"), sym("rax"), sym("rcx")], [sym("set"), sym("rcx"), sym("rsi")], [sym("shr"), sym("rcx"), 3n], [sym("xor"), sym("rax"), sym("rcx")], [sym("set"), sym("rcx"), sym("r9")], [sym("sub"), sym("rcx"), 2n], [sym("set"), sym("rsi"), [sym("load64x"), sym("r8"), sym("rcx")]], [sym("set"), sym("rdi"), sym("rsi")], [sym("ror32"), sym("rdi"), 17n], [sym("set"), sym("rcx"), sym("rsi")], [sym("ror32"), sym("rcx"), 19n], [sym("xor"), sym("rdi"), sym("rcx")], [sym("set"), sym("rcx"), sym("rsi")], [sym("shr"), sym("rcx"), 10n], [sym("xor"), sym("rdi"), sym("rcx")], [sym("add"), sym("rax"), sym("rdi")], [sym("set"), sym("rcx"), sym("r9")], [sym("sub"), sym("rcx"), 7n], [sym("set"), sym("rdx"), [sym("load64x"), sym("r8"), sym("rcx")]], [sym("add"), sym("rax"), sym("rdx")], [sym("set"), sym("rcx"), sym("r9")], [sym("sub"), sym("rcx"), 16n], [sym("set"), sym("rdx"), [sym("load64x"), sym("r8"), sym("rcx")]], [sym("add"), sym("rax"), sym("rdx")], [sym("mov32"), sym("rax"), sym("rax")], [sym("store64x"), sym("r8"), sym("r9"), sym("rax")], [sym("add"), sym("r9"), 1n], [sym("cmp"), sym("r9"), 64n], [sym("jump-if"), sym("lt"), "rt_nsec_sha_block_scalar.sb_w2"], [sym("set"), sym("r10"), [sym("sym"), "rt_nsec_sha_k"]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_nsec_sha_block_scalar.sb_r"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -544n]], [sym("set"), sym("rax"), sym("rsi")], [sym("ror32"), sym("rax"), 6n], [sym("set"), sym("rcx"), sym("rsi")], [sym("ror32"), sym("rcx"), 11n], [sym("xor"), sym("rax"), sym("rcx")], [sym("set"), sym("rcx"), sym("rsi")], [sym("ror32"), sym("rcx"), 25n], [sym("xor"), sym("rax"), sym("rcx")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -536n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -528n]], [sym("xor"), sym("rdx"), sym("rcx")], [sym("and"), sym("rdx"), sym("rsi")], [sym("xor"), sym("rdx"), sym("rcx")], [sym("add"), sym("rax"), sym("rdx")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -520n]], [sym("add"), sym("rax"), sym("rdx")], [sym("set"), sym("rdx"), [sym("load64x"), sym("r10"), sym("r9")]], [sym("add"), sym("rax"), sym("rdx")], [sym("set"), sym("rdx"), [sym("load64x"), sym("r8"), sym("r9")]], [sym("add"), sym("rax"), sym("rdx")], [sym("mov32"), sym("rax"), sym("rax")], [sym("store64"), sym("rbp"), -584n, sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -576n]], [sym("set"), sym("rax"), sym("rsi")], [sym("ror32"), sym("rax"), 2n], [sym("set"), sym("rcx"), sym("rsi")], [sym("ror32"), sym("rcx"), 13n], [sym("xor"), sym("rax"), sym("rcx")], [sym("set"), sym("rcx"), sym("rsi")], [sym("ror32"), sym("rcx"), 22n], [sym("xor"), sym("rax"), sym("rcx")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -568n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -560n]], [sym("set"), sym("rdi"), sym("rsi")], [sym("and"), sym("rdi"), sym("rdx")], [sym("or"), sym("rsi"), sym("rdx")], [sym("and"), sym("rsi"), sym("rcx")], [sym("or"), sym("rdi"), sym("rsi")], [sym("add"), sym("rax"), sym("rdi")], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -584n]], [sym("set"), sym("rsi"), sym("rax")], [sym("add"), sym("rsi"), sym("rcx")], [sym("mov32"), sym("rsi"), sym("rsi")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -552n]], [sym("add"), sym("rdx"), sym("rcx")], [sym("mov32"), sym("rdx"), sym("rdx")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -528n]], [sym("store64"), sym("rbp"), -520n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -536n]], [sym("store64"), sym("rbp"), -528n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -544n]], [sym("store64"), sym("rbp"), -536n, sym("rax")], [sym("store64"), sym("rbp"), -544n, sym("rdx")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -560n]], [sym("store64"), sym("rbp"), -552n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -568n]], [sym("store64"), sym("rbp"), -560n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -576n]], [sym("store64"), sym("rbp"), -568n, sym("rax")], [sym("store64"), sym("rbp"), -576n, sym("rsi")], [sym("add"), sym("r9"), 1n], [sym("cmp"), sym("r9"), 64n], [sym("jump-if"), sym("lt"), "rt_nsec_sha_block_scalar.sb_r"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -592n]], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -576n]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_nsec_sha_block_scalar.sb_fin"], [sym("set"), sym("rax"), [sym("load64x"), sym("rdi"), sym("r9")]], [sym("set"), sym("rdx"), [sym("load64x"), sym("r8"), sym("r9")]], [sym("add"), sym("rax"), sym("rdx")], [sym("mov32"), sym("rax"), sym("rax")], [sym("store64x"), sym("rdi"), sym("r9"), sym("rax")], [sym("add"), sym("r9"), 1n], [sym("cmp"), sym("r9"), 8n], [sym("jump-if"), sym("lt"), "rt_nsec_sha_block_scalar.sb_fin"], [sym("frame-leave")]], "sha-core"], ["rt_nsec_sha_update", null, [[sym("extern"), "rt_nsec_sha_block", sym("nogc")], [sym("frame-enter"), 48n], [sym("store64"), sym("rbp"), -8n, sym("rdi")], [sym("store64"), sym("rbp"), -16n, sym("rsi")], [sym("store64"), sym("rbp"), -24n, sym("rdx")], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), 128n]], [sym("add"), sym("rax"), sym("rdx")], [sym("store64"), sym("rdi"), 128n, sym("rax")], [sym("label"), "rt_nsec_sha_update.su_loop"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -24n]], [sym("cmp"), sym("rdx"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_sha_update.su_done"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 136n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -16n]], [sym("cmp"), sym("rcx"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_sha_update.su_buffered"], [sym("cmp"), sym("rdx"), 64n], [sym("jump-if"), sym("ult"), "rt_nsec_sha_update.su_buffered"], [sym("set"), sym("rax"), [sym("lea"), sym("rsi"), 64n]], [sym("sub"), sym("rdx"), 64n], [sym("store64"), sym("rbp"), -16n, sym("rax")], [sym("store64"), sym("rbp"), -24n, sym("rdx")], [sym("call"), "rt_nsec_sha_block"], [sym("jump"), "rt_nsec_sha_update.su_loop"], [sym("label"), "rt_nsec_sha_update.su_buffered"], [sym("set"), sym("rax"), 64n], [sym("sub"), sym("rax"), sym("rcx")], [sym("cmp"), sym("rdx"), sym("rax")], [sym("jump-if"), sym("uge"), "rt_nsec_sha_update.su_nok"], [sym("set"), sym("rax"), sym("rdx")], [sym("label"), "rt_nsec_sha_update.su_nok"], [sym("set"), sym("r8"), [sym("lea"), sym("rdi"), 64n]], [sym("add"), sym("r8"), sym("rcx")], [sym("set"), sym("r9"), sym("rax")], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_nsec_sha_update.su_cp"], [sym("cmp"), sym("r10"), sym("r9")], [sym("jump-if"), sym("uge"), "rt_nsec_sha_update.su_cpd"], [sym("set"), sym("rdx"), [sym("load8x"), sym("rsi"), sym("r10")]], [sym("store8x"), sym("r8"), sym("r10"), sym("rdx")], [sym("add"), sym("r10"), 1n], [sym("jump"), "rt_nsec_sha_update.su_cp"], [sym("label"), "rt_nsec_sha_update.su_cpd"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 136n]], [sym("add"), sym("rcx"), sym("r9")], [sym("store64"), sym("rdi"), 136n, sym("rcx")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -16n]], [sym("add"), sym("rsi"), sym("r9")], [sym("store64"), sym("rbp"), -16n, sym("rsi")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -24n]], [sym("sub"), sym("rdx"), sym("r9")], [sym("store64"), sym("rbp"), -24n, sym("rdx")], [sym("cmp"), sym("rcx"), 64n], [sym("jump-if"), sym("ne"), "rt_nsec_sha_update.su_loop"], [sym("set"), sym("rsi"), [sym("lea"), sym("rdi"), 64n]], [sym("call"), "rt_nsec_sha_block"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rdi"), 136n, sym("rax")], [sym("jump"), "rt_nsec_sha_update.su_loop"], [sym("label"), "rt_nsec_sha_update.su_done"], [sym("frame-leave")]], "sha-core"], ["rt_nsec_sha_final", null, [[sym("extern"), "rt_nsec_sha_block", sym("nogc")], [sym("frame-enter"), 16n], [sym("store64"), sym("rbp"), -8n, sym("rdi")], [sym("store64"), sym("rbp"), -16n, sym("rsi")], [sym("set"), sym("rsi"), [sym("lea"), sym("rdi"), 64n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 136n]], [sym("set"), sym("rax"), 128n], [sym("store8x"), sym("rsi"), sym("rcx"), sym("rax")], [sym("add"), sym("rcx"), 1n], [sym("set"), sym("r9"), [sym("lea"), sym("rsi"), 56n]], [sym("cmp"), sym("rcx"), 56n], [sym("jump-if"), sym("ule"), "rt_nsec_sha_final.sf_pad"], [sym("set"), sym("r9"), [sym("lea"), sym("rsi"), 64n]], [sym("label"), "rt_nsec_sha_final.sf_pad"], [sym("set"), sym("r8"), sym("rsi")], [sym("add"), sym("r8"), sym("rcx")], [sym("set"), sym("r10"), [sym("lea"), sym("r9"), -8n]], [sym("set"), sym("rax"), 0n], [sym("label"), "rt_nsec_sha_final.sf_zero_words"], [sym("cmp"), sym("r8"), sym("r10")], [sym("jump-if"), sym("ugt"), "rt_nsec_sha_final.sf_zero_bytes"], [sym("store64"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r8"), 8n], [sym("jump"), "rt_nsec_sha_final.sf_zero_words"], [sym("label"), "rt_nsec_sha_final.sf_zero_bytes"], [sym("cmp"), sym("r8"), sym("r9")], [sym("jump-if"), sym("uge"), "rt_nsec_sha_final.sf_zero_done"], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r8"), 1n], [sym("jump"), "rt_nsec_sha_final.sf_zero_bytes"], [sym("label"), "rt_nsec_sha_final.sf_zero_done"], [sym("set"), sym("rcx"), [sym("lea"), sym("rsi"), 56n]], [sym("cmp"), sym("r9"), sym("rcx")], [sym("jump-if"), sym("eq"), "rt_nsec_sha_final.sf_len"], [sym("call"), "rt_nsec_sha_block"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rdi"), 64n]], [sym("set"), sym("rcx"), 0n], [sym("set"), sym("r9"), [sym("lea"), sym("rsi"), 56n]], [sym("jump"), "rt_nsec_sha_final.sf_pad"], [sym("label"), "rt_nsec_sha_final.sf_len"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), 128n]], [sym("shl"), sym("rax"), 3n], [sym("set"), sym("rcx"), sym("rax")], [sym("shr"), sym("rcx"), 32n], [sym("bswap32"), sym("rcx")], [sym("bswap32"), sym("rax")], [sym("store32"), sym("rsi"), 56n, sym("rcx")], [sym("store32"), sym("rsi"), 60n, sym("rax")], [sym("call"), "rt_nsec_sha_block"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -16n]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_nsec_sha_final.sf_out"], [sym("set"), sym("rax"), [sym("load64x"), sym("rdi"), sym("r9")]], [sym("set"), sym("rcx"), sym("r9")], [sym("shl"), sym("rcx"), 2n], [sym("add"), sym("rcx"), sym("r8")], [sym("bswap32"), sym("rax")], [sym("store32"), sym("rcx"), 0n, sym("rax")], [sym("add"), sym("r9"), 1n], [sym("cmp"), sym("r9"), 8n], [sym("jump-if"), sym("lt"), "rt_nsec_sha_final.sf_out"], [sym("frame-leave")]], "sha-core"], ["rt_nsec_hmac", null, [[sym("extern"), "rt_nsec_sha_final", sym("nogc")], [sym("extern"), "rt_nsec_sha_init", sym("nogc")], [sym("extern"), "rt_nsec_sha_update", sym("nogc")], [sym("frame-enter"), 352n], [sym("store64"), sym("rbp"), -312n, sym("rdi")], [sym("store64"), sym("rbp"), -320n, sym("rsi")], [sym("store64"), sym("rbp"), -328n, sym("rdx")], [sym("store64"), sym("rbp"), -336n, sym("rcx")], [sym("store64"), sym("rbp"), -344n, sym("r8")], [sym("set"), sym("rax"), 0n], [sym("set"), sym("r9"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_nsec_hmac.hm_z"], [sym("store64x"), sym("r9"), sym("r10"), sym("rax")], [sym("add"), sym("r10"), 1n], [sym("cmp"), sym("r10"), 8n], [sym("jump-if"), sym("lt"), "rt_nsec_hmac.hm_z"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -320n]], [sym("cmp"), sym("rsi"), 64n], [sym("jump-if"), sym("le"), "rt_nsec_hmac.hm_short"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("call"), "rt_nsec_sha_init"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -312n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -320n]], [sym("call"), "rt_nsec_sha_update"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -208n]], [sym("call"), "rt_nsec_sha_final"], [sym("jump"), "rt_nsec_hmac.hm_pad"], [sym("label"), "rt_nsec_hmac.hm_short"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -312n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -320n]], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_nsec_hmac.hm_cp"], [sym("cmp"), sym("r10"), sym("rsi")], [sym("jump-if"), sym("uge"), "rt_nsec_hmac.hm_pad"], [sym("set"), sym("rdx"), [sym("load8x"), sym("rdi"), sym("r10")]], [sym("store8x"), sym("r8"), sym("r10"), sym("rdx")], [sym("add"), sym("r10"), 1n], [sym("jump"), "rt_nsec_hmac.hm_cp"], [sym("label"), "rt_nsec_hmac.hm_pad"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("r9"), [sym("lea"), sym("rbp"), -272n]], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_nsec_hmac.hm_ip"], [sym("set"), sym("rax"), [sym("load8x"), sym("r8"), sym("r10")]], [sym("xor"), sym("rax"), 54n], [sym("store8x"), sym("r9"), sym("r10"), sym("rax")], [sym("add"), sym("r10"), 1n], [sym("cmp"), sym("r10"), 64n], [sym("jump-if"), sym("lt"), "rt_nsec_hmac.hm_ip"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("call"), "rt_nsec_sha_init"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -272n]], [sym("set"), sym("rdx"), 64n], [sym("call"), "rt_nsec_sha_update"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -328n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -336n]], [sym("call"), "rt_nsec_sha_update"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -304n]], [sym("call"), "rt_nsec_sha_final"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("r9"), [sym("lea"), sym("rbp"), -272n]], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_nsec_hmac.hm_op"], [sym("set"), sym("rax"), [sym("load8x"), sym("r8"), sym("r10")]], [sym("xor"), sym("rax"), 92n], [sym("store8x"), sym("r9"), sym("r10"), sym("rax")], [sym("add"), sym("r10"), 1n], [sym("cmp"), sym("r10"), 64n], [sym("jump-if"), sym("lt"), "rt_nsec_hmac.hm_op"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("call"), "rt_nsec_sha_init"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -272n]], [sym("set"), sym("rdx"), 64n], [sym("call"), "rt_nsec_sha_update"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -304n]], [sym("set"), sym("rdx"), 32n], [sym("call"), "rt_nsec_sha_update"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -344n]], [sym("call"), "rt_nsec_sha_final"], [sym("frame-leave")]], "sha-core"], ["rt_nsec_ct_eq", null, [[sym("set"), sym("rax"), 0n], [sym("label"), "rt_nsec_ct_eq.ce_l"], [sym("cmp"), sym("rdx"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_ct_eq.ce_d"], [sym("set"), sym("rcx"), [sym("load8"), sym("rdi"), 0n]], [sym("set"), sym("r8"), [sym("load8"), sym("rsi"), 0n]], [sym("xor"), sym("rcx"), sym("r8")], [sym("or"), sym("rax"), sym("rcx")], [sym("add"), sym("rdi"), 1n], [sym("add"), sym("rsi"), 1n], [sym("sub"), sym("rdx"), 1n], [sym("jump"), "rt_nsec_ct_eq.ce_l"], [sym("label"), "rt_nsec_ct_eq.ce_d"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_ct_eq.ce_ne"], [sym("set"), sym("rax"), 1n], [sym("ret")], [sym("label"), "rt_nsec_ct_eq.ce_ne"], [sym("set"), sym("rax"), 0n], [sym("ret")]], "sha-core"], ["rt_b_sha256", null, [[sym("may-gc")], [sym("extern"), "rt_nsec_bs1_ok", sym("gc")], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_bytes_notstr"], [sym("set"), sym("rax"), [sym("tls"), 320n]], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_nsec_bs1_ok"], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 6n]], [sym("shr"), sym("rcx"), 6n], [sym("add"), sym("rcx"), 1n], [sym("set"), sym("rax"), [sym("tls"), 328n]], [sym("sub"), sym("rax"), sym("rcx")], [sym("tls-store"), 328n, sym("rax")], [sym("jump-if"), sym("lt"), "rt_sandbox_fuel_err"], [sym("falls-into"), "rt_nsec_bs1_ok"]], "sha-builtins"], ["rt_nsec_bs1_ok", null, [[sym("may-gc")], [sym("extern"), "rt_nsec_sha_final", sym("nogc")], [sym("extern"), "rt_nsec_sha_init", sym("nogc")], [sym("extern"), "rt_nsec_sha_update", sym("nogc")], [sym("prologue"), 4n, 16n], [sym("store64"), sym("rbp"), -40n, sym("rdi")], [sym("set"), sym("rdi"), 56n], [sym("call"), "rt_alloc"], [sym("set"), sym("rdx"), 14352n], [sym("store64"), sym("rax"), 0n, sym("rdx")], [sym("set"), sym("rdx"), 32n], [sym("store64"), sym("rax"), 8n, sym("rdx")], [sym("set"), sym("rdx"), 0n], [sym("store64"), sym("rax"), 48n, sym("rdx")], [sym("store64"), sym("rbp"), -48n, sym("rax")], [sym("alloca"), 160n, sym("rdi")], [sym("store64"), sym("rbp"), -56n, sym("rdi")], [sym("call"), "rt_nsec_sha_init"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -56n]], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rax"), 14n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rax"), 6n]], [sym("call"), "rt_nsec_sha_update"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -56n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -48n]], [sym("add"), sym("rsi"), 16n], [sym("call"), "rt_nsec_sha_final"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -48n]], [sym("add"), sym("rax"), 2n], [sym("epilogue")]], "sha-builtins"], ["rt_b_hmac_sha256", null, [[sym("may-gc")], [sym("extern"), "rt_nsec_bs2_ok", sym("gc")], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_bytes_notstr"], [sym("set"), sym("rax"), sym("rsi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_bytes_notstr"], [sym("set"), sym("rax"), [sym("tls"), 320n]], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_nsec_bs2_ok"], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 6n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rsi"), 6n]], [sym("add"), sym("rcx"), sym("rdx")], [sym("shr"), sym("rcx"), 6n], [sym("add"), sym("rcx"), 1n], [sym("set"), sym("rax"), [sym("tls"), 328n]], [sym("sub"), sym("rax"), sym("rcx")], [sym("tls-store"), 328n, sym("rax")], [sym("jump-if"), sym("lt"), "rt_sandbox_fuel_err"], [sym("falls-into"), "rt_nsec_bs2_ok"]], "sha-builtins"], ["rt_nsec_bs2_ok", null, [[sym("may-gc")], [sym("extern"), "rt_nsec_hmac", sym("nogc")], [sym("prologue"), 5n, 16n], [sym("store64"), sym("rbp"), -40n, sym("rdi")], [sym("store64"), sym("rbp"), -48n, sym("rsi")], [sym("set"), sym("rdi"), 56n], [sym("call"), "rt_alloc"], [sym("set"), sym("rdx"), 14352n], [sym("store64"), sym("rax"), 0n, sym("rdx")], [sym("set"), sym("rdx"), 32n], [sym("store64"), sym("rax"), 8n, sym("rdx")], [sym("set"), sym("rdx"), 0n], [sym("store64"), sym("rax"), 48n, sym("rdx")], [sym("store64"), sym("rbp"), -56n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("rdi"), [sym("lea"), sym("rax"), 14n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rax"), 6n]], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -48n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rax"), 14n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rax"), 6n]], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -56n]], [sym("add"), sym("r8"), 16n], [sym("call"), "rt_nsec_hmac"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -56n]], [sym("add"), sym("rax"), 2n], [sym("epilogue")]], "sha-builtins"], ["rt_b_list", null, [[sym("result"), sym("rax")], [sym("clobbers"), sym("heap-ptr")], [sym("may-gc")], [sym("extern"), "rt_bl_slow", sym("gc")], [sym("cmp"), sym("rdi"), 0n], [sym("jump-if"), sym("le"), "rt_ret_nil"], [sym("cmp"), sym("rdi"), 33554432n], [sym("jump-if"), sym("ugt"), "rt_prim_oob"], [sym("raw"), [sym("imul-rri"), 8n, 7n, 24n]], [sym("set"), sym("r9"), sym("heap-ptr")], [sym("add"), sym("r9"), sym("r8")], [sym("cmp"), sym("r9"), sym("heap-limit")], [sym("jump-if"), sym("ugt"), "rt_bl_slow"], [sym("set"), sym("rax"), [sym("lea"), sym("heap-ptr"), 1n]], [sym("set"), sym("r10"), sym("heap-ptr")], [sym("set"), sym("heap-ptr"), sym("r9")], [sym("set"), sym("r11"), 6152n], [sym("set"), sym("rcx"), 0n], [sym("set"), sym("rdx"), sym("rdi")], [sym("sub"), sym("rdx"), 1n], [sym("label"), "rt_b_list.fast"], [sym("store64"), sym("r10"), 0n, sym("r11")], [sym("set"), sym("r8"), [sym("load64x"), sym("rsi"), sym("rcx")]], [sym("store64"), sym("r10"), 8n, sym("r8")], [sym("cmp"), sym("rcx"), sym("rdx")], [sym("jump-if"), sym("eq"), "rt_b_list.last"], [sym("set"), sym("r9"), [sym("lea"), sym("r10"), 25n]], [sym("store64"), sym("r10"), 16n, sym("r9")], [sym("add"), sym("r10"), 24n], [sym("add"), sym("rcx"), 1n], [sym("jump"), "rt_b_list.fast"], [sym("label"), "rt_b_list.last"], [sym("set"), sym("r9"), 7n], [sym("store64"), sym("r10"), 16n, sym("r9")], [sym("ret")]], "list-bulk"], ["rt_bl_slow", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("prologue"), 4n, 16n], [sym("store64"), sym("rbp"), -48n, sym("rdi")], [sym("store64"), sym("rbp"), -56n, sym("rsi")], [sym("set"), sym("rax"), 7n], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("loop"), [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -48n]], [sym("break-if"), [sym("le"), sym("rcx"), 0n]], [sym("sub"), sym("rcx"), 1n], [sym("store64"), sym("rbp"), -48n, sym("rcx")], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -56n]], [sym("set"), sym("rdi"), [sym("load64x"), sym("r8"), sym("rcx")]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("call"), "rt_b_cons"], [sym("store64"), sym("rbp"), -40n, sym("rax")]], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -40n]], [sym("epilogue")]], "list-bulk"], ["rt_b_reverse", null, [[sym("result"), sym("rax")], [sym("clobbers"), sym("heap-ptr")], [sym("may-gc")], [sym("extern"), "rt_rev_slow", sym("gc")], [sym("set"), sym("rax"), [sym("tls"), 320n]], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("eq"), "rt_rev_slow"], [sym("set"), sym("r8"), sym("rdi")], [sym("set"), sym("r9"), 0n], [sym("loop"), [sym("set"), sym("rcx"), sym("r8")], [sym("and"), sym("rcx"), 7n], [sym("break-if"), [sym("ne"), sym("rcx"), 1n]], [sym("add"), sym("r9"), 1n], [sym("set"), sym("r8"), [sym("load64"), sym("r8"), 15n]]], [sym("cmp"), sym("r9"), 0n], [sym("jump-if"), sym("eq"), "rt_ret_nil"], [sym("cmp"), sym("r9"), 33554432n], [sym("jump-if"), sym("ugt"), "rt_rev_slow"], [sym("raw"), [sym("imul-rri"), 8n, 9n, 24n]], [sym("set"), sym("r10"), sym("heap-ptr")], [sym("add"), sym("r10"), sym("r8")], [sym("cmp"), sym("r10"), sym("heap-limit")], [sym("jump-if"), sym("ugt"), "rt_rev_slow"], [sym("set"), sym("rdx"), sym("heap-ptr")], [sym("set"), sym("heap-ptr"), sym("r10")], [sym("set"), sym("r11"), 6152n], [sym("set"), sym("rax"), 7n], [sym("label"), "rt_b_reverse.fast"], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 7n]], [sym("set"), sym("rdi"), [sym("load64"), sym("rdi"), 15n]], [sym("store64"), sym("rdx"), 0n, sym("r11")], [sym("store64"), sym("rdx"), 8n, sym("rcx")], [sym("store64"), sym("rdx"), 16n, sym("rax")], [sym("set"), sym("rax"), [sym("lea"), sym("rdx"), 1n]], [sym("add"), sym("rdx"), 24n], [sym("sub"), sym("r9"), 1n], [sym("jump-if"), sym("ne"), "rt_b_reverse.fast"], [sym("ret")]], "reverse"], xaSysRevCopyRoutine("rt_rev_slow", "reverse", [[sym("set"), sym("rax"), 7n]]), ["rt_fbip_reverse", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_rev_slow", sym("gc")], [sym("extern"), "rt_frev_copy", sym("gc")], [sym("set"), sym("rax"), [sym("tls"), 320n]], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("eq"), "rt_rev_slow"], [sym("set"), sym("rax"), 7n], [sym("set"), sym("r8"), [sym("tls"), 16n]], [sym("set"), sym("r10"), [sym("tls"), 65488n]], [sym("cmp"), sym("r8"), sym("r10")], [sym("cmov"), sym("ult"), sym("r8"), sym("r10")], [sym("set"), sym("r9"), [sym("tls"), 24n]], [sym("loop"), [sym("set"), sym("rcx"), sym("rdi")], [sym("and"), sym("rcx"), 7n], [sym("break-if"), [sym("ne"), sym("rcx"), 1n]], [sym("set"), sym("r10"), [sym("lea"), sym("rdi"), -1n]], [sym("cmp"), sym("r10"), sym("r8")], [sym("jump-if"), sym("ult"), "rt_frev_copy"], [sym("cmp"), sym("r10"), sym("r9")], [sym("jump-if"), sym("uge"), "rt_frev_copy"], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 15n]], [sym("store64"), sym("rdi"), 15n, sym("rax")], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("rdi"), sym("rcx")]], [sym("ret")]], "fbip-reverse"], xaSysRevCopyRoutine("rt_frev_copy", "fbip-reverse", null), ["rt_b_nth", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_err_not_num", sym("fatal")], [sym("extern"), "rt_sandbox_tick", sym("nogc")], [sym("test"), sym("rdi"), 7n], [sym("jump-if"), sym("ne"), "rt_err_not_num"], [sym("sar"), sym("rdi"), 3n], [sym("cmp"), sym("rdi"), 0n], [sym("jump-if"), sym("lt"), "rt_ret_nil"], [sym("label"), "rt_b_nth.loop"], [sym("set"), sym("rcx"), sym("rsi")], [sym("and"), sym("rcx"), 7n], [sym("cmp"), sym("rcx"), 1n], [sym("jump-if"), sym("ne"), "rt_ret_nil"], [sym("cmp"), sym("rdi"), 0n], [sym("jump-if"), sym("eq"), "rt_b_nth.hit"], [sym("test"), sym("rdi"), 63n], [sym("jump-if"), sym("ne"), "rt_b_nth.ntk"], [sym("call"), "rt_sandbox_tick"], [sym("label"), "rt_b_nth.ntk"], [sym("sub"), sym("rdi"), 1n], [sym("set"), sym("rsi"), [sym("load64"), sym("rsi"), 15n]], [sym("jump"), "rt_b_nth.loop"], [sym("label"), "rt_b_nth.hit"], [sym("set"), sym("rax"), [sym("load64"), sym("rsi"), 7n]], [sym("ret")]], "nth-elt"], ["rt_b_elt", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_err_not_num", sym("fatal")], [sym("extern"), "rt_b_string_ref", sym("gc")], [sym("extern"), "rt_b_vec_ref", sym("gc")], [sym("extern"), "rt_b_nth", sym("nogc")], [sym("test"), sym("rsi"), 7n], [sym("jump-if"), sym("ne"), "rt_err_not_num"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("eq"), "rt_b_string_ref"], [sym("cmp"), sym("rax"), 5n], [sym("jump-if"), sym("ne"), "rt_b_elt.lst"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), -5n]], [sym("and"), sym("rax"), 248n], [sym("cmp"), sym("rax"), 104n], [sym("jump-if"), sym("eq"), "rt_b_vec_ref"], [sym("label"), "rt_b_elt.lst"], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("rdi"), sym("rsi")], [sym("set"), sym("rsi"), sym("rax")], [sym("jump"), "rt_b_nth"]], "nth-elt"], ["rt_prim_oob", null, [[sym("set"), sym("rdi"), [sym("sym"), "rt_msg_oob"]], [sym("tail-call"), "rt_fatal"]], "vec-head"], ["rt_vec_rem_chk", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_rem_slot", sym("gc")], [sym("set"), sym("r8"), [sym("tls"), 16n]], [sym("cmp"), sym("rdi"), sym("r8")], [sym("jump-if"), sym("ult"), "rt_vec_rem_chk.tenured"], [sym("set"), sym("r8"), [sym("tls"), 24n]], [sym("cmp"), sym("rdi"), sym("r8")], [sym("jump-if"), sym("ult"), "rt_vec_rem_chk.done"], [sym("label"), "rt_vec_rem_chk.tenured"], [sym("push"), sym("rdi")], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 8n]], [sym("set"), sym("r8"), [sym("lea"), sym("rdi"), 16n]], [sym("shl"), sym("rcx"), 3n], [sym("add"), sym("rcx"), sym("r8")], [sym("while"), [sym("ult"), sym("r8"), sym("rcx")], [sym("push"), sym("r8")], [sym("push"), sym("rcx")], [sym("set"), sym("rdi"), sym("r8")], [sym("set"), sym("rsi"), [sym("load64"), sym("r8"), 0n]], [sym("call"), "rt_rem_slot"], [sym("pop"), sym("rcx")], [sym("pop"), sym("r8")], [sym("add"), sym("r8"), 8n]], [sym("pop"), sym("rdi")], [sym("label"), "rt_vec_rem_chk.done"], [sym("set"), sym("rax"), [sym("lea"), sym("rdi"), 5n]], [sym("ret")]], "vec-head"], ["rt_b_vec_ref", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_err_vref_bad", sym("gc")], [sym("extern"), "rt_vref_f64s", sym("gc")], [sym("extern"), "rt_vref_i64s", sym("gc")], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 5n], [sym("jump-if"), sym("ne"), "rt_err_vref_bad"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), -5n]], [sym("and"), sym("rax"), 248n], [sym("cmp"), sym("rax"), 104n], [sym("jump-if"), sym("eq"), "rt_b_vec_ref.k104"], [sym("cmp"), sym("rax"), 120n], [sym("jump-if"), sym("eq"), "rt_vref_f64s"], [sym("cmp"), sym("rax"), 152n], [sym("jump-if"), sym("eq"), "rt_vref_i64s"], [sym("jump"), "rt_err_vref_bad"], [sym("label"), "rt_b_vec_ref.k104"], [sym("test"), sym("rsi"), 7n], [sym("jump-if"), sym("ne"), "rt_prim_oob"], [sym("sar"), sym("rsi"), 3n], [sym("set"), sym("rcx"), [sym("load64"), sym("rdi"), 3n]], [sym("if"), [sym("lt"), sym("rsi"), 0n], [sym("then"), [sym("add"), sym("rsi"), sym("rcx")]]], [sym("cmp"), sym("rsi"), 0n], [sym("jump-if"), sym("lt"), "rt_prim_oob"], [sym("cmp"), sym("rsi"), sym("rcx")], [sym("jump-if"), sym("ge"), "rt_prim_oob"], [sym("set"), sym("r8"), [sym("lea"), sym("rdi"), 11n]], [sym("set"), sym("rax"), [sym("load64x"), sym("r8"), sym("rsi")]], [sym("ret")]], "vec-ref"], ["rt_b_vec_len", null, [[sym("result"), sym("rax")], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 5n], [sym("jump-if"), sym("ne"), "rt_prim_oob"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), -5n]], [sym("and"), sym("rax"), 248n], [sym("cmp"), sym("rax"), 104n], [sym("jump-if"), sym("eq"), "rt_b_vec_len.k104"], [sym("cmp"), sym("rax"), 120n], [sym("jump-if"), sym("eq"), "rt_b_vec_len.raws"], [sym("cmp"), sym("rax"), 152n], [sym("jump-if"), sym("ne"), "rt_prim_oob"], [sym("label"), "rt_b_vec_len.raws"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), -5n]], [sym("shr"), sym("rax"), 8n], [sym("sub"), sym("rax"), 8n], [sym("ret")], [sym("label"), "rt_b_vec_len.k104"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), 3n]], [sym("shl"), sym("rax"), 3n], [sym("ret")]], "vec-lenp"], ["rt_b_vecp", null, [[sym("result"), sym("rax")], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 5n], [sym("jump-if"), sym("ne"), "rt_ret_nil"], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), -5n]], [sym("and"), sym("rax"), 248n], [sym("cmp"), sym("rax"), 104n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("cmp"), sym("rax"), 120n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("cmp"), sym("rax"), 152n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "vec-lenp"], ["rt_nsec_env_get", null, [[sym("set"), sym("r8"), [sym("sym-val"), "rt_cli_envp"]], [sym("cmp"), sym("r8"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_env_get.env_none"], [sym("label"), "rt_nsec_env_get.env_next"], [sym("set"), sym("r9"), [sym("load64"), sym("r8"), 0n]], [sym("cmp"), sym("r9"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_env_get.env_none"], [sym("add"), sym("r8"), 8n], [sym("set"), sym("r10"), sym("rdi")], [sym("set"), sym("r11"), sym("rsi")], [sym("label"), "rt_nsec_env_get.env_cmp"], [sym("cmp"), sym("r11"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_env_get.env_hit"], [sym("set"), sym("rax"), [sym("load8"), sym("r9"), 0n]], [sym("set"), sym("rdx"), [sym("load8"), sym("r10"), 0n]], [sym("cmp"), sym("rax"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_nsec_env_get.env_next"], [sym("add"), sym("r9"), 1n], [sym("add"), sym("r10"), 1n], [sym("sub"), sym("r11"), 1n], [sym("jump"), "rt_nsec_env_get.env_cmp"], [sym("label"), "rt_nsec_env_get.env_hit"], [sym("set"), sym("rax"), sym("r9")], [sym("set"), sym("rdx"), 0n], [sym("label"), "rt_nsec_env_get.env_len"], [sym("set"), sym("rcx"), [sym("load8"), sym("r9"), 0n]], [sym("cmp"), sym("rcx"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_env_get.env_done"], [sym("add"), sym("r9"), 1n], [sym("add"), sym("rdx"), 1n], [sym("jump"), "rt_nsec_env_get.env_len"], [sym("label"), "rt_nsec_env_get.env_done"], [sym("ret")], [sym("label"), "rt_nsec_env_get.env_none"], [sym("set"), sym("rax"), 0n], [sym("set"), sym("rdx"), 0n], [sym("ret")]], "nsec-env"], ["rt_nsec_cookie", null, [[sym("extern"), "rt_nsec_env_get", sym("nogc")], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_ck_key"]], [sym("set"), sym("rsi"), 18n], [sym("call"), "rt_nsec_env_get"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_cookie.ck_bad"], [sym("cmp"), sym("rdx"), 16n], [sym("jump-if"), sym("lt"), "rt_nsec_cookie.ck_bad"], [sym("cmp"), sym("rdx"), 256n], [sym("jump-if"), sym("gt"), "rt_nsec_cookie.ck_bad"], [sym("ret")], [sym("label"), "rt_nsec_cookie.ck_bad"], [sym("set"), sym("rax"), 0n], [sym("set"), sym("rdx"), 0n], [sym("ret")]], "nsec-cookie"], ["rt_nsec_cookie_req", null, [[sym("extern"), "rt_nsec_cookie", sym("nogc")], [sym("call"), "rt_nsec_cookie"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_cookie_req.ck_fatal"], [sym("ret")], [sym("label"), "rt_nsec_cookie_req.ck_fatal"], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_msg_ck"]], [sym("jump"), "rt_fatal"]], "nsec-cookie"], ["rt_nsec_bind_addr", null, [[sym("extern"), "rt_nsec_env_get", sym("nogc")], [sym("extern"), "rt_parse_ipv4", sym("nogc")], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_bind_key"]], [sym("set"), sym("rsi"), 16n], [sym("call"), "rt_nsec_env_get"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_bind_addr.ba_def"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), sym("rdx")], [sym("call"), "rt_parse_ipv4"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_nsec_bind_addr.ba_bad"], [sym("ret")], [sym("label"), "rt_nsec_bind_addr.ba_def"], [sym("set"), sym("rax"), 16777343n], [sym("ret")], [sym("label"), "rt_nsec_bind_addr.ba_bad"], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_msg_bind"]], [sym("jump"), "rt_fatal"]], "nsec-cookie"], ["rt_nsec_mac", null, [[sym("extern"), "rt_nsec_cookie", sym("nogc")], [sym("extern"), "rt_nsec_hmac", sym("nogc")], [sym("frame-enter"), 112n], [sym("store64"), sym("rbp"), -96n, sym("rcx")], [sym("set"), sym("rax"), [sym("load64"), sym("rdi"), 0n]], [sym("store64"), sym("rbp"), -80n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rsi"), 0n]], [sym("store64"), sym("rbp"), -72n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rsi"), 8n]], [sym("store64"), sym("rbp"), -64n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rsi"), 16n]], [sym("store64"), sym("rbp"), -56n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rsi"), 24n]], [sym("store64"), sym("rbp"), -48n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rdx"), 0n]], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rdx"), 8n]], [sym("store64"), sym("rbp"), -32n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rdx"), 16n]], [sym("store64"), sym("rbp"), -24n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rdx"), 24n]], [sym("store64"), sym("rbp"), -16n, sym("rax")], [sym("call"), "rt_nsec_cookie"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_mac.mac_f"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), sym("rdx")], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("rcx"), 72n], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -96n]], [sym("call"), "rt_nsec_hmac"], [sym("set"), sym("rax"), 1n], [sym("frame-leave")], [sym("label"), "rt_nsec_mac.mac_f"], [sym("set"), sym("rax"), 0n], [sym("frame-leave")]], "nsec-mac"], ["rt_nsec_server_hs", null, [[sym("extern"), "rt_nsec_cookie", sym("nogc")], [sym("extern"), "rt_write_all", sym("nogc")], [sym("extern"), "rt_nsec_mac", sym("nogc")], [sym("extern"), "rt_nsec_ct_eq", sym("nogc")], [sym("extern"), "rt_hs_rel", sym("nogc")], [sym("frame-enter"), 224n], [sym("store64"), sym("rbp"), -8n, sym("rdi")], [sym("set"), sym("rax"), 5n], [sym("store64"), sym("rbp"), -32n, sym("rax")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -24n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), 1n], [sym("set"), sym("rdx"), 20n], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -32n]], [sym("set"), sym("r8"), 16n], [sym("set"), sym("rax"), 54n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_f"], [sym("call"), "rt_nsec_cookie"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rax"), [sym("sym-val"), "rt_nsec_magic"]], [sym("store64"), sym("rbp"), -80n, sym("rax")], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("rsi"), 32n], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("rax"), 318n], [sym("syscall")], [sym("cmp"), sym("rax"), 32n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("rdx"), 40n], [sym("call"), "rt_write_all"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rdx"), 64n], [sym("set"), sym("r10"), 256n], [sym("set"), sym("r8"), 0n], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_nsec_server_hs.shs_rd"], [sym("set"), sym("rax"), 45n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_nsec_server_hs.shs_rd"], [sym("cmp"), sym("rax"), 64n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_lbl_c"]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -176n]], [sym("call"), "rt_nsec_mac"], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -176n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -112n]], [sym("set"), sym("rdx"), 32n], [sym("call"), "rt_nsec_ct_eq"], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_lbl_s"]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -208n]], [sym("call"), "rt_nsec_mac"], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("call"), "rt_hs_rel"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("r8"), [sym("sym"), "rt_tcp_conn_cnt"]], [sym("set"), sym("rcx"), 1n], [sym("lock-xadd"), sym("r8"), 0n, sym("rcx")], [sym("cmp"), sym("rcx"), 128n], [sym("jump-if"), sym("uge"), "rt_nsec_server_hs.shs_cap"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("rdx"), 32n], [sym("call"), "rt_write_all"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_fd"], [sym("set"), sym("rax"), 30n], [sym("store64"), sym("rbp"), -32n, sym("rax")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -24n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), 1n], [sym("set"), sym("rdx"), 20n], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -32n]], [sym("set"), sym("r8"), 16n], [sym("set"), sym("rax"), 54n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_server_hs.shs_fd"], [sym("set"), sym("rax"), 1n], [sym("frame-leave")], [sym("label"), "rt_nsec_server_hs.shs_cap"], [sym("set"), sym("r8"), [sym("sym"), "rt_tcp_conn_cnt"]], [sym("set"), sym("rcx"), -1n], [sym("lock-xadd"), sym("r8"), 0n, sym("rcx")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("sym"), "rt_nsec_magic"]], [sym("set"), sym("rdx"), 8n], [sym("call"), "rt_write_all"], [sym("jump"), "rt_nsec_server_hs.shs_f"], [sym("label"), "rt_nsec_server_hs.shs_fd"], [sym("set"), sym("r8"), [sym("sym"), "rt_tcp_conn_cnt"]], [sym("set"), sym("rcx"), -1n], [sym("lock-xadd"), sym("r8"), 0n, sym("rcx")], [sym("label"), "rt_nsec_server_hs.shs_f"], [sym("set"), sym("rax"), 0n], [sym("frame-leave")]], "nsec-server-hs"], ["rt_nsec_client_hs", null, [[sym("extern"), "rt_nsec_cookie", sym("nogc")], [sym("extern"), "rt_nsec_mac", sym("nogc")], [sym("extern"), "rt_write_all", sym("nogc")], [sym("extern"), "rt_nsec_ct_eq", sym("nogc")], [sym("frame-enter"), 224n], [sym("store64"), sym("rbp"), -8n, sym("rdi")], [sym("set"), sym("rax"), 5n], [sym("store64"), sym("rbp"), -32n, sym("rax")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -24n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), 1n], [sym("set"), sym("rdx"), 20n], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -32n]], [sym("set"), sym("r8"), 16n], [sym("set"), sym("rax"), 54n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("call"), "rt_nsec_cookie"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("rdx"), 40n], [sym("set"), sym("r10"), 256n], [sym("set"), sym("r8"), 0n], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_nsec_client_hs.chs_rd1"], [sym("set"), sym("rax"), 45n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_nsec_client_hs.chs_rd1"], [sym("cmp"), sym("rax"), 40n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_ng"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -80n]], [sym("set"), sym("rcx"), [sym("sym-val"), "rt_nsec_magic"]], [sym("cmp"), sym("rax"), sym("rcx")], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rsi"), 32n], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("rax"), 318n], [sym("syscall")], [sym("cmp"), sym("rax"), 32n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_lbl_c"]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -112n]], [sym("call"), "rt_nsec_mac"], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rdx"), 64n], [sym("call"), "rt_write_all"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("rdx"), 32n], [sym("set"), sym("r10"), 256n], [sym("set"), sym("r8"), 0n], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_nsec_client_hs.chs_rd2"], [sym("set"), sym("rax"), 45n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_nsec_client_hs.chs_rd2"], [sym("cmp"), sym("rax"), 32n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_r2"], [sym("set"), sym("rdi"), [sym("sym"), "rt_nsec_lbl_s"]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -144n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -176n]], [sym("call"), "rt_nsec_mac"], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -176n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("rdx"), 32n], [sym("call"), "rt_nsec_ct_eq"], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -32n, sym("rax")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -24n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -8n]], [sym("set"), sym("rsi"), 1n], [sym("set"), sym("rdx"), 20n], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -32n]], [sym("set"), sym("r8"), 16n], [sym("set"), sym("rax"), 54n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rax"), 1n], [sym("frame-leave")], [sym("label"), "rt_nsec_client_hs.chs_ng"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_nsec_client_hs.chs_c2"], [sym("jump-if"), sym("gt"), "rt_nsec_client_hs.chs_c4"], [sym("cmp"), sym("rax"), -11n], [sym("jump-if"), sym("eq"), "rt_nsec_client_hs.chs_c3"], [sym("set"), sym("rax"), 5n], [sym("frame-leave")], [sym("label"), "rt_nsec_client_hs.chs_c2"], [sym("set"), sym("rax"), 2n], [sym("frame-leave")], [sym("label"), "rt_nsec_client_hs.chs_c3"], [sym("set"), sym("rax"), 3n], [sym("frame-leave")], [sym("label"), "rt_nsec_client_hs.chs_c4"], [sym("set"), sym("rax"), 4n], [sym("frame-leave")], [sym("label"), "rt_nsec_client_hs.chs_r2"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rax"), 2n], [sym("frame-leave")], [sym("label"), "rt_nsec_client_hs.chs_f"], [sym("set"), sym("rax"), 0n], [sym("frame-leave")]], "nsec-client-hs"], ["rt_hs_reg", null, [[sym("set"), sym("r8"), [sym("sym"), "rt_hs_slots"]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_hs_reg.scan"], [sym("cmp"), sym("r9"), 32n], [sym("jump-if"), sym("ge"), "rt_hs_reg.ev"], [sym("set"), sym("r10"), sym("r9")], [sym("shl"), sym("r10"), 3n], [sym("add"), sym("r10"), sym("r8")], [sym("set"), sym("rax"), [sym("load64"), sym("r10"), 0n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_hs_reg.nx"], [sym("set"), sym("rcx"), [sym("lea"), sym("rdi"), 1n]], [sym("lock-cmpxchg"), sym("r10"), 0n, sym("rcx")], [sym("jump-if"), sym("eq"), "rt_hs_reg.ok"], [sym("label"), "rt_hs_reg.nx"], [sym("add"), sym("r9"), 1n], [sym("jump"), "rt_hs_reg.scan"], [sym("label"), "rt_hs_reg.ok"], [sym("set"), sym("rax"), 1n], [sym("ret")], [sym("label"), "rt_hs_reg.ev"], [sym("set"), sym("r10"), [sym("sym"), "rt_hs_next"]], [sym("set"), sym("rcx"), 1n], [sym("lock-xadd"), sym("r10"), 0n, sym("rcx")], [sym("and"), sym("rcx"), 31n], [sym("set"), sym("r9"), sym("rcx")], [sym("set"), sym("rdx"), 0n], [sym("label"), "rt_hs_reg.evl"], [sym("cmp"), sym("rdx"), 32n], [sym("jump-if"), sym("ge"), "rt_hs_reg.fail"], [sym("set"), sym("r10"), sym("r9")], [sym("shl"), sym("r10"), 3n], [sym("add"), sym("r10"), sym("r8")], [sym("set"), sym("rax"), [sym("load64"), sym("r10"), 0n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_hs_reg"], [sym("set"), sym("rcx"), 1n], [sym("shl"), sym("rcx"), 40n], [sym("cmp"), sym("rax"), sym("rcx")], [sym("jump-if"), sym("uge"), "rt_hs_reg.evn"], [sym("or"), sym("rcx"), sym("rax")], [sym("lock-cmpxchg"), sym("r10"), 0n, sym("rcx")], [sym("jump-if"), sym("ne"), "rt_hs_reg.evr"], [sym("push"), sym("rdi")], [sym("push"), sym("rdx")], [sym("set"), sym("rdi"), sym("rax")], [sym("sub"), sym("rdi"), 1n], [sym("set"), sym("rsi"), 2n], [sym("set"), sym("rax"), 48n], [sym("syscall")], [sym("pop"), sym("rdx")], [sym("pop"), sym("rdi")], [sym("set"), sym("rax"), [sym("load64"), sym("r10"), 0n]], [sym("set"), sym("rcx"), sym("rax")], [sym("set"), sym("rsi"), 1n], [sym("shl"), sym("rsi"), 40n], [sym("add"), sym("rcx"), sym("rsi")], [sym("lock-cmpxchg"), sym("r10"), 0n, sym("rcx")], [sym("set"), sym("r9"), 100000n], [sym("label"), "rt_hs_reg.wt"], [sym("set"), sym("rax"), [sym("load64"), sym("r10"), 0n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_hs_reg.fr"], [sym("set"), sym("rax"), 24n], [sym("syscall")], [sym("sub"), sym("r9"), 1n], [sym("jump-if"), sym("ne"), "rt_hs_reg.wt"], [sym("label"), "rt_hs_reg.fail"], [sym("set"), sym("rax"), 0n], [sym("ret")], [sym("label"), "rt_hs_reg.fr"], [sym("set"), sym("rcx"), [sym("lea"), sym("rdi"), 1n]], [sym("set"), sym("rax"), 0n], [sym("lock-cmpxchg"), sym("r10"), 0n, sym("rcx")], [sym("jump-if"), sym("ne"), "rt_hs_reg"], [sym("set"), sym("rax"), 1n], [sym("ret")], [sym("label"), "rt_hs_reg.evr"], [sym("add"), sym("rdx"), 1n], [sym("jump"), "rt_hs_reg.evl"], [sym("label"), "rt_hs_reg.evn"], [sym("add"), sym("r9"), 1n], [sym("and"), sym("r9"), 31n], [sym("add"), sym("rdx"), 1n], [sym("jump"), "rt_hs_reg.evl"]], "hs-slots"], ["rt_hs_rel", null, [[sym("set"), sym("r8"), [sym("sym"), "rt_hs_slots"]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_hs_rel.s"], [sym("cmp"), sym("r9"), 32n], [sym("jump-if"), sym("ge"), "rt_hs_rel.nf"], [sym("set"), sym("r10"), sym("r9")], [sym("shl"), sym("r10"), 3n], [sym("add"), sym("r10"), sym("r8")], [sym("set"), sym("rax"), [sym("load64"), sym("r10"), 0n]], [sym("label"), "rt_hs_rel.ex"], [sym("set"), sym("rcx"), [sym("lea"), sym("rdi"), 1n]], [sym("cmp"), sym("rax"), sym("rcx")], [sym("jump-if"), sym("eq"), "rt_hs_rel.hs"], [sym("set"), sym("rdx"), 1n], [sym("shl"), sym("rdx"), 40n], [sym("or"), sym("rdx"), sym("rcx")], [sym("cmp"), sym("rax"), sym("rdx")], [sym("jump-if"), sym("eq"), "rt_hs_rel.ev"], [sym("set"), sym("rdx"), 1n], [sym("shl"), sym("rdx"), 41n], [sym("or"), sym("rdx"), sym("rcx")], [sym("cmp"), sym("rax"), sym("rdx")], [sym("jump-if"), sym("eq"), "rt_hs_rel.dn"], [sym("add"), sym("r9"), 1n], [sym("jump"), "rt_hs_rel.s"], [sym("label"), "rt_hs_rel.hs"], [sym("set"), sym("rdx"), 0n], [sym("lock-cmpxchg"), sym("r10"), 0n, sym("rdx")], [sym("jump-if"), sym("ne"), "rt_hs_rel.ex"], [sym("set"), sym("rax"), 1n], [sym("ret")], [sym("label"), "rt_hs_rel.ev"], [sym("set"), sym("rax"), 24n], [sym("syscall")], [sym("set"), sym("rax"), [sym("load64"), sym("r10"), 0n]], [sym("jump"), "rt_hs_rel.ex"], [sym("label"), "rt_hs_rel.dn"], [sym("set"), sym("rdx"), 0n], [sym("lock-xchg"), sym("r10"), 0n, sym("rdx")], [sym("label"), "rt_hs_rel.nf"], [sym("set"), sym("rax"), 0n], [sym("ret")]], "hs-rel"], ["rt_os_notstr", null, [[sym("result"), sym("rax")], [sym("set"), sym("rdi"), [sym("sym"), "rt_msg_not_str"]], [sym("jump"), "rt_fatal"]], "os-cold"], ["rt_b_sys_argv", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_str_from_cstr", sym("gc")], [sym("set"), sym("rcx"), 1n], [sym("call"), "rt_sb_chk_cap"], [sym("prologue"), 4n, 24n], [sym("set"), sym("rcx"), [sym("sym-val"), "rt_cli_argc"]], [sym("sub"), sym("rcx"), 1n], [sym("store64"), sym("rbp"), -48n, sym("rcx")], [sym("label"), "rt_b_sys_argv.loop"], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -48n]], [sym("cmp"), sym("rcx"), 0n], [sym("jump-if"), sym("lt"), "rt_b_sys_argv.done"], [sym("set"), sym("r9"), [sym("sym-val"), "rt_cli_argv"]], [sym("set"), sym("rdi"), [sym("load64x"), sym("r9"), sym("rcx")]], [sym("call"), "rt_str_from_cstr"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("call"), "rt_b_cons"], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -48n]], [sym("sub"), sym("rcx"), 1n], [sym("store64"), sym("rbp"), -48n, sym("rcx")], [sym("jump"), "rt_b_sys_argv.loop"], [sym("label"), "rt_b_sys_argv.done"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -40n]], [sym("epilogue")]], "os-cold"], ["rt_b_sys_stat", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_check_no_nul", sym("nogc")], [sym("extern"), "rt_i64_to_val", sym("gc")], [sym("set"), sym("rcx"), 2n], [sym("call"), "rt_sb_chk_cap"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("prologue"), 4n, 168n], [sym("call"), "rt_check_no_nul"], [sym("set"), sym("rdi"), [sym("lea"), sym("rdi"), 14n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -208n]], [sym("set"), sym("rax"), 4n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ge"), "rt_b_sys_stat.ok"], [sym("cmp"), sym("rax"), -2n], [sym("jump-if"), sym("eq"), "rt_b_sys_stat.nil"], [sym("cmp"), sym("rax"), -20n], [sym("jump-if"), sym("eq"), "rt_b_sys_stat.nil"], [sym("cmp"), sym("rax"), -36n], [sym("jump-if"), sym("eq"), "rt_b_sys_stat.nil"], [sym("jump"), "rt_io_err"], [sym("label"), "rt_b_sys_stat.ok"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -184n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rcx"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rdx"), sym("rcx")], [sym("and"), sym("rdx"), 61440n], [sym("set"), sym("rdi"), 7n], [sym("cmp"), sym("rdx"), 16384n], [sym("jump-if"), sym("ne"), "rt_b_sys_stat.notdir"], [sym("set"), sym("rdi"), [sym("sym-val"), "rt_val_t"]], [sym("label"), "rt_b_sys_stat.notdir"], [sym("set"), sym("rsi"), 7n], [sym("call"), "rt_b_cons"], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -184n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("shl"), sym("rdi"), 3n], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("call"), "rt_b_cons"], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -120n]], [sym("call"), "rt_i64_to_val"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("call"), "rt_b_cons"], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -160n]], [sym("call"), "rt_i64_to_val"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("call"), "rt_b_cons"], [sym("epilogue")], [sym("label"), "rt_b_sys_stat.nil"], [sym("set"), sym("rax"), 7n], [sym("epilogue")]], "os-cold"], ["rt_b_sys_mkdir", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_check_no_nul", sym("nogc")], [sym("set"), sym("rcx"), 4n], [sym("call"), "rt_sb_chk_cap"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("call"), "rt_check_no_nul"], [sym("set"), sym("rdi"), [sym("lea"), sym("rdi"), 14n]], [sym("set"), sym("rsi"), 493n], [sym("set"), sym("rax"), 83n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("cmp"), sym("rax"), -17n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "os-cold"], ["rt_b_sys_rename", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_check_no_nul", sym("nogc")], [sym("set"), sym("rcx"), 4n], [sym("call"), "rt_sb_chk_cap"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("set"), sym("rax"), sym("rsi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("call"), "rt_check_no_nul"], [sym("push"), sym("rdi")], [sym("set"), sym("rdi"), sym("rsi")], [sym("call"), "rt_check_no_nul"], [sym("pop"), sym("rdi")], [sym("set"), sym("rdi"), [sym("lea"), sym("rdi"), 14n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rsi"), 14n]], [sym("set"), sym("rax"), 82n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "os-cold"], ["rt_b_sys_unlink", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_check_no_nul", sym("nogc")], [sym("set"), sym("rcx"), 4n], [sym("call"), "rt_sb_chk_cap"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("call"), "rt_check_no_nul"], [sym("set"), sym("rdi"), [sym("lea"), sym("rdi"), 14n]], [sym("set"), sym("rax"), 87n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_ret_t"], [sym("jump"), "rt_ret_nil"]], "os-cold"], ["rt_b_sys_time_ns", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_u64_to_val", sym("gc")], [sym("set"), sym("rcx"), 1n], [sym("call"), "rt_sb_chk_cap"], [sym("prologue"), 3n, 16n], [sym("set"), sym("rdi"), 1n], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -48n]], [sym("set"), sym("rax"), 228n], [sym("syscall")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -48n]], [sym("set"), sym("rcx"), 1000000000n], [sym("mul"), sym("rdi"), sym("rcx")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -40n]], [sym("add"), sym("rdi"), sym("rdx")], [sym("call"), "rt_u64_to_val"], [sym("epilogue")]], "os-cold"], ["rt_b_sys_readdir", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_check_no_nul", sym("nogc")], [sym("extern"), "rt_str_from_cstr", sym("gc")], [sym("set"), sym("rcx"), 2n], [sym("call"), "rt_sb_chk_cap"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("prologue"), 4n, 4120n], [sym("call"), "rt_check_no_nul"], [sym("set"), sym("rdi"), [sym("lea"), sym("rdi"), 14n]], [sym("set"), sym("rsi"), 589824n], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("rax"), 2n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_b_sys_readdir.fail"], [sym("store64"), sym("rbp"), -48n, sym("rax")], [sym("set"), sym("r8"), sym("rax")], [sym("add"), sym("r8"), 1n], [sym("tls-store"), 65520n, sym("r8")], [sym("label"), "rt_b_sys_readdir.outer"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -48n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -4160n]], [sym("set"), sym("rdx"), 4096n], [sym("set"), sym("rax"), 217n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_readdir.close"], [sym("store64"), sym("rbp"), -56n, sym("rax")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -64n, sym("rax")], [sym("label"), "rt_b_sys_readdir.inner"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -64n]], [sym("set"), sym("r9"), [sym("load64"), sym("rbp"), -56n]], [sym("cmp"), sym("r8"), sym("r9")], [sym("jump-if"), sym("ge"), "rt_b_sys_readdir.outer"], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -4160n]], [sym("add"), sym("r10"), sym("r8")], [sym("set"), sym("rcx"), [sym("load8"), sym("r10"), 16n]], [sym("set"), sym("rdx"), [sym("load8"), sym("r10"), 17n]], [sym("shl"), sym("rdx"), 8n], [sym("or"), sym("rcx"), sym("rdx")], [sym("cmp"), sym("rcx"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_readdir.outer"], [sym("add"), sym("r8"), sym("rcx")], [sym("store64"), sym("rbp"), -64n, sym("r8")], [sym("set"), sym("rdi"), [sym("lea"), sym("r10"), 19n]], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("cmp"), sym("rax"), 46n], [sym("jump-if"), sym("ne"), "rt_b_sys_readdir.add"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 1n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_readdir.inner"], [sym("cmp"), sym("rax"), 46n], [sym("jump-if"), sym("ne"), "rt_b_sys_readdir.add"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 2n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_readdir.inner"], [sym("label"), "rt_b_sys_readdir.add"], [sym("call"), "rt_str_from_cstr"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("call"), "rt_b_cons"], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("jump"), "rt_b_sys_readdir.inner"], [sym("label"), "rt_b_sys_readdir.close"], [sym("set"), sym("r8"), 0n], [sym("tls-store"), 65520n, sym("r8")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -48n]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -40n]], [sym("epilogue")], [sym("label"), "rt_b_sys_readdir.fail"], [sym("set"), sym("rax"), 7n], [sym("epilogue")]], "os-cold"], ["rt_os_close_gt2", null, [[sym("result"), sym("rax")], [sym("cmp"), sym("rdi"), 2n], [sym("jump-if"), sym("le"), "rt_os_close_gt2.ret"], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_os_close_gt2.ret"], [sym("ret")]], "os-cold"], ["rt_os_mmap_buf", null, [[sym("result"), sym("rax")], [sym("set"), sym("rsi"), sym("rdi")], [sym("set"), sym("rdi"), 0n], [sym("set"), sym("rdx"), 3n], [sym("set"), sym("r10"), 34n], [sym("set"), sym("r8"), -1n], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rax"), 9n], [sym("syscall")], [sym("ret")]], "os-cold"], ["rt_os_grow_buf", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_memcpy_fast", sym("nogc")], [sym("prologue"), 3n, 48n], [sym("store64"), sym("rbp"), -40n, sym("rdi")], [sym("store64"), sym("rbp"), -48n, sym("rsi")], [sym("store64"), sym("rbp"), -56n, sym("rdx")], [sym("shl"), sym("rdx"), 1n], [sym("store64"), sym("rbp"), -72n, sym("rdx")], [sym("set"), sym("rdi"), sym("rdx")], [sym("cmp"), sym("rdi"), 0n], [sym("jump-if"), sym("le"), "rt_os_grow_buf.fail"], [sym("set"), sym("rax"), [sym("tls"), 320n]], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_grow_buf.sbok"], [sym("set"), sym("r10"), sym("r12")], [sym("set"), sym("r11"), [sym("tls"), 408n]], [sym("sub"), sym("r10"), sym("r11")], [sym("set"), sym("r11"), [sym("tls"), 336n]], [sym("cmp"), sym("r10"), sym("r11")], [sym("jump-if"), sym("ugt"), "rt_os_grow_buf.sbfail"], [sym("sub"), sym("r11"), sym("r10")], [sym("cmp"), sym("rdi"), sym("r11")], [sym("jump-if"), sym("ugt"), "rt_os_grow_buf.sbfail"], [sym("cmp"), sym("rcx"), sym("r11")], [sym("jump-if"), sym("ugt"), "rt_os_grow_buf.sbfail"], [sym("set"), sym("rax"), sym("rdi")], [sym("add"), sym("rax"), sym("rcx")], [sym("cmp"), sym("rax"), sym("r11")], [sym("jump-if"), sym("ugt"), "rt_os_grow_buf.sbfail"], [sym("label"), "rt_os_grow_buf.sbok"], [sym("set"), sym("rsi"), sym("rdi")], [sym("set"), sym("rax"), 9n], [sym("set"), sym("rdi"), 0n], [sym("set"), sym("rdx"), 3n], [sym("set"), sym("r10"), 34n], [sym("set"), sym("r8"), -1n], [sym("set"), sym("r9"), 0n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("gt"), "rt_os_grow_buf.ok"], [sym("label"), "rt_os_grow_buf.fail"], [sym("set"), sym("rax"), -1n], [sym("epilogue")], [sym("label"), "rt_os_grow_buf.sbfail"], [sym("set"), sym("rax"), -2n], [sym("epilogue")], [sym("label"), "rt_os_grow_buf.ok"], [sym("store64"), sym("rbp"), -64n, sym("rax")], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -48n]], [sym("call"), "rt_memcpy_fast"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -56n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -64n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -72n]], [sym("epilogue")]], "os-cold"], ["rt_sexec_try_pfx", null, [[sym("result"), sym("rax")], [sym("set"), sym("r8"), sym("rdx")], [sym("set"), sym("r9"), sym("rdi")], [sym("label"), "rt_sexec_try_pfx.l1"], [sym("set"), sym("rax"), [sym("load8"), sym("r9"), 0n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_sexec_try_pfx.l2"], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r9"), 1n], [sym("add"), sym("r8"), 1n], [sym("jump"), "rt_sexec_try_pfx.l1"], [sym("label"), "rt_sexec_try_pfx.l2"], [sym("set"), sym("rax"), [sym("load8"), sym("rsi"), 0n]], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_sexec_try_pfx.go"], [sym("add"), sym("rsi"), 1n], [sym("add"), sym("r8"), 1n], [sym("jump"), "rt_sexec_try_pfx.l2"], [sym("label"), "rt_sexec_try_pfx.go"], [sym("set"), sym("rdi"), sym("rdx")], [sym("set"), sym("rsi"), sym("rcx")], [sym("set"), sym("rdx"), [sym("sym-val"), "rt_cli_envp"]], [sym("set"), sym("rax"), 59n], [sym("syscall")], [sym("ret")]], "os-cold"], ["rt_b_sys_exec", null, [[sym("result"), sym("rax")], [sym("may-gc")], [sym("extern"), "rt_sb_chk_cap", sym("nogc")], [sym("extern"), "rt_check_no_nul", sym("nogc")], [sym("extern"), "rt_os_close_gt2", sym("nogc")], [sym("extern"), "rt_sexec_try_pfx", sym("nogc")], [sym("extern"), "rt_os_mmap_buf", sym("nogc")], [sym("extern"), "rt_os_grow_buf", sym("nogc")], [sym("extern"), "rt_str_from_buf", sym("gc")], [sym("set"), sym("rcx"), 8n], [sym("call"), "rt_sb_chk_cap"], [sym("set"), sym("rax"), sym("rsi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_err_pair"], [sym("prologue"), 6n, 2712n], [sym("store64"), sym("rbp"), -40n, sym("rsi")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -2768n]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_b_sys_exec.avloop"], [sym("set"), sym("rax"), sym("rdi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_b_sys_exec.avend"], [sym("cmp"), sym("r9"), 256n], [sym("jump-if"), sym("ge"), "rt_prim_oob"], [sym("set"), sym("r10"), [sym("load64"), sym("rdi"), 7n]], [sym("set"), sym("rax"), sym("r10")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("push"), sym("rdi")], [sym("push"), sym("r8")], [sym("push"), sym("r9")], [sym("set"), sym("rdi"), sym("r10")], [sym("call"), "rt_check_no_nul"], [sym("pop"), sym("r9")], [sym("pop"), sym("r8")], [sym("pop"), sym("rdi")], [sym("set"), sym("r10"), [sym("lea"), sym("r10"), 14n]], [sym("store64x"), sym("r8"), sym("r9"), sym("r10")], [sym("add"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load64"), sym("rdi"), 15n]], [sym("jump"), "rt_b_sys_exec.avloop"], [sym("label"), "rt_b_sys_exec.avend"], [sym("cmp"), sym("rdi"), 7n], [sym("jump-if"), sym("ne"), "rt_err_pair"], [sym("set"), sym("r10"), 0n], [sym("store64x"), sym("r8"), sym("r9"), sym("r10")], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("rsi"), 524288n], [sym("set"), sym("rax"), 293n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_io_err"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("rsi"), 524288n], [sym("set"), sym("rax"), 293n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_b_sys_exec.err_p1"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("rsi"), 524288n], [sym("set"), sym("rax"), 293n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_b_sys_exec.err_p2"], [sym("set"), sym("rax"), 57n], [sym("syscall")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_b_sys_exec.err_p3"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_b_sys_exec.parent"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rsi"), 0n], [sym("set"), sym("rax"), 33n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rsi"), 1n], [sym("set"), sym("rax"), 33n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rsi"), 2n], [sym("set"), sym("rax"), 33n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("call"), "rt_os_close_gt2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("call"), "rt_os_close_gt2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("call"), "rt_os_close_gt2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("call"), "rt_os_close_gt2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("call"), "rt_os_close_gt2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("call"), "rt_os_close_gt2"], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -216n, sym("rax")], [sym("store64"), sym("rbp"), -208n, sym("rax")], [sym("store64"), sym("rbp"), -200n, sym("rax")], [sym("store64"), sym("rbp"), -192n, sym("rax")], [sym("set"), sym("rdi"), 13n], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -216n]], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("r10"), 8n], [sym("set"), sym("rax"), 13n], [sym("syscall")], [sym("set"), sym("rdi"), 25n], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -216n]], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("r10"), 8n], [sym("set"), sym("rax"), 13n], [sym("syscall")], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -2768n]], [sym("set"), sym("r9"), 0n], [sym("label"), "rt_b_sys_exec.slash"], [sym("set"), sym("rax"), [sym("load8x"), sym("r8"), sym("r9")]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.path"], [sym("cmp"), sym("rax"), 47n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.verbatim"], [sym("add"), sym("r9"), 1n], [sym("cmp"), sym("r9"), 480n], [sym("jump-if"), sym("gt"), "rt_b_sys_exec.cdie"], [sym("jump"), "rt_b_sys_exec.slash"], [sym("label"), "rt_b_sys_exec.verbatim"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -2768n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -2768n]], [sym("set"), sym("rdx"), [sym("sym-val"), "rt_cli_envp"]], [sym("set"), sym("rax"), 59n], [sym("syscall")], [sym("jump"), "rt_b_sys_exec.cdie"], [sym("label"), "rt_b_sys_exec.path"], [sym("cmp"), sym("r9"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.cdie"], [sym("set"), sym("rdi"), [sym("sym"), "rt_cstr_pfx_usrbin"]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -2768n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -696n]], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -2768n]], [sym("call"), "rt_sexec_try_pfx"], [sym("set"), sym("rdi"), [sym("sym"), "rt_cstr_pfx_bin"]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -2768n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -696n]], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -2768n]], [sym("call"), "rt_sexec_try_pfx"], [sym("set"), sym("rdi"), [sym("sym"), "rt_cstr_pfx_usrlocbin"]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -2768n]], [sym("set"), sym("rdx"), [sym("lea"), sym("rbp"), -696n]], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -2768n]], [sym("call"), "rt_sexec_try_pfx"], [sym("label"), "rt_b_sys_exec.cdie"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -2768n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_b_sys_exec.nl"], [sym("set"), sym("rax"), [sym("load8x"), sym("r8"), sym("r9")]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.nl_done"], [sym("cmp"), sym("rax"), 47n], [sym("jump-if"), sym("ne"), "rt_b_sys_exec.nlc"], [sym("set"), sym("r10"), 1n], [sym("label"), "rt_b_sys_exec.nlc"], [sym("add"), sym("r9"), 1n], [sym("jump"), "rt_b_sys_exec.nl"], [sym("label"), "rt_b_sys_exec.nl_done"], [sym("set"), sym("rdi"), 2n], [sym("set"), sym("rsi"), [sym("sym"), "rt_msg_sexec_pre"]], [sym("set"), sym("rdx"), 26n], [sym("set"), sym("rax"), 1n], [sym("syscall")], [sym("set"), sym("rdi"), 2n], [sym("set"), sym("rsi"), sym("r8")], [sym("set"), sym("rdx"), sym("r9")], [sym("set"), sym("rax"), 1n], [sym("syscall")], [sym("cmp"), sym("r10"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.hint"], [sym("set"), sym("rsi"), [sym("sym"), "rt_msg_sexec_post2"]], [sym("set"), sym("rdx"), 2n], [sym("jump"), "rt_b_sys_exec.dgw"], [sym("label"), "rt_b_sys_exec.hint"], [sym("set"), sym("rsi"), [sym("sym"), "rt_msg_sexec_post"]], [sym("set"), sym("rdx"), 89n], [sym("label"), "rt_b_sys_exec.dgw"], [sym("set"), sym("rdi"), 2n], [sym("set"), sym("rax"), 1n], [sym("syscall")], [sym("set"), sym("rdi"), 127n], [sym("set"), sym("rax"), 231n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.err_p3"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.err_p2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.err_p1"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("jump"), "rt_io_err"], [sym("label"), "rt_b_sys_exec.parent"], [sym("store64"), sym("rbp"), -88n, sym("rax")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("r9"), [sym("load64"), sym("r8"), 6n]], [sym("store64"), sym("rbp"), -248n, sym("r9")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -240n, sym("rax")], [sym("cmp"), sym("r9"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.in_empty"], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r11"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r10"), sym("r11")]], [sym("set"), sym("rsi"), 4n], [sym("set"), sym("rdx"), 2048n], [sym("set"), sym("rax"), 72n], [sym("syscall")], [sym("set"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -232n, sym("rax")], [sym("jump"), "rt_b_sys_exec.alloc_io"], [sym("label"), "rt_b_sys_exec.in_empty"], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r11"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r10"), sym("r11")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -232n, sym("rax")], [sym("label"), "rt_b_sys_exec.alloc_io"], [sym("set"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -152n, sym("rax")], [sym("store64"), sym("rbp"), -160n, sym("rax")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -104n, sym("rax")], [sym("store64"), sym("rbp"), -112n, sym("rax")], [sym("store64"), sym("rbp"), -120n, sym("rax")], [sym("store64"), sym("rbp"), -128n, sym("rax")], [sym("store64"), sym("rbp"), -136n, sym("rax")], [sym("store64"), sym("rbp"), -144n, sym("rax")], [sym("set"), sym("rdi"), 65536n], [sym("call"), "rt_os_mmap_buf"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.alloc_err"], [sym("store64"), sym("rbp"), -104n, sym("rax")], [sym("set"), sym("rax"), 65536n], [sym("store64"), sym("rbp"), -120n, sym("rax")], [sym("set"), sym("rdi"), 65536n], [sym("call"), "rt_os_mmap_buf"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.alloc_err"], [sym("store64"), sym("rbp"), -128n, sym("rax")], [sym("set"), sym("rax"), 65536n], [sym("store64"), sym("rbp"), -144n, sym("rax")], [sym("jump"), "rt_b_sys_exec.poll"], [sym("label"), "rt_b_sys_exec.alloc_err"], [sym("set"), sym("rax"), -1n], [sym("jump"), "rt_b_sys_exec.grow_err"], [sym("label"), "rt_b_sys_exec.poll"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -152n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -160n]], [sym("or"), sym("rax"), sym("rcx")], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -232n]], [sym("or"), sym("rax"), sym("rcx")], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.wait"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -224n]], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -152n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.p0_cl"], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rax"), [sym("load32x"), sym("r10"), sym("r9")]], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rax"), 1n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("jump"), "rt_b_sys_exec.p1_set"], [sym("label"), "rt_b_sys_exec.p0_cl"], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rax"), -1n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rax"), 0n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("label"), "rt_b_sys_exec.p1_set"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -160n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.p1_cl"], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rax"), [sym("load32x"), sym("r10"), sym("r9")]], [sym("set"), sym("r9"), 2n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("set"), sym("r9"), 3n], [sym("set"), sym("rax"), 1n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("jump"), "rt_b_sys_exec.p2_set"], [sym("label"), "rt_b_sys_exec.p1_cl"], [sym("set"), sym("r9"), 2n], [sym("set"), sym("rax"), -1n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("set"), sym("r9"), 3n], [sym("set"), sym("rax"), 0n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("label"), "rt_b_sys_exec.p2_set"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -232n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.p2_cl"], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rax"), [sym("load32x"), sym("r10"), sym("r9")]], [sym("set"), sym("r9"), 4n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("set"), sym("r9"), 5n], [sym("set"), sym("rax"), 4n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("jump"), "rt_b_sys_exec.dopoll"], [sym("label"), "rt_b_sys_exec.p2_cl"], [sym("set"), sym("r9"), 4n], [sym("set"), sym("rax"), -1n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("set"), sym("r9"), 5n], [sym("set"), sym("rax"), 0n], [sym("store32x"), sym("r8"), sym("r9"), sym("rax")], [sym("label"), "rt_b_sys_exec.dopoll"], [sym("set"), sym("rdi"), [sym("lea"), sym("rbp"), -224n]], [sym("set"), sym("rsi"), 3n], [sym("set"), sym("rdx"), -1n], [sym("set"), sym("rax"), 7n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.poll"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_b_sys_exec.pabort"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -232n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.chk_out"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -224n]], [sym("set"), sym("r9"), 5n], [sym("set"), sym("rax"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("shr"), sym("rax"), 16n], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.chk_out"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -248n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -240n]], [sym("sub"), sym("rdx"), sym("rcx")], [sym("cmp"), sym("rdx"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.cl_in"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rsi"), 14n]], [sym("add"), sym("rsi"), sym("rcx")], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r11"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r10"), sym("r11")]], [sym("set"), sym("rax"), 1n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.chk_out"], [sym("cmp"), sym("rax"), -11n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.chk_out"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.cl_in"], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -240n]], [sym("add"), sym("rcx"), sym("rax")], [sym("store64"), sym("rbp"), -240n, sym("rcx")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -248n]], [sym("cmp"), sym("rcx"), sym("rdx")], [sym("jump-if"), sym("ult"), "rt_b_sys_exec.chk_out"], [sym("label"), "rt_b_sys_exec.cl_in"], [sym("set"), sym("r10"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r11"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r10"), sym("r11")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -232n, sym("rax")], [sym("label"), "rt_b_sys_exec.chk_out"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -152n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.chk_err"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -224n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rax"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("shr"), sym("rax"), 16n], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.chk_err"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -112n]], [sym("add"), sym("r8"), 4096n], [sym("set"), sym("r9"), [sym("load64"), sym("rbp"), -120n]], [sym("cmp"), sym("r8"), sym("r9")], [sym("jump-if"), sym("ule"), "rt_b_sys_exec.rd_out"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -104n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -112n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -120n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -144n]], [sym("call"), "rt_os_grow_buf"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.grow_err"], [sym("store64"), sym("rbp"), -104n, sym("rax")], [sym("store64"), sym("rbp"), -120n, sym("rdx")], [sym("label"), "rt_b_sys_exec.rd_out"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -104n]], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -112n]], [sym("add"), sym("rsi"), sym("r8")], [sym("set"), sym("rdx"), 4096n], [sym("set"), sym("rax"), 0n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.chk_err"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.cl_out"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -112n]], [sym("add"), sym("r8"), sym("rax")], [sym("store64"), sym("rbp"), -112n, sym("r8")], [sym("jump"), "rt_b_sys_exec.chk_err"], [sym("label"), "rt_b_sys_exec.cl_out"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -152n, sym("rax")], [sym("label"), "rt_b_sys_exec.chk_err"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -160n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.poll"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -224n]], [sym("set"), sym("r9"), 3n], [sym("set"), sym("rax"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("shr"), sym("rax"), 16n], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.poll"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -136n]], [sym("add"), sym("r8"), 4096n], [sym("set"), sym("r9"), [sym("load64"), sym("rbp"), -144n]], [sym("cmp"), sym("r8"), sym("r9")], [sym("jump-if"), sym("ule"), "rt_b_sys_exec.rd_err"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -128n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -136n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -144n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -120n]], [sym("call"), "rt_os_grow_buf"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.grow_err"], [sym("store64"), sym("rbp"), -128n, sym("rax")], [sym("store64"), sym("rbp"), -144n, sym("rdx")], [sym("label"), "rt_b_sys_exec.rd_err"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -128n]], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -136n]], [sym("add"), sym("rsi"), sym("r8")], [sym("set"), sym("rdx"), 4096n], [sym("set"), sym("rax"), 0n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.poll"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_sys_exec.cl_err"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -136n]], [sym("add"), sym("r8"), sym("rax")], [sym("store64"), sym("rbp"), -136n, sym("r8")], [sym("jump"), "rt_b_sys_exec.poll"], [sym("label"), "rt_b_sys_exec.cl_err"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -160n, sym("rax")], [sym("jump"), "rt_b_sys_exec.poll"], [sym("label"), "rt_b_sys_exec.grow_err"], [sym("store64"), sym("rbp"), -168n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -232n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.c1"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.c1"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -152n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.c2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.c2"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -160n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.kill"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.kill"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -88n]], [sym("set"), sym("rsi"), 9n], [sym("set"), sym("rax"), 62n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.w4"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -88n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -96n]], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("r10"), 0n], [sym("set"), sym("rax"), 61n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.w4"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -104n]], [sym("cmp"), sym("rdi"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.u1"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -120n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.u1"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -128n]], [sym("cmp"), sym("rdi"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.u2"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -144n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.u2"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -168n]], [sym("cmp"), sym("rax"), -2n], [sym("jump-if"), sym("eq"), "rt_sandbox_mem_err"], [sym("jump"), "rt_io_err"], [sym("label"), "rt_b_sys_exec.pabort"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -232n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.pa0"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -64n]], [sym("set"), sym("r9"), 1n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.pa0"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -152n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.pa2"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -72n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.pa2"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -160n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.wait"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -80n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rdi"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.wait"], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -96n, sym("rax")], [sym("label"), "rt_b_sys_exec.sexec_w4"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -88n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -96n]], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("r10"), 0n], [sym("set"), sym("rax"), 61n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.sexec_w4"], [sym("set"), sym("r8"), [sym("lea"), sym("rbp"), -96n]], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rax"), [sym("load32x"), sym("r8"), sym("r9")]], [sym("set"), sym("rcx"), sym("rax")], [sym("and"), sym("rcx"), 127n], [sym("cmp"), sym("rcx"), 0n], [sym("jump-if"), sym("ne"), "rt_b_sys_exec.sig"], [sym("shr"), sym("rax"), 8n], [sym("and"), sym("rax"), 255n], [sym("jump"), "rt_b_sys_exec.rcok"], [sym("label"), "rt_b_sys_exec.sig"], [sym("set"), sym("rax"), sym("rcx")], [sym("neg"), sym("rax")], [sym("label"), "rt_b_sys_exec.rcok"], [sym("store64"), sym("rbp"), -168n, sym("rax")], [sym("set"), sym("rax"), [sym("tls"), 504n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("eq"), "rt_b_sys_exec.stkok"], [sym("add"), sym("rax"), 512n], [sym("cmp"), sym("rsp"), sym("rax")], [sym("jump-if"), sym("ule"), "rt_b_sys_exec.fin_stk"], [sym("label"), "rt_b_sys_exec.stkok"], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -112n]], [sym("cmp"), sym("r8"), 536870880n], [sym("jump-if"), sym("ugt"), "rt_b_sys_exec.fin_oob"], [sym("set"), sym("r9"), [sym("load64"), sym("rbp"), -136n]], [sym("cmp"), sym("r9"), 536870880n], [sym("jump-if"), sym("ugt"), "rt_b_sys_exec.fin_oob"], [sym("set"), sym("rax"), [sym("tls"), 320n]], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_b_sys_exec.mkstrs"], [sym("add"), sym("r8"), sym("r9")], [sym("add"), sym("r8"), 256n], [sym("set"), sym("r10"), sym("r12")], [sym("set"), sym("r11"), [sym("tls"), 408n]], [sym("sub"), sym("r10"), sym("r11")], [sym("set"), sym("r11"), [sym("tls"), 336n]], [sym("cmp"), sym("r10"), sym("r11")], [sym("jump-if"), sym("ugt"), "rt_b_sys_exec.fin_oom"], [sym("sub"), sym("r11"), sym("r10")], [sym("cmp"), sym("r8"), sym("r11")], [sym("jump-if"), sym("ule"), "rt_b_sys_exec.mkstrs"], [sym("label"), "rt_b_sys_exec.fin_oom"], [sym("set"), sym("r8"), [sym("sym"), "rt_sandbox_mem_err"]], [sym("jump"), "rt_b_sys_exec.fin_unmap"], [sym("label"), "rt_b_sys_exec.fin_stk"], [sym("set"), sym("r8"), [sym("sym"), "rt_sb_stack_err"]], [sym("jump"), "rt_b_sys_exec.fin_unmap"], [sym("label"), "rt_b_sys_exec.fin_oob"], [sym("set"), sym("r8"), [sym("sym"), "rt_prim_oob"]], [sym("label"), "rt_b_sys_exec.fin_unmap"], [sym("store64"), sym("rbp"), -168n, sym("r8")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -104n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -120n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -128n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -144n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("set"), sym("r11"), [sym("load64"), sym("rbp"), -168n]], [sym("jump-r"), sym("r11"), sym("fatal")], [sym("label"), "rt_b_sys_exec.mkstrs"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -136n]], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("ne"), "rt_b_sys_exec.m_out"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -128n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -144n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -128n, sym("rax")], [sym("store64"), sym("rbp"), -144n, sym("rax")], [sym("label"), "rt_b_sys_exec.m_out"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -104n]], [sym("tls-store"), 88n, sym("rdi")], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -120n]], [sym("tls-store"), 312n, sym("r8")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -112n]], [sym("call"), "rt_str_from_buf"], [sym("store64"), sym("rbp"), -48n, sym("rax")], [sym("set"), sym("r8"), 0n], [sym("tls-store"), 88n, sym("r8")], [sym("tls-store"), 312n, sym("r8")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -104n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -120n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -128n]], [sym("cmp"), sym("rdi"), 0n], [sym("jump-if"), sym("ne"), "rt_b_sys_exec.m_err"], [sym("set"), sym("rax"), [sym("sym-val"), "rt_val_empty_str"]], [sym("store64"), sym("rbp"), -56n, sym("rax")], [sym("jump"), "rt_b_sys_exec.m_done"], [sym("label"), "rt_b_sys_exec.m_err"], [sym("tls-store"), 88n, sym("rdi")], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -144n]], [sym("tls-store"), 312n, sym("r8")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -136n]], [sym("call"), "rt_str_from_buf"], [sym("store64"), sym("rbp"), -56n, sym("rax")], [sym("set"), sym("r8"), 0n], [sym("tls-store"), 88n, sym("r8")], [sym("tls-store"), 312n, sym("r8")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -128n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -144n]], [sym("set"), sym("rax"), 11n], [sym("syscall")], [sym("label"), "rt_b_sys_exec.m_done"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -56n]], [sym("set"), sym("rsi"), 7n], [sym("call"), "rt_b_cons"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -48n]], [sym("set"), sym("rsi"), sym("rax")], [sym("call"), "rt_b_cons"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -168n]], [sym("shl"), sym("rdi"), 3n], [sym("set"), sym("rsi"), sym("rax")], [sym("call"), "rt_b_cons"], [sym("epilogue")]], "os-cold"], ["rt_b_unix_write_bounded", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_ux_sb_chk", sym("nogc")], [sym("extern"), "rt_ux_fd_pin", sym("nogc")], [sym("extern"), "rt_ux_now_ns", sym("nogc")], [sym("extern"), "rt_ux_time_left", sym("nogc")], [sym("extern"), "rt_ux_poll_with_timeout", sym("nogc")], [sym("extern"), "rt_ux_release_line", sym("nogc")], [sym("call"), "rt_ux_sb_chk"], [sym("set"), sym("rax"), sym("rdi")], [sym("or"), sym("rax"), sym("rdx")], [sym("test"), sym("rax"), 7n], [sym("jump-if"), sym("ne"), "rt_ux_notnum"], [sym("set"), sym("rax"), sym("rsi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("sar"), sym("rdi"), 3n], [sym("sar"), sym("rdx"), 3n], [sym("cmp"), sym("rdx"), 1n], [sym("jump-if"), sym("lt"), "rt_prim_oob"], [sym("cmp"), sym("rdx"), 60000n], [sym("jump-if"), sym("gt"), "rt_prim_oob"], [sym("mul"), sym("rdx"), 1000000n], [sym("prologue"), 3n, 72n], [sym("store64"), sym("rbp"), -80n, sym("rdx")], [sym("call"), "rt_ux_fd_pin"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_b_unix_write_bounded.nil"], [sym("store64"), sym("rbp"), -40n, sym("rax")], [sym("set"), sym("r8"), 17179869184n], [sym("or"), sym("r8"), sym("rax")], [sym("store64"), sym("rbp"), -88n, sym("r8")], [sym("set"), sym("rdx"), [sym("load64"), sym("rsi"), 6n]], [sym("store64"), sym("rbp"), -64n, sym("rdx")], [sym("set"), sym("rsi"), [sym("lea"), sym("rsi"), 14n]], [sym("store64"), sym("rbp"), -48n, sym("rsi")], [sym("call"), "rt_ux_now_ns"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_b_unix_write_bounded.close"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -80n]], [sym("add"), sym("rax"), sym("rdx")], [sym("jump-if"), sym("ovf"), "rt_b_unix_write_bounded.close"], [sym("store64"), sym("rbp"), -80n, sym("rax")], [sym("label"), "rt_b_unix_write_bounded.loop"], [sym("call"), "rt_ux_time_left"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_unix_write_bounded.close"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -64n]], [sym("cmp"), sym("rdx"), 0n], [sym("jump-if"), sym("eq"), "rt_b_unix_write_bounded.ok"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -40n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -48n]], [sym("set"), sym("r10"), 16448n], [sym("set"), sym("r8"), 0n], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rax"), 44n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_unix_write_bounded.loop"], [sym("cmp"), sym("rax"), -11n], [sym("jump-if"), sym("eq"), "rt_b_unix_write_bounded.poll"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_unix_write_bounded.close"], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -48n]], [sym("add"), sym("rcx"), sym("rax")], [sym("store64"), sym("rbp"), -48n, sym("rcx")], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -64n]], [sym("sub"), sym("rdx"), sym("rax")], [sym("store64"), sym("rbp"), -64n, sym("rdx")], [sym("jump-if"), sym("eq"), "rt_b_unix_write_bounded.ok"], [sym("jump"), "rt_b_unix_write_bounded.loop"], [sym("label"), "rt_b_unix_write_bounded.poll"], [sym("call"), "rt_ux_time_left"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_unix_write_bounded.close"], [sym("call"), "rt_ux_poll_with_timeout"], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_unix_write_bounded.loop"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("gt"), "rt_b_unix_write_bounded.loop"], [sym("label"), "rt_b_unix_write_bounded.close"], [sym("call"), "rt_ux_release_line"], [sym("label"), "rt_b_unix_write_bounded.nil"], [sym("set"), sym("rax"), 7n], [sym("epilogue")], [sym("label"), "rt_b_unix_write_bounded.ok"], [sym("call"), "rt_ux_release_line"], [sym("set"), sym("rax"), [sym("sym-val"), "rt_val_t"]], [sym("epilogue")]], "ux-write-bounded"], ["rt_b_unix_write", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_ux_sb_chk", sym("nogc")], [sym("extern"), "rt_ux_fd_pin", sym("nogc")], [sym("call"), "rt_ux_sb_chk"], [sym("test"), sym("rdi"), 7n], [sym("jump-if"), sym("ne"), "rt_ux_notnum"], [sym("set"), sym("rax"), sym("rsi")], [sym("and"), sym("rax"), 7n], [sym("cmp"), sym("rax"), 2n], [sym("jump-if"), sym("ne"), "rt_os_notstr"], [sym("sar"), sym("rdi"), 3n], [sym("call"), "rt_ux_fd_pin"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_ret_nil"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rdx"), [sym("load64"), sym("rsi"), 6n]], [sym("set"), sym("rsi"), [sym("lea"), sym("rsi"), 14n]], [sym("label"), "rt_b_unix_write.loop"], [sym("cmp"), sym("rdx"), 0n], [sym("jump-if"), sym("le"), "rt_b_unix_write.ok"], [sym("set"), sym("r10"), 16384n], [sym("set"), sym("r8"), 0n], [sym("set"), sym("r9"), 0n], [sym("set"), sym("rax"), 44n], [sym("syscall")], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("eq"), "rt_b_unix_write.loop"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("le"), "rt_b_unix_write.failed"], [sym("add"), sym("rsi"), sym("rax")], [sym("sub"), sym("rdx"), sym("rax")], [sym("jump"), "rt_b_unix_write.loop"], [sym("label"), "rt_b_unix_write.ok"], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("jump"), "rt_ret_t"], [sym("label"), "rt_b_unix_write.failed"], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("jump"), "rt_ret_nil"]], "ux-write-close"], ["rt_b_unix_close", null, [[sym("result"), sym("rax")], [sym("extern"), "rt_ux_sb_chk", sym("nogc")], [sym("extern"), "rt_ux_fd_remove", sym("nogc")], [sym("call"), "rt_ux_sb_chk"], [sym("test"), sym("rdi"), 7n], [sym("jump-if"), sym("ne"), "rt_ux_notnum"], [sym("sar"), sym("rdi"), 3n], [sym("call"), "rt_ux_fd_remove"], [sym("cmp"), sym("rax"), 0n], [sym("jump-if"), sym("lt"), "rt_ret_nil"], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rax"), 3n], [sym("syscall")], [sym("jump"), "rt_ret_t"]], "ux-write-close"], ["rt_el_scan", null, [[sym("caller-frame"), -224n, -88n], [sym("extern"), "ry_ent", sym("nogc")], [sym("extern"), "rt_sandbox_tick", sym("nogc")], [sym("set"), sym("rsi"), [sym("load64"), sym("rdi"), 6n]], [sym("set"), sym("rdi"), [sym("lea"), sym("rdi"), 14n]], [sym("add"), sym("rsi"), sym("rdi")], [sym("set"), sym("r11"), 0n], [sym("label"), "rt_el_scan.ws"], [sym("cmp"), sym("rdi"), sym("rsi")], [sym("jump-if"), sym("uge"), "rt_el_scan.fail"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("cmp"), sym("rax"), 32n], [sym("jump-if"), sym("eq"), "rt_el_scan.wsn"], [sym("cmp"), sym("rax"), 10n], [sym("jump-if"), sym("eq"), "rt_el_scan.wsn"], [sym("cmp"), sym("rax"), 9n], [sym("jump-if"), sym("eq"), "rt_el_scan.wsn"], [sym("cmp"), sym("rax"), 13n], [sym("jump-if"), sym("ne"), "rt_el_scan.sign"], [sym("label"), "rt_el_scan.wsn"], [sym("add"), sym("rdi"), 1n], [sym("jump"), "rt_el_scan.ws"], [sym("label"), "rt_el_scan.sign"], [sym("cmp"), sym("rax"), 45n], [sym("jump-if"), sym("ne"), "rt_el_scan.plus"], [sym("set"), sym("r11"), 1n], [sym("add"), sym("rdi"), 1n], [sym("jump"), "rt_el_scan.dig0"], [sym("label"), "rt_el_scan.plus"], [sym("cmp"), sym("rax"), 43n], [sym("jump-if"), sym("ne"), "rt_el_scan.dig0"], [sym("add"), sym("rdi"), 1n], [sym("label"), "rt_el_scan.dig0"], [sym("store64"), sym("rbp"), -88n, sym("r11")], [sym("set"), sym("r8"), 0n], [sym("set"), sym("r9"), 0n], [sym("set"), sym("r10"), 0n], [sym("set"), sym("rcx"), 0n], [sym("set"), sym("r11"), 0n], [sym("label"), "rt_el_scan.il"], [sym("call"), "rt_sandbox_tick"], [sym("cmp"), sym("rdi"), sym("rsi")], [sym("jump-if"), sym("uge"), "rt_el_scan.exp0"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("sub"), sym("rax"), 48n], [sym("cmp"), sym("rax"), 9n], [sym("jump-if"), sym("ugt"), "rt_el_scan.dot"], [sym("call"), "rt_el_scan.dg"], [sym("add"), sym("rdi"), 1n], [sym("jump"), "rt_el_scan.il"], [sym("label"), "rt_el_scan.dot"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("cmp"), sym("rax"), 46n], [sym("jump-if"), sym("ne"), "rt_el_scan.exp0"], [sym("add"), sym("rdi"), 1n], [sym("label"), "rt_el_scan.fl"], [sym("call"), "rt_sandbox_tick"], [sym("cmp"), sym("rdi"), sym("rsi")], [sym("jump-if"), sym("uge"), "rt_el_scan.exp0"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("sub"), sym("rax"), 48n], [sym("cmp"), sym("rax"), 9n], [sym("jump-if"), sym("ugt"), "rt_el_scan.exp0"], [sym("add"), sym("rcx"), 1n], [sym("call"), "rt_el_scan.dg"], [sym("add"), sym("rdi"), 1n], [sym("jump"), "rt_el_scan.fl"], [sym("label"), "rt_el_scan.exp0"], [sym("set"), sym("rdx"), 0n], [sym("cmp"), sym("rdi"), sym("rsi")], [sym("jump-if"), sym("uge"), "rt_el_scan.expdone"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("cmp"), sym("rax"), 101n], [sym("jump-if"), sym("eq"), "rt_el_scan.expgo"], [sym("cmp"), sym("rax"), 69n], [sym("jump-if"), sym("ne"), "rt_el_scan.expdone"], [sym("label"), "rt_el_scan.expgo"], [sym("add"), sym("rdi"), 1n], [sym("set"), sym("r9"), 0n], [sym("cmp"), sym("rdi"), sym("rsi")], [sym("jump-if"), sym("uge"), "rt_el_scan.expdone"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("cmp"), sym("rax"), 45n], [sym("jump-if"), sym("ne"), "rt_el_scan.ep"], [sym("set"), sym("r9"), 1n], [sym("add"), sym("rdi"), 1n], [sym("jump"), "rt_el_scan.el"], [sym("label"), "rt_el_scan.ep"], [sym("cmp"), sym("rax"), 43n], [sym("jump-if"), sym("ne"), "rt_el_scan.el"], [sym("add"), sym("rdi"), 1n], [sym("label"), "rt_el_scan.el"], [sym("cmp"), sym("rdi"), sym("rsi")], [sym("jump-if"), sym("uge"), "rt_el_scan.exd"], [sym("set"), sym("rax"), [sym("load8"), sym("rdi"), 0n]], [sym("sub"), sym("rax"), 48n], [sym("cmp"), sym("rax"), 9n], [sym("jump-if"), sym("ugt"), "rt_el_scan.exd"], [sym("cmp"), sym("rdx"), 1000000n], [sym("jump-if"), sym("gt"), "rt_el_scan.fail"], [sym("mul"), sym("rdx"), 10n], [sym("add"), sym("rdx"), sym("rax")], [sym("add"), sym("rdi"), 1n], [sym("jump"), "rt_el_scan.el"], [sym("label"), "rt_el_scan.exd"], [sym("test"), sym("r9"), sym("r9")], [sym("jump-if"), sym("eq"), "rt_el_scan.expdone"], [sym("neg"), sym("rdx")], [sym("label"), "rt_el_scan.expdone"], [sym("sub"), sym("rdx"), sym("rcx")], [sym("add"), sym("rdx"), sym("r10")], [sym("test"), sym("r8"), sym("r8")], [sym("jump-if"), sym("eq"), "rt_el_scan.fail"], [sym("cmp"), sym("rdx"), 308n], [sym("jump-if"), sym("gt"), "rt_el_scan.inf"], [sym("cmp"), sym("rdx"), -342n], [sym("jump-if"), sym("lt"), "rt_el_scan.zero"], [sym("set"), sym("rcx"), sym("rdx")], [sym("set"), sym("rdi"), sym("r8")], [sym("store64"), sym("rbp"), -96n, sym("r11")], [sym("store64"), sym("rbp"), -104n, sym("rcx")], [sym("store64"), sym("rbp"), -112n, sym("rdi")], [sym("call"), "rt_el_scan.core"], [sym("cmp"), sym("rax"), -1n], [sym("jump-if"), sym("eq"), "rt_el_scan.fail"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -96n]], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("eq"), "rt_el_scan.sapply"], [sym("store64"), sym("rbp"), -120n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -112n]], [sym("add"), sym("rdi"), 1n], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -104n]], [sym("call"), "rt_el_scan.core"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -120n]], [sym("cmp"), sym("rax"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_el_scan.fail"], [sym("label"), "rt_el_scan.sapply"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -88n]], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("eq"), "rt_el_scan.ret"], [sym("set"), sym("rdx"), -9223372036854775808n], [sym("or"), sym("rax"), sym("rdx")], [sym("label"), "rt_el_scan.ret"], [sym("ret")], [sym("label"), "rt_el_scan.inf"], [sym("set"), sym("rax"), 9218868437227405312n], [sym("jump"), "rt_el_scan.sapply"], [sym("label"), "rt_el_scan.zero"], [sym("set"), sym("rax"), 0n], [sym("jump"), "rt_el_scan.sapply"], [sym("label"), "rt_el_scan.fail"], [sym("set"), sym("rax"), -1n], [sym("ret")], [sym("label"), "rt_el_scan.dg"], [sym("test"), sym("r9"), sym("r9")], [sym("jump-if"), sym("ne"), "rt_el_scan.dg1"], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("eq"), "rt_el_scan.dgr"], [sym("label"), "rt_el_scan.dg1"], [sym("cmp"), sym("r9"), 19n], [sym("jump-if"), sym("uge"), "rt_el_scan.dgd"], [sym("mul"), sym("r8"), 10n], [sym("add"), sym("r8"), sym("rax")], [sym("add"), sym("r9"), 1n], [sym("ret")], [sym("label"), "rt_el_scan.dgd"], [sym("add"), sym("r10"), 1n], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("eq"), "rt_el_scan.dgr"], [sym("set"), sym("r11"), 1n], [sym("label"), "rt_el_scan.dgr"], [sym("ret")], [sym("label"), "rt_el_scan.core"], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("r10"), 0n], [sym("set"), sym("rdx"), sym("rax")], [sym("shr"), sym("rdx"), 32n], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec1"], [sym("shl"), sym("rax"), 32n], [sym("add"), sym("r10"), 32n], [sym("label"), "rt_el_scan.ec1"], [sym("set"), sym("rdx"), sym("rax")], [sym("shr"), sym("rdx"), 48n], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec2"], [sym("shl"), sym("rax"), 16n], [sym("add"), sym("r10"), 16n], [sym("label"), "rt_el_scan.ec2"], [sym("set"), sym("rdx"), sym("rax")], [sym("shr"), sym("rdx"), 56n], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec3"], [sym("shl"), sym("rax"), 8n], [sym("add"), sym("r10"), 8n], [sym("label"), "rt_el_scan.ec3"], [sym("set"), sym("rdx"), sym("rax")], [sym("shr"), sym("rdx"), 60n], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec4"], [sym("shl"), sym("rax"), 4n], [sym("add"), sym("r10"), 4n], [sym("label"), "rt_el_scan.ec4"], [sym("set"), sym("rdx"), sym("rax")], [sym("shr"), sym("rdx"), 62n], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec5"], [sym("shl"), sym("rax"), 2n], [sym("add"), sym("r10"), 2n], [sym("label"), "rt_el_scan.ec5"], [sym("set"), sym("rdx"), sym("rax")], [sym("shr"), sym("rdx"), 63n], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec6"], [sym("shl"), sym("rax"), 1n], [sym("add"), sym("r10"), 1n], [sym("label"), "rt_el_scan.ec6"], [sym("store64"), sym("rbp"), -128n, sym("rax")], [sym("test"), sym("rcx"), sym("rcx")], [sym("jump-if"), sym("sign"), "rt_el_scan.ec_neg"], [sym("set"), sym("rdx"), sym("rcx")], [sym("mul"), sym("rdx"), 1217359n], [sym("shr"), sym("rdx"), 19n], [sym("add"), sym("rdx"), 1n], [sym("add"), sym("rdx"), sym("rcx")], [sym("sub"), sym("rdx"), sym("r10")], [sym("add"), sym("rdx"), 10n], [sym("store64"), sym("rbp"), -144n, sym("rdx")], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("r11"), [sym("lea"), sym("rbp"), -224n]], [sym("call"), "ry_ent"], [sym("jump"), "rt_el_scan.ec_have"], [sym("label"), "rt_el_scan.ec_neg"], [sym("neg"), sym("rcx")], [sym("set"), sym("rdx"), sym("rcx")], [sym("mul"), sym("rdx"), 1217359n], [sym("shr"), sym("rdx"), 19n], [sym("add"), sym("rdx"), 1n], [sym("set"), sym("rax"), 11n], [sym("sub"), sym("rax"), sym("r10")], [sym("sub"), sym("rax"), sym("rcx")], [sym("sub"), sym("rax"), sym("rdx")], [sym("store64"), sym("rbp"), -144n, sym("rax")], [sym("set"), sym("rdx"), 1n], [sym("set"), sym("r11"), [sym("lea"), sym("rbp"), -224n]], [sym("call"), "ry_ent"], [sym("label"), "rt_el_scan.ec_have"], [sym("set"), sym("r8"), [sym("load64"), sym("rsi"), 0n]], [sym("set"), sym("r9"), [sym("load64"), sym("rsi"), 8n]], [sym("set"), sym("r11"), sym("r8")], [sym("shr"), sym("r11"), 61n], [sym("shl"), sym("r9"), 3n], [sym("or"), sym("r9"), sym("r11")], [sym("shl"), sym("r8"), 3n], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -128n]], [sym("set"), sym("rax"), sym("rdi")], [sym("mul-wide"), sym("r9")], [sym("set"), sym("r10"), sym("rax")], [sym("set"), sym("r11"), sym("rdx")], [sym("set"), sym("rax"), sym("rdi")], [sym("mul-wide"), sym("r8")], [sym("set"), sym("r8"), 0n], [sym("add"), sym("r10"), sym("rdx")], [sym("adc"), sym("r11"), sym("r8")], [sym("set"), sym("rax"), sym("r11")], [sym("and"), sym("rax"), 511n], [sym("cmp"), sym("rax"), 511n], [sym("jump-if"), sym("ne"), "rt_el_scan.ec_c0"], [sym("cmp"), sym("r10"), -16n], [sym("jump-if"), sym("uge"), "rt_el_scan.ec_fail"], [sym("label"), "rt_el_scan.ec_c0"], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec_c1"], [sym("cmp"), sym("r10"), 16n], [sym("jump-if"), sym("ult"), "rt_el_scan.ec_fail"], [sym("label"), "rt_el_scan.ec_c1"], [sym("set"), sym("rdx"), sym("r11")], [sym("shr"), sym("rdx"), 63n], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -144n]], [sym("add"), sym("r8"), sym("rdx")], [sym("add"), sym("r8"), 1075n], [sym("cmp"), sym("r8"), 0n], [sym("jump-if"), sym("le"), "rt_el_scan.ec_sub"], [sym("set"), sym("rcx"), sym("rdx")], [sym("add"), sym("rcx"), 9n], [sym("set"), sym("rax"), sym("r11")], [sym("shr-cl"), sym("rax")], [sym("set"), sym("rcx"), sym("rax")], [sym("and"), sym("rcx"), 1n], [sym("add"), sym("rax"), sym("rcx")], [sym("shr"), sym("rax"), 1n], [sym("set"), sym("rcx"), sym("rax")], [sym("shr"), sym("rcx"), 53n], [sym("test"), sym("rcx"), sym("rcx")], [sym("jump-if"), sym("eq"), "rt_el_scan.ec_nov"], [sym("shr"), sym("rax"), 1n], [sym("add"), sym("r8"), 1n], [sym("label"), "rt_el_scan.ec_nov"], [sym("cmp"), sym("r8"), 2047n], [sym("jump-if"), sym("ge"), "rt_el_scan.ec_inf"], [sym("set"), sym("rdx"), 4503599627370495n], [sym("and"), sym("rax"), sym("rdx")], [sym("shl"), sym("r8"), 52n], [sym("or"), sym("rax"), sym("r8")], [sym("ret")], [sym("label"), "rt_el_scan.ec_sub"], [sym("set"), sym("rcx"), 2n], [sym("sub"), sym("rcx"), sym("r8")], [sym("cmp"), sym("rcx"), 54n], [sym("jump-if"), sym("ugt"), "rt_el_scan.ec_fail"], [sym("set"), sym("r9"), sym("rcx")], [sym("add"), sym("rcx"), 9n], [sym("set"), sym("rax"), 1n], [sym("shl-cl"), sym("rax")], [sym("sub"), sym("rax"), 1n], [sym("set"), sym("rsi"), sym("r11")], [sym("and"), sym("rsi"), sym("rax")], [sym("cmp"), sym("rsi"), sym("rax")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec_s1"], [sym("cmp"), sym("r10"), -16n], [sym("jump-if"), sym("uge"), "rt_el_scan.ec_fail"], [sym("label"), "rt_el_scan.ec_s1"], [sym("test"), sym("rsi"), sym("rsi")], [sym("jump-if"), sym("ne"), "rt_el_scan.ec_s2"], [sym("cmp"), sym("r10"), 16n], [sym("jump-if"), sym("ult"), "rt_el_scan.ec_fail"], [sym("label"), "rt_el_scan.ec_s2"], [sym("set"), sym("rcx"), sym("r9")], [sym("add"), sym("rcx"), 8n], [sym("add"), sym("rcx"), sym("rdx")], [sym("set"), sym("rax"), sym("r11")], [sym("shr-cl"), sym("rax")], [sym("set"), sym("rcx"), sym("rax")], [sym("and"), sym("rcx"), 1n], [sym("add"), sym("rax"), sym("rcx")], [sym("shr"), sym("rax"), 1n], [sym("ret")], [sym("label"), "rt_el_scan.ec_inf"], [sym("set"), sym("rax"), 9218868437227405312n], [sym("ret")], [sym("label"), "rt_el_scan.ec_fail"], [sym("set"), sym("rax"), -1n], [sym("ret")]], "f64-el"], ["rt_ryu", null, [[sym("caller-frame"), -464n, -160n], [sym("extern"), "ry_ent", sym("nogc")], [sym("store64"), sym("rbp"), -280n, sym("r8")], [sym("set"), sym("rax"), sym("rdi")], [sym("shr"), sym("rax"), 52n], [sym("set"), sym("rcx"), sym("rdi")], [sym("set"), sym("rdx"), 4503599627370495n], [sym("and"), sym("rcx"), sym("rdx")], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("ne"), "rt_ryu.norm"], [sym("set"), sym("r9"), sym("rcx")], [sym("set"), sym("r10"), -1076n], [sym("jump"), "rt_ryu.dec2"], [sym("label"), "rt_ryu.norm"], [sym("set"), sym("r9"), sym("rcx")], [sym("set"), sym("rdx"), 4503599627370496n], [sym("or"), sym("r9"), sym("rdx")], [sym("set"), sym("r10"), [sym("lea"), sym("rax"), -1077n]], [sym("label"), "rt_ryu.dec2"], [sym("set"), sym("r11"), 1n], [sym("test"), sym("rcx"), sym("rcx")], [sym("jump-if"), sym("ne"), "rt_ryu.mm"], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ule"), "rt_ryu.mm"], [sym("set"), sym("r11"), 0n], [sym("label"), "rt_ryu.mm"], [sym("store64"), sym("rbp"), -160n, sym("r9")], [sym("store64"), sym("rbp"), -168n, sym("r10")], [sym("store64"), sym("rbp"), -176n, sym("r11")], [sym("set"), sym("rax"), sym("r9")], [sym("and"), sym("rax"), 1n], [sym("xor"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -184n, sym("rax")], [sym("set"), sym("rax"), 0n], [sym("store64"), sym("rbp"), -216n, sym("rax")], [sym("store64"), sym("rbp"), -224n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -168n]], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("sign"), "rt_ryu.neg"], [sym("set"), sym("rcx"), sym("rax")], [sym("mul"), sym("rcx"), 78913n], [sym("shr"), sym("rcx"), 18n], [sym("cmp"), sym("rax"), 3n], [sym("jump-if"), sym("ule"), "rt_ryu.p1"], [sym("sub"), sym("rcx"), 1n], [sym("label"), "rt_ryu.p1"], [sym("store64"), sym("rbp"), -232n, sym("rcx")], [sym("store64"), sym("rbp"), -264n, sym("rcx")], [sym("set"), sym("rdx"), sym("rcx")], [sym("mul"), sym("rdx"), 1217359n], [sym("shr"), sym("rdx"), 19n], [sym("add"), sym("rdx"), 125n], [sym("sub"), sym("rdx"), sym("rax")], [sym("add"), sym("rdx"), sym("rcx")], [sym("sub"), sym("rdx"), 64n], [sym("store64"), sym("rbp"), -272n, sym("rdx")], [sym("set"), sym("rdx"), 1n], [sym("set"), sym("r11"), [sym("lea"), sym("rbp"), -464n]], [sym("call"), "ry_ent"], [sym("call"), "rt_ryu.ms3"], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -264n]], [sym("cmp"), sym("rcx"), 21n], [sym("jump-if"), sym("ugt"), "rt_ryu.digits"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -160n]], [sym("shl"), sym("rax"), 2n], [sym("store64"), sym("rbp"), -288n, sym("rax")], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("r9"), 5n], [sym("div"), sym("r9")], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_ryu.p_nz"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -288n]], [sym("set"), sym("rsi"), sym("rcx")], [sym("call"), "rt_ryu.mp5"], [sym("store64"), sym("rbp"), -224n, sym("rax")], [sym("jump"), "rt_ryu.digits"], [sym("label"), "rt_ryu.p_nz"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -184n]], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("eq"), "rt_ryu.p_nacc"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -288n]], [sym("sub"), sym("rdi"), 1n], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -176n]], [sym("sub"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -264n]], [sym("call"), "rt_ryu.mp5"], [sym("store64"), sym("rbp"), -216n, sym("rax")], [sym("jump"), "rt_ryu.digits"], [sym("label"), "rt_ryu.p_nacc"], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -288n]], [sym("add"), sym("rdi"), 2n], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -264n]], [sym("call"), "rt_ryu.mp5"], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -200n]], [sym("sub"), sym("rcx"), sym("rax")], [sym("store64"), sym("rbp"), -200n, sym("rcx")], [sym("jump"), "rt_ryu.digits"], [sym("label"), "rt_ryu.neg"], [sym("neg"), sym("rax")], [sym("set"), sym("rcx"), sym("rax")], [sym("mul"), sym("rcx"), 732923n], [sym("shr"), sym("rcx"), 20n], [sym("cmp"), sym("rax"), 1n], [sym("jump-if"), sym("ule"), "rt_ryu.n1"], [sym("sub"), sym("rcx"), 1n], [sym("label"), "rt_ryu.n1"], [sym("set"), sym("rdx"), sym("rcx")], [sym("sub"), sym("rdx"), sym("rax")], [sym("store64"), sym("rbp"), -232n, sym("rdx")], [sym("store64"), sym("rbp"), -264n, sym("rcx")], [sym("set"), sym("rdx"), sym("rax")], [sym("sub"), sym("rdx"), sym("rcx")], [sym("set"), sym("rsi"), sym("rdx")], [sym("mul"), sym("rsi"), 1217359n], [sym("shr"), sym("rsi"), 19n], [sym("set"), sym("rax"), sym("rcx")], [sym("sub"), sym("rax"), sym("rsi")], [sym("add"), sym("rax"), 124n], [sym("sub"), sym("rax"), 64n], [sym("store64"), sym("rbp"), -272n, sym("rax")], [sym("set"), sym("rcx"), sym("rdx")], [sym("set"), sym("rdx"), 0n], [sym("set"), sym("r11"), [sym("lea"), sym("rbp"), -464n]], [sym("call"), "ry_ent"], [sym("call"), "rt_ryu.ms3"], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -264n]], [sym("cmp"), sym("rcx"), 1n], [sym("jump-if"), sym("ugt"), "rt_ryu.n_big"], [sym("set"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -224n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -184n]], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("eq"), "rt_ryu.n_nacc"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -176n]], [sym("store64"), sym("rbp"), -216n, sym("rax")], [sym("jump"), "rt_ryu.digits"], [sym("label"), "rt_ryu.n_nacc"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -200n]], [sym("sub"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -200n, sym("rax")], [sym("jump"), "rt_ryu.digits"], [sym("label"), "rt_ryu.n_big"], [sym("cmp"), sym("rcx"), 63n], [sym("jump-if"), sym("uge"), "rt_ryu.digits"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -160n]], [sym("shl"), sym("rax"), 2n], [sym("set"), sym("rdx"), 1n], [sym("shl-cl"), sym("rdx")], [sym("sub"), sym("rdx"), 1n], [sym("and"), sym("rax"), sym("rdx")], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("ne"), "rt_ryu.digits"], [sym("set"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -224n, sym("rax")], [sym("label"), "rt_ryu.digits"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -192n]], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -200n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -208n]], [sym("set"), sym("r8"), 0n], [sym("set"), sym("r10"), 0n], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -216n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -224n]], [sym("or"), sym("rax"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_ryu.general"], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("r11"), sym("rax")], [sym("set"), sym("rax"), sym("rcx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("cmp"), sym("r11"), sym("rax")], [sym("jump-if"), sym("ule"), "rt_ryu.c10"], [sym("set"), sym("rax"), sym("rsi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("mul3"), sym("rdx"), sym("rax"), 100n], [sym("set"), sym("r10"), sym("rsi")], [sym("sub"), sym("r10"), sym("rdx")], [sym("cmp"), sym("r10"), 50n], [sym("jump-if"), sym("ult"), "rt_ryu.c_r0"], [sym("set"), sym("r10"), 1n], [sym("jump"), "rt_ryu.c_r1"], [sym("label"), "rt_ryu.c_r0"], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_ryu.c_r1"], [sym("set"), sym("rsi"), sym("rax")], [sym("set"), sym("rdi"), sym("r11")], [sym("set"), sym("rax"), sym("rcx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("rcx"), sym("rax")], [sym("add"), sym("r8"), 2n], [sym("label"), "rt_ryu.c10"], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("r11"), sym("rax")], [sym("set"), sym("rax"), sym("rcx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("cmp"), sym("r11"), sym("rax")], [sym("jump-if"), sym("ule"), "rt_ryu.cdone"], [sym("set"), sym("rdi"), sym("r11")], [sym("set"), sym("rcx"), sym("rax")], [sym("set"), sym("rax"), sym("rsi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("mul3"), sym("rdx"), sym("rax"), 10n], [sym("set"), sym("r10"), sym("rsi")], [sym("sub"), sym("r10"), sym("rdx")], [sym("cmp"), sym("r10"), 5n], [sym("jump-if"), sym("ult"), "rt_ryu.c_a0"], [sym("set"), sym("r10"), 1n], [sym("jump"), "rt_ryu.c_a1"], [sym("label"), "rt_ryu.c_a0"], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_ryu.c_a1"], [sym("set"), sym("rsi"), sym("rax")], [sym("add"), sym("r8"), 1n], [sym("jump"), "rt_ryu.c10"], [sym("label"), "rt_ryu.cdone"], [sym("set"), sym("rax"), sym("rsi")], [sym("cmp"), sym("rsi"), sym("rcx")], [sym("jump-if"), sym("eq"), "rt_ryu.c_inc"], [sym("test"), sym("r10"), sym("r10")], [sym("jump-if"), sym("eq"), "rt_ryu.cfin"], [sym("label"), "rt_ryu.c_inc"], [sym("add"), sym("rax"), 1n], [sym("label"), "rt_ryu.cfin"], [sym("store64"), sym("rbp"), -256n, sym("rax")], [sym("store64"), sym("rbp"), -240n, sym("r8")], [sym("jump"), "rt_ryu.emit"], [sym("label"), "rt_ryu.general"], [sym("set"), sym("r10"), 0n], [sym("label"), "rt_ryu.g1"], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("r11"), sym("rax")], [sym("set"), sym("rax"), sym("rcx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("cmp"), sym("r11"), sym("rax")], [sym("jump-if"), sym("ule"), "rt_ryu.g2"], [sym("mul3"), sym("rdx"), sym("rax"), 10n], [sym("set"), sym("r9"), sym("rcx")], [sym("sub"), sym("r9"), sym("rdx")], [sym("test"), sym("r9"), sym("r9")], [sym("jump-if"), sym("eq"), "rt_ryu.g1a"], [sym("set"), sym("rdx"), 0n], [sym("store64"), sym("rbp"), -216n, sym("rdx")], [sym("label"), "rt_ryu.g1a"], [sym("test"), sym("r10"), sym("r10")], [sym("jump-if"), sym("eq"), "rt_ryu.g1b"], [sym("set"), sym("rdx"), 0n], [sym("store64"), sym("rbp"), -224n, sym("rdx")], [sym("label"), "rt_ryu.g1b"], [sym("set"), sym("rdi"), sym("r11")], [sym("set"), sym("rcx"), sym("rax")], [sym("set"), sym("rax"), sym("rsi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("mul3"), sym("rdx"), sym("rax"), 10n], [sym("set"), sym("r10"), sym("rsi")], [sym("sub"), sym("r10"), sym("rdx")], [sym("set"), sym("rsi"), sym("rax")], [sym("add"), sym("r8"), 1n], [sym("jump"), "rt_ryu.g1"], [sym("label"), "rt_ryu.g2"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -216n]], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("eq"), "rt_ryu.g3"], [sym("label"), "rt_ryu.g2l"], [sym("set"), sym("rax"), sym("rcx")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("mul3"), sym("rdx"), sym("rax"), 10n], [sym("set"), sym("r9"), sym("rcx")], [sym("sub"), sym("r9"), sym("rdx")], [sym("test"), sym("r9"), sym("r9")], [sym("jump-if"), sym("ne"), "rt_ryu.g3"], [sym("test"), sym("r10"), sym("r10")], [sym("jump-if"), sym("eq"), "rt_ryu.g2a"], [sym("set"), sym("rdx"), 0n], [sym("store64"), sym("rbp"), -224n, sym("rdx")], [sym("label"), "rt_ryu.g2a"], [sym("set"), sym("rcx"), sym("rax")], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("set"), sym("rdi"), sym("rax")], [sym("set"), sym("rax"), sym("rsi")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("mul3"), sym("rdx"), sym("rax"), 10n], [sym("set"), sym("r10"), sym("rsi")], [sym("sub"), sym("r10"), sym("rdx")], [sym("set"), sym("rsi"), sym("rax")], [sym("add"), sym("r8"), 1n], [sym("jump"), "rt_ryu.g2l"], [sym("label"), "rt_ryu.g3"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -224n]], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("eq"), "rt_ryu.g4"], [sym("cmp"), sym("r10"), 5n], [sym("jump-if"), sym("ne"), "rt_ryu.g4"], [sym("set"), sym("rax"), sym("rsi")], [sym("and"), sym("rax"), 1n], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("ne"), "rt_ryu.g4"], [sym("set"), sym("r10"), 4n], [sym("label"), "rt_ryu.g4"], [sym("set"), sym("rax"), sym("rsi")], [sym("cmp"), sym("rsi"), sym("rcx")], [sym("jump-if"), sym("ne"), "rt_ryu.g5"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -184n]], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("eq"), "rt_ryu.ginc"], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -216n]], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("eq"), "rt_ryu.ginc"], [sym("label"), "rt_ryu.g5"], [sym("cmp"), sym("r10"), 5n], [sym("jump-if"), sym("ult"), "rt_ryu.gfin"], [sym("label"), "rt_ryu.ginc"], [sym("add"), sym("rax"), 1n], [sym("label"), "rt_ryu.gfin"], [sym("store64"), sym("rbp"), -256n, sym("rax")], [sym("store64"), sym("rbp"), -240n, sym("r8")], [sym("label"), "rt_ryu.emit"], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -256n]], [sym("call"), "rt_ryu.utoa"], [sym("store64"), sym("rbp"), -312n, sym("rsi")], [sym("store64"), sym("rbp"), -320n, sym("rcx")], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -232n]], [sym("set"), sym("rdx"), [sym("load64"), sym("rbp"), -240n]], [sym("add"), sym("rax"), sym("rdx")], [sym("add"), sym("rax"), sym("rcx")], [sym("sub"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -328n, sym("rax")], [sym("set"), sym("r8"), [sym("load64"), sym("rbp"), -280n]], [sym("cmp"), sym("rax"), -4n], [sym("jump-if"), sym("lt"), "rt_ryu.sci"], [sym("cmp"), sym("rax"), 14n], [sym("jump-if"), sym("gt"), "rt_ryu.sci"], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("sign"), "rt_ryu.small"], [sym("add"), sym("rax"), 1n], [sym("store64"), sym("rbp"), -392n, sym("rax")], [sym("cmp"), sym("rcx"), sym("rax")], [sym("jump-if"), sym("ule"), "rt_ryu.nofrac"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -312n]], [sym("set"), sym("rcx"), sym("rax")], [sym("call"), "rt_ryu.copy"], [sym("set"), sym("rax"), 46n], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r8"), 1n], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -392n]], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -312n]], [sym("add"), sym("rsi"), sym("rax")], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -320n]], [sym("sub"), sym("rcx"), sym("rax")], [sym("call"), "rt_ryu.copy"], [sym("jump"), "rt_ryu.done"], [sym("label"), "rt_ryu.nofrac"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -312n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -320n]], [sym("call"), "rt_ryu.copy"], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -392n]], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -320n]], [sym("sub"), sym("rcx"), sym("rax")], [sym("call"), "rt_ryu.zeros"], [sym("set"), sym("rax"), 46n], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("set"), sym("rax"), 48n], [sym("store8"), sym("r8"), 1n, sym("rax")], [sym("add"), sym("r8"), 2n], [sym("jump"), "rt_ryu.done"], [sym("label"), "rt_ryu.small"], [sym("set"), sym("rax"), 48n], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("set"), sym("rax"), 46n], [sym("store8"), sym("r8"), 1n, sym("rax")], [sym("add"), sym("r8"), 2n], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -328n]], [sym("neg"), sym("rcx")], [sym("sub"), sym("rcx"), 1n], [sym("call"), "rt_ryu.zeros"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -312n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -320n]], [sym("call"), "rt_ryu.copy"], [sym("jump"), "rt_ryu.done"], [sym("label"), "rt_ryu.sci"], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -312n]], [sym("set"), sym("rcx"), 1n], [sym("call"), "rt_ryu.copy"], [sym("set"), sym("rax"), 46n], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r8"), 1n], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -320n]], [sym("cmp"), sym("rcx"), 1n], [sym("jump-if"), sym("ule"), "rt_ryu.sci0"], [sym("sub"), sym("rcx"), 1n], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -312n]], [sym("add"), sym("rsi"), 1n], [sym("call"), "rt_ryu.copy"], [sym("jump"), "rt_ryu.sci_e"], [sym("label"), "rt_ryu.sci0"], [sym("set"), sym("rax"), 48n], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r8"), 1n], [sym("label"), "rt_ryu.sci_e"], [sym("set"), sym("rax"), 101n], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r8"), 1n], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -328n]], [sym("set"), sym("rdx"), 43n], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("nosign"), "rt_ryu.sci_s"], [sym("neg"), sym("rax")], [sym("set"), sym("rdx"), 45n], [sym("label"), "rt_ryu.sci_s"], [sym("store8"), sym("r8"), 0n, sym("rdx")], [sym("add"), sym("r8"), 1n], [sym("call"), "rt_ryu.utoa"], [sym("call"), "rt_ryu.copy"], [sym("label"), "rt_ryu.done"], [sym("ret")], [sym("label"), "rt_ryu.utoa"], [sym("set"), sym("rsi"), [sym("lea"), sym("rbp"), -336n]], [sym("label"), "rt_ryu.utl"], [sym("set"), sym("r11"), sym("rax")], [sym("set"), sym("r9"), -3689348814741910323n], [sym("mul-wide"), sym("r9")], [sym("shr"), sym("rdx"), 3n], [sym("set"), sym("rax"), sym("rdx")], [sym("mul3"), sym("rdx"), sym("rax"), 10n], [sym("sub"), sym("r11"), sym("rdx")], [sym("add"), sym("r11"), 48n], [sym("sub"), sym("rsi"), 1n], [sym("store8"), sym("rsi"), 0n, sym("r11")], [sym("test"), sym("rax"), sym("rax")], [sym("jump-if"), sym("ne"), "rt_ryu.utl"], [sym("set"), sym("rcx"), [sym("lea"), sym("rbp"), -336n]], [sym("sub"), sym("rcx"), sym("rsi")], [sym("ret")], [sym("label"), "rt_ryu.copy"], [sym("set"), sym("rdi"), sym("r8")], [sym("rep-movsb")], [sym("set"), sym("r8"), sym("rdi")], [sym("ret")], [sym("label"), "rt_ryu.zeros"], [sym("test"), sym("rcx"), sym("rcx")], [sym("jump-if"), sym("eq"), "rt_ryu.zret"], [sym("set"), sym("rax"), 48n], [sym("label"), "rt_ryu.zl"], [sym("store8"), sym("r8"), 0n, sym("rax")], [sym("add"), sym("r8"), 1n], [sym("sub"), sym("rcx"), 1n], [sym("jump-if"), sym("ne"), "rt_ryu.zl"], [sym("label"), "rt_ryu.zret"], [sym("ret")], [sym("label"), "rt_ryu.mp5"], [sym("set"), sym("r9"), 5n], [sym("label"), "rt_ryu.mp5l"], [sym("test"), sym("rsi"), sym("rsi")], [sym("jump-if"), sym("eq"), "rt_ryu.mp5y"], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("rdx"), 0n], [sym("div"), sym("r9")], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_ryu.mp5n"], [sym("set"), sym("rdi"), sym("rax")], [sym("sub"), sym("rsi"), 1n], [sym("jump"), "rt_ryu.mp5l"], [sym("label"), "rt_ryu.mp5y"], [sym("set"), sym("rax"), 1n], [sym("ret")], [sym("label"), "rt_ryu.mp5n"], [sym("set"), sym("rax"), 0n], [sym("ret")], [sym("label"), "rt_ryu.ms3"], [sym("store64"), sym("rbp"), -400n, sym("rsi")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -160n]], [sym("shl"), sym("rdi"), 2n], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -272n]], [sym("call"), "rt_ryu.ms"], [sym("store64"), sym("rbp"), -192n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -160n]], [sym("shl"), sym("rdi"), 2n], [sym("add"), sym("rdi"), 2n], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -400n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -272n]], [sym("call"), "rt_ryu.ms"], [sym("store64"), sym("rbp"), -200n, sym("rax")], [sym("set"), sym("rdi"), [sym("load64"), sym("rbp"), -160n]], [sym("shl"), sym("rdi"), 2n], [sym("sub"), sym("rdi"), 1n], [sym("set"), sym("rax"), [sym("load64"), sym("rbp"), -176n]], [sym("sub"), sym("rdi"), sym("rax")], [sym("set"), sym("rsi"), [sym("load64"), sym("rbp"), -400n]], [sym("set"), sym("rcx"), [sym("load64"), sym("rbp"), -272n]], [sym("call"), "rt_ryu.ms"], [sym("store64"), sym("rbp"), -208n, sym("rax")], [sym("ret")], [sym("label"), "rt_ryu.ms"], [sym("set"), sym("r10"), 0n], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("r8"), [sym("load64"), sym("rsi"), 0n]], [sym("mul-wide"), sym("r8")], [sym("set"), sym("r9"), sym("rdx")], [sym("set"), sym("rax"), sym("rdi")], [sym("set"), sym("r8"), [sym("load64"), sym("rsi"), 8n]], [sym("mul-wide"), sym("r8")], [sym("add"), sym("rax"), sym("r9")], [sym("adc"), sym("rdx"), sym("r10")], [sym("shr-cl"), sym("rax")], [sym("xor"), sym("rcx"), 63n], [sym("shl"), sym("rdx"), 1n], [sym("shl-cl"), sym("rdx")], [sym("or"), sym("rax"), sym("rdx")], [sym("ret")], [sym("entry"), "ry_ent"], [sym("test"), sym("rdx"), sym("rdx")], [sym("jump-if"), sym("ne"), "rt_ryu.ent_i"], [sym("set"), sym("rax"), sym("rcx")], [sym("mul"), sym("rax"), 2521n], [sym("shr"), sym("rax"), 16n], [sym("mul3"), sym("rdx"), sym("rax"), 26n], [sym("set"), sym("r8"), sym("rcx")], [sym("sub"), sym("r8"), sym("rdx")], [sym("set"), sym("r9"), [sym("sym"), "rt_ryu_bsp"]], [sym("set"), sym("r10"), sym("rax")], [sym("shl"), sym("r10"), 4n], [sym("add"), sym("r9"), sym("r10")], [sym("test"), sym("r8"), sym("r8")], [sym("jump-if"), sym("ne"), "rt_ryu.ent_p1"], [sym("set"), sym("rax"), [sym("load64"), sym("r9"), 0n]], [sym("store64"), sym("r11"), 0n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("r9"), 8n]], [sym("store64"), sym("r11"), 8n, sym("rax")], [sym("set"), sym("rsi"), sym("r11")], [sym("ret")], [sym("label"), "rt_ryu.ent_p1"], [sym("set"), sym("rax"), sym("rcx")], [sym("mul"), sym("rax"), 1217359n], [sym("shr"), sym("rax"), 19n], [sym("mul"), sym("rdx"), 1217359n], [sym("shr"), sym("rdx"), 19n], [sym("sub"), sym("rax"), sym("rdx")], [sym("push"), sym("rax")], [sym("set"), sym("rdx"), 0n], [sym("store64"), sym("r11"), 16n, sym("rdx")], [sym("set"), sym("rax"), [sym("sym"), "rt_ryu_csp"]], [sym("jump"), "rt_ryu.ent_c"], [sym("label"), "rt_ryu.ent_i"], [sym("set"), sym("rax"), sym("rcx")], [sym("add"), sym("rax"), 25n], [sym("mul"), sym("rax"), 2521n], [sym("shr"), sym("rax"), 16n], [sym("mul3"), sym("rdx"), sym("rax"), 26n], [sym("set"), sym("r8"), sym("rdx")], [sym("sub"), sym("r8"), sym("rcx")], [sym("set"), sym("r9"), [sym("sym"), "rt_ryu_binv"]], [sym("set"), sym("r10"), sym("rax")], [sym("shl"), sym("r10"), 4n], [sym("add"), sym("r9"), sym("r10")], [sym("test"), sym("r8"), sym("r8")], [sym("jump-if"), sym("ne"), "rt_ryu.ent_i1"], [sym("set"), sym("rax"), [sym("load64"), sym("r9"), 0n]], [sym("store64"), sym("r11"), 0n, sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("r9"), 8n]], [sym("store64"), sym("r11"), 8n, sym("rax")], [sym("set"), sym("rsi"), sym("r11")], [sym("ret")], [sym("label"), "rt_ryu.ent_i1"], [sym("set"), sym("rax"), sym("rdx")], [sym("mul"), sym("rax"), 1217359n], [sym("shr"), sym("rax"), 19n], [sym("set"), sym("rdx"), sym("rcx")], [sym("mul"), sym("rdx"), 1217359n], [sym("shr"), sym("rdx"), 19n], [sym("sub"), sym("rax"), sym("rdx")], [sym("push"), sym("rax")], [sym("set"), sym("rax"), [sym("load64"), sym("r9"), 0n]], [sym("set"), sym("rdx"), [sym("load64"), sym("r9"), 8n]], [sym("set"), sym("rdi"), 0n], [sym("sub"), sym("rax"), 1n], [sym("sbb"), sym("rdx"), sym("rdi")], [sym("store64"), sym("r11"), 0n, sym("rax")], [sym("store64"), sym("r11"), 8n, sym("rdx")], [sym("set"), sym("r9"), sym("r11")], [sym("set"), sym("rdx"), 1n], [sym("store64"), sym("r11"), 16n, sym("rdx")], [sym("set"), sym("rax"), [sym("sym"), "rt_ryu_cinv"]], [sym("label"), "rt_ryu.ent_c"], [sym("set"), sym("r10"), sym("rcx")], [sym("shr"), sym("r10"), 5n], [sym("shl"), sym("r10"), 3n], [sym("add"), sym("r10"), sym("rax")], [sym("set"), sym("r10"), [sym("load64"), sym("r10"), 0n]], [sym("set"), sym("rdx"), sym("rcx")], [sym("and"), sym("rdx"), 31n], [sym("shl"), sym("rdx"), 1n], [sym("set"), sym("rcx"), sym("rdx")], [sym("shr-cl"), sym("r10")], [sym("and"), sym("r10"), 3n], [sym("set"), sym("rdx"), [sym("load64"), sym("r11"), 16n]], [sym("add"), sym("r10"), sym("rdx")], [sym("set"), sym("rax"), sym("r8")], [sym("set"), sym("rsi"), 1n], [sym("label"), "rt_ryu.ent_l"], [sym("mul"), sym("rsi"), 5n], [sym("sub"), sym("rax"), 1n], [sym("jump-if"), sym("ne"), "rt_ryu.ent_l"], [sym("set"), sym("rax"), sym("rsi")], [sym("set"), sym("rcx"), [sym("load64"), sym("r9"), 0n]], [sym("mul-wide"), sym("rcx")], [sym("set"), sym("r8"), sym("rax")], [sym("set"), sym("rdi"), sym("rdx")], [sym("set"), sym("rax"), sym("rsi")], [sym("set"), sym("rcx"), [sym("load64"), sym("r9"), 8n]], [sym("mul-wide"), sym("rcx")], [sym("set"), sym("r9"), sym("rax")], [sym("set"), sym("rsi"), sym("rdx")], [sym("pop"), sym("rcx")], [sym("set"), sym("rax"), sym("r8")], [sym("shr-cl"), sym("rax")], [sym("set"), sym("rdx"), sym("rdi")], [sym("shr-cl"), sym("rdi")], [sym("shl"), sym("rdx"), 1n], [sym("xor"), sym("rcx"), 63n], [sym("shl-cl"), sym("rdx")], [sym("or"), sym("rax"), sym("rdx")], [sym("set"), sym("rdx"), sym("r9")], [sym("shl"), sym("rdx"), 1n], [sym("shl-cl"), sym("rdx")], [sym("shl"), sym("rsi"), 1n], [sym("shl-cl"), sym("rsi")], [sym("xor"), sym("rcx"), 63n], [sym("shr-cl"), sym("r9")], [sym("or"), sym("rsi"), sym("r9")], [sym("add"), sym("rax"), sym("rdx")], [sym("adc"), sym("rdi"), sym("rsi")], [sym("set"), sym("r9"), 0n], [sym("add"), sym("rax"), sym("r10")], [sym("adc"), sym("rdi"), sym("r9")], [sym("store64"), sym("r11"), 0n, sym("rax")], [sym("store64"), sym("r11"), 8n, sym("rdi")], [sym("set"), sym("rsi"), sym("r11")], [sym("ret")]], "f64-ryu"]];
}

/** Checks whether a routine name is registered in the Alien-S ported-routines table. */
function xaSysRegisteredP(nm, rs) {
  if ((rs === null)) {
    return null;
  } else if (al_equal(nth(0n, head(rs)), nm)) {
    return true;
  } else {
    return xaSysRegisteredP(nm, tail(rs));
  }
}

/** Returns the final form of an Alien-S routine body to inspect for a trailing (falls-into ...) directive. */
function xaSysLastForm(xs) {
  if ((tail(xs) === null)) {
    return head(xs);
  } else {
    return xaSysLastForm(tail(xs));
  }
}

/** Finds the next registry entry belonging to the same emission group to verify fallthrough adjacency. */
function xaSysNextInGroup(rs, group) {
  if ((rs === null)) {
    return null;
  } else if (al_equal(nth(3n, head(rs)), group)) {
    return head(rs);
  } else {
    return xaSysNextInGroup(tail(rs), group);
  }
}

/** a routine ending in (falls-into "X") must be followed in its group by the routine X */
function xaSysFallOk(r, rs, group) {
  const lf = xaSysLastForm(nth(2n, r));
  if (al_equal(xaSysHead(lf), "falls-into")) {
    const nx = xaSysNextInGroup(rs, group);
    return (al_bool((!(nx === null))) && al_equal(nth(0n, nx), nth(1n, lf)));
  } else {
    return true;
  }
}

/** Emits every Alien-S routine in a named group in registry order after validating any (falls-into ...) targets. */
function xaSysEmitRegistry(rs, group, acc) {
  if ((rs === null)) {
    return acc;
  } else if (al_equal(nth(3n, head(rs)), group)) {
    if (al_truthy(xaSysFallOk(head(rs), tail(rs), group))) {
      return xaSysEmitRegistry(tail(rs), group, xaSysEmitRoutine(nth(0n, head(rs)), nth(1n, head(rs)), nth(2n, head(rs)), acc));
    } else {
      throw new Error(("xa-sys registry: " + nth(0n, head(rs)) + " falls into a routine that does not follow it"));
    }
  } else {
    return xaSysEmitRegistry(tail(rs), group, acc);
  }
}

/**
 * LIVE lowering: emit every registered routine of GROUP (in registry order) onto ACC through the full Alien-S frontend
 * (lint, ABI, label checks). Used by the selftest and as the fallback of xa-sys-emit-group.
 */
function xaSysEmitGroupLive(group, acc) {
  return xaSysEmitRegistry(xaSysPortedRoutines(), group, acc);
}

/**
 * The shipped compiler does not re-run the frontend on every compile: it emits the PRE-LOWERED instruction list of
 * GROUP (xa-sys-lowered-steps, the generated region at the end of this file, produced by
 * `sh tests/alien_s_gen_lowered.sh` = `make lowered`). tests/alien_s_selftest.aln asserts, for EVERY registry group,
 * that this list equals the live lowering above (so nothing is lost: the lint runs over every registered routine
 * there) and that no registered group lacks lowered data. A group without lowered data falls back to live lowering.
 */
function xaSysEmitGroup(group, acc) {
  const l = xaSysLoweredSteps(group);
  if ((l === null)) {
    return xaSysEmitGroupLive(group, acc);
  } else {
    return xaSysRevapp(l, acc);
  }
}

/**
 * the public entry point: refuses routines that are not in the registry, so no routine escapes the selftest's
 * extern verification (tests of the frontend itself use xa-sys-emit-routine)
 */
function xaSysFnOnto(name, params, body, acc) {
  if (al_truthy(xaSysRegisteredP(name, xaSysPortedRoutines()))) {
    return xaSysEmitRoutine(name, params, body, acc);
  } else {
    throw new Error(("xa-sys-fn-onto: routine " + String(name) + " is not in xa-sys-ported-routines"));
  }
}

/** Emits the pre-lowered Alien-S "pairs" group (cons/car/cdr/cxr routines) onto the instruction stream. */
function xaRtEmitPairsSysOnto(acc) {
  return xaSysEmitGroup("pairs", acc);
}

/** Emits the Alien-S "pairs" and "preds" runtime routine groups onto the instruction stream. */
function xaRtEmitPairsPredsOnto(acc) {
  return xaAsm(acc, xaRtEmitPairsSysOnto(), xaSysEmitGroup("preds"));
}

/**
 * Emits the rt_equal_bool fast flat entry (skipping TLS depth inc/dec and rt_sandbox_tick for identity, tag
 * mismatch, flat atoms, and non-recursive strings) followed by the recursive depth guard (cap 512 in gs:[440]).
 */
function xaRtEmitEqbDepthIncOnto(acc) {
  return xaAsm(acc, label("rt_equal_bool"), cmpRr(7n, 6n), jcc("ne", "rt_eqb_fdiff"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("e", "rt_eqb_slow_ent"), cmpRi(1n, 5n), jcc("e", "rt_eqb_slow_ent"), label("rt_eqb_fyes"), movRi(0n, 1n), ret(), label("rt_eqb_fdiff"), movRr(1n, 7n), andRi(1n, 7n), movRr(2n, 6n), andRi(2n, 7n), cmpRr(1n, 2n), jcc("ne", "rt_eqb_fno"), cmpRi(1n, 2n), jcc("e", "rt_eqb_fstr"), cmpRi(1n, 1n), jcc("e", "rt_eqb_slow_ent"), cmpRi(1n, 5n), jcc("e", "rt_eqb_slow_ent"), cmpRi(1n, 6n), jcc("e", "rt_eqb_slow_ent"), label("rt_eqb_fno"), movRi(0n, 0n), ret(), label("rt_eqb_fstr"), movRm(8n, 7n, 6n), movRm(9n, 6n, 6n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_fno"), leaRm(7n, 7n, 14n), leaRm(6n, 6n, 14n), xaRtEmitEqbStrfuelOnto("rt_eqb_fsfok"), cmpRi(8n, 8n), jcc("b", "rt_eqb_fstr_lt8"), cmpRi(8n, 16n), jcc("a", "rt_eqb_fstr16_lp"), movRm(0n, 7n, 0n), movRm(11n, 6n, 0n), xorRr(0n, 11n), addRr(7n, 8n), addRr(6n, 8n), movRm(1n, 7n, -8n), movRm(2n, 6n, -8n), xorRr(1n, 2n), orRr(0n, 1n), jcc("ne", "rt_eqb_fno"), movRi(0n, 1n), ret(), label("rt_eqb_fstr16_lp"), movdquXm(0n, 7n, 0n), movdquXm(1n, 6n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), cmpRi(0n, 65535n), jcc("ne", "rt_eqb_fno"), addRi(7n, 16n), addRi(6n, 16n), subRi(8n, 16n), cmpRi(8n, 16n), jcc("a", "rt_eqb_fstr16_lp"), addRr(7n, 8n), addRr(6n, 8n), movdquXm(0n, 7n, -16n), movdquXm(1n, 6n, -16n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), cmpRi(0n, 65535n), jcc("ne", "rt_eqb_fno"), movRi(0n, 1n), ret(), label("rt_eqb_fstr_lt8"), cmpRi(8n, 4n), jcc("b", "rt_eqb_fstr1"), movRm32(0n, 7n, 0n), movRm32(11n, 6n, 0n), xorRr(0n, 11n), addRr(7n, 8n), addRr(6n, 8n), movRm32(1n, 7n, -4n), movRm32(2n, 6n, -4n), xorRr(1n, 2n), orRr(0n, 1n), jcc("ne", "rt_eqb_fno"), movRi(0n, 1n), ret(), label("rt_eqb_fstr1"), cmpRi(8n, 0n), jcc("e", "rt_eqb_fyes"), movzxRm8(0n, 7n, 0n), movzxRm8(11n, 6n, 0n), xorRr(0n, 11n), movRr(10n, 8n), shrRi(10n, 1n), movzxRx8(1n, 7n, 10n), movzxRx8(2n, 6n, 10n), xorRr(1n, 2n), orRr(0n, 1n), addRr(7n, 8n), addRr(6n, 8n), movzxRm8(1n, 7n, -1n), movzxRm8(2n, 6n, -1n), xorRr(1n, 2n), orRr(0n, 1n), jcc("ne", "rt_eqb_fno"), movRi(0n, 1n), ret(), label("rt_eqb_slow_ent"), movRgs(0n, 440n), addRi(0n, 1n), cmpRi(0n, 512n), jcc("be", "rt_eqb_dok"), movRi(0n, 0n), movGsr(440n, 0n), jmp("rt_err_depth"), label("rt_eqb_dok"), movGsr(440n, 0n));
}

/** Emits the rt_equal_bool return sequence decrementing the TLS depth counter in gs:[440] and loading 0 or 1. */
function xaRtEmitEqbRetValOnto(lbl, val, acc) {
  return xaAsm(acc, movRgs(1n, 440n), cmpRi(1n, 0n), jcc("le", lbl), subRi(1n, 1n), movGsr(440n, 1n), label(lbl), movRi(0n, val));
}

/** Emits list runtime groups (list-bulk, reverse, fbip-reverse, length, nth-elt) plus append, equal, assoc, and member. */
function xaRtEmitListOpsOnto(acc) {
  return xaAsm(acc, xaSysEmitGroup("list-bulk"), xaSysEmitGroup("reverse"), xaSysEmitGroup("fbip-reverse"), xaSysEmitGroup("length"), xaSysEmitGroup("nth-elt"), xaRtEmitAppendEqualOnto);
}

/** Charges sandbox fuel proportional to string/slice byte length (len/64 + 1) during structural equality checks. */
function xaRtEmitEqbStrfuelOnto(oklbl, acc) {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", oklbl), movRr(10n, 8n), shrRi(10n, 6n), addRi(10n, 1n), movRgs(0n, 328n), subRr(0n, 10n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label(oklbl));
}

/** Short-circuits equal tagged values except IEEE float objects (216/56/88/120) and containers (pair/vec/map) that may contain NaN. */
function xaRtEmitEqbIdentityOnto(a, b, scratch, yes, compare, acc) {
  return xaAsm(acc, cmpRr(a, b), jcc("ne", compare), movRr(scratch, a), andRi(scratch, 7n), cmpRi(scratch, 1n), jcc("e", compare), cmpRi(scratch, 5n), jcc("ne", yes), movRm(scratch, a, -5n), andRi(scratch, 248n), cmpRi(scratch, 216n), jcc("e", compare), cmpRi(scratch, 56n), jcc("e", compare), cmpRi(scratch, 88n), jcc("e", compare), cmpRi(scratch, 120n), jcc("e", compare), cmpRi(scratch, 104n), jcc("e", compare), cmpRi(scratch, 168n), jcc("ne", yes), label(compare));
}

/** Dispatches identical operands in rt_eqb_loop: NaN-free values return yes, IEEE floats compare normally, and containers call DAG-safe rt_has_nan. */
function xaRtEmitEqbSelfOnto(acc) {
  return xaAsm(acc, cmpRr(7n, 6n), jcc("ne", "rt_eqb_tags"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("e", "rt_eqb_self_cont"), cmpRi(1n, 5n), jcc("ne", "rt_eqb_yes"), movRm(1n, 7n, -5n), andRi(1n, 248n), cmpRi(1n, 216n), jcc("e", "rt_eqb_tags"), cmpRi(1n, 56n), jcc("e", "rt_eqb_tags"), cmpRi(1n, 88n), jcc("e", "rt_eqb_tags"), cmpRi(1n, 120n), jcc("e", "rt_eqb_tags"), cmpRi(1n, 104n), jcc("e", "rt_eqb_self_cont"), cmpRi(1n, 168n), jcc("ne", "rt_eqb_yes"), label("rt_eqb_self_cont"), call("rt_has_nan"), cmpRi(0n, 0n), jcc("e", "rt_eqb_yes"), jmp("rt_eqb_no"), label("rt_eqb_tags"));
}

/** Charges sandbox fuel by r10 ticks inside rt_has_nan (when gs:[320] == 2), jumping to cleanup on underflow. */
function xaRtEmitHnFuelOnto(oklbl, acc) {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", oklbl), movRgs(0n, 328n), subRr(0n, 10n), movGsr(328n, 0n), jcc("l", "rt_hn_err_fuel"), label(oklbl));
}

/**
 * Enforces the sandbox memory quota before rt_has_nan's anon mmap on the peak simultaneous mapping: new_bytes (r6)
 * plus the sibling buffer at [rbp+other_off] plus the old table at [rbp+self_off], which stays mapped until the rehash
 * or copy finishes (inline 64-entry buffers count 0).
 */
function xaRtEmitHnSbmemChkOnto(pfx, other_off, self_off, acc) {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", (pfx + "_mmap")), movRm(10n, 5n, other_off), movRi(11n, 0n), cmpRi(10n, 64n), jcc("e", (pfx + "_obok")), movRr(11n, 10n), shlRi(11n, 3n), label((pfx + "_obok")), addRr(11n, 6n), movRm(10n, 5n, self_off), cmpRi(10n, 64n), jcc("e", (pfx + "_sbok")), shlRi(10n, 3n), addRr(11n, 10n), label((pfx + "_sbok")), cmpRi(11n, 67108864n), jcc("a", "rt_hn_vg_sbmem"), movRi(1n, 0n), movRgs(8n, 408n), cmpRr(12n, 8n), jcc("be", (pfx + "_usedok")), movRr(1n, 12n), subRr(1n, 8n), label((pfx + "_usedok")), movRgs(2n, 336n), cmpRr(1n, 2n), jcc("a", "rt_hn_vg_sbmem"), subRr(2n, 1n), cmpRr(11n, 2n), jcc("a", "rt_hn_vg_sbmem"), label((pfx + "_mmap")));
}

/** Emits rt_has_nan internal helpers: rt_hn_cand (child NaN/container filter), rt_hn_vgrow (visited rehash), and rt_hn_spush (worklist grow). */
function xaRtEmitHasNanHelpersOnto(acc) {
  return xaAsm(acc, label("rt_hn_cand"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_hnc_push"), cmpRi(0n, 5n), jcc("ne", "rt_hnc_skip"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("e", "rt_hnc_f64"), cmpRi(0n, 104n), jcc("e", "rt_hnc_push"), cmpRi(0n, 168n), jcc("e", "rt_hnc_push"), cmpRi(0n, 232n), jcc("e", "rt_hnc_push"), cmpRi(0n, 56n), jcc("e", "rt_hnc_push"), cmpRi(0n, 88n), jcc("e", "rt_hnc_push"), cmpRi(0n, 120n), jcc("e", "rt_hnc_push"), label("rt_hnc_skip"), movRi(0n, 0n), ret(), label("rt_hnc_push"), movRi(0n, 1n), ret(), label("rt_hnc_f64"), movsdXm(0n, 7n, 3n), ucomisdXx(0n, 0n), jcc("b", "rt_hnc_nan"), movRi(0n, 0n), ret(), label("rt_hnc_nan"), movRi(0n, 2n), ret(), label("rt_hn_vgrow"), movRm(9n, 5n, -48n), cmpRi(9n, 67108864n), jcc("ae", "rt_hn_vg_oom"), cmpRi(9n, 64n), jcc("ne", "rt_hn_vg_dbl"), movRi(6n, 512n), jmp("rt_hn_vg_capok"), label("rt_hn_vg_dbl"), movRr(6n, 9n), shlRi(6n, 1n), label("rt_hn_vg_capok"), shlRi(6n, 3n), xaRtEmitHnSbmemChkOnto("rt_hn_vg", -72n, -48n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("e", "rt_hn_vg_oom"), cmpRi(0n, -4096n), jcc("a", "rt_hn_vg_oom"), movRr(6n, 0n), movRm(7n, 5n, -40n), movRm(8n, 5n, -48n), cmpRi(8n, 64n), jcc("ne", "rt_hn_vg_nc2"), movRi(9n, 512n), jmp("rt_hn_vg_ncok"), label("rt_hn_vg_nc2"), movRr(9n, 8n), shlRi(9n, 1n), label("rt_hn_vg_ncok"), movRr(10n, 9n), subRi(10n, 1n), movRi(11n, 0n), label("rt_hn_vg_rloop"), cmpRr(11n, 8n), jcc("ae", "rt_hn_vg_rdone"), movRx64(2n, 7n, 11n), cmpRi(2n, 0n), jcc("e", "rt_hn_vg_rnext"), movRr(0n, 2n), shrRi(0n, 3n), movRr(1n, 0n), shrRi(1n, 30n), xorRr(0n, 1n), movRi(1n, 11400714819323198485n), imulRr(0n, 1n), andRr(0n, 10n), label("rt_hn_vg_rprobe"), movRx64(1n, 6n, 0n), cmpRi(1n, 0n), jcc("e", "rt_hn_vg_rins"), addRi(0n, 1n), andRr(0n, 10n), jmp("rt_hn_vg_rprobe"), label("rt_hn_vg_rins"), movXr64(6n, 0n, 2n), label("rt_hn_vg_rnext"), addRi(11n, 1n), jmp("rt_hn_vg_rloop"), label("rt_hn_vg_rdone"), movMr(5n, -40n, 6n), movMr(5n, -48n, 9n), cmpRi(8n, 64n), jcc("e", "rt_hn_vg_ret0"), movRr(6n, 8n), shlRi(6n, 3n), movRi(0n, 11n), syscall(), label("rt_hn_vg_ret0"), movRi(0n, 0n), ret(), label("rt_hn_vg_oom"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_hn_vg_sbmem"), movRi(0n, 4n), ret(), label("rt_hn_vg_sbmem"), movRi(0n, 3n), ret(), label("rt_hn_spush"), movRm(8n, 5n, -80n), movRm(9n, 5n, -72n), cmpRr(8n, 9n), jcc("ae", "rt_hn_sgrow"), movRm(10n, 5n, -64n), movXr64(10n, 8n, 7n), addRi(8n, 1n), movMr(5n, -80n, 8n), movRi(0n, 0n), ret(), label("rt_hn_sgrow"), movMr(5n, -88n, 7n), cmpRi(9n, 67108864n), jcc("ae", "rt_hn_vg_oom"), cmpRi(9n, 64n), jcc("ne", "rt_hn_sg_dbl"), movRi(6n, 512n), jmp("rt_hn_sg_capok"), label("rt_hn_sg_dbl"), movRr(6n, 9n), shlRi(6n, 1n), label("rt_hn_sg_capok"), shlRi(6n, 3n), xaRtEmitHnSbmemChkOnto("rt_hn_sg", -48n, -72n), movRi(0n, 9n), movRi(7n, 0n), movRi(2n, 3n), movRi(10n, 34n), movRi(8n, -1n), movRi(9n, 0n), syscall(), cmpRi(0n, 0n), jcc("e", "rt_hn_vg_oom"), cmpRi(0n, -4096n), jcc("a", "rt_hn_vg_oom"), movRr(6n, 0n), movRm(7n, 5n, -64n), movRm(8n, 5n, -72n), movRm(10n, 5n, -80n), movRi(11n, 0n), label("rt_hn_sg_cp"), cmpRr(11n, 10n), jcc("ae", "rt_hn_sg_cpdone"), movRx64(2n, 7n, 11n), movXr64(6n, 11n, 2n), addRi(11n, 1n), jmp("rt_hn_sg_cp"), label("rt_hn_sg_cpdone"), cmpRi(8n, 64n), jcc("ne", "rt_hn_sg_nc2"), movRi(9n, 512n), jmp("rt_hn_sg_ncok"), label("rt_hn_sg_nc2"), movRr(9n, 8n), shlRi(9n, 1n), label("rt_hn_sg_ncok"), movMr(5n, -64n, 6n), movMr(5n, -72n, 9n), cmpRi(8n, 64n), jcc("e", "rt_hn_sg_store"), movRr(6n, 8n), shlRi(6n, 3n), movRi(0n, 11n), syscall(), label("rt_hn_sg_store"), movRm(7n, 5n, -88n), movRm(8n, 5n, -80n), movRm(10n, 5n, -64n), movXr64(10n, 8n, 7n), addRi(8n, 1n), movMr(5n, -80n, 8n), movRi(0n, 0n), ret());
}

/** Emits DAG/cycle-safe O(|V|) rt_has_nan(rdi) returning 1 iff a container transitively contains any IEEE NaN, else 0. */
function xaRtEmitHasNanOnto(acc) {
  return xaAsm(acc, xaRtEmitHasNanHelpersOnto, label("rt_has_nan"), movRgs(0n, 504n), cmpRi(0n, 0n), jcc("e", "rt_hn_stkok"), leaRm(1n, 4n, -1152n), cmpRr(1n, 0n), jcc("be", "rt_sb_stack_err"), label("rt_hn_stkok"), xaRtProWith(3n, 1088n), movRr(3n, 7n), leaRm(8n, 5n, -608n), movMr(5n, -40n, 8n), movRi(9n, 64n), movMr(5n, -48n, 9n), movRi(0n, 0n), movMr(5n, -56n, 0n), leaRm(10n, 5n, -1120n), movMr(5n, -64n, 10n), movMr(5n, -72n, 9n), movMr(5n, -80n, 0n), movMr(5n, -96n, 0n), movRi(1n, 0n), label("rt_hn_zloop"), cmpRi(1n, 64n), jcc("ae", "rt_hn_main"), movXr64(8n, 1n, 0n), addRi(1n, 1n), jmp("rt_hn_zloop"), label("rt_hn_skip"), movRi(3n, 0n), label("rt_hn_main"), cmpRi(3n, 0n), jcc("ne", "rt_hn_have_cur"), movRm(1n, 5n, -80n), cmpRi(1n, 0n), jcc("e", "rt_hn_done"), subRi(1n, 1n), movMr(5n, -80n, 1n), movRm(8n, 5n, -64n), movRx64(3n, 8n, 1n), label("rt_hn_have_cur"), movRi(10n, 1n), xaRtEmitHnFuelOnto("rt_hn_fok1"), movRm(8n, 5n, -40n), movRm(9n, 5n, -48n), movRr(10n, 9n), subRi(10n, 1n), movRr(0n, 3n), shrRi(0n, 3n), movRr(1n, 0n), shrRi(1n, 30n), xorRr(0n, 1n), movRi(1n, 11400714819323198485n), imulRr(0n, 1n), andRr(0n, 10n), label("rt_hn_vprobe"), movRx64(1n, 8n, 0n), cmpRr(1n, 3n), jcc("e", "rt_hn_skip"), cmpRi(1n, 0n), jcc("e", "rt_hn_vins"), addRi(0n, 1n), andRr(0n, 10n), jmp("rt_hn_vprobe"), label("rt_hn_vins"), movRm(11n, 5n, -56n), movRr(2n, 11n), shlRi(2n, 1n), cmpRr(2n, 9n), jcc("b", "rt_hn_vstore"), call("rt_hn_vgrow"), cmpRi(0n, 0n), jcc("ne", "rt_hn_err_code"), movRm(8n, 5n, -40n), movRm(9n, 5n, -48n), movRr(10n, 9n), subRi(10n, 1n), movRr(0n, 3n), shrRi(0n, 3n), movRr(1n, 0n), shrRi(1n, 30n), xorRr(0n, 1n), movRi(1n, 11400714819323198485n), imulRr(0n, 1n), andRr(0n, 10n), label("rt_hn_vprobe2"), movRx64(1n, 8n, 0n), cmpRi(1n, 0n), jcc("e", "rt_hn_vstore2"), addRi(0n, 1n), andRr(0n, 10n), jmp("rt_hn_vprobe2"), label("rt_hn_vstore2"), movRm(11n, 5n, -56n), label("rt_hn_vstore"), movXr64(8n, 0n, 3n), addRi(11n, 1n), movMr(5n, -56n, 11n), movRr(0n, 3n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_hn_pair"), cmpRi(0n, 5n), jcc("ne", "rt_hn_skip"), movRm(8n, 3n, -5n), movRr(9n, 8n), andRi(9n, 248n), cmpRi(9n, 216n), jcc("e", "rt_hn_f64"), cmpRi(9n, 56n), jcc("e", "rt_hn_f64v"), cmpRi(9n, 88n), jcc("e", "rt_hn_f32v"), cmpRi(9n, 120n), jcc("e", "rt_hn_f64s"), cmpRi(9n, 168n), jcc("e", "rt_hn_map"), cmpRi(9n, 104n), jcc("e", "rt_hn_vec"), cmpRi(9n, 232n), jcc("e", "rt_hn_hnode"), jmp("rt_hn_skip"), label("rt_hn_pair"), movRm(7n, 3n, 7n), call("rt_hn_cand"), cmpRi(0n, 2n), jcc("e", "rt_hn_found"), cmpRi(0n, 1n), jcc("ne", "rt_hn_pair_cdr"), call("rt_hn_spush"), cmpRi(0n, 0n), jcc("ne", "rt_hn_err_code"), label("rt_hn_pair_cdr"), movRm(7n, 3n, 15n), call("rt_hn_cand"), cmpRi(0n, 2n), jcc("e", "rt_hn_found"), cmpRi(0n, 1n), jcc("ne", "rt_hn_skip"), movRr(3n, 7n), jmp("rt_hn_have_cur"), label("rt_hn_f64"), movsdXm(0n, 3n, 3n), ucomisdXx(0n, 0n), jcc("b", "rt_hn_found"), jmp("rt_hn_skip"), label("rt_hn_f64v"), movRm(15n, 3n, 3n), movRr(10n, 15n), shrRi(10n, 3n), addRi(10n, 1n), xaRtEmitHnFuelOnto("rt_hn_f64v_fok"), leaRm(14n, 3n, 11n), label("rt_hn_f64v_loop"), cmpRi(15n, 0n), jcc("le", "rt_hn_skip"), movsdXm(0n, 14n, 0n), ucomisdXx(0n, 0n), jcc("b", "rt_hn_found"), addRi(14n, 8n), subRi(15n, 1n), jmp("rt_hn_f64v_loop"), label("rt_hn_f32v"), movRm(15n, 3n, 3n), movRr(10n, 15n), shrRi(10n, 3n), addRi(10n, 1n), xaRtEmitHnFuelOnto("rt_hn_f32v_fok"), leaRm(14n, 3n, 11n), label("rt_hn_f32v_loop"), cmpRi(15n, 0n), jcc("le", "rt_hn_skip"), movssXm(0n, 14n, 0n), cvtss2sdXx(0n, 0n), ucomisdXx(0n, 0n), jcc("b", "rt_hn_found"), addRi(14n, 4n), subRi(15n, 1n), jmp("rt_hn_f32v_loop"), label("rt_hn_f64s"), movRr(15n, 8n), shrRi(15n, 8n), subRi(15n, 16n), shrRi(15n, 3n), movRr(10n, 15n), shrRi(10n, 3n), addRi(10n, 1n), xaRtEmitHnFuelOnto("rt_hn_f64s_fok"), movRm(7n, 3n, 3n), call("rt_hn_cand"), cmpRi(0n, 2n), jcc("e", "rt_hn_found"), cmpRi(0n, 1n), jcc("ne", "rt_hn_f64s_raw"), call("rt_hn_spush"), cmpRi(0n, 0n), jcc("ne", "rt_hn_err_code"), label("rt_hn_f64s_raw"), leaRm(14n, 3n, 11n), jmp("rt_hn_f64v_loop"), label("rt_hn_map"), movRm(0n, 3n, 3n), cmpRi(0n, 0n), jcc("le", "rt_hn_skip"), movRm(7n, 3n, 11n), cmpRi(7n, 7n), jcc("e", "rt_hn_skip"), movRr(3n, 7n), jmp("rt_hn_have_cur"), label("rt_hn_vec"), movRm(15n, 3n, 3n), jmp("rt_hn_bx_start"), label("rt_hn_hnode"), movRr(15n, 8n), shrRi(15n, 8n), subRi(15n, 16n), shrRi(15n, 3n), label("rt_hn_bx_start"), movRr(10n, 15n), addRi(10n, 1n), xaRtEmitHnFuelOnto("rt_hn_bx_fok"), leaRm(14n, 3n, 11n), label("rt_hn_bx_loop"), cmpRi(15n, 0n), jcc("le", "rt_hn_skip"), movRm(7n, 14n, 0n), addRi(14n, 8n), subRi(15n, 1n), call("rt_hn_cand"), cmpRi(0n, 2n), jcc("e", "rt_hn_found"), cmpRi(0n, 1n), jcc("ne", "rt_hn_bx_loop"), call("rt_hn_spush"), cmpRi(0n, 0n), jcc("ne", "rt_hn_err_code"), jmp("rt_hn_bx_loop"), label("rt_hn_found"), movRi(0n, 1n), movMr(5n, -96n, 0n), jmp("rt_hn_done"), label("rt_hn_err_fuel"), movRi(0n, 2n), movMr(5n, -96n, 0n), jmp("rt_hn_done"), label("rt_hn_err_code"), movMr(5n, -96n, 0n), label("rt_hn_done"), movRm(8n, 5n, -48n), cmpRi(8n, 64n), jcc("e", "rt_hn_unmap_s"), movRm(7n, 5n, -40n), movRr(6n, 8n), shlRi(6n, 3n), movRi(0n, 11n), syscall(), label("rt_hn_unmap_s"), movRm(8n, 5n, -72n), cmpRi(8n, 64n), jcc("e", "rt_hn_exit"), movRm(7n, 5n, -64n), movRr(6n, 8n), shlRi(6n, 3n), movRi(0n, 11n), syscall(), label("rt_hn_exit"), movRm(0n, 5n, -96n), cmpRi(0n, 1n), jcc("be", "rt_hn_ret"), movRm(15n, 5n, -32n), movRm(14n, 5n, -24n), movRm(3n, 5n, -16n), movRr(4n, 5n), pop(5n), cmpRi(0n, 2n), jcc("e", "rt_sandbox_fuel_err"), cmpRi(0n, 3n), jcc("e", "rt_sandbox_mem_err"), jmp("rt_gc_oom"), label("rt_hn_ret"), xaRtEpiOnto);
}

/** Emits rt_b_append, structural rt_equal_bool/rt_b_equal (strings, pairs, vecs, maps, slices, f64, bigints), rt_b_assoc, and member. */
function xaRtEmitAppendEqualOnto(acc) {
  return xaAsm(acc, label("rt_b_append"), cmpRi(7n, 0n), jcc("le", "rt_ret_nil"), xaRtProWith(5n, 16n), subRi(7n, 1n), movRx64(0n, 6n, 7n), movMr(5n, -40n, 0n), movMr(5n, -56n, 7n), movMr(5n, -64n, 6n), label("rt_app_outer"), movRm(1n, 5n, -56n), cmpRi(1n, 0n), jcc("le", "rt_app_done"), subRi(1n, 1n), movMr(5n, -56n, 1n), movRm(8n, 5n, -64n), movRx64(7n, 8n, 1n), call("rt_b_reverse"), movMr(5n, -48n, 0n), label("rt_app_in"), movRm(8n, 5n, -48n), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_app_outer"), movRm(7n, 8n, 7n), movRm(2n, 8n, 15n), movMr(5n, -48n, 2n), movRm(6n, 5n, -40n), call("rt_b_cons"), movMr(5n, -40n, 0n), jmp("rt_app_in"), label("rt_app_done"), movRm(0n, 5n, -40n), xaRtEpiOnto, xaRtEmitEqbDepthIncOnto, label("rt_eqb_loop"), call("rt_sandbox_tick"), xaRtEmitEqbSelfOnto, movRr(1n, 7n), andRi(1n, 7n), movRr(2n, 6n), andRi(2n, 7n), cmpRi(1n, 2n), jcc("ne", "rt_eqb_chkpair"), cmpRi(2n, 2n), jcc("ne", "rt_eqb_no"), movRm(8n, 7n, 6n), movRm(9n, 6n, 6n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), leaRm(7n, 7n, 14n), leaRm(6n, 6n, 14n), xaRtEmitEqbStrfuelOnto("rt_eqb_sfok1"), label("rt_eqb_str8"), cmpRi(8n, 8n), jcc("b", "rt_eqb_str_lt8"), label("rt_eqb_str8_lp"), movRm(0n, 7n, 0n), movRm(11n, 6n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_eqb_no"), addRi(7n, 8n), addRi(6n, 8n), subRi(8n, 8n), cmpRi(8n, 8n), jcc("ae", "rt_eqb_str8_lp"), cmpRi(8n, 0n), jcc("e", "rt_eqb_yes"), addRr(7n, 8n), addRr(6n, 8n), movRm(0n, 7n, -8n), movRm(11n, 6n, -8n), cmpRr(0n, 11n), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_yes"), label("rt_eqb_str_lt8"), cmpRi(8n, 4n), jcc("b", "rt_eqb_str1"), movRm32(0n, 7n, 0n), movRm32(11n, 6n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_eqb_no"), addRr(7n, 8n), addRr(6n, 8n), movRm32(0n, 7n, -4n), movRm32(11n, 6n, -4n), cmpRr(0n, 11n), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_yes"), label("rt_eqb_str1"), movRi(10n, 0n), label("rt_eqb_str"), cmpRr(10n, 8n), jcc("ae", "rt_eqb_yes"), movzxRx8(0n, 7n, 10n), movzxRx8(11n, 6n, 10n), cmpRr(0n, 11n), jcc("ne", "rt_eqb_no"), addRi(10n, 1n), jmp("rt_eqb_str"), label("rt_eqb_chkpair"), cmpRi(1n, 1n), jcc("ne", "rt_eqb_chkvec"), cmpRi(2n, 1n), jcc("ne", "rt_eqb_no"), movRm(8n, 7n, 7n), movRm(9n, 6n, 7n), xaRtEmitEqbIdentityOnto(8n, 9n, 1n, "rt_eqb_cdr", "rt_eqb_car"), push(7n), push(6n), movRr(7n, 8n), movRr(6n, 9n), call("rt_equal_bool"), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_eqb_no"), label("rt_eqb_cdr"), movRm(7n, 7n, 15n), movRm(6n, 6n, 15n), jmp("rt_eqb_loop"), label("rt_eqb_chkvec"), cmpRi(1n, 5n), jcc("ne", "rt_eqb_chkbig"), cmpRi(2n, 5n), jcc("ne", "rt_eqb_no"), movRm(8n, 7n, -5n), andRi(8n, 248n), movRm(9n, 6n, -5n), andRi(9n, 248n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_cross"), cmpRi(8n, 72n), jcc("e", "rt_eqb_pid"), cmpRi(8n, 168n), jcc("e", "rt_eqb_map"), cmpRi(8n, 200n), jcc("e", "rt_eqb_slice"), cmpRi(8n, 216n), jcc("e", "rt_eqb_f64"), cmpRi(8n, 120n), jcc("e", "rt_eqb_f64s"), cmpRi(8n, 136n), jcc("e", "rt_eqb_i64v"), cmpRi(8n, 56n), jcc("e", "rt_eqb_f64v"), cmpRi(8n, 152n), jcc("e", "rt_eqb_i64s"), cmpRi(8n, 176n), jcc("e", "rt_eqb_no"), xaRtEmitEqbPvecDispOnto, cmpRi(8n, 104n), jcc("ne", "rt_eqb_no"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), movRi(1n, 0n), label("rt_eqb_vloop"), call("rt_sandbox_tick"), cmpRr(1n, 8n), jcc("ae", "rt_eqb_yes"), movRx64(9n, 7n, 1n), movRx64(10n, 6n, 1n), xaRtEmitEqbIdentityOnto(9n, 10n, 0n, "rt_eqb_vnext", "rt_eqb_vchild"), push(7n), push(6n), push(1n), push(8n), movRr(7n, 9n), movRr(6n, 10n), call("rt_equal_bool"), pop(8n), pop(1n), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_eqb_no"), label("rt_eqb_vnext"), addRi(1n, 1n), jmp("rt_eqb_vloop"), label("rt_eqb_pid"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("e", "rt_eqb_yes"), jmp("rt_eqb_no"), label("rt_eqb_map"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), cmpRi(8n, 0n), jcc("e", "rt_eqb_yes"), jmp("rt_map_equal_bool"), label("rt_eqb_slice"), movRm(8n, 7n, 19n), movRm(9n, 6n, 19n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), movRm(1n, 7n, 11n), movRm(7n, 7n, 3n), leaRm(7n, 7n, 14n), addRr(7n, 1n), movRm(2n, 6n, 11n), movRm(6n, 6n, 3n), leaRm(6n, 6n, 14n), addRr(6n, 2n), xaRtEmitEqbStrfuelOnto("rt_eqb_sfok2"), jmp("rt_eqb_str8"), label("rt_eqb_f64"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), movqXr(0n, 8n), movqXr(1n, 9n), ucomisdXx(0n, 1n), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), jmp("rt_eqb_yes"), xaRtEmitEqbExtraOnto, label("rt_eqb_chkbig"), cmpRi(1n, 6n), jcc("ne", "rt_eqb_no"), cmpRi(2n, 6n), jcc("ne", "rt_eqb_no"), call("rt_cmp"), cmpRi(0n, 0n), jcc("e", "rt_eqb_yes"), label("rt_eqb_no"), xaRtEmitEqbRetValOnto("rt_eqb_r0_no", 0n), ret(), label("rt_eqb_yes"), xaRtEmitEqbRetValOnto("rt_eqb_r0_yes", 1n), ret(), label("rt_b_equal"), call("rt_equal_bool"), cmpRi(0n, 0n), jcc("ne", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_assoc"), label("rt_ass_loop"), call("rt_sandbox_tick"), movRr(1n, 6n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_ret_nil"), movRm(8n, 6n, 7n), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_ass_next"), movRm(9n, 8n, 7n), xaRtEmitEqbIdentityOnto(7n, 9n, 1n, "rt_ass_hit", "rt_ass_cmp"), push(7n), push(6n), push(8n), movRr(6n, 9n), call("rt_equal_bool"), pop(8n), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_ass_next"), label("rt_ass_hit"), movRr(0n, 8n), ret(), label("rt_ass_next"), movRm(6n, 6n, 15n), jmp("rt_ass_loop"), xaSysEmitGroup("member"), xaRtEmitHasNanOnto);
}

/** Emits element comparison between a raw i64 struct slot (subtag 152) and a boxed fixnum/2-limb BigInt in a generic vec. */
function xaRtEmitEqbCross152ElemOnto(acc) {
  return xaAsm(acc, testRi(10n, 7n), jcc("ne", "rt_eqb_c152_big"), sarRi(10n, 3n), cmpRr(9n, 10n), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_152_104_next"), label("rt_eqb_c152_big"), movRr(11n, 10n), andRi(11n, 7n), cmpRi(11n, 6n), jcc("ne", "rt_eqb_no"), movRm(11n, 10n, 10n), cmpRi(11n, 2n), jcc("a", "rt_eqb_no"), movRi(0n, 0n), cmpRi(11n, 0n), jcc("le", "rt_eqb_c152_bsign"), leaRm(2n, 10n, 18n), push(11n), movRi(11n, 0n), movRx32(0n, 2n, 11n), pop(11n), cmpRi(11n, 1n), jcc("e", "rt_eqb_c152_bsign"), movRi(11n, 1n), movRx32(2n, 2n, 11n), shlRi(2n, 32n), orRr(0n, 2n), label("rt_eqb_c152_bsign"), movRm(11n, 10n, 2n), cmpRi(11n, 0n), jcc("l", "rt_eqb_c152_bneg"), cmpRi(9n, 0n), jcc("l", "rt_eqb_no"), cmpRr(9n, 0n), jcc("ne", "rt_eqb_no"), jmp("rt_eqb_152_104_next"), label("rt_eqb_c152_bneg"), cmpRi(9n, 0n), jcc("ge", "rt_eqb_no"), negR(9n), cmpRr(9n, 0n), jcc("ne", "rt_eqb_no"));
}

/** Emits element comparison between a raw f64 struct slot (subtag 120) and a boxed f64 (subtag 216) in a generic vec. */
function xaRtEmitEqbCross120ElemOnto(acc) {
  return xaAsm(acc, movRr(11n, 10n), andRi(11n, 7n), cmpRi(11n, 5n), jcc("ne", "rt_eqb_no"), movRm(11n, 10n, -5n), andRi(11n, 248n), cmpRi(11n, 216n), jcc("ne", "rt_eqb_no"), movRm(10n, 10n, 3n), movqXr(0n, 9n), movqXr(1n, 10n), ucomisdXx(0n, 1n), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"));
}

/** Emits cross-representation structural equality between a specialized unboxed struct (152/120) and a boxed vec (104). */
function xaRtEmitEqbCrossStructOnto(lbl, is_152, acc) {
  const buf = xaAsm(acc, label(lbl));
  const buf_2 = xaAsm(buf, movRm(8n, 7n, -5n));
  const buf_3 = xaAsm(buf_2, shrRi(8n, 8n));
  const buf_4 = xaAsm(buf_3, subRi(8n, 8n));
  const buf_5 = xaAsm(buf_4, shrRi(8n, 3n));
  const buf_6 = xaAsm(buf_5, movRm(9n, 6n, 3n));
  const buf_7 = xaAsm(buf_6, cmpRr(8n, 9n));
  const buf_8 = xaAsm(buf_7, jcc("ne", "rt_eqb_no"));
  const buf_9 = xaAsm(buf_8, movRm(10n, 7n, 3n));
  const buf_10 = xaAsm(buf_9, movRm(11n, 6n, 11n));
  const buf_11 = xaAsm(buf_10, cmpRr(10n, 11n));
  const buf_12 = xaAsm(buf_11, jcc("e", (lbl + "_vstart")));
  const buf_13 = xaAsm(buf_12, push(7n));
  const buf_14 = xaAsm(buf_13, push(6n));
  const buf_15 = xaAsm(buf_14, push(8n));
  const buf_16 = xaAsm(buf_15, movRr(7n, 10n));
  const buf_17 = xaAsm(buf_16, movRr(6n, 11n));
  const buf_18 = xaAsm(buf_17, call("rt_equal_bool"));
  const buf_19 = xaAsm(buf_18, pop(8n));
  const buf_20 = xaAsm(buf_19, pop(6n));
  const buf_21 = xaAsm(buf_20, pop(7n));
  const buf_22 = xaAsm(buf_21, cmpRi(0n, 0n));
  const buf_23 = xaAsm(buf_22, jcc("e", "rt_eqb_no"));
  const buf_24 = xaAsm(buf_23, label((lbl + "_vstart")));
  const buf_25 = xaAsm(buf_24, movRi(1n, 1n));
  const buf_26 = xaAsm(buf_25, label((lbl + "_loop")));
  const buf_27 = xaAsm(buf_26, cmpRr(1n, 8n));
  const buf_28 = xaAsm(buf_27, jcc("ae", "rt_eqb_yes"));
  const buf_29 = xaAsm(buf_28, leaRm(10n, 7n, 3n));
  const buf_30 = xaAsm(buf_29, movRx64(9n, 10n, 1n));
  const buf_31 = xaAsm(buf_30, leaRm(11n, 6n, 11n));
  const buf_32 = xaAsm(buf_31, movRx64(10n, 11n, 1n));
  return xaAsm(((is_152 === 1n) ? xaRtEmitEqbCross152ElemOnto(buf_32) : xaRtEmitEqbCross120ElemOnto(buf_32)), label((lbl + "_next")), addRi(1n, 1n), jmp((lbl + "_loop")));
}

/** Emits structural equality handlers for cross-representation structs, unboxed f64/i64 structs, i64-vecs, and packed vecs. */
function xaRtEmitEqbExtraOnto(acc) {
  return xaAsm(acc, label("rt_eqb_cross"), cmpRi(8n, 152n), jcc("ne", "rt_eqb_cx_a104"), cmpRi(9n, 104n), jcc("e", "rt_eqb_152_104"), jmp("rt_eqb_no"), label("rt_eqb_cx_a104"), cmpRi(8n, 104n), jcc("ne", "rt_eqb_cx_a120"), cmpRi(9n, 152n), jcc("ne", "rt_eqb_cx_b120"), movRr(10n, 7n), movRr(7n, 6n), movRr(6n, 10n), jmp("rt_eqb_152_104"), label("rt_eqb_cx_b120"), cmpRi(9n, 120n), jcc("ne", "rt_eqb_no"), movRr(10n, 7n), movRr(7n, 6n), movRr(6n, 10n), jmp("rt_eqb_120_104"), label("rt_eqb_cx_a120"), cmpRi(8n, 120n), jcc("ne", "rt_eqb_no"), cmpRi(9n, 104n), jcc("e", "rt_eqb_120_104"), jmp("rt_eqb_no"), xaRtEmitEqbCrossStructOnto("rt_eqb_152_104", 1n), xaRtEmitEqbCrossStructOnto("rt_eqb_120_104", 0n), label("rt_eqb_f64s"), movRm(8n, 7n, -5n), movRm(9n, 6n, -5n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), movRm(0n, 7n, 3n), movRm(1n, 6n, 3n), cmpRr(0n, 1n), jcc("e", "rt_eqb_f64s_vals"), push(7n), push(6n), push(8n), movRr(7n, 0n), movRr(6n, 1n), call("rt_equal_bool"), pop(8n), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_eqb_no"), label("rt_eqb_f64s_vals"), shrRi(8n, 8n), subRi(8n, 16n), shrRi(8n, 3n), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), movRi(1n, 0n), label("rt_eqb_f64s_loop"), cmpRr(1n, 8n), jcc("ae", "rt_eqb_yes"), movRx64(9n, 7n, 1n), movRx64(10n, 6n, 1n), movqXr(0n, 9n), movqXr(1n, 10n), ucomisdXx(0n, 1n), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), addRi(1n, 1n), jmp("rt_eqb_f64s_loop"), label("rt_eqb_i64v"), movRm(8n, 7n, -5n), movRm(9n, 6n, -5n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), movRi(1n, 0n), label("rt_i64v_eq_loop"), cmpRr(1n, 8n), jcc("ae", "rt_eqb_yes"), movRx64(9n, 7n, 1n), movRx64(10n, 6n, 1n), cmpRr(9n, 10n), jcc("ne", "rt_eqb_no"), addRi(1n, 1n), jmp("rt_i64v_eq_loop"), xaRtEmitEqbI64sOnto);
}

/** Dispatches tag-5 subtags 88 (f32-vec), 184 (i32-vec), and 248 (u8-vec) to their equality loops. */
function xaRtEmitEqbPvecDispOnto(acc) {
  return xaAsm(acc, cmpRi(8n, 88n), jcc("e", "rt_eqb_f32v"), cmpRi(8n, 184n), jcc("e", "rt_eqb_i32v"), cmpRi(8n, 248n), jcc("e", "rt_eqb_u8v"));
}

/** Emits length-checked raw byte-equality dispatch for i32-vec and u8-vec by reusing the 8-byte string loop. */
function xaRtEmitEqbRawpvecOnto(lbl, shift, acc) {
  const buf = xaAsm(acc, label(lbl));
  const buf_2 = xaAsm(buf, movRm(8n, 7n, 3n));
  const buf_3 = xaAsm(buf_2, movRm(9n, 6n, 3n));
  const buf_4 = xaAsm(buf_3, cmpRr(8n, 9n));
  const buf_5 = xaAsm(buf_4, jcc("ne", "rt_eqb_no"));
  return xaAsm(((shift > 0n) ? xaAsm(buf_5, shlRi(8n, shift)) : buf_5), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), jmp("rt_eqb_str8"));
}

/** Emits equality loops for i32-vec, u8-vec, and IEEE-754 f32-vec (rejecting NaN, treating -0.0 == +0.0). */
function xaRtEmitEqbPvecOnto(acc) {
  return xaAsm(acc, xaRtEmitEqbRawpvecOnto("rt_eqb_i32v", 2n), xaRtEmitEqbRawpvecOnto("rt_eqb_u8v", 0n), label("rt_eqb_f32v"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), xaRtEmitSimdFuelOnto(8n, 1n, "rt_eqbf32_fok"), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), label("rt_eqb_f32v_loop"), cmpRi(8n, 0n), jcc("e", "rt_eqb_yes"), movssXm(0n, 7n, 0n), cvtss2sdXx(0n, 0n), movssXm(1n, 6n, 0n), cvtss2sdXx(1n, 1n), ucomisdXx(0n, 1n), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), addRi(7n, 4n), addRi(6n, 4n), subRi(8n, 1n), jmp("rt_eqb_f32v_loop"));
}

/** Chains f64-vec/packed-vec equality with raw all-i64 struct (subtag 152) structural equality. */
function xaRtEmitEqbI64sOnto(acc) {
  return xaAsm(xaRtEmitEqbPvecOnto(xaRtEmitEqbF64vOnto(acc)), label("rt_eqb_i64s"), movRm(8n, 7n, -5n), movRm(9n, 6n, -5n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), movRm(0n, 7n, 3n), movRm(1n, 6n, 3n), cmpRr(0n, 1n), jcc("e", "rt_eqb_i64s_vals"), push(7n), push(6n), push(8n), movRr(7n, 0n), movRr(6n, 1n), call("rt_equal_bool"), pop(8n), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_eqb_no"), label("rt_eqb_i64s_vals"), shrRi(8n, 8n), subRi(8n, 16n), shrRi(8n, 3n), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), movRi(1n, 0n), label("rt_eqb_i64s_loop"), cmpRr(1n, 8n), jcc("ae", "rt_eqb_yes"), movRx64(9n, 7n, 1n), movRx64(10n, 6n, 1n), cmpRr(9n, 10n), jcc("ne", "rt_eqb_no"), addRi(1n, 1n), jmp("rt_eqb_i64s_loop"));
}

/** Emits mutable cell/closure allocators (rt_alloc_cell, rt_alloc_clo), indirect rt_call_clo dispatch, and funcall/apply/unwind. */
function xaRtEmitClosuresApplyOnto(acc) {
  return xaAsm(acc, label("rt_alloc_cell"), xaRtProWith(4n, 0n), movMr(5n, -40n, 7n), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4136n), movMr(0n, 0n, 1n), movRm(7n, 5n, -40n), movMr(0n, 8n, 7n), addRi(0n, 5n), xaRtEpiOnto, label("rt_alloc_clo"), xaRtProWith(4n, 32n), movMr(5n, -40n, 1n), movMr(5n, -48n, 7n), movMr(5n, -56n, 6n), movMr(5n, -64n, 2n), movRr(7n, 2n), shlRi(7n, 3n), addRi(7n, 40n), movMr(5n, -72n, 7n), call("rt_alloc"), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 32n), movMr(0n, 0n, 2n), movRm(1n, 5n, -48n), movMr(0n, 8n, 1n), movRm(1n, 5n, -56n), movMr(0n, 16n, 1n), movRm(8n, 5n, -64n), movMr(0n, 24n, 8n), movRm(1n, 5n, -40n), movMr(0n, 32n, 1n), movRi(1n, 0n), movRi(2n, 7n), leaRm(9n, 0n, 40n), label("rt_aclo_init"), cmpRr(1n, 8n), jcc("ae", "rt_aclo_done"), movXr64(9n, 1n, 2n), addRi(1n, 1n), jmp("rt_aclo_init"), label("rt_aclo_done"), addRi(0n, 4n), xaRtEpiOnto, label("rt_call_clo"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_err_notfn"), movRr(10n, 7n), movRm(11n, 10n, 4n), movRm(0n, 10n, 12n), cmpRi(0n, -1n), jcc("ne", "rt_cclo_fixed"), movRr(7n, 6n), movRr(6n, 2n), jmpR(11n), label("rt_cclo_fixed"), cmpRr(0n, 6n), jcc("ne", "rt_err_arity_clo"), cmpRi(6n, 6n), jcc("le", "rt_cclo_regs"), movRgs(8n, 0n), addRi(8n, 512n), movRr(1n, 6n), xaRtEmitCcloXcapOnto, movGsr(200n, 1n), movRi(9n, 0n), label("rt_cclo_xloop"), cmpRr(9n, 1n), jcc("ae", "rt_cclo_regs"), movRr(0n, 9n), addRi(0n, 6n), movRx64(7n, 2n, 0n), movXr64(8n, 9n, 7n), addRi(9n, 1n), jmp("rt_cclo_xloop"), label("rt_cclo_regs"), movRr(0n, 2n), cmpRi(6n, 1n), jcc("l", "rt_cclo_go"), movRm(7n, 0n, 0n), cmpRi(6n, 2n), jcc("l", "rt_cclo_go"), movRr(1n, 6n), movRm(6n, 0n, 8n), cmpRi(1n, 3n), jcc("l", "rt_cclo_go"), movRm(2n, 0n, 16n), cmpRi(1n, 4n), jcc("l", "rt_cclo_go"), cmpRi(1n, 5n), jcc("l", "rt_cclo_4"), movRm(8n, 0n, 32n), cmpRi(1n, 6n), jcc("l", "rt_cclo_4"), movRm(9n, 0n, 40n), label("rt_cclo_4"), movRm(1n, 0n, 24n), label("rt_cclo_go"), jmpR(11n), label("rt_err_notfn"), leaRip(7n, "rt_msg_not_fn"), jmp("rt_fatal"), label("rt_err_arity"), leaRip(7n, "rt_msg_arity"), jmp("rt_fatal"), xaAirRtEmitTailGuardX64Onto, xaRtEmitFuncallApplyUnwindOnto);
}

/** Increments the rt_apply_list argument counter and diverts to the streaming rt_ap_big path above 1030 args. */
function xaRtEmitAlCntChkOnto(acc) {
  return xaAsm(acc, addRi(8n, 1n), cmpRi(8n, 1030n), jcc("a", "rt_al_big"));
}

/** Verifies the argument list passed to rt_apply_list is nil-terminated, trapping via rt_al_notlist on dotted lists. */
function xaRtEmitAlNilChkOnto(acc) {
  const buf = xaAsm(acc, cmpRi(9n, 7n));
  return xaAsm(buf, jcc("ne", "rt_al_notlist"));
}

/** Checks whether explicit prefix arguments to rt_b_apply already exceed the 1030-arg stack spill cap. */
function xaRtEmitApPfxChkOnto(acc) {
  return xaAsm(acc, subRi(10n, 2n), cmpRi(10n, 1030n), jcc("a", "rt_ap_big"));
}

/** Charges a sandbox tick per tail-list element in rt_b_apply and diverts to rt_ap_big above 1030 total args. */
function xaRtEmitApCntStepOnto(acc) {
  return xaAsm(acc, call("rt_sandbox_tick"), addRi(8n, 1n), cmpRi(8n, 1030n), jcc("a", "rt_ap_big"));
}

/** Verifies the trailing list argument to rt_b_apply ends in nil, trapping via rt_ap_notlist otherwise. */
function xaRtEmitApNilChkOnto(acc) {
  const buf = xaAsm(acc, cmpRi(2n, 7n));
  return xaAsm(buf, jcc("ne", "rt_ap_notlist"));
}

/** Checks the TLS stack guard limit (gs:[504]) before dynamically allocating an apply argument array on the stack. */
function xaRtEmitApplyStkChkOnto(oklbl, acc) {
  return xaAsm(acc, movRgs(1n, 504n), cmpRi(1n, 0n), jcc("e", oklbl), addRr(1n, 0n), addRi(1n, 32n), cmpRr(4n, 1n), jcc("be", "rt_sb_stack_err"), label(oklbl));
}

/** Ensures 16-byte stack alignment before invoking rt_call_clo from a dynamic stack-allocated argument buffer. */
function xaRtEmitCallAlignedOnto(lbl, acc) {
  return xaAsm(acc, movRr(0n, 4n), testRi(0n, 15n), jcc("e", lbl), subRi(4n, 8n), label(lbl), call("rt_call_clo"));
}

/** Emits the 16-byte aligned rt_call_clo invocation for rt_apply_list. */
function xaRtEmitAlCallAlignedOnto(acc) {
  return xaRtEmitCallAlignedOnto("rt_al_aligned", acc);
}

/** Emits rt_b_funcall, rt_apply_list, rt_b_apply (with MV frame adjustment), and catch-return rt_unwind_return (with arena unwind). */
function xaRtEmitFuncallApplyUnwindOnto(acc) {
  return xaAsm(acc, label("rt_b_funcall"), cmpRi(7n, 1n), jcc("l", "rt_err_funcall_few"), movRr(2n, 6n), addRi(2n, 8n), movRr(0n, 7n), subRi(0n, 1n), movRm(7n, 6n, 0n), movRr(6n, 0n), jmp("rt_call_clo"), label("rt_apply_list"), xaRtProWith(4n, 0n), movMr(5n, -40n, 7n), movRi(8n, 0n), movRr(9n, 6n), label("rt_al_cnt"), movRr(1n, 9n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_al_alloc"), xaRtEmitAlCntChkOnto, movRm(9n, 9n, 15n), jmp("rt_al_cnt"), label("rt_al_alloc"), xaRtEmitAlNilChkOnto, xaRtEmitApplyCapOnto, shlRi(0n, 3n), xaRtEmitApplyStkChkOnto("rt_al_stkok"), subRr(4n, 0n), movRr(0n, 8n), addRi(0n, 4n), movMr(5n, -8n, 0n), movRi(1n, 0n), movRr(9n, 6n), label("rt_al_fill"), cmpRr(1n, 8n), jcc("ae", "rt_al_go"), movRm(0n, 9n, 7n), movXr64(4n, 1n, 0n), movRm(9n, 9n, 15n), addRi(1n, 1n), jmp("rt_al_fill"), label("rt_al_go"), movRm(7n, 5n, -40n), movRr(6n, 8n), movRr(2n, 4n), xaRtEmitAlCallAlignedOnto, xaRtEpiOnto, label("rt_b_apply"), cmpRi(7n, 2n), jcc("l", "rt_err_apply_few"), xaRtProWith(4n, 0n), movRm(0n, 6n, 0n), movMr(5n, -40n, 0n), movRr(10n, 7n), movRr(11n, 7n), subRi(11n, 1n), movRx64(9n, 6n, 11n), xaRtEmitApPfxChkOnto, movRr(8n, 10n), movRr(2n, 9n), label("rt_ap_cnt"), movRr(1n, 2n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_ap_alloc"), xaRtEmitApCntStepOnto, movRm(2n, 2n, 15n), jmp("rt_ap_cnt"), label("rt_ap_alloc"), xaRtEmitApNilChkOnto, xaRtEmitApplyCapOnto, shlRi(0n, 3n), xaRtEmitApplyStkChkOnto("rt_ap_stkok"), subRr(4n, 0n), movRr(0n, 8n), addRi(0n, 4n), movMr(5n, -8n, 0n), movRi(1n, 0n), label("rt_ap_pfx"), cmpRr(1n, 10n), jcc("ae", "rt_ap_tail"), movRr(2n, 1n), addRi(2n, 1n), movRx64(0n, 6n, 2n), movXr64(4n, 1n, 0n), addRi(1n, 1n), jmp("rt_ap_pfx"), label("rt_ap_tail"), cmpRr(1n, 8n), jcc("ae", "rt_ap_go"), movRm(0n, 9n, 7n), movXr64(4n, 1n, 0n), movRm(9n, 9n, 15n), addRi(1n, 1n), jmp("rt_ap_tail"), label("rt_ap_go"), movRm(7n, 5n, -40n), movRr(6n, 8n), movRr(2n, 4n), xaRtEmitCallAlignedOnto("rt_ap_aligned"), movRgs(9n, 224n), cmpRr(9n, 4n), jcc("ne", "rt_ap_nomv"), leaRm(9n, 5n, 16n), movGsr(224n, 9n), label("rt_ap_nomv"), xaRtEpiOnto, label("rt_unwind_return"), xaRtEmitUnwindChkOnto, movRgs(0n, 65496n), cmpRi(0n, 0n), jcc("e", "rt_ur_noarena"), push(7n), push(9n), push(2n), push(1n), push(8n), movRr(10n, 4n), andRi(4n, -16n), push(10n), subRi(4n, 8n), movRm(7n, 9n, 8n), movRr(6n, 9n), call("rt_arena_unwind_to"), addRi(4n, 8n), pop(10n), movRr(4n, 10n), pop(8n), pop(1n), pop(2n), pop(9n), pop(7n), label("rt_ur_noarena"), movRm(10n, 9n, 0n), movGsr(208n, 10n), movRm(5n, 9n, 8n), movRm(4n, 9n, 16n), movRm(11n, 9n, 24n), movRr(0n, 7n), jmpR(11n));
}

/** Bounds extra closure arguments (>6) copied into the TLS overflow area to at most 1024 entries. */
function xaRtEmitCcloXcapOnto(acc) {
  return xaAsm(acc, subRi(1n, 6n), cmpRi(1n, 1024n), jcc("a", "rt_err_arity"));
}

/** Guards the total argument count in rt_apply_list/rt_b_apply against the 1030-argument stack limit. */
function xaRtEmitApplyCapOnto(acc) {
  return xaAsm(acc, cmpRi(8n, 1030n), jcc("a", "rt_ap_pfx_lim"), movRr(0n, 8n));
}

/** Loads the active catch frame from gs:[208] and traps to rt_bad_ret if catch-return has no enclosing handler. */
function xaRtEmitUnwindChkOnto(acc) {
  return xaAsm(acc, movRgs(9n, 208n), cmpRi(9n, 0n), jcc("e", "rt_bad_ret"));
}

/** Emits the rt_b_vec entry label and caps vector length at 33,554,432 elements. */
function xaRtEmitVecCapOnto(acc) {
  return xaAsm(acc, label("rt_b_vec"), cmpRi(7n, 33554432n), jcc("a", "rt_prim_oob"));
}

/** Records the tag field of a copied raw-f64 struct into the GC remembered set before returning the tagged pointer. */
function xaRtEmitVset120RemOnto(acc) {
  return xaAsm(acc, push(0n), leaRm(7n, 0n, 8n), movRm(6n, 0n, 8n), call("rt_rem_slot"), pop(0n), addRi(0n, 5n));
}

/** Initializes the 64-bit FNV-1a offset basis in rax XORed with the per-process randomized rt_hash_seed. */
function xaRtEmitFnvInitR11Onto(acc) {
  return xaAsm(acc, movRi(0n, -3750763034362895579n), movRrip(11n, "rt_hash_seed"), xorRr(0n, 11n));
}

/** Seeds immediate/identity hashing by XORing the input word in rdi with rt_hash_seed into rax. */
function xaRtEmitVhImmSeedOnto(acc) {
  return xaAsm(acc, movRr(0n, 7n), movRrip(8n, "rt_hash_seed"), xorRr(0n, 8n));
}

/** Rejects interior NUL bytes in the bytes-write-file path before entering the 5-root GC prologue. */
function xaRtEmitBwfNulOnto(acc) {
  return xaAsm(acc, push(7n), movRr(7n, 6n), call("rt_check_no_nul"), pop(7n), xaRtProWith(5n, 16n));
}

/** Packs the POSIX file mode with the bit-16 flag instructing rt_write_cstr_file to apply the caller-supplied mode. */
function xaRtEmitBwfModeOnto(acc) {
  const buf = xaAsm(acc, movRr(1n, 2n));
  return xaAsm(buf, orRi(1n, 65536n));
}

/** Validates the single argument of unary variadic fx- is a fixnum before negating it. */
function xaRtEmitFxsubv1ChkOnto(acc) {
  return xaAsm(acc, movRm(0n, 6n, 0n), testRi(0n, 7n), jcc("ne", "rt_err_not_num"));
}

/** Validates both arguments of binary variadic fx- are fixnums using a combined tag test. */
function xaRtEmitFxsubv2ChkOnto(acc) {
  return xaAsm(acc, movRm(1n, 6n, 8n), movRr(8n, 0n), orRr(8n, 1n), testRi(8n, 7n), jcc("ne", "rt_err_not_num"));
}

/** Rejects negative or >33,554,432 sizes in rt_b_i64_vec_make via rt_err_vsz_i64. */
function xaRtEmitI64vmCapOnto(acc) {
  return xaAsm(acc, jcc("l", "rt_err_vsz_i64"), cmpRi(7n, 33554432n), jcc("a", "rt_err_vsz_i64"));
}

/** Emits flat vector allocation (rt_b_vec), vec-ref, copy-on-write vec-set (dispatching 104/120/152), vec-len/vecp, and raw-struct interop. */
function xaRtEmitVecOpsOnto(acc) {
  return xaAsm(acc, xaSysEmitGroup("vec-head"), xaRtEmitVecCapOnto, movRr(8n, 7n), shlRi(8n, 3n), addRi(8n, 16n), movRr(10n, 12n), addRr(10n, 8n), cmpRr(10n, 13n), jcc("a", "rt_bvec_slow"), movRr(0n, 12n), movRr(12n, 10n), shlRi(8n, 8n), orRi(8n, 104n), movMr(0n, 0n, 8n), movMr(0n, 8n, 7n), movRr(1n, 7n), leaRm(7n, 0n, 16n), repMovsq(), addRi(0n, 5n), ret(), label("rt_bvec_slow"), xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRr(0n, 7n), shlRi(0n, 3n), addRi(0n, 16n), movMr(5n, -56n, 0n), movRr(7n, 0n), call("rt_alloc"), movRm(2n, 5n, -56n), shlRi(2n, 8n), orRi(2n, 104n), movMr(0n, 0n, 2n), movRm(1n, 5n, -40n), movMr(0n, 8n, 1n), leaRm(7n, 0n, 16n), movRm(6n, 5n, -48n), repMovsq(), movRr(7n, 0n), call("rt_vec_rem_chk"), xaRtEpiOnto, xaSysEmitGroup("vec-ref"), label("rt_b_vec_set"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_vset_bad"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_vset_104"), cmpRi(0n, 120n), jcc("e", "rt_vset_f64s"), cmpRi(0n, 152n), jcc("e", "rt_vset_i64s"), jmp("rt_err_vset_bad"), label("rt_vset_104"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_vset_pos"), addRr(6n, 1n), label("rt_vset_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 2n), movMr(5n, -56n, 6n), movMr(5n, -64n, 1n), movRr(7n, 1n), shlRi(7n, 3n), addRi(7n, 16n), call("rt_alloc"), movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -64n), addRi(1n, 2n), repMovsq(), movRm(2n, 5n, -48n), movRm(6n, 5n, -56n), leaRm(8n, 0n, 16n), movXr64(8n, 6n, 2n), movRr(7n, 0n), call("rt_vec_rem_chk"), xaRtEpiOnto, xaSysEmitGroup("vec-lenp"), xaRtEmitF64sVecInteropOnto);
}

/** Emits vec-ref/vec-set interop for unboxed all-f64 structs (subtag 120), preserving raw layout or widening to a boxed vec. */
function xaRtEmitF64sVecInteropOnto(acc) {
  return xaAsm(acc, label("rt_vref_f64s"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, -5n), shrRi(1n, 8n), subRi(1n, 8n), shrRi(1n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_vref120_pos"), addRr(6n, 1n), label("rt_vref120_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), cmpRi(6n, 0n), jcc("ne", "rt_vref120_f"), movRm(0n, 7n, 3n), ret(), label("rt_vref120_f"), leaRm(8n, 7n, 3n), movRx64(2n, 8n, 6n), jmp("rt_f64vec_box_r2"), label("rt_vset_f64s"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(8n, 7n, -5n), shrRi(8n, 8n), movRr(1n, 8n), subRi(1n, 8n), shrRi(1n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_vset120_pos"), addRr(6n, 1n), label("rt_vset120_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), cmpRi(6n, 0n), jcc("e", "rt_vset120_box"), movRr(0n, 2n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_vset120_box"), movRm(0n, 2n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("ne", "rt_vset120_box"), label("rt_vset120_alloc"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 2n), movMr(5n, -56n, 6n), movMr(5n, -64n, 8n), movRr(7n, 8n), call("rt_alloc"), movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -64n), shrRi(1n, 3n), repMovsq(), movRm(6n, 5n, -56n), movRm(2n, 5n, -48n), cmpRi(6n, 0n), jcc("ne", "rt_vset120_f"), leaRm(7n, 0n, 8n), movRr(6n, 2n), push(0n), call("rt_rem_slot"), pop(0n), addRi(0n, 5n), xaRtEpiOnto, label("rt_vset120_f"), movRm(2n, 2n, 3n), leaRm(8n, 0n, 8n), movXr64(8n, 6n, 2n), xaRtEmitVset120RemOnto, xaRtEpiOnto, xaRtEmitI64sVecInteropOnto);
}

/** Emits vec-ref interop for unboxed all-i64 structs (subtag 152) and chains its vec-set emitter. */
function xaRtEmitI64sVecInteropOnto(acc) {
  return xaAsm(acc, label("rt_vref_i64s"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, -5n), shrRi(1n, 8n), subRi(1n, 8n), shrRi(1n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_vref152_pos"), addRr(6n, 1n), label("rt_vref152_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), cmpRi(6n, 0n), jcc("ne", "rt_vref152_i"), movRm(0n, 7n, 3n), ret(), label("rt_vref152_i"), leaRm(8n, 7n, 3n), movRx64(7n, 8n, 6n), jmp("rt_i64_to_val"), xaRtEmitI64sVsetOnto);
}

/** Unboxes a fixnum or signed 64-bit BigInt into raw i64 (r9) for subtag-152 struct updates, falling back to boxing if out of range. */
function xaRtEmitI64sValUnboxOnto(acc) {
  return xaAsm(acc, testRi(2n, 7n), jcc("ne", "rt_vset152_chkbig"), movRr(9n, 2n), sarRi(9n, 3n), jmp("rt_vset152_raw"), label("rt_vset152_chkbig"), movRr(0n, 2n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_vset152_box"), movRm(10n, 2n, 10n), cmpRi(10n, 2n), jcc("a", "rt_vset152_box"), movRi(9n, 0n), cmpRi(10n, 0n), jcc("le", "rt_vset152_raw"), leaRm(11n, 2n, 18n), movRi(0n, 0n), movRx32(9n, 11n, 0n), cmpRi(10n, 1n), jcc("e", "rt_vset152_bsign"), movRi(0n, 1n), movRx32(0n, 11n, 0n), shlRi(0n, 32n), orRr(9n, 0n), label("rt_vset152_bsign"), movRm(10n, 2n, 2n), cmpRi(10n, 0n), jcc("l", "rt_vset152_bneg"), cmpRi(9n, 0n), jcc("l", "rt_vset152_box"), jmp("rt_vset152_raw"), label("rt_vset152_bneg"), movRi(0n, 1n), shlRi(0n, 63n), cmpRr(9n, 0n), jcc("a", "rt_vset152_box"), negR(9n), label("rt_vset152_raw"));
}

/** Emits copy-on-write vec-set for unboxed all-i64 structs (subtag 152), widening to a boxed vec when storing a non-i64 value. */
function xaRtEmitI64sVsetOnto(acc) {
  return xaAsm(acc, label("rt_vset_i64s"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(8n, 7n, -5n), shrRi(8n, 8n), movRr(1n, 8n), subRi(1n, 8n), shrRi(1n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_vset152_pos"), addRr(6n, 1n), label("rt_vset152_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), cmpRi(6n, 0n), jcc("e", "rt_vset152_box"), xaRtEmitI64sValUnboxOnto, xaRtProWith(4n, 40n), movMr(5n, -40n, 7n), movMr(5n, -48n, 9n), movMr(5n, -56n, 6n), movMr(5n, -64n, 8n), movRr(7n, 8n), call("rt_alloc"), movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -64n), shrRi(1n, 3n), repMovsq(), movRm(1n, 5n, -56n), movRm(2n, 5n, -48n), leaRm(8n, 0n, 8n), movXr64(8n, 1n, 2n), push(0n), leaRm(7n, 0n, 8n), movRm(6n, 0n, 8n), call("rt_rem_slot"), pop(0n), addRi(0n, 5n), xaRtEpiOnto, xaRtEmitI64sVsetBoxOnto);
}

/** Emits the widening slow path converting an unboxed f64/i64 struct into a boxed vec (subtag 104) with GC write-barrier updates. */
function xaRtEmitRawsVsetBoxOnto(pfx, box_fn, arg_reg, acc) {
  return xaAsm(acc, label((pfx + "_box")), xaRtProWith(6n, 24n), movMr(5n, -40n, 7n), movMr(5n, -48n, 2n), movMr(5n, -64n, 6n), movMr(5n, -72n, 1n), movRr(7n, 1n), shlRi(7n, 3n), addRi(7n, 16n), movMr(5n, -80n, 7n), call("rt_alloc"), movRm(2n, 5n, -80n), shlRi(2n, 8n), orRi(2n, 104n), movMr(0n, 0n, 2n), movRm(1n, 5n, -72n), movMr(0n, 8n, 1n), leaRm(8n, 0n, 16n), movRi(9n, 0n), movRi(10n, 7n), label((pfx + "_zloop")), cmpRr(9n, 1n), jcc("ae", (pfx + "_zdone")), movXr64(8n, 9n, 10n), addRi(9n, 1n), jmp((pfx + "_zloop")), label((pfx + "_zdone")), leaRm(2n, 0n, 5n), movMr(5n, -56n, 2n), movRm(8n, 5n, -40n), movRm(6n, 8n, 3n), movRm(9n, 5n, -56n), leaRm(7n, 9n, 11n), call("rt_rem_slot"), movRi(9n, 1n), movMr(5n, -80n, 9n), label((pfx + "_bloop")), movRm(9n, 5n, -80n), movRm(1n, 5n, -72n), cmpRr(9n, 1n), jcc("ae", (pfx + "_ovw")), movRm(10n, 5n, -64n), cmpRr(9n, 10n), jcc("e", (pfx + "_bnext")), movRm(8n, 5n, -40n), leaRm(10n, 8n, 3n), movRx64(arg_reg, 10n, 9n), call(box_fn), movRm(9n, 5n, -80n), shlRi(9n, 3n), movRm(10n, 5n, -56n), leaRm(7n, 10n, 11n), addRr(7n, 9n), movRr(6n, 0n), call("rt_rem_slot"), label((pfx + "_bnext")), movRm(9n, 5n, -80n), addRi(9n, 1n), movMr(5n, -80n, 9n), jmp((pfx + "_bloop")), label((pfx + "_ovw")), movRm(9n, 5n, -64n), shlRi(9n, 3n), movRm(10n, 5n, -56n), leaRm(7n, 10n, 11n), addRr(7n, 9n), movRm(6n, 5n, -48n), call("rt_rem_slot"), movRm(0n, 5n, -56n), xaRtEpiOnto);
}

/** Instantiates the boxed-vec widening slow paths for both subtag-120 (f64) and subtag-152 (i64) structs. */
function xaRtEmitI64sVsetBoxOnto(acc) {
  const buf = xaRtEmitRawsVsetBoxOnto("rt_vset120", "rt_f64vec_box_r2", 2n, acc);
  return xaRtEmitRawsVsetBoxOnto("rt_vset152", "rt_i64_to_val", 7n, buf);
}

/** Charges sandbox fuel proportional to byte/limb length (n/64 + 1) inside structural value hashing. */
function xaRtEmitVhChargeOnto(oklbl, acc) {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", oklbl), movRr(8n, 9n), shrRi(8n, 6n), addRi(8n, 1n), movRgs(0n, 328n), subRr(0n, 8n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label(oklbl));
}

/** Emits GC-stable structural hashing (rt_val_hash / rt_val_hash_d) across symbols, strings, numbers, pairs, vecs, maps, slices, and f64. */
function xaRtEmitMapHashOnto(acc) {
  return xaAsm(acc, label("rt_val_hash"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 2n), jcc("ne", "rt_vh_full"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_vh_str_body"), label("rt_vh_full"), movRi(6n, 16n), label("rt_val_hash_d"), call("rt_sandbox_tick"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 3n), jcc("ne", "rt_vh_chkstr"), movRm(0n, 7n, 13n), ret(), label("rt_vh_chkstr"), cmpRi(1n, 2n), jcc("ne", "rt_vh_chkfix"), movRm(9n, 7n, 6n), xaRtEmitVhChargeOnto("rt_vh_sfok"), label("rt_vh_str_body"), movRrip(11n, "rt_hash_seed"), movRm(9n, 7n, 6n), leaRm(10n, 7n, 14n), label("rt_vh_sloop"), movRr(8n, 11n), movRi(0n, -1800455987208640293n), imulRr(8n, 0n), movRr(0n, 11n), shrRi(0n, 31n), xorRr(8n, 0n), movRi(0n, -7046029254386353131n), xorRr(8n, 0n), cmpRi(9n, 16n), jcc("a", "rt_vh_sgt16"), cmpRi(9n, 8n), jcc("be", "rt_vh_sle8"), movRm(0n, 10n, 0n), addRr(10n, 9n), movRm(2n, 10n, -8n), label("rt_vh_wyfin"), xorRr(0n, 11n), xorRr(2n, 8n), mulR(2n), xorRr(0n, 11n), xorRr(0n, 9n), xorRr(2n, 8n), mulR(2n), xorRr(0n, 2n), ret(), label("rt_vh_sle8"), cmpRi(9n, 4n), jcc("b", "rt_vh_slt4"), movRm32(0n, 10n, 0n), addRr(10n, 9n), movRm32(2n, 10n, -4n), jmp("rt_vh_wyfin"), label("rt_vh_slt4"), cmpRi(9n, 0n), jcc("e", "rt_vh_szero"), movzxRm8(0n, 10n, 0n), shlRi(0n, 16n), movRr(1n, 9n), shrRi(1n, 1n), movzxRx8(2n, 10n, 1n), shlRi(2n, 8n), orRr(0n, 2n), addRr(10n, 9n), movzxRm8(2n, 10n, -1n), orRr(0n, 2n), xorRr(2n, 2n), jmp("rt_vh_wyfin"), label("rt_vh_szero"), xorRr(0n, 0n), xorRr(2n, 2n), jmp("rt_vh_wyfin"), label("rt_vh_sgt16"), movRr(1n, 9n), label("rt_vh_s16_lp"), movRm(0n, 10n, 0n), movRm(2n, 10n, 8n), xorRr(0n, 11n), xorRr(2n, 8n), mulR(2n), xorRr(0n, 2n), xorRr(11n, 0n), addRi(10n, 16n), subRi(9n, 16n), cmpRi(9n, 16n), jcc("a", "rt_vh_s16_lp"), addRr(10n, 9n), movRm(0n, 10n, -16n), movRm(2n, 10n, -8n), movRr(9n, 1n), jmp("rt_vh_wyfin"), label("rt_vh_chkfix"), cmpRi(1n, 0n), jcc("e", "rt_vh_imm"), cmpRi(1n, 7n), jcc("e", "rt_vh_imm"), cmpRi(1n, 1n), jcc("e", "rt_vh_pair"), cmpRi(1n, 5n), jcc("e", "rt_vh_tag5"), cmpRi(1n, 6n), jcc("e", "rt_vh_big"), cmpRi(1n, 4n), jcc("ne", "rt_vh_imm"), movRm(7n, 7n, 4n), label("rt_vh_imm"), xaRtEmitVhImmSeedOnto, movRr(2n, 0n), shrRi(2n, 3n), xorRr(0n, 2n), movRi(8n, 1099511628211n), imulRr(0n, 8n), movRr(2n, 0n), shrRi(2n, 33n), xorRr(0n, 2n), imulRr(0n, 8n), movRr(2n, 0n), shrRi(2n, 29n), xorRr(0n, 2n), label("rt_vh_ret"), ret(), label("rt_vh_big"), movRm(9n, 7n, 10n), xaRtEmitVhChargeOnto("rt_vh_bfok"), xaRtEmitFnvInitR11Onto, movRi(8n, 1099511628211n), movRm(2n, 7n, 2n), xorRr(0n, 2n), imulRr(0n, 8n), movRm(9n, 7n, 10n), xorRr(0n, 9n), imulRr(0n, 8n), leaRm(10n, 7n, 18n), movRi(1n, 0n), label("rt_vh_bloop"), cmpRr(1n, 9n), jcc("ae", "rt_vh_ret"), movRx32(2n, 10n, 1n), xorRr(0n, 2n), imulRr(0n, 8n), addRi(1n, 1n), jmp("rt_vh_bloop"), label("rt_vh_pair"), cmpRi(6n, 0n), jcc("le", "rt_vh_dlim"), subRi(6n, 1n), push(7n), push(6n), movRm(7n, 7n, 7n), call("rt_val_hash_d"), pop(6n), pop(7n), push(0n), movRm(7n, 7n, 15n), call("rt_val_hash_d"), pop(2n), movRi(8n, 1099511628211n), movRi(9n, -7046029254386353131n), xorRr(2n, 9n), imulRr(2n, 8n), xorRr(0n, 2n), imulRr(0n, 8n), ret(), label("rt_vh_dlim"), xaRtEmitFnvInitR11Onto, ret(), label("rt_vh_tag5"), movRm(8n, 7n, -5n), andRi(8n, 248n), cmpRi(8n, 72n), jcc("e", "rt_vh_pid"), cmpRi(8n, 168n), jcc("e", "rt_vh_map"), cmpRi(8n, 200n), jcc("e", "rt_vh_slice"), cmpRi(8n, 216n), jcc("e", "rt_vh_f64"), cmpRi(8n, 120n), jcc("e", "rt_vh_f64s"), cmpRi(8n, 136n), jcc("e", "rt_vh_i64v"), cmpRi(8n, 56n), jcc("e", "rt_vh_f64v"), cmpRi(8n, 152n), jcc("e", "rt_vh_i64s"), cmpRi(8n, 176n), jcc("e", "rt_vh_future"), xaRtEmitVhPvecDispOnto, cmpRi(8n, 104n), jcc("ne", "rt_vh_tag5_identity"), cmpRi(6n, 0n), jcc("le", "rt_vh_dlim"), subRi(6n, 1n), movRm(9n, 7n, 3n), xaRtEmitFnvInitR11Onto, xorRr(0n, 9n), movRi(8n, 1099511628211n), imulRr(0n, 8n), movRi(1n, 0n), label("rt_vh_vloop"), cmpRr(1n, 9n), jcc("ae", "rt_vh_ret"), cmpRi(1n, 32n), jcc("ae", "rt_vh_ret"), push(7n), push(6n), push(1n), push(9n), push(0n), leaRm(10n, 7n, 11n), movRx64(7n, 10n, 1n), call("rt_val_hash_d"), pop(2n), pop(9n), pop(1n), pop(6n), pop(7n), movRi(8n, 1099511628211n), xorRr(2n, 0n), imulRr(2n, 8n), movRr(0n, 2n), addRi(1n, 1n), jmp("rt_vh_vloop"), label("rt_vh_tag5_identity"), movRr(7n, 8n), jmp("rt_vh_imm"), label("rt_vh_pid"), movRm(7n, 7n, 3n), jmp("rt_vh_imm"), label("rt_vh_future"), movRi(7n, 45061n), jmp("rt_vh_imm"), label("rt_vh_slice"), movRm(9n, 7n, 19n), xaRtEmitVhChargeOnto("rt_vh_slfok"), movRrip(11n, "rt_hash_seed"), movRm(9n, 7n, 19n), movRm(1n, 7n, 11n), movRm(10n, 7n, 3n), leaRm(10n, 10n, 14n), addRr(10n, 1n), jmp("rt_vh_sloop"), label("rt_vh_f64"), movRm(7n, 7n, 3n), movRr(2n, 7n), shlRi(2n, 1n), cmpRi(2n, 0n), jcc("ne", "rt_vh_imm"), movRi(7n, 0n), jmp("rt_vh_imm"), label("rt_vh_map"), cmpRi(6n, 0n), jcc("le", "rt_vh_dlim"), subRi(6n, 1n), movRm(0n, 7n, 3n), movRi(8n, 1099511628211n), imulRr(0n, 8n), movRi(8n, -7046029254386353131n), xorRr(0n, 8n), movRm(7n, 7n, 11n), cmpRi(7n, 7n), jcc("e", "rt_vh_ret"), movRr(2n, 0n), label("rt_hnode_hash_acc"), movRm(8n, 7n, -5n), shrRi(8n, 8n), subRi(8n, 16n), shrRi(8n, 3n), movRi(9n, 0n), label("rt_vhm_loop"), call("rt_sandbox_tick"), cmpRr(9n, 8n), jcc("ae", "rt_vhm_done"), leaRm(10n, 7n, 11n), movRx64(11n, 10n, 9n), movRr(1n, 11n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("e", "rt_vhm_pair"), push(7n), push(6n), push(8n), push(9n), movRr(7n, 11n), call("rt_hnode_hash_acc"), movRr(2n, 0n), pop(9n), pop(8n), pop(6n), pop(7n), jmp("rt_vhm_next"), label("rt_vhm_pair"), push(7n), push(6n), push(2n), push(8n), push(9n), push(11n), movRm(7n, 11n, 7n), call("rt_val_hash_d"), movRm(11n, 4n, 0n), movRm(6n, 4n, 32n), push(0n), movRm(7n, 11n, 15n), call("rt_val_hash_d"), pop(1n), pop(11n), pop(9n), pop(8n), pop(2n), pop(6n), pop(7n), movRi(10n, 1099511628211n), imulRr(1n, 10n), xorRr(1n, 0n), imulRr(1n, 10n), addRr(2n, 1n), label("rt_vhm_next"), addRi(9n, 1n), jmp("rt_vhm_loop"), label("rt_vhm_done"), movRr(0n, 2n), ret(), xaRtEmitValHashExtraOnto);
}

/** Emits raw f64 (normalizing -0.0 to +0.0) and raw i64 (matching fixnum/2-limb BigInt hash) element hashers for unboxed structs. */
function xaRtEmitVhRawElemsOnto(acc) {
  return xaAsm(acc, label("rt_vh_raw_f64"), movRr(2n, 7n), shlRi(2n, 1n), cmpRi(2n, 0n), jcc("ne", "rt_vh_imm"), movRi(7n, 0n), jmp("rt_vh_imm"), label("rt_vh_raw_i64"), movRi(0n, 1152921504606846975n), cmpRr(7n, 0n), jcc("g", "rt_vh_ri64_big"), movRi(0n, -1152921504606846976n), cmpRr(7n, 0n), jcc("l", "rt_vh_ri64_big"), shlRi(7n, 3n), jmp("rt_vh_imm"), label("rt_vh_ri64_big"), movRi(9n, 1n), cmpRi(7n, 0n), jcc("ge", "rt_vh_ri64_pos"), movRi(9n, -1n), negR(7n), label("rt_vh_ri64_pos"), xaRtEmitFnvInitR11Onto, movRi(8n, 1099511628211n), xorRr(0n, 9n), imulRr(0n, 8n), xorRi(0n, 2n), imulRr(0n, 8n), movRr32(10n, 7n), xorRr(0n, 10n), imulRr(0n, 8n), shrRi(7n, 32n), xorRr(0n, 7n), imulRr(0n, 8n), ret());
}

/** Emits structural hashing for unboxed structs (120/152) matching the boxed-vec hash so cross-representation keys collide consistently. */
function xaRtEmitVhRawsStructOnto(lbl, elem_fn, acc) {
  return xaAsm(acc, label(lbl), cmpRi(6n, 0n), jcc("le", "rt_vh_dlim"), subRi(6n, 1n), movRm(9n, 7n, -5n), shrRi(9n, 8n), subRi(9n, 8n), shrRi(9n, 3n), xaRtEmitFnvInitR11Onto, xorRr(0n, 9n), movRi(8n, 1099511628211n), imulRr(0n, 8n), cmpRi(9n, 0n), jcc("le", "rt_vh_ret"), push(7n), push(6n), push(9n), push(0n), movRm(7n, 7n, 3n), call("rt_val_hash_d"), pop(2n), pop(9n), pop(6n), pop(7n), movRi(8n, 1099511628211n), xorRr(2n, 0n), imulRr(2n, 8n), movRr(0n, 2n), movRi(1n, 1n), label((lbl + "_loop")), cmpRr(1n, 9n), jcc("ae", "rt_vh_ret"), cmpRi(1n, 32n), jcc("ae", "rt_vh_ret"), push(7n), push(6n), push(1n), push(9n), push(0n), leaRm(10n, 7n, 3n), movRx64(7n, 10n, 1n), call(elem_fn), pop(2n), pop(9n), pop(1n), pop(6n), pop(7n), movRi(8n, 1099511628211n), xorRr(2n, 0n), imulRr(2n, 8n), movRr(0n, 2n), addRi(1n, 1n), jmp((lbl + "_loop")));
}

/** Emits value hashers for i64-vec, raw struct elements, f64-vec, and remaining packed vector types. */
function xaRtEmitValHashExtraOnto(acc) {
  return xaAsm(acc, label("rt_vh_i64v"), movRm(9n, 7n, 3n), xaRtEmitFnvInitOnto, xorRr(0n, 9n), movRi(8n, 1099511628211n), imulRr(0n, 8n), leaRm(10n, 7n, 11n), movRi(1n, 0n), label("rt_vh_i64_loop"), cmpRr(1n, 9n), jcc("ae", "rt_vh_ret"), cmpRi(1n, 32n), jcc("ae", "rt_vh_ret"), movRx64(2n, 10n, 1n), xorRr(0n, 2n), imulRr(0n, 8n), addRi(1n, 1n), jmp("rt_vh_i64_loop"), xaRtEmitVhRawElemsOnto, xaRtEmitVhF64vOnto, xaRtEmitVhI64sOnto);
}

/** Dispatches tag-5 subtags 88 (f32-vec), 184 (i32-vec), and 248 (u8-vec) inside rt_val_hash_d. */
function xaRtEmitVhPvecDispOnto(acc) {
  return xaAsm(acc, cmpRi(8n, 88n), jcc("e", "rt_vh_f32v"), cmpRi(8n, 184n), jcc("e", "rt_vh_i32v"), cmpRi(8n, 248n), jcc("e", "rt_vh_u8v"));
}

/** Emits a salted, 32-element-capped FNV-1a hash loop for u8-vec, i32-vec, or -0.0-normalized f32-vec. */
function xaRtEmitVhPvecKindOnto(lbl, loop_lbl, norm_lbl, salt, kind, acc) {
  const buf = xaAsm(acc, label(lbl));
  const buf_2 = xaAsm(buf, movRm(9n, 7n, 3n));
  const buf_3 = xaRtEmitFnvInitOnto(buf_2);
  const buf_4 = xaAsm(buf_3, movRi(8n, 1099511628211n));
  const buf_5 = xaAsm(buf_4, xorRi(0n, salt));
  const buf_6 = xaAsm(buf_5, imulRr(0n, 8n));
  const buf_7 = xaAsm(buf_6, xorRr(0n, 9n));
  const buf_8 = xaAsm(buf_7, imulRr(0n, 8n));
  const buf_9 = xaAsm(buf_8, leaRm(10n, 7n, 11n));
  const buf_10 = xaAsm(buf_9, movRi(1n, 0n));
  const buf_11 = xaAsm(buf_10, label(loop_lbl));
  const buf_12 = xaAsm(buf_11, cmpRr(1n, 9n));
  const buf_13 = xaAsm(buf_12, jcc("ae", "rt_vh_ret"));
  const buf_14 = xaAsm(buf_13, cmpRi(1n, 32n));
  const buf_15 = xaAsm(buf_14, jcc("ae", "rt_vh_ret"));
  return xaAsm((al_equal(kind, 0n) ? xaAsm(buf_15, movzxRx8(2n, 10n, 1n)) : (al_equal(kind, 1n) ? xaAsm(buf_15, movsxdRx32(2n, 10n, 1n)) : xaAsm(buf_15, movRx32(2n, 10n, 1n), movRr(11n, 2n), shlRi(11n, 33n), cmpRi(11n, 0n), jcc("ne", norm_lbl), movRi(2n, 0n), label(norm_lbl)))), xorRr(0n, 2n), imulRr(0n, 8n), addRi(1n, 1n), jmp(loop_lbl));
}

/** Instantiates value hashers for packed f32-vec, i32-vec, and u8-vec. */
function xaRtEmitVhPvecOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitVhPvecKindOnto("rt_vh_f32v", "rt_vh_f32_loop", "rt_vh_f32_nz", 88n, 2n, __th_1);
  const __th_3 = xaRtEmitVhPvecKindOnto("rt_vh_i32v", "rt_vh_i32_loop", "", 184n, 1n, __th_2);
  return xaRtEmitVhPvecKindOnto("rt_vh_u8v", "rt_vh_u8_loop", "", 248n, 0n, __th_3);
}

/** Emits struct hashers for raw f64/i64 structs (120/152) and chains packed-vector hashers. */
function xaRtEmitVhI64sOnto(acc) {
  const buf = xaRtEmitVhRawsStructOnto("rt_vh_f64s", "rt_vh_raw_f64", acc);
  return xaRtEmitVhPvecOnto(xaRtEmitVhRawsStructOnto("rt_vh_i64s", "rt_vh_raw_i64", buf));
}

/** Emits persistent 32-way HAMT primitives: rt_hnode_finish (old-gen remset), map/hnode constructors, replace/insert/remove, and merge2. */
function xaRtEmitMapHelpersOnto(acc) {
  return xaAsm(acc, label("rt_err_not_map"), leaRip(7n, "rt_msg_not_map"), jmp("rt_fatal"), label("rt_hnode_finish"), movRgs(8n, 16n), cmpRr(7n, 8n), jcc("b", "rt_hnf_ten"), movRgs(8n, 24n), cmpRr(7n, 8n), jcc("b", "rt_hnf_done"), label("rt_hnf_ten"), push(7n), movRm(1n, 7n, 0n), shrRi(1n, 8n), addRr(1n, 7n), leaRm(8n, 7n, 16n), label("rt_hnf_loop"), cmpRr(8n, 1n), jcc("ae", "rt_hnf_pop"), push(8n), push(1n), movRr(7n, 8n), movRm(6n, 8n, 0n), call("rt_rem_slot"), pop(1n), pop(8n), addRi(8n, 8n), jmp("rt_hnf_loop"), label("rt_hnf_pop"), pop(7n), label("rt_hnf_done"), leaRm(0n, 7n, 5n), ret(), label("rt_map_alloc"), leaRm(10n, 12n, 24n), cmpRr(10n, 13n), jcc("a", "rt_ma_slow"), movRr(0n, 12n), movRr(12n, 10n), movRi(1n, 6312n), movMr(0n, 0n, 1n), movMr(0n, 8n, 7n), movMr(0n, 16n, 6n), addRi(0n, 5n), ret(), label("rt_ma_slow"), xaRtProWith(4n, 16n), movMr(5n, -40n, 6n), movMr(5n, -48n, 7n), movRi(7n, 24n), call("rt_alloc"), movRi(1n, 6312n), movMr(0n, 0n, 1n), movRm(1n, 5n, -48n), movMr(0n, 8n, 1n), movRm(6n, 5n, -40n), movMr(0n, 16n, 6n), addRi(0n, 5n), xaRtEpiOnto, label("rt_hnode_mk1"), leaRm(10n, 12n, 24n), cmpRr(10n, 13n), jcc("a", "rt_hmk1_slow"), movRr(0n, 12n), movRr(12n, 10n), movRi(1n, 6376n), movMr(0n, 0n, 1n), movMr(0n, 8n, 7n), movMr(0n, 16n, 6n), addRi(0n, 5n), ret(), label("rt_hmk1_slow"), xaRtProWith(4n, 16n), movMr(5n, -40n, 6n), movMr(5n, -48n, 7n), movRi(7n, 24n), call("rt_alloc"), movRi(1n, 6376n), movMr(0n, 0n, 1n), movRm(1n, 5n, -48n), movMr(0n, 8n, 1n), movRm(6n, 5n, -40n), movMr(0n, 16n, 6n), movRr(7n, 0n), call("rt_hnode_finish"), xaRtEpiOnto, label("rt_hnode_mk2"), leaRm(10n, 12n, 32n), cmpRr(10n, 13n), jcc("a", "rt_hmk2_slow"), movRr(0n, 12n), movRr(12n, 10n), movRi(1n, 8424n), movMr(0n, 0n, 1n), movMr(0n, 8n, 7n), movMr(0n, 16n, 6n), movMr(0n, 24n, 2n), addRi(0n, 5n), ret(), label("rt_hmk2_slow"), xaRtProWith(5n, 16n), movMr(5n, -40n, 6n), movMr(5n, -48n, 2n), movMr(5n, -56n, 7n), movRi(7n, 32n), call("rt_alloc"), movRi(1n, 8424n), movMr(0n, 0n, 1n), movRm(1n, 5n, -56n), movMr(0n, 8n, 1n), movRm(6n, 5n, -40n), movMr(0n, 16n, 6n), movRm(2n, 5n, -48n), movMr(0n, 24n, 2n), movRr(7n, 0n), call("rt_hnode_finish"), xaRtEpiOnto, label("rt_hnode_replace"), movRm(8n, 7n, -5n), shrRi(8n, 8n), movRr(10n, 12n), addRr(10n, 8n), cmpRr(10n, 13n), jcc("a", "rt_hnr_slow"), movRr(0n, 12n), movRr(12n, 10n), leaRm(11n, 7n, -5n), movRr(9n, 0n), label("rt_hnr_flp"), movRm(1n, 11n, 0n), movMr(9n, 0n, 1n), addRi(11n, 8n), addRi(9n, 8n), subRi(8n, 8n), jcc("ne", "rt_hnr_flp"), leaRm(8n, 0n, 16n), movXr64(8n, 6n, 2n), addRi(0n, 5n), ret(), label("rt_hnr_slow"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 2n), movMr(5n, -56n, 6n), movRm(7n, 7n, -5n), shrRi(7n, 8n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -64n), shrRi(1n, 3n), repMovsq(), movRm(2n, 5n, -48n), movRm(1n, 5n, -56n), leaRm(8n, 0n, 16n), movXr64(8n, 1n, 2n), movRr(7n, 0n), call("rt_hnode_finish"), xaRtEpiOnto, label("rt_hnode_insert"), movRm(8n, 7n, -5n), shrRi(8n, 8n), leaRm(9n, 8n, 8n), movRr(10n, 12n), addRr(10n, 9n), cmpRr(10n, 13n), jcc("a", "rt_hni_slow"), movRr(0n, 12n), movRr(12n, 10n), shlRi(9n, 8n), orRi(9n, 232n), movMr(0n, 0n, 9n), movMr(0n, 8n, 1n), subRi(8n, 16n), shrRi(8n, 3n), subRr(8n, 6n), leaRm(11n, 7n, 11n), leaRm(10n, 0n, 16n), cmpRi(6n, 0n), jcc("e", "rt_hni_fmid"), label("rt_hni_fpre"), movRm(9n, 11n, 0n), movMr(10n, 0n, 9n), addRi(11n, 8n), addRi(10n, 8n), subRi(6n, 1n), jcc("ne", "rt_hni_fpre"), label("rt_hni_fmid"), movMr(10n, 0n, 2n), addRi(10n, 8n), cmpRi(8n, 0n), jcc("e", "rt_hni_fdone"), label("rt_hni_fsuf"), movRm(9n, 11n, 0n), movMr(10n, 0n, 9n), addRi(11n, 8n), addRi(10n, 8n), subRi(8n, 1n), jcc("ne", "rt_hni_fsuf"), label("rt_hni_fdone"), addRi(0n, 5n), ret(), label("rt_hni_slow"), xaRtProWith(5n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 2n), movMr(5n, -56n, 6n), movMr(5n, -64n, 1n), movRm(8n, 7n, -5n), shrRi(8n, 8n), movRr(9n, 8n), subRi(9n, 16n), shrRi(9n, 3n), movMr(5n, -72n, 9n), addRi(8n, 8n), movMr(5n, -80n, 8n), movRr(7n, 8n), call("rt_alloc"), movRm(2n, 5n, -80n), shlRi(2n, 8n), orRi(2n, 232n), movMr(0n, 0n, 2n), movRm(2n, 5n, -64n), movMr(0n, 8n, 2n), movRm(8n, 5n, -40n), leaRm(6n, 8n, 11n), leaRm(7n, 0n, 16n), movRm(1n, 5n, -56n), repMovsq(), movRm(2n, 5n, -48n), movMr(7n, 0n, 2n), addRi(7n, 8n), movRm(1n, 5n, -72n), movRm(9n, 5n, -56n), subRr(1n, 9n), repMovsq(), movRr(7n, 0n), call("rt_hnode_finish"), xaRtEpiOnto, label("rt_hnode_remove"), xaRtProWith(4n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movRm(8n, 7n, -5n), shrRi(8n, 8n), movRr(9n, 8n), subRi(9n, 16n), shrRi(9n, 3n), movMr(5n, -64n, 9n), subRi(8n, 8n), movMr(5n, -72n, 8n), movRr(7n, 8n), call("rt_alloc"), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 232n), movMr(0n, 0n, 2n), movRm(2n, 5n, -56n), movMr(0n, 8n, 2n), movRm(8n, 5n, -40n), leaRm(6n, 8n, 11n), leaRm(7n, 0n, 16n), movRm(1n, 5n, -48n), repMovsq(), addRi(6n, 8n), movRm(1n, 5n, -64n), movRm(9n, 5n, -48n), subRr(1n, 9n), subRi(1n, 1n), repMovsq(), movRr(7n, 0n), call("rt_hnode_finish"), xaRtEpiOnto, label("rt_hnode_merge2"), xaRtProWith(5n, 48n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movMr(5n, -64n, 1n), movMr(5n, -72n, 8n), cmpRi(8n, 65n), jcc("l", "rt_hm2_trie"), movRi(7n, 4294967296n), movRm(6n, 5n, -40n), movRm(2n, 5n, -48n), call("rt_hnode_mk2"), xaRtEpiOnto, label("rt_hm2_trie"), movRr(0n, 2n), movRr(1n, 8n), shrRcl(0n), andRi(0n, 31n), movRm(9n, 5n, -64n), shrRcl(9n), andRi(9n, 31n), cmpRr(0n, 9n), jcc("ne", "rt_hm2_diff"), movMr(5n, -80n, 0n), movRm(7n, 5n, -40n), movRm(6n, 5n, -48n), movRm(2n, 5n, -56n), movRm(1n, 5n, -64n), movRm(8n, 5n, -72n), addRi(8n, 5n), call("rt_hnode_merge2"), movRm(1n, 5n, -80n), movRi(7n, 1n), shlRcl(7n), movRr(6n, 0n), call("rt_hnode_mk1"), xaRtEpiOnto, label("rt_hm2_diff"), movRr(1n, 0n), movRi(10n, 1n), shlRcl(10n), movRr(1n, 9n), movRi(11n, 1n), shlRcl(11n), orRr(10n, 11n), movRr(7n, 10n), cmpRr(0n, 9n), jcc("g", "rt_hm2_swap"), movRm(6n, 5n, -40n), movRm(2n, 5n, -48n), jmp("rt_hm2_mk2"), label("rt_hm2_swap"), movRm(6n, 5n, -48n), movRm(2n, 5n, -40n), label("rt_hm2_mk2"), call("rt_hnode_mk2"), xaRtEpiOnto);
}

/** Finishes equal-length HAMT map equality by testing whether map A's root hnode is a key/value subset of map B. */
function xaRtEmitMapEqBodyOnto(acc) {
  return xaAsm(acc, movRm(7n, 7n, 11n), call("rt_hnode_subset"), cmpRi(0n, 0n), jcc("ne", "rt_eqb_yes"), jmp("rt_eqb_no"));
}

/** Emits the loop-back jump and boolean 1/0 return tails for rt_hnode_subset. */
function xaRtEmitHnsRetOnto(acc) {
  return xaAsm(acc, jmp("rt_hsub_loop"), label("rt_hns_yes"), movRi(0n, 1n), ret(), label("rt_hns_no"), movRi(0n, 0n), ret());
}

/** Computes the hash of lookup key rsi into r9 with inline fast paths for symbols, strings, and fixnums, falling back to rt_val_hash. */
function xaRtEmitHashRsiR9Onto(pfx, acc) {
  return xaAsm(acc, movRr(1n, 6n), andRi(1n, 7n), cmpRi(1n, 3n), jcc("ne", (pfx + "_hstr")), movRm(9n, 6n, 13n), jmp((pfx + "_hdone")), label((pfx + "_hstr")), cmpRi(1n, 2n), jcc("ne", (pfx + "_hfix")), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", (pfx + "_hslow")), push(8n), movRrip(11n, "rt_hash_seed"), movRm(9n, 6n, 6n), leaRm(10n, 6n, 14n), call("rt_vh_sloop"), pop(8n), movRr(9n, 0n), jmp((pfx + "_hdone")), label((pfx + "_hfix")), cmpRi(1n, 0n), jcc("ne", (pfx + "_hslow")), movRr(0n, 6n), movRrip(10n, "rt_hash_seed"), xorRr(0n, 10n), movRr(2n, 0n), shrRi(2n, 3n), xorRr(0n, 2n), movRi(10n, 1099511628211n), imulRr(0n, 10n), movRr(2n, 0n), shrRi(2n, 33n), xorRr(0n, 2n), imulRr(0n, 10n), movRr(2n, 0n), shrRi(2n, 29n), xorRr(0n, 2n), movRr(9n, 0n), jmp((pfx + "_hdone")), label((pfx + "_hslow")), push(8n), push(6n), movRr(7n, 6n), call("rt_val_hash"), pop(6n), pop(8n), movRr(9n, 0n), label((pfx + "_hdone")));
}

/** Short-circuits structural rt_equal_bool when a non-identical key in rsi is a fixnum or interned symbol. */
function xaRtEmitEqSkipRsiOnto(miss_lbl, acc) {
  return xaAsm(acc, movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 0n), jcc("e", miss_lbl), cmpRi(0n, 3n), jcc("e", miss_lbl));
}

/** Emits one bitmap-indexed 5-bit HAMT trie descent step using popcnt, branching on collision nodes, misses, or leaf pairs. */
function xaRtEmitHamtStepOnto(pfx, miss_lbl, acc) {
  return xaAsm(acc, label((pfx + "_loop")), movRm(11n, 8n, 3n), testRr(11n, 10n), jcc("ne", (pfx + "_coll")), movRr(1n, 9n), andRi(1n, 31n), movRi(2n, 1n), shlRcl(2n), testRr(11n, 2n), jcc("e", miss_lbl), subRi(2n, 1n), andRr(2n, 11n), popcntRr(2n, 2n), leaRm(0n, 8n, 11n), movRx64(2n, 0n, 2n), movRr(8n, 2n), shrRi(9n, 5n), testRi(2n, 4n), jcc("ne", (pfx + "_loop")));
}

/** Emits the linear scan prologue over a HAMT hash-collision bucket node (bitmap bit 32 set). */
function xaRtEmitCollHdrOnto(pfx, miss_lbl, acc) {
  return xaAsm(acc, label((pfx + "_coll")), movRm(9n, 8n, -5n), shrRi(9n, 8n), subRi(9n, 16n), shrRi(9n, 3n), leaRm(8n, 8n, 11n), movRi(10n, 0n), label((pfx + "_cloop")), cmpRr(10n, 9n), jcc("ae", miss_lbl), movRx64(2n, 8n, 10n));
}

/** Emits the lookup hit return sequence yielding the raw pair, mapped value, or rt_val_t depending on mode. */
function xaRtEmitMapHitOnto(hit_lbl, mode, acc) {
  const buf = xaAsm(acc, label(hit_lbl));
  const buf_2 = (al_equal(mode, "pair") ? xaAsm(buf, movRr(0n, 2n)) : (al_equal(mode, "get") ? xaAsm(buf, movRm(0n, 2n, 15n)) : xaAsm(buf, movRrip(0n, "rt_val_t"))));
  return xaAsm(buf_2, ret());
}

/** Emits the lookup miss return sequence yielding 0 (internal pair find) or tagged nil (7). */
function xaRtEmitMapMissOnto(miss_lbl, mode, acc) {
  return xaAsm(acc, label(miss_lbl), movRi(0n, (al_equal(mode, "pair") ? 0n : 7n)), ret());
}

/** Emits a complete HAMT lookup routine (pair, get, or has) with trie descent, equality checks, and collision-bucket scan. */
function xaRtEmitMapLookupOnto(lbl, pfx, mode, acc) {
  const hit_lbl = (pfx + "_hit");
  const miss_lbl = (pfx + "_miss");
  return xaAsm(acc, label(lbl), movRm(8n, 7n, 11n), cmpRi(8n, 7n), jcc("e", miss_lbl), xaRtEmitHashRsiR9Onto(pfx), movRi(10n, 4294967296n), xaRtEmitHamtStepOnto(pfx, miss_lbl), label((pfx + "_leaf")), movRm(7n, 2n, 7n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, hit_lbl, (pfx + "_lcmp")), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", (pfx + "_lnotstr")), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 2n), jcc("ne", miss_lbl), movRm(8n, 7n, 6n), movRm(9n, 6n, 6n), cmpRr(8n, 9n), jcc("ne", miss_lbl), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", (pfx + "_lcall_eqb")), leaRm(7n, 7n, 14n), leaRm(6n, 6n, 14n), cmpRi(8n, 8n), jcc("b", (pfx + "_lslt8")), cmpRi(8n, 16n), jcc("a", (pfx + "_ls16")), movRm(0n, 7n, 0n), movRm(11n, 6n, 0n), xorRr(0n, 11n), addRr(7n, 8n), addRr(6n, 8n), movRm(1n, 7n, -8n), movRm(9n, 6n, -8n), xorRr(1n, 9n), orRr(0n, 1n), jcc("e", hit_lbl), jmp(miss_lbl), label((pfx + "_ls16")), movdquXm(0n, 7n, 0n), movdquXm(1n, 6n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), cmpRi(0n, 65535n), jcc("ne", miss_lbl), addRi(7n, 16n), addRi(6n, 16n), subRi(8n, 16n), cmpRi(8n, 16n), jcc("a", (pfx + "_ls16")), addRr(7n, 8n), addRr(6n, 8n), movdquXm(0n, 7n, -16n), movdquXm(1n, 6n, -16n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), cmpRi(0n, 65535n), jcc("e", hit_lbl), jmp(miss_lbl), label((pfx + "_lslt8")), cmpRi(8n, 4n), jcc("b", (pfx + "_ls1")), movRm32(0n, 7n, 0n), movRm32(11n, 6n, 0n), xorRr(0n, 11n), addRr(7n, 8n), addRr(6n, 8n), movRm32(1n, 7n, -4n), movRm32(9n, 6n, -4n), xorRr(1n, 9n), orRr(0n, 1n), jcc("e", hit_lbl), jmp(miss_lbl), label((pfx + "_ls1")), cmpRi(8n, 0n), jcc("e", hit_lbl), movzxRm8(0n, 7n, 0n), movzxRm8(11n, 6n, 0n), xorRr(0n, 11n), movRr(10n, 8n), shrRi(10n, 1n), movzxRx8(1n, 7n, 10n), movzxRx8(9n, 6n, 10n), xorRr(1n, 9n), orRr(0n, 1n), addRr(7n, 8n), addRr(6n, 8n), movzxRm8(1n, 7n, -1n), movzxRm8(9n, 6n, -1n), xorRr(1n, 9n), orRr(0n, 1n), jcc("e", hit_lbl), jmp(miss_lbl), label((pfx + "_lnotstr")), cmpRi(0n, 0n), jcc("e", miss_lbl), cmpRi(0n, 3n), jcc("e", miss_lbl), label((pfx + "_lcall_eqb")), push(2n), call("rt_equal_bool"), pop(2n), cmpRi(0n, 0n), jcc("ne", hit_lbl), jmp(miss_lbl), xaRtEmitCollHdrOnto(pfx, miss_lbl), movRm(7n, 2n, 7n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, hit_lbl, (pfx + "_ccmp")), xaRtEmitEqSkipRsiOnto((pfx + "_cnext")), push(8n), push(9n), push(10n), push(2n), push(6n), call("rt_equal_bool"), pop(6n), pop(2n), pop(10n), pop(9n), pop(8n), cmpRi(0n, 0n), jcc("ne", hit_lbl), label((pfx + "_cnext")), addRi(10n, 1n), call("rt_sandbox_tick"), jmp((pfx + "_cloop")), xaRtEmitMapHitOnto(hit_lbl, mode), xaRtEmitMapMissOnto(miss_lbl, mode));
}

/** Emits a specialized symbol-key HAMT lookup using the symbol's cached hash and pointer-identity comparisons only. */
function xaRtEmitMapSymLookupOnto(lbl, pfx, mode, acc) {
  const hit_lbl = (pfx + "_hit");
  const miss_lbl = (pfx + "_miss");
  return xaAsm(acc, label(lbl), movRm(8n, 7n, 11n), cmpRi(8n, 7n), jcc("e", miss_lbl), movRm(9n, 6n, 13n), movRi(10n, 4294967296n), xaRtEmitHamtStepOnto(pfx, miss_lbl), label((pfx + "_leaf")), movRm(0n, 2n, 7n), cmpRr(0n, 6n), jcc("ne", miss_lbl), xaRtEmitMapHitOnto(hit_lbl, mode), xaRtEmitCollHdrOnto(pfx, miss_lbl), movRm(0n, 2n, 7n), cmpRr(0n, 6n), jcc("e", hit_lbl), addRi(10n, 1n), call("rt_sandbox_tick"), jmp((pfx + "_cloop")), xaRtEmitMapMissOnto(miss_lbl, mode));
}

/** Emits rt_map_find_pair, rt_map_equal_bool/rt_hnode_subset, make-map, mapp, map-len, map-get/has, and symbol-specialized lookups. */
function xaRtEmitMapFindOnto(acc) {
  return xaAsm(acc, xaRtEmitMapLookupOnto("rt_map_find_pair", "rt_mfp", "pair"), label("rt_map_equal_bool"), xaRtEmitMapEqBodyOnto, label("rt_hnode_subset"), movRm(8n, 7n, -5n), shrRi(8n, 8n), subRi(8n, 16n), shrRi(8n, 3n), movRi(9n, 0n), label("rt_hsub_loop"), call("rt_sandbox_tick"), cmpRr(9n, 8n), jcc("ae", "rt_hns_yes"), leaRm(10n, 7n, 11n), movRx64(11n, 10n, 9n), movRr(1n, 11n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("e", "rt_hsub_pair"), push(7n), push(6n), push(8n), push(9n), movRr(7n, 11n), call("rt_hnode_subset"), pop(9n), pop(8n), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_hns_no"), jmp("rt_hsub_next"), label("rt_hsub_pair"), push(7n), push(6n), push(8n), push(9n), push(11n), movRr(7n, 6n), movRm(6n, 11n, 7n), call("rt_map_find_pair"), pop(11n), pop(9n), pop(8n), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_hns_no"), movRm(10n, 11n, 15n), movRm(0n, 0n, 15n), xaRtEmitEqbIdentityOnto(10n, 0n, 1n, "rt_hsub_next", "rt_hsub_value"), push(7n), push(6n), push(8n), push(9n), movRr(7n, 10n), movRr(6n, 0n), call("rt_equal_bool"), pop(9n), pop(8n), pop(6n), pop(7n), cmpRi(0n, 0n), jcc("e", "rt_hns_no"), label("rt_hsub_next"), addRi(9n, 1n), xaRtEmitHnsRetOnto, label("rt_b_make_map"), movRrip(0n, "rt_val_empty_map"), ret(), label("rt_b_mapp"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_ret_nil"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_map_len"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, 3n), shlRi(0n, 3n), ret(), label("rt_b_map_get"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), xaRtEmitMapLookupOnto("rt_b_map_get_raw", "rt_mgr", "get"), label("rt_b_map_has"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), xaRtEmitMapLookupOnto("rt_b_map_has_raw", "rt_mhr", "has"), xaRtEmitMapSymLookupOnto("rt_b_map_get_sym_raw", "rt_mgsy", "get"), xaRtEmitMapSymLookupOnto("rt_b_map_has_sym_raw", "rt_mhsy", "has"));
}

/** Emits persistent HAMT insertion (rt_hnode_put and rt_b_map_put) handling bitmap expansion, leaf splits, and collision buckets. */
function xaRtEmitMapPutOnto(acc) {
  return xaAsm(acc, label("rt_hnode_put"), xaRtProWith(7n, 48n), movMr(5n, -40n, 7n), movMr(5n, -48n, 1n), movMr(5n, -56n, 8n), movMr(5n, -72n, 6n), movMr(5n, -80n, 2n), movRm(11n, 7n, 3n), movMr(5n, -88n, 11n), movRi(0n, 4294967296n), testRr(11n, 0n), jcc("ne", "rt_hp_coll"), movRr(0n, 6n), movRr(1n, 2n), shrRcl(0n), andRi(0n, 31n), movRr(1n, 0n), movRi(9n, 1n), shlRcl(9n), movMr(5n, -96n, 9n), movRr(10n, 9n), subRi(10n, 1n), andRr(10n, 11n), popcntRr(10n, 10n), movMr(5n, -104n, 10n), testRr(11n, 9n), jcc("e", "rt_hp_absent"), leaRm(8n, 7n, 11n), movRx64(9n, 8n, 10n), testRi(9n, 4n), jcc("ne", "rt_hp_child"), movMr(5n, -64n, 9n), movRm(7n, 9n, 7n), movRm(6n, 5n, -48n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, "rt_hp_leaf_upd", "rt_hp_lcmp"), call("rt_equal_bool"), cmpRi(0n, 0n), jcc("ne", "rt_hp_leaf_upd"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movMr(5n, -48n, 0n), movRm(8n, 5n, -64n), movRm(7n, 8n, 7n), call("rt_val_hash"), movRm(7n, 5n, -64n), movRm(6n, 5n, -48n), movRr(2n, 0n), movRm(1n, 5n, -72n), movRm(8n, 5n, -80n), addRi(8n, 5n), call("rt_hnode_merge2"), movRm(7n, 5n, -40n), movRm(6n, 5n, -104n), movRr(2n, 0n), call("rt_hnode_replace"), movRi(2n, 1n), xaRtEpiOnto, label("rt_hp_absent"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movRm(7n, 5n, -40n), movRm(6n, 5n, -104n), movRr(2n, 0n), movRm(1n, 5n, -88n), movRm(8n, 5n, -96n), orRr(1n, 8n), call("rt_hnode_insert"), movRi(2n, 1n), xaRtEpiOnto, label("rt_hp_leaf_upd"), movRm(8n, 5n, -64n), movRm(9n, 8n, 15n), movRm(6n, 5n, -56n), cmpRr(9n, 6n), jcc("e", "rt_hp_noop"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movRm(7n, 5n, -40n), movRm(6n, 5n, -104n), movRr(2n, 0n), call("rt_hnode_replace"), movRi(2n, 0n), xaRtEpiOnto, label("rt_hp_noop"), movRm(0n, 5n, -40n), movRi(2n, 0n), xaRtEpiOnto, label("rt_hp_child"), movMr(5n, -64n, 9n), movRr(7n, 9n), movRm(6n, 5n, -72n), movRm(2n, 5n, -80n), addRi(2n, 5n), movRm(1n, 5n, -48n), movRm(8n, 5n, -56n), call("rt_hnode_put"), movRm(9n, 5n, -64n), cmpRr(0n, 9n), jcc("e", "rt_hp_noop"), movMr(5n, -112n, 2n), movRm(7n, 5n, -40n), movRm(6n, 5n, -104n), movRr(2n, 0n), call("rt_hnode_replace"), movRm(2n, 5n, -112n), xaRtEpiOnto, label("rt_hp_coll"), movRm(0n, 7n, -5n), shrRi(0n, 8n), subRi(0n, 16n), shrRi(0n, 3n), movMr(5n, -112n, 0n), movRi(0n, 0n), movMr(5n, -104n, 0n), label("rt_hp_cloop"), movRm(8n, 5n, -104n), movRm(9n, 5n, -112n), cmpRr(8n, 9n), jcc("ae", "rt_hp_capp"), movRm(10n, 5n, -40n), leaRm(11n, 10n, 11n), movRx64(11n, 11n, 8n), movMr(5n, -64n, 11n), movRm(7n, 11n, 7n), movRm(6n, 5n, -48n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, "rt_hp_leaf_upd", "rt_hp_ccmp"), call("rt_equal_bool"), cmpRi(0n, 0n), jcc("ne", "rt_hp_leaf_upd"), movRm(8n, 5n, -104n), addRi(8n, 1n), movMr(5n, -104n, 8n), jmp("rt_hp_cloop"), label("rt_hp_capp"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movRm(7n, 5n, -40n), movRm(6n, 5n, -112n), movRr(2n, 0n), movRi(1n, 4294967296n), call("rt_hnode_insert"), movRi(2n, 1n), xaRtEpiOnto, label("rt_b_map_put"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), xaRtProWith(6n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), xaRtEmitHashRsiR9Onto("rt_mp"), movMr(5n, -64n, 9n), movRm(8n, 5n, -40n), movRm(7n, 8n, 11n), cmpRi(7n, 7n), jcc("ne", "rt_mp_nonempty"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movRm(1n, 5n, -64n), andRi(1n, 31n), movRi(7n, 1n), shlRcl(7n), movRr(6n, 0n), call("rt_hnode_mk1"), movRi(7n, 1n), movRr(6n, 0n), call("rt_map_alloc"), xaRtEpiOnto, label("rt_mp_nonempty"), movRm(6n, 5n, -64n), movRi(2n, 0n), movRm(1n, 5n, -48n), movRm(8n, 5n, -56n), call("rt_hnode_put"), movRm(8n, 5n, -40n), movRm(9n, 8n, 11n), cmpRr(0n, 9n), jcc("ne", "rt_mp_alloc_new"), movRr(0n, 8n), xaRtEpiOnto, label("rt_mp_alloc_new"), movRm(7n, 8n, 3n), addRr(7n, 2n), movRr(6n, 0n), call("rt_map_alloc"), xaRtEpiOnto);
}

/** Sets rdx to the count-delta flag (0, 1, or spilled child delta) returned alongside the updated hnode in FBIP put. */
function xaRtEmitFbipRdxAddedOnto(added_mode, acc) {
  if ((added_mode === 2n)) {
    return xaAsm(acc, movRm(2n, 5n, -112n));
  } else {
    return xaAsm(acc, movRi(2n, added_mode));
  }
}

/**
 * Mutates a nursery hnode slot in place for FBIP map-put, falling back to persistent rt_hnode_replace for tenured nodes
 * or nodes older than the map handle (xa-rt-emit-fbip-own-chk-onto).
 */
function xaRtEmitFbipSlotUpdOnto(slow_lbl, added_mode, acc) {
  return xaAsm(acc, movRm(7n, 5n, -40n), xaRtEmitFbipOwnChkOnto(7n, -5n, slow_lbl), movRm(10n, 5n, -104n), leaRm(8n, 7n, 11n), movXr64(8n, 10n, 0n), movRr(0n, 7n), xaRtEmitFbipRdxAddedOnto(added_mode), xaRtEpiOnto, label(slow_lbl), movRm(6n, 5n, -104n), movRr(2n, 0n), call("rt_hnode_replace"), xaRtEmitFbipRdxAddedOnto(added_mode), xaRtEpiOnto);
}

/**
 * In-place eligibility of a HAMT node / leaf pair inside rt_fbip_hnode_put: the nursery check plus "allocated after the
 * map handle" (address >= own_lo = handle + 1, kept at [rbp-120]), so a subtree a persistent map-put still shares with an
 * older live map is copied, never mutated (R2-10). r11 holds the object address after the check.
 */
function xaRtEmitFbipOwnChkOnto(vreg, neg_tag, fallback, acc) {
  return xaAsm(acc, xaRtEmitNurseryChkOnto(vreg, neg_tag, fallback), movRm(10n, 5n, -120n), cmpRr(11n, 10n), jcc("b", fallback));
}

/** Emits the collision-bucket insertion/update path for rt_fbip_hnode_put. */
function xaRtEmitFbipHnodeCollOnto(acc) {
  return xaAsm(acc, label("rt_fhp_coll"), movRm(0n, 7n, -5n), shrRi(0n, 8n), subRi(0n, 16n), shrRi(0n, 3n), movMr(5n, -112n, 0n), movRi(0n, 0n), movMr(5n, -104n, 0n), label("rt_fhp_cloop"), movRm(8n, 5n, -104n), movRm(9n, 5n, -112n), cmpRr(8n, 9n), jcc("ae", "rt_fhp_capp"), movRm(10n, 5n, -40n), leaRm(11n, 10n, 11n), movRx64(11n, 11n, 8n), movMr(5n, -64n, 11n), movRm(7n, 11n, 7n), movRm(6n, 5n, -48n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, "rt_fhp_leaf_upd", "rt_fhp_ccmp"), xaRtEmitEqSkipRsiOnto("rt_fhp_cnext"), call("rt_equal_bool"), cmpRi(0n, 0n), jcc("ne", "rt_fhp_leaf_upd"), label("rt_fhp_cnext"), movRm(8n, 5n, -104n), addRi(8n, 1n), movMr(5n, -104n, 8n), jmp("rt_fhp_cloop"), label("rt_fhp_capp"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movRm(7n, 5n, -40n), movRm(6n, 5n, -112n), movRr(2n, 0n), movRi(1n, 4294967296n), call("rt_hnode_insert"), movRi(2n, 1n), xaRtEpiOnto);
}

/**
 * Emits nursery-in-place FBIP HAMT node insertion (rt_fbip_hnode_put), mutating nursery pairs/nodes allocated after the map
 * handle (own_lo in r9, saved at [rbp-120]) and copying tenured or older ones.
 */
function xaRtEmitFbipHnodePutOnto(acc) {
  return xaAsm(acc, label("rt_fbip_hnode_put"), xaRtProWith(7n, 64n), movMr(5n, -120n, 9n), movMr(5n, -40n, 7n), movMr(5n, -48n, 1n), movMr(5n, -56n, 8n), movMr(5n, -72n, 6n), movMr(5n, -80n, 2n), movRm(11n, 7n, 3n), movMr(5n, -88n, 11n), movRi(0n, 4294967296n), testRr(11n, 0n), jcc("ne", "rt_fhp_coll"), movRr(0n, 6n), movRr(1n, 2n), shrRcl(0n), andRi(0n, 31n), movRr(1n, 0n), movRi(9n, 1n), shlRcl(9n), movMr(5n, -96n, 9n), movRr(10n, 9n), subRi(10n, 1n), andRr(10n, 11n), popcntRr(10n, 10n), movMr(5n, -104n, 10n), testRr(11n, 9n), jcc("e", "rt_fhp_absent"), leaRm(8n, 7n, 11n), movRx64(9n, 8n, 10n), testRi(9n, 4n), jcc("ne", "rt_fhp_child"), movMr(5n, -64n, 9n), movRm(7n, 9n, 7n), movRm(6n, 5n, -48n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, "rt_fhp_leaf_upd", "rt_fhp_lcmp"), xaRtEmitEqSkipRsiOnto("rt_fhp_leaf_coll"), call("rt_equal_bool"), cmpRi(0n, 0n), jcc("ne", "rt_fhp_leaf_upd"), label("rt_fhp_leaf_coll"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movMr(5n, -48n, 0n), movRm(8n, 5n, -64n), movRm(7n, 8n, 7n), call("rt_val_hash"), movRm(7n, 5n, -64n), movRm(6n, 5n, -48n), movRr(2n, 0n), movRm(1n, 5n, -72n), movRm(8n, 5n, -80n), addRi(8n, 5n), call("rt_hnode_merge2"), xaRtEmitFbipSlotUpdOnto("rt_fhp_mrg_slow", 1n), label("rt_fhp_absent"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movRm(7n, 5n, -40n), movRm(6n, 5n, -104n), movRr(2n, 0n), movRm(1n, 5n, -88n), movRm(8n, 5n, -96n), orRr(1n, 8n), call("rt_hnode_insert"), movRi(2n, 1n), xaRtEpiOnto, label("rt_fhp_leaf_upd"), movRm(8n, 5n, -64n), movRm(9n, 8n, 15n), movRm(6n, 5n, -56n), cmpRr(9n, 6n), jcc("e", "rt_fhp_noop"), xaRtEmitFbipOwnChkOnto(8n, -1n, "rt_fhp_leaf_old"), movRm(7n, 5n, -48n), movRm(9n, 8n, 7n), cmpRr(9n, 7n), jcc("e", "rt_fhp_leaf_kdone"), movMr(8n, 7n, 7n), label("rt_fhp_leaf_kdone"), movMr(8n, 15n, 6n), movRm(0n, 5n, -40n), movRi(2n, 0n), xaRtEpiOnto, label("rt_fhp_leaf_old"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), xaRtEmitFbipSlotUpdOnto("rt_fhp_lupd_slow", 0n), label("rt_fhp_noop"), movRm(0n, 5n, -40n), movRi(2n, 0n), xaRtEpiOnto, label("rt_fhp_child"), movMr(5n, -64n, 9n), movRr(7n, 9n), movRm(6n, 5n, -72n), movRm(2n, 5n, -80n), addRi(2n, 5n), movRm(1n, 5n, -48n), movRm(8n, 5n, -56n), movRm(9n, 5n, -120n), call("rt_fbip_hnode_put"), movRm(9n, 5n, -64n), cmpRr(0n, 9n), jcc("e", "rt_fhp_keep_added"), movMr(5n, -112n, 2n), xaRtEmitFbipSlotUpdOnto("rt_fhp_crepl_slow", 2n), label("rt_fhp_keep_added"), movRm(0n, 5n, -40n), xaRtEpiOnto, xaRtEmitFbipHnodeCollOnto);
}

/**
 * Emits rt_fbip_map_put (and its hnode helper), updating uniquely owned nursery map headers in place when safe. A handle
 * outside the mutable nursery window (tenured, or a with-arena result evacuated to old-gen while the subtrees it shares
 * with an older map stay in the nursery) or a sandboxed call takes persistent rt_b_map_put; otherwise own_lo (r9) =
 * handle address + 1, so only HAMT objects allocated after the handle are mutated (R2-10).
 */
function xaRtEmitFbipMapOnto(acc) {
  return xaAsm(acc, xaRtEmitFbipHnodePutOnto, label("rt_fbip_map_put"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), xaRtEmitNurseryChkOnto(7n, -5n, "rt_b_map_put"), xaRtProWith(6n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), xaRtEmitHashRsiR9Onto("rt_fmp"), movMr(5n, -64n, 9n), movRm(8n, 5n, -40n), movRm(7n, 8n, 11n), cmpRi(7n, 7n), jcc("ne", "rt_fmp_nonempty"), movRm(7n, 5n, -48n), movRm(6n, 5n, -56n), call("rt_b_cons"), movRm(1n, 5n, -64n), andRi(1n, 31n), movRi(7n, 1n), shlRcl(7n), movRr(6n, 0n), call("rt_hnode_mk1"), movRm(8n, 5n, -40n), xaRtEmitNurseryChkOnto(8n, -5n, "rt_fmp_empty_alloc"), movRm(9n, 8n, 3n), addRi(9n, 1n), movMr(8n, 3n, 9n), movMr(8n, 11n, 0n), movRr(0n, 8n), xaRtEpiOnto, label("rt_fmp_empty_alloc"), movRi(7n, 1n), movRr(6n, 0n), call("rt_map_alloc"), xaRtEpiOnto, label("rt_fmp_nonempty"), leaRm(9n, 8n, -4n), movRm(6n, 5n, -64n), movRi(2n, 0n), movRm(1n, 5n, -48n), movRm(8n, 5n, -56n), call("rt_fbip_hnode_put"), movRm(8n, 5n, -40n), movRm(9n, 8n, 11n), cmpRr(0n, 9n), jcc("ne", "rt_fmp_root_changed"), cmpRi(2n, 0n), jcc("e", "rt_fmp_noop"), label("rt_fmp_root_changed"), xaRtEmitNurseryChkOnto(8n, -5n, "rt_fmp_alloc_new"), movRm(9n, 8n, 3n), addRr(9n, 2n), movMr(8n, 3n, 9n), movMr(8n, 11n, 0n), movRr(0n, 8n), xaRtEpiOnto, label("rt_fmp_alloc_new"), movRm(7n, 8n, 3n), addRr(7n, 2n), movRr(6n, 0n), call("rt_map_alloc"), xaRtEpiOnto, label("rt_fmp_noop"), movRr(0n, 8n), xaRtEpiOnto);
}

/** Emits persistent HAMT deletion (rt_hnode_del, rt_b_map_del with singleton collapse) and sorted rt_b_map_keys/rt_hnode_keys. */
function xaRtEmitMapDelOnto(acc) {
  return xaAsm(acc, label("rt_hnode_del"), xaRtProWith(5n, 48n), movMr(5n, -40n, 7n), movMr(5n, -48n, 1n), movMr(5n, -56n, 6n), movMr(5n, -64n, 2n), movRm(11n, 7n, 3n), movMr(5n, -72n, 11n), movRm(8n, 7n, -5n), shrRi(8n, 8n), subRi(8n, 16n), shrRi(8n, 3n), movMr(5n, -96n, 8n), movRi(0n, 4294967296n), testRr(11n, 0n), jcc("ne", "rt_hd_coll"), movRr(0n, 6n), movRr(1n, 2n), shrRcl(0n), andRi(0n, 31n), movRr(1n, 0n), movRi(9n, 1n), shlRcl(9n), movMr(5n, -80n, 9n), testRr(11n, 9n), jcc("e", "rt_hd_notfound"), movRr(10n, 9n), subRi(10n, 1n), andRr(10n, 11n), popcntRr(10n, 10n), movMr(5n, -88n, 10n), leaRm(8n, 7n, 11n), movRx64(9n, 8n, 10n), movRr(0n, 9n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_hd_child"), movRm(7n, 9n, 7n), movRm(6n, 5n, -48n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, "rt_hd_drop_slot", "rt_hd_lcmp"), call("rt_equal_bool"), cmpRi(0n, 0n), jcc("ne", "rt_hd_drop_slot"), label("rt_hd_notfound"), movRm(0n, 5n, -40n), movRi(2n, 0n), xaRtEpiOnto, label("rt_hd_drop_slot"), movRm(0n, 5n, -96n), cmpRi(0n, 1n), jcc("ne", "rt_hd_chk2"), movRi(0n, 7n), movRi(2n, 1n), xaRtEpiOnto, label("rt_hd_chk2"), cmpRi(0n, 2n), jcc("ne", "rt_hd_do_remove"), movRm(0n, 5n, -64n), cmpRi(0n, 0n), jcc("le", "rt_hd_do_remove"), movRm(9n, 5n, -88n), movRi(8n, 1n), subRr(8n, 9n), movRm(10n, 5n, -40n), leaRm(11n, 10n, 11n), movRx64(0n, 11n, 8n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_hd_do_remove"), movRi(2n, 1n), xaRtEpiOnto, label("rt_hd_do_remove"), movRm(7n, 5n, -40n), movRm(6n, 5n, -88n), movRm(2n, 5n, -72n), movRm(1n, 5n, -80n), xorRr(2n, 1n), call("rt_hnode_remove"), movRi(2n, 1n), xaRtEpiOnto, label("rt_hd_child"), movRr(7n, 9n), movRm(6n, 5n, -56n), movRm(2n, 5n, -64n), addRi(2n, 5n), movRm(1n, 5n, -48n), call("rt_hnode_del"), cmpRi(2n, 0n), jcc("e", "rt_hd_notfound"), cmpRi(0n, 7n), jcc("e", "rt_hd_drop_slot"), movRr(8n, 0n), andRi(8n, 7n), cmpRi(8n, 1n), jcc("ne", "rt_hd_ch_rep"), movRm(8n, 5n, -96n), cmpRi(8n, 1n), jcc("ne", "rt_hd_ch_rep"), movRm(8n, 5n, -64n), cmpRi(8n, 0n), jcc("le", "rt_hd_ch_rep"), movRi(2n, 1n), xaRtEpiOnto, label("rt_hd_ch_rep"), movRr(2n, 0n), movRm(7n, 5n, -40n), movRm(6n, 5n, -88n), call("rt_hnode_replace"), movRi(2n, 1n), xaRtEpiOnto, label("rt_hd_coll"), movRi(0n, 0n), movMr(5n, -88n, 0n), label("rt_hd_cloop"), movRm(8n, 5n, -88n), movRm(9n, 5n, -96n), cmpRr(8n, 9n), jcc("ae", "rt_hd_notfound"), movRm(10n, 5n, -40n), leaRm(11n, 10n, 11n), movRx64(11n, 11n, 8n), movRm(7n, 11n, 7n), movRm(6n, 5n, -48n), xaRtEmitEqbIdentityOnto(7n, 6n, 0n, "rt_hd_chit", "rt_hd_ccmp"), call("rt_equal_bool"), cmpRi(0n, 0n), jcc("ne", "rt_hd_chit"), movRm(8n, 5n, -88n), addRi(8n, 1n), movMr(5n, -88n, 8n), jmp("rt_hd_cloop"), label("rt_hd_chit"), movRm(9n, 5n, -96n), cmpRi(9n, 1n), jcc("ne", "rt_hd_c2"), movRi(0n, 7n), movRi(2n, 1n), xaRtEpiOnto, label("rt_hd_c2"), cmpRi(9n, 2n), jcc("ne", "rt_hd_cgt2"), movRm(8n, 5n, -88n), movRi(9n, 1n), subRr(9n, 8n), movRm(10n, 5n, -40n), leaRm(11n, 10n, 11n), movRx64(0n, 11n, 9n), movRi(2n, 1n), xaRtEpiOnto, label("rt_hd_cgt2"), movRm(7n, 5n, -40n), movRm(6n, 5n, -88n), movRi(2n, 4294967296n), call("rt_hnode_remove"), movRi(2n, 1n), xaRtEpiOnto, label("rt_b_map_del"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), movRm(8n, 7n, 11n), cmpRi(8n, 7n), jcc("ne", "rt_md_go"), movRr(0n, 7n), ret(), label("rt_md_go"), xaRtProWith(5n, 0n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRr(7n, 6n), call("rt_val_hash"), movRm(8n, 5n, -40n), movRm(7n, 8n, 11n), movRr(6n, 0n), movRi(2n, 0n), movRm(1n, 5n, -48n), call("rt_hnode_del"), cmpRi(2n, 0n), jcc("e", "rt_md_ret_same"), movRm(8n, 5n, -40n), movRm(7n, 8n, 3n), subRi(7n, 1n), cmpRi(7n, 0n), jcc("le", "rt_md_ret_empty"), movRr(6n, 0n), call("rt_map_alloc"), xaRtEpiOnto, label("rt_md_ret_same"), movRm(0n, 5n, -40n), xaRtEpiOnto, label("rt_md_ret_empty"), movRrip(0n, "rt_val_empty_map"), xaRtEpiOnto, label("rt_b_map_keys"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_mk_nochg"), movRm(8n, 7n, 3n), movRi(9n, 4n), imulRr(8n, 9n), movRgs(0n, 328n), subRr(0n, 8n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_mk_nochg"), movRm(7n, 7n, 11n), cmpRi(7n, 7n), jcc("e", "rt_ret_nil"), xaRtProWith(4n, 0n), movRi(6n, 7n), call("rt_hnode_keys"), movRm(15n, 5n, -32n), movRm(14n, 5n, -24n), movRm(3n, 5n, -16n), movRr(4n, 5n), pop(5n), movRr(7n, 0n), xaRtEmitMkTailSortOnto, label("rt_hnode_keys"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRm(8n, 7n, -5n), shrRi(8n, 8n), subRi(8n, 16n), shrRi(8n, 3n), movMr(5n, -64n, 8n), movRi(8n, 0n), movMr(5n, -56n, 8n), label("rt_hk_loop"), movRm(8n, 5n, -56n), movRm(9n, 5n, -64n), cmpRr(8n, 9n), jcc("ae", "rt_hk_done"), movRm(10n, 5n, -40n), leaRm(11n, 10n, 11n), movRx64(7n, 11n, 8n), addRi(8n, 1n), movMr(5n, -56n, 8n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_hk_pair"), movRm(6n, 5n, -48n), call("rt_hnode_keys"), movMr(5n, -48n, 0n), jmp("rt_hk_loop"), label("rt_hk_pair"), movRm(7n, 7n, 7n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), jmp("rt_hk_loop"), label("rt_hk_done"), movRm(0n, 5n, -48n), xaRtEpiOnto);
}

/**
 * Tail-dispatch map-keys sort: inside a sandbox (gs:[320] == 2) jump to the sandbox's own
 * fuel-metered & stack-guarded xa-std-sort-keys (installed in gs:[xa-rt-tls-sortkeys-off] by xa_init_program).
 */
function xaRtEmitMkTailSortOnto(acc) {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_mk_host_sort"), movRgs(0n, xaRtTlsSortkeysOff()), cmpRi(0n, 0n), jcc("e", "rt_mk_host_sort"), jmpR(0n), label("rt_mk_host_sort"), jmp("xfn___xa_sort_keys"));
}

/** Emits rt_b_map_from_pairs and rt_b_map_merge (with recursive rt_hnode_merge_into). */
function xaRtEmitMapExtraOnto(acc) {
  return xaAsm(acc, label("rt_b_map_from_pairs"), xaRtProWith(5n, 0n), movMr(5n, -40n, 7n), movRrip(0n, "rt_val_empty_map"), movMr(5n, -48n, 0n), label("rt_mfpr_loop"), movRm(8n, 5n, -40n), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_mfpr_done"), movRm(9n, 8n, 7n), movRm(10n, 8n, 15n), movMr(5n, -40n, 10n), movRr(1n, 9n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_err_pair"), movRm(6n, 9n, 7n), movRm(2n, 9n, 15n), movRm(7n, 5n, -48n), call("rt_b_map_put"), movMr(5n, -48n, 0n), jmp("rt_mfpr_loop"), label("rt_mfpr_done"), movRm(0n, 5n, -48n), xaRtEpiOnto, label("rt_b_map_merge"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), movRm(8n, 7n, 11n), cmpRi(8n, 7n), jcc("ne", "rt_mm_chk2"), movRr(0n, 6n), ret(), label("rt_mm_chk2"), movRm(8n, 6n, 11n), cmpRi(8n, 7n), jcc("ne", "rt_mm_go"), movRr(0n, 7n), ret(), label("rt_mm_go"), movRr(6n, 7n), movRr(7n, 8n), label("rt_hnode_merge_into"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movRm(8n, 7n, -5n), shrRi(8n, 8n), subRi(8n, 16n), shrRi(8n, 3n), movMr(5n, -64n, 8n), movRi(8n, 0n), movMr(5n, -56n, 8n), label("rt_hmrg_loop"), movRm(8n, 5n, -56n), movRm(9n, 5n, -64n), cmpRr(8n, 9n), jcc("ae", "rt_hmrg_done"), movRm(10n, 5n, -40n), leaRm(11n, 10n, 11n), movRx64(7n, 11n, 8n), addRi(8n, 1n), movMr(5n, -56n, 8n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("e", "rt_hmrg_pair"), movRm(6n, 5n, -48n), call("rt_hnode_merge_into"), movMr(5n, -48n, 0n), jmp("rt_hmrg_loop"), label("rt_hmrg_pair"), movRm(6n, 7n, 7n), movRm(2n, 7n, 15n), movRm(7n, 5n, -48n), call("rt_b_map_put"), movMr(5n, -48n, 0n), jmp("rt_hmrg_loop"), label("rt_hmrg_done"), movRm(0n, 5n, -48n), xaRtEpiOnto);
}

/** Emits the complete persistent 32-way HAMT map subsystem (hashing, helpers, lookup, put, FBIP put, del/keys, from-pairs/merge). */
function xaRtEmitMapOpsOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitMapHashOnto(__th_1);
  const __th_3 = xaRtEmitMapHelpersOnto(__th_2);
  const __th_4 = xaRtEmitMapFindOnto(__th_3);
  const __th_5 = xaRtEmitMapPutOnto(__th_4);
  const __th_6 = xaRtEmitFbipMapOnto(__th_5);
  const __th_7 = xaRtEmitMapDelOnto(__th_6);
  return xaRtEmitMapExtraOnto(__th_7);
}

/**
 * Emits the common signed, unsigned, raw-struct, and packed i64-vec integer unboxer.
 * r10 selects the range and overflow diagnostic: 0=i64(oob), 1=u64(oob), 2=raw-struct(i64raw_ovf), 4=i64-vec(not_num).
 */
function xaRtEmitValToNumOnto(acc) {
  return xaAsm(acc, label("rt_i64vec_to_raw"), testRi(7n, 7n), jcc("e", "rt_v2i_fix"), movRi(10n, 4n), jmp("rt_v2n_big"), label("rt_val_to_i64"), testRi(7n, 7n), jcc("ne", "rt_v2i_big"), label("rt_v2i_fix"), movRr(0n, 7n), sarRi(0n, 3n), ret(), label("rt_v2i_big"), movRi(10n, 0n), jmp("rt_v2n_big"), label("rt_val_to_raw_i64"), testRi(7n, 7n), jcc("ne", "rt_v2raw_big"), movRr(0n, 7n), sarRi(0n, 3n), ret(), label("rt_v2raw_big"), movRi(10n, 2n), jmp("rt_v2n_big"), label("rt_val_to_u64"), testRi(7n, 7n), jcc("ne", "rt_v2u_big"), cmpRi(7n, 0n), jcc("l", "rt_prim_oob"), movRr(0n, 7n), sarRi(0n, 3n), ret(), label("rt_v2u_big"), movRi(10n, 1n), label("rt_v2n_big"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_v2u_err"), movRm(1n, 7n, 10n), cmpRi(1n, 2n), jcc("a", "rt_v2n_ovf"), movRi(0n, 0n), cmpRi(1n, 0n), jcc("le", "rt_v2n_sign"), leaRm(8n, 7n, 18n), movRi(9n, 0n), movRx32(0n, 8n, 9n), cmpRi(1n, 1n), jcc("e", "rt_v2n_sign"), movRi(9n, 1n), movRx32(2n, 8n, 9n), shlRi(2n, 32n), orRr(0n, 2n), label("rt_v2n_sign"), movRm(1n, 7n, 2n), cmpRi(1n, 0n), jcc("l", "rt_v2n_neg"), cmpRi(10n, 1n), jcc("e", "rt_v2u_ret"), testRr(0n, 0n), jcc("s", "rt_v2n_ovf"), ret(), label("rt_v2n_neg"), cmpRi(10n, 1n), jcc("e", "rt_v2n_ovf"), movRi(2n, 1n), shlRi(2n, 63n), cmpRr(0n, 2n), jcc("a", "rt_v2n_ovf"), negR(0n), label("rt_v2u_ret"), ret(), label("rt_v2n_ovf"), cmpRi(10n, 2n), jcc("e", "rt_err_i64raw_ovf"), cmpRi(10n, 4n), jcc("e", "rt_v2u_err"), jmp("rt_prim_oob"), label("rt_v2u_err"), leaRip(7n, "rt_msg_not_num"), jmp("rt_fatal"));
}

/** Emits numeric unboxing helpers and bytes constructors (bytes-byte via static 256-entry table, bytes-u32, bytes-u64, bytes-concat). */
function xaRtEmitBytesOpsOnto(acc) {
  return xaAsm(acc, xaRtEmitValToNumOnto, label("rt_bytes_notstr"), leaRip(7n, "rt_msg_not_str"), jmp("rt_fatal"), label("rt_b_bytes_byte"), testRi(7n, 7n), jcc("ne", "rt_bb_big"), sarRi(7n, 3n), jmp("rt_bb_go"), label("rt_bb_big"), call("rt_val_to_u64"), movRr(7n, 0n), label("rt_bb_go"), andRi(7n, 255n), leaRip(8n, "xa_bss_base"), addRi(8n, 33280n), movRx64(0n, 8n, 7n), ret(), label("rt_b_bytes_u32"), testRi(7n, 7n), jcc("ne", "rt_bu32_big"), movRr(2n, 7n), sarRi(2n, 3n), jmp("rt_bu32_go"), label("rt_bu32_big"), call("rt_val_to_u64"), movRr(2n, 0n), label("rt_bu32_go"), xaRtProWith(3n, 16n), movMr(5n, -40n, 2n), movRi(7n, 24n), call("rt_alloc"), movRi(1n, 6160n), movMr(0n, 0n, 1n), movRi(1n, 4n), movMr(0n, 8n, 1n), movRm(2n, 5n, -40n), shlRi(2n, 32n), shrRi(2n, 32n), movMr(0n, 16n, 2n), addRi(0n, 2n), xaRtEpiOnto, label("rt_b_bytes_u64"), testRi(7n, 7n), jcc("ne", "rt_bu64_big"), movRr(2n, 7n), sarRi(2n, 3n), jmp("rt_bu64_go"), label("rt_bu64_big"), call("rt_val_to_u64"), movRr(2n, 0n), label("rt_bu64_go"), xaRtProWith(3n, 16n), movMr(5n, -40n, 2n), movRi(7n, 32n), call("rt_alloc"), movRi(1n, 8208n), movMr(0n, 0n, 1n), movRi(1n, 8n), movMr(0n, 8n, 1n), movRm(2n, 5n, -40n), movMr(0n, 16n, 2n), movRi(1n, 0n), movMr(0n, 24n, 1n), addRi(0n, 2n), xaRtEpiOnto, label("rt_b_bytes_concat"), movRrip(6n, "rt_val_empty_str"), jmp("rt_b_string_join"), xaRtEmitBytesPatchIoOnto);
}

/** Emits copy-on-write bytes-patch-u32, capability-checked bytes-write-file, variadic fx-sub, and chains byte readers. */
function xaRtEmitBytesPatchIoOnto(acc) {
  return xaAsm(acc, label("rt_b_bytes_patch_u32"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), movRm(1n, 7n, 6n), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), movRr(8n, 6n), addRi(8n, 4n), cmpRr(8n, 1n), jcc("g", "rt_prim_oob"), testRi(2n, 7n), jcc("ne", "rt_bp32_big"), sarRi(2n, 3n), jmp("rt_bp32_go"), label("rt_bp32_big"), push(7n), push(6n), movRr(7n, 2n), call("rt_val_to_u64"), movRr(2n, 0n), pop(6n), pop(7n), label("rt_bp32_go"), xaRtProWith(4n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movRm(1n, 7n, 6n), movMr(5n, -64n, 1n), xaRtEmitStrFuelOnto(1n, 8n, "rt_bp32_sbok"), movRr(7n, 1n), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -72n, 7n), call("rt_alloc"), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(1n, 5n, -64n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), leaRm(7n, 0n, 16n), leaRm(6n, 8n, 14n), call("rt_memcpy_fast"), movRi(2n, 0n), movMr8(7n, 0n, 2n), movRm(8n, 5n, -48n), movRm(2n, 5n, -56n), leaRm(11n, 0n, 16n), addRr(11n, 8n), movMr8(11n, 0n, 2n), shrRi(2n, 8n), movMr8(11n, 1n, 2n), shrRi(2n, 8n), movMr8(11n, 2n, 2n), shrRi(2n, 8n), movMr8(11n, 3n, 2n), addRi(0n, 2n), xaRtEpiOnto, label("rt_b_bytes_write_file"), movRi(1n, 4n), call("rt_sb_chk_cap"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), xaRtEmitBwfNulOnto, movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), sarRi(2n, 3n), movMr(5n, -56n, 2n), xaRtEmitBwfModeOnto, movRr(8n, 7n), leaRm(7n, 6n, 14n), leaRm(6n, 8n, 14n), movRm(2n, 8n, 6n), call("rt_write_cstr_file"), movRm(8n, 5n, -48n), leaRm(7n, 8n, 14n), movRm(6n, 5n, -56n), movRi(0n, 90n), movRi(0n, 0n), movRrip(0n, "rt_val_t"), xaRtEpiOnto, label("rt_b_fx_sub_v"), cmpRi(7n, 1n), jcc("ne", "rt_fxsubv_2"), xaRtEmitFxsubv1ChkOnto, negR(0n), ret(), label("rt_fxsubv_2"), cmpRi(7n, 2n), jcc("ne", "rt_err_arity"), movRm(0n, 6n, 0n), xaRtEmitFxsubv2ChkOnto, subRr(0n, 1n), ret(), xaRtEmitBytesReadOnto);
}

/** Emits raw integer boxers (rt_u64_to_val, rt_i64_to_val promoting out-of-fixnum values to 2-limb BigInts) and byte readers. */
function xaRtEmitBytesReadOnto(acc) {
  return xaAsm(acc, label("rt_u64_to_val"), movRi(11n, 1152921504606846975n), cmpRr(7n, 11n), jcc("a", "rt_u64_big"), movRr(0n, 7n), shlRi(0n, 3n), ret(), label("rt_u64_big"), xaRtProWith(3n, 16n), movMr(5n, -40n, 7n), movRi(7n, 2n), movRi(6n, 1n), call("rt_alloc_big"), leaRm(8n, 0n, 18n), movRm(1n, 5n, -40n), movRi(2n, 0n), movXr32(8n, 2n, 1n), shrRi(1n, 32n), movRi(2n, 1n), movXr32(8n, 2n, 1n), xaRtEpiOnto, label("rt_i64_to_val"), movRi(11n, 1152921504606846975n), cmpRr(7n, 11n), jcc("g", "rt_u64_big"), movRi(11n, -1152921504606846976n), cmpRr(7n, 11n), jcc("l", "rt_i64_big_neg"), movRr(0n, 7n), shlRi(0n, 3n), ret(), label("rt_i64_big_neg"), xaRtProWith(3n, 16n), negR(7n), movMr(5n, -40n, 7n), movRi(7n, 2n), movRi(6n, -1n), call("rt_alloc_big"), leaRm(8n, 0n, 18n), movRm(1n, 5n, -40n), movRi(2n, 0n), movXr32(8n, 2n, 1n), shrRi(1n, 32n), movRi(2n, 1n), movXr32(8n, 2n, 1n), xaRtEpiOnto, xaRtEmitBytesAtOnto);
}

/** Emits bounds-checked little-endian rt_b_bytes_u32_at and rt_b_bytes_u64_at readers over Alien byte strings. */
function xaRtEmitBytesAtOnto(acc) {
  return xaAsm(acc, label("rt_b_bytes_u32_at"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), movRm(1n, 7n, 6n), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), movRr(8n, 1n), subRr(8n, 6n), cmpRi(8n, 4n), jcc("l", "rt_prim_oob"), leaRm(8n, 7n, 14n), addRr(8n, 6n), movRi(9n, 0n), movRx32(0n, 8n, 9n), shlRi(0n, 3n), ret(), label("rt_b_bytes_u64_at"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), movRm(1n, 7n, 6n), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), movRr(8n, 1n), subRr(8n, 6n), cmpRi(8n, 8n), jcc("l", "rt_prim_oob"), leaRm(8n, 7n, 14n), addRr(8n, 6n), movRm(7n, 8n, 0n), jmp("rt_u64_to_val"));
}

/** Emits bounds-checked little-endian signed 64-bit reader rt_b_bytes_i64_at. */
function xaRtEmitBytesI64AtOnto(acc) {
  return xaAsm(acc, label("rt_b_bytes_i64_at"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), movRm(1n, 7n, 6n), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), movRr(8n, 1n), subRr(8n, 6n), cmpRi(8n, 8n), jcc("l", "rt_prim_oob"), leaRm(8n, 7n, 14n), addRr(8n, 6n), movRm(7n, 8n, 0n), jmp("rt_i64_to_val"));
}

/** Emits shared argument validation for byte scanners (string tag check, fixnum start index clamped at 0, length bound). */
function xaRtEmitBytesScanEntryOnto(pos_lbl, ret_len_lbl, acc) {
  return xaAsm(acc, movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("ge", pos_lbl), movRi(6n, 0n), label(pos_lbl), movRm(8n, 7n, 6n), cmpRr(6n, 8n), jcc("ge", ret_len_lbl), leaRm(7n, 7n, 14n));
}

/** Probes one byte at [r11+disp] against a 256-byte classification LUT in r10 and branches on match/mismatch. */
function xaRtEmitLutProbePtrOnto(disp, cc, hit_lbl, acc) {
  return xaAsm(acc, movzxRm8(0n, 11n, disp), movzxRx8(0n, 10n, 0n), cmpRi(0n, 0n), jcc(cc, hit_lbl));
}

/** Unrolls four consecutive byte LUT probes at offsets 0..3 for fast scalar scanning and SSE tails. */
function xaRtEmitLutUnroll4Onto(cc, hit0, hit1, hit2, hit3, acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitLutProbePtrOnto(0n, cc, hit0, __th_1);
  const __th_3 = xaRtEmitLutProbePtrOnto(1n, cc, hit1, __th_2);
  const __th_4 = xaRtEmitLutProbePtrOnto(2n, cc, hit2, __th_3);
  return xaRtEmitLutProbePtrOnto(3n, cc, hit3, __th_4);
}

/** Emits bounded sandbox-metered byte LUT scanner for bytes-skip-ws and bytes-scan-atom (1 fuel per 64 scanned bytes). */
function xaRtEmitBytesScanSbOnto(pfx, lut_lbl, hit_cc, acc) {
  return xaAsm(acc, label((pfx + "_sb")), movRgs(9n, 328n), cmpRi(9n, 0n), jcc("le", (pfx + "_sb_oom")), movRr(1n, 8n), cmpRi(9n, 1048576n), jcc("g", (pfx + "_sb_limok")), movRr(11n, 9n), shlRi(11n, 6n), addRr(11n, 6n), cmpRr(11n, 8n), jcc("ae", (pfx + "_sb_limok")), movRr(1n, 11n), label((pfx + "_sb_limok")), leaRip(10n, lut_lbl), movRr(11n, 6n), label((pfx + "_sb_lp")), cmpRr(11n, 1n), jcc("ae", (pfx + "_sb_end")), movzxRx8(0n, 7n, 11n), movzxRx8(0n, 10n, 0n), cmpRi(0n, 0n), jcc(hit_cc, (pfx + "_sb_hit")), addRi(11n, 1n), jmp((pfx + "_sb_lp")), label((pfx + "_sb_end")), cmpRr(1n, 8n), jcc("b", (pfx + "_sb_oom")), label((pfx + "_sb_hit")), movRr(2n, 11n), subRr(2n, 6n), shrRi(2n, 6n), addRi(2n, 1n), movRgs(0n, 328n), subRr(0n, 2n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), movRr(0n, 11n), shlRi(0n, 3n), ret(), label((pfx + "_sb_oom")), movRi(0n, -1n), movGsr(328n, 0n), jmp("rt_sandbox_fuel_err"));
}

/** Emits SSE2-accelerated rt_b_bytes_skip_ws comparing 16 bytes at a time against space/tab/LF/CR with 4x LUT tail. */
function xaRtEmitSseSkipWsOnto(acc) {
  return xaAsm(acc, label("rt_b_bytes_skip_ws"), xaRtEmitBytesScanEntryOnto("rt_bsw_pos_ok", "rt_bsw_ret_len"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_bsw_sb"), leaRip(10n, "rt_lut_ws_256"), movzxRx8(0n, 7n, 6n), movzxRx8(0n, 10n, 0n), cmpRi(0n, 0n), jcc("e", "rt_bsw_ret_pos"), addRi(6n, 1n), movRr(9n, 8n), subRr(9n, 6n), cmpRi(9n, 16n), jcc("l", "rt_bsw_tail"), movRr(11n, 7n), addRr(11n, 6n), xaRtEmitLutProbePtrOnto(0n, "e", "rt_bsw_hit_ptr"), xaRtEmitLutProbePtrOnto(1n, "e", "rt_bsw_hit1"), xaRtEmitLutProbePtrOnto(2n, "e", "rt_bsw_hit2"), addRi(11n, 3n), movRr(9n, 7n), addRr(9n, 8n), movRr(1n, 9n), subRr(1n, 11n), cmpRi(1n, 16n), jcc("l", "rt_bsw_tail_ptr"), leaRip(1n, "rt_sse_ws_sp"), movdquXm(1n, 1n, 0n), movdquXm(2n, 1n, 16n), movdquXm(3n, 1n, 32n), movdquXm(4n, 1n, 48n), subRi(9n, 16n), label("rt_bsw_sse"), cmpRr(11n, 9n), jcc("a", "rt_bsw_sse_end"), movdquXm(0n, 11n, 0n), movdqaXx(5n, 0n), movdqaXx(6n, 0n), movdqaXx(7n, 0n), pcmpeqbXx(0n, 1n), pcmpeqbXx(5n, 2n), porXx(0n, 5n), pcmpeqbXx(6n, 3n), porXx(0n, 6n), pcmpeqbXx(7n, 4n), porXx(0n, 7n), pmovmskbRx(0n, 0n), xorRi(0n, 65535n), jcc("ne", "rt_bsw_hit"), addRi(11n, 16n), jmp("rt_bsw_sse"), label("rt_bsw_hit"), bsfRr(0n, 0n), addRr(11n, 0n), label("rt_bsw_hit_ptr"), subRr(11n, 7n), movRr(0n, 11n), shlRi(0n, 3n), ret(), label("rt_bsw_hit1"), subRr(11n, 7n), leaRm(0n, 11n, 1n), shlRi(0n, 3n), ret(), label("rt_bsw_hit2"), subRr(11n, 7n), leaRm(0n, 11n, 2n), shlRi(0n, 3n), ret(), label("rt_bsw_hit3"), subRr(11n, 7n), leaRm(0n, 11n, 3n), shlRi(0n, 3n), ret(), label("rt_bsw_sse_end"), addRi(9n, 16n), jmp("rt_bsw_tail_ptr"), label("rt_bsw_tail"), movRr(11n, 7n), addRr(11n, 6n), movRr(9n, 7n), addRr(9n, 8n), label("rt_bsw_tail_ptr"), leaRm(1n, 9n, -4n), label("rt_bsw_tail4"), cmpRr(11n, 1n), jcc("a", "rt_bsw_tail1"), xaRtEmitLutUnroll4Onto("e", "rt_bsw_hit_ptr", "rt_bsw_hit1", "rt_bsw_hit2", "rt_bsw_hit3"), addRi(11n, 4n), jmp("rt_bsw_tail4"), label("rt_bsw_tail1"), cmpRr(11n, 9n), jcc("ae", "rt_bsw_ret_len"), xaRtEmitLutProbePtrOnto(0n, "e", "rt_bsw_hit_ptr"), addRi(11n, 1n), jmp("rt_bsw_tail1"), label("rt_bsw_ret_pos"), movRr(0n, 6n), shlRi(0n, 3n), ret(), label("rt_bsw_ret_len"), call("rt_sandbox_tick"), movRr(0n, 8n), shlRi(0n, 3n), ret(), xaRtEmitBytesScanSbOnto("rt_bsw", "rt_lut_ws_256", "e"));
}

/** Emits 4x-unrolled LUT scanner rt_b_bytes_scan_atom advancing to the next S-expression delimiter byte. */
function xaRtEmitSseScanAtomOnto(acc) {
  return xaAsm(acc, label("rt_b_bytes_scan_atom"), xaRtEmitBytesScanEntryOnto("rt_scanat_pos_ok", "rt_scanat_ret_len"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_scanat_sb"), leaRip(10n, "rt_lut_delim_256"), movRr(11n, 7n), addRr(11n, 6n), movRr(9n, 7n), addRr(9n, 8n), leaRm(1n, 9n, -4n), label("rt_scanat_loop4"), cmpRr(11n, 1n), jcc("a", "rt_scanat_tail1"), xaRtEmitLutUnroll4Onto("ne", "rt_scanat_hit_ptr", "rt_scanat_hit1", "rt_scanat_hit2", "rt_scanat_hit3"), addRi(11n, 4n), jmp("rt_scanat_loop4"), label("rt_scanat_tail1"), cmpRr(11n, 9n), jcc("ae", "rt_scanat_ret_len"), xaRtEmitLutProbePtrOnto(0n, "ne", "rt_scanat_hit_ptr"), addRi(11n, 1n), jmp("rt_scanat_tail1"), label("rt_scanat_hit1"), subRr(11n, 7n), leaRm(0n, 11n, 1n), shlRi(0n, 3n), ret(), label("rt_scanat_hit2"), subRr(11n, 7n), leaRm(0n, 11n, 2n), shlRi(0n, 3n), ret(), label("rt_scanat_hit3"), subRr(11n, 7n), leaRm(0n, 11n, 3n), shlRi(0n, 3n), ret(), label("rt_scanat_hit_ptr"), subRr(11n, 7n), movRr(0n, 11n), shlRi(0n, 3n), ret(), label("rt_scanat_ret_len"), call("rt_sandbox_tick"), movRr(0n, 8n), shlRi(0n, 3n), ret(), xaRtEmitBytesScanSbOnto("rt_scanat", "rt_lut_delim_256", "ne"));
}

/** Emits SSE2 pcmpeqb/pmovmskb byte search rt_b_bytes_find_byte (32B unrolled + overlap tail) and typed _raw entry returning offset or -1. */
function xaRtEmitSseFindByteOnto(acc) {
  return xaAsm(acc, label("rt_b_bytes_find_byte"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_bytes_notstr"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), label("rt_b_bytes_find_byte_raw"), sarRi(6n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_bfb_pos_ok"), movRi(6n, 0n), label("rt_bfb_pos_ok"), movRm(8n, 7n, 6n), cmpRr(6n, 8n), jcc("ge", "rt_bfb_miss"), sarRi(2n, 3n), andRi(2n, 255n), leaRm(7n, 7n, 14n), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", "rt_bfb_sb"), label("rt_bfb_unsb_go"), cmpRi(8n, 16n), jcc("l", "rt_bfb_tail"), movRi(11n, 72340172838076673n), movRr(0n, 2n), imulRr(0n, 11n), movqXr(1n, 0n), punpcklqdqXx(1n, 1n), movRr(10n, 7n), addRr(10n, 6n), movRr(11n, 7n), addRr(11n, 8n), leaRm(9n, 11n, -32n), label("rt_bfb_sse32"), cmpRr(10n, 9n), jcc("a", "rt_bfb_sse16"), movdquXm(0n, 10n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), movdquXm(0n, 10n, 16n), pcmpeqbXx(0n, 1n), pmovmskbRx(1n, 0n), shlRi(1n, 16n), orRr(0n, 1n), jcc("ne", "rt_bfb_hit"), addRi(10n, 32n), jmp("rt_bfb_sse32"), label("rt_bfb_sse16"), leaRm(9n, 11n, -16n), cmpRr(10n, 9n), jcc("a", "rt_bfb_ovf"), movdquXm(0n, 10n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), cmpRi(0n, 0n), jcc("ne", "rt_bfb_hit"), addRi(10n, 16n), label("rt_bfb_ovf"), cmpRr(10n, 11n), jcc("ae", "rt_bfb_miss_unsb"), movdquXm(0n, 9n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), movRr(1n, 10n), subRr(1n, 9n), shrRcl(0n), cmpRi(0n, 0n), jcc("ne", "rt_bfb_hit"), jmp("rt_bfb_miss_unsb"), label("rt_bfb_hit"), bsfRr(0n, 0n), addRr(10n, 0n), subRr(10n, 7n), movRr(0n, 10n), shlRi(0n, 3n), ret(), label("rt_bfb_tail"), cmpRr(6n, 8n), jcc("ae", "rt_bfb_miss_unsb"), movzxRx8(0n, 7n, 6n), cmpRr(0n, 2n), jcc("e", "rt_bfb_ret_pos"), addRi(6n, 1n), jmp("rt_bfb_tail"), label("rt_bfb_ret_pos"), movRr(0n, 6n), shlRi(0n, 3n), ret(), label("rt_bfb_miss"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_bfb_miss_unsb"), call("rt_sandbox_tick"), label("rt_bfb_miss_unsb"), movRi(0n, -8n), ret(), label("rt_bfb_sb"), movRgs(9n, 328n), cmpRi(9n, 0n), jcc("le", "rt_bfb_sb_oom"), movRr(1n, 8n), cmpRi(9n, 1048576n), jcc("g", "rt_bfb_sb_limok"), movRr(11n, 9n), shlRi(11n, 6n), addRr(11n, 6n), cmpRr(11n, 8n), jcc("ae", "rt_bfb_sb_limok"), movRr(1n, 11n), label("rt_bfb_sb_limok"), movRr(11n, 6n), label("rt_bfb_sb_lp"), cmpRr(11n, 1n), jcc("ae", "rt_bfb_sb_end"), movzxRx8(0n, 7n, 11n), cmpRr(0n, 2n), jcc("e", "rt_bfb_sb_hit"), addRi(11n, 1n), jmp("rt_bfb_sb_lp"), label("rt_bfb_sb_end"), cmpRr(1n, 8n), jcc("b", "rt_bfb_sb_oom"), movRr(10n, 8n), subRr(10n, 6n), shrRi(10n, 6n), addRi(10n, 1n), movRgs(0n, 328n), subRr(0n, 10n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), movRi(0n, -8n), ret(), label("rt_bfb_sb_hit"), movRr(10n, 11n), subRr(10n, 6n), shrRi(10n, 6n), addRi(10n, 1n), movRgs(0n, 328n), subRr(0n, 10n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), movRr(0n, 11n), shlRi(0n, 3n), ret(), label("rt_bfb_sb_oom"), movRi(0n, -1n), movGsr(328n, 0n), jmp("rt_sandbox_fuel_err"));
}

/** Emits bytes-i64-at together with the SSE2/LUT byte scanning primitives (skip-ws, scan-atom, find-byte). */
function xaRtEmitSseScanOpsOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitBytesI64AtOnto(__th_1);
  const __th_3 = xaRtEmitSseSkipWsOnto(__th_2);
  const __th_4 = xaRtEmitSseScanAtomOnto(__th_3);
  return xaRtEmitSseFindByteOnto(__th_4);
}

/** Emits zero-copy string slice creation (rt_b_slice with nursery fast path), slicep, slice-len, and slice-ref. */
function xaRtEmitSliceCoreOnto(acc) {
  return xaAsm(acc, label("rt_b_slice"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), sarRi(2n, 3n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sl_tag5"), movRi(8n, 0n), movRm(9n, 7n, 6n), jmp("rt_sl_chk"), label("rt_sl_tag5"), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(8n, 7n, 11n), movRm(9n, 7n, 19n), movRm(7n, 7n, 3n), label("rt_sl_chk"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 2n), jcc("g", "rt_prim_oob"), cmpRr(2n, 9n), jcc("g", "rt_prim_oob"), addRr(8n, 6n), subRr(2n, 6n), movRr(0n, 12n), addRi(0n, 32n), cmpRr(0n, 13n), jcc("a", "rt_sl_slow"), movRi(1n, 8392n), movMr(12n, 0n, 1n), movMr(12n, 8n, 7n), movMr(12n, 16n, 8n), movMr(12n, 24n, 2n), leaRm(0n, 12n, 5n), addRi(12n, 32n), ret(), label("rt_sl_slow"), xaRtProWith(4n, 16n), movMr(5n, -40n, 7n), movMr(5n, -48n, 8n), movMr(5n, -56n, 2n), movRi(7n, 32n), call("rt_alloc"), movRi(1n, 8392n), movMr(0n, 0n, 1n), movRm(7n, 5n, -40n), movMr(0n, 8n, 7n), movRm(8n, 5n, -48n), movMr(0n, 16n, 8n), movRm(2n, 5n, -56n), movMr(0n, 24n, 2n), addRi(0n, 5n), xaRtEpiOnto, label("rt_b_slicep"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_ret_nil"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_slice_len"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_prim_oob"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_prim_oob"), movRm(0n, 7n, 19n), shlRi(0n, 3n), ret(), label("rt_b_slice_ref"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_prim_oob"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_prim_oob"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, 19n), cmpRi(6n, 0n), jcc("ge", "rt_slref_pos"), addRr(6n, 1n), label("rt_slref_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), movRm(8n, 7n, 3n), movRm(9n, 7n, 11n), leaRm(8n, 8n, 14n), addRr(8n, 9n), movzxRx8(0n, 8n, 6n), shlRi(0n, 3n), ret());
}

/** Emits slice materialization (slice->string with 0/1-byte fast paths, slice->symbol) and 8-byte-stride slice-eq. */
function xaRtEmitSliceConvEqOnto(acc) {
  return xaAsm(acc, label("rt_b_slice_to_string"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_prim_oob"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_prim_oob"), movRm(1n, 7n, 19n), cmpRi(1n, 0n), jcc("ne", "rt_sl2s_chk1"), movRrip(0n, "rt_val_empty_str"), ret(), label("rt_sl2s_chk1"), cmpRi(1n, 1n), jcc("ne", "rt_sl2s_alloc"), movRm(8n, 7n, 3n), movRm(9n, 7n, 11n), leaRm(8n, 8n, 14n), movzxRx8(1n, 8n, 9n), leaRip(2n, "xa_bss_base"), addRi(2n, 33280n), movRx64(0n, 2n, 1n), ret(), label("rt_sl2s_alloc"), xaRtProWith(4n, 16n), movMr(5n, -40n, 7n), movMr(5n, -56n, 1n), movRr(7n, 1n), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -48n, 7n), call("rt_alloc"), movRm(2n, 5n, -48n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(1n, 5n, -56n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), movRm(6n, 8n, 3n), movRm(9n, 8n, 11n), leaRm(6n, 6n, 14n), addRr(6n, 9n), leaRm(7n, 0n, 16n), call("rt_memcpy_fast"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), xaRtEpiOnto, label("rt_b_slice_to_symbol"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_prim_oob"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_prim_oob"), movRm(8n, 7n, 3n), movRm(9n, 7n, 11n), movRm(6n, 7n, 19n), leaRm(7n, 8n, 14n), addRr(7n, 9n), jmp("rt_intern_buf"), label("rt_b_slice_eq"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sleq_a5"), movRm(8n, 7n, 6n), leaRm(7n, 7n, 14n), jmp("rt_sleq_b"), label("rt_sleq_a5"), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(8n, 7n, 19n), movRm(1n, 7n, 11n), movRm(7n, 7n, 3n), leaRm(7n, 7n, 14n), addRr(7n, 1n), label("rt_sleq_b"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sleq_b5"), movRm(9n, 6n, 6n), leaRm(6n, 6n, 14n), jmp("rt_sleq_cmp"), label("rt_sleq_b5"), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(9n, 6n, 19n), movRm(1n, 6n, 11n), movRm(6n, 6n, 3n), leaRm(6n, 6n, 14n), addRr(6n, 1n), label("rt_sleq_cmp"), cmpRr(8n, 9n), jcc("ne", "rt_ret_nil"), movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", "rt_sleq_peq"), movRr(10n, 8n), shrRi(10n, 6n), addRi(10n, 1n), movRgs(0n, 328n), subRr(0n, 10n), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label("rt_sleq_peq"), cmpRr(7n, 6n), jcc("e", "rt_ret_t"), label("rt_sleq_cmp_bytes"), cmpRi(8n, 32n), jcc("b", "rt_sleq_q"), subRi(4n, 32n), movupdMx(4n, 0n, 0n), movupdMx(4n, 16n, 1n), label("rt_sleq_sse32"), cmpRi(8n, 32n), jcc("b", "rt_sleq_sse16"), movdquXm(0n, 7n, 0n), movdquXm(1n, 6n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), movdquXm(0n, 7n, 16n), movdquXm(1n, 6n, 16n), pcmpeqbXx(0n, 1n), pmovmskbRx(1n, 0n), andRr(0n, 1n), cmpRi(0n, 65535n), jcc("ne", "rt_sleq_sse_nil"), addRi(7n, 32n), addRi(6n, 32n), subRi(8n, 32n), jmp("rt_sleq_sse32"), label("rt_sleq_sse16"), cmpRi(8n, 16n), jcc("b", "rt_sleq_sse_done"), movdquXm(0n, 7n, 0n), movdquXm(1n, 6n, 0n), pcmpeqbXx(0n, 1n), pmovmskbRx(0n, 0n), cmpRi(0n, 65535n), jcc("ne", "rt_sleq_sse_nil"), addRi(7n, 16n), addRi(6n, 16n), subRi(8n, 16n), label("rt_sleq_sse_done"), movupdXm(0n, 4n, 0n), movupdXm(1n, 4n, 16n), addRi(4n, 32n), label("rt_sleq_q"), cmpRi(8n, 8n), jcc("b", "rt_sleq_d4"), movRm(0n, 7n, 0n), movRm(11n, 6n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_ret_nil"), addRi(7n, 8n), addRi(6n, 8n), subRi(8n, 8n), jmp("rt_sleq_q"), label("rt_sleq_sse_nil"), movupdXm(0n, 4n, 0n), movupdXm(1n, 4n, 16n), addRi(4n, 32n), jmp("rt_ret_nil"), label("rt_sleq_d4"), cmpRi(8n, 4n), jcc("b", "rt_sleq_b1"), movRm32(0n, 7n, 0n), movRm32(11n, 6n, 0n), cmpRr(0n, 11n), jcc("ne", "rt_ret_nil"), addRi(7n, 4n), addRi(6n, 4n), subRi(8n, 4n), label("rt_sleq_b1"), movRi(10n, 0n), label("rt_sleq_bl"), cmpRr(10n, 8n), jcc("ae", "rt_ret_t"), movzxRx8(0n, 7n, 10n), movzxRx8(11n, 6n, 10n), cmpRr(0n, 11n), jcc("ne", "rt_ret_nil"), addRi(10n, 1n), jmp("rt_sleq_bl"));
}

/** Emits -O2 slice-deforested range primitives (rt_str_range_to_sym, rt_map_get_str_range, rt_str_range_eq) avoiding slice allocation. */
function xaRtEmitO2RangePrimsOnto(acc) {
  return xaAsm(acc, label("rt_str_range_to_sym"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), sarRi(2n, 3n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sr2s_tag5"), movRm(9n, 7n, 6n), cmpRr(2n, 9n), jcc("a", "rt_prim_oob"), cmpRr(6n, 2n), jcc("a", "rt_prim_oob"), leaRm(7n, 7n, 14n), addRr(7n, 6n), subRr(2n, 6n), movRr(6n, 2n), jmp("rt_intern_buf"), label("rt_sr2s_tag5"), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(8n, 7n, 11n), movRm(9n, 7n, 19n), movRm(7n, 7n, 3n), cmpRr(2n, 9n), jcc("a", "rt_prim_oob"), cmpRr(6n, 2n), jcc("a", "rt_prim_oob"), leaRm(7n, 7n, 14n), addRr(7n, 8n), addRr(7n, 6n), subRr(2n, 6n), movRr(6n, 2n), jmp("rt_intern_buf"), label("rt_map_get_str_range"), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), testRi(1n, 7n), jcc("ne", "rt_prim_oob"), sarRi(2n, 3n), sarRi(1n, 3n), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_mgsr_s5"), movRi(8n, 0n), movRm(9n, 6n, 6n), jmp("rt_mgsr_schk"), label("rt_mgsr_s5"), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(8n, 6n, 11n), movRm(9n, 6n, 19n), movRm(6n, 6n, 3n), label("rt_mgsr_schk"), cmpRi(2n, 0n), jcc("l", "rt_prim_oob"), cmpRr(2n, 1n), jcc("g", "rt_prim_oob"), cmpRr(1n, 9n), jcc("g", "rt_prim_oob"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_not_map"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("ne", "rt_err_not_map"), leaRm(6n, 6n, 14n), addRr(6n, 8n), addRr(6n, 2n), subRr(1n, 2n), movRm(8n, 7n, 11n), cmpRi(8n, 7n), jcc("e", "rt_ret_nil"), movRr(7n, 6n), movRr(6n, 1n), push(8n), movRrip(11n, "rt_hash_seed"), movRr(9n, 6n), movRr(10n, 7n), call("rt_vh_sloop"), pop(8n), movRr(9n, 0n), movRi(10n, 0n), label("rt_mgsr_loop"), movRm(11n, 8n, 3n), movRi(0n, 4294967296n), testRr(11n, 0n), jcc("ne", "rt_mgsr_coll"), movRr(0n, 9n), movRr(1n, 10n), shrRcl(0n), andRi(0n, 31n), movRr(1n, 0n), movRi(2n, 1n), shlRcl(2n), testRr(11n, 2n), jcc("e", "rt_ret_nil"), subRi(2n, 1n), andRr(2n, 11n), popcntRr(2n, 2n), leaRm(0n, 8n, 11n), movRx64(2n, 0n, 2n), movRr(8n, 2n), addRi(10n, 5n), testRi(2n, 4n), jcc("ne", "rt_mgsr_loop"), label("rt_mgsr_leaf"), movRm(0n, 2n, 7n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 5n), jcc("ne", "rt_ret_nil"), movRm(1n, 0n, -5n), andRi(1n, 248n), cmpRi(1n, 200n), jcc("ne", "rt_ret_nil"), movRm(1n, 0n, 19n), cmpRr(1n, 6n), jcc("ne", "rt_ret_nil"), movRm(1n, 0n, 11n), movRm(0n, 0n, 3n), leaRm(0n, 0n, 14n), addRr(0n, 1n), label("rt_mgsr_lcmp"), cmpRr(7n, 0n), jcc("e", "rt_mgsr_lhit"), label("rt_mgsr_lq"), cmpRi(6n, 8n), jcc("b", "rt_mgsr_lb1"), movRm(8n, 7n, 0n), movRm(9n, 0n, 0n), cmpRr(8n, 9n), jcc("ne", "rt_ret_nil"), addRi(7n, 8n), addRi(0n, 8n), subRi(6n, 8n), jmp("rt_mgsr_lq"), label("rt_mgsr_lb1"), movRi(10n, 0n), label("rt_mgsr_lbl"), cmpRr(10n, 6n), jcc("ae", "rt_mgsr_lhit"), movzxRx8(8n, 7n, 10n), movzxRx8(9n, 0n, 10n), cmpRr(8n, 9n), jcc("ne", "rt_ret_nil"), addRi(10n, 1n), jmp("rt_mgsr_lbl"), label("rt_mgsr_lhit"), movRm(0n, 2n, 15n), ret(), label("rt_mgsr_coll"), movRm(9n, 8n, -5n), shrRi(9n, 8n), subRi(9n, 16n), shrRi(9n, 3n), leaRm(8n, 8n, 11n), movRi(10n, 0n), label("rt_mgsr_cloop"), cmpRr(10n, 9n), jcc("ae", "rt_ret_nil"), movRx64(2n, 8n, 10n), movRm(0n, 2n, 7n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 5n), jcc("ne", "rt_mgsr_cnext"), movRm(1n, 0n, -5n), andRi(1n, 248n), cmpRi(1n, 200n), jcc("ne", "rt_mgsr_cnext"), movRm(1n, 0n, 19n), cmpRr(1n, 6n), jcc("ne", "rt_mgsr_cnext"), movRm(1n, 0n, 11n), movRm(0n, 0n, 3n), leaRm(0n, 0n, 14n), addRr(0n, 1n), label("rt_mgsr_ccmp"), cmpRr(7n, 0n), jcc("e", "rt_mgsr_chit_val"), push(8n), movRi(1n, 0n), label("rt_mgsr_cbloop"), cmpRr(1n, 6n), jcc("ae", "rt_mgsr_chit"), movzxRx8(8n, 7n, 1n), movzxRx8(11n, 0n, 1n), cmpRr(8n, 11n), jcc("ne", "rt_mgsr_cmiss"), addRi(1n, 1n), jmp("rt_mgsr_cbloop"), label("rt_mgsr_cmiss"), pop(8n), label("rt_mgsr_cnext"), addRi(10n, 1n), call("rt_sandbox_tick"), jmp("rt_mgsr_cloop"), label("rt_mgsr_chit"), pop(8n), label("rt_mgsr_chit_val"), movRm(0n, 2n, 15n), ret(), label("rt_str_range_eq"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), sarRi(2n, 3n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sreq_s5"), movRi(8n, 0n), movRm(9n, 7n, 6n), jmp("rt_sreq_schk"), label("rt_sreq_s5"), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(8n, 7n, 11n), movRm(9n, 7n, 19n), movRm(7n, 7n, 3n), label("rt_sreq_schk"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 2n), jcc("g", "rt_prim_oob"), cmpRr(2n, 9n), jcc("g", "rt_prim_oob"), leaRm(7n, 7n, 14n), addRr(7n, 8n), addRr(7n, 6n), subRr(2n, 6n), movRr(8n, 2n), movRr(0n, 1n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_sreq_b5"), movRm(9n, 1n, 6n), leaRm(6n, 1n, 14n), jmp("rt_sleq_cmp"), label("rt_sreq_b5"), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 1n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(9n, 1n, 19n), movRm(10n, 1n, 11n), movRm(6n, 1n, 3n), leaRm(6n, 6n, 14n), addRr(6n, 10n), jmp("rt_sleq_cmp"));
}

/** Emits the complete string slice and -O2 deforested range-primitive subsystem. */
function xaRtEmitSliceOpsOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitSliceCoreOnto(__th_1);
  const __th_3 = xaRtEmitSliceConvEqOnto(__th_2);
  const __th_4 = xaRtEmitO2RangePrimsOnto(__th_3);
  return xaRtEmitO2RangeStrictOnto(__th_4);
}

/**
 * D3: strict -O2 range primitives. Same index/type/bounds contract as rt_b_slice (0 <= i <= j <= len, fixnum
 * indices, string-or-slice source) so the -O2 slice-deforestation rewrites keep -O1 error behaviour.
 * rt_slice_chk(s i j) -> nil (check only); rt_str_range_to_str(s i j) -> fresh string (bounds-checked substring).
 */
function xaRtRangeStrictHdrOnto(lt5, lchk, buf) {
  return xaAsm(buf, testRi(6n, 7n), jcc("ne", "rt_prim_oob"), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), sarRi(2n, 3n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", lt5), movRi(8n, 0n), movRm(9n, 7n, 6n), jmp(lchk), label(lt5), cmpRi(0n, 5n), jcc("ne", "rt_bytes_notstr"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("ne", "rt_bytes_notstr"), movRm(8n, 7n, 11n), movRm(9n, 7n, 19n), movRm(7n, 7n, 3n), label(lchk), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 2n), jcc("g", "rt_prim_oob"), cmpRr(2n, 9n), jcc("g", "rt_prim_oob"));
}

/** Emits strict -O2 bounds-checking slice-deforestation helpers rt_slice_chk and rt_str_range_to_str. */
function xaRtEmitO2RangeStrictOnto(acc) {
  return xaAsm(acc, label("rt_slice_chk"), xaRtRangeStrictHdrOnto("rt_slchk_t5", "rt_slchk_c"), movRi(0n, 7n), ret(), label("rt_str_range_to_str"), xaRtRangeStrictHdrOnto("rt_sr2str_t5", "rt_sr2str_c"), addRr(6n, 8n), addRr(2n, 8n), shlRi(6n, 3n), shlRi(2n, 3n), jmp("rt_b_substring"));
}

/** Verifies the list traversed by rt_b_f64_vec_from_list is properly nil-terminated before allocating. */
function xaRtEmitFvflChkNilOnto(acc) {
  return xaAsm(acc, cmpRi(8n, 7n), jcc("ne", "rt_err_pair"), cmpRi(9n, 0n));
}

/**
 * Routes an i64/f64-vec-from-list count walk to its fuel-ticking copy only inside a Tier-1 sandbox (gs:[320] == 2), so
 * unsandboxed walks run the unmetered loop. Clobbers rax.
 */
function xaRtEmitFlSbRouteOnto(sblbl, acc) {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("e", sblbl));
}

/**
 * Emits one rt_b_f64_vec_from_list count walk (cells in r9) exiting to rt_fvfl_cnt_done; the sandboxed copy (tick 1)
 * calls rt_sandbox_tick once per visited cell (n+1 ticks, like the packed-vector from-list builtins).
 */
function xaRtEmitFvflCntOnto(cnt, tick, acc) {
  const buf = (al_equal(tick, 1n) ? xaAsm(acc, label(cnt), call("rt_sandbox_tick")) : xaAsm(acc, label(cnt)));
  return xaAsm(buf, movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_fvfl_cnt_done"), addRi(9n, 1n), movRm(8n, 8n, 15n), jmp(cnt));
}

/**
 * BigInt (tag 6) element in rcx for the rt_fvfl_fill loop: rt_f64_unbox's non-allocating round-to-nearest-even
 * conversion (the one f64-vec-set uses), saving the raw vector, cursor, dest and count registers around it.
 */
function xaRtEmitFvflBigOnto(acc) {
  return xaAsm(acc, label("rt_fvfl_big"), cmpRi(2n, 6n), jcc("ne", "rt_err_f64_r1"), push(0n), push(8n), push(9n), push(10n), movRr(7n, 1n), call("rt_f64_unbox"), pop(10n), pop(9n), pop(8n), pop(0n), movqRx(2n, 0n), jmp("rt_fvfl_store"));
}

/**
 * Emits f64-vec-from-list (one sandbox tick per counted cell; fixnum, f64 and BigInt elements), f64-vec-len, f64-vec-ref,
 * inline f64 boxing (rt_f64vec_box_r2), f64-vecp, and f64-vec-dot.
 */
function xaRtEmitF64vecOpsOnto(acc) {
  return xaAsm(acc, label("rt_b_f64_vec_from_list"), movRr(8n, 7n), movRi(9n, 0n), xaRtEmitFlSbRouteOnto("rt_fvfl_scnt"), xaRtEmitFvflCntOnto("rt_fvfl_cnt", 0n), xaRtEmitFvflCntOnto("rt_fvfl_scnt", 1n), label("rt_fvfl_cnt_done"), xaRtEmitFvflChkNilOnto, label("rt_fvfl_alloc"), xaRtProWith(4n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 9n), movRr(1n, 9n), shlRi(1n, 3n), movMr(5n, -56n, 1n), movRr(7n, 1n), addRi(7n, 16n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 56n), movMr(0n, 0n, 2n), movRm(1n, 5n, -48n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), leaRm(9n, 0n, 16n), movRm(10n, 5n, -48n), label("rt_fvfl_fill"), cmpRi(10n, 0n), jcc("le", "rt_fvfl_done"), movRm(1n, 8n, 7n), movRm(8n, 8n, 15n), testRi(1n, 7n), jcc("e", "rt_fvfl_fix"), movRr(2n, 1n), andRi(2n, 7n), cmpRi(2n, 5n), jcc("ne", "rt_fvfl_big"), movRm(2n, 1n, -5n), andRi(2n, 248n), cmpRi(2n, 216n), jcc("ne", "rt_err_f64_r1"), movRm(2n, 1n, 3n), jmp("rt_fvfl_store"), label("rt_fvfl_fix"), sarRi(1n, 3n), cvtsi2sdXr(0n, 1n), movqRx(2n, 0n), label("rt_fvfl_store"), movMr(9n, 0n, 2n), addRi(9n, 8n), subRi(10n, 1n), jmp("rt_fvfl_fill"), xaRtEmitFvflBigOnto, label("rt_fvfl_done"), addRi(0n, 5n), xaRtEpiOnto, label("rt_b_f64_vec_len"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), movRm(0n, 7n, 3n), shlRi(0n, 3n), ret(), label("rt_b_f64_vec_ref"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), movRm(1n, 7n, 3n), sarRi(6n, 3n), xaRtEmitIdxBoundsR6R1Onto("rt_fvref_pos"), leaRm(8n, 7n, 11n), movRx64(2n, 8n, 6n), label("rt_f64vec_box_r2"), movRr(0n, 12n), addRi(0n, 16n), cmpRr(0n, 13n), jcc("a", "rt_f64vec_box_slow"), movRi(1n, 4312n), movMr(12n, 0n, 1n), movMr(12n, 8n, 2n), leaRm(0n, 12n, 5n), addRi(12n, 16n), ret(), label("rt_f64vec_box_slow"), xaRtProWith(3n, 16n), movMr(5n, -40n, 2n), movRi(7n, 16n), call("rt_alloc"), movRi(1n, 4312n), movMr(0n, 0n, 1n), movRm(2n, 5n, -40n), movMr(0n, 8n, 2n), addRi(0n, 5n), xaRtEpiOnto, xaRtEmitF64vecpOnto, xaRtEmitF64vecDotOnto);
}

/** Emits the rt_b_f64_vecp predicate testing tag 5 with subtag 56. */
function xaRtEmitF64vecpOnto(acc) {
  return xaAsm(acc, label("rt_b_f64_vecp"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_ret_nil"), jmp("rt_ret_t"));
}

/** Emits element-wise IEEE-754 equality for packed f64-vec with sandbox fuel charging. */
function xaRtEmitEqbF64vOnto(acc) {
  return xaAsm(acc, label("rt_eqb_f64v"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_eqb_no"), movRr(10n, 8n), shlRi(10n, 3n), xaRtEmitSimdFuelOnto(10n, 1n, "rt_eqbf64_fok"), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), label("rt_eqb_f64v_loop"), cmpRi(8n, 0n), jcc("e", "rt_eqb_yes"), movsdXm(0n, 7n, 0n), movsdXm(1n, 6n, 0n), ucomisdXx(0n, 1n), jcc("ne", "rt_eqb_no"), jcc("b", "rt_eqb_no"), addRi(7n, 8n), addRi(6n, 8n), subRi(8n, 1n), jmp("rt_eqb_f64v_loop"));
}

/** Emits salted FNV-1a structural hashing for f64-vec (capped at 32 elements, normalizing -0.0 to +0.0). */
function xaRtEmitVhF64vOnto(acc) {
  return xaAsm(acc, label("rt_vh_f64v"), movRm(9n, 7n, 3n), xaRtEmitFnvInitOnto, movRi(8n, 1099511628211n), xorRi(0n, 56n), imulRr(0n, 8n), xorRr(0n, 9n), imulRr(0n, 8n), leaRm(10n, 7n, 11n), movRi(1n, 0n), label("rt_vh_f64v_loop"), cmpRr(1n, 9n), jcc("ae", "rt_vh_ret"), cmpRi(1n, 32n), jcc("ae", "rt_vh_ret"), movRx64(2n, 10n, 1n), movRr(11n, 2n), shlRi(11n, 1n), cmpRi(11n, 0n), jcc("ne", "rt_vh_f64v_nz"), movRi(2n, 0n), label("rt_vh_f64v_nz"), xorRr(0n, 2n), imulRr(0n, 8n), addRi(1n, 1n), jmp("rt_vh_f64v_loop"));
}

/** Restores callee-saved registers (r15, r14, rbx) and tears down a standard runtime stack frame before a tail jump. */
function xaRtEmitFrameTeardownOnto(acc) {
  return xaAsm(acc, movRm(15n, 5n, -32n), movRm(14n, 5n, -24n), movRm(3n, 5n, -16n), movRr(4n, 5n), pop(5n));
}

/** Computes 64-byte-aligned quarter-chunk [start, end) byte bounds for one of 4 parallel SIMD worker slices. */
function xaRtEmitParChunkBoundsOnto(lbl_last, lbl_go, total_off, acc) {
  return xaAsm(acc, movRm(10n, 7n, total_off), movRr(0n, 10n), shrRi(0n, 2n), andRi(0n, -64n), movRr(8n, 6n), imulRr(8n, 0n), cmpRi(6n, 3n), jcc("e", lbl_last), movRr(9n, 8n), addRr(9n, 0n), jmp(lbl_go), label(lbl_last), movRr(9n, 10n), label(lbl_go), movRr(10n, 9n), subRr(10n, 8n));
}

/** Dispatches a 4-way parallel AVX2/SIMD worker kernel via rt_pool_run_avx2, branching to done on pool execution. */
function xaRtEmitParCall4Onto(kern_lbl, done_lbl, off, acc) {
  return xaAsm(acc, leaRip(7n, kern_lbl), movRi(6n, 4n), leaRm(2n, 5n, off), call("rt_pool_run_avx2"), cmpRi(0n, 0n), jcc("ne", done_lbl));
}

/** Runs a 4-chunk reduction kernel in parallel via the pool or deterministically inline on 4 chunks to preserve FP associativity. */
function xaRtEmitParRun4DetOnto(kern_lbl, loop_lbl, done_lbl, acc) {
  return xaAsm(acc, xaRtProWith(3n, 64n), movMr(5n, -96n, 7n), movMr(5n, -88n, 6n), movMr(5n, -80n, 8n), xaRtEmitParCall4Onto(kern_lbl, done_lbl, -96n), xorRr(14n, 14n), leaRm(15n, 5n, -96n), label(loop_lbl), movRr(7n, 15n), movRr(6n, 14n), movRi(2n, 4n), call(kern_lbl), addRi(14n, 1n), cmpRi(14n, 4n), jcc("b", loop_lbl), label(done_lbl));
}

/** Deterministically combines 4 partial f64 sums as (s0+s1)+(s2+s3) and tail-jumps to the f64 boxer. */
function xaRtEmitParFpCombine4Onto(is_f64_box, acc) {
  const buf = xaAsm(acc, movsdXm(0n, 5n, -64n));
  const buf_2 = xaAsm(buf, movsdXm(1n, 5n, -56n));
  const buf_3 = xaAsm(buf_2, addsdXx(0n, 1n));
  const buf_4 = xaAsm(buf_3, movsdXm(2n, 5n, -48n));
  const buf_5 = xaAsm(buf_4, movsdXm(3n, 5n, -40n));
  const buf_6 = xaAsm(buf_5, addsdXx(2n, 3n));
  const buf_7 = xaAsm(buf_6, addsdXx(0n, 2n));
  if (al_truthy(is_f64_box)) {
    const buf2 = xaRtEmitFrameTeardownOnto(buf_7);
    return xaAsm(buf2, jmp("rt_f64_box"));
  } else {
    return xaAsm(buf_7, movqRx(2n, 0n), xaRtEmitFrameTeardownOnto, jmp("rt_f64vec_box_r2"));
  }
}

/** Sums 4 partial i64 chunk results and returns either a boxed i64 value or tagged fixnum. */
function xaRtEmitParIntCombine4Onto(is_i64_to_val, acc) {
  const buf = xaAsm(acc, movRm(0n, 5n, -64n));
  const buf_2 = xaAsm(buf, movRm(1n, 5n, -56n));
  const buf_3 = xaAsm(buf_2, addRr(0n, 1n));
  const buf_4 = xaAsm(buf_3, movRm(2n, 5n, -48n));
  const buf_5 = xaAsm(buf_4, addRr(0n, 2n));
  const buf_6 = xaAsm(buf_5, movRm(8n, 5n, -40n));
  const buf_7 = xaAsm(buf_6, addRr(0n, 8n));
  if (al_truthy(is_i64_to_val)) {
    return xaAsm(buf_7, movRr(7n, 0n), xaRtEmitFrameTeardownOnto, jmp("rt_i64_to_val"));
  } else {
    return xaAsm(buf_7, shlRi(0n, 3n), xaRtEmitFrameTeardownOnto, ret());
  }
}

/** Sets up input slice pointers, end pointer, and per-worker partial-result slot pointer for a 4-way parallel reduction kernel. */
function xaRtEmitParRedSetupOnto(is_bin, push_rcx, lbl_last, lbl_go, acc) {
  const buf = xaRtEmitParChunkBoundsOnto(lbl_last, lbl_go, 16n, acc);
  const buf_2 = xaAsm(buf, leaRm(1n, 7n, 32n));
  const buf_3 = xaAsm(buf_2, shlRi(6n, 3n));
  const buf_4 = xaAsm(buf_3, addRr(1n, 6n));
  const buf_5 = (al_truthy(push_rcx) ? xaAsm(buf_4, push(1n)) : buf_4);
  return xaAsm((al_truthy(is_bin) ? xaAsm(buf_5, movRm(6n, 7n, 8n), addRr(6n, 8n)) : buf_5), movRm(7n, 7n, 0n), addRr(9n, 7n), addRr(7n, 8n), movRr(8n, 10n));
}

/** Zeroes four YMM accumulators (ymm0..ymm3) for 4x-unrolled AVX2 reductions. */
function xaRtEmitYmmZero4Onto(acc) {
  return xaAsm(acc, vpxorYyy(0n, 0n, 0n), vpxorYyy(1n, 1n, 1n), vpxorYyy(2n, 2n, 2n), vpxorYyy(3n, 3n, 3n));
}

/** Pairwise reduces four YMM f64 accumulators into ymm0 as (ymm0+ymm1)+(ymm2+ymm3). */
function xaRtEmitYmmRed4Onto(red_lbl, acc) {
  return xaAsm(acc, label(red_lbl), vaddpdYyy(0n, 0n, 1n), vaddpdYyy(2n, 2n, 3n), vaddpdYyy(0n, 0n, 2n));
}

/** Folds ymm0's upper/lower 128-bit lanes into xmm0, executes vzeroupper, and jumps to the SSE2 16-byte tail. */
function xaRtEmitYmmFold16Onto(done_lbl, tail16_lbl, acc) {
  return xaAsm(acc, label(done_lbl), vextractf128Xyi(1n, 0n, 1n), vzeroupper(), addpdXx(0n, 1n), jmp(tail16_lbl));
}

/** Emits one 4-wide f64 AVX2/FMA multiply-accumulate step (vfmadd231pd) at byte offset off. */
function xaRtEmitFvdotAvxStep(accreg, off, acc) {
  return xaAsm(acc, vmovupdYm(4n, 7n, off), vmovupdYm(5n, 6n, off), vfmadd231pdYyy(accreg, 4n, 5n));
}

/** Emits the 128-byte-unrolled AVX2+FMA f64 dot-product loop plus 32-byte cleanup and fold to SSE2. */
function xaRtEmitF64vecDotAvxOnto(pfx, acc) {
  return xaAsm(acc, xaRtEmitYmmZero4Onto, movRr(10n, 8n), andRi(10n, -128n), movRr(11n, 7n), addRr(11n, 10n), label((pfx + "_avx_loop128")), cmpRr(7n, 11n), jcc("ae", (pfx + "_avx_red4")), xaRtEmitFvdotAvxStep(0n, 0n), xaRtEmitFvdotAvxStep(1n, 32n), xaRtEmitFvdotAvxStep(2n, 64n), xaRtEmitFvdotAvxStep(3n, 96n), addRi(7n, 128n), addRi(6n, 128n), jmp((pfx + "_avx_loop128")), xaRtEmitYmmRed4Onto((pfx + "_avx_red4")), label((pfx + "_avx_loop32")), leaRm(10n, 7n, 32n), cmpRr(10n, 9n), jcc("a", (pfx + "_avx_done")), xaRtEmitFvdotAvxStep(0n, 0n), addRi(7n, 32n), addRi(6n, 32n), jmp((pfx + "_avx_loop32")), xaRtEmitYmmFold16Onto((pfx + "_avx_done"), (pfx + "_loop16")));
}

/** Dispatches f64 dot-product chunks to AVX2+FMA (when rt_has_avx2_fma and >=32B) or SSE2. */
function xaRtEmitF64vecDotCoreOnto(pfx, is_kern, acc) {
  return xaAsm(acc, cmpRi(8n, 32n), jcc("b", (pfx + "_sse2")), movRrip(0n, "rt_has_avx2_fma"), cmpRi(0n, 0n), jcc("e", (pfx + "_sse2")), xaRtEmitF64vecDotAvxOnto(pfx), xaRtEmitF64vecDotSseOnto(pfx, is_kern));
}

/**
 * Charges sandbox fuel proportional to SIMD vector size (n/64 + 1) when executing inside a sandbox. Traps only when
 * the charge exceeds the remaining fuel (result < 0), like rt_sandbox_tick and the portable rt_w1d_sb_charge.
 */
function xaRtEmitSimdFuelOnto(lreg, sreg, oklbl, acc) {
  return xaAsm(acc, movRgs(0n, 320n), cmpRi(0n, 2n), jcc("ne", oklbl), movRr(sreg, lreg), shrRi(sreg, 6n), addRi(sreg, 1n), movRgs(0n, 328n), subRr(0n, sreg), movGsr(328n, 0n), jcc("l", "rt_sandbox_fuel_err"), label(oklbl));
}

/** Emits rt_b_f64_vec_dot with length/type validation, sandbox fuel, 128 KiB 4-way parallel threshold, and worker kernel. */
function xaRtEmitF64vecDotOnto(acc) {
  return xaAsm(acc, label("rt_b_f64_vec_dot"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), xaRtEmitPvecChk5Onto(6n, 56n, "rt_err_f64v_r6"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_prim_oob"), shlRi(8n, 3n), xaRtEmitSimdFuelOnto(8n, 10n, "rt_fvdot_sbok"), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), cmpRi(8n, 131072n), jcc("ae", "rt_fvdot_par"), movRr(9n, 7n), addRr(9n, 8n), xaRtEmitF64vecDotCoreOnto("rt_fvdot", null), label("rt_fvdot_par"), xaRtEmitParRun4DetOnto("rt_fvdot_parkern", "rt_fvdot_pfb", "rt_fvdot_pdone"), xaRtEmitParFpCombine4Onto(null), label("rt_fvdot_parkern"), xaRtEmitParRedSetupOnto(true, null, "rt_fvdotk_last", "rt_fvdotk_go"), xaRtEmitF64vecDotCoreOnto("rt_fvdotk", true));
}

/** Emits the 64-byte-unrolled 4-accumulator SSE2 f64 dot-product loop. */
function xaRtEmitF64vecDotSseOnto(pfx, is_kern, acc) {
  return xaAsm(acc, label((pfx + "_sse2")), movRi(0n, 0n), movqXr(0n, 0n), movqXr(1n, 0n), movqXr(2n, 0n), movqXr(3n, 0n), movRr(10n, 8n), andRi(10n, -64n), movRr(11n, 7n), addRr(11n, 10n), label((pfx + "_loop64")), cmpRr(7n, 11n), jcc("ae", (pfx + "_red4")), movupdXm(4n, 7n, 0n), movupdXm(5n, 6n, 0n), mulpdXx(4n, 5n), addpdXx(0n, 4n), movupdXm(4n, 7n, 16n), movupdXm(5n, 6n, 16n), mulpdXx(4n, 5n), addpdXx(1n, 4n), movupdXm(4n, 7n, 32n), movupdXm(5n, 6n, 32n), mulpdXx(4n, 5n), addpdXx(2n, 4n), movupdXm(4n, 7n, 48n), movupdXm(5n, 6n, 48n), mulpdXx(4n, 5n), addpdXx(3n, 4n), addRi(7n, 64n), addRi(6n, 64n), jmp((pfx + "_loop64")), xaRtEmitF64vecDotTailOnto(pfx, is_kern));
}

/** Reduces the 4 SSE2 dot accumulators, processes remaining 16B/8B elements, and stores or boxes the f64 result. */
function xaRtEmitF64vecDotTailOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, label((pfx + "_red4")));
  const buf_2 = xaAsm(buf, addpdXx(0n, 1n));
  const buf_3 = xaAsm(buf_2, addpdXx(2n, 3n));
  const buf_4 = xaAsm(buf_3, addpdXx(0n, 2n));
  const buf_5 = xaAsm(buf_4, label((pfx + "_loop16")));
  const buf_6 = xaAsm(buf_5, leaRm(10n, 7n, 16n));
  const buf_7 = xaAsm(buf_6, cmpRr(10n, 9n));
  const buf_8 = xaAsm(buf_7, jcc("a", (pfx + "_hsum")));
  const buf_9 = xaAsm(buf_8, movupdXm(4n, 7n, 0n));
  const buf_10 = xaAsm(buf_9, movupdXm(5n, 6n, 0n));
  const buf_11 = xaAsm(buf_10, mulpdXx(4n, 5n));
  const buf_12 = xaAsm(buf_11, addpdXx(0n, 4n));
  const buf_13 = xaAsm(buf_12, addRi(7n, 16n));
  const buf_14 = xaAsm(buf_13, addRi(6n, 16n));
  const buf_15 = xaAsm(buf_14, jmp((pfx + "_loop16")));
  const buf_16 = xaAsm(buf_15, label((pfx + "_hsum")));
  const buf_17 = xaAsm(buf_16, unpckhpdXx(1n, 0n));
  const buf_18 = xaAsm(buf_17, unpckhpdXx(1n, 1n));
  const buf_19 = xaAsm(buf_18, addsdXx(0n, 1n));
  const buf_20 = xaAsm(buf_19, cmpRr(7n, 9n));
  const buf_21 = xaAsm(buf_20, jcc("ae", (pfx + "_box")));
  const buf_22 = xaAsm(buf_21, movsdXm(4n, 7n, 0n));
  const buf_23 = xaAsm(buf_22, movsdXm(5n, 6n, 0n));
  const buf_24 = xaAsm(buf_23, mulsdXx(4n, 5n));
  const buf_25 = xaAsm(buf_24, addsdXx(0n, 4n));
  const buf_26 = xaAsm(buf_25, label((pfx + "_box")));
  if (al_truthy(is_kern)) {
    const buf2 = xaAsm(buf_26, movsdMx(1n, 0n, 0n));
    return xaAsm(buf2, ret());
  } else {
    const buf2 = xaAsm(buf_26, movqRx(2n, 0n));
    return xaAsm(buf2, jmp("rt_f64vec_box_r2"));
  }
}

/**
 * Emits i64-vecp, i64-vec-len, and i64-vec-make (subtag 136, capped at 33,554,432 elements, SIMD-proportional sandbox fuel)
 * and chains ops2.
 */
function xaRtEmitI64vecOpsOnto(acc) {
  return xaAsm(acc, label("rt_b_i64_vecp"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_ret_nil"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("e", "rt_ret_t"), jmp("rt_ret_nil"), label("rt_b_i64_vec_len"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_i64v_r7"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("ne", "rt_err_i64v_r7"), movRm(0n, 7n, 3n), shlRi(0n, 3n), ret(), label("rt_b_i64_vec_make"), testRi(7n, 7n), jcc("ne", "rt_prim_oob"), sarRi(7n, 3n), cmpRi(7n, 0n), xaRtEmitI64vmCapOnto, xaRtEmitSimdFuelOnto(7n, 9n, "rt_i64vm_fok"), testRi(6n, 7n), jcc("ne", "rt_i64vm_slow"), movRr(8n, 7n), shlRi(8n, 3n), addRi(8n, 16n), movRr(0n, 12n), addRr(0n, 8n), cmpRr(0n, 13n), jcc("a", "rt_i64vm_slow"), sarRi(6n, 3n), movRr(10n, 12n), movRr(12n, 0n), movRr(2n, 8n), shlRi(2n, 8n), orRi(2n, 136n), movMr(10n, 0n, 2n), movMr(10n, 8n, 7n), movRr(0n, 10n), movRr(1n, 7n), movRr(2n, 6n), leaRm(8n, 0n, 16n), label("rt_i64vm_ff32"), cmpRi(1n, 4n), jcc("b", "rt_i64vm_ff1"), movMr(8n, 0n, 2n), movMr(8n, 8n, 2n), movMr(8n, 16n, 2n), movMr(8n, 24n, 2n), addRi(8n, 32n), subRi(1n, 4n), jmp("rt_i64vm_ff32"), label("rt_i64vm_ff1"), cmpRi(1n, 0n), jcc("e", "rt_i64vm_fret"), movMr(8n, 0n, 2n), addRi(8n, 8n), subRi(1n, 1n), jmp("rt_i64vm_ff1"), label("rt_i64vm_fret"), addRi(0n, 5n), ret(), label("rt_i64vm_slow"), xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movRr(7n, 6n), call("rt_i64vec_to_raw"), movMr(5n, -48n, 0n), movRm(7n, 5n, -40n), shlRi(7n, 3n), addRi(7n, 16n), movMr(5n, -56n, 7n), call("rt_alloc"), movRm(2n, 5n, -56n), shlRi(2n, 8n), orRi(2n, 136n), movMr(0n, 0n, 2n), movRm(1n, 5n, -40n), movMr(0n, 8n, 1n), movRm(2n, 5n, -48n), leaRm(8n, 0n, 16n), label("rt_i64vm_s32"), cmpRi(1n, 4n), jcc("b", "rt_i64vm_s1"), movMr(8n, 0n, 2n), movMr(8n, 8n, 2n), movMr(8n, 16n, 2n), movMr(8n, 24n, 2n), addRi(8n, 32n), subRi(1n, 4n), jmp("rt_i64vm_s32"), label("rt_i64vm_s1"), cmpRi(1n, 0n), jcc("e", "rt_i64vm_done"), movMr(8n, 0n, 2n), addRi(8n, 8n), subRi(1n, 1n), jmp("rt_i64vm_s1"), label("rt_i64vm_done"), addRi(0n, 5n), xaRtEpiOnto, xaRtEmitI64vecOps2Onto);
}

/**
 * Emits one rt_b_i64_vec_from_list count walk (cells in r9, range-checking BigInt elements before allocating) exiting to
 * rt_i64fl_cdone; the sandboxed copy (tick 1) calls rt_sandbox_tick once per visited cell (n+1 ticks).
 */
function xaRtEmitI64flCntOnto(cnt, next, tick, acc) {
  const buf = (al_equal(tick, 1n) ? xaAsm(acc, label(cnt), call("rt_sandbox_tick")) : xaAsm(acc, label(cnt)));
  return xaAsm(buf, movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_i64fl_cdone"), movRm(2n, 8n, 7n), testRi(2n, 7n), jcc("e", next), push(7n), push(8n), push(9n), movRr(7n, 2n), call("rt_i64vec_to_raw"), pop(9n), pop(8n), pop(7n), movRi(10n, 1n), label(next), addRi(9n, 1n), movRm(8n, 8n, 15n), jmp(cnt));
}

/**
 * Emits rt_b_i64_vec_from_list, validating proper lists of signed 64-bit integers before allocation (one sandbox tick per
 * counted cell, like the packed-vector from-list builtins), with a frameless nursery fast path for all-fixnum lists.
 */
function xaRtEmitI64vecOps2Onto(acc) {
  return xaAsm(acc, label("rt_b_i64_vec_from_list"), movRr(8n, 7n), movRi(9n, 0n), movRi(10n, 0n), xaRtEmitFlSbRouteOnto("rt_i64fl_scnt"), xaRtEmitI64flCntOnto("rt_i64fl_cnt", "rt_i64fl_cnext", 0n), xaRtEmitI64flCntOnto("rt_i64fl_scnt", "rt_i64fl_scnext", 1n), label("rt_i64fl_cdone"), cmpRi(8n, 7n), jcc("ne", "rt_err_pair"), cmpRi(10n, 0n), jcc("ne", "rt_i64fl_slow"), cmpRi(9n, 33554432n), jcc("a", "rt_i64fl_slow"), movRr(1n, 9n), shlRi(1n, 3n), addRi(1n, 16n), movRr(11n, 12n), addRr(11n, 1n), cmpRr(11n, 13n), jcc("a", "rt_i64fl_slow"), movRr(0n, 12n), movRr(12n, 11n), shlRi(1n, 8n), orRi(1n, 136n), movMr(0n, 0n, 1n), movMr(0n, 8n, 9n), leaRm(11n, 0n, 16n), movRr(8n, 7n), cmpRi(9n, 0n), jcc("e", "rt_i64fl_fdone"), label("rt_i64fl_ffill"), movRm(2n, 8n, 7n), sarRi(2n, 3n), movMr(11n, 0n, 2n), addRi(11n, 8n), movRm(8n, 8n, 15n), subRi(9n, 1n), jcc("ne", "rt_i64fl_ffill"), label("rt_i64fl_fdone"), addRi(0n, 5n), ret(), label("rt_i64fl_slow"), xaRtProWith(5n, 16n), movMr(5n, -40n, 7n), movMr(5n, -56n, 9n), movRr(7n, 9n), shlRi(7n, 3n), addRi(7n, 16n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 136n), movMr(0n, 0n, 2n), movRm(1n, 5n, -56n), movMr(0n, 8n, 1n), movRm(8n, 5n, -40n), leaRm(9n, 0n, 16n), label("rt_i64fl_fill"), movRr(1n, 8n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_i64fl_done"), movRm(2n, 8n, 7n), testRi(2n, 7n), jcc("ne", "rt_i64fl_big"), sarRi(2n, 3n), label("rt_i64fl_store"), movMr(9n, 0n, 2n), addRi(9n, 8n), movRm(8n, 8n, 15n), jmp("rt_i64fl_fill"), label("rt_i64fl_big"), subRi(4n, 8n), push(0n), push(8n), push(9n), movRr(7n, 2n), call("rt_i64vec_to_raw"), movRr(2n, 0n), pop(9n), pop(8n), pop(0n), addRi(4n, 8n), jmp("rt_i64fl_store"), label("rt_i64fl_done"), addRi(0n, 5n), xaRtEpiOnto, xaRtEmitI64vecOps3Onto);
}

/**
 * Emits i64-vec-ref, fuel-charged copy-on-write i64-vec-set, and overflow-checked/parallel i64-vec-sum (promoting to BigInt
 * on overflow).
 */
function xaRtEmitI64vecOps3Onto(acc) {
  return xaAsm(acc, label("rt_b_i64_vec_ref"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_i64v_r7"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("ne", "rt_err_i64v_r7"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_i64ref_pos"), addRr(6n, 1n), label("rt_i64ref_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), leaRm(8n, 7n, 11n), movRx64(7n, 8n, 6n), jmp("rt_i64_to_val"), label("rt_b_i64_vec_set"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_i64v_r7"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("ne", "rt_err_i64v_r7"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, 3n), cmpRi(6n, 0n), jcc("ge", "rt_i64set_pos"), addRr(6n, 1n), label("rt_i64set_pos"), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"), xaRtProWith(4n, 24n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -64n, 1n), movRr(7n, 2n), call("rt_i64vec_to_raw"), movMr(5n, -56n, 0n), movRm(7n, 5n, -64n), xaRtEmitSimdFuelOnto(7n, 9n, "rt_i64set_fok"), shlRi(7n, 3n), addRi(7n, 16n), call("rt_alloc"), movRm(6n, 5n, -40n), subRi(6n, 5n), movRr(7n, 0n), movRm(1n, 5n, -64n), addRi(1n, 2n), repMovsq(), movRm(6n, 5n, -48n), movRm(2n, 5n, -56n), leaRm(8n, 0n, 16n), movXr64(8n, 6n, 2n), addRi(0n, 5n), xaRtEpiOnto, label("rt_b_i64_vec_sum"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_i64v_r7"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("ne", "rt_err_i64v_r7"), movRm(1n, 7n, 3n), xaRtEmitSimdFuelOnto(1n, 8n, "rt_i64sum_sbok"), cmpRi(1n, 16384n), jcc("ae", "rt_i64sum_par"), leaRm(8n, 7n, 11n), xorRr(0n, 0n), xorRr(9n, 9n), label("rt_i64sum_loop"), cmpRr(9n, 1n), jcc("ae", "rt_i64sum_done"), movRx64(2n, 8n, 9n), addRr(0n, 2n), jcc("o", "rt_i64sum_big"), addRi(9n, 1n), jmp("rt_i64sum_loop"), label("rt_i64sum_done"), movRr(7n, 0n), jmp("rt_i64_to_val"), xaRtEmitI64sumBigOnto);
}

/** Emits the BigInt overflow fallback loop for rt_b_i64_vec_sum and chains its 4-way parallel path. */
function xaRtEmitI64sumBigOnto(acc) {
  return xaAsm(acc, label("rt_i64sum_big"), subRr(0n, 2n), label("rt_i64sum_big_go"), xaRtProWith(5n, 32n), movMr(5n, -40n, 7n), movMr(5n, -56n, 9n), movMr(5n, -64n, 1n), movRr(7n, 0n), call("rt_i64_to_val"), movMr(5n, -48n, 0n), label("rt_i64sum_bloop"), call("rt_sandbox_tick"), movRm(9n, 5n, -56n), movRm(1n, 5n, -64n), cmpRr(9n, 1n), jcc("ae", "rt_i64sum_bdone"), movRm(8n, 5n, -40n), leaRm(8n, 8n, 11n), movRx64(7n, 8n, 9n), call("rt_i64_to_val"), movRm(7n, 5n, -48n), movRr(6n, 0n), call("rt_add2"), movMr(5n, -48n, 0n), movRm(9n, 5n, -56n), addRi(9n, 1n), movMr(5n, -56n, 9n), jmp("rt_i64sum_bloop"), label("rt_i64sum_bdone"), movRm(0n, 5n, -48n), xaRtEpiOnto, xaRtEmitI64sumParOnto);
}

/** Loads and adds one i64 element inside the parallel i64-vec-sum worker, flagging overflow to the parent. */
function xaRtEmitI64sumParStepOnto(off, acc) {
  return xaAsm(acc, movRm(2n, 7n, off), addRr(0n, 2n), jcc("o", "rt_i64sk_ovf"));
}

/** Adds one parallel chunk's i64 partial sum into rax, falling back to BigInt summation on signed overflow. */
function xaRtEmitI64sumParAddOnto(off, acc) {
  return xaAsm(acc, movRm(2n, 5n, off), addRr(0n, 2n), jcc("o", "rt_i64sum_pbig"));
}

/** Emits the 4-way parallel dispatcher and overflow-checked reduction combiner for rt_b_i64_vec_sum. */
function xaRtEmitI64sumParOnto(acc) {
  return xaAsm(acc, label("rt_i64sum_par"), xaRtProWith(4n, 88n), movMr(5n, -40n, 7n), movMr(5n, -48n, 1n), leaRm(8n, 7n, 11n), movMr(5n, -128n, 8n), movRr(2n, 1n), shlRi(2n, 3n), movMr(5n, -120n, 2n), xorRr(0n, 0n), movMr(5n, -80n, 0n), movMr(5n, -72n, 0n), movMr(5n, -64n, 0n), movMr(5n, -56n, 0n), xaRtEmitParCall4Onto("rt_i64sum_parkern", "rt_i64sum_pdone", -128n), movRm(7n, 5n, -40n), movRm(1n, 5n, -48n), leaRm(8n, 7n, 11n), xaRtEmitFrameTeardownOnto, xorRr(0n, 0n), xorRr(9n, 9n), jmp("rt_i64sum_loop"), label("rt_i64sum_pdone"), movRm(2n, 5n, -80n), movRm(10n, 5n, -72n), orRr(2n, 10n), movRm(10n, 5n, -64n), orRr(2n, 10n), movRm(10n, 5n, -56n), orRr(2n, 10n), cmpRi(2n, 0n), jcc("ne", "rt_i64sum_pbig"), movRm(0n, 5n, -112n), xaRtEmitI64sumParAddOnto(-104n), xaRtEmitI64sumParAddOnto(-96n), xaRtEmitI64sumParAddOnto(-88n), movRr(7n, 0n), xaRtEmitFrameTeardownOnto, jmp("rt_i64_to_val"), label("rt_i64sum_pbig"), movRm(7n, 5n, -40n), movRm(1n, 5n, -48n), xaRtEmitFrameTeardownOnto, xorRr(0n, 0n), xorRr(9n, 9n), jmp("rt_i64sum_big_go"), xaRtEmitI64sumParkernOnto);
}

/** Emits the 4x-unrolled parallel worker kernel for i64-vec-sum with per-chunk signed overflow flags. */
function xaRtEmitI64sumParkernOnto(acc) {
  return xaAsm(acc, label("rt_i64sum_parkern"), xaRtEmitParChunkBoundsOnto("rt_i64sk_last", "rt_i64sk_go", 8n), movRr(1n, 6n), shlRi(1n, 3n), addRr(1n, 7n), addRi(1n, 16n), movRm(7n, 7n, 0n), addRr(9n, 7n), addRr(7n, 8n), xorRr(0n, 0n), label("rt_i64sk_loop32"), leaRm(10n, 7n, 32n), cmpRr(10n, 9n), jcc("a", "rt_i64sk_tail"), xaRtEmitI64sumParStepOnto(0n), xaRtEmitI64sumParStepOnto(8n), xaRtEmitI64sumParStepOnto(16n), xaRtEmitI64sumParStepOnto(24n), addRi(7n, 32n), jmp("rt_i64sk_loop32"), label("rt_i64sk_tail"), cmpRr(7n, 9n), jcc("ae", "rt_i64sk_done"), xaRtEmitI64sumParStepOnto(0n), addRi(7n, 8n), jmp("rt_i64sk_tail"), label("rt_i64sk_done"), movMr(1n, 0n, 0n), ret(), label("rt_i64sk_ovf"), movRi(2n, 1n), movMr(1n, 32n, 2n), ret());
}

/** Emits element-wise f64-vec-add/mul, scale, sum, axpy, set, and FBIP in-place vector mutators. */
function xaRtEmitF64vecExtraOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitF64vecBinopOnto("rt_b_f64_vec_add", "rt_fvadd", "vaddpd-yyy", "addpd-xx", "addsd-xx", __th_1);
  const __th_3 = xaRtEmitF64vecBinopOnto("rt_b_f64_vec_mul", "rt_fvmul", "vmulpd-yyy", "mulpd-xx", "mulsd-xx", __th_2);
  const __th_4 = xaRtEmitF64vecScaleOnto(__th_3);
  const __th_5 = xaRtEmitF64vecSumOnto(__th_4);
  const __th_6 = xaRtEmitF64vecAxpyOnto(__th_5);
  const __th_7 = xaRtEmitF64vecSetOnto(__th_6);
  return xaRtEmitFbipVecsOnto(__th_7);
}

/** Emits a validated element-wise f64-vec binary op (add or mul) with equal-length checks and sandbox fuel. */
function xaRtEmitF64vecBinopOnto(flbl, pfx, ypdop, pdop, sdop, acc) {
  return xaAsm(acc, label(flbl), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), xaRtEmitPvecChk5Onto(6n, 56n, "rt_err_f64v_r6"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_prim_oob"), shlRi(8n, 3n), xaRtEmitSimdFuelOnto(8n, 10n, (pfx + "_sbok")), xaRtEmitF64vecBinopBodyOnto(pfx, ypdop, pdop, sdop));
}

/** Emits one 4-wide f64 AVX2 load-op-store step at byte offset off. */
function xaRtEmitFvbinAvxStep(y0, y1, off, ypdop, acc) {
  return xaAsm(acc, vmovupdYm(y0, 7n, off), vmovupdYm(y1, 6n, off), xaOp3(ypdop, y0, y0, y1), vmovupdMy(9n, off, y0));
}

/** Emits the 64B/32B AVX2 loop for element-wise f64-vec binary ops followed by vzeroupper. */
function xaRtEmitF64vecBinopAvxOnto(pfx, ypdop, acc) {
  return xaAsm(acc, movRr(11n, 10n), andRi(11n, -64n), addRr(11n, 9n), label((pfx + "_avx_loop64")), cmpRr(9n, 11n), jcc("ae", (pfx + "_avx_loop32")), xaRtEmitFvbinAvxStep(0n, 1n, 0n, ypdop), xaRtEmitFvbinAvxStep(2n, 3n, 32n, ypdop), addRi(7n, 64n), addRi(6n, 64n), addRi(9n, 64n), jmp((pfx + "_avx_loop64")), label((pfx + "_avx_loop32")), leaRm(10n, 9n, 32n), cmpRr(10n, 8n), jcc("a", (pfx + "_avx_done")), xaRtEmitFvbinAvxStep(0n, 1n, 0n, ypdop), addRi(7n, 32n), addRi(6n, 32n), addRi(9n, 32n), label((pfx + "_avx_done")), vzeroupper(), jmp((pfx + "_loop16")));
}

/** Dispatches element-wise f64-vec binary chunks to AVX2 or SSE2 based on size and rt_has_avx2_fma. */
function xaRtEmitF64vecBinopCoreOnto(pfx, ypdop, pdop, sdop, is_kern, acc) {
  return xaAsm(acc, cmpRi(10n, 32n), jcc("b", (pfx + "_sse2")), movRrip(2n, "rt_has_avx2_fma"), cmpRi(2n, 0n), jcc("e", (pfx + "_sse2")), xaRtEmitF64vecBinopAvxOnto(pfx, ypdop), label((pfx + "_sse2")), andRi(10n, -32n), movRr(11n, 9n), addRr(11n, 10n), xaRtEmitF64vecBinopLoopOnto(pfx, pdop, sdop, is_kern));
}

/** Allocates the output f64-vec and runs element-wise add/mul either via 4-way parallel dispatch (>=128 KiB) or sequentially. */
function xaRtEmitF64vecBinopBodyOnto(pfx, ypdop, pdop, sdop, acc) {
  return xaAsm(acc, label((pfx + "_go")), xaRtProWith(5n, 64n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 8n), movRr(7n, 8n), addRi(7n, 16n), movMr(5n, -64n, 7n), call("rt_alloc"), movRr(14n, 0n), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 56n), movMr(14n, 0n, 2n), movRm(8n, 5n, -56n), movRr(1n, 8n), shrRi(1n, 3n), movMr(14n, 8n, 1n), leaRm(9n, 14n, 16n), movRm(7n, 5n, -40n), leaRm(7n, 7n, 11n), movRm(6n, 5n, -48n), leaRm(6n, 6n, 11n), movRr(10n, 8n), cmpRi(10n, 131072n), jcc("b", (pfx + "_seq")), movMr(5n, -112n, 7n), movMr(5n, -104n, 6n), movMr(5n, -96n, 9n), movMr(5n, -88n, 10n), xaRtEmitParCall4Onto((pfx + "_parkern"), (pfx + "_done"), -112n), movRm(7n, 5n, -112n), movRm(6n, 5n, -104n), movRm(9n, 5n, -96n), movRm(10n, 5n, -88n), label((pfx + "_seq")), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF64vecBinopCoreOnto(pfx, ypdop, pdop, sdop, null), xaRtEmitF64vecBinopParkernOnto(pfx, ypdop, pdop, sdop));
}

/** Emits the 4-way parallel chunk worker kernel for element-wise f64-vec binary ops. */
function xaRtEmitF64vecBinopParkernOnto(pfx, ypdop, pdop, sdop, acc) {
  const kpfx = (pfx + "k");
  return xaAsm(acc, label((pfx + "_parkern")), xaRtEmitParChunkBoundsOnto((kpfx + "_last"), (kpfx + "_go"), 24n), movRr(1n, 7n), movRm(7n, 1n, 0n), addRr(7n, 8n), movRm(6n, 1n, 8n), addRr(6n, 8n), movRm(9n, 1n, 16n), addRr(9n, 8n), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF64vecBinopCoreOnto(kpfx, ypdop, pdop, sdop, true));
}

/** Emits the SSE2 32B/16B and scalar 8B tail loop for element-wise f64-vec binary ops. */
function xaRtEmitF64vecBinopLoopOnto(pfx, pdop, sdop, is_kern, acc) {
  const buf = xaAsm(acc, label((pfx + "_loop32")));
  const buf_2 = xaAsm(buf, cmpRr(9n, 11n));
  const buf_3 = xaAsm(buf_2, jcc("ae", (pfx + "_loop16")));
  const buf_4 = xaAsm(buf_3, movupdXm(0n, 7n, 0n));
  const buf_5 = xaAsm(buf_4, movupdXm(1n, 6n, 0n));
  const buf_6 = xaOp2(pdop, 0n, 1n, buf_5);
  const buf_7 = xaAsm(buf_6, movupdMx(9n, 0n, 0n));
  const buf_8 = xaAsm(buf_7, movupdXm(2n, 7n, 16n));
  const buf_9 = xaAsm(buf_8, movupdXm(3n, 6n, 16n));
  const buf_10 = xaOp2(pdop, 2n, 3n, buf_9);
  const buf_11 = xaAsm(buf_10, movupdMx(9n, 16n, 2n));
  const buf_12 = xaAsm(buf_11, addRi(7n, 32n));
  const buf_13 = xaAsm(buf_12, addRi(6n, 32n));
  const buf_14 = xaAsm(buf_13, addRi(9n, 32n));
  const buf_15 = xaAsm(buf_14, jmp((pfx + "_loop32")));
  const buf_16 = xaAsm(buf_15, label((pfx + "_loop16")));
  const buf_17 = xaAsm(buf_16, leaRm(10n, 9n, 16n));
  const buf_18 = xaAsm(buf_17, cmpRr(10n, 8n));
  const buf_19 = xaAsm(buf_18, jcc("a", (pfx + "_tail8")));
  const buf_20 = xaAsm(buf_19, movupdXm(0n, 7n, 0n));
  const buf_21 = xaAsm(buf_20, movupdXm(1n, 6n, 0n));
  const buf_22 = xaOp2(pdop, 0n, 1n, buf_21);
  const buf_23 = xaAsm(buf_22, movupdMx(9n, 0n, 0n));
  const buf_24 = xaAsm(buf_23, addRi(7n, 16n));
  const buf_25 = xaAsm(buf_24, addRi(6n, 16n));
  const buf_26 = xaAsm(buf_25, addRi(9n, 16n));
  const buf_27 = xaAsm(buf_26, label((pfx + "_tail8")));
  const buf_28 = xaAsm(buf_27, cmpRr(9n, 8n));
  const buf_29 = xaAsm(buf_28, jcc("ae", (pfx + "_done")));
  const buf_30 = xaAsm(buf_29, movsdXm(0n, 7n, 0n));
  const buf_31 = xaAsm(buf_30, movsdXm(1n, 6n, 0n));
  const buf_32 = xaOp2(sdop, 0n, 1n, buf_31);
  const buf_33 = xaAsm(buf_32, movsdMx(9n, 0n, 0n));
  const buf_34 = xaAsm(buf_33, label((pfx + "_done")));
  if (al_truthy(is_kern)) {
    return xaAsm(buf_34, ret());
  } else {
    return xaAsm(buf_34, movRr(0n, 14n), addRi(0n, 5n), xaRtEpiOnto);
  }
}

/** Emits rt_b_f64_vec_scale validating the f64-vec and boxed f64 scalar before charging fuel and scaling. */
function xaRtEmitF64vecScaleOnto(acc) {
  return xaAsm(acc, label("rt_b_f64_vec_scale"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), movRm(8n, 7n, 3n), shlRi(8n, 3n), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_f64_r6"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("ne", "rt_err_f64_r6"), xaRtEmitSimdFuelOnto(8n, 10n, "rt_fvsc_sbok"), xaRtEmitF64vecScaleBodyOnto);
}

/** Emits one 4-wide f64 AVX2 scale step multiplying [rdi+off] by broadcast ymm1 into [r9+off]. */
function xaRtEmitFvscAvxStep(yreg, off, acc) {
  return xaAsm(acc, vmovupdYm(yreg, 7n, off), vmulpdYyy(yreg, yreg, 1n), vmovupdMy(9n, off, yreg));
}

/** Broadcasts the f64 scalar into ymm1 and runs the 64B/32B AVX2 f64-vec scaling loops. */
function xaRtEmitF64vecScaleAvxOnto(pfx, sbase, sdisp, acc) {
  return xaAsm(acc, vbroadcastsdYm(1n, sbase, sdisp), movRr(11n, 10n), andRi(11n, -64n), addRr(11n, 9n), label((pfx + "_avx_loop64")), cmpRr(9n, 11n), jcc("ae", (pfx + "_avx_loop32")), xaRtEmitFvscAvxStep(0n, 0n), xaRtEmitFvscAvxStep(2n, 32n), addRi(7n, 64n), addRi(9n, 64n), jmp((pfx + "_avx_loop64")), label((pfx + "_avx_loop32")), leaRm(10n, 9n, 32n), cmpRr(10n, 8n), jcc("a", (pfx + "_avx_done")), xaRtEmitFvscAvxStep(0n, 0n), addRi(7n, 32n), addRi(9n, 32n), label((pfx + "_avx_done")), vzeroupper(), jmp((pfx + "_loop16")));
}

/** Dispatches f64-vec scaling chunks to AVX2 or SSE2 based on byte count and CPU capability. */
function xaRtEmitF64vecScaleCoreOnto(pfx, sbase, sdisp, is_kern, acc) {
  return xaAsm(acc, cmpRi(10n, 32n), jcc("b", (pfx + "_sse2")), movRrip(2n, "rt_has_avx2_fma"), cmpRi(2n, 0n), jcc("e", (pfx + "_sse2")), xaRtEmitF64vecScaleAvxOnto(pfx, sbase, sdisp), label((pfx + "_sse2")), movsdXm(1n, sbase, sdisp), unpcklpdXx(1n, 1n), andRi(10n, -32n), movRr(11n, 9n), addRr(11n, 10n), xaRtEmitF64vecScaleLoopOnto(pfx, is_kern));
}

/** Allocates the scaled output f64-vec and executes scaling in 4-way parallel (>=128 KiB) or sequentially. */
function xaRtEmitF64vecScaleBodyOnto(acc) {
  return xaAsm(acc, label("rt_fvsc_go"), xaRtProWith(5n, 64n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 8n), movRr(7n, 8n), addRi(7n, 16n), movMr(5n, -64n, 7n), call("rt_alloc"), movRr(14n, 0n), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 56n), movMr(14n, 0n, 2n), movRm(8n, 5n, -56n), movRr(1n, 8n), shrRi(1n, 3n), movMr(14n, 8n, 1n), leaRm(9n, 14n, 16n), movRm(6n, 5n, -48n), movRm(7n, 5n, -40n), leaRm(7n, 7n, 11n), movRr(10n, 8n), cmpRi(10n, 131072n), jcc("b", "rt_fvsc_seq"), movMr(5n, -112n, 7n), movMr(5n, -104n, 9n), movRm(2n, 6n, 3n), movMr(5n, -96n, 2n), movMr(5n, -88n, 10n), xaRtEmitParCall4Onto("rt_fvsc_parkern", "rt_fvsc_done", -112n), movRm(6n, 5n, -48n), movRm(7n, 5n, -112n), movRm(9n, 5n, -104n), movRm(10n, 5n, -88n), label("rt_fvsc_seq"), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF64vecScaleCoreOnto("rt_fvsc", 6n, 3n, null), xaRtEmitF64vecScaleParkernOnto);
}

/** Emits the 4-way parallel chunk worker kernel for rt_b_f64_vec_scale. */
function xaRtEmitF64vecScaleParkernOnto(acc) {
  return xaAsm(acc, label("rt_fvsc_parkern"), xaRtEmitParChunkBoundsOnto("rt_fvsck_last", "rt_fvsck_go", 24n), leaRm(6n, 7n, 16n), movRm(9n, 7n, 8n), addRr(9n, 8n), movRm(7n, 7n, 0n), addRr(7n, 8n), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF64vecScaleCoreOnto("rt_fvsck", 6n, 0n, true));
}

/** Emits the SSE2 32B/16B and scalar 8B tail loop for f64-vec scaling. */
function xaRtEmitF64vecScaleLoopOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, label((pfx + "_loop32")));
  const buf_2 = xaAsm(buf, cmpRr(9n, 11n));
  const buf_3 = xaAsm(buf_2, jcc("ae", (pfx + "_loop16")));
  const buf_4 = xaAsm(buf_3, movupdXm(0n, 7n, 0n));
  const buf_5 = xaAsm(buf_4, mulpdXx(0n, 1n));
  const buf_6 = xaAsm(buf_5, movupdMx(9n, 0n, 0n));
  const buf_7 = xaAsm(buf_6, movupdXm(2n, 7n, 16n));
  const buf_8 = xaAsm(buf_7, mulpdXx(2n, 1n));
  const buf_9 = xaAsm(buf_8, movupdMx(9n, 16n, 2n));
  const buf_10 = xaAsm(buf_9, addRi(7n, 32n));
  const buf_11 = xaAsm(buf_10, addRi(9n, 32n));
  const buf_12 = xaAsm(buf_11, jmp((pfx + "_loop32")));
  const buf_13 = xaAsm(buf_12, label((pfx + "_loop16")));
  const buf_14 = xaAsm(buf_13, leaRm(10n, 9n, 16n));
  const buf_15 = xaAsm(buf_14, cmpRr(10n, 8n));
  const buf_16 = xaAsm(buf_15, jcc("a", (pfx + "_tail8")));
  const buf_17 = xaAsm(buf_16, movupdXm(0n, 7n, 0n));
  const buf_18 = xaAsm(buf_17, mulpdXx(0n, 1n));
  const buf_19 = xaAsm(buf_18, movupdMx(9n, 0n, 0n));
  const buf_20 = xaAsm(buf_19, addRi(7n, 16n));
  const buf_21 = xaAsm(buf_20, addRi(9n, 16n));
  const buf_22 = xaAsm(buf_21, label((pfx + "_tail8")));
  const buf_23 = xaAsm(buf_22, cmpRr(9n, 8n));
  const buf_24 = xaAsm(buf_23, jcc("ae", (pfx + "_done")));
  const buf_25 = xaAsm(buf_24, movsdXm(0n, 7n, 0n));
  const buf_26 = xaAsm(buf_25, mulsdXx(0n, 1n));
  const buf_27 = xaAsm(buf_26, movsdMx(9n, 0n, 0n));
  const buf_28 = xaAsm(buf_27, label((pfx + "_done")));
  if (al_truthy(is_kern)) {
    return xaAsm(buf_28, ret());
  } else {
    return xaAsm(buf_28, movRr(0n, 14n), addRi(0n, 5n), xaRtEpiOnto);
  }
}

/** Emits one 4-wide f64 AVX2 load-and-accumulate step into the given YMM accumulator. */
function xaRtEmitFvsumAvxStep(accreg, off, acc) {
  const buf = xaAsm(acc, vmovupdYm(4n, 7n, off));
  return xaAsm(buf, vaddpdYyy(accreg, accreg, 4n));
}

/** Emits the 128B-unrolled 4-accumulator AVX2 f64-vec sum loop with 32B cleanup and fold to SSE2. */
function xaRtEmitF64vecSumAvxOnto(pfx, acc) {
  return xaAsm(acc, xaRtEmitYmmZero4Onto, movRr(10n, 8n), andRi(10n, -128n), movRr(11n, 7n), addRr(11n, 10n), label((pfx + "_avx_loop128")), cmpRr(7n, 11n), jcc("ae", (pfx + "_avx_red4")), xaRtEmitFvsumAvxStep(0n, 0n), xaRtEmitFvsumAvxStep(1n, 32n), xaRtEmitFvsumAvxStep(2n, 64n), xaRtEmitFvsumAvxStep(3n, 96n), addRi(7n, 128n), jmp((pfx + "_avx_loop128")), xaRtEmitYmmRed4Onto((pfx + "_avx_red4")), label((pfx + "_avx_loop32")), leaRm(10n, 7n, 32n), cmpRr(10n, 9n), jcc("a", (pfx + "_avx_done")), xaRtEmitFvsumAvxStep(0n, 0n), addRi(7n, 32n), jmp((pfx + "_avx_loop32")), xaRtEmitYmmFold16Onto((pfx + "_avx_done"), (pfx + "_loop16")));
}

/** Dispatches f64-vec sum chunks to AVX2 or SSE2 based on size and rt_has_avx2_fma. */
function xaRtEmitF64vecSumCoreOnto(pfx, is_kern, acc) {
  return xaAsm(acc, cmpRi(8n, 32n), jcc("b", (pfx + "_sse2")), movRrip(0n, "rt_has_avx2_fma"), cmpRi(0n, 0n), jcc("e", (pfx + "_sse2")), xaRtEmitF64vecSumAvxOnto(pfx), xaRtEmitF64vecSumSseOnto(pfx, is_kern));
}

/** Emits rt_b_f64_vec_sum with validation, fuel charging, 128 KiB 4-way parallel reduction, and worker kernel. */
function xaRtEmitF64vecSumOnto(acc) {
  return xaAsm(acc, label("rt_b_f64_vec_sum"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), movRm(8n, 7n, 3n), shlRi(8n, 3n), xaRtEmitSimdFuelOnto(8n, 10n, "rt_fvsum_sbok"), leaRm(7n, 7n, 11n), cmpRi(8n, 131072n), jcc("ae", "rt_fvsum_par"), movRr(9n, 7n), addRr(9n, 8n), xaRtEmitF64vecSumCoreOnto("rt_fvsum", null), label("rt_fvsum_par"), xaRtEmitParRun4DetOnto("rt_fvsum_parkern", "rt_fvsum_pfb", "rt_fvsum_pdone"), xaRtEmitParFpCombine4Onto(null), label("rt_fvsum_parkern"), xaRtEmitParRedSetupOnto(null, null, "rt_fvsumk_last", "rt_fvsumk_go"), xaRtEmitF64vecSumCoreOnto("rt_fvsumk", true));
}

/** Emits the 64B-unrolled 4-accumulator SSE2 f64-vec sum loop. */
function xaRtEmitF64vecSumSseOnto(pfx, is_kern, acc) {
  return xaAsm(acc, label((pfx + "_sse2")), movRi(0n, 0n), movqXr(0n, 0n), movqXr(1n, 0n), movqXr(2n, 0n), movqXr(3n, 0n), movRr(10n, 8n), andRi(10n, -64n), movRr(11n, 7n), addRr(11n, 10n), label((pfx + "_loop64")), cmpRr(7n, 11n), jcc("ae", (pfx + "_red4")), movupdXm(4n, 7n, 0n), addpdXx(0n, 4n), movupdXm(4n, 7n, 16n), addpdXx(1n, 4n), movupdXm(4n, 7n, 32n), addpdXx(2n, 4n), movupdXm(4n, 7n, 48n), addpdXx(3n, 4n), addRi(7n, 64n), jmp((pfx + "_loop64")), xaRtEmitF64vecSumTailOnto(pfx, is_kern));
}

/** Reduces the 4 SSE2 sum accumulators, finishes 16B/8B tails, and writes partial sum or boxes the final f64. */
function xaRtEmitF64vecSumTailOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, label((pfx + "_red4")));
  const buf_2 = xaAsm(buf, addpdXx(0n, 1n));
  const buf_3 = xaAsm(buf_2, addpdXx(2n, 3n));
  const buf_4 = xaAsm(buf_3, addpdXx(0n, 2n));
  const buf_5 = xaAsm(buf_4, label((pfx + "_loop16")));
  const buf_6 = xaAsm(buf_5, leaRm(10n, 7n, 16n));
  const buf_7 = xaAsm(buf_6, cmpRr(10n, 9n));
  const buf_8 = xaAsm(buf_7, jcc("a", (pfx + "_hsum")));
  const buf_9 = xaAsm(buf_8, movupdXm(4n, 7n, 0n));
  const buf_10 = xaAsm(buf_9, addpdXx(0n, 4n));
  const buf_11 = xaAsm(buf_10, addRi(7n, 16n));
  const buf_12 = xaAsm(buf_11, jmp((pfx + "_loop16")));
  const buf_13 = xaAsm(buf_12, label((pfx + "_hsum")));
  const buf_14 = xaAsm(buf_13, unpckhpdXx(1n, 0n));
  const buf_15 = xaAsm(buf_14, unpckhpdXx(1n, 1n));
  const buf_16 = xaAsm(buf_15, addsdXx(0n, 1n));
  const buf_17 = xaAsm(buf_16, cmpRr(7n, 9n));
  const buf_18 = xaAsm(buf_17, jcc("ae", (pfx + "_box")));
  const buf_19 = xaAsm(buf_18, movsdXm(4n, 7n, 0n));
  const buf_20 = xaAsm(buf_19, addsdXx(0n, 4n));
  const buf_21 = xaAsm(buf_20, label((pfx + "_box")));
  if (al_truthy(is_kern)) {
    const buf2 = xaAsm(buf_21, movsdMx(1n, 0n, 0n));
    return xaAsm(buf2, ret());
  } else {
    const buf2 = xaAsm(buf_21, movqRx(2n, 0n));
    return xaAsm(buf2, jmp("rt_f64vec_box_r2"));
  }
}

/** Validates (a, x, y) types and equal vector lengths for f64-vec-axpy and computes payload byte count in r8. */
function xaRtEmitF64vecAxpyChkOnto(go_lbl, acc) {
  const buf = xaAsm(acc, movRr(0n, 7n));
  const buf_2 = xaAsm(buf, andRi(0n, 7n));
  const buf_3 = xaAsm(buf_2, cmpRi(0n, 5n));
  const buf_4 = xaAsm(buf_3, jcc("ne", "rt_err_f64_r7"));
  const buf_5 = xaAsm(buf_4, movRm(0n, 7n, -5n));
  const buf_6 = xaAsm(buf_5, andRi(0n, 248n));
  const buf_7 = xaAsm(buf_6, cmpRi(0n, 216n));
  const buf_8 = xaAsm(buf_7, jcc("ne", "rt_err_f64_r7"));
  const buf_9 = xaRtEmitPvecChk5Onto(6n, 56n, "rt_err_f64v_r6", buf_8);
  const buf_10 = xaRtEmitPvecChk5Onto(2n, 56n, "rt_err_f64v_r2", buf_9);
  const buf_11 = xaAsm(buf_10, movRm(8n, 6n, 3n));
  const buf_12 = xaAsm(buf_11, movRm(9n, 2n, 3n));
  const buf_13 = xaAsm(buf_12, cmpRr(8n, 9n));
  const buf_14 = xaAsm(buf_13, jcc("ne", "rt_prim_oob"));
  const buf_15 = xaAsm(buf_14, shlRi(8n, 3n));
  return buf_15;
}

/** Emits persistent rt_b_f64_vec_axpy computing a*x + y into a freshly allocated f64-vec. */
function xaRtEmitF64vecAxpyOnto(acc) {
  return xaAsm(acc, label("rt_b_f64_vec_axpy"), xaRtEmitF64vecAxpyChkOnto("rt_fvaxpy_go"), xaRtEmitF64vecAxpyBodyOnto);
}

/** Charges fuel, allocates the result f64-vec, and executes a*x + y in 4-way parallel (>=128 KiB) or sequentially. */
function xaRtEmitF64vecAxpyBodyOnto(acc) {
  return xaAsm(acc, label("rt_fvaxpy_go"), xaRtEmitSimdFuelOnto(8n, 10n, "rt_fvaxpy_sbok"), xaRtProWith(6n, 56n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movMr(5n, -64n, 8n), movRr(7n, 8n), addRi(7n, 16n), movMr(5n, -72n, 7n), call("rt_alloc"), movRr(14n, 0n), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 56n), movMr(14n, 0n, 2n), movRm(8n, 5n, -64n), movRr(1n, 8n), shrRi(1n, 3n), movMr(14n, 8n, 1n), leaRm(9n, 14n, 16n), movRm(1n, 5n, -40n), movRm(7n, 5n, -48n), leaRm(7n, 7n, 11n), movRm(6n, 5n, -56n), leaRm(6n, 6n, 11n), movRr(10n, 8n), cmpRi(10n, 131072n), jcc("b", "rt_fvaxpy_seq"), movMr(5n, -112n, 7n), movMr(5n, -104n, 6n), movMr(5n, -96n, 9n), movRm(2n, 1n, 3n), movMr(5n, -88n, 2n), movMr(5n, -80n, 10n), xaRtEmitParCall4Onto("rt_fvaxpy_parkern", "rt_fvaxpy_done", -112n), movRm(1n, 5n, -40n), movRm(7n, 5n, -112n), movRm(6n, 5n, -104n), movRm(9n, 5n, -96n), movRm(10n, 5n, -80n), label("rt_fvaxpy_seq"), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF64vecAxpyCoreOnto("rt_fvaxpy", 1n, 3n, true), xaRtEmitF64vecAxpyParkernOnto);
}

/** Emits the 4-way parallel chunk worker kernel shared by persistent and FBIP f64-vec-axpy. */
function xaRtEmitF64vecAxpyParkernOnto(acc) {
  return xaAsm(acc, label("rt_fvaxpy_parkern"), xaRtEmitParChunkBoundsOnto("rt_fvaxpyk_last", "rt_fvaxpyk_go", 32n), leaRm(1n, 7n, 24n), movRm(6n, 7n, 8n), addRr(6n, 8n), movRm(9n, 7n, 16n), addRr(9n, 8n), movRm(7n, 7n, 0n), addRr(7n, 8n), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF64vecAxpyCoreOnto("rt_fvaxpyk", 1n, 0n, null));
}

/** Emits one 4-wide AVX2/FMA a*x + y step (vfmadd231pd) at byte offset off. */
function xaRtEmitFvaxpyAvxStep(y0, y1, off, acc) {
  return xaAsm(acc, vmovupdYm(y0, 6n, off), vmovupdYm(y1, 7n, off), vfmadd231pdYyy(y0, 2n, y1), vmovupdMy(9n, off, y0));
}

/** Loads four consecutive 32-byte YMM vectors (128 bytes) from base for 4x-unrolled AVX2 axpy. */
function xaRtEmitFvaxpyLd4Onto(base, r0, r1, r2, r3, acc) {
  return xaAsm(acc, vmovupdYm(r0, base, 0n), vmovupdYm(r1, base, 32n), vmovupdYm(r2, base, 64n), vmovupdYm(r3, base, 96n));
}

/** Advances the x (rdi), y (rsi), and output (r9) pointers together by step bytes. */
function xaRtEmitFvaxpyAdvOnto(step, acc) {
  return xaAsm(acc, addRi(7n, step), addRi(6n, step), addRi(9n, step));
}

/** Broadcasts scalar a into ymm2 and runs 128B/32B AVX2+FMA axpy loops before vzeroupper. */
function xaRtEmitF64vecAxpyAvxOnto(pfx, abase, adisp, acc) {
  return xaAsm(acc, vbroadcastsdYm(2n, abase, adisp), movRr(11n, 10n), andRi(11n, -128n), addRr(11n, 9n), label((pfx + "_avx_loop128")), cmpRr(9n, 11n), jcc("ae", (pfx + "_avx_loop32")), xaRtEmitFvaxpyLd4Onto(6n, 0n, 3n, 5n, 7n), xaRtEmitFvaxpyLd4Onto(7n, 1n, 4n, 6n, 8n), vfmadd231pdYyy(0n, 2n, 1n), vfmadd231pdYyy(3n, 2n, 4n), vfmadd231pdYyy(5n, 2n, 6n), vfmadd231pdYyy(7n, 2n, 8n), vmovupdMy(9n, 0n, 0n), vmovupdMy(9n, 32n, 3n), vmovupdMy(9n, 64n, 5n), vmovupdMy(9n, 96n, 7n), xaRtEmitFvaxpyAdvOnto(128n), jmp((pfx + "_avx_loop128")), label((pfx + "_avx_loop32")), leaRm(10n, 9n, 32n), cmpRr(10n, 8n), jcc("a", (pfx + "_avx_done")), xaRtEmitFvaxpyAvxStep(0n, 1n, 0n), xaRtEmitFvaxpyAdvOnto(32n), jmp((pfx + "_avx_loop32")), label((pfx + "_avx_done")), vzeroupper(), jmp((pfx + "_loop16")));
}

/** Dispatches f64-vec axpy chunks to AVX2+FMA or SSE2 based on byte count and CPU support. */
function xaRtEmitF64vecAxpyCoreOnto(pfx, abase, adisp, is_epi, acc) {
  return xaAsm(acc, cmpRi(10n, 32n), jcc("b", (pfx + "_sse2")), movRrip(2n, "rt_has_avx2_fma"), cmpRi(2n, 0n), jcc("e", (pfx + "_sse2")), xaRtEmitF64vecAxpyAvxOnto(pfx, abase, adisp), label((pfx + "_sse2")), movsdXm(2n, abase, adisp), unpcklpdXx(2n, 2n), andRi(10n, -32n), movRr(11n, 9n), addRr(11n, 10n), xaRtEmitF64vecAxpyLoopOnto(pfx, is_epi));
}

/** Emits the axpy exit path returning either the newly allocated tagged vector (with epilogue) or plain ret. */
function xaRtEmitF64vecAxpyDoneOnto(pfx, is_epi, acc) {
  const buf = xaAsm(acc, label((pfx + "_done")));
  if (al_truthy(is_epi)) {
    return xaAsm(buf, movRr(0n, 14n), addRi(0n, 5n), xaRtEpiOnto);
  } else {
    return xaAsm(buf, ret());
  }
}

/** Emits the SSE2 32B/16B and scalar 8B tail loop for f64-vec axpy. */
function xaRtEmitF64vecAxpyLoopOnto(pfx, is_epi, acc) {
  return xaAsm(acc, label((pfx + "_loop32")), cmpRr(9n, 11n), jcc("ae", (pfx + "_loop16")), movupdXm(0n, 7n, 0n), mulpdXx(0n, 2n), movupdXm(1n, 6n, 0n), addpdXx(0n, 1n), movupdMx(9n, 0n, 0n), movupdXm(3n, 7n, 16n), mulpdXx(3n, 2n), movupdXm(4n, 6n, 16n), addpdXx(3n, 4n), movupdMx(9n, 16n, 3n), addRi(7n, 32n), addRi(6n, 32n), addRi(9n, 32n), jmp((pfx + "_loop32")), label((pfx + "_loop16")), leaRm(10n, 9n, 16n), cmpRr(10n, 8n), jcc("a", (pfx + "_tail8")), movupdXm(0n, 7n, 0n), mulpdXx(0n, 2n), movupdXm(1n, 6n, 0n), addpdXx(0n, 1n), movupdMx(9n, 0n, 0n), addRi(7n, 16n), addRi(6n, 16n), addRi(9n, 16n), label((pfx + "_tail8")), cmpRr(9n, 8n), jcc("ae", (pfx + "_done")), movsdXm(0n, 7n, 0n), mulsdXx(0n, 2n), movsdXm(1n, 6n, 0n), addsdXx(0n, 1n), movsdMx(9n, 0n, 0n), xaRtEmitF64vecAxpyDoneOnto(pfx, is_epi));
}

/** Resolves negative Python-style indexing (idx += len) and traps to rt_prim_oob if outside [0, len). */
function xaRtEmitIdxBoundsR6R1Onto(pos_lbl, acc) {
  return xaAsm(acc, cmpRi(6n, 0n), jcc("ge", pos_lbl), addRr(6n, 1n), label(pos_lbl), cmpRi(6n, 0n), jcc("l", "rt_prim_oob"), cmpRr(6n, 1n), jcc("ge", "rt_prim_oob"));
}

/** Unboxes a fixnum, boxed f64, or BigInt element value in rdx into raw IEEE-754 bits in dstreg. */
function xaRtEmitFvsetUnboxOnto(dstreg, pfx, acc) {
  const altreg = (al_equal(dstreg, 8n) ? 9n : 8n);
  return xaAsm(acc, testRi(2n, 7n), jcc("e", (pfx + "_fix")), movRr(0n, 2n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", (pfx + "_big")), movRm(0n, 2n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("ne", "rt_err_f64_r2"), movRm(dstreg, 2n, 3n), jmp((pfx + "_ok")), label((pfx + "_big")), cmpRi(0n, 6n), jcc("ne", "rt_err_f64_r2"), push(7n), push(6n), push(altreg), movRr(7n, 2n), call("rt_f64_unbox"), pop(altreg), pop(6n), pop(7n), movqRx(dstreg, 0n), jmp((pfx + "_ok")), label((pfx + "_fix")), sarRi(2n, 3n), cvtsi2sdXr(0n, 2n), movqRx(dstreg, 0n), label((pfx + "_ok")));
}

/** Emits persistent copy-on-write rt_b_f64_vec_set validating vector, index bounds, and numeric value. */
function xaRtEmitF64vecSetOnto(acc) {
  return xaAsm(acc, label("rt_b_f64_vec_set"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), movRm(8n, 7n, 3n), shlRi(8n, 3n), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRr(1n, 8n), shrRi(1n, 3n), xaRtEmitIdxBoundsR6R1Onto("rt_fvset_pos"), xaRtEmitFvsetUnboxOnto(2n, "rt_fvset_u"), xaRtEmitF64vecSetAllocOnto);
}

/**
 * Allocates and copies an f64-vec with rep movsq, patching one element at the validated index.
 * Charges proportional sandbox fuel (elements/64 + 1) before allocating, like the packed-vector setters.
 */
function xaRtEmitF64vecSetAllocOnto(acc) {
  return xaAsm(acc, xaRtProWith(4n, 40n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 2n), movMr(5n, -64n, 8n), movRr(1n, 8n), shrRi(1n, 3n), xaRtEmitSimdFuelOnto(1n, 9n, "rt_fvset_fok"), movRr(7n, 8n), addRi(7n, 16n), movMr(5n, -72n, 7n), call("rt_alloc"), movRm(2n, 5n, -72n), shlRi(2n, 8n), orRi(2n, 56n), movMr(0n, 0n, 2n), movRm(8n, 5n, -64n), movRr(1n, 8n), shrRi(1n, 3n), movMr(0n, 8n, 1n), leaRm(7n, 0n, 16n), movRm(6n, 5n, -40n), leaRm(6n, 6n, 11n), repMovsq(), movRm(6n, 5n, -48n), movRm(2n, 5n, -56n), leaRm(8n, 0n, 16n), movXr64(8n, 6n, 2n), addRi(0n, 5n), xaRtEpiOnto);
}

/**
 * Verifies a tagged heap object lies in the active nursery (above the arena watermark gs:[65488]) so FBIP in-place mutation is GC-safe.
 * Every legacy FBIP in-place path goes through this check, so it also refuses while sandboxed (gs:[320] == 2): xa-jit-sandbox
 * shares the host nursery and must never mutate a host-owned collection in place (R2-10).
 */
function xaRtEmitNurseryChkOnto(vreg, neg_tag, fallback, acc) {
  return xaAsm(acc, movRgs(10n, 320n), cmpRi(10n, 2n), jcc("e", fallback), movRgs(10n, 16n), movRgs(11n, 65488n), cmpRr(10n, 11n), cmovcc("b", 10n, 11n), leaRm(11n, vreg, neg_tag), cmpRr(11n, 10n), jcc("b", fallback), movRgs(10n, 24n), cmpRr(11n, 10n), jcc("ae", fallback));
}

/** Emits nursery-in-place rt_fbip_i64_vec_set (falling back to copy-on-write if tenured) and chains other FBIP vector ops. */
function xaRtEmitFbipVecsOnto(acc) {
  return xaAsm(acc, label("rt_fbip_i64_vec_set"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_i64v_r7"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 136n), jcc("ne", "rt_err_i64v_r7"), xaRtEmitNurseryChkOnto(7n, -5n, "rt_b_i64_vec_set"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, 3n), xaRtEmitIdxBoundsR6R1Onto("rt_fbip_i64s_pos"), push(7n), movRr(7n, 2n), call("rt_i64vec_to_raw"), pop(7n), leaRm(8n, 7n, 11n), movXr64(8n, 6n, 0n), movRr(0n, 7n), ret(), xaRtEmitFbipVecSetOnto);
}

/** Emits nursery-in-place rt_fbip_vec_set for boxed flat vectors (subtag 104), avoiding write-barrier hazards on tenured objects. */
function xaRtEmitFbipVecSetOnto(acc) {
  return xaAsm(acc, label("rt_fbip_vec_set"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_prim_oob"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("ne", "rt_b_vec_set"), xaRtEmitNurseryChkOnto(7n, -5n, "rt_b_vec_set"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRm(1n, 7n, 3n), xaRtEmitIdxBoundsR6R1Onto("rt_fbip_vs_pos"), leaRm(8n, 7n, 11n), movXr64(8n, 6n, 2n), movRr(0n, 7n), ret(), xaRtEmitFbipF64sOnto);
}

/** Emits nursery-in-place rt_fbip_f64_vec_set with fallback to rt_b_f64_vec_set for tenured vectors. */
function xaRtEmitFbipF64sOnto(acc) {
  return xaAsm(acc, label("rt_fbip_f64_vec_set"), xaRtEmitPvecChk5Onto(7n, 56n, "rt_err_f64v_r7"), movRm(8n, 7n, 3n), shlRi(8n, 3n), xaRtEmitNurseryChkOnto(7n, -5n, "rt_b_f64_vec_set"), testRi(6n, 7n), jcc("ne", "rt_prim_oob"), sarRi(6n, 3n), movRr(1n, 8n), shrRi(1n, 3n), xaRtEmitIdxBoundsR6R1Onto("rt_fbip_fvs_pos"), xaRtEmitFvsetUnboxOnto(8n, "rt_fbip_fvs_u"), leaRm(9n, 7n, 11n), movXr64(9n, 6n, 8n), movRr(0n, 7n), ret(), xaRtEmitFbipAxpyOnto);
}

/** Emits nursery-in-place rt_fbip_f64_vec_axpy overwriting y in place (sequential or 4-way parallel) when y is in the nursery. */
function xaRtEmitFbipAxpyOnto(acc) {
  return xaAsm(acc, label("rt_fbip_f64_vec_axpy"), xaRtEmitF64vecAxpyChkOnto("rt_fbip_fvaxpy_chk"), label("rt_fbip_fvaxpy_chk"), xaRtEmitNurseryChkOnto(2n, -5n, "rt_b_f64_vec_axpy"), xaRtEmitSimdFuelOnto(8n, 10n, "rt_fbip_fvaxpy_sbok"), cmpRi(8n, 131072n), jcc("ae", "rt_fbip_fvaxpy_par"), label("rt_fbip_fvaxpy_seq"), movRr(0n, 2n), movRr(1n, 7n), leaRm(7n, 6n, 11n), leaRm(6n, 2n, 11n), movRr(9n, 6n), movRr(10n, 8n), addRr(8n, 9n), xaRtEmitF64vecAxpyCoreOnto("rt_fbip_fvaxpy", 1n, 3n, null), label("rt_fbip_fvaxpy_par"), xaRtProWith(3n, 48n), movRr(14n, 2n), movRr(15n, 7n), movMr(5n, -40n, 6n), leaRm(10n, 6n, 11n), movMr(5n, -80n, 10n), leaRm(11n, 2n, 11n), movMr(5n, -72n, 11n), movMr(5n, -64n, 11n), movRm(10n, 7n, 3n), movMr(5n, -56n, 10n), movMr(5n, -48n, 8n), xaRtEmitParCall4Onto("rt_fvaxpy_parkern", "rt_fbip_fvaxpy_pdone", -80n), movRr(2n, 14n), movRr(7n, 15n), movRm(6n, 5n, -40n), movRm(8n, 5n, -48n), xaRtEmitFrameTeardownOnto, jmp("rt_fbip_fvaxpy_seq"), label("rt_fbip_fvaxpy_pdone"), movRr(0n, 14n), xaRtEpiOnto);
}

/** Macro helper expanding one (suffix arity [target-label]) spec into a threaded xa-rt-data-bclo emitter call. */
// local
function xaRtBcloStep(spec) {
  if (symbolp(spec)) {
    return spec;
  } else if ((pairp(spec) && stringp(head(spec)) && pairp(tail(spec)) && numberp(head(tail(spec))))) {
    const sfx = head(spec);
    const arity = head(tail(spec));
    const tl = tail(tail(spec));
    const flbl = ((pairp(tl) && (tail(tl) === null) && stringp(head(tl))) ? head(tl) : ((tl === null) ? ("rt_b_" + sfx) : (() => { throw new Error(("xa-rt-bclo-chain: bad spec for " + sfx)); })()));
    return [sym("xa-rt-data-bclo"), ("rt_clo_" + sfx), flbl, arity];
  } else {
    throw new Error("xa-rt-bclo-chain: invalid entry");
  }
}

/** Macro helper mapping a list of builtin closure specs into ordered threading steps. */
// local
function xaRtBcloSteps(specs, acc) {
  if ((specs === null)) {
    return reverse(acc);
  } else {
    return xaRtBcloSteps(tail(specs), cons(xaRtBcloStep(head(specs)), acc));
  }
}

/** Macro generating a ->> chain of xa-rt-data-bclo emissions from compact builtin closure specifications. */
// macro
function xaRtBcloChain(acc, ...specs) {
  return cons(sym("->>"), cons(acc, xaRtBcloSteps(specs, null)));
}

/** Emits static builtin closure descriptors for packed f32/i32/u8 vectors and parallel/future combinators. */
function xaRtEmitBuiltinClosPart4Onto(acc) {
  return xaRtBcloChain(acc, "f32_vec_make"(2n), "f32_vec_from_list"(1n), "f32_vecp"(1n), "f64_vecp"(1n), "f32_vec_len"(1n), "f32_vec_ref"(2n), "f32_vec_set"(3n), "f32_vec_dot"(2n), "f32_vec_add"(2n), "f32_vec_scale"(2n), "f32_vec_sum"(1n), "i32_vec_make"(2n), "i32_vec_from_list"(1n), "i32_vecp"(1n), "i32_vec_len"(1n), "i32_vec_ref"(2n), "i32_vec_set"(3n), "i32_vec_add"(2n), "i32_vec_dot"(2n), "i32_vec_sum"(1n), "u8_vec_make"(2n), "u8_vec_from_list"(1n), "u8_vecp"(1n), "u8_vec_len"(1n), "u8_vec_ref"(2n), "u8_vec_set"(3n), "u8_vec_find"(3n), "u8_vec_sum"(1n), "pmap_vec"(2n), "pfold"(4n), "par_run"(1n), "future"(1n), "force"(1n), "futurep"(1n));
}

/** Entry emitter for all static first-class builtin closure objects (core list, numeric, string, HOF, I/O, and chained parts 2..4). */
function xaRtEmitBuiltinClosOnto(acc) {
  return xaRtBcloChain(acc, "cons"(2n), "car"(1n), "cdr"(1n), "cadr"(1n), "cddr"(1n), "caar"(1n), "cdar"(1n), "list"(-1n), "null"(1n), "not"(1n), "pairp"(1n), "symbolp"(1n), "stringp"(1n), "numberp"(1n), "functionp"(1n), "eq"(2n), "equal"(2n), "append"(-1n), "reverse"(1n), "length"(1n), "nth"(2n), "elt"(2n), "assoc"(2n), "member"(2n), "add"(-1n), "sub"(-1n), "mul"(-1n), "div"(2n, "rt_div2"), "mod"(2n, "rt_mod2"), "lt"(2n), "gt"(2n), "le"(2n), "ge"(2n), "num_eq"(2n), "string_length"(1n), "string_ref"(2n), "substring"(3n), "string_append"(-1n), "string_downcase"(1n), "char_code"(1n), "string_to_symbol"(1n), "symbol_to_string"(1n), "string_to_number"(1n), "number_to_string"(1n), "funcall"(-1n), "apply"(-1n), "read_file"(1n), "write_file"(2n), "write_stdout"(1n), "read_line"(0n), "cli_args"(0n), "format_sexp"(1n), "format_program"(1n), "parse_lisp"(1n), "print"(-1n), "print_err"(-1n), "xa_try"(1n), "error"(-1n), xaRtEmitBuiltinClosPart2Onto);
}

/** Emits static builtin closure descriptors for vectors, maps, bytes, actors, fx* ops, OS syscalls, JIT, and Unix sockets. */
function xaRtEmitBuiltinClosPart2Onto(acc) {
  return xaRtBcloChain(acc, "vec"(-1n), "vec_ref"(2n), "vec_set"(3n), "vec_len"(1n), "vecp"(1n), "make_map"(0n), "map_get"(2n), "map_put"(3n), "map_has"(2n), "map_del"(2n), "map_len"(1n), "map_keys"(1n), "mapp"(1n), "bytes_byte"(1n), "bytes_u32"(1n), "bytes_u64"(1n), "bytes_concat"(1n), "bytes_patch_u32"(3n), "bytes_write_file"(3n), "spawn"(2n), "self"(0n), "pidp"(1n), "send"(2n), "recv"(0n), "recv_timeout"(1n), "recv_mbox_raw"(1n), "recv_deadline"(1n), "recv_stash_put"(1n), "recv_stash_take"(0n), "monitor"(1n), "node_listen"(2n), "node_connect"(3n), "make_pid"(2n), "char_code_at"(2n), "string_eq_at"(3n), "string_find"(3n), "string_join"(2n), "xa_jit_call"(3n), "xa_jit_sandbox"(-1n), "fx_add"(2n), "fx_sub"(-1n, "rt_b_fx_sub_v"), "fx_mul"(2n), "fx_div"(2n), "fx_mod"(2n), "fx_lt"(2n), "fx_gt"(2n), "fx_le"(2n), "fx_ge"(2n), "fx_eq"(2n), "fxand"(2n), "fxor"(2n), "fxxor"(2n), "fxshl"(2n), "fxshr"(2n), "sys_argv"(0n), "sys_stat"(1n), "sys_lstat"(1n), "sys_readlink"(1n), "sys_getcwd"(0n), "append_file"(2n), "sys_mkdir"(1n), "sys_rename"(2n), "sys_unlink"(1n), "sys_time_ns"(0n), "sys_readdir"(1n), "sys_exec"(2n), "proc_spawn"(1n), "proc_write"(2n), "proc_read_line"(1n), "proc_wait"(1n), "bytes_u32_at"(2n), "bytes_u64_at"(2n), "mmap_file"(1n), "f64_vec_axpy"(3n), "xa_jit_sandbox_stats"(-1n), "unix_listen"(1n), "unix_accept"(1n), "unix_connect"(1n), "unix_read_line_bounded"(3n), "unix_read_line"(1n), "unix_write_bounded"(3n), "unix_write"(2n), "unix_close"(1n), "write_elf_raw"(2n), xaRtEmitBuiltinClosPart3Onto);
}

/** Emits static builtin closure descriptors for byte scanners, slices, f64/i64 vecs, pmap, and polymorphic len/at/put/str/sym/int. */
function xaRtEmitBuiltinClosPart3Onto(acc) {
  return xaRtBcloChain(acc, "bytes_skip_ws"(2n), "bytes_scan_atom"(2n), "bytes_find_byte"(3n), "bytes_i64_at"(2n), "slice"(3n), "slicep"(1n), "slice_len"(1n), "slice_ref"(2n), "slice_to_string"(1n), "slice_to_symbol"(1n), "slice_eq"(2n), "map_from_pairs"(1n), "map_merge"(2n), "f64_vec_from_list"(1n), "f64_vec_len"(1n), "f64_vec_ref"(2n), "f64_vec_dot"(2n), "f64"(1n), "f64_to_int"(1n), "f64_to_str"(1n), "f64p"(1n), "f64_add"(2n), "f64_sub"(2n), "f64_mul"(2n), "f64_div"(2n), "f64_sqrt"(1n), "f64_lt"(2n), "f64_gt"(2n), "f64_eq"(2n), "pmap"(2n), "len"(1n), "at"(2n), "put"(3n), "str"(1n), "sym"(1n), "int"(1n), "i64_vecp"(1n), "i64_vec_len"(1n), "i64_vec_make"(2n), "i64_vec_from_list"(1n), "i64_vec_ref"(2n), "i64_vec_set"(3n), "i64_vec_sum"(1n), "f64_vec_add"(2n), "f64_vec_mul"(2n), "f64_vec_scale"(2n), "f64_vec_sum"(1n), "f64_vec_set"(3n), xaRtEmitBuiltinClosPart4Onto);
}

/** Macro helper expanding (:range pfx lo hi) into sequential numbered runtime symbol names. */
// local
function xaRtJitRange(pfx, lo, hi, acc) {
  if ((lo > hi)) {
    return acc;
  } else {
    return xaRtJitRange(pfx, al_wrap((lo + 1n)), hi, cons((pfx + String(lo)), acc));
  }
}

/** Macro helper converting mixed literal strings and (:range ...) specs into a quoted (list ...) form. */
// local
function xaRtJitExpList(specs, acc) {
  if ((specs === null)) {
    return cons(sym("list"), reverse(acc));
  } else {
    const s = head(specs);
    if (stringp(s)) {
      return xaRtJitExpList(tail(specs), cons(s, acc));
    } else if ((pairp(s) && symbolp(head(s)) && al_equal(stringDowncase(String(head(s))), ":range") && pairp(tail(s)) && stringp(nth(1n, s)) && pairp(tail(tail(s))) && numberp(nth(2n, s)) && pairp(tail(tail(tail(s)))) && numberp(nth(3n, s)) && (tail(tail(tail(tail(s)))) === null))) {
      return xaRtJitExpList(tail(specs), xaRtJitRange(nth(1n, s), nth(2n, s), nth(3n, s), acc));
    } else {
      throw new Error("xa-rt-jit-sym-list: invalid entry");
    }
  }
}

/** Macro expanding a compact symbol-name and :range specification into a runtime list expression. */
// macro
function xaRtJitSymList(...specs) {
  return xaRtJitExpList(specs, null);
}

/** Macro helper splitting builtin suffix specs into parallel rt_b_* function and rt_clo_* closure symbol lists. */
// local
function xaRtJitBcSplit(specs, bacc, cacc) {
  if ((specs === null)) {
    return cons(cons(sym("list"), reverse(bacc)), cons(sym("list"), reverse(cacc)));
  } else {
    const s = head(specs);
    if (stringp(s)) {
      return xaRtJitBcSplit(tail(specs), cons(("rt_b_" + s), bacc), cons(("rt_clo_" + s), cacc));
    } else if ((pairp(s) && symbolp(head(s)) && pairp(tail(s)) && stringp(head(tail(s))) && (tail(tail(s)) === null))) {
      const tag = stringDowncase(String(head(s)));
      const nm = head(tail(s));
      if (al_equal(tag, ":b")) {
        return xaRtJitBcSplit(tail(specs), cons(("rt_b_" + nm), bacc), cacc);
      } else if (al_equal(tag, ":c")) {
        return xaRtJitBcSplit(tail(specs), bacc, cons(("rt_clo_" + nm), cacc));
      } else if (al_equal(tag, ":b-raw")) {
        return xaRtJitBcSplit(tail(specs), cons(nm, bacc), cacc);
      } else if (al_equal(tag, ":c-raw")) {
        return xaRtJitBcSplit(tail(specs), bacc, cons(nm, cacc));
      } else {
        throw new Error(("xa-rt-def-jit-bc-group: unknown tag " + tag));
      }
    } else {
      throw new Error("xa-rt-def-jit-bc-group: invalid entry");
    }
  }
}

/** Macro defining a pair of thunks returning rt_b_* and rt_clo_* JIT export symbol lists. */
// macro
function xaRtDefJitBcGroup(bname, cname, ...specs) {
  const bc = xaRtJitBcSplit(specs, null, null);
  return [sym("progn"), [sym("def"), bname, null, head(bc)], [sym("def"), cname, null, tail(bc)]];
}

/** Macro helper prepending a fixed prefix (rt_b_ or rt_clo_) to each suffix string in a list. */
// local
function xaRtJitCatPfx(pfx, sfxs, acc) {
  if ((sfxs === null)) {
    return acc;
  } else {
    return xaRtJitCatPfx(pfx, tail(sfxs), cons((pfx + head(sfxs)), acc));
  }
}

/** Macro defining a single thunk returning both rt_b_* and rt_clo_* JIT symbol names for a suffix list. */
// macro
function xaRtDefJitBcCat(name, ...sfxs) {
  const acc1 = xaRtJitCatPfx("rt_b_", sfxs, null);
  const acc2 = xaRtJitCatPfx("rt_clo_", sfxs, acc1);
  return [sym("def"), name, null, cons(sym("list"), reverse(acc2))];
}

/** Returns the core non-builtin runtime, allocator, GC, sandbox, error-stub, stdlib, and FBIP symbols exported to JIT code. */
function xaRtJitSymsCore() {
  return xaRtJitSymList("xa_bss_base", "rt_val_t", "rt_val_empty_str", "rt_val_empty_map", "rt_alloc", "rt_cons_slow", "rt_alloc_cell", "rt_sandbox_fuel_err", "rt_sandbox_mem_err", "rt_sandbox_tick", "rt_sb_stack_err", "rt_sandbox_stack_err", "rt_sb_cap_err", "rt_sb_chk_cap", "rt_cell_set", "rt_rem_slot", "rt_memcpy_fast", "rt_alloc_clo", "rt_call_clo", "rt_tail_guard", "rt_tail_guard_chk", "rt_unwind_return", "rt_intern_buf", "rt_cstr_to_num", "rt_add2", "rt_sub2", "rt_mul2", "rt_div2", "rt_mod2", "rt_neg", "rt_cmp", "rt_cmp_i", "rt_equal_bool", "rt_str_append2", "rt_parse_lisp", "rt_parse_lisp_val", "rt_val_to_i64", "rt_val_to_raw_i64", "rt_i64_to_val", "rt_f64_box_slow", "rt_map_get_str_range", "rt_str_range_eq", "rt_str_range_to_sym", "rt_b_write_elf_raw", "rt_clo_write_elf_raw", "rt_err_type", _range("rt_err_i64_r", 0n, 7n), "rt_err_i64raw_ovf", _range("rt_err_i64_r", 8n, 15n), "rt_bytes_notstr", "rt_ux_notnum", "rt_str_range_to_str", "rt_slice_chk", "rt_err_unbound", "rt_err_not_num", "rt_prim_oob", "rt_err_arity", "rt_err_catch_depth", "rt_err_arena_depth", "rt_arena_enter", "rt_arena_exit", "rt_arena_exit_mv", "rt_arena_unwind_to", "rt_f64_xmm0_to_int", "rt_f64_to_str_raw", "rt_b_print_err", "rt_clo_print_err", "rt_b_xa_try", "rt_clo_xa_try", "xfn___xa_parse_lisp", "xfn___xa_format_sexp", "xfn___xa_format_program", "xfn___xa_sort_keys", "xfn___xa_f64_parse", "rt_has_avx2_fma", "rt_has_sha_ni", "rt_pool_run_avx2", "rt_b_f64_vec_set", "rt_clo_f64_vec_set", "rt_fbip_i64_vec_set", "rt_fbip_vec_set", "rt_fbip_f64_vec_set", "rt_fbip_f32_vec_set", "rt_fbip_i32_vec_set", "rt_fbip_u8_vec_set", "rt_fbip_f64_vec_axpy", "rt_fbip_map_put", "rt_fbip_reverse", "rt_b_bytes_find_byte_raw");
}

xaRtDefJitBcGroup(xaRtJitSymsB1, xaRtJitSymsC1, "cons", "car", "cdr", "cadr", "cddr", "caar", "cdar", "list", "null", "not", "pairp", "symbolp", "stringp", "numberp", "functionp", "eq", "equal", "append", "reverse", "length", "nth", "elt", "assoc", "member", "add", "sub", _c("mul"));

xaRtDefJitBcGroup(xaRtJitSymsB2, xaRtJitSymsC2, _b("mul"), _c("div"), _c("mod"), "lt", "gt", "le", "ge", "num_eq", "string_length", "string_ref", "substring", "string_append", "string_downcase", "char_code", "string_to_symbol", "symbol_to_string", "string_to_number", "number_to_string", "funcall", "apply", _bRaw("rt_apply_tp"), "read_file", "write_file", "write_stdout", "read_line", "cli_args", "format_sexp", "format_program", "parse_lisp", "print", "error");

xaRtDefJitBcGroup(xaRtJitSymsB3, xaRtJitSymsC3, "vec", "vec_ref", "vec_set", "vec_len", "vecp", "make_map", "map_get", "map_put", "map_has", "map_del", "map_len", "map_keys", "mapp", "bytes_byte", "bytes_u32", "bytes_u64", "bytes_concat", "bytes_patch_u32", "bytes_write_file");

xaRtDefJitBcGroup(xaRtJitSymsB4, xaRtJitSymsC4, "spawn", "self", "pidp", "send", "recv", "recv_timeout", "recv_stash_take", "recv_stash_put", "recv_deadline", "recv_mbox_raw", "monitor", "node_listen", "node_connect", "make_pid", "char_code_at", "string_eq_at", "string_find", "string_join", "xa_jit_call", "xa_jit_sandbox", "fx_add", "fx_sub", _b("fx_sub_v"), "fx_mul", "fx_div", "fx_mod", "fx_lt", "fx_gt", "fx_le", "fx_ge", "fx_eq", "fxand", "fxor", "fxxor", "fxshl", "fxshr", "sys_argv", "sys_stat", "sys_lstat", "sys_readlink", "sys_getcwd", "append_file", "sys_mkdir", "sys_rename", "sys_unlink", "sys_time_ns", "sys_readdir", "sys_exec", "proc_spawn", "proc_write", "proc_read_line", "proc_wait", "bytes_u32_at", "bytes_u64_at");

xaRtDefJitBcGroup(xaRtJitSymsB5, xaRtJitSymsC5, "bytes_skip_ws", "bytes_scan_atom", "bytes_find_byte", "bytes_i64_at", "slice", "slicep", "slice_len", "slice_ref", "slice_to_string", "slice_to_symbol", "slice_eq", "map_from_pairs", "map_merge", "f64_vec_from_list", "f64_vec_len", "f64_vec_ref", "f64_vec_dot", "f64", "f64_to_int", "f64_to_str", "f64p", "f64_add", "f64_sub", "f64_mul", "f64_div", "f64_sqrt", "f64_lt", "f64_gt", "f64_eq", "pmap", "len", "at", "put", "str", "sym", "int", _b("map_get_raw"), _b("map_has_raw"), _b("map_get_sym_raw"), _b("map_has_sym_raw"), "i64_vecp", "i64_vec_len", "i64_vec_make", "i64_vec_from_list", "i64_vec_ref", "i64_vec_set", "i64_vec_sum", "f64_vec_add", "f64_vec_mul", "f64_vec_scale", "f64_vec_sum", "f64_vec_axpy", "mmap_file", "xa_jit_sandbox_stats", "xa_jit_sandbox_isolated", "unix_listen", "unix_accept", "unix_connect", "unix_read_line", "unix_read_line_bounded", "unix_write", "unix_write_bounded", "unix_close", _b("sha256"), _bRaw("rt_clo_sha256"), _b("hmac_sha256"), _bRaw("rt_clo_hmac_sha256"));

xaRtDefJitBcGroup(xaRtJitSymsB6, xaRtJitSymsC6, "f32_vec_make", "f32_vec_from_list", "f32_vecp", "f64_vecp", "f32_vec_len", "f32_vec_ref", "f32_vec_set", "f32_vec_dot", "f32_vec_add", "f32_vec_scale", "f32_vec_sum", "i32_vec_make", "i32_vec_from_list", "i32_vecp", "i32_vec_len", "i32_vec_ref", "i32_vec_set", "i32_vec_add", "i32_vec_dot", "i32_vec_sum", "u8_vec_make", "u8_vec_from_list", "u8_vecp", "u8_vec_len", "u8_vec_ref", "u8_vec_set", "u8_vec_find", "u8_vec_sum");

xaRtDefJitBcCat(xaRtJitSymsPar, "pmap_vec", "pfold", "par_run", "future", "force", "futurep");

/** Tail-recursively concatenates reversed lists of JIT symbol names into one flat list. */
function xaRtJitConcatRev(revlists, acc) {
  if ((revlists === null)) {
    return acc;
  } else {
    return xaRtJitConcatRev(tail(revlists), xaAppendFast(head(revlists), acc));
  }
}

/** Assembles the complete ordered list of runtime symbols published in the binary's rt_jit_symtab. */
function xaRtJitAllSyms() {
  return xaRtJitConcatRev(reverse([xaRtJitSymsCore(), xaRtJitSymsB1(), xaRtJitSymsB2(), xaRtJitSymsB3(), xaRtJitSymsB4(), xaRtJitSymsB5(), xaRtJitSymsB6(), xaRtJitSymsC1(), xaRtJitSymsC2(), xaRtJitSymsC3(), xaRtJitSymsC4(), xaRtJitSymsC5(), xaRtJitSymsC6(), xaRtJitSymsPar()]), null);
}

/** Emits NUL-terminated C-string labels (rt_js_<idx>) for every name in the JIT symbol table. */
function xaRtEmitJitSymstrs(syms, idx, acc) {
  if ((syms === null)) {
    return acc;
  } else {
    const lbl = ("rt_js_" + String(idx));
    const buf = xaRtDataCstr(lbl, head(syms), acc);
    return xaRtEmitJitSymstrs(tail(syms), (idx + 1n), buf);
  }
}

/** Emits (name-cstr-ptr, symbol-addr) 16-byte table entries terminated by a (0, 0) sentinel. */
function xaRtEmitJitSyments(syms, idx, acc) {
  if ((syms === null)) {
    return xaAsm(acc, quadData(0n), quadData(0n));
  } else {
    const lbl = ("rt_js_" + String(idx));
    return xaAsm(acc, quadLabel(lbl), quadLabel(head(syms)), xaRtEmitJitSyments(tail(syms), (idx + 1n)));
  }
}

/** Emits the complete static rt_jit_symtab lookup table used by W^X JIT linking to resolve host runtime symbols. */
function xaRtEmitJitSymtabOnto(acc) {
  const syms = xaRtJitAllSyms();
  return xaAsm(acc, xaRtEmitJitSymstrs(syms, 0n), label("rt_jit_symtab"), xaRtEmitJitSyments(syms, 0n));
}

/** Validates a register holds a tag-5 heap pointer with the expected packed-vector subtag, trapping on mismatch. */
function xaRtEmitPvecChk5Onto(reg, subtag, err_lbl, acc) {
  const elbl = (al_equal(err_lbl, "rt_prim_oob") ? ("rt_err_pv" + String(subtag) + "_r" + String(reg)) : err_lbl);
  return xaAsm(acc, movRr(0n, reg), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", elbl), movRm(0n, reg, -5n), andRi(0n, 248n), cmpRi(0n, subtag), jcc("ne", elbl));
}

/** Emits the type predicate and length accessor pair for a packed vector subtag (f32-vec, i32-vec, or u8-vec). */
function xaRtEmitPvecPredLenOnto(pred_lbl, len_lbl, subtag, acc) {
  return xaAsm(acc, label(pred_lbl), xaRtEmitPvecChk5Onto(7n, subtag, "rt_ret_nil"), jmp("rt_ret_t"), label(len_lbl), xaRtEmitPvecChk5Onto(7n, subtag, "rt_prim_oob"), movRm(0n, 7n, 3n), shlRi(0n, 3n), ret());
}

/** Broadcasts a 32-bit or 8-bit fill value across 64-bit qwords and fills a newly allocated packed vector. */
function xaRtEmitPvecMakeFillOnto(pfx, shift, acc) {
  if (al_equal(shift, 2n)) {
    return xaAsm(acc, shlRi(2n, 32n), shrRi(2n, 32n), movRr(9n, 2n), shlRi(9n, 32n), orRr(2n, 9n), label((pfx + "_qloop")), cmpRi(1n, 2n), jcc("b", (pfx + "_tail")), movMr(8n, 0n, 2n), addRi(8n, 8n), subRi(1n, 2n), jmp((pfx + "_qloop")), label((pfx + "_tail")), cmpRi(1n, 0n), jcc("e", (pfx + "_done")), movRi(9n, 0n), movXr32(8n, 9n, 2n));
  } else {
    return xaAsm(acc, movRi(9n, 72340172838076673n), imulRr(2n, 9n), label((pfx + "_qloop")), cmpRi(1n, 8n), jcc("b", (pfx + "_tail")), movMr(8n, 0n, 2n), addRi(8n, 8n), subRi(1n, 8n), jmp((pfx + "_qloop")), label((pfx + "_tail")), cmpRi(1n, 0n), jcc("e", (pfx + "_done")), movRi(9n, 0n), movXr8(8n, 9n, 2n), addRi(8n, 1n), subRi(1n, 1n), jmp((pfx + "_tail")));
  }
}

/** Emits a size-capped, fuel-charged packed-vector constructor (f32/i32/u8-vec-make) with zeroed trailing padding. */
function xaRtEmitPvecMakeOnto(flbl, pfx, subtag, maxn, shift, conv_fn, acc) {
  const buf = xaAsm(acc, label(flbl));
  const buf_2 = xaAsm(buf, testRi(7n, 7n));
  const buf_3 = xaAsm(buf_2, jcc("ne", "rt_err_not_num"));
  const buf_4 = xaAsm(buf_3, sarRi(7n, 3n));
  const buf_5 = xaAsm(buf_4, cmpRi(7n, 0n));
  const buf_6 = xaAsm(buf_5, jcc("l", (pfx + "_badsz")));
  const buf_7 = xaAsm(buf_6, cmpRi(7n, maxn));
  const buf_8 = xaAsm(buf_7, jcc("g", (pfx + "_badsz")));
  const buf_9 = xaRtEmitSimdFuelOnto(7n, 9n, (pfx + "_fok"), buf_8);
  const buf_10 = xaAsm(buf_9, movRr(8n, 7n));
  return xaAsm(((shift > 0n) ? xaAsm(buf_10, shlRi(8n, shift)) : buf_10), addRi(8n, 23n), andRi(8n, -8n), xaRtProWith(3n, 32n), movMr(5n, -40n, 7n), movMr(5n, -48n, 8n), movRr(7n, 6n), call(conv_fn), movMr(5n, -56n, 0n), movRm(7n, 5n, -48n), call("rt_alloc"), movRm(2n, 5n, -48n), shlRi(2n, 8n), orRi(2n, subtag), movMr(0n, 0n, 2n), movRm(1n, 5n, -40n), movMr(0n, 8n, 1n), cmpRi(1n, 0n), jcc("e", (pfx + "_done")), movRm(8n, 5n, -48n), addRr(8n, 0n), movRi(9n, 0n), movMr(8n, -8n, 9n), leaRm(8n, 0n, 16n), movRm(2n, 5n, -56n), xaRtEmitPvecMakeFillOnto(pfx, shift), label((pfx + "_done")), addRi(0n, 5n), xaRtEpiOnto, label((pfx + "_badsz")), movRi(6n, maxn), jmp("rt_err_vec_size"));
}

/** Emits a packed-vector constructor from a proper Lisp list, validating element types via conv_fn. */
function xaRtEmitPvecFromListOnto(flbl, pfx, subtag, maxn, shift, conv_fn, acc) {
  const buf = xaAsm(acc, label(flbl));
  const buf_2 = xaAsm(buf, movRr(8n, 7n));
  const buf_3 = xaAsm(buf_2, movRi(9n, 0n));
  const buf_4 = xaAsm(buf_3, label((pfx + "_cnt")), call("rt_sandbox_tick"));
  const buf_5 = xaAsm(buf_4, movRr(1n, 8n));
  const buf_6 = xaAsm(buf_5, andRi(1n, 7n));
  const buf_7 = xaAsm(buf_6, cmpRi(1n, 1n));
  const buf_8 = xaAsm(buf_7, jcc("ne", (pfx + "_cdone")));
  const buf_9 = xaAsm(buf_8, addRi(9n, 1n));
  const buf_10 = xaAsm(buf_9, cmpRi(9n, maxn));
  const buf_11 = xaAsm(buf_10, jcc("a", "rt_prim_oob"));
  const buf_12 = xaAsm(buf_11, movRm(8n, 8n, 15n));
  const buf_13 = xaAsm(buf_12, jmp((pfx + "_cnt")));
  const buf_14 = xaAsm(buf_13, label((pfx + "_cdone")));
  const buf_15 = xaAsm(buf_14, cmpRi(8n, 7n));
  const buf_16 = xaAsm(buf_15, jcc("ne", "rt_err_pair"));
  const buf_17 = xaAsm(buf_16, movRr(10n, 9n));
  const buf_18 = ((shift > 0n) ? xaAsm(buf_17, shlRi(10n, shift)) : buf_17);
  const buf_19 = xaAsm(buf_18, addRi(10n, 23n));
  const buf_20 = xaAsm(buf_19, andRi(10n, -8n));
  const buf_21 = xaRtProWith(4n, 24n, buf_20);
  const buf_22 = xaAsm(buf_21, movMr(5n, -40n, 7n));
  const buf_23 = xaAsm(buf_22, movMr(5n, -48n, 9n));
  const buf_24 = xaAsm(buf_23, movMr(5n, -56n, 10n));
  const buf_25 = xaAsm(buf_24, movRr(7n, 10n));
  const buf_26 = xaAsm(buf_25, call("rt_alloc"));
  const buf_27 = xaAsm(buf_26, movRr(14n, 0n));
  const buf_28 = xaAsm(buf_27, movRm(2n, 5n, -56n));
  const buf_29 = xaAsm(buf_28, movRr(8n, 14n));
  const buf_30 = xaAsm(buf_29, addRr(8n, 2n));
  const buf_31 = xaAsm(buf_30, shlRi(2n, 8n));
  const buf_32 = xaAsm(buf_31, orRi(2n, subtag));
  const buf_33 = xaAsm(buf_32, movMr(14n, 0n, 2n));
  const buf_34 = xaAsm(buf_33, movRm(1n, 5n, -48n));
  const buf_35 = xaAsm(buf_34, movMr(14n, 8n, 1n));
  const buf_36 = xaAsm(buf_35, cmpRi(1n, 0n));
  const buf_37 = xaAsm(buf_36, jcc("e", (pfx + "_done")));
  const buf_38 = xaAsm(buf_37, movRi(9n, 0n));
  const buf_39 = xaAsm(buf_38, movMr(8n, -8n, 9n));
  const buf_40 = xaAsm(buf_39, leaRm(3n, 14n, 16n));
  const buf_41 = xaAsm(buf_40, movRm(15n, 5n, -40n));
  const buf_42 = xaAsm(buf_41, label((pfx + "_fill")));
  const buf_43 = xaAsm(buf_42, movRr(1n, 15n));
  const buf_44 = xaAsm(buf_43, andRi(1n, 7n));
  const buf_45 = xaAsm(buf_44, cmpRi(1n, 1n));
  const buf_46 = xaAsm(buf_45, jcc("ne", (pfx + "_done")));
  const buf_47 = xaAsm(buf_46, movRm(7n, 15n, 7n));
  const buf_48 = xaAsm(buf_47, call(conv_fn));
  const buf_49 = xaAsm(buf_48, movRi(9n, 0n));
  return xaAsm((al_equal(shift, 2n) ? xaAsm(buf_49, movXr32(3n, 9n, 0n), addRi(3n, 4n)) : xaAsm(buf_49, movXr8(3n, 9n, 0n), addRi(3n, 1n))), movRm(15n, 15n, 15n), jmp((pfx + "_fill")), label((pfx + "_done")), movRr(0n, 14n), addRi(0n, 5n), xaRtEpiOnto);
}

/** Emits bounds-checked element lookup for f32-vec (promoted/boxed to f64), i32-vec (sign-extended fixnum), or u8-vec. */
function xaRtEmitPvecRefOnto(flbl, pfx, subtag, kind, acc) {
  const buf = xaAsm(acc, label(flbl));
  const buf_2 = xaRtEmitPvecChk5Onto(7n, subtag, "rt_prim_oob", buf);
  const buf_3 = xaAsm(buf_2, testRi(6n, 7n));
  const buf_4 = xaAsm(buf_3, jcc("ne", "rt_prim_oob"));
  const buf_5 = xaAsm(buf_4, sarRi(6n, 3n));
  const buf_6 = xaAsm(buf_5, movRm(1n, 7n, 3n));
  const buf_7 = xaRtEmitIdxBoundsR6R1Onto((pfx + "_pos"), buf_6);
  const buf_8 = xaAsm(buf_7, leaRm(8n, 7n, 11n));
  if (al_equal(kind, 0n)) {
    return xaAsm(buf_8, shlRi(6n, 2n), addRr(8n, 6n), movssXm(0n, 8n, 0n), cvtss2sdXx(0n, 0n), jmp("rt_f64_box"));
  } else if (al_equal(kind, 1n)) {
    return xaAsm(buf_8, movsxdRx32(0n, 8n, 6n), shlRi(0n, 3n), ret());
  } else {
    return xaAsm(buf_8, movzxRx8(0n, 8n, 6n), shlRi(0n, 3n), ret());
  }
}

/** Emits both the nursery-in-place FBIP mutator and persistent copy-on-write setter for f32-vec, i32-vec, or u8-vec. */
function xaRtEmitPvecSetOnto(flbl, fbip_lbl, pfx, subtag, shift, conv_fn, acc) {
  const buf = xaAsm(acc, label(fbip_lbl));
  const buf_2 = xaRtEmitPvecChk5Onto(7n, subtag, "rt_prim_oob", buf);
  const buf_3 = xaRtEmitNurseryChkOnto(7n, -5n, flbl, buf_2);
  const buf_4 = xaAsm(buf_3, testRi(6n, 7n));
  const buf_5 = xaAsm(buf_4, jcc("ne", "rt_prim_oob"));
  const buf_6 = xaAsm(buf_5, sarRi(6n, 3n));
  const buf_7 = xaAsm(buf_6, movRm(1n, 7n, 3n));
  const buf_8 = xaRtEmitIdxBoundsR6R1Onto((pfx + "_fpos"), buf_7);
  const buf_9 = xaAsm(buf_8, push(7n));
  const buf_10 = xaAsm(buf_9, push(6n));
  const buf_11 = xaAsm(buf_10, push(3n));
  const buf_12 = xaAsm(buf_11, movRr(7n, 2n));
  const buf_13 = xaAsm(buf_12, call(conv_fn));
  const buf_14 = xaAsm(buf_13, pop(3n));
  const buf_15 = xaAsm(buf_14, pop(6n));
  const buf_16 = xaAsm(buf_15, pop(7n));
  const buf_17 = xaAsm(buf_16, leaRm(8n, 7n, 11n));
  const buf_18 = (al_equal(shift, 2n) ? xaAsm(buf_17, movXr32(8n, 6n, 0n)) : xaAsm(buf_17, movXr8(8n, 6n, 0n)));
  const buf_19 = xaAsm(buf_18, movRr(0n, 7n));
  const buf_20 = xaAsm(buf_19, ret());
  const buf_21 = xaAsm(buf_20, label(flbl));
  const buf_22 = xaRtEmitPvecChk5Onto(7n, subtag, "rt_prim_oob", buf_21);
  const buf_23 = xaAsm(buf_22, testRi(6n, 7n));
  const buf_24 = xaAsm(buf_23, jcc("ne", "rt_prim_oob"));
  const buf_25 = xaAsm(buf_24, sarRi(6n, 3n));
  const buf_26 = xaAsm(buf_25, movRm(1n, 7n, 3n));
  const buf_27 = xaRtEmitIdxBoundsR6R1Onto((pfx + "_cpos"), buf_26);
  const buf_28 = xaAsm(buf_27, push(7n));
  const buf_29 = xaAsm(buf_28, push(6n));
  const buf_30 = xaAsm(buf_29, push(1n));
  const buf_31 = xaAsm(buf_30, movRr(7n, 2n));
  const buf_32 = xaAsm(buf_31, call(conv_fn));
  const buf_33 = xaAsm(buf_32, pop(1n));
  const buf_34 = xaAsm(buf_33, pop(6n));
  const buf_35 = xaAsm(buf_34, pop(7n));
  const buf_36 = xaAsm(buf_35, movRr(8n, 1n));
  const buf_37 = ((shift > 0n) ? xaAsm(buf_36, shlRi(8n, shift)) : buf_36);
  const buf_38 = xaAsm(buf_37, addRi(8n, 23n));
  const buf_39 = xaAsm(buf_38, andRi(8n, -8n));
  const buf_40 = xaRtProWith(4n, 24n, buf_39);
  const buf_41 = xaAsm(buf_40, movMr(5n, -40n, 7n));
  const buf_42 = xaAsm(buf_41, movMr(5n, -48n, 6n));
  const buf_43 = xaAsm(buf_42, movMr(5n, -56n, 0n));
  const buf_44 = xaAsm(buf_43, movMr(5n, -64n, 8n));
  const buf_45 = xaAsm(xaRtEmitSimdFuelOnto(1n, 9n, (pfx + "_fok"), buf_44), movRr(7n, 8n));
  const buf_46 = xaAsm(buf_45, call("rt_alloc"));
  const buf_47 = xaAsm(buf_46, movRm(6n, 5n, -40n));
  const buf_48 = xaAsm(buf_47, subRi(6n, 5n));
  const buf_49 = xaAsm(buf_48, movRr(7n, 0n));
  const buf_50 = xaAsm(buf_49, movRm(1n, 5n, -64n));
  const buf_51 = xaAsm(buf_50, shrRi(1n, 3n));
  const buf_52 = xaAsm(buf_51, repMovsq());
  const buf_53 = xaAsm(buf_52, movRm(6n, 5n, -48n));
  const buf_54 = xaAsm(buf_53, movRm(2n, 5n, -56n));
  const buf_55 = xaAsm(buf_54, leaRm(8n, 0n, 16n));
  return xaAsm((al_equal(shift, 2n) ? xaAsm(buf_55, movXr32(8n, 6n, 2n)) : xaAsm(buf_55, movXr8(8n, 6n, 2n))), addRi(0n, 5n), xaRtEpiOnto);
}

/** Emits one 8-wide 32-bit AVX2 load-add-store step (f32 or i32) at byte offset off. */
function xaRtEmitPvecAdd32StepOnto(y0, y1, off, yload, yop, ystore, acc) {
  const __th_1 = acc;
  const __th_2 = xaOp3(yload, y0, 7n, off, __th_1);
  const __th_3 = xaOp3(yload, y1, 6n, off, __th_2);
  const __th_4 = xaOp3(yop, y0, y0, y1, __th_3);
  return xaOp3(ystore, 9n, off, y0, __th_4);
}

/** Emits the AVX2 64B/32B loop plus scalar 4B tail for element-wise f32-vec-add or wrapping i32-vec-add. */
function xaRtEmitPvecAdd32CoreOnto(pfx, yload, yop, ystore, is_f32, is_kern, acc) {
  const buf = xaAsm(acc, cmpRi(10n, 32n));
  const buf_2 = xaAsm(buf, jcc("b", (pfx + "_tail")));
  const buf_3 = xaAsm(buf_2, movRrip(2n, "rt_has_avx2_fma"));
  const buf_4 = xaAsm(buf_3, cmpRi(2n, 0n));
  const buf_5 = xaAsm(buf_4, jcc("e", (pfx + "_tail")));
  const buf_6 = xaAsm(buf_5, andRi(10n, -64n));
  const buf_7 = xaAsm(buf_6, movRr(11n, 9n));
  const buf_8 = xaAsm(buf_7, addRr(11n, 10n));
  const buf_9 = xaAsm(buf_8, label((pfx + "_avx64")));
  const buf_10 = xaAsm(buf_9, cmpRr(9n, 11n));
  const buf_11 = xaAsm(buf_10, jcc("ae", (pfx + "_avx32")));
  const buf_12 = xaRtEmitPvecAdd32StepOnto(0n, 1n, 0n, yload, yop, ystore, buf_11);
  const buf_13 = xaRtEmitPvecAdd32StepOnto(2n, 3n, 32n, yload, yop, ystore, buf_12);
  const buf_14 = xaAsm(buf_13, addRi(7n, 64n));
  const buf_15 = xaAsm(buf_14, addRi(6n, 64n));
  const buf_16 = xaAsm(buf_15, addRi(9n, 64n));
  const buf_17 = xaAsm(buf_16, jmp((pfx + "_avx64")));
  const buf_18 = xaAsm(buf_17, label((pfx + "_avx32")));
  const buf_19 = xaAsm(buf_18, leaRm(10n, 9n, 32n));
  const buf_20 = xaAsm(buf_19, cmpRr(10n, 8n));
  const buf_21 = xaAsm(buf_20, jcc("a", (pfx + "_avxdone")));
  const buf_22 = xaRtEmitPvecAdd32StepOnto(0n, 1n, 0n, yload, yop, ystore, buf_21);
  const buf_23 = xaAsm(buf_22, addRi(7n, 32n));
  const buf_24 = xaAsm(buf_23, addRi(6n, 32n));
  const buf_25 = xaAsm(buf_24, addRi(9n, 32n));
  const buf_26 = xaAsm(buf_25, jmp((pfx + "_avx32")));
  const buf_27 = xaAsm(buf_26, label((pfx + "_avxdone")));
  const buf_28 = xaAsm(buf_27, vzeroupper());
  const buf_29 = xaAsm(buf_28, label((pfx + "_tail")));
  const buf_30 = xaAsm(buf_29, cmpRr(9n, 8n));
  const buf_31 = xaAsm(buf_30, jcc("ae", (pfx + "_done")));
  const buf_32 = (al_truthy(is_f32) ? xaAsm(buf_31, movssXm(0n, 7n, 0n), movssXm(1n, 6n, 0n), addssXx(0n, 1n), movssMx(9n, 0n, 0n)) : xaAsm(buf_31, movRi(1n, 0n), movsxdRx32(0n, 7n, 1n), movsxdRx32(2n, 6n, 1n), addRr(0n, 2n), movXr32(9n, 1n, 0n)));
  const buf_33 = xaAsm(buf_32, addRi(7n, 4n));
  const buf_34 = xaAsm(buf_33, addRi(6n, 4n));
  const buf_35 = xaAsm(buf_34, addRi(9n, 4n));
  const buf_36 = xaAsm(buf_35, jmp((pfx + "_tail")));
  const buf_37 = xaAsm(buf_36, label((pfx + "_done")));
  if (al_truthy(is_kern)) {
    return xaAsm(buf_37, ret());
  } else {
    return xaAsm(buf_37, movRr(0n, 14n), addRi(0n, 5n), xaRtEpiOnto);
  }
}

/** Emits validated element-wise f32-vec-add or i32-vec-add with 128 KiB 4-way parallel dispatch and length-mismatch trap. */
function xaRtEmitPvecAdd32Onto(flbl, pfx, subtag, yload, yop, ystore, is_f32, acc) {
  return xaAsm(acc, label(flbl), xaRtEmitPvecChk5Onto(7n, subtag, "rt_prim_oob"), xaRtEmitPvecChk5Onto(6n, subtag, "rt_prim_oob"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", (pfx + "_lenerr")), xaRtEmitSimdFuelOnto(8n, 11n, (pfx + "_fok")), movRr(10n, 8n), shlRi(10n, 2n), addRi(10n, 23n), andRi(10n, -8n), xaRtProWith(5n, 64n), movMr(5n, -40n, 7n), movMr(5n, -48n, 6n), movMr(5n, -56n, 8n), movMr(5n, -64n, 10n), movRr(7n, 10n), call("rt_alloc"), movRr(14n, 0n), movRm(2n, 5n, -64n), movRr(11n, 14n), addRr(11n, 2n), shlRi(2n, 8n), orRi(2n, subtag), movMr(14n, 0n, 2n), movRm(1n, 5n, -56n), movMr(14n, 8n, 1n), cmpRi(1n, 0n), jcc("e", (pfx + "_done")), movRi(2n, 0n), movMr(11n, -8n, 2n), movRm(7n, 5n, -40n), leaRm(7n, 7n, 11n), movRm(6n, 5n, -48n), leaRm(6n, 6n, 11n), leaRm(9n, 14n, 16n), movRr(10n, 1n), shlRi(10n, 2n), cmpRi(10n, 131072n), jcc("b", (pfx + "_seq")), movMr(5n, -112n, 7n), movMr(5n, -104n, 6n), movMr(5n, -96n, 9n), movMr(5n, -88n, 10n), xaRtEmitParCall4Onto((pfx + "_parkern"), (pfx + "_done"), -112n), movRm(7n, 5n, -112n), movRm(6n, 5n, -104n), movRm(9n, 5n, -96n), movRm(10n, 5n, -88n), label((pfx + "_seq")), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitPvecAdd32CoreOnto(pfx, yload, yop, ystore, is_f32, null), xaRtEmitPvecAdd32ParkernOnto(pfx, yload, yop, ystore, is_f32), xaOp1("label", (pfx + "_lenerr")), xaOp2("lea-rip", 7n, (al_truthy(is_f32) ? "rt_msg_f32add_len" : "rt_msg_i32add_len")), xaOp1("jmp", "rt_fatal"));
}

/** Emits the 4-way parallel chunk worker kernel for element-wise 32-bit vector addition. */
function xaRtEmitPvecAdd32ParkernOnto(pfx, yload, yop, ystore, is_f32, acc) {
  const kpfx = (pfx + "k");
  return xaAsm(acc, label((pfx + "_parkern")), xaRtEmitParChunkBoundsOnto((kpfx + "_last"), (kpfx + "_go"), 24n), movRr(1n, 7n), movRm(7n, 1n, 0n), addRr(7n, 8n), movRm(6n, 1n, 8n), addRr(6n, 8n), movRm(9n, 1n, 16n), addRr(9n, 8n), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitPvecAdd32CoreOnto(kpfx, yload, yop, ystore, is_f32, true));
}

/** Emits one 8-wide f32 AVX2 scale step multiplying [rdi+off] by broadcast ymm1 into [r9+off]. */
function xaRtEmitF32scAvxStepOnto(yreg, off, acc) {
  return xaAsm(acc, vmovupsYm(yreg, 7n, off), vmulpsYyy(yreg, yreg, 1n), vmovupsMy(9n, off, yreg));
}

/** Emits the AVX2 64B/32B and scalar SSE tail loops for scaling an f32-vec by a float32 scalar. */
function xaRtEmitF32vecScaleCoreOnto(pfx, sbase, sdisp, is_kern, acc) {
  const buf = xaAsm(acc, cmpRi(10n, 32n));
  const buf_2 = xaAsm(buf, jcc("b", (pfx + "_sse")));
  const buf_3 = xaAsm(buf_2, movRrip(2n, "rt_has_avx2_fma"));
  const buf_4 = xaAsm(buf_3, cmpRi(2n, 0n));
  const buf_5 = xaAsm(buf_4, jcc("e", (pfx + "_sse")));
  const buf_6 = xaAsm(buf_5, vbroadcastssYm(1n, sbase, sdisp));
  const buf_7 = xaAsm(buf_6, andRi(10n, -64n));
  const buf_8 = xaAsm(buf_7, movRr(11n, 9n));
  const buf_9 = xaAsm(buf_8, addRr(11n, 10n));
  const buf_10 = xaAsm(buf_9, label((pfx + "_avx64")));
  const buf_11 = xaAsm(buf_10, cmpRr(9n, 11n));
  const buf_12 = xaAsm(buf_11, jcc("ae", (pfx + "_avx32")));
  const buf_13 = xaRtEmitF32scAvxStepOnto(0n, 0n, buf_12);
  const buf_14 = xaRtEmitF32scAvxStepOnto(2n, 32n, buf_13);
  const buf_15 = xaAsm(buf_14, addRi(7n, 64n));
  const buf_16 = xaAsm(buf_15, addRi(9n, 64n));
  const buf_17 = xaAsm(buf_16, jmp((pfx + "_avx64")));
  const buf_18 = xaAsm(buf_17, label((pfx + "_avx32")));
  const buf_19 = xaAsm(buf_18, leaRm(10n, 9n, 32n));
  const buf_20 = xaAsm(buf_19, cmpRr(10n, 8n));
  const buf_21 = xaAsm(buf_20, jcc("a", (pfx + "_avxdone")));
  const buf_22 = xaRtEmitF32scAvxStepOnto(0n, 0n, buf_21);
  const buf_23 = xaAsm(buf_22, addRi(7n, 32n));
  const buf_24 = xaAsm(buf_23, addRi(9n, 32n));
  const buf_25 = xaAsm(buf_24, jmp((pfx + "_avx32")));
  const buf_26 = xaAsm(buf_25, label((pfx + "_avxdone")));
  const buf_27 = xaAsm(buf_26, vzeroupper());
  const buf_28 = xaAsm(buf_27, label((pfx + "_sse")));
  const buf_29 = xaAsm(buf_28, movssXm(1n, sbase, sdisp));
  const buf_30 = xaAsm(buf_29, label((pfx + "_tail")));
  const buf_31 = xaAsm(buf_30, cmpRr(9n, 8n));
  const buf_32 = xaAsm(buf_31, jcc("ae", (pfx + "_done")));
  const buf_33 = xaAsm(buf_32, movssXm(0n, 7n, 0n));
  const buf_34 = xaAsm(buf_33, mulssXx(0n, 1n));
  const buf_35 = xaAsm(buf_34, movssMx(9n, 0n, 0n));
  const buf_36 = xaAsm(buf_35, addRi(7n, 4n));
  const buf_37 = xaAsm(buf_36, addRi(9n, 4n));
  const buf_38 = xaAsm(buf_37, jmp((pfx + "_tail")));
  const buf_39 = xaAsm(buf_38, label((pfx + "_done")));
  if (al_truthy(is_kern)) {
    return xaAsm(buf_39, ret());
  } else {
    return xaAsm(buf_39, movRr(0n, 14n), addRi(0n, 5n), xaRtEpiOnto);
  }
}

/** Emits rt_b_f32_vec_scale with f32 scalar conversion, fuel charging, and 128 KiB 4-way parallel dispatch. */
function xaRtEmitF32vecScaleOnto(acc) {
  return xaAsm(acc, label("rt_b_f32_vec_scale"), xaRtEmitPvecChk5Onto(7n, 88n, "rt_prim_oob"), push(7n), push(3n), movRr(7n, 6n), call("rt_val_to_f32_bits"), pop(3n), pop(7n), movRm(8n, 7n, 3n), movRr(9n, 8n), shlRi(9n, 2n), addRi(9n, 23n), andRi(9n, -8n), xaRtProWith(4n, 56n), movMr(5n, -40n, 7n), movMr(5n, -48n, 8n), movMr(5n, -56n, 9n), movMr(5n, -64n, 0n), xaRtEmitSimdFuelOnto(8n, 10n, "rt_f32sc_fok"), movRr(7n, 9n), call("rt_alloc"), movRr(14n, 0n), movRm(2n, 5n, -56n), movRr(11n, 14n), addRr(11n, 2n), shlRi(2n, 8n), orRi(2n, 88n), movMr(14n, 0n, 2n), movRm(1n, 5n, -48n), movMr(14n, 8n, 1n), cmpRi(1n, 0n), jcc("e", "rt_f32sc_done"), movRi(2n, 0n), movMr(11n, -8n, 2n), movRm(7n, 5n, -40n), leaRm(7n, 7n, 11n), leaRm(9n, 14n, 16n), movRr(10n, 1n), shlRi(10n, 2n), cmpRi(10n, 131072n), jcc("b", "rt_f32sc_seq"), movMr(5n, -96n, 7n), movMr(5n, -88n, 9n), movMr(5n, -80n, 10n), movRm(2n, 5n, -64n), movMr(5n, -72n, 2n), xaRtEmitParCall4Onto("rt_f32sc_parkern", "rt_f32sc_done", -96n), movRm(7n, 5n, -96n), movRm(9n, 5n, -88n), movRm(10n, 5n, -80n), label("rt_f32sc_seq"), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF32vecScaleCoreOnto("rt_f32sc", 5n, -64n, null), xaRtEmitF32vecScaleParkernOnto);
}

/** Emits the 4-way parallel chunk worker kernel for rt_b_f32_vec_scale. */
function xaRtEmitF32vecScaleParkernOnto(acc) {
  return xaAsm(acc, label("rt_f32sc_parkern"), xaRtEmitParChunkBoundsOnto("rt_f32sck_last", "rt_f32sck_go", 16n), leaRm(1n, 7n, 24n), movRm(9n, 7n, 8n), addRr(9n, 8n), movRm(7n, 7n, 0n), addRr(7n, 8n), movRr(8n, 9n), addRr(8n, 10n), xaRtEmitF32vecScaleCoreOnto("rt_f32sck", 1n, 0n, true));
}

/** Spills ymm0's 4 widened f64 lanes onto the stack, executes vzeroupper, and sums them sequentially into xmm0. */
function xaRtEmitYmm0F64HsumOnto(pfx, tail_lbl, acc) {
  return xaAsm(acc, label((pfx + "_hsum")), subRi(4n, 32n), vmovupdMy(4n, 0n, 0n), vzeroupper(), xorRr(0n, 0n), movqXr(0n, 0n), movRr(11n, 4n), leaRm(10n, 4n, 32n), label((pfx + "_hloop")), cmpRr(11n, 10n), jcc("ae", (pfx + "_hdone")), movsdXm(4n, 11n, 0n), addsdXx(0n, 4n), addRi(11n, 8n), jmp((pfx + "_hloop")), label((pfx + "_hdone")), addRi(4n, 32n), jmp(tail_lbl));
}

/** Widens 4 f32 elements from each input to f64 (vcvtps2pd) and accumulates via vfmadd231pd for exact double precision. */
function xaRtEmitF32dotAvxStepOnto(accreg, off, acc) {
  return xaAsm(acc, vcvtps2pdYm(4n, 7n, off), vcvtps2pdYm(5n, 6n, off), vfmadd231pdYyy(accreg, 4n, 5n));
}

/** Emits the widened-to-f64 AVX2+FMA and scalar SSE dot-product loops for packed f32-vec. */
function xaRtEmitF32vecDotCoreOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, cmpRi(8n, 32n));
  const buf_2 = xaAsm(buf, jcc("b", (pfx + "_sse")));
  const buf_3 = xaAsm(buf_2, movRrip(0n, "rt_has_avx2_fma"));
  const buf_4 = xaAsm(buf_3, cmpRi(0n, 0n));
  const buf_5 = xaAsm(buf_4, jcc("e", (pfx + "_sse")));
  const buf_6 = xaRtEmitYmmZero4Onto(buf_5);
  const buf_7 = xaAsm(buf_6, movRr(10n, 8n));
  const buf_8 = xaAsm(buf_7, andRi(10n, -64n));
  const buf_9 = xaAsm(buf_8, movRr(11n, 7n));
  const buf_10 = xaAsm(buf_9, addRr(11n, 10n));
  const buf_11 = xaAsm(buf_10, label((pfx + "_avx128")));
  const buf_12 = xaAsm(buf_11, cmpRr(7n, 11n));
  const buf_13 = xaAsm(buf_12, jcc("ae", (pfx + "_red4")));
  const buf_14 = xaRtEmitF32dotAvxStepOnto(0n, 0n, buf_13);
  const buf_15 = xaRtEmitF32dotAvxStepOnto(1n, 16n, buf_14);
  const buf_16 = xaRtEmitF32dotAvxStepOnto(2n, 32n, buf_15);
  const buf_17 = xaRtEmitF32dotAvxStepOnto(3n, 48n, buf_16);
  const buf_18 = xaAsm(buf_17, addRi(7n, 64n));
  const buf_19 = xaAsm(buf_18, addRi(6n, 64n));
  const buf_20 = xaAsm(buf_19, jmp((pfx + "_avx128")));
  const buf_21 = xaAsm(buf_20, label((pfx + "_red4")));
  const buf_22 = xaAsm(buf_21, vaddpdYyy(0n, 0n, 1n));
  const buf_23 = xaAsm(buf_22, vaddpdYyy(2n, 2n, 3n));
  const buf_24 = xaAsm(buf_23, vaddpdYyy(0n, 0n, 2n));
  const buf_25 = xaAsm(buf_24, label((pfx + "_avx32")));
  const buf_26 = xaAsm(buf_25, leaRm(10n, 7n, 16n));
  const buf_27 = xaAsm(buf_26, cmpRr(10n, 9n));
  const buf_28 = xaAsm(buf_27, jcc("a", (pfx + "_hsum")));
  const buf_29 = xaRtEmitF32dotAvxStepOnto(0n, 0n, buf_28);
  const buf_30 = xaAsm(buf_29, addRi(7n, 16n));
  const buf_31 = xaAsm(buf_30, addRi(6n, 16n));
  const buf_32 = xaAsm(buf_31, jmp((pfx + "_avx32")));
  const buf_33 = xaRtEmitYmm0F64HsumOnto(pfx, (pfx + "_tail"), buf_32);
  const buf_34 = xaAsm(buf_33, label((pfx + "_sse")));
  const buf_35 = xaAsm(buf_34, xorRr(0n, 0n));
  const buf_36 = xaAsm(buf_35, movqXr(0n, 0n));
  const buf_37 = xaAsm(buf_36, label((pfx + "_tail")));
  const buf_38 = xaAsm(buf_37, cmpRr(7n, 9n));
  const buf_39 = xaAsm(buf_38, jcc("ae", (pfx + "_box")));
  const buf_40 = xaAsm(buf_39, movssXm(4n, 7n, 0n));
  const buf_41 = xaAsm(buf_40, cvtss2sdXx(4n, 4n));
  const buf_42 = xaAsm(buf_41, movssXm(5n, 6n, 0n));
  const buf_43 = xaAsm(buf_42, cvtss2sdXx(5n, 5n));
  const buf_44 = xaAsm(buf_43, mulsdXx(4n, 5n));
  const buf_45 = xaAsm(buf_44, addsdXx(0n, 4n));
  const buf_46 = xaAsm(buf_45, addRi(7n, 4n));
  const buf_47 = xaAsm(buf_46, addRi(6n, 4n));
  const buf_48 = xaAsm(buf_47, jmp((pfx + "_tail")));
  const buf_49 = xaAsm(buf_48, label((pfx + "_box")));
  if (al_truthy(is_kern)) {
    const buf2 = xaAsm(buf_49, movsdMx(1n, 0n, 0n));
    return xaAsm(buf2, ret());
  } else {
    return xaAsm(buf_49, jmp("rt_f64_box"));
  }
}

/** Emits rt_b_f32_vec_dot with length checks, fuel, deterministic 4-way parallel reduction (>=128 KiB), and worker kernel. */
function xaRtEmitF32vecDotOnto(acc) {
  return xaAsm(acc, label("rt_b_f32_vec_dot"), xaRtEmitPvecChk5Onto(7n, 88n, "rt_prim_oob"), xaRtEmitPvecChk5Onto(6n, 88n, "rt_prim_oob"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_prim_oob"), xaRtEmitSimdFuelOnto(8n, 10n, "rt_f32d_fok"), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), shlRi(8n, 2n), cmpRi(8n, 131072n), jcc("ae", "rt_f32d_par"), movRr(9n, 7n), addRr(9n, 8n), xaRtEmitF32vecDotCoreOnto("rt_f32d", null), label("rt_f32d_par"), xaRtEmitParRun4DetOnto("rt_f32d_parkern", "rt_f32d_pfb", "rt_f32d_pdone"), xaRtEmitParFpCombine4Onto(true), label("rt_f32d_parkern"), xaRtEmitParRedSetupOnto(true, null, "rt_f32dk_last", "rt_f32dk_go"), xaRtEmitF32vecDotCoreOnto("rt_f32dk", true));
}

/** Widens 4 f32 elements to f64 (vcvtps2pd) and adds them into a YMM double-precision accumulator. */
function xaRtEmitF32sumAvxStepOnto(accreg, off, acc) {
  const buf = xaAsm(acc, vcvtps2pdYm(4n, 7n, off));
  return xaAsm(buf, vaddpdYyy(accreg, accreg, 4n));
}

/** Emits the widened-to-f64 AVX2 and scalar SSE summation loops for packed f32-vec. */
function xaRtEmitF32vecSumCoreOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, cmpRi(8n, 32n));
  const buf_2 = xaAsm(buf, jcc("b", (pfx + "_sse")));
  const buf_3 = xaAsm(buf_2, movRrip(0n, "rt_has_avx2_fma"));
  const buf_4 = xaAsm(buf_3, cmpRi(0n, 0n));
  const buf_5 = xaAsm(buf_4, jcc("e", (pfx + "_sse")));
  const buf_6 = xaRtEmitYmmZero4Onto(buf_5);
  const buf_7 = xaAsm(buf_6, movRr(10n, 8n));
  const buf_8 = xaAsm(buf_7, andRi(10n, -64n));
  const buf_9 = xaAsm(buf_8, movRr(11n, 7n));
  const buf_10 = xaAsm(buf_9, addRr(11n, 10n));
  const buf_11 = xaAsm(buf_10, label((pfx + "_avx128")));
  const buf_12 = xaAsm(buf_11, cmpRr(7n, 11n));
  const buf_13 = xaAsm(buf_12, jcc("ae", (pfx + "_red4")));
  const buf_14 = xaRtEmitF32sumAvxStepOnto(0n, 0n, buf_13);
  const buf_15 = xaRtEmitF32sumAvxStepOnto(1n, 16n, buf_14);
  const buf_16 = xaRtEmitF32sumAvxStepOnto(2n, 32n, buf_15);
  const buf_17 = xaRtEmitF32sumAvxStepOnto(3n, 48n, buf_16);
  const buf_18 = xaAsm(buf_17, addRi(7n, 64n));
  const buf_19 = xaAsm(buf_18, jmp((pfx + "_avx128")));
  const buf_20 = xaAsm(buf_19, label((pfx + "_red4")));
  const buf_21 = xaAsm(buf_20, vaddpdYyy(0n, 0n, 1n));
  const buf_22 = xaAsm(buf_21, vaddpdYyy(2n, 2n, 3n));
  const buf_23 = xaAsm(buf_22, vaddpdYyy(0n, 0n, 2n));
  const buf_24 = xaAsm(buf_23, label((pfx + "_avx32")));
  const buf_25 = xaAsm(buf_24, leaRm(10n, 7n, 16n));
  const buf_26 = xaAsm(buf_25, cmpRr(10n, 9n));
  const buf_27 = xaAsm(buf_26, jcc("a", (pfx + "_hsum")));
  const buf_28 = xaRtEmitF32sumAvxStepOnto(0n, 0n, buf_27);
  const buf_29 = xaAsm(buf_28, addRi(7n, 16n));
  const buf_30 = xaAsm(buf_29, jmp((pfx + "_avx32")));
  const buf_31 = xaRtEmitYmm0F64HsumOnto(pfx, (pfx + "_tail"), buf_30);
  const buf_32 = xaAsm(buf_31, label((pfx + "_sse")));
  const buf_33 = xaAsm(buf_32, xorRr(0n, 0n));
  const buf_34 = xaAsm(buf_33, movqXr(0n, 0n));
  const buf_35 = xaAsm(buf_34, label((pfx + "_tail")));
  const buf_36 = xaAsm(buf_35, cmpRr(7n, 9n));
  const buf_37 = xaAsm(buf_36, jcc("ae", (pfx + "_box")));
  const buf_38 = xaAsm(buf_37, movssXm(4n, 7n, 0n));
  const buf_39 = xaAsm(buf_38, cvtss2sdXx(4n, 4n));
  const buf_40 = xaAsm(buf_39, addsdXx(0n, 4n));
  const buf_41 = xaAsm(buf_40, addRi(7n, 4n));
  const buf_42 = xaAsm(buf_41, jmp((pfx + "_tail")));
  const buf_43 = xaAsm(buf_42, label((pfx + "_box")));
  if (al_truthy(is_kern)) {
    const buf2 = xaAsm(buf_43, movsdMx(1n, 0n, 0n));
    return xaAsm(buf2, ret());
  } else {
    return xaAsm(buf_43, jmp("rt_f64_box"));
  }
}

/** Emits rt_b_f32_vec_sum with fuel charging, deterministic 4-way parallel reduction (>=128 KiB), and worker kernel. */
function xaRtEmitF32vecSumOnto(acc) {
  return xaAsm(acc, label("rt_b_f32_vec_sum"), xaRtEmitPvecChk5Onto(7n, 88n, "rt_prim_oob"), movRm(8n, 7n, 3n), xaRtEmitSimdFuelOnto(8n, 10n, "rt_f32s_fok"), leaRm(7n, 7n, 11n), shlRi(8n, 2n), cmpRi(8n, 131072n), jcc("ae", "rt_f32s_par"), movRr(9n, 7n), addRr(9n, 8n), xaRtEmitF32vecSumCoreOnto("rt_f32s", null), label("rt_f32s_par"), xaRtEmitParRun4DetOnto("rt_f32s_parkern", "rt_f32s_pfb", "rt_f32s_pdone"), xaRtEmitParFpCombine4Onto(true), label("rt_f32s_parkern"), xaRtEmitParRedSetupOnto(null, null, "rt_f32sk_last", "rt_f32sk_go"), xaRtEmitF32vecSumCoreOnto("rt_f32sk", true));
}

/** Emits an exact signed 128-bit (rax:r11) multiply-accumulate loop for i32-vec-dot so large dot products never overflow. */
function xaRtEmitI32vecDotCoreOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, xorRr(0n, 0n));
  const buf_2 = xaAsm(buf, xorRr(11n, 11n));
  const buf_3 = xaAsm(buf_2, movRi(1n, 0n));
  const buf_4 = xaAsm(buf_3, label((pfx + "_tloop")));
  const buf_5 = xaAsm(buf_4, cmpRr(7n, 9n));
  const buf_6 = xaAsm(buf_5, jcc("ae", (pfx + "_done")));
  const buf_7 = xaAsm(buf_6, movsxdRx32(2n, 7n, 1n));
  const buf_8 = xaAsm(buf_7, movsxdRx32(10n, 6n, 1n));
  const buf_9 = xaAsm(buf_8, imulRr(2n, 10n));
  const buf_10 = xaAsm(buf_9, movRr(10n, 2n));
  const buf_11 = xaAsm(buf_10, sarRi(10n, 63n));
  const buf_12 = xaAsm(buf_11, addRr(0n, 2n));
  const buf_13 = xaAsm(buf_12, adcRr(11n, 10n));
  const buf_14 = xaAsm(buf_13, addRi(7n, 4n));
  const buf_15 = xaAsm(buf_14, addRi(6n, 4n));
  const buf_16 = xaAsm(buf_15, jmp((pfx + "_tloop")));
  if (al_truthy(is_kern)) {
    return xaAsm(buf_16, label((pfx + "_done")), pop(1n), movMr(1n, 0n, 0n), movMr(1n, 8n, 11n), ret());
  } else {
    return buf_16;
  }
}

/** Emits the 4-way parallel dispatcher, 128-bit partial-sum combiner, and worker kernel for i32-vec-dot. */
function xaRtEmitI32vecDotParOnto(acc) {
  return xaAsm(acc, label("rt_i32d_par"), xaRtProWith(3n, 96n), movMr(5n, -128n, 7n), movMr(5n, -120n, 6n), movMr(5n, -112n, 8n), xaRtEmitParCall4Onto("rt_i32d_parkern", "rt_i32d_pdone", -128n), xorRr(14n, 14n), leaRm(15n, 5n, -128n), label("rt_i32d_pfb"), movRr(7n, 15n), movRr(6n, 14n), movRi(2n, 4n), call("rt_i32d_parkern"), addRi(14n, 1n), cmpRi(14n, 4n), jcc("b", "rt_i32d_pfb"), label("rt_i32d_pdone"), movRm(0n, 5n, -96n), movRm(11n, 5n, -88n), movRm(2n, 5n, -80n), movRm(10n, 5n, -72n), addRr(0n, 2n), adcRr(11n, 10n), movRm(2n, 5n, -64n), movRm(10n, 5n, -56n), addRr(0n, 2n), adcRr(11n, 10n), movRm(2n, 5n, -48n), movRm(10n, 5n, -40n), addRr(0n, 2n), adcRr(11n, 10n), xaRtEmitFrameTeardownOnto, jmp("rt_i32d_done"), label("rt_i32d_parkern"), xaRtEmitParChunkBoundsOnto("rt_i32dk_last", "rt_i32dk_go", 16n), leaRm(1n, 7n, 32n), shlRi(6n, 4n), addRr(1n, 6n), push(1n), movRm(6n, 7n, 8n), addRr(6n, 8n), movRm(7n, 7n, 0n), addRr(9n, 7n), addRr(7n, 8n), xaRtEmitI32vecDotCoreOnto("rt_i32dk", true));
}

/** Emits rt_b_i32_vec_dot returning a fixnum/i64 or exact 2..4-limb BigInt when the 128-bit accumulator exceeds i64. */
function xaRtEmitI32vecDotOnto(acc) {
  return xaAsm(acc, label("rt_b_i32_vec_dot"), xaRtEmitPvecChk5Onto(7n, 184n, "rt_prim_oob"), xaRtEmitPvecChk5Onto(6n, 184n, "rt_prim_oob"), movRm(8n, 7n, 3n), movRm(9n, 6n, 3n), cmpRr(8n, 9n), jcc("ne", "rt_prim_oob"), xaRtEmitSimdFuelOnto(8n, 10n, "rt_i32d_fok"), leaRm(7n, 7n, 11n), leaRm(6n, 6n, 11n), shlRi(8n, 2n), cmpRi(8n, 131072n), jcc("ae", "rt_i32d_par"), movRr(9n, 7n), addRr(9n, 8n), xaRtEmitI32vecDotCoreOnto("rt_i32d", null), label("rt_i32d_done"), movRr(2n, 0n), sarRi(2n, 63n), cmpRr(2n, 11n), jcc("ne", "rt_i32d_big"), movRr(7n, 0n), jmp("rt_i64_to_val"), label("rt_i32d_big"), xaRtProWith(3n, 16n), movRi(6n, 1n), cmpRi(11n, 0n), jcc("ge", "rt_i32d_mag"), notR(11n), notR(0n), movRi(2n, 0n), addRi(0n, 1n), adcRr(11n, 2n), movRi(6n, -1n), label("rt_i32d_mag"), movMr(5n, -40n, 0n), movMr(5n, -48n, 11n), movRi(7n, 2n), cmpRi(11n, 0n), jcc("e", "rt_i32d_nl"), movRi(7n, 3n), shrRi(11n, 32n), cmpRi(11n, 0n), jcc("e", "rt_i32d_nl"), movRi(7n, 4n), label("rt_i32d_nl"), call("rt_alloc_big"), leaRm(8n, 0n, 18n), movRm(1n, 5n, -40n), movRm(10n, 5n, -48n), movRi(2n, 0n), movXr32(8n, 2n, 1n), shrRi(1n, 32n), movRi(2n, 1n), movXr32(8n, 2n, 1n), cmpRi(10n, 0n), jcc("e", "rt_i32d_ret"), movRi(2n, 2n), movXr32(8n, 2n, 10n), shrRi(10n, 32n), cmpRi(10n, 0n), jcc("e", "rt_i32d_ret"), movRi(2n, 3n), movXr32(8n, 2n, 10n), label("rt_i32d_ret"), xaRtEpiOnto, xaRtEmitI32vecDotParOnto);
}

/** Emits the 4x-unrolled sign-extending i64 accumulator loop for i32-vec-sum. */
function xaRtEmitI32vecSumCoreOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, xorRr(9n, 9n));
  const buf_2 = xaAsm(buf, movRi(1n, 0n));
  const buf_3 = xaAsm(buf_2, movRi(2n, 1n));
  const buf_4 = xaAsm(buf_3, movRi(10n, 2n));
  const buf_5 = xaAsm(buf_4, movRi(11n, 3n));
  const buf_6 = xaAsm(buf_5, label((pfx + "_loop4")));
  const buf_7 = xaAsm(buf_6, cmpRi(8n, 4n));
  const buf_8 = xaAsm(buf_7, jcc("b", (pfx + "_tail")));
  const buf_9 = xaAsm(buf_8, movsxdRx32(0n, 7n, 1n));
  const buf_10 = xaAsm(buf_9, addRr(9n, 0n));
  const buf_11 = xaAsm(buf_10, movsxdRx32(0n, 7n, 2n));
  const buf_12 = xaAsm(buf_11, addRr(9n, 0n));
  const buf_13 = xaAsm(buf_12, movsxdRx32(0n, 7n, 10n));
  const buf_14 = xaAsm(buf_13, addRr(9n, 0n));
  const buf_15 = xaAsm(buf_14, movsxdRx32(0n, 7n, 11n));
  const buf_16 = xaAsm(buf_15, addRr(9n, 0n));
  const buf_17 = xaAsm(buf_16, addRi(7n, 16n));
  const buf_18 = xaAsm(buf_17, subRi(8n, 4n));
  const buf_19 = xaAsm(buf_18, jmp((pfx + "_loop4")));
  const buf_20 = xaAsm(buf_19, label((pfx + "_tail")));
  const buf_21 = xaAsm(buf_20, cmpRi(8n, 0n));
  const buf_22 = xaAsm(buf_21, jcc("e", (pfx + "_done")));
  const buf_23 = xaAsm(buf_22, movsxdRx32(0n, 7n, 1n));
  const buf_24 = xaAsm(buf_23, addRr(9n, 0n));
  const buf_25 = xaAsm(buf_24, addRi(7n, 4n));
  const buf_26 = xaAsm(buf_25, subRi(8n, 1n));
  const buf_27 = xaAsm(buf_26, jmp((pfx + "_tail")));
  const buf_28 = xaAsm(buf_27, label((pfx + "_done")));
  if (al_truthy(is_kern)) {
    return xaAsm(buf_28, pop(1n), movMr(1n, 0n, 9n), ret());
  } else {
    const buf2 = xaAsm(buf_28, movRr(7n, 9n));
    return xaAsm(buf2, jmp("rt_i64_to_val"));
  }
}

/** Emits rt_b_i32_vec_sum with fuel charging and 4-way parallel reduction above 32,768 elements. */
function xaRtEmitI32vecSumOnto(acc) {
  return xaAsm(acc, label("rt_b_i32_vec_sum"), xaRtEmitPvecChk5Onto(7n, 184n, "rt_prim_oob"), movRm(8n, 7n, 3n), xaRtEmitSimdFuelOnto(8n, 10n, "rt_i32s_fok"), leaRm(7n, 7n, 11n), cmpRi(8n, 32768n), jcc("ae", "rt_i32s_par"), xaRtEmitI32vecSumCoreOnto("rt_i32s", null), label("rt_i32s_par"), shlRi(8n, 2n), xaRtEmitParRun4DetOnto("rt_i32s_parkern", "rt_i32s_pfb", "rt_i32s_pdone"), xaRtEmitParIntCombine4Onto(true), label("rt_i32s_parkern"), xaRtEmitParRedSetupOnto(null, true, "rt_i32sk_last", "rt_i32sk_go"), shrRi(8n, 2n), xaRtEmitI32vecSumCoreOnto("rt_i32sk", true));
}

/** Emits AVX2 32-byte-stride (vpcmpeqb/vpmovmskb) and scalar byte search rt_b_u8_vec_find returning index or -1. */
function xaRtEmitU8vecFindOnto(acc) {
  return xaAsm(acc, label("rt_b_u8_vec_find"), xaRtEmitPvecChk5Onto(7n, 248n, "rt_prim_oob"), push(7n), push(2n), push(3n), movRr(7n, 6n), call("rt_val_to_u8"), pop(3n), pop(2n), pop(7n), movRr(11n, 0n), testRi(2n, 7n), jcc("ne", "rt_prim_oob"), sarRi(2n, 3n), movRm(8n, 7n, 3n), cmpRi(2n, 0n), jcc("l", "rt_prim_oob"), cmpRr(2n, 8n), jcc("g", "rt_prim_oob"), leaRm(7n, 7n, 11n), movRr(9n, 7n), addRr(9n, 8n), movRr(10n, 7n), addRr(10n, 2n), movRr(1n, 8n), subRr(1n, 2n), cmpRi(1n, 0n), jcc("le", "rt_u8f_miss"), xaRtEmitSimdFuelOnto(1n, 2n, "rt_u8f_fok"), cmpRi(1n, 32n), jcc("b", "rt_u8f_scalar"), movRrip(0n, "rt_has_avx2_fma"), cmpRi(0n, 0n), jcc("e", "rt_u8f_scalar"), movqXr(1n, 11n), vpbroadcastbYx(1n, 1n), subRi(9n, 32n), label("rt_u8f_avx"), cmpRr(10n, 9n), jcc("a", "rt_u8f_avxend"), vmovdquYm(0n, 10n, 0n), vpcmpeqbYyy(0n, 0n, 1n), vpmovmskbRy(0n, 0n), cmpRi(0n, 0n), jcc("ne", "rt_u8f_avxhit"), addRi(10n, 32n), jmp("rt_u8f_avx"), label("rt_u8f_avxhit"), vzeroupper(), bsfRr(0n, 0n), addRr(10n, 0n), jmp("rt_u8f_hit"), label("rt_u8f_avxend"), vzeroupper(), addRi(9n, 32n), label("rt_u8f_scalar"), cmpRr(10n, 9n), jcc("ae", "rt_u8f_miss"), movzxRm8(0n, 10n, 0n), cmpRr(0n, 11n), jcc("e", "rt_u8f_hit"), addRi(10n, 1n), jmp("rt_u8f_scalar"), label("rt_u8f_hit"), subRr(10n, 7n), movRr(0n, 10n), shlRi(0n, 3n), ret(), label("rt_u8f_miss"), movRi(0n, -8n), ret());
}

/** Emits the 4x-unrolled zero-extending byte summation loop for u8-vec-sum. */
function xaRtEmitU8vecSumCoreOnto(pfx, is_kern, acc) {
  const buf = xaAsm(acc, xorRr(0n, 0n));
  const buf_2 = xaAsm(buf, label((pfx + "_loop4")));
  const buf_3 = xaAsm(buf_2, cmpRi(8n, 4n));
  const buf_4 = xaAsm(buf_3, jcc("b", (pfx + "_tail")));
  const buf_5 = xaAsm(buf_4, movzxRm8(1n, 7n, 0n));
  const buf_6 = xaAsm(buf_5, addRr(0n, 1n));
  const buf_7 = xaAsm(buf_6, movzxRm8(2n, 7n, 1n));
  const buf_8 = xaAsm(buf_7, addRr(0n, 2n));
  const buf_9 = xaAsm(buf_8, movzxRm8(9n, 7n, 2n));
  const buf_10 = xaAsm(buf_9, addRr(0n, 9n));
  const buf_11 = xaAsm(buf_10, movzxRm8(10n, 7n, 3n));
  const buf_12 = xaAsm(buf_11, addRr(0n, 10n));
  const buf_13 = xaAsm(buf_12, addRi(7n, 4n));
  const buf_14 = xaAsm(buf_13, subRi(8n, 4n));
  const buf_15 = xaAsm(buf_14, jmp((pfx + "_loop4")));
  const buf_16 = xaAsm(buf_15, label((pfx + "_tail")));
  const buf_17 = xaAsm(buf_16, cmpRi(8n, 0n));
  const buf_18 = xaAsm(buf_17, jcc("e", (pfx + "_done")));
  const buf_19 = xaAsm(buf_18, movzxRm8(1n, 7n, 0n));
  const buf_20 = xaAsm(buf_19, addRr(0n, 1n));
  const buf_21 = xaAsm(buf_20, addRi(7n, 1n));
  const buf_22 = xaAsm(buf_21, subRi(8n, 1n));
  const buf_23 = xaAsm(buf_22, jmp((pfx + "_tail")));
  const buf_24 = xaAsm(buf_23, label((pfx + "_done")));
  if (al_truthy(is_kern)) {
    return xaAsm(buf_24, pop(1n), movMr(1n, 0n, 0n), ret());
  } else {
    const buf2 = xaAsm(buf_24, shlRi(0n, 3n));
    return xaAsm(buf2, ret());
  }
}

/** Emits rt_b_u8_vec_sum with fuel charging and 4-way parallel reduction above 131,072 bytes. */
function xaRtEmitU8vecSumOnto(acc) {
  return xaAsm(acc, label("rt_b_u8_vec_sum"), xaRtEmitPvecChk5Onto(7n, 248n, "rt_prim_oob"), movRm(8n, 7n, 3n), xaRtEmitSimdFuelOnto(8n, 10n, "rt_u8s_fok"), leaRm(7n, 7n, 11n), cmpRi(8n, 131072n), jcc("ae", "rt_u8s_par"), xaRtEmitU8vecSumCoreOnto("rt_u8s", null), label("rt_u8s_par"), xaRtEmitParRun4DetOnto("rt_u8s_parkern", "rt_u8s_pfb", "rt_u8s_pdone"), xaRtEmitParIntCombine4Onto(null), label("rt_u8s_parkern"), xaRtEmitParRedSetupOnto(null, true, "rt_u8sk_last", "rt_u8sk_go"), xaRtEmitU8vecSumCoreOnto("rt_u8sk", true));
}

/** Emits all packed f32-vec, i32-vec, and u8-vec primitives (predicates, constructors, ref/set/FBIP, SIMD arithmetic, reductions). */
function xaRtEmitPvecAllOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitPvecPredLenOnto("rt_b_f32_vecp", "rt_b_f32_vec_len", 88n, __th_1);
  const __th_3 = xaRtEmitPvecPredLenOnto("rt_b_i32_vecp", "rt_b_i32_vec_len", 184n, __th_2);
  const __th_4 = xaRtEmitPvecPredLenOnto("rt_b_u8_vecp", "rt_b_u8_vec_len", 248n, __th_3);
  const __th_5 = xaRtEmitPvecMakeOnto("rt_b_f32_vec_make", "rt_pvf32m", 88n, 134217724n, 2n, "rt_val_to_f32_bits", __th_4);
  const __th_6 = xaRtEmitPvecMakeOnto("rt_b_i32_vec_make", "rt_pvi32m", 184n, 134217724n, 2n, "rt_val_to_i32", __th_5);
  const __th_7 = xaRtEmitPvecMakeOnto("rt_b_u8_vec_make", "rt_pvu8m", 248n, 268435456n, 0n, "rt_val_to_u8", __th_6);
  const __th_8 = xaRtEmitPvecFromListOnto("rt_b_f32_vec_from_list", "rt_pvf32fl", 88n, 134217724n, 2n, "rt_val_to_f32_bits", __th_7);
  const __th_9 = xaRtEmitPvecFromListOnto("rt_b_i32_vec_from_list", "rt_pvi32fl", 184n, 134217724n, 2n, "rt_val_to_i32", __th_8);
  const __th_10 = xaRtEmitPvecFromListOnto("rt_b_u8_vec_from_list", "rt_pvu8fl", 248n, 268435456n, 0n, "rt_val_to_u8", __th_9);
  const __th_11 = xaRtEmitPvecRefOnto("rt_b_f32_vec_ref", "rt_pvf32r", 88n, 0n, __th_10);
  const __th_12 = xaRtEmitPvecRefOnto("rt_b_i32_vec_ref", "rt_pvi32r", 184n, 1n, __th_11);
  const __th_13 = xaRtEmitPvecRefOnto("rt_b_u8_vec_ref", "rt_pvu8r", 248n, 2n, __th_12);
  const __th_14 = xaRtEmitPvecSetOnto("rt_b_f32_vec_set", "rt_fbip_f32_vec_set", "rt_pvf32w", 88n, 2n, "rt_val_to_f32_bits", __th_13);
  const __th_15 = xaRtEmitPvecSetOnto("rt_b_i32_vec_set", "rt_fbip_i32_vec_set", "rt_pvi32w", 184n, 2n, "rt_val_to_i32", __th_14);
  const __th_16 = xaRtEmitPvecSetOnto("rt_b_u8_vec_set", "rt_fbip_u8_vec_set", "rt_pvu8w", 248n, 0n, "rt_val_to_u8", __th_15);
  const __th_17 = xaRtEmitPvecAdd32Onto("rt_b_f32_vec_add", "rt_f32add", 88n, "vmovups-ym", "vaddps-yyy", "vmovups-my", true, __th_16);
  const __th_18 = xaRtEmitPvecAdd32Onto("rt_b_i32_vec_add", "rt_i32add", 184n, "vmovdqu-ym", "vpaddd-yyy", "vmovdqu-my", null, __th_17);
  const __th_19 = xaRtEmitF32vecScaleOnto(__th_18);
  const __th_20 = xaRtEmitF32vecDotOnto(__th_19);
  const __th_21 = xaRtEmitF32vecSumOnto(__th_20);
  const __th_22 = xaRtEmitI32vecDotOnto(__th_21);
  const __th_23 = xaRtEmitI32vecSumOnto(__th_22);
  const __th_24 = xaRtEmitU8vecFindOnto(__th_23);
  return xaRtEmitU8vecSumOnto(__th_24);
}

/** Dispatches tag-5 subtags 88 (f32-vec), 184 (i32-vec), and 248 (u8-vec) in rax for polymorphic len/at/put. */
function xaRtEmitPolyPvecR0Onto(l88, l184, l248, acc) {
  return xaAsm(acc, cmpRi(0n, 88n), jcc("e", l88), cmpRi(0n, 184n), jcc("e", l184), cmpRi(0n, 248n), jcc("e", l248));
}

/** Emits polymorphic rt_b_len supporting nil, strings, lists, vecs, maps, typed vecs, raw structs, and slices. */
function xaRtEmitPolyLenOnto(acc) {
  return xaAsm(acc, label("rt_b_len"), cmpRi(7n, 7n), jcc("ne", "rt_poly_len_chk"), xorRr(0n, 0n), ret(), label("rt_poly_len_chk"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_poly_len_pair"), movRm(0n, 7n, 6n), shlRi(0n, 3n), ret(), label("rt_poly_len_pair"), cmpRi(0n, 1n), jcc("e", "rt_b_length"), cmpRi(0n, 5n), jcc("ne", "rt_err_len_bad"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_poly_len_vm"), cmpRi(0n, 168n), jcc("e", "rt_poly_len_vm"), cmpRi(0n, 136n), jcc("e", "rt_poly_len_vm"), xaRtEmitPolyPvecR0Onto("rt_poly_len_vm", "rt_poly_len_vm", "rt_poly_len_vm"), cmpRi(0n, 56n), jcc("e", "rt_poly_len_vm"), cmpRi(0n, 120n), jcc("e", "rt_poly_len_f64s"), cmpRi(0n, 152n), jcc("e", "rt_poly_len_f64s"), cmpRi(0n, 200n), jcc("ne", "rt_err_len_bad"), movRm(0n, 7n, 19n), shlRi(0n, 3n), ret(), label("rt_poly_len_f64s"), movRm(0n, 7n, -5n), shrRi(0n, 8n), subRi(0n, 8n), ret(), label("rt_poly_len_vm"), movRm(0n, 7n, 3n), shlRi(0n, 3n), ret());
}

/** Emits polymorphic rt_b_at (indexing strings/lists/vecs/typed vecs/slices) and rt_b_put (updating vecs/typed vecs/maps). */
function xaRtEmitPolyAtPutOnto(acc) {
  return xaAsm(acc, label("rt_b_at"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_poly_at_non5"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_b_vec_ref"), cmpRi(0n, 120n), jcc("e", "rt_b_vec_ref"), cmpRi(0n, 152n), jcc("e", "rt_b_vec_ref"), cmpRi(0n, 136n), jcc("e", "rt_b_i64_vec_ref"), xaRtEmitPolyPvecR0Onto("rt_b_f32_vec_ref", "rt_b_i32_vec_ref", "rt_b_u8_vec_ref"), cmpRi(0n, 56n), jcc("e", "rt_b_f64_vec_ref"), cmpRi(0n, 200n), jcc("e", "rt_b_slice_ref"), jmp("rt_err_at_bad"), label("rt_poly_at_non5"), cmpRi(0n, 2n), jcc("e", "rt_b_char_code_at"), cmpRi(0n, 1n), jcc("e", "rt_poly_at_list"), cmpRi(7n, 7n), jcc("ne", "rt_err_at_bad"), label("rt_poly_at_list"), movRr(0n, 7n), movRr(7n, 6n), movRr(6n, 0n), jmp("rt_b_nth"), label("rt_b_put"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 5n), jcc("ne", "rt_err_put_bad"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 168n), jcc("e", "rt_b_map_put"), cmpRi(0n, 104n), jcc("e", "rt_b_vec_set"), cmpRi(0n, 120n), jcc("e", "rt_b_vec_set"), cmpRi(0n, 152n), jcc("e", "rt_b_vec_set"), cmpRi(0n, 136n), jcc("e", "rt_b_i64_vec_set"), xaRtEmitPolyPvecR0Onto("rt_b_f32_vec_set", "rt_b_i32_vec_set", "rt_b_u8_vec_set"), cmpRi(0n, 56n), jcc("e", "rt_b_f64_vec_set"), jmp("rt_err_put_bad"));
}

/** Emits polymorphic coercion builtins rt_b_str, rt_b_sym, and rt_b_int dispatching by runtime value tag. */
function xaRtEmitPolyConvOnto(acc) {
  return xaAsm(acc, label("rt_b_str"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_poly_str_chk"), movRr(0n, 7n), ret(), label("rt_poly_str_chk"), cmpRi(0n, 0n), jcc("e", "rt_b_number_to_string"), cmpRi(0n, 6n), jcc("e", "rt_b_number_to_string"), cmpRi(0n, 3n), jcc("e", "rt_b_symbol_to_string"), cmpRi(0n, 5n), jcc("ne", "rt_b_format_sexp"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("e", "rt_b_slice_to_string"), cmpRi(0n, 216n), jcc("e", "rt_b_f64_to_str"), jmp("rt_b_format_sexp"), label("rt_b_sym"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 3n), jcc("ne", "rt_poly_sym_chk"), movRr(0n, 7n), ret(), label("rt_poly_sym_chk"), cmpRi(0n, 2n), jcc("e", "rt_b_string_to_symbol"), cmpRi(0n, 5n), jcc("ne", "rt_err_sym_bad"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 200n), jcc("e", "rt_b_slice_to_symbol"), jmp("rt_err_sym_bad"), label("rt_b_int"), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 0n), jcc("e", "rt_poly_int_id"), cmpRi(0n, 6n), jcc("e", "rt_poly_int_id"), cmpRi(0n, 2n), jcc("e", "rt_b_string_to_number"), cmpRi(0n, 5n), jcc("ne", "rt_err_int_bad"), movRm(0n, 7n, -5n), andRi(0n, 248n), cmpRi(0n, 216n), jcc("e", "rt_b_f64_to_int"), jmp("rt_err_int_bad"), label("rt_poly_int_id"), movRr(0n, 7n), ret());
}

/** Emits the polymorphic collection and conversion builtins (len, at, put, str, sym, int). */
function xaRtEmitPolyOpsOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitPolyLenOnto(__th_1);
  const __th_3 = xaRtEmitPolyAtPutOnto(__th_2);
  return xaRtEmitPolyConvOnto(__th_3);
}

/** Top-level code emitter aggregating all primitive runtime groups (pairs, lists, closures, vecs, maps, bytes, slices, SIMD vecs, poly, rtfix). */
function xaRtEmitPrimsAllOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitPairsPredsOnto(__th_1);
  const __th_3 = xaRtEmitListOpsOnto(__th_2);
  const __th_4 = xaRtEmitClosuresApplyOnto(__th_3);
  const __th_5 = xaRtEmitVecOpsOnto(__th_4);
  const __th_6 = xaRtEmitMapOpsOnto(__th_5);
  const __th_7 = xaRtEmitBytesOpsOnto(__th_6);
  const __th_8 = xaRtEmitSseScanOpsOnto(__th_7);
  const __th_9 = xaRtEmitSliceOpsOnto(__th_8);
  const __th_10 = xaRtEmitF64vecOpsOnto(__th_9);
  const __th_11 = xaRtEmitF64vecExtraOnto(__th_10);
  const __th_12 = xaRtEmitI64vecOpsOnto(__th_11);
  const __th_13 = xaRtEmitPvecAllOnto(__th_12);
  const __th_14 = xaRtEmitPolyOpsOnto(__th_13);
  return xaRtEmitRtfixOnto(__th_14);
}

/** Emits the entire legacy x86-64 runtime code section across GC/IO, primitives, actors/sandbox, and numerics. */
function xaRtEmitAllCodeOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitGcioAllOnto(__th_1);
  const __th_3 = xaRtEmitPrimsAllOnto(__th_2);
  const __th_4 = xaRtEmitActorsAllOnto(__th_3);
  return xaRtEmitNumAllOnto(__th_4);
}

/** Stage-0 membership helper used when packing static 256-byte scanner lookup tables into 64-bit qwords. */
function xaRtLutHasP(b, vals) {
  if ((vals === null)) {
    return null;
  } else if (al_equal(b, head(vals))) {
    return true;
  } else {
    return xaRtLutHasP(b, tail(vals));
  }
}

/** Packs 8 consecutive byte-table 0/1 flags into one little-endian 64-bit qword. */
function xaRtLutQuadLoop(base, k, acc, vals) {
  if ((k < 0n)) {
    return acc;
  } else {
    const bit = (al_truthy(xaRtLutHasP((base + k), vals)) ? 1n : 0n);
    return xaRtLutQuadLoop(base, (k - 1n), ((acc * 256n) + bit), vals);
  }
}

/** Emits 32 consecutive qwords (256 bytes) forming a static byte classification table. */
function xaRtEmitLut256Loop(q, vals, acc) {
  if (al_equal(q, 32n)) {
    return acc;
  } else {
    const qv = xaRtLutQuadLoop((q * 8n), 7n, 0n, vals);
    return xaRtEmitLut256Loop((q + 1n), vals, xaAsm(acc, quadData(qv)));
  }
}

/** Emits an 8-byte-aligned 256-byte byte-classification LUT at the given label. */
function xaRtEmitLut256Onto(lbl, vals, acc) {
  return xaAsm(acc, align8(), label(lbl), xaRtEmitLut256Loop(0n, vals));
}

/** Emits a 16-byte SSE2 constant repeating a pre-broadcast 8-byte pattern twice. */
function xaRtEmitSseBcast16Onto(lbl, qval, acc) {
  return xaAsm(acc, label(lbl), quadData(qval), quadData(qval));
}

/** Emits static rodata for byte scanners: whitespace/delimiter 256-byte LUTs and 16-byte SSE2 whitespace masks. */
function xaRtEmitPrimsDataOnto(acc) {
  return xaAsm(acc, xaRtEmitLut256Onto("rt_lut_ws_256", [9n, 10n, 13n, 32n]), xaRtEmitLut256Onto("rt_lut_delim_256", [9n, 10n, 13n, 32n, 34n, 39n, 40n, 41n, 44n, 59n, 96n]), align8(), label("rt_sse_ws_sp"), ascii("                "), xaRtEmitSseBcast16Onto("rt_sse_ws_tab", 651061555542690057n), xaRtEmitSseBcast16Onto("rt_sse_ws_nl", 723401728380766730n), xaRtEmitSseBcast16Onto("rt_sse_ws_cr", 940422246894996749n));
}

/** Emits the entire legacy x86-64 runtime rodata section (scalars, scanner LUTs, closures, JIT symtab, net, rtfix, Ryu tables). */
function xaRtEmitAllDataOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitDataScalarsOnto(__th_1);
  const __th_3 = xaRtEmitPrimsDataOnto(__th_2);
  const __th_4 = xaRtActEmitIsoRodataOnto(__th_3);
  const __th_5 = xaRtEmitBuiltinClosOnto(__th_4);
  const __th_6 = xaRtEmitJitSymtabOnto(__th_5);
  const __th_7 = xaRtActEmitNetDataOnto(__th_6);
  const __th_8 = xaRtEmitRtfixDataOnto(__th_7);
  return xaRtEmitRyuDataOnto(__th_8);
}

/** Emits rich runtime error formatters (TLS message builder, decimal u64, type-name lookup, expectations, and closure export-name scan). */
function xaRtEmitRtfixFmtOnto(acc) {
  return xaAsm(acc, label("rt_ef_cat"), movRr(10n, 7n), movRr(7n, 6n), call("rt_cstr_len"), movRr(1n, 0n), cmpRi(1n, 200n), jcc("be", "rt_efc_ok"), movRi(1n, 200n), label("rt_efc_ok"), movRr(7n, 10n), repMovsb(), ret(), label("rt_ef_u64"), movRr(0n, 6n), movRgs(10n, 0n), addRi(10n, 2048n), movRr(11n, 10n), label("rt_efu_loop"), movRi(2n, 0n), movRi(1n, 10n), divR(1n), addRi(2n, 48n), subRi(10n, 1n), movMr8(10n, 0n, 2n), cmpRi(0n, 0n), jcc("ne", "rt_efu_loop"), movRr(1n, 11n), subRr(1n, 10n), movRr(6n, 10n), repMovsb(), ret(), label("rt_ef_type"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 0n), jcc("e", "rt_eft_int"), cmpRi(0n, 6n), jcc("e", "rt_eft_int"), cmpRi(0n, 1n), jcc("e", "rt_eft_pair"), cmpRi(0n, 2n), jcc("e", "rt_eft_str"), cmpRi(0n, 3n), jcc("e", "rt_eft_sym"), cmpRi(0n, 4n), jcc("e", "rt_eft_fn"), cmpRi(0n, 5n), jcc("e", "rt_eft_box"), leaRip(6n, "rt_tn_nil"), jmp("rt_ef_cat"), label("rt_eft_int"), leaRip(6n, "rt_tn_int"), jmp("rt_ef_cat"), label("rt_eft_pair"), leaRip(6n, "rt_tn_pair"), jmp("rt_ef_cat"), label("rt_eft_str"), leaRip(6n, "rt_tn_str"), jmp("rt_ef_cat"), label("rt_eft_sym"), leaRip(6n, "rt_tn_sym"), jmp("rt_ef_cat"), label("rt_eft_fn"), leaRip(6n, "rt_tn_fn"), jmp("rt_ef_cat"), label("rt_eft_box"), movRm(0n, 6n, -5n), andRi(0n, 248n), cmpRi(0n, 104n), jcc("e", "rt_eft_vec"), cmpRi(0n, 88n), jcc("e", "rt_eft_f32v"), cmpRi(0n, 136n), jcc("e", "rt_eft_i64v"), cmpRi(0n, 168n), jcc("e", "rt_eft_map"), cmpRi(0n, 184n), jcc("e", "rt_eft_i32v"), cmpRi(0n, 200n), jcc("e", "rt_eft_slice"), cmpRi(0n, 216n), jcc("e", "rt_eft_f64"), cmpRi(0n, 248n), jcc("e", "rt_eft_u8v"), cmpRi(0n, 56n), jcc("e", "rt_eft_f64v"), cmpRi(0n, 72n), jcc("e", "rt_eft_pid"), cmpRi(0n, 120n), jcc("e", "rt_eft_struct"), cmpRi(0n, 152n), jcc("e", "rt_eft_struct"), leaRip(6n, "rt_tn_obj"), jmp("rt_ef_cat"), label("rt_eft_vec"), leaRip(6n, "rt_tn_vec"), jmp("rt_ef_cat"), label("rt_eft_f32v"), leaRip(6n, "rt_tn_f32v"), jmp("rt_ef_cat"), label("rt_eft_i64v"), leaRip(6n, "rt_tn_i64v"), jmp("rt_ef_cat"), label("rt_eft_map"), leaRip(6n, "rt_tn_map"), jmp("rt_ef_cat"), label("rt_eft_i32v"), leaRip(6n, "rt_tn_i32v"), jmp("rt_ef_cat"), label("rt_eft_slice"), leaRip(6n, "rt_tn_slice"), jmp("rt_ef_cat"), label("rt_eft_f64"), leaRip(6n, "rt_tn_f64"), jmp("rt_ef_cat"), label("rt_eft_u8v"), leaRip(6n, "rt_tn_u8v"), jmp("rt_ef_cat"), label("rt_eft_f64v"), leaRip(6n, "rt_tn_f64v"), jmp("rt_ef_cat"), label("rt_eft_pid"), leaRip(6n, "rt_tn_pid"), jmp("rt_ef_cat"), label("rt_eft_struct"), leaRip(6n, "rt_tn_struct"), jmp("rt_ef_cat"), label("rt_ef_fin"), movRi(0n, 10n), movMr8(7n, 0n, 0n), movRi(0n, 0n), movMr8(7n, 1n, 0n), xaRtEfBuf(7n), jmp("rt_fatal"), label("rt_err_expects"), movRr(9n, 6n), movRr(6n, 7n), xaRtEfBuf(7n), call("rt_ef_cat"), movRr(6n, 9n), call("rt_ef_type"), jmp("rt_ef_fin"), label("rt_err_vec_size"), movRr(9n, 6n), xaRtEfBuf(7n), leaRip(6n, "rt_efs_vsz1"), call("rt_ef_cat"), movRr(6n, 9n), call("rt_ef_u64"), leaRip(6n, "rt_efs_vsz2"), call("rt_ef_cat"), jmp("rt_ef_fin"), label("rt_err_vsz_i64"), movRi(6n, 33554432n), jmp("rt_err_vec_size"), xaRtEmitI64rawOvfOnto, label("rt_err_i64_val"), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 6n), jcc("ne", "rt_ei64_gen"), leaRip(7n, "rt_efs_i64ovf"), jmp("rt_fatal"), label("rt_ei64_gen"), leaRip(7n, "rt_efs_i64ty"), jmp("rt_err_expects"), label("rt_err_f64_val"), leaRip(7n, "rt_efs_f64"), jmp("rt_err_expects"), label("rt_err_f64v_val"), leaRip(7n, "rt_efs_f64v"), jmp("rt_err_expects"), label("rt_err_len_bad"), movRr(6n, 7n), leaRip(7n, "rt_efs_len"), jmp("rt_err_expects"), label("rt_err_at_bad"), movRr(6n, 7n), leaRip(7n, "rt_efs_at"), jmp("rt_err_expects"), label("rt_err_put_bad"), movRr(6n, 7n), leaRip(7n, "rt_efs_put"), jmp("rt_err_expects"), label("rt_err_int_bad"), movRr(6n, 7n), leaRip(7n, "rt_efs_int"), jmp("rt_err_expects"), label("rt_err_sym_bad"), movRr(6n, 7n), leaRip(7n, "rt_efs_sym"), jmp("rt_err_expects"), label("rt_err_vref_bad"), movRr(6n, 7n), leaRip(7n, "rt_efs_vref"), jmp("rt_err_expects"), label("rt_err_vset_bad"), movRr(6n, 7n), leaRip(7n, "rt_efs_vset"), jmp("rt_err_expects"), label("rt_err_nojit"), leaRip(7n, "rt_efs_nojit"), jmp("rt_fatal"), label("rt_err_str_big"), leaRip(7n, "rt_efs_strbig"), jmp("rt_fatal"), label("rt_apb_notlist"), leaRip(7n, "rt_efs_aplist"), jmp("rt_err_expects"), label("rt_al_notlist"), movRr(6n, 9n), jmp("rt_apb_notlist"), label("rt_ap_notlist"), movRr(6n, 2n), jmp("rt_apb_notlist"), label("rt_ap_pfx_lim"), movRm(7n, 5n, -40n), jmp("rt_err_apply_limit"), label("rt_clo_name"), movRi(10n, 0n), leaRip(8n, "xa_exports_table"), label("rt_cn_scan"), movRm(0n, 8n, 0n), cmpRi(0n, 0n), jcc("e", "rt_cn_miss"), movRm(9n, 8n, 8n), addRi(9n, 4n), cmpRr(9n, 7n), jcc("e", "rt_cn_hit"), addRi(8n, 24n), jmp("rt_cn_scan"), label("rt_cn_miss"), cmpRi(10n, 0n), jcc("ne", "rt_cn_none"), movRi(10n, 1n), movRgs(8n, 296n), cmpRi(8n, 0n), jcc("ne", "rt_cn_scan"), label("rt_cn_none"), movRi(0n, 0n), label("rt_cn_hit"), ret());
}

/** Emits human-readable arity mismatch and >1030-arg apply-limit diagnostic formatters using TLS scratch slots. */
function xaRtEmitRtfixArityOnto(acc) {
  return xaAsm(acc, label("rt_ef_arity_clo"), xaRtEfSt(2n, 6n), xaRtEfSt(3n, 2n), xaRtEfSt(1n, 1n), call("rt_clo_name"), xaRtEfSt(0n, 0n), jmp("rt_ef_arity_msg"), label("rt_ef_arity_nm"), xaRtEfSt(2n, 6n), xaRtEfSt(3n, 2n), xaRtEfSt(1n, 1n), xaRtEfSt(0n, 7n), label("rt_ef_arity_msg"), xaRtEfBuf(7n), leaRip(6n, "rt_efs_arpfx"), call("rt_ef_cat"), xaRtEfLd(6n, 0n), cmpRi(6n, 0n), jcc("ne", "rt_efa_nm"), leaRip(6n, "rt_efs_fn"), label("rt_efa_nm"), call("rt_ef_cat"), leaRip(6n, "rt_efs_expects"), call("rt_ef_cat"), xaRtEfLd(0n, 1n), cmpRi(0n, 0n), jcc("e", "rt_efa_exact"), leaRip(6n, "rt_efs_atleast"), call("rt_ef_cat"), label("rt_efa_exact"), xaRtEfLd(6n, 2n), call("rt_ef_u64"), leaRip(6n, "rt_efs_arg"), call("rt_ef_cat"), xaRtEfLd(0n, 2n), cmpRi(0n, 1n), jcc("e", "rt_efa_sing"), leaRip(6n, "rt_efs_s"), call("rt_ef_cat"), label("rt_efa_sing"), leaRip(6n, "rt_efs_got"), call("rt_ef_cat"), xaRtEfLd(6n, 3n), call("rt_ef_u64"), jmp("rt_ef_fin"), label("rt_err_arity_clo"), movRr(2n, 6n), movRr(6n, 0n), movRi(1n, 0n), jmp("rt_ef_arity_clo"), label("rt_err_funcall_few"), movRr(2n, 7n), movRi(6n, 1n), movRi(1n, 1n), leaRip(7n, "rt_efs_n_funcall"), jmp("rt_ef_arity_nm"), label("rt_err_apply_few"), movRr(2n, 7n), movRi(6n, 2n), movRi(1n, 1n), leaRip(7n, "rt_efs_n_apply"), jmp("rt_ef_arity_nm"), label("rt_err_apply_limit"), call("rt_clo_name"), movRr(9n, 0n), xaRtEfBuf(7n), leaRip(6n, "rt_efs_aplim1"), call("rt_ef_cat"), movRr(6n, 9n), cmpRi(6n, 0n), jcc("ne", "rt_eal_nm"), leaRip(6n, "rt_efs_fn"), label("rt_eal_nm"), call("rt_ef_cat"), leaRip(6n, "rt_efs_aplim2"), call("rt_ef_cat"), jmp("rt_ef_fin"));
}

/** Walks and validates that the assembled argument list in rt_apply_big_core is a proper nil-terminated list. */
function xaRtEmitApbChkListOnto(sfx, acc) {
  return xaAsm(acc, movRm(8n, 5n, -48n), label(("rt_apb_cl_" + sfx)), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", ("rt_apb_cd_" + sfx)), call("rt_sandbox_tick"), movRm(8n, 8n, 15n), jmp(("rt_apb_cl_" + sfx)), label(("rt_apb_cd_" + sfx)), cmpRi(8n, 7n), jcc("ne", "rt_apb_vbad"));
}

/**
 * Streaming >1030-arg apply of + / *: when the list starts with two boxed f64, charge fuel for both and fold the whole
 * list as f64 with op_lbl (accumulator [rbp-56]), raising alien-eval's "expected an f64 value, got <type>" for a later
 * non-f64 element; otherwise fall through to the exact loop at exact_lbl (R2-11).
 */
function xaRtEmitApbF64SeedOnto(exact_lbl, floop_lbl, ftail_lbl, op_lbl, acc) {
  return xaAsm(acc, movRm(8n, 5n, -48n), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", exact_lbl), movRm(9n, 8n, 15n), movRr(0n, 9n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", exact_lbl), movRm(7n, 8n, 7n), movRm(6n, 9n, 7n), call("rt_f64_both"), jcc("ne", exact_lbl), call("rt_sandbox_tick"), call("rt_sandbox_tick"), movRm(8n, 5n, -48n), movRm(9n, 8n, 15n), movRm(7n, 8n, 7n), movRm(6n, 9n, 7n), movRm(1n, 9n, 15n), movMr(5n, -48n, 1n), call(op_lbl), movMr(5n, -56n, 0n), label(floop_lbl), movRm(6n, 5n, -48n), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", ftail_lbl), call("rt_sandbox_tick"), movRm(0n, 5n, -48n), movRm(6n, 0n, 7n), movRm(1n, 0n, 15n), movMr(5n, -48n, 1n), movRm(7n, 5n, -56n), call("rt_f64_both"), jcc("ne", "rt_err_f64_r6"), call(op_lbl), movMr(5n, -56n, 0n), jmp(floop_lbl), label(ftail_lbl), cmpRi(6n, 7n), jcc("ne", "rt_apb_notlist"), movRm(0n, 5n, -56n), xaRtEpiOnto);
}

/** Emits the >1030-arg streaming apply dispatcher (rt_apply_big_core) plus streaming +, *, and list handlers. */
function xaRtEmitRtfixApplyAOnto(acc) {
  return xaAsm(acc, label("rt_ap_big"), movRm(7n, 5n, -40n), movRr(2n, 10n), movRr(1n, 9n), call("rt_apply_big_core"), jmp("rt_ap_nomv"), label("rt_al_big"), movRm(7n, 5n, -40n), movRr(1n, 6n), movRi(2n, 0n), movRi(6n, 0n), call("rt_apply_big_core"), xaRtEpiOnto, label("rt_apply_big_core"), xaRtProWith(8n, 0n), movMr(5n, -40n, 7n), movMr(5n, -48n, 1n), movMr(5n, -64n, 6n), movRr(0n, 2n), shlRi(0n, 3n), movMr(5n, -72n, 0n), movRr(0n, 7n), andRi(0n, 7n), cmpRi(0n, 4n), jcc("ne", "rt_apb_notfn"), movRm(11n, 7n, 4n), leaRip(8n, "rt_b_add"), cmpRr(11n, 8n), jcc("e", "rt_apb_k1"), leaRip(8n, "rt_b_mul"), cmpRr(11n, 8n), jcc("e", "rt_apb_k2"), leaRip(8n, "rt_b_list"), cmpRr(11n, 8n), jcc("e", "rt_apb_k3"), leaRip(8n, "rt_b_vec"), cmpRr(11n, 8n), jcc("e", "rt_apb_k4"), leaRip(8n, "rt_b_append"), cmpRr(11n, 8n), jcc("e", "rt_apb_k5"), leaRip(8n, "rt_b_string_append"), cmpRr(11n, 8n), jcc("e", "rt_apb_k6"), movRm(7n, 5n, -40n), jmp("rt_err_apply_limit"), label("rt_apb_notfn"), jmp("rt_err_notfn"), label("rt_apb_k1"), movRi(9n, 8n), jmp("rt_apb_kd"), label("rt_apb_k2"), movRi(9n, 16n), jmp("rt_apb_kd"), label("rt_apb_k3"), movRi(9n, 24n), jmp("rt_apb_kd"), label("rt_apb_k4"), movRi(9n, 32n), jmp("rt_apb_kd"), label("rt_apb_k5"), movRi(9n, 40n), jmp("rt_apb_kd"), label("rt_apb_k6"), movRi(9n, 48n), label("rt_apb_kd"), movMr(5n, -56n, 9n), label("rt_apb_pl"), movRm(0n, 5n, -72n), cmpRi(0n, 0n), jcc("e", "rt_apb_pd"), subRi(0n, 8n), movMr(5n, -72n, 0n), sarRi(0n, 3n), addRi(0n, 1n), movRm(1n, 5n, -64n), movRx64(7n, 1n, 0n), movRm(6n, 5n, -48n), call("rt_b_cons"), movMr(5n, -48n, 0n), call("rt_sandbox_tick"), jmp("rt_apb_pl"), label("rt_apb_pd"), movRm(0n, 5n, -56n), cmpRi(0n, 8n), jcc("e", "rt_apb_add"), cmpRi(0n, 16n), jcc("e", "rt_apb_mul"), cmpRi(0n, 24n), jcc("e", "rt_apb_list"), cmpRi(0n, 32n), jcc("e", "rt_apb_vec"), cmpRi(0n, 40n), jcc("e", "rt_apb_app"), jmp("rt_apb_sapp"), label("rt_apb_list"), xaRtEmitApbChkListOnto("l"), movRm(7n, 5n, -48n), call("rt_b_reverse"), movRr(7n, 0n), call("rt_b_reverse"), xaRtEpiOnto, label("rt_apb_add"), movRi(0n, 0n), movMr(5n, -56n, 0n), xaRtEmitApbChkListOnto("ad"), xaRtEmitApbF64SeedOnto("rt_apb_addl", "rt_apb_addf", "rt_apb_addft", "rt_add2"), label("rt_apb_addl"), movRm(6n, 5n, -48n), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_apb_addt"), call("rt_sandbox_tick"), movRm(0n, 5n, -48n), movRm(6n, 0n, 7n), movRm(1n, 0n, 15n), movMr(5n, -48n, 1n), movRm(7n, 5n, -56n), call("rt_add2"), movMr(5n, -56n, 0n), jmp("rt_apb_addl"), label("rt_apb_addt"), cmpRi(6n, 7n), jcc("ne", "rt_apb_notlist"), movRm(0n, 5n, -56n), xaRtEpiOnto, label("rt_apb_mul"), movRi(0n, 8n), movMr(5n, -56n, 0n), xaRtEmitApbChkListOnto("mu"), xaRtEmitApbF64SeedOnto("rt_apb_mull", "rt_apb_mulf", "rt_apb_mulft", "rt_mul2"), label("rt_apb_mull"), movRm(6n, 5n, -48n), movRr(0n, 6n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_apb_mult"), call("rt_sandbox_tick"), movRm(0n, 5n, -48n), movRm(6n, 0n, 7n), movRm(1n, 0n, 15n), movMr(5n, -48n, 1n), movRm(7n, 5n, -56n), call("rt_mul2"), movMr(5n, -56n, 0n), jmp("rt_apb_mull"), label("rt_apb_mult"), cmpRi(6n, 7n), jcc("ne", "rt_apb_notlist"), movRm(0n, 5n, -56n), xaRtEpiOnto);
}

/** Emits the >1030-arg streaming apply handlers for vec, append, and string-append (with 64 MiB string limit). */
function xaRtEmitRtfixApplyBOnto(acc) {
  return xaAsm(acc, label("rt_apb_vec"), movRm(8n, 5n, -48n), movRi(9n, 0n), label("rt_apb_vl"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_apb_vd"), call("rt_sandbox_tick"), movRm(8n, 8n, 15n), addRi(9n, 1n), jmp("rt_apb_vl"), label("rt_apb_vd"), cmpRi(8n, 7n), jcc("ne", "rt_apb_vbad"), cmpRi(9n, 33554432n), jcc("a", "rt_apb_vsz"), movRr(0n, 9n), shlRi(0n, 3n), movMr(5n, -56n, 0n), movRr(7n, 9n), shlRi(7n, 3n), addRi(7n, 16n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 104n), movMr(0n, 0n, 2n), movRm(1n, 5n, -56n), sarRi(1n, 3n), movMr(0n, 8n, 1n), leaRm(7n, 0n, 16n), movRm(8n, 5n, -48n), label("rt_apb_vf"), movRr(2n, 8n), andRi(2n, 7n), cmpRi(2n, 1n), jcc("ne", "rt_apb_vfd"), movRm(6n, 8n, 7n), movMr(7n, 0n, 6n), addRi(7n, 8n), movRm(8n, 8n, 15n), jmp("rt_apb_vf"), label("rt_apb_vfd"), movRr(7n, 0n), call("rt_vec_rem_chk"), xaRtEpiOnto, label("rt_apb_vbad"), movRr(6n, 8n), jmp("rt_apb_notlist"), label("rt_apb_vsz"), movRi(6n, 33554432n), jmp("rt_err_vec_size"), label("rt_apb_app"), xaRtEmitApbChkListOnto("a"), movRm(7n, 5n, -48n), call("rt_b_reverse"), movMr(5n, -48n, 0n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_apb_aret"), movRm(1n, 0n, 7n), movMr(5n, -56n, 1n), movRm(1n, 0n, 15n), movMr(5n, -48n, 1n), label("rt_apb_al"), movRm(0n, 5n, -48n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_apb_aret"), call("rt_sandbox_tick"), movRm(0n, 5n, -48n), movRm(1n, 0n, 15n), movMr(5n, -48n, 1n), movRm(7n, 0n, 7n), cmpRi(7n, 7n), jcc("e", "rt_apb_al"), movRr(1n, 7n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_apb_abad"), call("rt_b_reverse"), movMr(5n, -64n, 0n), label("rt_apb_cl"), movRm(0n, 5n, -64n), movRr(1n, 0n), andRi(1n, 7n), cmpRi(1n, 1n), jcc("ne", "rt_apb_al"), movRm(7n, 0n, 7n), movRm(1n, 0n, 15n), movMr(5n, -64n, 1n), movRm(6n, 5n, -56n), call("rt_b_cons"), movMr(5n, -56n, 0n), jmp("rt_apb_cl"), label("rt_apb_aret"), movRm(0n, 5n, -56n), xaRtEpiOnto, label("rt_apb_abad"), movRr(6n, 7n), leaRip(7n, "rt_efs_append"), jmp("rt_err_expects"), label("rt_apb_sapp"), movRm(8n, 5n, -48n), movRi(9n, 0n), label("rt_apb_sl"), movRr(0n, 8n), andRi(0n, 7n), cmpRi(0n, 1n), jcc("ne", "rt_apb_sd"), call("rt_sandbox_tick"), movRm(1n, 8n, 7n), movRr(0n, 1n), andRi(0n, 7n), cmpRi(0n, 2n), jcc("ne", "rt_apb_sbad"), movRm(0n, 1n, 6n), addRr(9n, 0n), cmpRi(9n, 67108864n), jcc("a", "rt_err_str_big"), movRm(8n, 8n, 15n), jmp("rt_apb_sl"), label("rt_apb_sd"), cmpRi(8n, 7n), jcc("ne", "rt_apb_vbad"), cmpRi(9n, 0n), jcc("ne", "rt_apb_sdo"), movRrip(0n, "rt_val_empty_str"), xaRtEpiOnto, label("rt_apb_sdo"), movRr(0n, 9n), shlRi(0n, 3n), movMr(5n, -56n, 0n), movRr(7n, 9n), addRi(7n, 24n), andRi(7n, -8n), movMr(5n, -64n, 7n), call("rt_alloc"), movRm(2n, 5n, -64n), shlRi(2n, 8n), orRi(2n, 16n), movMr(0n, 0n, 2n), movRm(2n, 5n, -56n), sarRi(2n, 3n), movMr(0n, 8n, 2n), leaRm(7n, 0n, 16n), movRm(8n, 5n, -48n), label("rt_apb_sf"), movRr(2n, 8n), andRi(2n, 7n), cmpRi(2n, 1n), jcc("ne", "rt_apb_sfd"), movRm(11n, 8n, 7n), movRm(1n, 11n, 6n), leaRm(6n, 11n, 14n), call("rt_memcpy_fast"), movRm(8n, 8n, 15n), jmp("rt_apb_sf"), label("rt_apb_sfd"), movRi(2n, 0n), movMr8(7n, 0n, 2n), addRi(0n, 2n), xaRtEpiOnto, label("rt_apb_sbad"), movRr(6n, 1n), leaRip(7n, "rt_efs_sapp"), jmp("rt_err_expects"));
}

/** Raw all-i64 struct constructor/updater: bignum outside the 64-bit range (message only; jumped to from the param guard). */
function xaRtEmitI64rawOvfOnto(acc) {
  return xaAsm(acc, label("rt_err_i64raw_ovf"), leaRip(7n, "rt_efs_i64raw"), jmp("rt_fatal"));
}

/** Generates register-specific i64 type/overflow trap stubs (rt_err_i64_r0..r15) forwarding the offending register to rt_err_i64_val. */
function xaRtEmitRtfixI64Stubs(n, acc) {
  if ((n > 15n)) {
    return acc;
  } else {
    const buf = xaAsm(acc, label(("rt_err_i64_r" + String(n))));
    return xaAsm((al_equal(n, 6n) ? buf : xaAsm(buf, movRr(6n, n))), jmp("rt_err_i64_val"), xaRtEmitRtfixI64Stubs((n + 1n)));
  }
}

/** Emits a compact register-forwarding error stub invoking rt_err_expects with a fixed expectation prefix. */
function xaRtEmitRtfixStubOnto(lbl, reg, pfx, acc) {
  const buf = xaAsm(acc, label(lbl));
  return xaAsm((al_equal(reg, 6n) ? buf : xaAsm(buf, movRr(6n, reg))), leaRip(7n, pfx), jmp("rt_err_expects"));
}

/** Emits all register-specific f64 and packed-vector type-error trap stubs. */
function xaRtEmitRtfixStubsOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitRtfixStubOnto("rt_err_f64_r1", 1n, "rt_efs_f64", __th_1);
  const __th_3 = xaRtEmitRtfixStubOnto("rt_err_f64_r2", 2n, "rt_efs_f64", __th_2);
  const __th_4 = xaRtEmitRtfixStubOnto("rt_err_f64_r6", 6n, "rt_efs_f64", __th_3);
  const __th_5 = xaRtEmitRtfixStubOnto("rt_err_f64_r7", 7n, "rt_efs_f64", __th_4);
  const __th_6 = xaRtEmitRtfixStubOnto("rt_err_f64v_r6", 6n, "rt_efs_f64v", __th_5);
  const __th_7 = xaRtEmitRtfixStubOnto("rt_err_f64v_r7", 7n, "rt_efs_f64v", __th_6);
  const __th_8 = xaRtEmitRtfixStubOnto("rt_err_f64v_r2", 2n, "rt_efs_f64v", __th_7);
  const __th_9 = xaRtEmitRtfixStubOnto("rt_err_pv88_r6", 6n, "rt_efs_pv88", __th_8);
  const __th_10 = xaRtEmitRtfixStubOnto("rt_err_pv88_r7", 7n, "rt_efs_pv88", __th_9);
  const __th_11 = xaRtEmitRtfixStubOnto("rt_err_pv184_r6", 6n, "rt_efs_pv184", __th_10);
  const __th_12 = xaRtEmitRtfixStubOnto("rt_err_pv184_r7", 7n, "rt_efs_pv184", __th_11);
  const __th_13 = xaRtEmitRtfixStubOnto("rt_err_pv248_r6", 6n, "rt_efs_pv248", __th_12);
  const __th_14 = xaRtEmitRtfixStubOnto("rt_err_i64v_r7", 7n, "rt_efs_i64v", __th_13);
  return xaRtEmitRtfixStubOnto("rt_err_pv248_r7", 7n, "rt_efs_pv248", __th_14);
}

/** Emits the complete rtfix subsystem: rich error formatters, arity diagnostics, >1030-arg streaming apply, and trap stubs. */
function xaRtEmitRtfixOnto(acc) {
  const __th_1 = acc;
  const __th_2 = xaRtEmitRtfixFmtOnto(__th_1);
  const __th_3 = xaRtEmitRtfixArityOnto(__th_2);
  const __th_4 = xaRtEmitRtfixApplyAOnto(__th_3);
  const __th_5 = xaRtEmitRtfixApplyBOnto(__th_4);
  const __th_6 = xaRtEmitRtfixStubsOnto(__th_5);
  return xaRtEmitRtfixI64Stubs(0n, __th_6);
}

/** Entry wrapper emitting static error and type-name C strings for the rtfix diagnostic subsystem. */
function xaRtEmitRtfixDataOnto(acc) {
  return xaRtEmitRtfixDataAOnto(acc);
}

/** Emits all NUL-terminated type names, expectation prefixes, arity fragments, and overflow/OOM error strings. */
function xaRtEmitRtfixDataAOnto(acc) {
  return xaAsm(acc, align8(), align8(), align8(), align8(), align8(), align8(), xaRtDataCstr("rt_msg_init_oom", "Out of memory: cannot map the GC heap (try a smaller --gc-size)\n"), xaRtDataCstr("rt_tn_nil", "nil"), xaRtDataCstr("rt_tn_int", "integer"), xaRtDataCstr("rt_tn_pair", "pair"), xaRtDataCstr("rt_tn_str", "string"), xaRtDataCstr("rt_tn_sym", "symbol"), xaRtDataCstr("rt_tn_fn", "function"), xaRtDataCstr("rt_tn_obj", "object"), xaRtDataCstr("rt_tn_vec", "vec"), xaRtDataCstr("rt_tn_f32v", "f32-vec"), xaRtDataCstr("rt_tn_i64v", "i64-vec"), xaRtDataCstr("rt_tn_map", "map"), xaRtDataCstr("rt_tn_i32v", "i32-vec"), xaRtDataCstr("rt_tn_slice", "slice"), xaRtDataCstr("rt_tn_f64", "f64"), xaRtDataCstr("rt_tn_u8v", "u8-vec"), xaRtDataCstr("rt_tn_f64v", "f64-vec"), xaRtDataCstr("rt_tn_pid", "pid"), xaRtDataCstr("rt_tn_struct", "struct"), xaRtDataCstr("rt_efs_len", "len expects str, vec, map, slice, or list, got "), xaRtDataCstr("rt_efs_at", "at expects str, list, vec, typed vec, or slice, got "), xaRtDataCstr("rt_efs_put", "put expects vec, typed vec, f64-vec, or map, got "), xaRtDataCstr("rt_efs_int", "int expects integer, str, or f64, got "), xaRtDataCstr("rt_efs_sym", "sym expects str, sym, or slice, got "), xaRtDataCstr("rt_efs_vref", "vec-ref expects vec, got "), xaRtDataCstr("rt_efs_vset", "vec-set expects vec, got "), xaRtDataCstr("rt_efs_f64", "expected an f64 value, got "), xaRtDataCstr("rt_efs_f64v", "f64-vec operation expects an f64-vec, got "), xaRtDataCstr("rt_efs_pv88", "f32-vec operation expects an f32-vec, got "), xaRtDataCstr("rt_efs_pv184", "i32-vec operation expects an i32-vec, got "), xaRtDataCstr("rt_efs_pv248", "u8-vec operation expects a u8-vec, got "), xaRtDataCstr("rt_efs_i64v", "i64-vec operation expects an i64-vec, got "), xaRtDataCstr("rt_efs_i64ty", "Type error: expected i64, got "), xaRtDataCstr("rt_efs_i64ovf", "i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)\n"), xaRtDataCstr("rt_efs_i64raw", "i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)\n"), xaRtDataCstr("rt_efs_vsz1", "Vector size out of range (valid sizes are 0 to "), xaRtDataCstr("rt_efs_vsz2", " elements)"), xaRtDataCstr("rt_efs_nojit", "JIT compiler is not available in this binary (xa-jit-call needs the embedded compiler)\n"), xaRtDataCstr("rt_efs_strbig", "String length limit exceeded (limit 67108864 bytes)\n"), xaRtDataCstr("rt_efs_aplist", "apply expects a proper list as its last argument, got "), xaRtDataCstr("rt_efs_append", "append expects lists, got "), xaRtDataCstr("rt_efs_sapp", "string-append expects strings, got "), xaRtDataCstr("rt_efs_arpfx", "Arity mismatch: "), xaRtDataCstr("rt_efs_fn", "function"), xaRtDataCstr("rt_efs_expects", " expects "), xaRtDataCstr("rt_efs_atleast", "at least "), xaRtDataCstr("rt_efs_arg", " argument"), xaRtDataCstr("rt_efs_s", "s"), xaRtDataCstr("rt_efs_got", ", got "), xaRtDataCstr("rt_efs_n_funcall", "funcall"), xaRtDataCstr("rt_efs_n_apply", "apply"), xaRtDataCstr("rt_efs_aplim1", "Arity mismatch: apply of "), xaRtDataCstr("rt_efs_aplim2", " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)"));
}

/**
 * Error-message scratch is per-thread in TLS past the 64 KiB core (see the layout table in xa_rt_gc_io.aln): 1024-byte
 * message buffer at gs:[0]+xa-rt-tls-errbuf-off and scratch words at gs:[xa-rt-tls-efw-off + 8n].
 */
function xaRtEfBuf(reg, buf) {
  return xaAsm(buf, movRgs(reg, 0n), addRi(reg, xaRtTlsErrbufOff()));
}

/** Stores a scratch register into TLS error-formatter word slot n at gs:[xa-rt-tls-efw-off + 8n]. */
function xaRtEfSt(n, reg, buf) {
  return xaAsm(buf, movGsr((xaRtTlsEfwOff() + (n * 8n)), reg));
}

/** Loads TLS error-formatter scratch word slot n from gs:[xa-rt-tls-efw-off + 8n] into reg. */
function xaRtEfLd(reg, n, buf) {
  return xaAsm(buf, movRgs(reg, (xaRtTlsEfwOff() + (n * 8n))));
}

function xaSysLoweredPairs() {
  return [[0n, "rt_b_cons"], [1n, 0n, 12n], [11n, 0n, 24n], [22n, 0n, 13n], [5n, "a", "rt_cons_slow"], [4n, 1n, 6152n], [3n, 12n, 0n, 1n], [3n, 12n, 8n, 7n], [3n, 12n, 16n, 6n], [14n, 0n, 12n, 1n], [11n, 12n, 24n], [21n], [0n, "rt_cons_slow"], [18n, 5n], [1n, 5n, 4n], [20n, 5n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [20n, 7n], [3n, 5n, -40n, 7n], [3n, 5n, -48n, 6n], [4n, 7n, 24n], [9n, "rt_alloc"], [4n, 1n, 6152n], [3n, 0n, 0n, 1n], [2n, 7n, 5n, -40n], [2n, 6n, 5n, -48n], [3n, 0n, 8n, 7n], [3n, 0n, 16n, 6n], [11n, 0n, 1n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_car"], [10n, 7n, 7n], [5n, "e", "rt_ret_nil"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 1n], [5n, "ne", "rt_err_pair"], [2n, 0n, 7n, 7n], [21n], [0n, "rt_b_cdr"], [10n, 7n, 7n], [5n, "e", "rt_ret_nil"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 1n], [5n, "ne", "rt_err_pair"], [2n, 0n, 7n, 15n], [21n], [0n, "rt_ret_nil"], [4n, 0n, 7n], [21n], [0n, "rt_ret_t"], [16n, 0n, "rt_val_t"], [21n], [0n, "rt_err_pair"], [15n, 7n, "rt_msg_not_pair"], [7n, "rt_fatal"], [0n, "rt_b_cadr"], [9n, "rt_b_cdr"], [1n, 7n, 0n], [7n, "rt_b_car"], [0n, "rt_b_cddr"], [9n, "rt_b_cdr"], [1n, 7n, 0n], [7n, "rt_b_cdr"], [0n, "rt_b_caar"], [9n, "rt_b_car"], [1n, 7n, 0n], [7n, "rt_b_car"], [0n, "rt_b_cdar"], [9n, "rt_b_car"], [1n, 7n, 0n], [7n, "rt_b_cdr"]];
}

function xaSysLoweredPreds() {
  return [[0n, "rt_b_null"], [0n, "rt_b_not"], [10n, 7n, 7n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_pairp"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 1n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_symbolp"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 3n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_stringp"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_numberp"], [13n, 7n, 7n], [5n, "e", "rt_ret_t"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 6n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_functionp"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 4n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_eq"], [22n, 7n, 6n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"]];
}

function xaSysLoweredLength() {
  return [[0n, "rt_b_length"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_b_length.chkvec"], [2n, 0n, 7n, 6n], [34n, 0n, 3n], [21n], [0n, "rt_b_length.chkvec"], [10n, 0n, 5n], [5n, "ne", "rt_b_length.lst"], [2n, 0n, 7n, -5n], [31n, 0n, 248n], [10n, 0n, 104n], [5n, "e", "rt_b_length.boxed"], [10n, 0n, 120n], [5n, "e", "rt_b_length.raw"], [10n, 0n, 152n], [5n, "ne", "rt_b_length.lst"], [0n, "rt_b_length.raw"], [2n, 0n, 7n, -5n], [35n, 0n, 8n], [12n, 0n, 8n], [21n], [0n, "rt_b_length.boxed"], [2n, 0n, 7n, 3n], [34n, 0n, 3n], [21n], [0n, "rt_b_length.lst"], [4n, 0n, 0n], [0n, "rt_b_length.loop"], [1n, 1n, 7n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "ne", "rt_b_length.done"], [11n, 0n, 8n], [13n, 0n, 504n], [5n, "ne", "rt_b_length.ntk"], [1n, 2n, 0n], [9n, "rt_sandbox_tick"], [1n, 0n, 2n], [0n, "rt_b_length.ntk"], [2n, 7n, 7n, 15n], [7n, "rt_b_length.loop"], [0n, "rt_b_length.done"], [21n]];
}

function xaSysLoweredMember() {
  return [[0n, "rt_b_member"], [0n, "rt_b_member.loop"], [9n, "rt_sandbox_tick"], [1n, 1n, 6n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "ne", "rt_ret_nil"], [2n, 9n, 6n, 7n], [22n, 7n, 9n], [5n, "ne", "rt_b_member.cmp"], [1n, 1n, 7n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "e", "rt_b_member.cmp"], [10n, 1n, 5n], [5n, "ne", "rt_b_member.hit"], [2n, 1n, 7n, -5n], [31n, 1n, 248n], [10n, 1n, 216n], [5n, "e", "rt_b_member.cmp"], [10n, 1n, 56n], [5n, "e", "rt_b_member.cmp"], [10n, 1n, 88n], [5n, "e", "rt_b_member.cmp"], [10n, 1n, 120n], [5n, "e", "rt_b_member.cmp"], [10n, 1n, 104n], [5n, "e", "rt_b_member.cmp"], [10n, 1n, 168n], [5n, "ne", "rt_b_member.hit"], [0n, "rt_b_member.cmp"], [18n, 7n], [18n, 6n], [1n, 6n, 9n], [9n, "rt_equal_bool"], [19n, 6n], [19n, 7n], [10n, 0n, 0n], [5n, "e", "rt_b_member.next"], [0n, "rt_b_member.hit"], [1n, 0n, 6n], [21n], [0n, "rt_b_member.next"], [2n, 6n, 6n, 15n], [7n, "rt_b_member.loop"]];
}

function xaSysLoweredShaCore() {
  return [[0n, "rt_nsec_sha_init"], [15n, 6n, "rt_nsec_sha_h0"], [4n, 1n, 0n], [0n, "rt_nsec_sha_init.si_l"], [44n, 0n, 6n, 1n], [45n, 7n, 1n, 0n], [11n, 1n, 1n], [10n, 1n, 8n], [5n, "l", "rt_nsec_sha_init.si_l"], [4n, 0n, 0n], [3n, 7n, 128n, 0n], [3n, 7n, 136n, 0n], [21n], [0n, "rt_nsec_sha_block_scalar"], [18n, 5n], [1n, 5n, 4n], [12n, 4n, 640n], [3n, 5n, -592n, 7n], [3n, 5n, -600n, 6n], [4n, 9n, 0n], [14n, 8n, 5n, -576n], [0n, "rt_nsec_sha_block_scalar.sb_cp"], [44n, 0n, 7n, 9n], [45n, 8n, 9n, 0n], [11n, 9n, 1n], [10n, 9n, 8n], [5n, "l", "rt_nsec_sha_block_scalar.sb_cp"], [14n, 8n, 5n, -512n], [4n, 9n, 0n], [0n, "rt_nsec_sha_block_scalar.sb_w1"], [1n, 2n, 9n], [34n, 2n, 2n], [2n, 1n, 5n, -600n], [23n, 1n, 2n], [135n, 0n, 1n, 0n], [138n, 0n], [45n, 8n, 9n, 0n], [11n, 9n, 1n], [10n, 9n, 16n], [5n, "l", "rt_nsec_sha_block_scalar.sb_w1"], [0n, "rt_nsec_sha_block_scalar.sb_w2"], [1n, 1n, 9n], [12n, 1n, 15n], [44n, 6n, 8n, 1n], [1n, 0n, 6n], [137n, 0n, 7n], [1n, 1n, 6n], [137n, 1n, 18n], [27n, 0n, 1n], [1n, 1n, 6n], [35n, 1n, 3n], [27n, 0n, 1n], [1n, 1n, 9n], [12n, 1n, 2n], [44n, 6n, 8n, 1n], [1n, 7n, 6n], [137n, 7n, 17n], [1n, 1n, 6n], [137n, 1n, 19n], [27n, 7n, 1n], [1n, 1n, 6n], [35n, 1n, 10n], [27n, 7n, 1n], [23n, 0n, 7n], [1n, 1n, 9n], [12n, 1n, 7n], [44n, 2n, 8n, 1n], [23n, 0n, 2n], [1n, 1n, 9n], [12n, 1n, 16n], [44n, 2n, 8n, 1n], [23n, 0n, 2n], [56n, 0n, 0n], [45n, 8n, 9n, 0n], [11n, 9n, 1n], [10n, 9n, 64n], [5n, "l", "rt_nsec_sha_block_scalar.sb_w2"], [15n, 10n, "rt_nsec_sha_k"], [4n, 9n, 0n], [0n, "rt_nsec_sha_block_scalar.sb_r"], [2n, 6n, 5n, -544n], [1n, 0n, 6n], [137n, 0n, 6n], [1n, 1n, 6n], [137n, 1n, 11n], [27n, 0n, 1n], [1n, 1n, 6n], [137n, 1n, 25n], [27n, 0n, 1n], [2n, 2n, 5n, -536n], [2n, 1n, 5n, -528n], [27n, 2n, 1n], [26n, 2n, 6n], [27n, 2n, 1n], [23n, 0n, 2n], [2n, 2n, 5n, -520n], [23n, 0n, 2n], [44n, 2n, 10n, 9n], [23n, 0n, 2n], [44n, 2n, 8n, 9n], [23n, 0n, 2n], [56n, 0n, 0n], [3n, 5n, -584n, 0n], [2n, 6n, 5n, -576n], [1n, 0n, 6n], [137n, 0n, 2n], [1n, 1n, 6n], [137n, 1n, 13n], [27n, 0n, 1n], [1n, 1n, 6n], [137n, 1n, 22n], [27n, 0n, 1n], [2n, 2n, 5n, -568n], [2n, 1n, 5n, -560n], [1n, 7n, 6n], [26n, 7n, 2n], [25n, 6n, 2n], [26n, 6n, 1n], [25n, 7n, 6n], [23n, 0n, 7n], [2n, 1n, 5n, -584n], [1n, 6n, 0n], [23n, 6n, 1n], [56n, 6n, 6n], [2n, 2n, 5n, -552n], [23n, 2n, 1n], [56n, 2n, 2n], [2n, 0n, 5n, -528n], [3n, 5n, -520n, 0n], [2n, 0n, 5n, -536n], [3n, 5n, -528n, 0n], [2n, 0n, 5n, -544n], [3n, 5n, -536n, 0n], [3n, 5n, -544n, 2n], [2n, 0n, 5n, -560n], [3n, 5n, -552n, 0n], [2n, 0n, 5n, -568n], [3n, 5n, -560n, 0n], [2n, 0n, 5n, -576n], [3n, 5n, -568n, 0n], [3n, 5n, -576n, 6n], [11n, 9n, 1n], [10n, 9n, 64n], [5n, "l", "rt_nsec_sha_block_scalar.sb_r"], [2n, 7n, 5n, -592n], [14n, 8n, 5n, -576n], [4n, 9n, 0n], [0n, "rt_nsec_sha_block_scalar.sb_fin"], [44n, 0n, 7n, 9n], [44n, 2n, 8n, 9n], [23n, 0n, 2n], [56n, 0n, 0n], [45n, 7n, 9n, 0n], [11n, 9n, 1n], [10n, 9n, 8n], [5n, "l", "rt_nsec_sha_block_scalar.sb_fin"], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_sha_update"], [18n, 5n], [1n, 5n, 4n], [12n, 4n, 48n], [3n, 5n, -8n, 7n], [3n, 5n, -16n, 6n], [3n, 5n, -24n, 2n], [2n, 0n, 7n, 128n], [23n, 0n, 2n], [3n, 7n, 128n, 0n], [0n, "rt_nsec_sha_update.su_loop"], [2n, 2n, 5n, -24n], [10n, 2n, 0n], [5n, "e", "rt_nsec_sha_update.su_done"], [2n, 7n, 5n, -8n], [2n, 1n, 7n, 136n], [2n, 6n, 5n, -16n], [10n, 1n, 0n], [5n, "ne", "rt_nsec_sha_update.su_buffered"], [10n, 2n, 64n], [5n, "b", "rt_nsec_sha_update.su_buffered"], [14n, 0n, 6n, 64n], [12n, 2n, 64n], [3n, 5n, -16n, 0n], [3n, 5n, -24n, 2n], [9n, "rt_nsec_sha_block"], [7n, "rt_nsec_sha_update.su_loop"], [0n, "rt_nsec_sha_update.su_buffered"], [4n, 0n, 64n], [24n, 0n, 1n], [22n, 2n, 0n], [5n, "ae", "rt_nsec_sha_update.su_nok"], [1n, 0n, 2n], [0n, "rt_nsec_sha_update.su_nok"], [14n, 8n, 7n, 64n], [23n, 8n, 1n], [1n, 9n, 0n], [4n, 10n, 0n], [0n, "rt_nsec_sha_update.su_cp"], [22n, 10n, 9n], [5n, "ae", "rt_nsec_sha_update.su_cpd"], [40n, 2n, 6n, 10n], [41n, 8n, 10n, 2n], [11n, 10n, 1n], [7n, "rt_nsec_sha_update.su_cp"], [0n, "rt_nsec_sha_update.su_cpd"], [2n, 7n, 5n, -8n], [2n, 1n, 7n, 136n], [23n, 1n, 9n], [3n, 7n, 136n, 1n], [2n, 6n, 5n, -16n], [23n, 6n, 9n], [3n, 5n, -16n, 6n], [2n, 2n, 5n, -24n], [24n, 2n, 9n], [3n, 5n, -24n, 2n], [10n, 1n, 64n], [5n, "ne", "rt_nsec_sha_update.su_loop"], [14n, 6n, 7n, 64n], [9n, "rt_nsec_sha_block"], [2n, 7n, 5n, -8n], [4n, 0n, 0n], [3n, 7n, 136n, 0n], [7n, "rt_nsec_sha_update.su_loop"], [0n, "rt_nsec_sha_update.su_done"], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_sha_final"], [18n, 5n], [1n, 5n, 4n], [12n, 4n, 16n], [3n, 5n, -8n, 7n], [3n, 5n, -16n, 6n], [14n, 6n, 7n, 64n], [2n, 1n, 7n, 136n], [4n, 0n, 128n], [41n, 6n, 1n, 0n], [11n, 1n, 1n], [14n, 9n, 6n, 56n], [10n, 1n, 56n], [5n, "be", "rt_nsec_sha_final.sf_pad"], [14n, 9n, 6n, 64n], [0n, "rt_nsec_sha_final.sf_pad"], [1n, 8n, 6n], [23n, 8n, 1n], [14n, 10n, 9n, -8n], [4n, 0n, 0n], [0n, "rt_nsec_sha_final.sf_zero_words"], [22n, 8n, 10n], [5n, "a", "rt_nsec_sha_final.sf_zero_bytes"], [3n, 8n, 0n, 0n], [11n, 8n, 8n], [7n, "rt_nsec_sha_final.sf_zero_words"], [0n, "rt_nsec_sha_final.sf_zero_bytes"], [22n, 8n, 9n], [5n, "ae", "rt_nsec_sha_final.sf_zero_done"], [39n, 8n, 0n, 0n], [11n, 8n, 1n], [7n, "rt_nsec_sha_final.sf_zero_bytes"], [0n, "rt_nsec_sha_final.sf_zero_done"], [14n, 1n, 6n, 56n], [22n, 9n, 1n], [5n, "e", "rt_nsec_sha_final.sf_len"], [9n, "rt_nsec_sha_block"], [2n, 7n, 5n, -8n], [14n, 6n, 7n, 64n], [4n, 1n, 0n], [14n, 9n, 6n, 56n], [7n, "rt_nsec_sha_final.sf_pad"], [0n, "rt_nsec_sha_final.sf_len"], [2n, 0n, 7n, 128n], [34n, 0n, 3n], [1n, 1n, 0n], [35n, 1n, 32n], [138n, 1n], [138n, 0n], [136n, 6n, 56n, 1n], [136n, 6n, 60n, 0n], [9n, "rt_nsec_sha_block"], [2n, 7n, 5n, -8n], [2n, 8n, 5n, -16n], [4n, 9n, 0n], [0n, "rt_nsec_sha_final.sf_out"], [44n, 0n, 7n, 9n], [1n, 1n, 9n], [34n, 1n, 2n], [23n, 1n, 8n], [138n, 0n], [136n, 1n, 0n, 0n], [11n, 9n, 1n], [10n, 9n, 8n], [5n, "l", "rt_nsec_sha_final.sf_out"], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_hmac"], [18n, 5n], [1n, 5n, 4n], [12n, 4n, 352n], [3n, 5n, -312n, 7n], [3n, 5n, -320n, 6n], [3n, 5n, -328n, 2n], [3n, 5n, -336n, 1n], [3n, 5n, -344n, 8n], [4n, 0n, 0n], [14n, 9n, 5n, -208n], [4n, 10n, 0n], [0n, "rt_nsec_hmac.hm_z"], [45n, 9n, 10n, 0n], [11n, 10n, 1n], [10n, 10n, 8n], [5n, "l", "rt_nsec_hmac.hm_z"], [2n, 6n, 5n, -320n], [10n, 6n, 64n], [5n, "le", "rt_nsec_hmac.hm_short"], [14n, 7n, 5n, -144n], [9n, "rt_nsec_sha_init"], [14n, 7n, 5n, -144n], [2n, 6n, 5n, -312n], [2n, 2n, 5n, -320n], [9n, "rt_nsec_sha_update"], [14n, 7n, 5n, -144n], [14n, 6n, 5n, -208n], [9n, "rt_nsec_sha_final"], [7n, "rt_nsec_hmac.hm_pad"], [0n, "rt_nsec_hmac.hm_short"], [2n, 7n, 5n, -312n], [2n, 6n, 5n, -320n], [14n, 8n, 5n, -208n], [4n, 10n, 0n], [0n, "rt_nsec_hmac.hm_cp"], [22n, 10n, 6n], [5n, "ae", "rt_nsec_hmac.hm_pad"], [40n, 2n, 7n, 10n], [41n, 8n, 10n, 2n], [11n, 10n, 1n], [7n, "rt_nsec_hmac.hm_cp"], [0n, "rt_nsec_hmac.hm_pad"], [14n, 8n, 5n, -208n], [14n, 9n, 5n, -272n], [4n, 10n, 0n], [0n, "rt_nsec_hmac.hm_ip"], [40n, 0n, 8n, 10n], [33n, 0n, 54n], [41n, 9n, 10n, 0n], [11n, 10n, 1n], [10n, 10n, 64n], [5n, "l", "rt_nsec_hmac.hm_ip"], [14n, 7n, 5n, -144n], [9n, "rt_nsec_sha_init"], [14n, 7n, 5n, -144n], [14n, 6n, 5n, -272n], [4n, 2n, 64n], [9n, "rt_nsec_sha_update"], [14n, 7n, 5n, -144n], [2n, 6n, 5n, -328n], [2n, 2n, 5n, -336n], [9n, "rt_nsec_sha_update"], [14n, 7n, 5n, -144n], [14n, 6n, 5n, -304n], [9n, "rt_nsec_sha_final"], [14n, 8n, 5n, -208n], [14n, 9n, 5n, -272n], [4n, 10n, 0n], [0n, "rt_nsec_hmac.hm_op"], [40n, 0n, 8n, 10n], [33n, 0n, 92n], [41n, 9n, 10n, 0n], [11n, 10n, 1n], [10n, 10n, 64n], [5n, "l", "rt_nsec_hmac.hm_op"], [14n, 7n, 5n, -144n], [9n, "rt_nsec_sha_init"], [14n, 7n, 5n, -144n], [14n, 6n, 5n, -272n], [4n, 2n, 64n], [9n, "rt_nsec_sha_update"], [14n, 7n, 5n, -144n], [14n, 6n, 5n, -304n], [4n, 2n, 32n], [9n, "rt_nsec_sha_update"], [14n, 7n, 5n, -144n], [2n, 6n, 5n, -344n], [9n, "rt_nsec_sha_final"], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_ct_eq"], [4n, 0n, 0n], [0n, "rt_nsec_ct_eq.ce_l"], [10n, 2n, 0n], [5n, "e", "rt_nsec_ct_eq.ce_d"], [38n, 1n, 7n, 0n], [38n, 8n, 6n, 0n], [27n, 1n, 8n], [25n, 0n, 1n], [11n, 7n, 1n], [11n, 6n, 1n], [12n, 2n, 1n], [7n, "rt_nsec_ct_eq.ce_l"], [0n, "rt_nsec_ct_eq.ce_d"], [10n, 0n, 0n], [5n, "ne", "rt_nsec_ct_eq.ce_ne"], [4n, 0n, 1n], [21n], [0n, "rt_nsec_ct_eq.ce_ne"], [4n, 0n, 0n], [21n]];
}

function xaSysLoweredShaBuiltins() {
  return [[0n, "rt_b_sha256"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_bytes_notstr"], [70n, 0n, 320n], [10n, 0n, 2n], [5n, "ne", "rt_nsec_bs1_ok"], [2n, 1n, 7n, 6n], [35n, 1n, 6n], [11n, 1n, 1n], [70n, 0n, 328n], [24n, 0n, 1n], [71n, 328n, 0n], [5n, "l", "rt_sandbox_fuel_err"], [0n, "rt_nsec_bs1_ok"], [18n, 5n], [1n, 5n, 4n], [20n, 4n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [12n, 4n, 16n], [3n, 5n, -40n, 7n], [4n, 7n, 56n], [9n, "rt_alloc"], [4n, 2n, 14352n], [3n, 0n, 0n, 2n], [4n, 2n, 32n], [3n, 0n, 8n, 2n], [4n, 2n, 0n], [3n, 0n, 48n, 2n], [3n, 5n, -48n, 0n], [12n, 4n, 160n], [1n, 7n, 4n], [3n, 5n, -56n, 7n], [9n, "rt_nsec_sha_init"], [2n, 7n, 5n, -56n], [2n, 0n, 5n, -40n], [14n, 6n, 0n, 14n], [2n, 2n, 0n, 6n], [9n, "rt_nsec_sha_update"], [2n, 7n, 5n, -56n], [2n, 6n, 5n, -48n], [11n, 6n, 16n], [9n, "rt_nsec_sha_final"], [2n, 0n, 5n, -48n], [11n, 0n, 2n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_hmac_sha256"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_bytes_notstr"], [1n, 0n, 6n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_bytes_notstr"], [70n, 0n, 320n], [10n, 0n, 2n], [5n, "ne", "rt_nsec_bs2_ok"], [2n, 1n, 7n, 6n], [2n, 2n, 6n, 6n], [23n, 1n, 2n], [35n, 1n, 6n], [11n, 1n, 1n], [70n, 0n, 328n], [24n, 0n, 1n], [71n, 328n, 0n], [5n, "l", "rt_sandbox_fuel_err"], [0n, "rt_nsec_bs2_ok"], [18n, 5n], [1n, 5n, 4n], [20n, 5n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [20n, 7n], [12n, 4n, 16n], [3n, 5n, -40n, 7n], [3n, 5n, -48n, 6n], [4n, 7n, 56n], [9n, "rt_alloc"], [4n, 2n, 14352n], [3n, 0n, 0n, 2n], [4n, 2n, 32n], [3n, 0n, 8n, 2n], [4n, 2n, 0n], [3n, 0n, 48n, 2n], [3n, 5n, -56n, 0n], [2n, 0n, 5n, -40n], [14n, 7n, 0n, 14n], [2n, 6n, 0n, 6n], [2n, 0n, 5n, -48n], [14n, 2n, 0n, 14n], [2n, 1n, 0n, 6n], [2n, 8n, 5n, -56n], [11n, 8n, 16n], [9n, "rt_nsec_hmac"], [2n, 0n, 5n, -56n], [11n, 0n, 2n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredListBulk() {
  return [[0n, "rt_b_list"], [10n, 7n, 0n], [5n, "le", "rt_ret_nil"], [10n, 7n, 33554432n], [5n, "a", "rt_prim_oob"], [77n, 8n, 7n, 24n], [1n, 9n, 12n], [23n, 9n, 8n], [22n, 9n, 13n], [5n, "a", "rt_bl_slow"], [14n, 0n, 12n, 1n], [1n, 10n, 12n], [1n, 12n, 9n], [4n, 11n, 6152n], [4n, 1n, 0n], [1n, 2n, 7n], [12n, 2n, 1n], [0n, "rt_b_list.fast"], [3n, 10n, 0n, 11n], [44n, 8n, 6n, 1n], [3n, 10n, 8n, 8n], [22n, 1n, 2n], [5n, "e", "rt_b_list.last"], [14n, 9n, 10n, 25n], [3n, 10n, 16n, 9n], [11n, 10n, 24n], [11n, 1n, 1n], [7n, "rt_b_list.fast"], [0n, "rt_b_list.last"], [4n, 9n, 7n], [3n, 10n, 16n, 9n], [21n], [0n, "rt_bl_slow"], [18n, 5n], [1n, 5n, 4n], [20n, 4n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [12n, 4n, 16n], [3n, 5n, -48n, 7n], [3n, 5n, -56n, 6n], [4n, 0n, 7n], [3n, 5n, -40n, 0n], [0n, "rt_bl_slow.L0"], [2n, 1n, 5n, -48n], [10n, 1n, 0n], [5n, "le", "rt_bl_slow.L1"], [12n, 1n, 1n], [3n, 5n, -48n, 1n], [2n, 8n, 5n, -56n], [44n, 7n, 8n, 1n], [2n, 6n, 5n, -40n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [7n, "rt_bl_slow.L0"], [0n, "rt_bl_slow.L1"], [2n, 0n, 5n, -40n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredReverse() {
  return [[0n, "rt_b_reverse"], [70n, 0n, 320n], [10n, 0n, 2n], [5n, "e", "rt_rev_slow"], [1n, 8n, 7n], [4n, 9n, 0n], [0n, "rt_b_reverse.L0"], [1n, 1n, 8n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "ne", "rt_b_reverse.L1"], [11n, 9n, 1n], [2n, 8n, 8n, 15n], [7n, "rt_b_reverse.L0"], [0n, "rt_b_reverse.L1"], [10n, 9n, 0n], [5n, "e", "rt_ret_nil"], [10n, 9n, 33554432n], [5n, "a", "rt_rev_slow"], [77n, 8n, 9n, 24n], [1n, 10n, 12n], [23n, 10n, 8n], [22n, 10n, 13n], [5n, "a", "rt_rev_slow"], [1n, 2n, 12n], [1n, 12n, 10n], [4n, 11n, 6152n], [4n, 0n, 7n], [0n, "rt_b_reverse.fast"], [2n, 1n, 7n, 7n], [2n, 7n, 7n, 15n], [3n, 2n, 0n, 11n], [3n, 2n, 8n, 1n], [3n, 2n, 16n, 0n], [14n, 0n, 2n, 1n], [11n, 2n, 24n], [12n, 9n, 1n], [5n, "ne", "rt_b_reverse.fast"], [21n], [0n, "rt_rev_slow"], [18n, 5n], [1n, 5n, 4n], [20n, 5n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [20n, 7n], [3n, 5n, -40n, 7n], [4n, 0n, 7n], [3n, 5n, -48n, 0n], [0n, "rt_rev_slow.L0"], [9n, "rt_sandbox_tick"], [2n, 8n, 5n, -40n], [1n, 1n, 8n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "ne", "rt_rev_slow.L1"], [2n, 7n, 8n, 7n], [2n, 2n, 8n, 15n], [3n, 5n, -40n, 2n], [2n, 6n, 5n, -48n], [9n, "rt_b_cons"], [3n, 5n, -48n, 0n], [7n, "rt_rev_slow.L0"], [0n, "rt_rev_slow.L1"], [2n, 0n, 5n, -48n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredFbipReverse() {
  return [[0n, "rt_fbip_reverse"], [70n, 0n, 320n], [10n, 0n, 2n], [5n, "e", "rt_rev_slow"], [4n, 0n, 7n], [70n, 8n, 16n], [70n, 10n, 65488n], [22n, 8n, 10n], [76n, "b", 8n, 10n], [70n, 9n, 24n], [0n, "rt_fbip_reverse.L0"], [1n, 1n, 7n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "ne", "rt_fbip_reverse.L1"], [14n, 10n, 7n, -1n], [22n, 10n, 8n], [5n, "b", "rt_frev_copy"], [22n, 10n, 9n], [5n, "ae", "rt_frev_copy"], [2n, 1n, 7n, 15n], [3n, 7n, 15n, 0n], [1n, 0n, 7n], [1n, 7n, 1n], [7n, "rt_fbip_reverse.L0"], [0n, "rt_fbip_reverse.L1"], [21n], [0n, "rt_frev_copy"], [18n, 5n], [1n, 5n, 4n], [20n, 5n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [20n, 7n], [3n, 5n, -40n, 7n], [3n, 5n, -48n, 0n], [0n, "rt_frev_copy.L0"], [9n, "rt_sandbox_tick"], [2n, 8n, 5n, -40n], [1n, 1n, 8n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "ne", "rt_frev_copy.L1"], [2n, 7n, 8n, 7n], [2n, 2n, 8n, 15n], [3n, 5n, -40n, 2n], [2n, 6n, 5n, -48n], [9n, "rt_b_cons"], [3n, 5n, -48n, 0n], [7n, "rt_frev_copy.L0"], [0n, "rt_frev_copy.L1"], [2n, 0n, 5n, -48n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredNthElt() {
  return [[0n, "rt_b_nth"], [13n, 7n, 7n], [5n, "ne", "rt_err_not_num"], [36n, 7n, 3n], [10n, 7n, 0n], [5n, "l", "rt_ret_nil"], [0n, "rt_b_nth.loop"], [1n, 1n, 6n], [31n, 1n, 7n], [10n, 1n, 1n], [5n, "ne", "rt_ret_nil"], [10n, 7n, 0n], [5n, "e", "rt_b_nth.hit"], [13n, 7n, 63n], [5n, "ne", "rt_b_nth.ntk"], [9n, "rt_sandbox_tick"], [0n, "rt_b_nth.ntk"], [12n, 7n, 1n], [2n, 6n, 6n, 15n], [7n, "rt_b_nth.loop"], [0n, "rt_b_nth.hit"], [2n, 0n, 6n, 7n], [21n], [0n, "rt_b_elt"], [13n, 6n, 7n], [5n, "ne", "rt_err_not_num"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "e", "rt_b_string_ref"], [10n, 0n, 5n], [5n, "ne", "rt_b_elt.lst"], [2n, 0n, 7n, -5n], [31n, 0n, 248n], [10n, 0n, 104n], [5n, "e", "rt_b_vec_ref"], [0n, "rt_b_elt.lst"], [1n, 0n, 7n], [1n, 7n, 6n], [1n, 6n, 0n], [7n, "rt_b_nth"]];
}

function xaSysLoweredVecHead() {
  return [[0n, "rt_prim_oob"], [15n, 7n, "rt_msg_oob"], [7n, "rt_fatal"], [0n, "rt_vec_rem_chk"], [70n, 8n, 16n], [22n, 7n, 8n], [5n, "b", "rt_vec_rem_chk.tenured"], [70n, 8n, 24n], [22n, 7n, 8n], [5n, "b", "rt_vec_rem_chk.done"], [0n, "rt_vec_rem_chk.tenured"], [18n, 7n], [2n, 1n, 7n, 8n], [14n, 8n, 7n, 16n], [34n, 1n, 3n], [23n, 1n, 8n], [0n, "rt_vec_rem_chk.L0"], [22n, 8n, 1n], [5n, "ae", "rt_vec_rem_chk.L1"], [18n, 8n], [18n, 1n], [1n, 7n, 8n], [2n, 6n, 8n, 0n], [9n, "rt_rem_slot"], [19n, 1n], [19n, 8n], [11n, 8n, 8n], [7n, "rt_vec_rem_chk.L0"], [0n, "rt_vec_rem_chk.L1"], [19n, 7n], [0n, "rt_vec_rem_chk.done"], [14n, 0n, 7n, 5n], [21n]];
}

function xaSysLoweredVecRef() {
  return [[0n, "rt_b_vec_ref"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 5n], [5n, "ne", "rt_err_vref_bad"], [2n, 0n, 7n, -5n], [31n, 0n, 248n], [10n, 0n, 104n], [5n, "e", "rt_b_vec_ref.k104"], [10n, 0n, 120n], [5n, "e", "rt_vref_f64s"], [10n, 0n, 152n], [5n, "e", "rt_vref_i64s"], [7n, "rt_err_vref_bad"], [0n, "rt_b_vec_ref.k104"], [13n, 6n, 7n], [5n, "ne", "rt_prim_oob"], [36n, 6n, 3n], [2n, 1n, 7n, 3n], [10n, 6n, 0n], [5n, "ge", "rt_b_vec_ref.L0"], [23n, 6n, 1n], [0n, "rt_b_vec_ref.L0"], [10n, 6n, 0n], [5n, "l", "rt_prim_oob"], [22n, 6n, 1n], [5n, "ge", "rt_prim_oob"], [14n, 8n, 7n, 11n], [44n, 0n, 8n, 6n], [21n]];
}

function xaSysLoweredVecLenp() {
  return [[0n, "rt_b_vec_len"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 5n], [5n, "ne", "rt_prim_oob"], [2n, 0n, 7n, -5n], [31n, 0n, 248n], [10n, 0n, 104n], [5n, "e", "rt_b_vec_len.k104"], [10n, 0n, 120n], [5n, "e", "rt_b_vec_len.raws"], [10n, 0n, 152n], [5n, "ne", "rt_prim_oob"], [0n, "rt_b_vec_len.raws"], [2n, 0n, 7n, -5n], [35n, 0n, 8n], [12n, 0n, 8n], [21n], [0n, "rt_b_vec_len.k104"], [2n, 0n, 7n, 3n], [34n, 0n, 3n], [21n], [0n, "rt_b_vecp"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 5n], [5n, "ne", "rt_ret_nil"], [2n, 0n, 7n, -5n], [31n, 0n, 248n], [10n, 0n, 104n], [5n, "e", "rt_ret_t"], [10n, 0n, 120n], [5n, "e", "rt_ret_t"], [10n, 0n, 152n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"]];
}

function xaSysLoweredNsecEnv() {
  return [[0n, "rt_nsec_env_get"], [16n, 8n, "rt_cli_envp"], [10n, 8n, 0n], [5n, "e", "rt_nsec_env_get.env_none"], [0n, "rt_nsec_env_get.env_next"], [2n, 9n, 8n, 0n], [10n, 9n, 0n], [5n, "e", "rt_nsec_env_get.env_none"], [11n, 8n, 8n], [1n, 10n, 7n], [1n, 11n, 6n], [0n, "rt_nsec_env_get.env_cmp"], [10n, 11n, 0n], [5n, "e", "rt_nsec_env_get.env_hit"], [38n, 0n, 9n, 0n], [38n, 2n, 10n, 0n], [22n, 0n, 2n], [5n, "ne", "rt_nsec_env_get.env_next"], [11n, 9n, 1n], [11n, 10n, 1n], [12n, 11n, 1n], [7n, "rt_nsec_env_get.env_cmp"], [0n, "rt_nsec_env_get.env_hit"], [1n, 0n, 9n], [4n, 2n, 0n], [0n, "rt_nsec_env_get.env_len"], [38n, 1n, 9n, 0n], [10n, 1n, 0n], [5n, "e", "rt_nsec_env_get.env_done"], [11n, 9n, 1n], [11n, 2n, 1n], [7n, "rt_nsec_env_get.env_len"], [0n, "rt_nsec_env_get.env_done"], [21n], [0n, "rt_nsec_env_get.env_none"], [4n, 0n, 0n], [4n, 2n, 0n], [21n]];
}

function xaSysLoweredNsecCookie() {
  return [[0n, "rt_nsec_cookie"], [15n, 7n, "rt_nsec_ck_key"], [4n, 6n, 18n], [9n, "rt_nsec_env_get"], [10n, 0n, 0n], [5n, "e", "rt_nsec_cookie.ck_bad"], [10n, 2n, 16n], [5n, "l", "rt_nsec_cookie.ck_bad"], [10n, 2n, 256n], [5n, "g", "rt_nsec_cookie.ck_bad"], [21n], [0n, "rt_nsec_cookie.ck_bad"], [4n, 0n, 0n], [4n, 2n, 0n], [21n], [0n, "rt_nsec_cookie_req"], [9n, "rt_nsec_cookie"], [10n, 0n, 0n], [5n, "e", "rt_nsec_cookie_req.ck_fatal"], [21n], [0n, "rt_nsec_cookie_req.ck_fatal"], [15n, 7n, "rt_nsec_msg_ck"], [7n, "rt_fatal"], [0n, "rt_nsec_bind_addr"], [15n, 7n, "rt_nsec_bind_key"], [4n, 6n, 16n], [9n, "rt_nsec_env_get"], [10n, 0n, 0n], [5n, "e", "rt_nsec_bind_addr.ba_def"], [1n, 7n, 0n], [1n, 6n, 2n], [9n, "rt_parse_ipv4"], [10n, 0n, 0n], [5n, "l", "rt_nsec_bind_addr.ba_bad"], [21n], [0n, "rt_nsec_bind_addr.ba_def"], [4n, 0n, 16777343n], [21n], [0n, "rt_nsec_bind_addr.ba_bad"], [15n, 7n, "rt_nsec_msg_bind"], [7n, "rt_fatal"]];
}

function xaSysLoweredNsecMac() {
  return [[0n, "rt_nsec_mac"], [18n, 5n], [1n, 5n, 4n], [12n, 4n, 112n], [3n, 5n, -96n, 1n], [2n, 0n, 7n, 0n], [3n, 5n, -80n, 0n], [2n, 0n, 6n, 0n], [3n, 5n, -72n, 0n], [2n, 0n, 6n, 8n], [3n, 5n, -64n, 0n], [2n, 0n, 6n, 16n], [3n, 5n, -56n, 0n], [2n, 0n, 6n, 24n], [3n, 5n, -48n, 0n], [2n, 0n, 2n, 0n], [3n, 5n, -40n, 0n], [2n, 0n, 2n, 8n], [3n, 5n, -32n, 0n], [2n, 0n, 2n, 16n], [3n, 5n, -24n, 0n], [2n, 0n, 2n, 24n], [3n, 5n, -16n, 0n], [9n, "rt_nsec_cookie"], [10n, 0n, 0n], [5n, "e", "rt_nsec_mac.mac_f"], [1n, 7n, 0n], [1n, 6n, 2n], [14n, 2n, 5n, -80n], [4n, 1n, 72n], [2n, 8n, 5n, -96n], [9n, "rt_nsec_hmac"], [4n, 0n, 1n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_mac.mac_f"], [4n, 0n, 0n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredNsecServerHs() {
  return [[0n, "rt_nsec_server_hs"], [18n, 5n], [1n, 5n, 4n], [12n, 4n, 224n], [3n, 5n, -8n, 7n], [4n, 0n, 5n], [3n, 5n, -32n, 0n], [4n, 0n, 0n], [3n, 5n, -24n, 0n], [2n, 7n, 5n, -8n], [4n, 6n, 1n], [4n, 2n, 20n], [14n, 10n, 5n, -32n], [4n, 8n, 16n], [4n, 0n, 54n], [53n], [10n, 0n, 0n], [5n, "ne", "rt_nsec_server_hs.shs_f"], [9n, "rt_nsec_cookie"], [10n, 0n, 0n], [5n, "e", "rt_nsec_server_hs.shs_f"], [16n, 0n, "rt_nsec_magic"], [3n, 5n, -80n, 0n], [14n, 7n, 5n, -72n], [4n, 6n, 32n], [4n, 2n, 0n], [4n, 0n, 318n], [53n], [10n, 0n, 32n], [5n, "ne", "rt_nsec_server_hs.shs_f"], [2n, 7n, 5n, -8n], [14n, 6n, 5n, -80n], [4n, 2n, 40n], [9n, "rt_write_all"], [10n, 0n, 0n], [5n, "ne", "rt_nsec_server_hs.shs_f"], [2n, 7n, 5n, -8n], [14n, 6n, 5n, -144n], [4n, 2n, 64n], [4n, 10n, 256n], [4n, 8n, 0n], [4n, 9n, 0n], [0n, "rt_nsec_server_hs.shs_rd"], [4n, 0n, 45n], [53n], [10n, 0n, -4n], [5n, "e", "rt_nsec_server_hs.shs_rd"], [10n, 0n, 64n], [5n, "ne", "rt_nsec_server_hs.shs_f"], [15n, 7n, "rt_nsec_lbl_c"], [14n, 6n, 5n, -72n], [14n, 2n, 5n, -144n], [14n, 1n, 5n, -176n], [9n, "rt_nsec_mac"], [10n, 0n, 1n], [5n, "ne", "rt_nsec_server_hs.shs_f"], [14n, 7n, 5n, -176n], [14n, 6n, 5n, -112n], [4n, 2n, 32n], [9n, "rt_nsec_ct_eq"], [10n, 0n, 1n], [5n, "ne", "rt_nsec_server_hs.shs_f"], [15n, 7n, "rt_nsec_lbl_s"], [14n, 6n, 5n, -144n], [14n, 2n, 5n, -72n], [14n, 1n, 5n, -208n], [9n, "rt_nsec_mac"], [10n, 0n, 1n], [5n, "ne", "rt_nsec_server_hs.shs_f"], [2n, 7n, 5n, -8n], [9n, "rt_hs_rel"], [10n, 0n, 0n], [5n, "e", "rt_nsec_server_hs.shs_f"], [15n, 8n, "rt_tcp_conn_cnt"], [4n, 1n, 1n], [72n, 8n, 0n, 1n], [10n, 1n, 128n], [5n, "ae", "rt_nsec_server_hs.shs_cap"], [2n, 7n, 5n, -8n], [14n, 6n, 5n, -208n], [4n, 2n, 32n], [9n, "rt_write_all"], [10n, 0n, 0n], [5n, "ne", "rt_nsec_server_hs.shs_fd"], [4n, 0n, 30n], [3n, 5n, -32n, 0n], [4n, 0n, 0n], [3n, 5n, -24n, 0n], [2n, 7n, 5n, -8n], [4n, 6n, 1n], [4n, 2n, 20n], [14n, 10n, 5n, -32n], [4n, 8n, 16n], [4n, 0n, 54n], [53n], [10n, 0n, 0n], [5n, "ne", "rt_nsec_server_hs.shs_fd"], [4n, 0n, 1n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_server_hs.shs_cap"], [15n, 8n, "rt_tcp_conn_cnt"], [4n, 1n, -1n], [72n, 8n, 0n, 1n], [2n, 7n, 5n, -8n], [15n, 6n, "rt_nsec_magic"], [4n, 2n, 8n], [9n, "rt_write_all"], [7n, "rt_nsec_server_hs.shs_f"], [0n, "rt_nsec_server_hs.shs_fd"], [15n, 8n, "rt_tcp_conn_cnt"], [4n, 1n, -1n], [72n, 8n, 0n, 1n], [0n, "rt_nsec_server_hs.shs_f"], [4n, 0n, 0n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredNsecClientHs() {
  return [[0n, "rt_nsec_client_hs"], [18n, 5n], [1n, 5n, 4n], [12n, 4n, 224n], [3n, 5n, -8n, 7n], [4n, 0n, 5n], [3n, 5n, -32n, 0n], [4n, 0n, 0n], [3n, 5n, -24n, 0n], [2n, 7n, 5n, -8n], [4n, 6n, 1n], [4n, 2n, 20n], [14n, 10n, 5n, -32n], [4n, 8n, 16n], [4n, 0n, 54n], [53n], [10n, 0n, 0n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [9n, "rt_nsec_cookie"], [10n, 0n, 0n], [5n, "e", "rt_nsec_client_hs.chs_f"], [2n, 7n, 5n, -8n], [14n, 6n, 5n, -80n], [4n, 2n, 40n], [4n, 10n, 256n], [4n, 8n, 0n], [4n, 9n, 0n], [0n, "rt_nsec_client_hs.chs_rd1"], [4n, 0n, 45n], [53n], [10n, 0n, -4n], [5n, "e", "rt_nsec_client_hs.chs_rd1"], [10n, 0n, 40n], [5n, "ne", "rt_nsec_client_hs.chs_ng"], [2n, 0n, 5n, -80n], [16n, 1n, "rt_nsec_magic"], [22n, 0n, 1n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [14n, 7n, 5n, -144n], [4n, 6n, 32n], [4n, 2n, 0n], [4n, 0n, 318n], [53n], [10n, 0n, 32n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [15n, 7n, "rt_nsec_lbl_c"], [14n, 6n, 5n, -72n], [14n, 2n, 5n, -144n], [14n, 1n, 5n, -112n], [9n, "rt_nsec_mac"], [10n, 0n, 1n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [2n, 7n, 5n, -8n], [14n, 6n, 5n, -144n], [4n, 2n, 64n], [9n, "rt_write_all"], [10n, 0n, 0n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [2n, 7n, 5n, -8n], [14n, 6n, 5n, -208n], [4n, 2n, 32n], [4n, 10n, 256n], [4n, 8n, 0n], [4n, 9n, 0n], [0n, "rt_nsec_client_hs.chs_rd2"], [4n, 0n, 45n], [53n], [10n, 0n, -4n], [5n, "e", "rt_nsec_client_hs.chs_rd2"], [10n, 0n, 32n], [5n, "ne", "rt_nsec_client_hs.chs_r2"], [15n, 7n, "rt_nsec_lbl_s"], [14n, 6n, 5n, -144n], [14n, 2n, 5n, -72n], [14n, 1n, 5n, -176n], [9n, "rt_nsec_mac"], [10n, 0n, 1n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [14n, 7n, 5n, -176n], [14n, 6n, 5n, -208n], [4n, 2n, 32n], [9n, "rt_nsec_ct_eq"], [10n, 0n, 1n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [4n, 0n, 0n], [3n, 5n, -32n, 0n], [4n, 0n, 0n], [3n, 5n, -24n, 0n], [2n, 7n, 5n, -8n], [4n, 6n, 1n], [4n, 2n, 20n], [14n, 10n, 5n, -32n], [4n, 8n, 16n], [4n, 0n, 54n], [53n], [10n, 0n, 0n], [5n, "ne", "rt_nsec_client_hs.chs_f"], [4n, 0n, 1n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_client_hs.chs_ng"], [10n, 0n, 0n], [5n, "e", "rt_nsec_client_hs.chs_c2"], [5n, "g", "rt_nsec_client_hs.chs_c4"], [10n, 0n, -11n], [5n, "e", "rt_nsec_client_hs.chs_c3"], [4n, 0n, 5n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_client_hs.chs_c2"], [4n, 0n, 2n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_client_hs.chs_c3"], [4n, 0n, 3n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_client_hs.chs_c4"], [4n, 0n, 4n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_client_hs.chs_r2"], [10n, 0n, 0n], [5n, "le", "rt_nsec_client_hs.chs_f"], [4n, 0n, 2n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_nsec_client_hs.chs_f"], [4n, 0n, 0n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredHsSlots() {
  return [[0n, "rt_hs_reg"], [15n, 8n, "rt_hs_slots"], [4n, 9n, 0n], [0n, "rt_hs_reg.scan"], [10n, 9n, 32n], [5n, "ge", "rt_hs_reg.ev"], [1n, 10n, 9n], [34n, 10n, 3n], [23n, 10n, 8n], [2n, 0n, 10n, 0n], [10n, 0n, 0n], [5n, "ne", "rt_hs_reg.nx"], [14n, 1n, 7n, 1n], [74n, 10n, 0n, 1n], [5n, "e", "rt_hs_reg.ok"], [0n, "rt_hs_reg.nx"], [11n, 9n, 1n], [7n, "rt_hs_reg.scan"], [0n, "rt_hs_reg.ok"], [4n, 0n, 1n], [21n], [0n, "rt_hs_reg.ev"], [15n, 10n, "rt_hs_next"], [4n, 1n, 1n], [72n, 10n, 0n, 1n], [31n, 1n, 31n], [1n, 9n, 1n], [4n, 2n, 0n], [0n, "rt_hs_reg.evl"], [10n, 2n, 32n], [5n, "ge", "rt_hs_reg.fail"], [1n, 10n, 9n], [34n, 10n, 3n], [23n, 10n, 8n], [2n, 0n, 10n, 0n], [10n, 0n, 0n], [5n, "e", "rt_hs_reg"], [4n, 1n, 1n], [34n, 1n, 40n], [22n, 0n, 1n], [5n, "ae", "rt_hs_reg.evn"], [25n, 1n, 0n], [74n, 10n, 0n, 1n], [5n, "ne", "rt_hs_reg.evr"], [18n, 7n], [18n, 2n], [1n, 7n, 0n], [12n, 7n, 1n], [4n, 6n, 2n], [4n, 0n, 48n], [53n], [19n, 2n], [19n, 7n], [2n, 0n, 10n, 0n], [1n, 1n, 0n], [4n, 6n, 1n], [34n, 6n, 40n], [23n, 1n, 6n], [74n, 10n, 0n, 1n], [4n, 9n, 100000n], [0n, "rt_hs_reg.wt"], [2n, 0n, 10n, 0n], [10n, 0n, 0n], [5n, "e", "rt_hs_reg.fr"], [4n, 0n, 24n], [53n], [12n, 9n, 1n], [5n, "ne", "rt_hs_reg.wt"], [0n, "rt_hs_reg.fail"], [4n, 0n, 0n], [21n], [0n, "rt_hs_reg.fr"], [14n, 1n, 7n, 1n], [4n, 0n, 0n], [74n, 10n, 0n, 1n], [5n, "ne", "rt_hs_reg"], [4n, 0n, 1n], [21n], [0n, "rt_hs_reg.evr"], [11n, 2n, 1n], [7n, "rt_hs_reg.evl"], [0n, "rt_hs_reg.evn"], [11n, 9n, 1n], [31n, 9n, 31n], [11n, 2n, 1n], [7n, "rt_hs_reg.evl"]];
}

function xaSysLoweredHsRel() {
  return [[0n, "rt_hs_rel"], [15n, 8n, "rt_hs_slots"], [4n, 9n, 0n], [0n, "rt_hs_rel.s"], [10n, 9n, 32n], [5n, "ge", "rt_hs_rel.nf"], [1n, 10n, 9n], [34n, 10n, 3n], [23n, 10n, 8n], [2n, 0n, 10n, 0n], [0n, "rt_hs_rel.ex"], [14n, 1n, 7n, 1n], [22n, 0n, 1n], [5n, "e", "rt_hs_rel.hs"], [4n, 2n, 1n], [34n, 2n, 40n], [25n, 2n, 1n], [22n, 0n, 2n], [5n, "e", "rt_hs_rel.ev"], [4n, 2n, 1n], [34n, 2n, 41n], [25n, 2n, 1n], [22n, 0n, 2n], [5n, "e", "rt_hs_rel.dn"], [11n, 9n, 1n], [7n, "rt_hs_rel.s"], [0n, "rt_hs_rel.hs"], [4n, 2n, 0n], [74n, 10n, 0n, 2n], [5n, "ne", "rt_hs_rel.ex"], [4n, 0n, 1n], [21n], [0n, "rt_hs_rel.ev"], [4n, 0n, 24n], [53n], [2n, 0n, 10n, 0n], [7n, "rt_hs_rel.ex"], [0n, "rt_hs_rel.dn"], [4n, 2n, 0n], [73n, 10n, 0n, 2n], [0n, "rt_hs_rel.nf"], [4n, 0n, 0n], [21n]];
}

function xaSysLoweredOsCold() {
  return [[0n, "rt_os_notstr"], [15n, 7n, "rt_msg_not_str"], [7n, "rt_fatal"], [0n, "rt_b_sys_argv"], [4n, 1n, 1n], [9n, "rt_sb_chk_cap"], [18n, 5n], [1n, 5n, 4n], [20n, 4n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [12n, 4n, 24n], [16n, 1n, "rt_cli_argc"], [12n, 1n, 1n], [3n, 5n, -48n, 1n], [0n, "rt_b_sys_argv.loop"], [2n, 1n, 5n, -48n], [10n, 1n, 0n], [5n, "l", "rt_b_sys_argv.done"], [16n, 9n, "rt_cli_argv"], [44n, 7n, 9n, 1n], [9n, "rt_str_from_cstr"], [1n, 7n, 0n], [2n, 6n, 5n, -40n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [2n, 1n, 5n, -48n], [12n, 1n, 1n], [3n, 5n, -48n, 1n], [7n, "rt_b_sys_argv.loop"], [0n, "rt_b_sys_argv.done"], [2n, 0n, 5n, -40n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_sys_stat"], [4n, 1n, 2n], [9n, "rt_sb_chk_cap"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [18n, 5n], [1n, 5n, 4n], [20n, 4n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [12n, 4n, 168n], [9n, "rt_check_no_nul"], [14n, 7n, 7n, 14n], [14n, 6n, 5n, -208n], [4n, 0n, 4n], [53n], [10n, 0n, 0n], [5n, "ge", "rt_b_sys_stat.ok"], [10n, 0n, -2n], [5n, "e", "rt_b_sys_stat.nil"], [10n, 0n, -20n], [5n, "e", "rt_b_sys_stat.nil"], [10n, 0n, -36n], [5n, "e", "rt_b_sys_stat.nil"], [7n, "rt_io_err"], [0n, "rt_b_sys_stat.ok"], [14n, 8n, 5n, -184n], [4n, 9n, 0n], [42n, 1n, 8n, 9n], [1n, 2n, 1n], [31n, 2n, 61440n], [4n, 7n, 7n], [10n, 2n, 16384n], [5n, "ne", "rt_b_sys_stat.notdir"], [16n, 7n, "rt_val_t"], [0n, "rt_b_sys_stat.notdir"], [4n, 6n, 7n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [14n, 8n, 5n, -184n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [34n, 7n, 3n], [2n, 6n, 5n, -40n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [2n, 7n, 5n, -120n], [9n, "rt_i64_to_val"], [1n, 7n, 0n], [2n, 6n, 5n, -40n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [2n, 7n, 5n, -160n], [9n, "rt_i64_to_val"], [1n, 7n, 0n], [2n, 6n, 5n, -40n], [9n, "rt_b_cons"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_sys_stat.nil"], [4n, 0n, 7n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_sys_mkdir"], [4n, 1n, 4n], [9n, "rt_sb_chk_cap"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [9n, "rt_check_no_nul"], [14n, 7n, 7n, 14n], [4n, 6n, 493n], [4n, 0n, 83n], [53n], [10n, 0n, 0n], [5n, "e", "rt_ret_t"], [10n, 0n, -17n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_sys_rename"], [4n, 1n, 4n], [9n, "rt_sb_chk_cap"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [1n, 0n, 6n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [9n, "rt_check_no_nul"], [18n, 7n], [1n, 7n, 6n], [9n, "rt_check_no_nul"], [19n, 7n], [14n, 7n, 7n, 14n], [14n, 6n, 6n, 14n], [4n, 0n, 82n], [53n], [10n, 0n, 0n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_sys_unlink"], [4n, 1n, 4n], [9n, "rt_sb_chk_cap"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [9n, "rt_check_no_nul"], [14n, 7n, 7n, 14n], [4n, 0n, 87n], [53n], [10n, 0n, 0n], [5n, "e", "rt_ret_t"], [7n, "rt_ret_nil"], [0n, "rt_b_sys_time_ns"], [4n, 1n, 1n], [9n, "rt_sb_chk_cap"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 16n], [4n, 7n, 1n], [14n, 6n, 5n, -48n], [4n, 0n, 228n], [53n], [2n, 7n, 5n, -48n], [4n, 1n, 1000000000n], [37n, 7n, 1n], [2n, 2n, 5n, -40n], [23n, 7n, 2n], [9n, "rt_u64_to_val"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_sys_readdir"], [4n, 1n, 2n], [9n, "rt_sb_chk_cap"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [18n, 5n], [1n, 5n, 4n], [20n, 4n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [12n, 4n, 4120n], [9n, "rt_check_no_nul"], [14n, 7n, 7n, 14n], [4n, 6n, 589824n], [4n, 2n, 0n], [4n, 0n, 2n], [53n], [10n, 0n, 0n], [5n, "l", "rt_b_sys_readdir.fail"], [3n, 5n, -48n, 0n], [1n, 8n, 0n], [11n, 8n, 1n], [71n, 65520n, 8n], [0n, "rt_b_sys_readdir.outer"], [2n, 7n, 5n, -48n], [14n, 6n, 5n, -4160n], [4n, 2n, 4096n], [4n, 0n, 217n], [53n], [10n, 0n, 0n], [5n, "le", "rt_b_sys_readdir.close"], [3n, 5n, -56n, 0n], [4n, 0n, 0n], [3n, 5n, -64n, 0n], [0n, "rt_b_sys_readdir.inner"], [2n, 8n, 5n, -64n], [2n, 9n, 5n, -56n], [22n, 8n, 9n], [5n, "ge", "rt_b_sys_readdir.outer"], [14n, 10n, 5n, -4160n], [23n, 10n, 8n], [38n, 1n, 10n, 16n], [38n, 2n, 10n, 17n], [34n, 2n, 8n], [25n, 1n, 2n], [10n, 1n, 0n], [5n, "le", "rt_b_sys_readdir.outer"], [23n, 8n, 1n], [3n, 5n, -64n, 8n], [14n, 7n, 10n, 19n], [38n, 0n, 7n, 0n], [10n, 0n, 46n], [5n, "ne", "rt_b_sys_readdir.add"], [38n, 0n, 7n, 1n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_readdir.inner"], [10n, 0n, 46n], [5n, "ne", "rt_b_sys_readdir.add"], [38n, 0n, 7n, 2n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_readdir.inner"], [0n, "rt_b_sys_readdir.add"], [9n, "rt_str_from_cstr"], [1n, 7n, 0n], [2n, 6n, 5n, -40n], [9n, "rt_b_cons"], [3n, 5n, -40n, 0n], [7n, "rt_b_sys_readdir.inner"], [0n, "rt_b_sys_readdir.close"], [4n, 8n, 0n], [71n, 65520n, 8n], [2n, 7n, 5n, -48n], [4n, 0n, 3n], [53n], [2n, 0n, 5n, -40n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_sys_readdir.fail"], [4n, 0n, 7n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_os_close_gt2"], [10n, 7n, 2n], [5n, "le", "rt_os_close_gt2.ret"], [4n, 0n, 3n], [53n], [0n, "rt_os_close_gt2.ret"], [21n], [0n, "rt_os_mmap_buf"], [1n, 6n, 7n], [4n, 7n, 0n], [4n, 2n, 3n], [4n, 10n, 34n], [4n, 8n, -1n], [4n, 9n, 0n], [4n, 0n, 9n], [53n], [21n], [0n, "rt_os_grow_buf"], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 48n], [3n, 5n, -40n, 7n], [3n, 5n, -48n, 6n], [3n, 5n, -56n, 2n], [34n, 2n, 1n], [3n, 5n, -72n, 2n], [1n, 7n, 2n], [10n, 7n, 0n], [5n, "le", "rt_os_grow_buf.fail"], [70n, 0n, 320n], [10n, 0n, 2n], [5n, "ne", "rt_os_grow_buf.sbok"], [1n, 10n, 12n], [70n, 11n, 408n], [24n, 10n, 11n], [70n, 11n, 336n], [22n, 10n, 11n], [5n, "a", "rt_os_grow_buf.sbfail"], [24n, 11n, 10n], [22n, 7n, 11n], [5n, "a", "rt_os_grow_buf.sbfail"], [22n, 1n, 11n], [5n, "a", "rt_os_grow_buf.sbfail"], [1n, 0n, 7n], [23n, 0n, 1n], [22n, 0n, 11n], [5n, "a", "rt_os_grow_buf.sbfail"], [0n, "rt_os_grow_buf.sbok"], [1n, 6n, 7n], [4n, 0n, 9n], [4n, 7n, 0n], [4n, 2n, 3n], [4n, 10n, 34n], [4n, 8n, -1n], [4n, 9n, 0n], [53n], [10n, 0n, 0n], [5n, "g", "rt_os_grow_buf.ok"], [0n, "rt_os_grow_buf.fail"], [4n, 0n, -1n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_os_grow_buf.sbfail"], [4n, 0n, -2n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_os_grow_buf.ok"], [3n, 5n, -64n, 0n], [1n, 7n, 0n], [2n, 6n, 5n, -40n], [2n, 1n, 5n, -48n], [9n, "rt_memcpy_fast"], [2n, 7n, 5n, -40n], [2n, 6n, 5n, -56n], [4n, 0n, 11n], [53n], [2n, 0n, 5n, -64n], [2n, 2n, 5n, -72n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_sexec_try_pfx"], [1n, 8n, 2n], [1n, 9n, 7n], [0n, "rt_sexec_try_pfx.l1"], [38n, 0n, 9n, 0n], [10n, 0n, 0n], [5n, "e", "rt_sexec_try_pfx.l2"], [39n, 8n, 0n, 0n], [11n, 9n, 1n], [11n, 8n, 1n], [7n, "rt_sexec_try_pfx.l1"], [0n, "rt_sexec_try_pfx.l2"], [38n, 0n, 6n, 0n], [39n, 8n, 0n, 0n], [10n, 0n, 0n], [5n, "e", "rt_sexec_try_pfx.go"], [11n, 6n, 1n], [11n, 8n, 1n], [7n, "rt_sexec_try_pfx.l2"], [0n, "rt_sexec_try_pfx.go"], [1n, 7n, 2n], [1n, 6n, 1n], [16n, 2n, "rt_cli_envp"], [4n, 0n, 59n], [53n], [21n], [0n, "rt_b_sys_exec"], [4n, 1n, 8n], [9n, "rt_sb_chk_cap"], [1n, 0n, 6n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 1n], [5n, "ne", "rt_err_pair"], [18n, 5n], [1n, 5n, 4n], [20n, 6n], [18n, 3n], [18n, 14n], [18n, 15n], [20n, 7n], [20n, 7n], [20n, 7n], [12n, 4n, 2712n], [3n, 5n, -40n, 6n], [14n, 8n, 5n, -2768n], [4n, 9n, 0n], [0n, "rt_b_sys_exec.avloop"], [1n, 0n, 7n], [31n, 0n, 7n], [10n, 0n, 1n], [5n, "ne", "rt_b_sys_exec.avend"], [10n, 9n, 256n], [5n, "ge", "rt_prim_oob"], [2n, 10n, 7n, 7n], [1n, 0n, 10n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [18n, 7n], [18n, 8n], [18n, 9n], [1n, 7n, 10n], [9n, "rt_check_no_nul"], [19n, 9n], [19n, 8n], [19n, 7n], [14n, 10n, 10n, 14n], [45n, 8n, 9n, 10n], [11n, 9n, 1n], [2n, 7n, 7n, 15n], [7n, "rt_b_sys_exec.avloop"], [0n, "rt_b_sys_exec.avend"], [10n, 7n, 7n], [5n, "ne", "rt_err_pair"], [4n, 10n, 0n], [45n, 8n, 9n, 10n], [14n, 7n, 5n, -64n], [4n, 6n, 524288n], [4n, 0n, 293n], [53n], [10n, 0n, 0n], [5n, "l", "rt_io_err"], [14n, 7n, 5n, -72n], [4n, 6n, 524288n], [4n, 0n, 293n], [53n], [10n, 0n, 0n], [5n, "l", "rt_b_sys_exec.err_p1"], [14n, 7n, 5n, -80n], [4n, 6n, 524288n], [4n, 0n, 293n], [53n], [10n, 0n, 0n], [5n, "l", "rt_b_sys_exec.err_p2"], [4n, 0n, 57n], [53n], [10n, 0n, 0n], [5n, "l", "rt_b_sys_exec.err_p3"], [10n, 0n, 0n], [5n, "ne", "rt_b_sys_exec.parent"], [14n, 8n, 5n, -64n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 6n, 0n], [4n, 0n, 33n], [53n], [14n, 8n, 5n, -72n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 6n, 1n], [4n, 0n, 33n], [53n], [14n, 8n, 5n, -80n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 6n, 2n], [4n, 0n, 33n], [53n], [14n, 8n, 5n, -64n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [9n, "rt_os_close_gt2"], [14n, 8n, 5n, -64n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [9n, "rt_os_close_gt2"], [14n, 8n, 5n, -72n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [9n, "rt_os_close_gt2"], [14n, 8n, 5n, -72n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [9n, "rt_os_close_gt2"], [14n, 8n, 5n, -80n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [9n, "rt_os_close_gt2"], [14n, 8n, 5n, -80n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [9n, "rt_os_close_gt2"], [4n, 0n, 0n], [3n, 5n, -216n, 0n], [3n, 5n, -208n, 0n], [3n, 5n, -200n, 0n], [3n, 5n, -192n, 0n], [4n, 7n, 13n], [14n, 6n, 5n, -216n], [4n, 2n, 0n], [4n, 10n, 8n], [4n, 0n, 13n], [53n], [4n, 7n, 25n], [14n, 6n, 5n, -216n], [4n, 2n, 0n], [4n, 10n, 8n], [4n, 0n, 13n], [53n], [2n, 8n, 5n, -2768n], [4n, 9n, 0n], [0n, "rt_b_sys_exec.slash"], [40n, 0n, 8n, 9n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.path"], [10n, 0n, 47n], [5n, "e", "rt_b_sys_exec.verbatim"], [11n, 9n, 1n], [10n, 9n, 480n], [5n, "g", "rt_b_sys_exec.cdie"], [7n, "rt_b_sys_exec.slash"], [0n, "rt_b_sys_exec.verbatim"], [2n, 7n, 5n, -2768n], [14n, 6n, 5n, -2768n], [16n, 2n, "rt_cli_envp"], [4n, 0n, 59n], [53n], [7n, "rt_b_sys_exec.cdie"], [0n, "rt_b_sys_exec.path"], [10n, 9n, 0n], [5n, "e", "rt_b_sys_exec.cdie"], [15n, 7n, "rt_cstr_pfx_usrbin"], [2n, 6n, 5n, -2768n], [14n, 2n, 5n, -696n], [14n, 1n, 5n, -2768n], [9n, "rt_sexec_try_pfx"], [15n, 7n, "rt_cstr_pfx_bin"], [2n, 6n, 5n, -2768n], [14n, 2n, 5n, -696n], [14n, 1n, 5n, -2768n], [9n, "rt_sexec_try_pfx"], [15n, 7n, "rt_cstr_pfx_usrlocbin"], [2n, 6n, 5n, -2768n], [14n, 2n, 5n, -696n], [14n, 1n, 5n, -2768n], [9n, "rt_sexec_try_pfx"], [0n, "rt_b_sys_exec.cdie"], [2n, 8n, 5n, -2768n], [4n, 9n, 0n], [4n, 10n, 0n], [0n, "rt_b_sys_exec.nl"], [40n, 0n, 8n, 9n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.nl_done"], [10n, 0n, 47n], [5n, "ne", "rt_b_sys_exec.nlc"], [4n, 10n, 1n], [0n, "rt_b_sys_exec.nlc"], [11n, 9n, 1n], [7n, "rt_b_sys_exec.nl"], [0n, "rt_b_sys_exec.nl_done"], [4n, 7n, 2n], [15n, 6n, "rt_msg_sexec_pre"], [4n, 2n, 26n], [4n, 0n, 1n], [53n], [4n, 7n, 2n], [1n, 6n, 8n], [1n, 2n, 9n], [4n, 0n, 1n], [53n], [10n, 10n, 0n], [5n, "e", "rt_b_sys_exec.hint"], [15n, 6n, "rt_msg_sexec_post2"], [4n, 2n, 2n], [7n, "rt_b_sys_exec.dgw"], [0n, "rt_b_sys_exec.hint"], [15n, 6n, "rt_msg_sexec_post"], [4n, 2n, 89n], [0n, "rt_b_sys_exec.dgw"], [4n, 7n, 2n], [4n, 0n, 1n], [53n], [4n, 7n, 127n], [4n, 0n, 231n], [53n], [0n, "rt_b_sys_exec.err_p3"], [14n, 8n, 5n, -80n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [14n, 8n, 5n, -80n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.err_p2"], [14n, 8n, 5n, -72n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [14n, 8n, 5n, -72n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.err_p1"], [14n, 8n, 5n, -64n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [14n, 8n, 5n, -64n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [7n, "rt_io_err"], [0n, "rt_b_sys_exec.parent"], [3n, 5n, -88n, 0n], [14n, 8n, 5n, -64n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [14n, 8n, 5n, -72n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [14n, 8n, 5n, -80n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [2n, 8n, 5n, -40n], [2n, 9n, 8n, 6n], [3n, 5n, -248n, 9n], [4n, 0n, 0n], [3n, 5n, -240n, 0n], [10n, 9n, 0n], [5n, "le", "rt_b_sys_exec.in_empty"], [14n, 10n, 5n, -64n], [4n, 11n, 1n], [42n, 7n, 10n, 11n], [4n, 6n, 4n], [4n, 2n, 2048n], [4n, 0n, 72n], [53n], [4n, 0n, 1n], [3n, 5n, -232n, 0n], [7n, "rt_b_sys_exec.alloc_io"], [0n, "rt_b_sys_exec.in_empty"], [14n, 10n, 5n, -64n], [4n, 11n, 1n], [42n, 7n, 10n, 11n], [4n, 0n, 3n], [53n], [4n, 0n, 0n], [3n, 5n, -232n, 0n], [0n, "rt_b_sys_exec.alloc_io"], [4n, 0n, 1n], [3n, 5n, -152n, 0n], [3n, 5n, -160n, 0n], [4n, 0n, 0n], [3n, 5n, -104n, 0n], [3n, 5n, -112n, 0n], [3n, 5n, -120n, 0n], [3n, 5n, -128n, 0n], [3n, 5n, -136n, 0n], [3n, 5n, -144n, 0n], [4n, 7n, 65536n], [9n, "rt_os_mmap_buf"], [10n, 0n, 0n], [5n, "le", "rt_b_sys_exec.alloc_err"], [3n, 5n, -104n, 0n], [4n, 0n, 65536n], [3n, 5n, -120n, 0n], [4n, 7n, 65536n], [9n, "rt_os_mmap_buf"], [10n, 0n, 0n], [5n, "le", "rt_b_sys_exec.alloc_err"], [3n, 5n, -128n, 0n], [4n, 0n, 65536n], [3n, 5n, -144n, 0n], [7n, "rt_b_sys_exec.poll"], [0n, "rt_b_sys_exec.alloc_err"], [4n, 0n, -1n], [7n, "rt_b_sys_exec.grow_err"], [0n, "rt_b_sys_exec.poll"], [2n, 0n, 5n, -152n], [2n, 1n, 5n, -160n], [25n, 0n, 1n], [2n, 1n, 5n, -232n], [25n, 0n, 1n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.wait"], [14n, 8n, 5n, -224n], [2n, 0n, 5n, -152n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.p0_cl"], [14n, 10n, 5n, -72n], [4n, 9n, 0n], [42n, 0n, 10n, 9n], [43n, 8n, 9n, 0n], [4n, 9n, 1n], [4n, 0n, 1n], [43n, 8n, 9n, 0n], [7n, "rt_b_sys_exec.p1_set"], [0n, "rt_b_sys_exec.p0_cl"], [4n, 9n, 0n], [4n, 0n, -1n], [43n, 8n, 9n, 0n], [4n, 9n, 1n], [4n, 0n, 0n], [43n, 8n, 9n, 0n], [0n, "rt_b_sys_exec.p1_set"], [2n, 0n, 5n, -160n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.p1_cl"], [14n, 10n, 5n, -80n], [4n, 9n, 0n], [42n, 0n, 10n, 9n], [4n, 9n, 2n], [43n, 8n, 9n, 0n], [4n, 9n, 3n], [4n, 0n, 1n], [43n, 8n, 9n, 0n], [7n, "rt_b_sys_exec.p2_set"], [0n, "rt_b_sys_exec.p1_cl"], [4n, 9n, 2n], [4n, 0n, -1n], [43n, 8n, 9n, 0n], [4n, 9n, 3n], [4n, 0n, 0n], [43n, 8n, 9n, 0n], [0n, "rt_b_sys_exec.p2_set"], [2n, 0n, 5n, -232n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.p2_cl"], [14n, 10n, 5n, -64n], [4n, 9n, 1n], [42n, 0n, 10n, 9n], [4n, 9n, 4n], [43n, 8n, 9n, 0n], [4n, 9n, 5n], [4n, 0n, 4n], [43n, 8n, 9n, 0n], [7n, "rt_b_sys_exec.dopoll"], [0n, "rt_b_sys_exec.p2_cl"], [4n, 9n, 4n], [4n, 0n, -1n], [43n, 8n, 9n, 0n], [4n, 9n, 5n], [4n, 0n, 0n], [43n, 8n, 9n, 0n], [0n, "rt_b_sys_exec.dopoll"], [14n, 7n, 5n, -224n], [4n, 6n, 3n], [4n, 2n, -1n], [4n, 0n, 7n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_sys_exec.poll"], [10n, 0n, 0n], [5n, "l", "rt_b_sys_exec.pabort"], [2n, 0n, 5n, -232n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.chk_out"], [14n, 8n, 5n, -224n], [4n, 9n, 5n], [42n, 0n, 8n, 9n], [35n, 0n, 16n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.chk_out"], [2n, 2n, 5n, -248n], [2n, 1n, 5n, -240n], [24n, 2n, 1n], [10n, 2n, 0n], [5n, "le", "rt_b_sys_exec.cl_in"], [2n, 6n, 5n, -40n], [14n, 6n, 6n, 14n], [23n, 6n, 1n], [14n, 10n, 5n, -64n], [4n, 11n, 1n], [42n, 7n, 10n, 11n], [4n, 0n, 1n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_sys_exec.chk_out"], [10n, 0n, -11n], [5n, "e", "rt_b_sys_exec.chk_out"], [10n, 0n, 0n], [5n, "le", "rt_b_sys_exec.cl_in"], [2n, 1n, 5n, -240n], [23n, 1n, 0n], [3n, 5n, -240n, 1n], [2n, 2n, 5n, -248n], [22n, 1n, 2n], [5n, "b", "rt_b_sys_exec.chk_out"], [0n, "rt_b_sys_exec.cl_in"], [14n, 10n, 5n, -64n], [4n, 11n, 1n], [42n, 7n, 10n, 11n], [4n, 0n, 3n], [53n], [4n, 0n, 0n], [3n, 5n, -232n, 0n], [0n, "rt_b_sys_exec.chk_out"], [2n, 0n, 5n, -152n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.chk_err"], [14n, 8n, 5n, -224n], [4n, 9n, 1n], [42n, 0n, 8n, 9n], [35n, 0n, 16n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.chk_err"], [2n, 8n, 5n, -112n], [11n, 8n, 4096n], [2n, 9n, 5n, -120n], [22n, 8n, 9n], [5n, "be", "rt_b_sys_exec.rd_out"], [2n, 7n, 5n, -104n], [2n, 6n, 5n, -112n], [2n, 2n, 5n, -120n], [2n, 1n, 5n, -144n], [9n, "rt_os_grow_buf"], [10n, 0n, 0n], [5n, "le", "rt_b_sys_exec.grow_err"], [3n, 5n, -104n, 0n], [3n, 5n, -120n, 2n], [0n, "rt_b_sys_exec.rd_out"], [14n, 8n, 5n, -72n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [2n, 6n, 5n, -104n], [2n, 8n, 5n, -112n], [23n, 6n, 8n], [4n, 2n, 4096n], [4n, 0n, 0n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_sys_exec.chk_err"], [10n, 0n, 0n], [5n, "le", "rt_b_sys_exec.cl_out"], [2n, 8n, 5n, -112n], [23n, 8n, 0n], [3n, 5n, -112n, 8n], [7n, "rt_b_sys_exec.chk_err"], [0n, "rt_b_sys_exec.cl_out"], [14n, 8n, 5n, -72n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [4n, 0n, 0n], [3n, 5n, -152n, 0n], [0n, "rt_b_sys_exec.chk_err"], [2n, 0n, 5n, -160n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.poll"], [14n, 8n, 5n, -224n], [4n, 9n, 3n], [42n, 0n, 8n, 9n], [35n, 0n, 16n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.poll"], [2n, 8n, 5n, -136n], [11n, 8n, 4096n], [2n, 9n, 5n, -144n], [22n, 8n, 9n], [5n, "be", "rt_b_sys_exec.rd_err"], [2n, 7n, 5n, -128n], [2n, 6n, 5n, -136n], [2n, 2n, 5n, -144n], [2n, 1n, 5n, -120n], [9n, "rt_os_grow_buf"], [10n, 0n, 0n], [5n, "le", "rt_b_sys_exec.grow_err"], [3n, 5n, -128n, 0n], [3n, 5n, -144n, 2n], [0n, "rt_b_sys_exec.rd_err"], [14n, 8n, 5n, -80n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [2n, 6n, 5n, -128n], [2n, 8n, 5n, -136n], [23n, 6n, 8n], [4n, 2n, 4096n], [4n, 0n, 0n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_sys_exec.poll"], [10n, 0n, 0n], [5n, "le", "rt_b_sys_exec.cl_err"], [2n, 8n, 5n, -136n], [23n, 8n, 0n], [3n, 5n, -136n, 8n], [7n, "rt_b_sys_exec.poll"], [0n, "rt_b_sys_exec.cl_err"], [14n, 8n, 5n, -80n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [4n, 0n, 0n], [3n, 5n, -160n, 0n], [7n, "rt_b_sys_exec.poll"], [0n, "rt_b_sys_exec.grow_err"], [3n, 5n, -168n, 0n], [2n, 0n, 5n, -232n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.c1"], [14n, 8n, 5n, -64n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.c1"], [2n, 0n, 5n, -152n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.c2"], [14n, 8n, 5n, -72n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.c2"], [2n, 0n, 5n, -160n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.kill"], [14n, 8n, 5n, -80n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.kill"], [2n, 7n, 5n, -88n], [4n, 6n, 9n], [4n, 0n, 62n], [53n], [0n, "rt_b_sys_exec.w4"], [2n, 7n, 5n, -88n], [14n, 6n, 5n, -96n], [4n, 2n, 0n], [4n, 10n, 0n], [4n, 0n, 61n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_sys_exec.w4"], [2n, 7n, 5n, -104n], [10n, 7n, 0n], [5n, "e", "rt_b_sys_exec.u1"], [2n, 6n, 5n, -120n], [4n, 0n, 11n], [53n], [0n, "rt_b_sys_exec.u1"], [2n, 7n, 5n, -128n], [10n, 7n, 0n], [5n, "e", "rt_b_sys_exec.u2"], [2n, 6n, 5n, -144n], [4n, 0n, 11n], [53n], [0n, "rt_b_sys_exec.u2"], [2n, 0n, 5n, -168n], [10n, 0n, -2n], [5n, "e", "rt_sandbox_mem_err"], [7n, "rt_io_err"], [0n, "rt_b_sys_exec.pabort"], [2n, 0n, 5n, -232n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.pa0"], [14n, 8n, 5n, -64n], [4n, 9n, 1n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.pa0"], [2n, 0n, 5n, -152n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.pa2"], [14n, 8n, 5n, -72n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.pa2"], [2n, 0n, 5n, -160n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.wait"], [14n, 8n, 5n, -80n], [4n, 9n, 0n], [42n, 7n, 8n, 9n], [4n, 0n, 3n], [53n], [0n, "rt_b_sys_exec.wait"], [4n, 0n, 0n], [3n, 5n, -96n, 0n], [0n, "rt_b_sys_exec.sexec_w4"], [2n, 7n, 5n, -88n], [14n, 6n, 5n, -96n], [4n, 2n, 0n], [4n, 10n, 0n], [4n, 0n, 61n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_sys_exec.sexec_w4"], [14n, 8n, 5n, -96n], [4n, 9n, 0n], [42n, 0n, 8n, 9n], [1n, 1n, 0n], [31n, 1n, 127n], [10n, 1n, 0n], [5n, "ne", "rt_b_sys_exec.sig"], [35n, 0n, 8n], [31n, 0n, 255n], [7n, "rt_b_sys_exec.rcok"], [0n, "rt_b_sys_exec.sig"], [1n, 0n, 1n], [61n, 0n], [0n, "rt_b_sys_exec.rcok"], [3n, 5n, -168n, 0n], [70n, 0n, 504n], [10n, 0n, 0n], [5n, "e", "rt_b_sys_exec.stkok"], [11n, 0n, 512n], [22n, 4n, 0n], [5n, "be", "rt_b_sys_exec.fin_stk"], [0n, "rt_b_sys_exec.stkok"], [2n, 8n, 5n, -112n], [10n, 8n, 536870880n], [5n, "a", "rt_b_sys_exec.fin_oob"], [2n, 9n, 5n, -136n], [10n, 9n, 536870880n], [5n, "a", "rt_b_sys_exec.fin_oob"], [70n, 0n, 320n], [10n, 0n, 2n], [5n, "ne", "rt_b_sys_exec.mkstrs"], [23n, 8n, 9n], [11n, 8n, 256n], [1n, 10n, 12n], [70n, 11n, 408n], [24n, 10n, 11n], [70n, 11n, 336n], [22n, 10n, 11n], [5n, "a", "rt_b_sys_exec.fin_oom"], [24n, 11n, 10n], [22n, 8n, 11n], [5n, "be", "rt_b_sys_exec.mkstrs"], [0n, "rt_b_sys_exec.fin_oom"], [15n, 8n, "rt_sandbox_mem_err"], [7n, "rt_b_sys_exec.fin_unmap"], [0n, "rt_b_sys_exec.fin_stk"], [15n, 8n, "rt_sb_stack_err"], [7n, "rt_b_sys_exec.fin_unmap"], [0n, "rt_b_sys_exec.fin_oob"], [15n, 8n, "rt_prim_oob"], [0n, "rt_b_sys_exec.fin_unmap"], [3n, 5n, -168n, 8n], [2n, 7n, 5n, -104n], [2n, 6n, 5n, -120n], [4n, 0n, 11n], [53n], [2n, 7n, 5n, -128n], [2n, 6n, 5n, -144n], [4n, 0n, 11n], [53n], [2n, 11n, 5n, -168n], [60n, 11n], [0n, "rt_b_sys_exec.mkstrs"], [2n, 0n, 5n, -136n], [10n, 0n, 0n], [5n, "ne", "rt_b_sys_exec.m_out"], [2n, 7n, 5n, -128n], [2n, 6n, 5n, -144n], [4n, 0n, 11n], [53n], [4n, 0n, 0n], [3n, 5n, -128n, 0n], [3n, 5n, -144n, 0n], [0n, "rt_b_sys_exec.m_out"], [2n, 7n, 5n, -104n], [71n, 88n, 7n], [2n, 8n, 5n, -120n], [71n, 312n, 8n], [2n, 6n, 5n, -112n], [9n, "rt_str_from_buf"], [3n, 5n, -48n, 0n], [4n, 8n, 0n], [71n, 88n, 8n], [71n, 312n, 8n], [2n, 7n, 5n, -104n], [2n, 6n, 5n, -120n], [4n, 0n, 11n], [53n], [2n, 7n, 5n, -128n], [10n, 7n, 0n], [5n, "ne", "rt_b_sys_exec.m_err"], [16n, 0n, "rt_val_empty_str"], [3n, 5n, -56n, 0n], [7n, "rt_b_sys_exec.m_done"], [0n, "rt_b_sys_exec.m_err"], [71n, 88n, 7n], [2n, 8n, 5n, -144n], [71n, 312n, 8n], [2n, 6n, 5n, -136n], [9n, "rt_str_from_buf"], [3n, 5n, -56n, 0n], [4n, 8n, 0n], [71n, 88n, 8n], [71n, 312n, 8n], [2n, 7n, 5n, -128n], [2n, 6n, 5n, -144n], [4n, 0n, 11n], [53n], [0n, "rt_b_sys_exec.m_done"], [2n, 7n, 5n, -56n], [4n, 6n, 7n], [9n, "rt_b_cons"], [2n, 7n, 5n, -48n], [1n, 6n, 0n], [9n, "rt_b_cons"], [2n, 7n, 5n, -168n], [34n, 7n, 3n], [1n, 6n, 0n], [9n, "rt_b_cons"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredUxWriteBounded() {
  return [[0n, "rt_b_unix_write_bounded"], [9n, "rt_ux_sb_chk"], [1n, 0n, 7n], [25n, 0n, 2n], [13n, 0n, 7n], [5n, "ne", "rt_ux_notnum"], [1n, 0n, 6n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [36n, 7n, 3n], [36n, 2n, 3n], [10n, 2n, 1n], [5n, "l", "rt_prim_oob"], [10n, 2n, 60000n], [5n, "g", "rt_prim_oob"], [77n, 2n, 2n, 1000000n], [18n, 5n], [1n, 5n, 4n], [20n, 3n], [18n, 3n], [18n, 14n], [18n, 15n], [12n, 4n, 72n], [3n, 5n, -80n, 2n], [9n, "rt_ux_fd_pin"], [10n, 0n, 0n], [5n, "l", "rt_b_unix_write_bounded.nil"], [3n, 5n, -40n, 0n], [4n, 8n, 17179869184n], [25n, 8n, 0n], [3n, 5n, -88n, 8n], [2n, 2n, 6n, 6n], [3n, 5n, -64n, 2n], [14n, 6n, 6n, 14n], [3n, 5n, -48n, 6n], [9n, "rt_ux_now_ns"], [10n, 0n, 0n], [5n, "l", "rt_b_unix_write_bounded.close"], [2n, 2n, 5n, -80n], [23n, 0n, 2n], [5n, "o", "rt_b_unix_write_bounded.close"], [3n, 5n, -80n, 0n], [0n, "rt_b_unix_write_bounded.loop"], [9n, "rt_ux_time_left"], [10n, 0n, 0n], [5n, "le", "rt_b_unix_write_bounded.close"], [2n, 2n, 5n, -64n], [10n, 2n, 0n], [5n, "e", "rt_b_unix_write_bounded.ok"], [2n, 7n, 5n, -40n], [2n, 6n, 5n, -48n], [4n, 10n, 16448n], [4n, 8n, 0n], [4n, 9n, 0n], [4n, 0n, 44n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_unix_write_bounded.loop"], [10n, 0n, -11n], [5n, "e", "rt_b_unix_write_bounded.poll"], [10n, 0n, 0n], [5n, "le", "rt_b_unix_write_bounded.close"], [2n, 1n, 5n, -48n], [23n, 1n, 0n], [3n, 5n, -48n, 1n], [2n, 2n, 5n, -64n], [24n, 2n, 0n], [3n, 5n, -64n, 2n], [5n, "e", "rt_b_unix_write_bounded.ok"], [7n, "rt_b_unix_write_bounded.loop"], [0n, "rt_b_unix_write_bounded.poll"], [9n, "rt_ux_time_left"], [10n, 0n, 0n], [5n, "le", "rt_b_unix_write_bounded.close"], [9n, "rt_ux_poll_with_timeout"], [10n, 0n, -4n], [5n, "e", "rt_b_unix_write_bounded.loop"], [10n, 0n, 0n], [5n, "g", "rt_b_unix_write_bounded.loop"], [0n, "rt_b_unix_write_bounded.close"], [9n, "rt_ux_release_line"], [0n, "rt_b_unix_write_bounded.nil"], [4n, 0n, 7n], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n], [0n, "rt_b_unix_write_bounded.ok"], [9n, "rt_ux_release_line"], [16n, 0n, "rt_val_t"], [2n, 15n, 5n, -32n], [2n, 14n, 5n, -24n], [2n, 3n, 5n, -16n], [1n, 4n, 5n], [19n, 5n], [21n]];
}

function xaSysLoweredUxWriteClose() {
  return [[0n, "rt_b_unix_write"], [9n, "rt_ux_sb_chk"], [13n, 7n, 7n], [5n, "ne", "rt_ux_notnum"], [1n, 0n, 6n], [31n, 0n, 7n], [10n, 0n, 2n], [5n, "ne", "rt_os_notstr"], [36n, 7n, 3n], [9n, "rt_ux_fd_pin"], [10n, 0n, 0n], [5n, "l", "rt_ret_nil"], [1n, 7n, 0n], [2n, 2n, 6n, 6n], [14n, 6n, 6n, 14n], [0n, "rt_b_unix_write.loop"], [10n, 2n, 0n], [5n, "le", "rt_b_unix_write.ok"], [4n, 10n, 16384n], [4n, 8n, 0n], [4n, 9n, 0n], [4n, 0n, 44n], [53n], [10n, 0n, -4n], [5n, "e", "rt_b_unix_write.loop"], [10n, 0n, 0n], [5n, "le", "rt_b_unix_write.failed"], [23n, 6n, 0n], [24n, 2n, 0n], [7n, "rt_b_unix_write.loop"], [0n, "rt_b_unix_write.ok"], [4n, 0n, 3n], [53n], [7n, "rt_ret_t"], [0n, "rt_b_unix_write.failed"], [4n, 0n, 3n], [53n], [7n, "rt_ret_nil"], [0n, "rt_b_unix_close"], [9n, "rt_ux_sb_chk"], [13n, 7n, 7n], [5n, "ne", "rt_ux_notnum"], [36n, 7n, 3n], [9n, "rt_ux_fd_remove"], [10n, 0n, 0n], [5n, "l", "rt_ret_nil"], [1n, 7n, 0n], [4n, 0n, 3n], [53n], [7n, "rt_ret_t"]];
}

function xaSysLoweredF64El() {
  return [[0n, "rt_el_scan"], [2n, 6n, 7n, 6n], [14n, 7n, 7n, 14n], [23n, 6n, 7n], [4n, 11n, 0n], [0n, "rt_el_scan.ws"], [22n, 7n, 6n], [5n, "ae", "rt_el_scan.fail"], [38n, 0n, 7n, 0n], [10n, 0n, 32n], [5n, "e", "rt_el_scan.wsn"], [10n, 0n, 10n], [5n, "e", "rt_el_scan.wsn"], [10n, 0n, 9n], [5n, "e", "rt_el_scan.wsn"], [10n, 0n, 13n], [5n, "ne", "rt_el_scan.sign"], [0n, "rt_el_scan.wsn"], [11n, 7n, 1n], [7n, "rt_el_scan.ws"], [0n, "rt_el_scan.sign"], [10n, 0n, 45n], [5n, "ne", "rt_el_scan.plus"], [4n, 11n, 1n], [11n, 7n, 1n], [7n, "rt_el_scan.dig0"], [0n, "rt_el_scan.plus"], [10n, 0n, 43n], [5n, "ne", "rt_el_scan.dig0"], [11n, 7n, 1n], [0n, "rt_el_scan.dig0"], [3n, 5n, -88n, 11n], [4n, 8n, 0n], [4n, 9n, 0n], [4n, 10n, 0n], [4n, 1n, 0n], [4n, 11n, 0n], [0n, "rt_el_scan.il"], [9n, "rt_sandbox_tick"], [22n, 7n, 6n], [5n, "ae", "rt_el_scan.exp0"], [38n, 0n, 7n, 0n], [12n, 0n, 48n], [10n, 0n, 9n], [5n, "a", "rt_el_scan.dot"], [9n, "rt_el_scan.dg"], [11n, 7n, 1n], [7n, "rt_el_scan.il"], [0n, "rt_el_scan.dot"], [38n, 0n, 7n, 0n], [10n, 0n, 46n], [5n, "ne", "rt_el_scan.exp0"], [11n, 7n, 1n], [0n, "rt_el_scan.fl"], [9n, "rt_sandbox_tick"], [22n, 7n, 6n], [5n, "ae", "rt_el_scan.exp0"], [38n, 0n, 7n, 0n], [12n, 0n, 48n], [10n, 0n, 9n], [5n, "a", "rt_el_scan.exp0"], [11n, 1n, 1n], [9n, "rt_el_scan.dg"], [11n, 7n, 1n], [7n, "rt_el_scan.fl"], [0n, "rt_el_scan.exp0"], [4n, 2n, 0n], [22n, 7n, 6n], [5n, "ae", "rt_el_scan.expdone"], [38n, 0n, 7n, 0n], [10n, 0n, 101n], [5n, "e", "rt_el_scan.expgo"], [10n, 0n, 69n], [5n, "ne", "rt_el_scan.expdone"], [0n, "rt_el_scan.expgo"], [11n, 7n, 1n], [4n, 9n, 0n], [22n, 7n, 6n], [5n, "ae", "rt_el_scan.expdone"], [38n, 0n, 7n, 0n], [10n, 0n, 45n], [5n, "ne", "rt_el_scan.ep"], [4n, 9n, 1n], [11n, 7n, 1n], [7n, "rt_el_scan.el"], [0n, "rt_el_scan.ep"], [10n, 0n, 43n], [5n, "ne", "rt_el_scan.el"], [11n, 7n, 1n], [0n, "rt_el_scan.el"], [22n, 7n, 6n], [5n, "ae", "rt_el_scan.exd"], [38n, 0n, 7n, 0n], [12n, 0n, 48n], [10n, 0n, 9n], [5n, "a", "rt_el_scan.exd"], [10n, 2n, 1000000n], [5n, "g", "rt_el_scan.fail"], [77n, 2n, 2n, 10n], [23n, 2n, 0n], [11n, 7n, 1n], [7n, "rt_el_scan.el"], [0n, "rt_el_scan.exd"], [28n, 9n, 9n], [5n, "e", "rt_el_scan.expdone"], [61n, 2n], [0n, "rt_el_scan.expdone"], [24n, 2n, 1n], [23n, 2n, 10n], [28n, 8n, 8n], [5n, "e", "rt_el_scan.fail"], [10n, 2n, 308n], [5n, "g", "rt_el_scan.inf"], [10n, 2n, -342n], [5n, "l", "rt_el_scan.zero"], [1n, 1n, 2n], [1n, 7n, 8n], [3n, 5n, -96n, 11n], [3n, 5n, -104n, 1n], [3n, 5n, -112n, 7n], [9n, "rt_el_scan.core"], [10n, 0n, -1n], [5n, "e", "rt_el_scan.fail"], [2n, 2n, 5n, -96n], [28n, 2n, 2n], [5n, "e", "rt_el_scan.sapply"], [3n, 5n, -120n, 0n], [2n, 7n, 5n, -112n], [11n, 7n, 1n], [2n, 1n, 5n, -104n], [9n, "rt_el_scan.core"], [2n, 2n, 5n, -120n], [22n, 0n, 2n], [5n, "ne", "rt_el_scan.fail"], [0n, "rt_el_scan.sapply"], [2n, 2n, 5n, -88n], [28n, 2n, 2n], [5n, "e", "rt_el_scan.ret"], [4n, 2n, -9223372036854775808n], [25n, 0n, 2n], [0n, "rt_el_scan.ret"], [21n], [0n, "rt_el_scan.inf"], [4n, 0n, 9218868437227405312n], [7n, "rt_el_scan.sapply"], [0n, "rt_el_scan.zero"], [4n, 0n, 0n], [7n, "rt_el_scan.sapply"], [0n, "rt_el_scan.fail"], [4n, 0n, -1n], [21n], [0n, "rt_el_scan.dg"], [28n, 9n, 9n], [5n, "ne", "rt_el_scan.dg1"], [28n, 0n, 0n], [5n, "e", "rt_el_scan.dgr"], [0n, "rt_el_scan.dg1"], [10n, 9n, 19n], [5n, "ae", "rt_el_scan.dgd"], [77n, 8n, 8n, 10n], [23n, 8n, 0n], [11n, 9n, 1n], [21n], [0n, "rt_el_scan.dgd"], [11n, 10n, 1n], [28n, 0n, 0n], [5n, "e", "rt_el_scan.dgr"], [4n, 11n, 1n], [0n, "rt_el_scan.dgr"], [21n], [0n, "rt_el_scan.core"], [1n, 0n, 7n], [4n, 10n, 0n], [1n, 2n, 0n], [35n, 2n, 32n], [28n, 2n, 2n], [5n, "ne", "rt_el_scan.ec1"], [34n, 0n, 32n], [11n, 10n, 32n], [0n, "rt_el_scan.ec1"], [1n, 2n, 0n], [35n, 2n, 48n], [28n, 2n, 2n], [5n, "ne", "rt_el_scan.ec2"], [34n, 0n, 16n], [11n, 10n, 16n], [0n, "rt_el_scan.ec2"], [1n, 2n, 0n], [35n, 2n, 56n], [28n, 2n, 2n], [5n, "ne", "rt_el_scan.ec3"], [34n, 0n, 8n], [11n, 10n, 8n], [0n, "rt_el_scan.ec3"], [1n, 2n, 0n], [35n, 2n, 60n], [28n, 2n, 2n], [5n, "ne", "rt_el_scan.ec4"], [34n, 0n, 4n], [11n, 10n, 4n], [0n, "rt_el_scan.ec4"], [1n, 2n, 0n], [35n, 2n, 62n], [28n, 2n, 2n], [5n, "ne", "rt_el_scan.ec5"], [34n, 0n, 2n], [11n, 10n, 2n], [0n, "rt_el_scan.ec5"], [1n, 2n, 0n], [35n, 2n, 63n], [28n, 2n, 2n], [5n, "ne", "rt_el_scan.ec6"], [34n, 0n, 1n], [11n, 10n, 1n], [0n, "rt_el_scan.ec6"], [3n, 5n, -128n, 0n], [28n, 1n, 1n], [5n, "s", "rt_el_scan.ec_neg"], [1n, 2n, 1n], [77n, 2n, 2n, 1217359n], [35n, 2n, 19n], [11n, 2n, 1n], [23n, 2n, 1n], [24n, 2n, 10n], [11n, 2n, 10n], [3n, 5n, -144n, 2n], [4n, 2n, 0n], [14n, 11n, 5n, -224n], [9n, "ry_ent"], [7n, "rt_el_scan.ec_have"], [0n, "rt_el_scan.ec_neg"], [61n, 1n], [1n, 2n, 1n], [77n, 2n, 2n, 1217359n], [35n, 2n, 19n], [11n, 2n, 1n], [4n, 0n, 11n], [24n, 0n, 10n], [24n, 0n, 1n], [24n, 0n, 2n], [3n, 5n, -144n, 0n], [4n, 2n, 1n], [14n, 11n, 5n, -224n], [9n, "ry_ent"], [0n, "rt_el_scan.ec_have"], [2n, 8n, 6n, 0n], [2n, 9n, 6n, 8n], [1n, 11n, 8n], [35n, 11n, 61n], [34n, 9n, 3n], [25n, 9n, 11n], [34n, 8n, 3n], [2n, 7n, 5n, -128n], [1n, 0n, 7n], [63n, 9n], [1n, 10n, 0n], [1n, 11n, 2n], [1n, 0n, 7n], [63n, 8n], [4n, 8n, 0n], [23n, 10n, 2n], [29n, 11n, 8n], [1n, 0n, 11n], [31n, 0n, 511n], [10n, 0n, 511n], [5n, "ne", "rt_el_scan.ec_c0"], [10n, 10n, -16n], [5n, "ae", "rt_el_scan.ec_fail"], [0n, "rt_el_scan.ec_c0"], [28n, 0n, 0n], [5n, "ne", "rt_el_scan.ec_c1"], [10n, 10n, 16n], [5n, "b", "rt_el_scan.ec_fail"], [0n, "rt_el_scan.ec_c1"], [1n, 2n, 11n], [35n, 2n, 63n], [2n, 8n, 5n, -144n], [23n, 8n, 2n], [11n, 8n, 1075n], [10n, 8n, 0n], [5n, "le", "rt_el_scan.ec_sub"], [1n, 1n, 2n], [11n, 1n, 9n], [1n, 0n, 11n], [58n, 0n], [1n, 1n, 0n], [31n, 1n, 1n], [23n, 0n, 1n], [35n, 0n, 1n], [1n, 1n, 0n], [35n, 1n, 53n], [28n, 1n, 1n], [5n, "e", "rt_el_scan.ec_nov"], [35n, 0n, 1n], [11n, 8n, 1n], [0n, "rt_el_scan.ec_nov"], [10n, 8n, 2047n], [5n, "ge", "rt_el_scan.ec_inf"], [4n, 2n, 4503599627370495n], [26n, 0n, 2n], [34n, 8n, 52n], [25n, 0n, 8n], [21n], [0n, "rt_el_scan.ec_sub"], [4n, 1n, 2n], [24n, 1n, 8n], [10n, 1n, 54n], [5n, "a", "rt_el_scan.ec_fail"], [1n, 9n, 1n], [11n, 1n, 9n], [4n, 0n, 1n], [57n, 0n], [12n, 0n, 1n], [1n, 6n, 11n], [26n, 6n, 0n], [22n, 6n, 0n], [5n, "ne", "rt_el_scan.ec_s1"], [10n, 10n, -16n], [5n, "ae", "rt_el_scan.ec_fail"], [0n, "rt_el_scan.ec_s1"], [28n, 6n, 6n], [5n, "ne", "rt_el_scan.ec_s2"], [10n, 10n, 16n], [5n, "b", "rt_el_scan.ec_fail"], [0n, "rt_el_scan.ec_s2"], [1n, 1n, 9n], [11n, 1n, 8n], [23n, 1n, 2n], [1n, 0n, 11n], [58n, 0n], [1n, 1n, 0n], [31n, 1n, 1n], [23n, 0n, 1n], [35n, 0n, 1n], [21n], [0n, "rt_el_scan.ec_inf"], [4n, 0n, 9218868437227405312n], [21n], [0n, "rt_el_scan.ec_fail"], [4n, 0n, -1n], [21n]];
}

function xaSysLoweredF64Ryu() {
  return [[0n, "rt_ryu"], [3n, 5n, -280n, 8n], [1n, 0n, 7n], [35n, 0n, 52n], [1n, 1n, 7n], [4n, 2n, 4503599627370495n], [26n, 1n, 2n], [28n, 0n, 0n], [5n, "ne", "rt_ryu.norm"], [1n, 9n, 1n], [4n, 10n, -1076n], [7n, "rt_ryu.dec2"], [0n, "rt_ryu.norm"], [1n, 9n, 1n], [4n, 2n, 4503599627370496n], [25n, 9n, 2n], [14n, 10n, 0n, -1077n], [0n, "rt_ryu.dec2"], [4n, 11n, 1n], [28n, 1n, 1n], [5n, "ne", "rt_ryu.mm"], [10n, 0n, 1n], [5n, "be", "rt_ryu.mm"], [4n, 11n, 0n], [0n, "rt_ryu.mm"], [3n, 5n, -160n, 9n], [3n, 5n, -168n, 10n], [3n, 5n, -176n, 11n], [1n, 0n, 9n], [31n, 0n, 1n], [33n, 0n, 1n], [3n, 5n, -184n, 0n], [4n, 0n, 0n], [3n, 5n, -216n, 0n], [3n, 5n, -224n, 0n], [2n, 0n, 5n, -168n], [28n, 0n, 0n], [5n, "s", "rt_ryu.neg"], [1n, 1n, 0n], [77n, 1n, 1n, 78913n], [35n, 1n, 18n], [10n, 0n, 3n], [5n, "be", "rt_ryu.p1"], [12n, 1n, 1n], [0n, "rt_ryu.p1"], [3n, 5n, -232n, 1n], [3n, 5n, -264n, 1n], [1n, 2n, 1n], [77n, 2n, 2n, 1217359n], [35n, 2n, 19n], [11n, 2n, 125n], [24n, 2n, 0n], [23n, 2n, 1n], [12n, 2n, 64n], [3n, 5n, -272n, 2n], [4n, 2n, 1n], [14n, 11n, 5n, -464n], [9n, "ry_ent"], [9n, "rt_ryu.ms3"], [2n, 1n, 5n, -264n], [10n, 1n, 21n], [5n, "a", "rt_ryu.digits"], [2n, 0n, 5n, -160n], [34n, 0n, 2n], [3n, 5n, -288n, 0n], [4n, 2n, 0n], [4n, 9n, 5n], [65n, 9n], [28n, 2n, 2n], [5n, "ne", "rt_ryu.p_nz"], [2n, 7n, 5n, -288n], [1n, 6n, 1n], [9n, "rt_ryu.mp5"], [3n, 5n, -224n, 0n], [7n, "rt_ryu.digits"], [0n, "rt_ryu.p_nz"], [2n, 0n, 5n, -184n], [28n, 0n, 0n], [5n, "e", "rt_ryu.p_nacc"], [2n, 7n, 5n, -288n], [12n, 7n, 1n], [2n, 0n, 5n, -176n], [24n, 7n, 0n], [2n, 6n, 5n, -264n], [9n, "rt_ryu.mp5"], [3n, 5n, -216n, 0n], [7n, "rt_ryu.digits"], [0n, "rt_ryu.p_nacc"], [2n, 7n, 5n, -288n], [11n, 7n, 2n], [2n, 6n, 5n, -264n], [9n, "rt_ryu.mp5"], [2n, 1n, 5n, -200n], [24n, 1n, 0n], [3n, 5n, -200n, 1n], [7n, "rt_ryu.digits"], [0n, "rt_ryu.neg"], [61n, 0n], [1n, 1n, 0n], [77n, 1n, 1n, 732923n], [35n, 1n, 20n], [10n, 0n, 1n], [5n, "be", "rt_ryu.n1"], [12n, 1n, 1n], [0n, "rt_ryu.n1"], [1n, 2n, 1n], [24n, 2n, 0n], [3n, 5n, -232n, 2n], [3n, 5n, -264n, 1n], [1n, 2n, 0n], [24n, 2n, 1n], [1n, 6n, 2n], [77n, 6n, 6n, 1217359n], [35n, 6n, 19n], [1n, 0n, 1n], [24n, 0n, 6n], [11n, 0n, 124n], [12n, 0n, 64n], [3n, 5n, -272n, 0n], [1n, 1n, 2n], [4n, 2n, 0n], [14n, 11n, 5n, -464n], [9n, "ry_ent"], [9n, "rt_ryu.ms3"], [2n, 1n, 5n, -264n], [10n, 1n, 1n], [5n, "a", "rt_ryu.n_big"], [4n, 0n, 1n], [3n, 5n, -224n, 0n], [2n, 0n, 5n, -184n], [28n, 0n, 0n], [5n, "e", "rt_ryu.n_nacc"], [2n, 0n, 5n, -176n], [3n, 5n, -216n, 0n], [7n, "rt_ryu.digits"], [0n, "rt_ryu.n_nacc"], [2n, 0n, 5n, -200n], [12n, 0n, 1n], [3n, 5n, -200n, 0n], [7n, "rt_ryu.digits"], [0n, "rt_ryu.n_big"], [10n, 1n, 63n], [5n, "ae", "rt_ryu.digits"], [2n, 0n, 5n, -160n], [34n, 0n, 2n], [4n, 2n, 1n], [57n, 2n], [12n, 2n, 1n], [26n, 0n, 2n], [28n, 0n, 0n], [5n, "ne", "rt_ryu.digits"], [4n, 0n, 1n], [3n, 5n, -224n, 0n], [0n, "rt_ryu.digits"], [2n, 6n, 5n, -192n], [2n, 7n, 5n, -200n], [2n, 1n, 5n, -208n], [4n, 8n, 0n], [4n, 10n, 0n], [2n, 0n, 5n, -216n], [2n, 2n, 5n, -224n], [25n, 0n, 2n], [5n, "ne", "rt_ryu.general"], [1n, 0n, 7n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [1n, 11n, 0n], [1n, 0n, 1n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [22n, 11n, 0n], [5n, "be", "rt_ryu.c10"], [1n, 0n, 6n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [77n, 2n, 0n, 100n], [1n, 10n, 6n], [24n, 10n, 2n], [10n, 10n, 50n], [5n, "b", "rt_ryu.c_r0"], [4n, 10n, 1n], [7n, "rt_ryu.c_r1"], [0n, "rt_ryu.c_r0"], [4n, 10n, 0n], [0n, "rt_ryu.c_r1"], [1n, 6n, 0n], [1n, 7n, 11n], [1n, 0n, 1n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [1n, 1n, 0n], [11n, 8n, 2n], [0n, "rt_ryu.c10"], [1n, 0n, 7n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [1n, 11n, 0n], [1n, 0n, 1n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [22n, 11n, 0n], [5n, "be", "rt_ryu.cdone"], [1n, 7n, 11n], [1n, 1n, 0n], [1n, 0n, 6n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [77n, 2n, 0n, 10n], [1n, 10n, 6n], [24n, 10n, 2n], [10n, 10n, 5n], [5n, "b", "rt_ryu.c_a0"], [4n, 10n, 1n], [7n, "rt_ryu.c_a1"], [0n, "rt_ryu.c_a0"], [4n, 10n, 0n], [0n, "rt_ryu.c_a1"], [1n, 6n, 0n], [11n, 8n, 1n], [7n, "rt_ryu.c10"], [0n, "rt_ryu.cdone"], [1n, 0n, 6n], [22n, 6n, 1n], [5n, "e", "rt_ryu.c_inc"], [28n, 10n, 10n], [5n, "e", "rt_ryu.cfin"], [0n, "rt_ryu.c_inc"], [11n, 0n, 1n], [0n, "rt_ryu.cfin"], [3n, 5n, -256n, 0n], [3n, 5n, -240n, 8n], [7n, "rt_ryu.emit"], [0n, "rt_ryu.general"], [4n, 10n, 0n], [0n, "rt_ryu.g1"], [1n, 0n, 7n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [1n, 11n, 0n], [1n, 0n, 1n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [22n, 11n, 0n], [5n, "be", "rt_ryu.g2"], [77n, 2n, 0n, 10n], [1n, 9n, 1n], [24n, 9n, 2n], [28n, 9n, 9n], [5n, "e", "rt_ryu.g1a"], [4n, 2n, 0n], [3n, 5n, -216n, 2n], [0n, "rt_ryu.g1a"], [28n, 10n, 10n], [5n, "e", "rt_ryu.g1b"], [4n, 2n, 0n], [3n, 5n, -224n, 2n], [0n, "rt_ryu.g1b"], [1n, 7n, 11n], [1n, 1n, 0n], [1n, 0n, 6n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [77n, 2n, 0n, 10n], [1n, 10n, 6n], [24n, 10n, 2n], [1n, 6n, 0n], [11n, 8n, 1n], [7n, "rt_ryu.g1"], [0n, "rt_ryu.g2"], [2n, 0n, 5n, -216n], [28n, 0n, 0n], [5n, "e", "rt_ryu.g3"], [0n, "rt_ryu.g2l"], [1n, 0n, 1n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [77n, 2n, 0n, 10n], [1n, 9n, 1n], [24n, 9n, 2n], [28n, 9n, 9n], [5n, "ne", "rt_ryu.g3"], [28n, 10n, 10n], [5n, "e", "rt_ryu.g2a"], [4n, 2n, 0n], [3n, 5n, -224n, 2n], [0n, "rt_ryu.g2a"], [1n, 1n, 0n], [1n, 0n, 7n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [1n, 7n, 0n], [1n, 0n, 6n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [77n, 2n, 0n, 10n], [1n, 10n, 6n], [24n, 10n, 2n], [1n, 6n, 0n], [11n, 8n, 1n], [7n, "rt_ryu.g2l"], [0n, "rt_ryu.g3"], [2n, 0n, 5n, -224n], [28n, 0n, 0n], [5n, "e", "rt_ryu.g4"], [10n, 10n, 5n], [5n, "ne", "rt_ryu.g4"], [1n, 0n, 6n], [31n, 0n, 1n], [28n, 0n, 0n], [5n, "ne", "rt_ryu.g4"], [4n, 10n, 4n], [0n, "rt_ryu.g4"], [1n, 0n, 6n], [22n, 6n, 1n], [5n, "ne", "rt_ryu.g5"], [2n, 2n, 5n, -184n], [28n, 2n, 2n], [5n, "e", "rt_ryu.ginc"], [2n, 2n, 5n, -216n], [28n, 2n, 2n], [5n, "e", "rt_ryu.ginc"], [0n, "rt_ryu.g5"], [10n, 10n, 5n], [5n, "b", "rt_ryu.gfin"], [0n, "rt_ryu.ginc"], [11n, 0n, 1n], [0n, "rt_ryu.gfin"], [3n, 5n, -256n, 0n], [3n, 5n, -240n, 8n], [0n, "rt_ryu.emit"], [2n, 0n, 5n, -256n], [9n, "rt_ryu.utoa"], [3n, 5n, -312n, 6n], [3n, 5n, -320n, 1n], [2n, 0n, 5n, -232n], [2n, 2n, 5n, -240n], [23n, 0n, 2n], [23n, 0n, 1n], [12n, 0n, 1n], [3n, 5n, -328n, 0n], [2n, 8n, 5n, -280n], [10n, 0n, -4n], [5n, "l", "rt_ryu.sci"], [10n, 0n, 14n], [5n, "g", "rt_ryu.sci"], [28n, 0n, 0n], [5n, "s", "rt_ryu.small"], [11n, 0n, 1n], [3n, 5n, -392n, 0n], [22n, 1n, 0n], [5n, "be", "rt_ryu.nofrac"], [2n, 6n, 5n, -312n], [1n, 1n, 0n], [9n, "rt_ryu.copy"], [4n, 0n, 46n], [39n, 8n, 0n, 0n], [11n, 8n, 1n], [2n, 0n, 5n, -392n], [2n, 6n, 5n, -312n], [23n, 6n, 0n], [2n, 1n, 5n, -320n], [24n, 1n, 0n], [9n, "rt_ryu.copy"], [7n, "rt_ryu.done"], [0n, "rt_ryu.nofrac"], [2n, 6n, 5n, -312n], [2n, 1n, 5n, -320n], [9n, "rt_ryu.copy"], [2n, 1n, 5n, -392n], [2n, 0n, 5n, -320n], [24n, 1n, 0n], [9n, "rt_ryu.zeros"], [4n, 0n, 46n], [39n, 8n, 0n, 0n], [4n, 0n, 48n], [39n, 8n, 1n, 0n], [11n, 8n, 2n], [7n, "rt_ryu.done"], [0n, "rt_ryu.small"], [4n, 0n, 48n], [39n, 8n, 0n, 0n], [4n, 0n, 46n], [39n, 8n, 1n, 0n], [11n, 8n, 2n], [2n, 1n, 5n, -328n], [61n, 1n], [12n, 1n, 1n], [9n, "rt_ryu.zeros"], [2n, 6n, 5n, -312n], [2n, 1n, 5n, -320n], [9n, "rt_ryu.copy"], [7n, "rt_ryu.done"], [0n, "rt_ryu.sci"], [2n, 6n, 5n, -312n], [4n, 1n, 1n], [9n, "rt_ryu.copy"], [4n, 0n, 46n], [39n, 8n, 0n, 0n], [11n, 8n, 1n], [2n, 1n, 5n, -320n], [10n, 1n, 1n], [5n, "be", "rt_ryu.sci0"], [12n, 1n, 1n], [2n, 6n, 5n, -312n], [11n, 6n, 1n], [9n, "rt_ryu.copy"], [7n, "rt_ryu.sci_e"], [0n, "rt_ryu.sci0"], [4n, 0n, 48n], [39n, 8n, 0n, 0n], [11n, 8n, 1n], [0n, "rt_ryu.sci_e"], [4n, 0n, 101n], [39n, 8n, 0n, 0n], [11n, 8n, 1n], [2n, 0n, 5n, -328n], [4n, 2n, 43n], [28n, 0n, 0n], [5n, "ns", "rt_ryu.sci_s"], [61n, 0n], [4n, 2n, 45n], [0n, "rt_ryu.sci_s"], [39n, 8n, 0n, 2n], [11n, 8n, 1n], [9n, "rt_ryu.utoa"], [9n, "rt_ryu.copy"], [0n, "rt_ryu.done"], [21n], [0n, "rt_ryu.utoa"], [14n, 6n, 5n, -336n], [0n, "rt_ryu.utl"], [1n, 11n, 0n], [4n, 9n, -3689348814741910323n], [63n, 9n], [35n, 2n, 3n], [1n, 0n, 2n], [77n, 2n, 0n, 10n], [24n, 11n, 2n], [11n, 11n, 48n], [12n, 6n, 1n], [39n, 6n, 0n, 11n], [28n, 0n, 0n], [5n, "ne", "rt_ryu.utl"], [14n, 1n, 5n, -336n], [24n, 1n, 6n], [21n], [0n, "rt_ryu.copy"], [1n, 7n, 8n], [54n], [1n, 8n, 7n], [21n], [0n, "rt_ryu.zeros"], [28n, 1n, 1n], [5n, "e", "rt_ryu.zret"], [4n, 0n, 48n], [0n, "rt_ryu.zl"], [39n, 8n, 0n, 0n], [11n, 8n, 1n], [12n, 1n, 1n], [5n, "ne", "rt_ryu.zl"], [0n, "rt_ryu.zret"], [21n], [0n, "rt_ryu.mp5"], [4n, 9n, 5n], [0n, "rt_ryu.mp5l"], [28n, 6n, 6n], [5n, "e", "rt_ryu.mp5y"], [1n, 0n, 7n], [4n, 2n, 0n], [65n, 9n], [28n, 2n, 2n], [5n, "ne", "rt_ryu.mp5n"], [1n, 7n, 0n], [12n, 6n, 1n], [7n, "rt_ryu.mp5l"], [0n, "rt_ryu.mp5y"], [4n, 0n, 1n], [21n], [0n, "rt_ryu.mp5n"], [4n, 0n, 0n], [21n], [0n, "rt_ryu.ms3"], [3n, 5n, -400n, 6n], [2n, 7n, 5n, -160n], [34n, 7n, 2n], [2n, 1n, 5n, -272n], [9n, "rt_ryu.ms"], [3n, 5n, -192n, 0n], [2n, 7n, 5n, -160n], [34n, 7n, 2n], [11n, 7n, 2n], [2n, 6n, 5n, -400n], [2n, 1n, 5n, -272n], [9n, "rt_ryu.ms"], [3n, 5n, -200n, 0n], [2n, 7n, 5n, -160n], [34n, 7n, 2n], [12n, 7n, 1n], [2n, 0n, 5n, -176n], [24n, 7n, 0n], [2n, 6n, 5n, -400n], [2n, 1n, 5n, -272n], [9n, "rt_ryu.ms"], [3n, 5n, -208n, 0n], [21n], [0n, "rt_ryu.ms"], [4n, 10n, 0n], [1n, 0n, 7n], [2n, 8n, 6n, 0n], [63n, 8n], [1n, 9n, 2n], [1n, 0n, 7n], [2n, 8n, 6n, 8n], [63n, 8n], [23n, 0n, 9n], [29n, 2n, 10n], [58n, 0n], [33n, 1n, 63n], [34n, 2n, 1n], [57n, 2n], [25n, 0n, 2n], [21n], [0n, "ry_ent"], [28n, 2n, 2n], [5n, "ne", "rt_ryu.ent_i"], [1n, 0n, 1n], [77n, 0n, 0n, 2521n], [35n, 0n, 16n], [77n, 2n, 0n, 26n], [1n, 8n, 1n], [24n, 8n, 2n], [15n, 9n, "rt_ryu_bsp"], [1n, 10n, 0n], [34n, 10n, 4n], [23n, 9n, 10n], [28n, 8n, 8n], [5n, "ne", "rt_ryu.ent_p1"], [2n, 0n, 9n, 0n], [3n, 11n, 0n, 0n], [2n, 0n, 9n, 8n], [3n, 11n, 8n, 0n], [1n, 6n, 11n], [21n], [0n, "rt_ryu.ent_p1"], [1n, 0n, 1n], [77n, 0n, 0n, 1217359n], [35n, 0n, 19n], [77n, 2n, 2n, 1217359n], [35n, 2n, 19n], [24n, 0n, 2n], [18n, 0n], [4n, 2n, 0n], [3n, 11n, 16n, 2n], [15n, 0n, "rt_ryu_csp"], [7n, "rt_ryu.ent_c"], [0n, "rt_ryu.ent_i"], [1n, 0n, 1n], [11n, 0n, 25n], [77n, 0n, 0n, 2521n], [35n, 0n, 16n], [77n, 2n, 0n, 26n], [1n, 8n, 2n], [24n, 8n, 1n], [15n, 9n, "rt_ryu_binv"], [1n, 10n, 0n], [34n, 10n, 4n], [23n, 9n, 10n], [28n, 8n, 8n], [5n, "ne", "rt_ryu.ent_i1"], [2n, 0n, 9n, 0n], [3n, 11n, 0n, 0n], [2n, 0n, 9n, 8n], [3n, 11n, 8n, 0n], [1n, 6n, 11n], [21n], [0n, "rt_ryu.ent_i1"], [1n, 0n, 2n], [77n, 0n, 0n, 1217359n], [35n, 0n, 19n], [1n, 2n, 1n], [77n, 2n, 2n, 1217359n], [35n, 2n, 19n], [24n, 0n, 2n], [18n, 0n], [2n, 0n, 9n, 0n], [2n, 2n, 9n, 8n], [4n, 7n, 0n], [12n, 0n, 1n], [30n, 2n, 7n], [3n, 11n, 0n, 0n], [3n, 11n, 8n, 2n], [1n, 9n, 11n], [4n, 2n, 1n], [3n, 11n, 16n, 2n], [15n, 0n, "rt_ryu_cinv"], [0n, "rt_ryu.ent_c"], [1n, 10n, 1n], [35n, 10n, 5n], [34n, 10n, 3n], [23n, 10n, 0n], [2n, 10n, 10n, 0n], [1n, 2n, 1n], [31n, 2n, 31n], [34n, 2n, 1n], [1n, 1n, 2n], [58n, 10n], [31n, 10n, 3n], [2n, 2n, 11n, 16n], [23n, 10n, 2n], [1n, 0n, 8n], [4n, 6n, 1n], [0n, "rt_ryu.ent_l"], [77n, 6n, 6n, 5n], [12n, 0n, 1n], [5n, "ne", "rt_ryu.ent_l"], [1n, 0n, 6n], [2n, 1n, 9n, 0n], [63n, 1n], [1n, 8n, 0n], [1n, 7n, 2n], [1n, 0n, 6n], [2n, 1n, 9n, 8n], [63n, 1n], [1n, 9n, 0n], [1n, 6n, 2n], [19n, 1n], [1n, 0n, 8n], [58n, 0n], [1n, 2n, 7n], [58n, 7n], [34n, 2n, 1n], [33n, 1n, 63n], [57n, 2n], [25n, 0n, 2n], [1n, 2n, 9n], [34n, 2n, 1n], [57n, 2n], [34n, 6n, 1n], [57n, 6n], [33n, 1n, 63n], [58n, 9n], [25n, 6n, 9n], [23n, 0n, 2n], [29n, 7n, 6n], [4n, 9n, 0n], [23n, 0n, 10n], [29n, 7n, 9n], [3n, 11n, 0n, 0n], [3n, 11n, 8n, 7n], [1n, 6n, 11n], [21n]];
}

function xaSysLoweredSteps(g) {
  if (al_equal(g, "pairs")) {
    return xaSysLoweredPairs();
  } else if (al_equal(g, "preds")) {
    return xaSysLoweredPreds();
  } else if (al_equal(g, "length")) {
    return xaSysLoweredLength();
  } else if (al_equal(g, "member")) {
    return xaSysLoweredMember();
  } else if (al_equal(g, "sha-core")) {
    return xaSysLoweredShaCore();
  } else if (al_equal(g, "sha-builtins")) {
    return xaSysLoweredShaBuiltins();
  } else if (al_equal(g, "list-bulk")) {
    return xaSysLoweredListBulk();
  } else if (al_equal(g, "reverse")) {
    return xaSysLoweredReverse();
  } else if (al_equal(g, "fbip-reverse")) {
    return xaSysLoweredFbipReverse();
  } else if (al_equal(g, "nth-elt")) {
    return xaSysLoweredNthElt();
  } else if (al_equal(g, "vec-head")) {
    return xaSysLoweredVecHead();
  } else if (al_equal(g, "vec-ref")) {
    return xaSysLoweredVecRef();
  } else if (al_equal(g, "vec-lenp")) {
    return xaSysLoweredVecLenp();
  } else if (al_equal(g, "nsec-env")) {
    return xaSysLoweredNsecEnv();
  } else if (al_equal(g, "nsec-cookie")) {
    return xaSysLoweredNsecCookie();
  } else if (al_equal(g, "nsec-mac")) {
    return xaSysLoweredNsecMac();
  } else if (al_equal(g, "nsec-server-hs")) {
    return xaSysLoweredNsecServerHs();
  } else if (al_equal(g, "nsec-client-hs")) {
    return xaSysLoweredNsecClientHs();
  } else if (al_equal(g, "hs-slots")) {
    return xaSysLoweredHsSlots();
  } else if (al_equal(g, "hs-rel")) {
    return xaSysLoweredHsRel();
  } else if (al_equal(g, "os-cold")) {
    return xaSysLoweredOsCold();
  } else if (al_equal(g, "ux-write-bounded")) {
    return xaSysLoweredUxWriteBounded();
  } else if (al_equal(g, "ux-write-close")) {
    return xaSysLoweredUxWriteClose();
  } else if (al_equal(g, "f64-el")) {
    return xaSysLoweredF64El();
  } else if (al_equal(g, "f64-ryu")) {
    return xaSysLoweredF64Ryu();
  } else {
    return null;
  }
}

