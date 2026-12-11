// [Alien pure view (rust) | 265 fns, 0 structs | 0 effectful]
fn cons<A, B, A0: Into<A>, B0: Into<B>>(a: A0, b: B0) -> (A, B) { (a.into(), b.into()) }
fn concat(a: impl AsRef<str>, b: impl AsRef<str>) -> String { format!("{}{}", a.as_ref(), b.as_ref()) }
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_map_fold(fn, init, m): unordered entry fold; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
pub trait AlienTruthy { fn is_alien_truthy(&self) -> bool; } // nil is the only false value
impl AlienTruthy for bool { fn is_alien_truthy(&self) -> bool { *self } }
impl<T> AlienTruthy for Option<T> { fn is_alien_truthy(&self) -> bool { self.is_some() } } // nil is spelled None
impl<T> AlienTruthy for Vec<T> { fn is_alien_truthy(&self) -> bool { true } } // an empty vec is true in Alien
impl<T> AlienTruthy for [T] { fn is_alien_truthy(&self) -> bool { true } }
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Symbol or string name of evidence head `x` ("" for anything else).
// local
fn xav_a64_csp_head(x: Val) -> String {
    if pairp(x) {
        let h = head(x);
        if (symbolp(h) || stringp(h)) {
            h.to_string()
        } else {
            ""
        }
    } else {
        ""
    }
}

/// Name of an atom (symbol or string), else "".
// local
fn xav_a64_csp_atom(x: Val) -> String {
    if (symbolp(x) || stringp(x)) {
        x.to_string()
    } else {
        ""
    }
}

/// The unique `(csp-v1 ...)` section of evidence sections `secs`, or a diagnostic string (unknown or duplicate section).
// local
fn xav_a64_csp_find_sec(secs: Val, found: Val) -> Val {
    if secs.is_none() {
        if found.is_none() {
            "evidence lacks its (csp-v1 ...) section"
        } else {
            found
        }
    } else if (!pairp(secs)) {
        "malformed evidence section list"
    } else if (xav_a64_csp_head(head(secs)) == "csp-v1") {
        if found.is_none() {
            xav_a64_csp_find_sec(tail(secs), head(secs))
        } else {
            "duplicate (csp-v1 ...) evidence section"
        }
    } else if al_truthy(&({
        let h = xav_a64_csp_head(head(secs));
        ((h == "tier2-v1") || ((h == "air-fn") || (h == "rodata")))
    })) {
        xav_a64_csp_find_sec(tail(secs), found)
    } else {
        concat("unknown evidence section: ", xav_a64_csp_head(head(secs)))
    }
}

/// Canonical path name of an imap / def / origin path form: "main", "fast", "slow", "rt-cold", "dup" (`(dup K)`, the
/// K-th duplicate of an instruction's hot code a pass copied, K >= 1) or "pro" (`(pro)`, a shrink-wrapped frame push
/// between a prefix and the body), else "".
// local
fn xav_a64_csp_path(p: Val) -> String {
    let s = (if pairp(p) { xav_a64_csp_head(p) } else { xav_a64_csp_atom(p) });
    if (pairp(p) && (s == "rt-cold") && (xav_list_len(p) == 2) && al_truthy(&(fixnump(nth(1, p))))) {
        "rt-cold"
    } else if (pairp(p) &&
        (s == "dup") &&
        (xav_list_len(p) == 2) &&
        al_truthy(&(fixnump(nth(1, p)))) &&
        (nth(1, p) >= 1)) {
        "dup"
    } else if (pairp(p) && (s == "pro") && tail(p).is_none()) {
        "pro"
    } else if pairp(p) {
        ""
    } else if ((s == "main") || (s == "fast") || (s == "slow")) {
        s
    } else {
        ""
    }
}

/// True for a fixnum list of length `k`.
// local
fn xav_a64_csp_fx_list_p(xs: Val, k: i64) -> bool {
    if (k == 0) {
        xs.is_none()
    } else if (!pairp(xs)) {
        None
    } else if (!al_truthy(&(fixnump(head(xs))))) {
        None
    } else {
        xav_a64_csp_fx_list_p(tail(xs), al_wrap((k - 1)))
    }
}

/// Diagnostic for a malformed `(BLK IDX PATH START END)` imap entry list, or nil.
// local
fn xav_a64_csp_imap_shape_err(es: Val) -> Option<String> {
    if es.is_none() {
        None
    } else if (!pairp(es)) {
        "malformed (imap ...) section"
    } else if al_truthy(&({
        let e = head(es);
        (!(pairp(e) &&
            (xav_list_len(e) == 5) &&
            al_truthy(&(fixnump(nth(0, e)))) &&
            al_truthy(&(fixnump(nth(1, e)))) &&
            (!(xav_a64_csp_path(nth(2, e)) == "")) &&
            al_truthy(&(fixnump(nth(3, e)))) &&
            al_truthy(&(fixnump(nth(4, e))))))
    })) {
        concat("malformed imap range: ", head(es).to_string())
    } else {
        xav_a64_csp_imap_shape_err(tail(es))
    }
}

/// True when `as` is a non-empty list of `(PATH MACH-IDX RES-POS)` anchors.
// local
fn xav_a64_csp_anchors_p(as_: Val) -> bool {
    if pairp(as_) {
        xav_list_fold(
            (|ok: bool, a| -> bool {
                if al_truthy(&(ok)) {
                    if pairp(a) {
                        if al_truthy(&(if ((xav_list_len(a) == 3) && (!(xav_a64_csp_path(nth(0, a)) == ""))) {
                                true
                            } else {
                                if (xav_list_len(a) == 4) {
                                    (if al_truthy(&(xav_a64_csp_dup_anchor_p(a))) { stringp(nth(3, a)) } else { None })
                                } else {
                                    None
                                }
                            })) {
                            (if al_truthy(&(fixnump(nth(1, a)))) { fixnump(nth(2, a)) } else { None })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }),
            true,
            as_
        )
    } else {
        None
    }
}

/// True for a duplicate-range anchor `(dup J POS LOC)` (the value computed again by a copy of its position's code, in
/// register LOC of its own).
// local
fn xav_a64_csp_dup_anchor_p(a: Val) -> bool {
    (pairp(a) && ((xav_list_len(a) == 4) && (xav_a64_csp_atom(nth(0, a)) == "dup")))
}

/// Location of anchor `a` of a def record of location `loc`: its own for a duplicate-range anchor.
// local
fn xav_a64_csp_anchor_loc(a: Vec<Val>, loc: String) -> String {
    if al_truthy(&(xav_a64_csp_dup_anchor_p(a))) {
        nth(3, a)
    } else {
        loc
    }
}

/// Diagnostic for a malformed `(VID ((PATH J RES) | (dup J RES LOC) ...) LOC)` def list, or nil.
// local
fn xav_a64_csp_def_shape_err(ds: Val) -> Option<String> {
    if ds.is_none() {
        None
    } else if (!pairp(ds)) {
        "malformed (def ...) section"
    } else if al_truthy(&({
        let d = head(ds);
        (!(pairp(d) &&
            (xav_list_len(d) == 3) &&
            stringp(nth(0, d)) &&
            al_truthy(&(xav_a64_csp_anchors_p(nth(1, d)))) &&
            stringp(nth(2, d))))
    })) {
        concat("malformed def record: ", head(ds).to_string())
    } else {
        xav_a64_csp_def_shape_err(tail(ds))
    }
}

/// Diagnostic for a malformed `(IDX ORIGIN SP)` call record list, or nil.
// local
fn xav_a64_csp_calls_shape_err(recs: Val) -> Option<String> {
    if recs.is_none() {
        None
    } else if (!pairp(recs)) {
        "malformed (calls ...) section"
    } else if al_truthy(&({
        let r = head(recs);
        (!(pairp(r) &&
            (xav_list_len(r) == 3) &&
            al_truthy(&(fixnump(nth(0, r)))) &&
            pairp(nth(1, r)) &&
            al_truthy(&(fixnump(nth(2, r))))))
    })) {
        concat("malformed call record: ", head(recs).to_string())
    } else {
        xav_a64_csp_calls_shape_err(tail(recs))
    }
}

/// Diagnostic for a malformed `(site IDX (plan (REG CLASS OFF) ...))` record list, or nil (an empty plan is legal: a
/// converted call with nothing live in caller-saved registers).
// local
fn xav_a64_csp_sites_shape_err(sites: Val) -> Option<String> {
    if sites.is_none() {
        None
    } else if (!pairp(sites)) {
        "malformed site list"
    } else if al_truthy(&({
        let s = head(sites);
        (!((xav_a64_csp_head(s) == "site") &&
            (xav_list_len(s) == 3) &&
            al_truthy(&(fixnump(nth(1, s)))) &&
            (xav_a64_csp_head(nth(2, s)) == "plan") &&
            al_truthy(&(xav_a64_csp_plan_shape_p(tail(nth(2, s)))))))
    })) {
        concat("malformed site record: ", head(sites).to_string())
    } else {
        xav_a64_csp_sites_shape_err(tail(sites))
    }
}

/// True when every plan entry is `("xN"|"dN" val|raw|fp OFF)`.
// local
fn xav_a64_csp_plan_shape_p(ents: Val) -> bool {
    if ents.is_none() {
        true
    } else if (!pairp(ents)) {
        None
    } else if al_truthy(&({
        let e = head(ents);
        if pairp(e) {
            if (xav_list_len(e) == 3) {
                if stringp(nth(0, e)) {
                    if al_truthy(&(fixnump(nth(2, e)))) {
                        {
                            let c = xav_a64_csp_atom(nth(1, e));
                            ((c == "val") || ((c == "raw") || (c == "fp")))
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    })) {
        xav_a64_csp_plan_shape_p(tail(ents))
    } else {
        None
    }
}

/// `xs` without its first `k` elements.
// local
fn xav_a64_csp_drop(xs: Val, k: i64) -> Val {
    if ((k <= 0) || (!pairp(xs))) {
        xs
    } else {
        xav_a64_csp_drop(tail(xs), al_wrap((k - 1)))
    }
}

/// True for an instruction that ends a straight-line run: a label, branch, call, return or trap.
// local
fn xav_a64_csp_cut_p(ins: Vec<Val>) -> bool {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("lbl") || __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("bl") || __xar_case_k == sym("blr") || __xar_case_k == sym("brk") {
        true
    } else {
        None
    }
}

/// True for a branch or return that ends a machine basic block (calls do not).
// local
fn xav_a64_csp_br_p(ins: Vec<Val>) -> bool {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
        true
    } else {
        None
    }
}

/// True for an unconditional transfer (no fallthrough successor).
// local
fn xav_a64_csp_uncond_p(ins: Vec<Val>) -> bool {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") || __xar_case_k == sym("ret") || __xar_case_k == sym("br") || __xar_case_k == sym("brk") {
        true
    } else {
        None
    }
}

/// Branch target label of `ins` (the last label-like operand of a branch), or nil.
// local
fn xav_a64_csp_br_tgt(ins: Vec<Val>) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("b") || __xar_case_k == sym("b-far") {
        xav_i1(ins)
    } else if __xar_case_k == sym("bcond") || __xar_case_k == sym("bcond-far") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbz-far") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("cbnz-far") {
        xav_i2(ins)
    } else if __xar_case_k == sym("tbz") || __xar_case_k == sym("tbz-far") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("tbnz-far") {
        xav_i3(ins)
    } else {
        None
    }
}

/// Verifier noreturn routine set (`bl` of one is followed by `brk #0`): every `rt_err_*`, the bounds, divide, stack,
/// fuel, capability and out-of-memory traps.
pub fn xav_a64_csp_noreturn_p(lbl: Val) -> bool {
    if stringp(lbl) {
        al_or(
            xav_str_starts_with_p(lbl, "rt_err_"),
            || (
                (lbl == "rt_prim_oob") ||
                (
                    (lbl == "rt_prim_oob_val") ||
                    (
                        (lbl == "rt_div_zero") ||
                        (
                            (lbl == "rt_sb_stack_err") ||
                            (
                                (lbl == "rt_sandbox_fuel_err") ||
                                ((lbl == "rt_sb_cap_err") || ((lbl == "rt_gc_oom") || (lbl == "rt_fatal_str")))
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    }
}

/// GPR read mask of `ins`: value sources plus the base (and index) register of every memory access.
// local
fn xav_a64_csp_gpr_reads(ins: Vec<Val>) -> i64 {
    let base = {
        let __xar_case_k = head(ins);
        if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-q") || __xar_case_k == sym("ldr-q") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("str-w") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("str-h") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("ldar-x") || __xar_case_k == sym("ldar-w") || __xar_case_k == sym("ldaxr-x") || __xar_case_k == sym("ldaxr-w") {
            xav_i2(ins)
        } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("ldp-d-off") || __xar_case_k == sym("ldp-q-off") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") || __xar_case_k == sym("ldp-post") || __xar_case_k == sym("stp-pre") {
            xav_i3(ins)
        } else {
            -1
        }
    };
    let dyn_ = xav_a64_dyn_index(ins);
    ((xav_a64_gpr_val_read_mask(ins) | (if (al_truthy(&(fixnump(base))) && (base >= 0) && (base < 31)) { xav_bit(base) } else { 0 })) | if (al_truthy(&(fixnump(dyn_))) && (dyn_ >= 0) && (dyn_ < 31) && (!(dyn_ == base))) {
        xav_bit(dyn_)
    } else {
        0
    })
}

/// FP/SIMD read mask of `ins`: compute sources plus the stored registers of FP and Q stores.
// local
fn xav_a64_csp_fp_reads(ins: Vec<Val>) -> i64 {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") || __xar_case_k == sym("str-rd") {
        xav_a64_vbit(xav_i1(ins))
    } else if __xar_case_k == sym("stp-d-off") || __xar_case_k == sym("stp-q-off") {
        (xav_a64_vbit(xav_i1(ins)) | xav_a64_vbit(xav_i2(ins)))
    } else {
        xav_a64_fp_src_mask(ins)
    }
}

/// `(base . (lo . hi))` of a store to `[base + off]` (single, pair, partial or FP), or nil.
// local
fn xav_a64_csp_store_span(ins: Vec<Val>) -> Val {
    let (is_st, base, lo, hi) = xav_a64_store_span(ins);
    if (al_truthy(&(is_st)) && (!(al_eq(head(ins), sym("stp-pre"))))) {
        cons(base, cons(lo, hi))
    } else {
        None
    }
}

/// `(base . (lo . width))` of an immediate-offset load (single or pair), or nil.
// local
fn xav_a64_csp_load_span(ins: Vec<Val>) -> Val {
    let op = head(ins);
    let w = xav_a64_load_width(op);
    let pair_p = member(op, vec![sym("ldp-off"), sym("ldp-d-off"), sym("ldp-q-off")]);
    if ((w == 0) || al_eq(op, sym("ldp-post")) || (xav_a64_dyn_index(ins) >= 0)) {
        None
    } else {
        cons((if al_truthy(&(pair_p)) { xav_i3(ins) } else { xav_i2(ins) }), cons(xav_a64_load_off(ins), w))
    }
}

/// True when op stores a full 8-byte X register word (single or pair).
// local
fn xav_a64_csp_xstore_p(op: Val) -> bool {
    let __xar_case_k = op;
    if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") || __xar_case_k == sym("stp-off") {
        true
    } else {
        None
    }
}

/// Constant held by GPR `r` at index `k` from a `movz`/`movk` chain in v[i, k), or -1 when unknown (xzr counts as 0).
// local
fn xav_a64_csp_const(v: Vec<Val>, i: i64, k: i64, r: i64, acc: i64) -> i64 {
    if (r == 31) {
        0
    } else if (i >= k) {
        acc
    } else {
        let ins = al_at(v, i);
        xav_a64_csp_const(v, al_wrap((i + 1)), k, r, (if (al_eq(head(ins), sym("movz")) && (xav_i1(ins) == r)) { al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63))) } else { (if (al_eq(head(ins), sym("movk")) && (xav_i1(ins) == r) && (acc >= 0)) { (al_wrap((acc - (acc & al_wrap((65535 << (al_wrap((16 * xav_i3(ins))) & 63)))))) | al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))) } else { (if (!((xav_a64_gpr_write_mask(ins) & xav_bit(r)) == 0)) { -1 } else { acc }) }) }))
    }
}

/// First index of the frame push `(stp-pre 29 30 31 -2)` in v[i, n), or -1.
// local
fn xav_a64_csp_push(v: Vec<Val>, i: i64, n: i64) -> i64 {
    if (i >= n) {
        -1
    } else if (al_at(v, i) == vec![sym("stp-pre"), 29, 30, 31, -2]) {
        i
    } else {
        xav_a64_csp_push(v, al_wrap((i + 1)), n)
    }
}

/// Association lookup of `k` in alist `xs`, or nil.
// local
fn xav_a64_csp_alist(k: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (head(head(xs)) == k) {
        head(xs)
    } else {
        xav_a64_csp_alist(k, tail(xs))
    }
}

/// `xb` without register `r` when the write mask `wm` (-1: unconditionally) covers it.
// local
fn xav_a64_csp_xb_drop(r: i64, xb: Val, wm: i64) -> Val {
    if ((wm & xav_bit(r)) == 0) {
        xb
    } else {
        xav_list_fold(
            (|acc: Val, e| -> Val {
                if (head(e) == r) {
                    acc
                } else {
                    append(acc, vec![e])
                }
            }),
            None,
            xb
        )
    }
}

/// Straight-line x29-relative address registers `xb` (`(reg . off)`, `off` nil when x29-derived with an unknown
/// offset) after `ins`, over every GPR: moves, `add`/`sub` immediates (`i12` forms shifted by 12) and register adds of
/// a known `movz` constant (`kb`: constant registers) keep exact offsets; any other write of an x29-derived source makes
/// the destination unknown; other writes drop the register.
// local
fn xav_a64_csp_xb_step(ins: Vec<Val>, xb: Val, kb: Val) -> Val {
    let op = head(ins);
    let wm = xav_a64_gpr_write_mask(ins);
    let d = xav_i1(ins);
    let src = xav_a64_gpr_val_read_mask(ins);
    let b2 = xav_a64_csp_fb(xav_i2(ins), xb);
    let b3 = xav_a64_csp_fb(xav_i3(ins), xb);
    let sub_p = member(op, vec![sym("sub-i"), sym("sub-i12"), sym("sub-r")]);
    let off = {
        let __xar_case_k = op;
        if __xar_case_k == sym("mov-rr") {
            b2
        } else if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") {
            if al_truthy(&(fixnump(b2))) {
                let k = if al_truthy(&(member(op, vec![sym("add-i12"), sym("sub-i12")]))) {
                    al_wrap((xav_i3(ins) * 4096))
                } else {
                    xav_i3(ins)
                };
                if al_truthy(&(sub_p)) {
                    al_wrap((b2 - k))
                } else {
                    al_wrap((b2 + k))
                }
            } else {
                b2
            }
        } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") {
            let c3 = xav_a64_csp_alist(xav_i3(ins), kb);
            if (al_truthy(&(fixnump(b2))) && pairp(c3)) {
                if al_truthy(&(sub_p)) {
                    al_wrap((b2 - tail(c3)))
                } else {
                    al_wrap((b2 + tail(c3)))
                }
            } else if ((!b2.is_none()) || (!b3.is_none())) {
                sym("unk")
            } else {
                None
            }
        } else {
            if al_truthy(&(xav_a64_csp_any_fb_p(src, xb))) {
                sym("unk")
            } else {
                None
            }
        }
    };
    if (al_eq(op, sym("bl")) || al_eq(op, sym("blr"))) {
        xav_a64_csp_xb_drop_mask(xb, wm)
    } else if ((wm == 0) || (!al_truthy(&(fixnump(d)))) || (d >= 31)) {
        xb
    } else if off.is_none() {
        xav_a64_csp_xb_drop(d, xb, -1)
    } else {
        cons(cons(d, (if al_eq(off, sym("unk")) { None } else { off })), xav_a64_csp_xb_drop(d, xb, -1))
    }
}

/// x29 offset of address register `r` under `xb`: 0 for x29 itself, the recorded offset, `unk` for an x29-derived
/// register of unknown offset, else nil.
// local
fn xav_a64_csp_fb(r: Val, xb: Val) -> Val {
    if (r == 29) {
        0
    } else if (!al_truthy(&(fixnump(r)))) {
        None
    } else if pairp(xav_a64_csp_alist(r, xb)) {
        let o = tail(xav_a64_csp_alist(r, xb));
        if o.is_none() {
            sym("unk")
        } else {
            o
        }
    } else {
        None
    }
}

/// True when a register of read mask `m` is x29 or x29-derived under `xb`.
// local
fn xav_a64_csp_any_fb_p(m: i64, xb: Val) -> bool {
    if (!((m & xav_bit(29)) == 0)) {
        true
    } else {
        xav_list_fold(
            (|acc: bool, e| -> bool {
                (if al_truthy(&(acc)) { acc } else { (!((m & xav_bit(head(e))) == 0)) })
            }),
            None,
            xb
        )
    }
}

/// `xb` without the registers of write mask `wm`.
// local
fn xav_a64_csp_xb_drop_mask(xb: Val, wm: i64) -> Val {
    xav_list_fold(
        (|acc: Val, e| -> Val {
            if ((wm & xav_bit(head(e))) == 0) {
                append(acc, vec![e])
            } else {
                acc
            }
        }),
        None,
        xb
    )
}

/// Constant registers `kb` (`(reg . value)`) after `ins`: `movz` defines, `movk` updates, any other write drops.
// local
fn xav_a64_csp_kb_step(ins: Vec<Val>, kb: Val) -> Val {
    let op = head(ins);
    let d = xav_i1(ins);
    let wm = xav_a64_gpr_write_mask(ins);
    let old = (if al_truthy(&(fixnump(d))) { xav_a64_csp_alist(d, kb) } else { None });
    let kb1 = xav_a64_csp_xb_drop_mask(kb, wm);
    if al_eq(op, sym("movz")) {
        cons(cons(d, al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))), kb1)
    } else if (al_eq(op, sym("movk")) && pairp(old)) {
        let acc = tail(old);
        cons(
            cons(
                d,
                (al_wrap((acc - (acc & al_wrap((65535 << (al_wrap((16 * xav_i3(ins))) & 63)))))) | al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63))))
            ),
            kb1
        )
    } else {
        kb1
    }
}

/// `(lo . hi)` x29-relative byte span of store `ins` under the address registers `xb`, `unk` for a store through an
/// x29-derived register of unknown offset, or nil for a non-frame store.
// local
fn xav_a64_csp_fspan(ins: Vec<Val>, xb: Val) -> Val {
    let sp = xav_a64_csp_store_span(ins);
    let adj = (if pairp(sp) { xav_a64_csp_fb(head(sp), xb) } else { None });
    if adj.is_none() {
        None
    } else if al_eq(adj, sym("unk")) {
        sym("unk")
    } else {
        cons(al_wrap((adj + head(tail(sp)))), al_wrap((adj + tail(tail(sp)))))
    }
}

/// True when vector register `r` holds a nil vector at `j`: its last write in v(p, j] is `v-dup-gpr` of a GPR holding 7.
// local
fn xav_a64_csp_vnil_p(v: Vec<Val>, p: i64, j: i64, r: Val) -> bool {
    if (j <= p) {
        None
    } else if (!((xav_a64_fp_dest_mask(al_at(v, j)) & xav_a64_vbit(r)) == 0)) {
        let ins = al_at(v, j);
        (
            al_eq(head(ins), sym("v-dup-gpr")) &&
            (xav_a64_csp_const(v, al_wrap((p + 1)), j, xav_i3(ins), -1) == 7)
        )
    } else {
        xav_a64_csp_vnil_p(v, p, al_wrap((j - 1)), r)
    }
}

/// True when GPR `r` may source the prologue word at x29 offset `woff` (nil when unknown) at index `i` (push at `p`):
/// `xzr`, a callee-saved GPR `x19..x25`, or `x16`/`x17` holding nil (7), or any known constant for the header word.
/// The GC footprint words are restricted further by xav-a64-csp-pro-store-err.
// local
fn xav_a64_csp_pro_src_ok(v: Vec<Val>, p: i64, i: i64, r: Val, woff: Val) -> bool {
    if (!al_truthy(&(fixnump(r)))) {
        None
    } else if ((r == 31) || ((r >= 19) && (r <= 25))) {
        true
    } else if ((r == 16) || (r == 17)) {
        let c = xav_a64_csp_const(v, al_wrap((p + 1)), i, r, -1);
        if (woff == -8) {
            (c >= 0)
        } else {
            (c == 7)
        }
    } else {
        None
    }
}

/// True for the instruction at `i` of the frame-setup sequence after the push at `p` (`xb`: x29-derived address
/// registers): frame pointer and stack adjustments, `x16`/`x17` constants and frame addresses, the nil vector, stores of
/// prologue sources (xav-a64-csp-pro-src-ok, `d8..d15`, nil vectors) and the uncounted `stp Rt, xzr, [x29, #-16]` raw
/// save with its zero count. The first other instruction ends it.
pub fn xav_a64_csp_pro_p(v: Vec<Val>, p: i64, i: i64, xb: Val) -> bool {
    let ins = al_at(v, i);
    let op = head(ins);
    let fs = xav_a64_csp_fspan(ins, xb);
    let w0 = (if pairp(fs) { head(fs) } else { None });
    let w1 = (if pairp(fs) { al_wrap((head(fs) + 8)) } else { None });
    let __xar_case_k = op;
    if __xar_case_k == sym("mov-rr") {
        (ins == vec![sym("mov-rr"), 29, 31])
    } else if __xar_case_k == sym("sub-i") || __xar_case_k == sym("sub-i12") {
        (
            ((xav_i1(ins) == 31) && (xav_i2(ins) == 31)) ||
            (((xav_i1(ins) == 16) || (xav_i1(ins) == 17)) && (xav_i2(ins) == 29))
        )
    } else if __xar_case_k == sym("add-i") {
        (((xav_i1(ins) == 16) || (xav_i1(ins) == 17)) && (xav_i2(ins) == 29))
    } else if __xar_case_k == sym("sub-ext") {
        ((xav_i1(ins) == 31) && (xav_i2(ins) == 31))
    } else if __xar_case_k == sym("movz") || __xar_case_k == sym("movk") {
        ((xav_i1(ins) == 16) || (xav_i1(ins) == 17))
    } else if __xar_case_k == sym("v-dup-gpr") {
        ((xav_i3(ins) == 16) || (xav_i3(ins) == 17))
    } else if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") {
        (if pairp(fs) { xav_a64_csp_pro_src_ok(v, p, i, xav_i1(ins), w0) } else { None })
    } else if __xar_case_k == sym("stp-off") {
        if pairp(fs) {
            if ((xav_i2(ins) == 31) && (xav_i3(ins) == 29) && (xav_i4(ins) == -2)) {
                true
            } else {
                if al_truthy(&(xav_a64_csp_pro_src_ok(v, p, i, xav_i1(ins), w0))) {
                    xav_a64_csp_pro_src_ok(v, p, i, xav_i2(ins), w1)
                } else {
                    None
                }
            }
        } else {
            None
        }
    } else if __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") {
        if pairp(fs) {
            if al_truthy(&(fixnump(xav_i1(ins)))) {
                ((xav_i1(ins) >= 8) && (xav_i1(ins) <= 15))
            } else {
                None
            }
        } else {
            None
        }
    } else if __xar_case_k == sym("stp-d-off") {
        if pairp(fs) {
            if al_truthy(&(fixnump(xav_i1(ins)))) {
                if (xav_i1(ins) >= 8) {
                    if (xav_i1(ins) <= 15) {
                        if al_truthy(&(fixnump(xav_i2(ins)))) {
                            ((xav_i2(ins) >= 8) && (xav_i2(ins) <= 15))
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else if __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") {
        (if pairp(fs) { xav_a64_csp_vnil_p(v, p, al_wrap((i - 1)), xav_i1(ins)) } else { None })
    } else if __xar_case_k == sym("stp-q-off") {
        if pairp(fs) {
            if al_truthy(&(xav_a64_csp_vnil_p(v, p, al_wrap((i - 1)), xav_i1(ins)))) {
                xav_a64_csp_vnil_p(v, p, al_wrap((i - 1)), xav_i2(ins))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// First index at or after `i` outside the prologue region of the push at `p`, or n.
pub fn xav_a64_csp_pro_end(v: Vec<Val>, p: i64, i: i64, n: i64, xb: Val) -> i64 {
    if (i >= n) {
        n
    } else if al_truthy(&(xav_a64_csp_pro_p(v, p, i, xb))) {
        xav_a64_csp_pro_end(v, p, al_wrap((i + 1)), n, xav_a64_csp_xb_step(al_at(v, i), xb, None))
    } else {
        i
    }
}

/// Index of the count-header store (span covering `[x29 - 8, x29)`) in the region v[i, e), or -1.
// local
fn xav_a64_csp_hdr(v: Vec<Val>, i: i64, e: i64, xb: Val) -> i64 {
    if (i >= e) {
        -1
    } else {
        let fs = xav_a64_csp_fspan(al_at(v, i), xb);
        if (pairp(fs) && (head(fs) < 0) && (tail(fs) > -8)) {
            i
        } else {
            xav_a64_csp_hdr(v, al_wrap((i + 1)), e, xav_a64_csp_xb_step(al_at(v, i), xb, None))
        }
    }
}

/// Last index in the region v[i, e) of a store overlapping `[x29 - 8*(N+1), x29)`, at least `last`.
// local
fn xav_a64_csp_last_fp_store(v: Vec<Val>, i: i64, e: i64, nn: i64, last: i64, xb: Val) -> i64 {
    if (i >= e) {
        last
    } else {
        let fs = xav_a64_csp_fspan(al_at(v, i), xb);
        xav_a64_csp_last_fp_store(v, al_wrap((i + 1)), e, nn, if (pairp(fs) && (head(fs) < 0) && (tail(fs) > al_wrap((-8 * al_wrap((nn + 1)))))) {
            i
        } else {
            last
        }, xav_a64_csp_xb_step(al_at(v, i), xb, None))
    }
}

/// Slot count written by the header store `h` of the region of the push at `p`: the constant of `Rt2` of
/// `stp Rt1, Rt2, [x29, #-16]` or of `Rt` of `stur Rt, [x29, #-8]`; 0 for any other shape.
// local
fn xav_a64_csp_hdr_count(v: Vec<Val>, p: i64, h: i64) -> i64 {
    let ins = al_at(v, h);
    if (al_eq(head(ins), sym("stp-off")) && (xav_i3(ins) == 29) && (xav_i4(ins) == -2)) {
        xav_a64_csp_const(v, al_wrap((p + 1)), h, xav_i2(ins), -1)
    } else if (al_eq(head(ins), sym("stur-x")) && (xav_i2(ins) == 29) && (xav_i3(ins) == -8)) {
        xav_a64_csp_const(v, al_wrap((p + 1)), h, xav_i1(ins), -1)
    } else {
        0
    }
}

/// `(N . PEND)` of the first counted prologue region of v[i, n): the count its header writes and the index of its last
/// footprint store, or `(0 . -1)` when no frame-push region writes a count (frameless, uncounted, bare trap pads).
// local
fn xav_a64_csp_frame_from(v: Vec<Val>, i: i64, n: i64) -> Val {
    let p = xav_a64_csp_push(v, i, n);
    let e = (if (p < 0) { -1 } else { xav_a64_csp_pro_end(v, p, al_wrap((p + 1)), n, None) });
    let h = (if (p < 0) { -1 } else { xav_a64_csp_hdr(v, al_wrap((p + 1)), e, None) });
    let nn = (if (h < 0) { 0 } else { xav_a64_csp_hdr_count(v, p, h) });
    if (p < 0) {
        cons(0, -1)
    } else if (nn > 0) {
        cons(nn, xav_a64_csp_last_fp_store(v, al_wrap((p + 1)), e, nn, h, None))
    } else {
        xav_a64_csp_frame_from(v, al_wrap((p + 1)), n)
    }
}

/// `(N . PEND)` re-derived from the prologue regions of `v` (xav-a64-csp-frame-from).
pub fn xav_a64_csp_frame(v: Vec<Val>) -> Val {
    xav_a64_csp_frame_from(v, 0, v.len())
}

/// Prologue-region map of `v`: a vector holding, at every index inside a frame-push region, the index of its push
/// (-1 elsewhere).
// local
fn xav_a64_csp_pro_map(v: Vec<Val>, i: i64, n: i64, acc: Vec<Val>, p: i64, pe: i64) -> Vec<Val> {
    if (i >= n) {
        apply(vec, reverse(acc))
    } else {
        let push_p = (al_at(v, i) == vec![sym("stp-pre"), 29, 30, 31, -2]);
        let p1 = (if al_truthy(&(push_p)) { i } else { p });
        let pe1 = (if al_truthy(&(push_p)) { xav_a64_csp_pro_end(v, i, al_wrap((i + 1)), n, None) } else { (if (i >= pe) { -1 } else { pe }) });
        xav_a64_csp_pro_map(v, al_wrap((i + 1)), n, cons((if ((!al_truthy(&(push_p))) && (pe1 >= 0) && (i < pe1)) { p1 } else { -1 }), acc), p1, pe1)
    }
}

/// True when GPR `r` holds `7` at index `i` (region from `p`) or is a root register `x19..x22`.
// local
fn xav_a64_csp_root_or_nil_p(v: Vec<Val>, p: i64, i: i64, r: Val) -> bool {
    if al_truthy(&(fixnump(r))) {
        (((r >= 19) && (r <= 22)) || (xav_a64_csp_const(v, al_wrap((p + 1)), i, r, -1) == 7))
    } else {
        None
    }
}

/// Diagnostic for a prologue-region store `ins` at `i` writing the count header (count `nn`, push at `p`), or nil:
/// `stp Rt1, Rt2, [x29, #-16]` with `Rt2` the count and `Rt1` nil or a root register, `stur Rt, [x29, #-8]` with the
/// count, or a zero count in an uncounted frame.
// local
fn xav_a64_csp_pro_hdr_err(v: Vec<Val>, p: i64, i: i64, nn: i64, ins: Vec<Val>) -> Option<String> {
    let stp_p = (al_eq(head(ins), sym("stp-off")) && ((xav_i3(ins) == 29) && (xav_i4(ins) == -2)));
    let stur_p = (al_eq(head(ins), sym("stur-x")) && ((xav_i2(ins) == 29) && (xav_i3(ins) == -8)));
    if (!(al_truthy(&(stp_p)) || al_truthy(&(stur_p)))) {
        concat("@", i.to_string(), ": count header written by a store that is no counted header shape")
    } else if (!(xav_a64_csp_hdr_count(v, p, i) == nn)) {
        concat("@", i.to_string(), ": prologue count header does not store the slot count ", nn.to_string())
    } else if (al_truthy(&(stp_p)) &&
        (nn > 0) &&
        (!(al_truthy(&(xav_a64_csp_root_or_nil_p(v, p, i, xav_i1(ins))))))) {
        concat("@", i.to_string(), ": counted prologue stp slot 0 holds neither nil nor a root register")
    } else {
        None
    }
}

/// True when the word at x29 offset `w` lies in the GC slot footprint `[x29 - 8*(N+1), x29 - 8)`.
// local
fn xav_a64_csp_in_fp_p(w: i64, nn: i64) -> bool {
    ((nn > 0) && ((w < -8) && (w >= al_wrap((-8 * al_wrap((nn + 1)))))))
}

/// Diagnostic for one prologue-region store at `i` (fs its x29 span, count `nn`, push at `p`), or nil: a header store
/// must have a counted header shape (xav-a64-csp-pro-hdr-err); every GC slot word is written by an aligned 8-byte X
/// store of nil or a root register `x19..x22` (never a D register, a raw callee-saved `x23..x25` or `xzr`) or by a
/// nil Q vector.
// local
fn xav_a64_csp_pro_store_err(v: Vec<Val>, p: i64, i: i64, nn: i64, fs: Val) -> Option<String> {
    let ins = al_at(v, i);
    let op = head(ins);
    let w0 = (if pairp(fs) { head(fs) } else { 0 });
    if (!(pairp(fs) && (head(fs) < 0) && (tail(fs) > al_wrap((-8 * al_wrap((nn + 1))))))) {
        None
    } else if (tail(fs) > -8) {
        xav_a64_csp_pro_hdr_err(v, p, i, nn, ins)
    } else if (!((al_wrap((0 - w0)) & 7) == 0)) {
        concat("@", i.to_string(), ": prologue stores a misaligned word into a GC slot")
    } else if al_truthy(&({
        let __xar_case_k = op;
        if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") {
            xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i1(ins), w0)
        } else if __xar_case_k == sym("stp-off") {
            if al_truthy(&(xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i1(ins), w0))) {
                xav_a64_csp_pro_word_ok_p(v, p, i, nn, xav_i2(ins), al_wrap((w0 + 8)))
            } else {
                None
            }
        } else if __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") {
            true
        } else if __xar_case_k == sym("stp-q-off") {
            true
        } else {
            None
        }
    })) {
        None
    } else {
        concat("@", i.to_string(), ": prologue ", op.to_string(), " writes a raw, FP or non-root word into the GC slot footprint")
    }
}

/// True when GPR `r` may source the prologue word at x29 offset `w`: any prologue source outside the GC footprint, nil or
/// a root register `x19..x22` inside it.
// local
fn xav_a64_csp_pro_word_ok_p(v: Vec<Val>, p: i64, i: i64, nn: i64, r: Val, w: i64) -> bool {
    if (!(al_truthy(&(xav_a64_csp_in_fp_p(w, nn))))) {
        true
    } else {
        xav_a64_csp_root_or_nil_p(v, p, i, r)
    }
}

/// Runtime routines the compiler lowers as non-safepoint `call.rt` (the verifier's copy of xa-be-a64-rt-nogc-p, its word
/// builtins and the portable FFI helpers).
// local
fn xav_a64_csp_rt_nogc_names() -> Vec<Val> {
    vec![
        "rt_cmp",
        "rt_b_eq",
        "rt_b_lt",
        "rt_b_gt",
        "rt_b_le",
        "rt_b_ge",
        "rt_b_not",
        "rt_cmp_i",
        "rt_b_len",
        "rt_b_nth",
        "rt_b_fxor",
        "rt_b_null",
        "rt_b_vecp",
        "rt_b_mapp",
        "rt_b_pidp",
        "rt_b_f64p",
        "rt_b_fx_lt",
        "rt_b_fx_gt",
        "rt_b_fx_le",
        "rt_b_fx_ge",
        "rt_b_fx_eq",
        "rt_b_fxand",
        "rt_b_fxxor",
        "rt_b_fxshl",
        "rt_b_fxshr",
        "rt_b_pairp",
        "rt_b_equal",
        "rt_el_core",
        "rt_b_fx_add",
        "rt_b_fx_sub",
        "rt_b_fx_mul",
        "rt_b_fx_div",
        "rt_b_fx_mod",
        "rt_b_slicep",
        "rt_b_length",
        "rt_b_f64_lt",
        "rt_b_f64_gt",
        "rt_b_f64_eq",
        "rt_rem_slot",
        "rt_b_num_eq",
        "rt_f64_both",
        "rt_b_symbolp",
        "rt_b_stringp",
        "rt_b_numberp",
        "rt_b_futurep",
        "rt_b_u8_vecp",
        "rt_b_vec_len",
        "rt_b_map_len",
        "rt_slice_chk",
        "rt_b_map_has",
        "rt_b_map_get",
        "rt_f64_unbox",
        "rt_crc32c_hw",
        "rt_b_fx_sub_v",
        "rt_b_f64_vecp",
        "rt_b_i64_vecp",
        "rt_b_f32_vecp",
        "rt_b_i32_vecp",
        "rt_equal_bool",
        "rt_b_slice_eq",
        "rt_val_to_i64",
        "rt_ryu_ent_mv",
        "rt_ryu_format",
        "rt_err_u8_rng",
        "rt_err_i32_rng",
        "rt_b_functionp",
        "rt_b_slice_len",
        "rt_b_char_code",
        "rt_b_slice_ref",
        "rt_arena_enter",
        "rt_big_cmp_abs",
        "rt_b_u8_vec_len",
        "rt_b_u8_vec_ref",
        "rt_b_u8_vec_sum",
        "rt_str_range_eq",
        "rt_b_bytes_byte",
        "rt_b_unix_close",
        "rt_b_f64_vec_len",
        "rt_b_i64_vec_len",
        "rt_b_f32_vec_len",
        "rt_b_i32_vec_len",
        "rt_b_string_find",
        "rt_b_i32_vec_ref",
        "rt_b_u8_vec_find",
        "rt_b_map_get_raw",
        "rt_b_map_has_raw",
        "rt_arena_exit_mv",
        "rt_b_char_code_at",
        "rt_b_string_eq_at",
        "rt_b_bytes_u32_at",
        "rt_val_to_raw_i64",
        "rt_w1d_in_nursery",
        "rt_b_string_length",
        "rt_b_bytes_skip_ws",
        "rt_arena_unwind_to",
        "rt_b_recv_deadline",
        "rt_b_f64_vec_sum_u",
        "rt_b_f64_vec_dot_u",
        "rt_b_recv_stash_put",
        "rt_b_shm_ring_close",
        "rt_w1d_vec_writable",
        "rt_w1d_hash_seed",
        "rt_map_get_str_range",
        "rt_b_map_get_sym_raw",
        "rt_b_map_has_sym_raw",
        "rt_b_map_get_id_sub",
        "rt_b_map_get_str_sub",
        "rt_b_bytes_find_byte",
        "rt_b_recv_stash_take",
        "rt_b_shm_ring_attach",
        "rt_sha1_blocks_shani",
        "rt_sha256_blocks_shani",
        "rt_arena_unwind_to_depth",
        "rt_b_bytes_find_non_ascii",
        "rt_b_bytes_find_html_special",
        "rt_b_i64_popcnt",
        "rt_b_i64_ctz",
        "rt_b_i64_clz",
        "rt_b_bytes_u16_at",
        "rt_b_bytes_u56_at",
        "rt_b_bytes_u16be_at",
        "rt_b_bytes_u32be_at",
        "rt_b_u8_vec_u16_at",
        "rt_b_u8_vec_u32_at",
        "rt_b_u8_vec_u56_at",
        "rt_b_fxmulhi",
        "rt_b_i64_bit_raw",
        "rt_w1d_strbuf_writable",
        "rt_aead_hw_probe",
        "rt_w1d_val_to_low_u64",
        "rt_b_u64_add_carry",
        "rt_b_u64_sub_borrow",
        "rt_b_u64_eq",
        "rt_b_u64_lt",
        "rt_b_u64_le",
        "rt_b_u64_gt",
        "rt_b_u64_ge",
        "rt_aead_aes128_ecb_hw",
        "rt_aead_aes128_gcm_hw",
        "rt_aead_aes256_gcm_hw",
        "rt_aead_chacha20_avx2",
        "rt_aead_chacha20_avx512",
        "rt_aead_aes256_gcm_siv_hw",
        "rt_argon2_fill_block_avx512",
        "rt_argon2_fill_block_avx2",
        "rt_media_hw_probe",
        "rt_crc32_ieee_hw",
        "rt_adler32_hw",
        "rt_r4_byte_op_hw",
        "rt_r4_swizzle4_hw",
        "rt_r4_deinterleave_hw",
        "rt_r4_interleave_hw",
        "rt_r4_macc_u8_hw",
        "rt_r4_resample_h_hw",
        "rt_r4_resample_v16_hw",
        "rt_b_crc32_ieee_str",
        "rt_b_crc32_ieee_u8_vec",
        "rt_b_adler32_update",
        "rt_b_adler32_combine",
        "rt_ext_bytes_len",
        "rt_ext_bytes_u8_at",
        "rt_ext_bytes_u16_at",
        "rt_ext_bytes_u32_at",
        "rt_ext_bytes_eq",
        "rt_ext_bytes_eq_str_at",
        "rt_ext_bytes_cmp_str_range",
        "rt_ext_bytes_crc32c",
        "rt_ffi_find_json_special",
        "rt_ffi_skip_json_ws",
        "rt_ffi_span_eq",
        "rt_ffi_memeq",
        "rt_ffi_copy_at",
        "rt_ffi_memcpy",
        "rt_ffi_memset",
        "rt_ffi_read_u8",
        "rt_ffi_write_u8",
        "rt_ffi_read_i64_fx",
        "rt_ffi_read_i32",
        "rt_ffi_read_u32",
        "rt_ffi_write_i32",
        "rt_ffi_write_i64",
        "rt_ffi_write_f64",
        "rt_ffi_write_f32",
        "rt_ffi_read_u32_be",
        "rt_ffi_write_u32_be",
        "rt_ffi_write_u64_be",
        "rt_ffi_f64_dot_ptr_u",
        "rt_ffi_scan_copy_json_str",
        "rt_ffi_parse_i64_to",
        "rt_ffi_parse_f64_to",
        "rt_ffi_read_leb128_to",
        "rt_ffi_read_zigzag_to",
        "rt_ffi_read_zigzag_array",
        "rt_ffi_write_leb128",
        "rt_ffi_write_zigzag",
        "rt_ffi_write_zigzag_from",
        "rt_ffi_write_zigzag_array",
        "rt_ffi_write_bytes",
        "rt_ffi_write_i64_dec"
    ]
}

/// nogc runtime routines that are still no no-heap-regs callees (arena, variadic argv, GC metadata and the fixnum
/// helpers that may promote), the verifier's copy of xa-be-a64-rt-nhr-p's exclusions.
// local
fn xav_a64_csp_rt_nhr_excl_p(c: String) -> bool {
    al_or(
        xav_str_starts_with_p(c, "rt_arena_"),
        || member(
            c,
            vec![
                "rt_b_vec",
                "rt_b_add",
                "rt_b_sub",
                "rt_b_mul",
                "rt_b_list",
                "rt_b_print",
                "rt_b_apply",
                "rt_b_error",
                "rt_b_append",
                "rt_b_funcall",
                "rt_b_map_new",
                "rt_b_fx_sub_v",
                "rt_b_print_err",
                "rt_b_string_append",
                "rt_b_xa_jit_sandbox",
                "rt_b_xa_jit_sandbox_stats",
                "rt_b_xa_jit_sandbox_isolated",
                "rt_rem_slot",
                "rt_b_recv_stash_put",
                "rt_ffi_memset",
                "rt_fatal_str",
                "rt_w1d_in_nursery",
                "rt_w1d_vec_writable",
                "rt_w1d_hash_seed",
                "rt_w1d_strbuf_writable",
                "rt_b_fx_add",
                "rt_b_fx_sub",
                "rt_b_fx_mul",
                "rt_b_fx_div",
                "rt_b_fx_mod"
            ]
        )
    )
}

/// AIR-L `l.*` opcodes no no-heap-regs function may contain (allocation, polls, syscalls, barriers, heap and
/// thread-context registers, arenas).
// local
fn xav_a64_csp_nhr_l_bad_p(op: String) -> bool {
    al_or(
        member(
            op,
            vec![
                "l.alloc",
                "l.alloc.fill",
                "l.gc.poll",
                "l.sys",
                "l.store.wb",
                "l.fp.get",
                "l.hp.get",
                "l.hp.set",
                "l.hl.get",
                "l.hl.set",
                "l.tc.load",
                "l.tc.store"
            ]
        ),
        || xav_str_starts_with_p(op, "l.arena")
    )
}

/// Callee name of a call's operands (`(sym NAME)`, a string or a symbol first operand), or "".
// local
fn xav_a64_csp_callee(args: Val) -> String {
    if (!pairp(args)) {
        ""
    } else {
        let a0 = head(args);
        if (pairp(a0) && al_truthy(&(member(xav_a64_csp_head(a0), vec!["sym", "str"]))) && pairp(tail(a0))) {
            xav_a64_csp_atom(nth(1, a0))
        } else {
            xav_a64_csp_atom(a0)
        }
    }
}

/// No-heap-regs dependency state after one call (the verifier's copy of xa-be-a64-nhr-call-deps): `deps` (t: none yet,
/// a list: module callees) or nil when the call is not provably heap-register free.
// local
fn xav_a64_csp_nhr_call(op: String, args: Val, cls: Val, deps: Val, nogc: HashMap<Val, Val>) -> Val {
    let c = xav_a64_csp_callee(args);
    if ((c == "") || al_truthy(&(xav_air_clauses_has_attr_p(cls, "safepoint")))) {
        None
    } else if al_truthy(&(member(op, vec!["call", "call.u", "tailcall", "tailcall.u"]))) {
        cons(c, (if al_eq(deps, true) { None } else { deps }))
    } else if (nogc.contains_key(c) && (!al_truthy(&(xav_a64_csp_rt_nhr_excl_p(c))))) {
        deps
    } else {
        None
    }
}

/// Dependency state of one parsed instruction `pi` = `(dsts op args clauses)`.
// local
fn xav_a64_csp_nhr_inst(pi: Vec<Val>, deps: Val, nogc: HashMap<Val, Val>) -> Val {
    let op = nth(1, pi);
    if deps.is_none() {
        None
    } else if (al_truthy(&(member(op, vec!["call", "call.u", "tailcall", "tailcall.u"]))) ||
        (op == "call.rt") ||
        (op == "tailcall.rt")) {
        xav_a64_csp_nhr_call(op, nth(2, pi), nth(3, pi), deps, nogc)
    } else if ((op == "h.const") || (op == "h.refine") || al_truthy(&(xav_str_starts_with_p(op, "v.")))) {
        deps
    } else if (al_truthy(&(xav_str_starts_with_p(op, "l."))) && (!al_truthy(&(xav_a64_csp_nhr_l_bad_p(op))))) {
        deps
    } else if al_truthy(&(member(op, vec!["ret", "jump", "br", "switch", "unreachable"]))) {
        deps
    } else if ((op == "trap") && (!(xav_a64_csp_callee(nth(2, pi)) == "user"))) {
        deps
    } else {
        None
    }
}

/// No-heap-regs dependency state of the parsed AIR function model `af` (xav-a64-csp-air-fn).
// local
fn xav_a64_csp_nhr_fn_deps(af: Vec<Val>, nogc: HashMap<Val, Val>) -> Val {
    if al_truthy(&(al_at(af, 9))) {
        None
    } else {
        xav_list_fold(
            (|deps: Val, b| -> Val {
                xav_a64_csp_nhr_inst(al_at(b, 4), xav_list_fold(
                    (|d: Val, pi| -> Val {
                        xav_a64_csp_nhr_inst(pi, d, nogc)
                    }),
                    deps,
                    al_at(b, 3)
                ), nogc)
            }),
            true,
            al_at(af, 1)
        )
    }
}

/// Greatest no-heap-regs fixpoint over `cands` (name -> deps): drop every candidate with a callee outside the set.
// local
fn xav_a64_csp_nhr_fix(cands: HashMap<Val, Val>) -> HashMap<Val, Val> {
    let next = al_map_fold((|acc: HashMap<Val, Val>, k: String, deps| -> HashMap<Val, Val> {
        if (pairp(deps) &&
            (!(al_truthy(&(xav_list_fold(
                (|ok: bool, c| -> bool {
                    (if al_truthy(&(ok)) { cands.contains_key(c) } else { None })
                }),
                true,
                deps
            )))))) {
            acc
        } else {
            map_put(acc, k, deps)
        }
    }), HashMap::new(), cands);
    if (next.len() == cands.len()) {
        cands
    } else {
        xav_a64_csp_nhr_fix(next)
    }
}

/// Prepared module of a dump for the csp shard: `(vec 'csp-prep lmod fns nhr legacy-p labels nogc)` with `fns` the parsed
/// AIR function models by name, `nhr` the no-heap-regs function set, `labels` AIR name -> entry label from the entries'
/// `(imap (fn NAME))` claims. A nil `lmod` prepares an AIR-free dump.
pub fn xav_a64_csp_prep(lmod: Val, mir_fns: Val, rt_tbls: Vec<Val>) -> Vec<Val> {
    let nogc = xav_list_fold(
        (|m: HashMap<Val, Val>, s| -> HashMap<Val, Val> {
            map_put(m, s, true)
        }),
        HashMap::new(),
        xav_a64_csp_rt_nogc_names()
    );
    let items = (if (pairp(lmod) && pairp(tail(lmod))) { tail(tail(lmod)) } else { None });
    let fns = xav_list_fold(
        (|m: HashMap<Val, Val>, it| -> HashMap<Val, Val> {
            if (pairp(it) && (xav_a64_csp_head(it) == "func") && (xav_list_len(it) >= 6)) {
                let af = xav_a64_csp_air_fn(it);
                if vecp(af) {
                    map_put(m, al_at(af, 0), af)
                } else {
                    m
                }
            } else {
                m
            }
        }),
        HashMap::new(),
        (if (xav_list_len(items) >= 0) { items } else { None })
    );
    let cands = al_map_fold((|m: HashMap<Val, Val>, k: String, af| -> HashMap<Val, Val> {
        let d = xav_a64_csp_nhr_fn_deps(af, nogc);
        if d.is_none() {
            m
        } else {
            map_put(m, k, d)
        }
    }), HashMap::new(), fns);
    vec![
        sym("csp-prep"),
        lmod,
        fns,
        xav_a64_csp_nhr_fix(cands),
        xav_a64_csp_legacy_p(rt_tbls),
        xav_a64_csp_labels(mir_fns, HashMap::new()),
        nogc
    ]
}

/// Like xav-a64-csp-prep, recording whether `form` uses a historical `-v1` root under `--legacy-dump`.
pub fn xav_a64_csp_prep_form(form: Val, lmod: Val, mir_fns: Val, rt_tbls: Vec<Val>) -> Vec<Val> {
    let p = xav_a64_csp_prep(lmod, mir_fns, rt_tbls);
    map_put(p, 4, if al_truthy(&(al_at(p, 4))) {
        (nth(1, xav_mir_dump_root_of(form, "a64")) == 1)
    } else {
        None
    })
}

/// `rt-tbls` for `--strict-binding`, kept for command-line compatibility: every binding inconsistency is fatal by default.
pub fn xav_a64_csp_strict_tbls(rt_tbls: Vec<Val>) -> Vec<Val> {
    rt_tbls
}

/// AIR name -> entry label map of the entries `fents` (their `(imap (fn NAME) ...)` claims).
// local
fn xav_a64_csp_labels(fents: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!pairp(fents)) {
        m
    } else {
        let fe = head(fents);
        let sec = if (pairp(fe) && (xav_list_len(fe) == 7) && pairp(nth(6, fe))) {
            xav_a64_csp_find_sec(tail(tail(nth(6, fe))), None)
        } else {
            None
        };
        let im = (if (pairp(sec) && (xav_list_len(sec) >= 4)) { nth(3, sec) } else { None });
        let fnf = (if (pairp(im) && pairp(tail(im))) { nth(1, im) } else { None });
        xav_a64_csp_labels(tail(fents), if (pairp(fnf) && (xav_a64_csp_head(fnf) == "fn") && pairp(tail(fnf)) && stringp(nth(0, fe))) {
            map_put(m, xav_a64_csp_atom(nth(1, fnf)), nth(0, fe))
        } else {
            m
        })
    }
}

/// The raw AIR-L module behind a prepared module (or `x` itself), for shards that read the dump's own AIR-L.
pub fn xav_a64_csp_raw_lmod(x: Val) -> Val {
    if (vecp(x) && (x.len() > 1) && al_eq(al_at(x, 0), sym("csp-prep"))) {
        al_at(x, 1)
    } else {
        x
    }
}

/// `rt-tbls` marked to accept historical `-v1` dump roots (`--legacy-dump`).
pub fn xav_a64_csp_legacy_tbls(rt_tbls: Vec<Val>) -> Vec<Val> {
    append(rt_tbls, vec![sym("legacy-dump")])
}

/// True when `rt-tbls` carries the `--legacy-dump` mark.
pub fn xav_a64_csp_legacy_p(rt_tbls: Vec<Val>) -> bool {
    xav_list_fold(
        (|acc: bool, x| -> bool {
            (if al_truthy(&(acc)) { acc } else { al_eq(x, sym("legacy-dump")) })
        }),
        None,
        rt_tbls
    )
}

/// Raw `(attrs ...)` clause list of a raw block form (its 4th element when it is an attrs form), else nil.
// local
fn xav_a64_csp_battrs(bf: Val) -> Val {
    let b0 = xav_a64_csp_drop(bf, 3);
    if (pairp(b0) && pairp(head(b0)) && (xav_a64_csp_head(head(b0)) == "attrs")) {
        tail(head(b0))
    } else {
        None
    }
}

/// Parsed model of a `(func NAME PARAMS -> RETS [attrs] blocks...)` form, or a diagnostic string:
/// `(vec name blocks b2i val-ty fparams fattrs nblk succs fn-ok handler-p bvec fix-names)` with each block
/// `(vec bid bname bparams insts term battrs insts-vec cold-p)` (instructions parsed `(dsts op args clauses)`).
pub fn xav_a64_csp_air_fn(form: Val) -> Val {
    let name = xav_a64_csp_atom(nth(1, form));
    let body0 = xav_a64_csp_drop(form, 5);
    let has_a = (pairp(body0) && (pairp(head(body0)) && (xav_a64_csp_head(head(body0)) == "attrs")));
    let bforms = (if al_truthy(&(has_a)) { tail(body0) } else { body0 });
    let (ok_p, fparams, err_p) = if (nth(2, form)).is_none() {
    (true, None, None)
} else {
    xav_air_parse_params_loop(nth(2, form), None)
};
    let (ok_b, blks, b2i, b2a, b2h, err_b) = if al_truthy(&(ok_p)) {
    xav_air_parse_blocks_loop(bforms, 0, None, HashMap::new(), HashMap::new(), HashMap::new(), name)
} else {
    (None, None, None, None, None, err_p)
};
    if (!al_truthy(&(ok_b))) {
        concat("unparsable AIR-L function ", name, ": ", err_b.to_string())
    } else {
        xav_a64_csp_air_fn_mk(name, blks, bforms, b2i, fparams, (if al_truthy(&(has_a)) { tail(head(body0)) } else { None }), xav_a64_csp_fix_names(form, HashMap::new()))
    }
}

/// Set of the value names form `x` (a raw AIR-L function) declares fixnums: a parameter `(NAME val (... fix ...))` and the
/// single destination of an instruction carrying `(facts ... fix ...)` (the facts the register allocator keeps a value
/// out of the roots by: a fixnum is no heap pointer).
// local
fn xav_a64_csp_fix_names(x: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!pairp(x)) {
        m
    } else if ((xav_list_len(x) == 3) &&
        (symbolp(nth(0, x)) || stringp(nth(0, x))) &&
        (xav_a64_csp_atom(nth(1, x)) == "val") &&
        pairp(nth(2, x)) &&
        al_truthy(&(xav_list_fold(
            (|a: bool, f| -> bool {
                (if al_truthy(&(a)) { a } else { (xav_a64_csp_atom(f) == "fix") })
            }),
            None,
            nth(2, x)
        )))) {
        map_put(m, xav_a64_csp_atom(nth(0, x)), true)
    } else if ((xav_a64_csp_head(x) == "=") &&
        pairp(tail(x)) &&
        pairp(nth(1, x)) &&
        (xav_list_len(nth(1, x)) == 2) &&
        al_truthy(&(xav_list_fold(
            (|acc: bool, c| -> bool {
                if al_truthy(&(acc)) {
                    acc
                } else {
                    if pairp(c) {
                        if (xav_a64_csp_head(c) == "facts") {
                            xav_list_fold(
                                (|a: bool, f| -> bool {
                                    (if al_truthy(&(a)) { a } else { (xav_a64_csp_atom(f) == "fix") })
                                }),
                                None,
                                tail(c)
                            )
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                }
            }),
            None,
            xav_a64_csp_drop(x, 3)
        )))) {
        map_put(m, xav_a64_csp_atom(nth(0, nth(1, x))), true)
    } else {
        xav_list_fold(
            (|acc: HashMap<Val, Val>, y| -> HashMap<Val, Val> {
                xav_a64_csp_fix_names(y, acc)
            }),
            m,
            x
        )
    }
}

/// Assemble the model of xav-a64-csp-air-fn from its parsed blocks.
// local
fn xav_a64_csp_air_fn_mk(name: String, blks: Vec<Val>, bforms: Vec<Val>, b2i: HashMap<Val, Val>, fparams: Vec<Val>, fattrs: Val, fixm: HashMap<Val, Val>) -> Vec<Val> {
    let bl = xav_a64_csp_blk_models(blks, bforms, None);
    let vt = xav_list_fold(
        (|m: HashMap<Val, Val>, b| -> HashMap<Val, Val> {
            xav_a64_csp_blk_types(b, m)
        }),
        xav_list_fold(
            (|m: HashMap<Val, Val>, p| -> HashMap<Val, Val> {
                map_put(m, head(p), tail(p))
            }),
            HashMap::new(),
            fparams
        ),
        bl
    );
    let hp = xav_list_fold(
        (|acc: bool, b| -> bool {
            (if al_truthy(&(acc)) { acc } else { xav_air_list_has_id_p(al_at(b, 5), "handler") })
        }),
        None,
        bl
    );
    let bad = xav_list_fold(
        (|acc: bool, b| -> bool {
            if al_truthy(&(acc)) {
                acc
            } else {
                xav_list_fold(
                    (|a: bool, pi| -> bool {
                        if al_truthy(&(a)) {
                            a
                        } else {
                            member(nth(1, pi), vec!["h.catch.enter", "h.arena.enter", "h.arena.exit"])
                        }
                    }),
                    None,
                    al_at(b, 3)
                )
            }
        }),
        None,
        bl
    );
    let ok = (
        (!al_truthy(&(hp))) &&
        (
            (!al_truthy(&(bad))) &&
            (
                (!(al_truthy(&(xav_air_list_has_id_p(fattrs, "isr"))))) &&
                (!(al_truthy(&(xav_air_list_has_id_p(fattrs, "acr-preempt")))))
            )
        )
    );
    vec![
        name,
        bl,
        b2i,
        vt,
        fparams,
        fattrs,
        xav_list_len(bl),
        xav_a64_csp_succs(bl, b2i),
        ok,
        hp,
        apply(vec, bl),
        fixm
    ]
}

/// Block models of the parsed blocks `blks` with their raw forms `bfs`, on `acc`.
// local
fn xav_a64_csp_blk_models(blks: Vec<Val>, bfs: Vec<Val>, acc: Vec<Val>) -> Vec<Val> {
    if (blks.is_none() || (!pairp(bfs))) {
        reverse(acc)
    } else {
        let b = head(blks);
        let ba = xav_a64_csp_battrs(head(bfs));
        xav_a64_csp_blk_models(tail(blks), tail(bfs), cons(
            vec![
                nth(0, b),
                nth(1, b),
                nth(2, b),
                nth(3, b),
                nth(4, b),
                ba,
                apply(vec, nth(3, b)),
                xav_air_list_has_id_p(ba, "cold")
            ],
            acc
        ))
    }
}

/// `val-ty` extended with the types of block model `b`'s parameters and destinations.
// local
fn xav_a64_csp_blk_types(b: Vec<Val>, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    xav_list_fold(
        (|acc: HashMap<Val, Val>, pi| -> HashMap<Val, Val> {
            xav_list_fold(
                (|a: HashMap<Val, Val>, d| -> HashMap<Val, Val> {
                    map_put(a, head(d), tail(d))
                }),
                acc,
                nth(0, pi)
            )
        }),
        xav_list_fold(
            (|acc: HashMap<Val, Val>, p| -> HashMap<Val, Val> {
                map_put(acc, head(p), tail(p))
            }),
            m,
            al_at(b, 2)
        ),
        al_at(b, 3)
    )
}

/// Successor vector of the block models `bl`: per block the `(target-bid . args)` edges of its terminator and of the
/// `(blk ...)` operands of its instructions.
// local
fn xav_a64_csp_succs(bl: Vec<Val>, b2i: HashMap<Val, Val>) -> Vec<Val> {
    apply(vec, xav_a64_csp_rev_fold((|acc: Vec<Val>, b| -> Vec<Val> {
        let (ok, tg, vs, er) = xav_air_term_info(al_at(b, 4));
        let edges = append(
            (if al_truthy(&(ok)) { tg } else { None }),
            xav_list_fold(
                (|a: Vec<Val>, pi| -> Vec<Val> {
                    append(a, xav_air_collect_blk_opnds_loop(nth(2, pi), None))
                }),
                None,
                al_at(b, 3)
            )
        );
        cons(
            reverse(
                xav_list_fold(
                    (|a: Vec<Val>, e| -> Vec<Val> {
                        if b2i.contains_key(head(e)) {
                            cons(cons(b2i.get(head(e)), tail(e)), a)
                        } else {
                            a
                        }
                    }),
                    None,
                    edges
                )
            ),
            acc
        )
    }), None, bl))
}

/// Value names an instruction or terminator `pi` reads (its operands, edge arguments included).
// local
fn xav_a64_csp_uses(pi: Vec<Val>, term_p: bool) -> Vec<Val> {
    if al_truthy(&(term_p)) {
        let (ok, tg, vs, er) = xav_air_term_info(pi);
        if al_truthy(&(ok)) {
            vs
        } else {
            xav_air_opnds_vars_loop(nth(2, pi), None)
        }
    } else {
        xav_air_opnds_vars_loop(nth(2, pi), None)
    }
}

/// `fold` of `f` over `xs` consing onto a list, reversed at the end (linear in the length of `xs`).
// local
fn xav_a64_csp_rev_fold(f: Val, acc: Vec<Val>, xs: Vec<Val>) -> Vec<Val> {
    reverse(xav_list_fold(f, acc, xs))
}

/// Live-in sets (vector of maps) of the AIR blocks of `af`, each block's live parameters included: backward SSA
/// liveness to a fixpoint (an edge argument is a use of the predecessor's terminator when its target parameter is live,
/// block parameters are definitions of the successor). The sweeps keep the sets in a `bid -> set` map, so one sweep is
/// linear in the function size.
// local
fn xav_a64_csp_live_in(af: Vec<Val>) -> Vec<Val> {
    let m = xav_a64_csp_live_iter(af, HashMap::new(), 0);
    apply(vec, xav_a64_csp_map_list(m, al_wrap((al_at(af, 6) - 1)), HashMap::new(), None))
}

/// Values of map `m` at keys 0 .. `i` in order (`dflt` for an absent key), onto `acc`.
// local
fn xav_a64_csp_map_list(m: HashMap<Val, Val>, i: i64, dflt: Val, acc: Vec<Val>) -> Vec<Val> {
    if (i < 0) {
        acc
    } else {
        xav_a64_csp_map_list(m, al_wrap((i - 1)), dflt, cons(al_map_get_or(m, i, dflt), acc))
    }
}

/// One backward sweep of xav-a64-csp-live-in, repeated until no set grows (bounded by the block count plus 2).
// local
fn xav_a64_csp_live_iter(af: Vec<Val>, li: HashMap<Val, Val>, it: i64) -> HashMap<Val, Val> {
    let nl = xav_a64_csp_live_sweep(af, li, al_wrap((al_at(af, 6) - 1)));
    if ((it > al_wrap((al_at(af, 6) + 2))) ||
        al_truthy(&(xav_a64_csp_live_same_p(nl, li, al_wrap((al_at(af, 6) - 1)))))) {
        nl
    } else {
        xav_a64_csp_live_iter(af, nl, al_wrap((it + 1)))
    }
}

/// True when the live-in maps `a` and `b` hold sets of equal sizes for blocks `i` down to 0 (sets only grow).
// local
fn xav_a64_csp_live_same_p(a: HashMap<Val, Val>, b: HashMap<Val, Val>, i: i64) -> bool {
    if (i < 0) {
        true
    } else if (!((al_map_get_or(a, i, HashMap::new())).len() == (al_map_get_or(b, i, HashMap::new())).len())) {
        None
    } else {
        xav_a64_csp_live_same_p(a, b, al_wrap((i - 1)))
    }
}

/// Backward sweep over blocks `i` down to 0 updating their live-in sets.
// local
fn xav_a64_csp_live_sweep(af: Vec<Val>, li: HashMap<Val, Val>, i: i64) -> HashMap<Val, Val> {
    if (i < 0) {
        li
    } else {
        xav_a64_csp_live_sweep(af, map_put(li, i, xav_a64_csp_live_entry(af, li, i)), al_wrap((i - 1)))
    }
}

/// Values live at the entry of block `bid`, its live parameters included.
// local
fn xav_a64_csp_live_entry(af: Vec<Val>, li: Val, bid: i64) -> HashMap<Val, Val> {
    let iv = al_at(al_at(al_at(af, 10), bid), 6);
    xav_a64_csp_live_back(iv, al_wrap((iv.len() - 1)), -1, xav_a64_csp_live_term(af, li, bid))
}

/// Values live just before the terminator of block `bid`: its live-out set and the terminator's reads.
// local
fn xav_a64_csp_live_term(af: Vec<Val>, li: Val, bid: i64) -> HashMap<Val, Val> {
    xav_list_fold(
        (|m: HashMap<Val, Val>, u| -> HashMap<Val, Val> {
            map_put(m, u, true)
        }),
        xav_a64_csp_live_out(af, li, bid),
        xav_a64_csp_term_uses(af, li, al_at(al_at(al_at(af, 10), bid), 4))
    )
}

/// Value names terminator `term` reads under the live-in sets `li`: its operands outside its edges and every edge
/// argument whose target parameter is live (an argument of a dead parameter is no use, the register allocator drops it).
// local
fn xav_a64_csp_term_uses(af: Vec<Val>, li: Val, term: Vec<Val>) -> Vec<Val> {
    let (ok, tg, vs, er) = xav_air_term_info(term);
    if (!al_truthy(&(ok))) {
        xav_air_opnds_vars_loop(nth(2, term), None)
    } else {
        xav_list_fold(
            (|acc: Vec<Val>, e| -> Vec<Val> {
                let sb = al_map_get_or(al_at(af, 2), head(e), -1);
                let ps = (if (sb >= 0) { al_at(al_at(al_at(af, 10), sb), 2) } else { None });
                let lv = (if (sb >= 0) { xav_a64_csp_li_at(li, sb) } else { HashMap::new() });
                xav_a64_csp_edge_uses(tail(e), ps, lv, (sb < 0), acc)
            }),
            xav_list_fold(
                (|acc: Vec<Val>, e| -> Vec<Val> {
                    xav_a64_csp_msub(acc, xav_air_opnds_vars_loop(tail(e), None))
                }),
                vs,
                tg
            ),
            tg
        )
    }
}

/// `acc` with the variables of the edge arguments `as` whose parameter of `ps` is live in `lv` (all when `all-p`).
// local
fn xav_a64_csp_edge_uses(as_: Val, ps: Vec<Val>, lv: HashMap<Val, Val>, all_p: bool, acc: Vec<Val>) -> Vec<Val> {
    if (!pairp(as_)) {
        acc
    } else {
        xav_a64_csp_edge_uses(tail(as_), (if pairp(ps) { tail(ps) } else { None }), lv, all_p, if (al_truthy(&(all_p)) || (!pairp(ps)) || lv.contains_key(head(head(ps)))) {
            append(xav_air_opnd_vars(head(as_), None), acc)
        } else {
            acc
        })
    }
}

/// `xs` without one occurrence of each element of `ys`.
// local
fn xav_a64_csp_msub(xs: Vec<Val>, ys: Vec<Val>) -> Vec<Val> {
    if ys.is_none() {
        xs
    } else {
        xav_a64_csp_msub(xav_a64_csp_del1(xs, head(ys)), tail(ys))
    }
}

/// `xs` without its first occurrence of `y`.
// local
fn xav_a64_csp_del1(xs: Vec<Val>, y: Val) -> Vec<Val> {
    if xs.is_none() {
        None
    } else if (head(xs) == y) {
        tail(xs)
    } else {
        cons(head(xs), xav_a64_csp_del1(tail(xs), y))
    }
}

/// Live-in set of block `i` from the live-in sets `li` (the final vector, or the sweep's map).
// local
fn xav_a64_csp_li_at(li: Val, i: i64) -> HashMap<Val, Val> {
    if vecp(li) {
        al_at(li, i)
    } else {
        al_map_get_or(li, i, HashMap::new())
    }
}

/// Live-out set of block `bid`: the union of its successors' live-in sets without their parameters.
// local
fn xav_a64_csp_live_out(af: Vec<Val>, li: Val, bid: i64) -> HashMap<Val, Val> {
    xav_list_fold(
        (|m: HashMap<Val, Val>, e| -> HashMap<Val, Val> {
            let ps = al_at(al_at(al_at(af, 10), head(e)), 2);
            al_map_fold((|a: HashMap<Val, Val>, k: String, v| -> HashMap<Val, Val> {
                if al_truthy(&(xav_a64_csp_alist(k, ps))) {
                    a
                } else {
                    map_put(a, k, true)
                }
            }), m, xav_a64_csp_li_at(li, head(e)))
        }),
        HashMap::new(),
        al_at(al_at(af, 7), bid)
    )
}

/// Values live just after instruction `idx` of block `bid` (-1: the block entry, block parameters removed).
// local
fn xav_a64_csp_live_before(af: Vec<Val>, li: Val, bid: i64, idx: i64) -> HashMap<Val, Val> {
    let b = al_at(al_at(af, 10), bid);
    let iv = al_at(b, 6);
    let l0 = xav_a64_csp_live_term(af, li, bid);
    let l1 = xav_a64_csp_live_back(iv, al_wrap((iv.len() - 1)), idx, l0);
    if (idx < 0) {
        xav_list_fold(
            (|m: HashMap<Val, Val>, p| -> HashMap<Val, Val> {
                map_del(m, head(p))
            }),
            l1,
            al_at(b, 2)
        )
    } else {
        l1
    }
}

/// Backward liveness over instructions iv[k] down to (excluding) `stop`.
// local
fn xav_a64_csp_live_back(iv: Vec<Val>, k: i64, stop: i64, live: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (k <= stop) {
        live
    } else {
        let pi = al_at(iv, k);
        let l1 = xav_list_fold(
            (|m: HashMap<Val, Val>, d| -> HashMap<Val, Val> {
                map_del(m, head(d))
            }),
            live,
            nth(0, pi)
        );
        xav_a64_csp_live_back(iv, al_wrap((k - 1)), stop, xav_list_fold(
            (|m: HashMap<Val, Val>, u| -> HashMap<Val, Val> {
                map_put(m, u, true)
            }),
            l1,
            xav_a64_csp_uses(pi, None)
        ))
    }
}

/// `L(c)`: names of the values live across instruction `idx` of block `bid` (live after it, its own results removed).
pub fn xav_a64_csp_live_across(af: Vec<Val>, li: Vec<Val>, bid: i64, idx: i64) -> Vec<Val> {
    if ((bid < 0) || (idx < 0) || (idx >= (al_at(al_at(al_at(af, 10), bid), 6)).len())) {
        None
    } else {
        xav_a64_csp_live_across_ins(af, li, bid, idx)
    }
}

/// xav-a64-csp-live-across of an instruction (not a terminator) position.
// local
fn xav_a64_csp_live_across_ins(af: Vec<Val>, li: Vec<Val>, bid: i64, idx: i64) -> Vec<Val> {
    let b = al_at(al_at(af, 10), bid);
    let pi = al_at(al_at(b, 6), idx);
    let l = xav_list_fold(
        (|m: HashMap<Val, Val>, d| -> HashMap<Val, Val> {
            map_del(m, head(d))
        }),
        xav_a64_csp_live_before(af, li, bid, idx),
        nth(0, pi)
    );
    map_keys(l)
}

/// Parsed AIR instruction `idx` of block `bid` (the terminator when `idx` is the instruction count), or nil.
// local
fn xav_a64_csp_air_ins(af: Vec<Val>, bid: i64, idx: i64) -> Val {
    if ((bid < 0) || (bid >= al_at(af, 6))) {
        None
    } else {
        let b = al_at(al_at(af, 10), bid);
        if (idx < 0) {
            None
        } else if (idx < (al_at(b, 6)).len()) {
            al_at(al_at(b, 6), idx)
        } else if (idx == (al_at(b, 6)).len()) {
            al_at(b, 4)
        } else {
            None
        }
    }
}

/// True for the AIR call opcodes with a machine call per lowering path.
// local
fn xav_a64_csp_call_op_p(op: Val) -> bool {
    member(op, vec!["call", "call.u", "call.rt", "call.clo", "call.ext", "call.ext.raw"])
}

/// Recomputed safepoint bit of AIR call `pi` (the verifier's copy of the MIR rules): `call.ext*` none; `call.rt` none
/// for a nogc routine or a pure `(nogc ...)` attribute without `safepoint`; `call` / `call.u` none for a no-heap-regs
/// callee without `safepoint`; every other call one.
pub fn xav_a64_csp_air_sp(prep: Vec<Val>, pi: Vec<Val>) -> i64 {
    let op = nth(1, pi);
    let c = xav_a64_csp_callee(nth(2, pi));
    let sp_attr = xav_air_clauses_has_attr_p(nth(3, pi), "safepoint");
    if al_truthy(&(member(op, vec!["call.ext", "call.ext.raw"]))) {
        0
    } else if (op == "call.rt") {
        if ((!al_truthy(&(sp_attr))) &&
            ((al_at(prep, 6)).contains_key(c) || al_truthy(&(xav_a64_csp_pure_nogc_p(nth(3, pi)))))) {
            0
        } else {
            1
        }
    } else if al_truthy(&(member(op, vec!["call", "call.u"]))) {
        if ((!al_truthy(&(sp_attr))) && (al_at(prep, 3)).contains_key(c)) {
            0
        } else {
            1
        }
    } else {
        1
    }
}

/// True when the instruction clauses `cls` carry a non-empty `(attr nogc ...)` whose effect masks clear alloc, move
/// and hp (bits 4, 8 and 16, as xa-air-v-attr-eff-mask reads them).
// local
fn xav_a64_csp_pure_nogc_p(cls: Val) -> bool {
    let ng = xav_list_fold(
        (|acc: Val, c| -> Val {
            if (acc.is_none() &&
                pairp(c) &&
                (xav_a64_csp_head(c) == "attr") &&
                pairp(tail(c)) &&
                (xav_a64_csp_atom(nth(1, c)) == "nogc") &&
                pairp(tail(tail(c)))) {
                tail(tail(c))
            } else {
                acc
            }
        }),
        None,
        (if pairp(cls) { cls } else { None })
    );
    (pairp(ng) && ((!head(ng).is_none()) && ((xav_a64_csp_eff_mask(cls, 0) & 28) == 0)))
}

/// Union of the numeric effect masks of an attribute list: `(eff N)` / `(effects N)` and `(attr eff N)` clauses.
// local
fn xav_a64_csp_eff_mask(xs: Val, acc: i64) -> i64 {
    if (!pairp(xs)) {
        acc
    } else if al_truthy(&({
        let c = head(xs);
        if pairp(c) {
            if al_truthy(&(member(xav_a64_csp_head(c), vec!["eff", "effects"]))) {
                (if pairp(tail(c)) { fixnump(nth(1, c)) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    })) {
        xav_a64_csp_eff_mask(tail(xs), (acc | nth(1, head(xs))))
    } else if al_truthy(&({
        let c = head(xs);
        if pairp(c) {
            if (xav_a64_csp_head(c) == "attr") {
                if (xav_list_len(c) == 3) {
                    if al_truthy(&(member(xav_a64_csp_atom(nth(1, c)), vec!["eff", "effects"]))) {
                        fixnump(nth(2, c))
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    })) {
        xav_a64_csp_eff_mask(tail(xs), (acc | nth(2, head(xs))))
    } else {
        xav_a64_csp_eff_mask(tail(xs), acc)
    }
}

/// True when AIR instruction `(bid, idx)` of `af` is an eligible A1 cold safepoint call: `call`, `call.u` or `call.rt`
/// with a recomputed safepoint, in a cold block of a function without handler, catch or arena region (or `isr` /
/// `acr-preempt` attribute).
pub fn xav_a64_csp_eligible_p(prep: Vec<Val>, af: Vec<Val>, bid: i64, idx: i64) -> bool {
    let pi = xav_a64_csp_air_ins(af, bid, idx);
    if al_truthy(&(al_at(af, 8))) {
        if pairp(pi) {
            if (idx < (al_at(al_at(al_at(af, 10), bid), 6)).len()) {
                if al_truthy(&(member(nth(1, pi), vec!["call", "call.u", "call.rt"]))) {
                    if al_truthy(&(al_at(al_at(al_at(af, 10), bid), 7))) {
                        (xav_a64_csp_air_sp(prep, pi) == 1)
                    } else {
                        None
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True for a frame address token `(f . OFF)` or `fpu`.
// local
fn xav_a64_csp_frame_tok_p(x: Val) -> bool {
    (al_eq(x, sym("fpu")) || (pairp(x) && al_eq(head(x), sym("f"))))
}

/// Join of two tokens: equal tokens stay, two value tokens keep the names they share (weak unless both are strong), `clob` and
/// `undef` dominate, mixing a frame address with anything else gives `fpu` (a store through it fails closed), two
/// different words no path makes a heap pointer (xav-a64-csp-fxk-p) join to `fxk`, two other GC-safe words
/// (xav-a64-csp-gc-safe-p over the GC-safe value names `gcs`) join to `gcok` (a word the
/// collector may scan, of no known value), any other mix `unk`.
// local
fn xav_a64_csp_tjoin(a: Val, b: Val, gcs: HashMap<Val, Val>) -> Val {
    if (a == b) {
        a
    } else if (pairp(xav_a64_csp_tnames(a)) &&
        pairp(xav_a64_csp_tnames(b)) &&
        pairp(xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)))) {
        xav_a64_csp_tmk((if (al_eq(head(a), sym("f0")) && al_eq(head(b), sym("f0"))) { sym("f0") } else { (if (al_eq(head(a), sym("v")) && al_eq(head(b), sym("v"))) { sym("v") } else { sym("w") }) }), xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)))
    } else if (al_eq(a, sym("clob")) || al_eq(b, sym("clob"))) {
        sym("clob")
    } else if (al_eq(a, sym("stale")) || al_eq(b, sym("stale"))) {
        sym("stale")
    } else if (al_eq(a, sym("undef")) || al_eq(b, sym("undef"))) {
        sym("undef")
    } else if (al_truthy(&(xav_a64_csp_frame_tok_p(a))) || al_truthy(&(xav_a64_csp_frame_tok_p(b)))) {
        sym("fpu")
    } else if (al_truthy(&(xav_a64_csp_tc_tok_p(a))) || al_truthy(&(xav_a64_csp_tc_tok_p(b)))) {
        sym("tcu")
    } else if (al_truthy(&(xav_a64_csp_tag0_p(a, gcs))) && al_truthy(&(xav_a64_csp_tag0_p(b, gcs)))) {
        sym("tag0")
    } else if (al_truthy(&(xav_a64_csp_fxk_p(a, gcs))) && al_truthy(&(xav_a64_csp_fxk_p(b, gcs)))) {
        sym("fxk")
    } else if (al_truthy(&(xav_a64_csp_gc_safe_p(a, gcs))) && al_truthy(&(xav_a64_csp_gc_safe_p(b, gcs)))) {
        sym("gcok")
    } else if ((al_truthy(&(xav_a64_csp_gc_safe_p(a, gcs))) ||
            al_eq(a, sym("eroot")) ||
            (pairp(a) && al_eq(head(a), sym("e")) && (tail(a) >= 19) && (tail(a) <= 22))) &&
        (al_truthy(&(xav_a64_csp_gc_safe_p(b, gcs))) ||
            al_eq(b, sym("eroot")) ||
            (pairp(b) && al_eq(head(b), sym("e")) && (tail(b) >= 19) && (tail(b) <= 22)))) {
        sym("eroot")
    } else if (al_truthy(&(xav_a64_csp_dp_join_p(a, gcs))) || al_truthy(&(xav_a64_csp_dp_join_p(b, gcs)))) {
        sym("dp")
    } else {
        sym("unk")
    }
}

/// True for a word no path makes a heap pointer: nil, t, a fixnum constant, a `b1` value or tag-0 fixnum (`gcs` maps
/// their names to `b1`/`tag0`, xav-a64-csp-gc-names), `tag0`, or `fxk` (a join of such words).
// local
fn xav_a64_csp_fxk_p(x: Val, gcs: HashMap<Val, Val>) -> bool {
    if (al_eq(x, sym("fxk")) || al_eq(x, sym("tag0"))) {
        true
    } else if (!pairp(x)) {
        None
    } else if al_eq(head(x), sym("f0")) {
        true
    } else if al_eq(head(x), sym("csel")) {
        if al_truthy(&(xav_a64_csp_fxk_p(nth(1, x), gcs))) {
            xav_a64_csp_fxk_p(nth(2, x), gcs)
        } else {
            None
        }
    } else if al_eq(head(x), sym("k")) {
        ((tail(x) == 7) || ((tail(x) == 15) || ((tail(x) & 7) == 0)))
    } else if al_truthy(&(member(head(x), vec![sym("v"), sym("w")]))) {
        if pairp(xav_a64_csp_tnames(x)) {
            xav_list_fold(
                (|acc: bool, nm| -> bool {
                    if al_truthy(&(acc)) {
                        (!(member(al_map_get_or(gcs, nm, None), vec![sym("b1"), sym("tag0")])).is_none())
                    } else {
                        None
                    }
                }),
                true,
                xav_a64_csp_tnames(x)
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// True for a token a GC slot may hold: nil or a fixnum constant, `gcok`, `fxk`, `tag0`, or a value whose name is in `gcs`
/// (`val`, `b1`, and `tag0` values by identity class, xav-a64-csp-gc-names).
// local
fn xav_a64_csp_gc_safe_p(x: Val, gcs: HashMap<Val, Val>) -> bool {
    if (al_eq(x, sym("gcok")) || al_eq(x, sym("fxk")) || al_eq(x, sym("tag0"))) {
        true
    } else if (!pairp(x)) {
        None
    } else if al_eq(head(x), sym("f0")) {
        true
    } else if al_eq(head(x), sym("csel")) {
        if al_truthy(&(xav_a64_csp_gc_safe_p(nth(1, x), gcs))) {
            xav_a64_csp_gc_safe_p(nth(2, x), gcs)
        } else {
            None
        }
    } else if al_eq(head(x), sym("k")) {
        ((tail(x) == 7) || ((tail(x) == 15) || ((tail(x) & 7) == 0)))
    } else if al_truthy(&(member(head(x), vec![sym("v"), sym("w")]))) {
        xav_list_fold(
            (|acc: bool, nm| -> bool {
                (if al_truthy(&(acc)) { acc } else { gcs.contains_key(nm) })
            }),
            None,
            xav_a64_csp_tnames(x)
        )
    } else {
        None
    }
}

/// Value names of a value token: `(v . NAME)` / `(w . NAME)` / `(f0 . NAME)` (strong / weak / tag-000), or
/// `(kind . (NAME ...))` for the several SSA values whose bits one word holds; nil for any other token.
// local
fn xav_a64_csp_tnames(x: Val) -> Vec<Val> {
    if (!(pairp(x) &&
        (al_eq(head(x), sym("v")) || al_eq(head(x), sym("w")) || al_eq(head(x), sym("f0"))))) {
        None
    } else if stringp(tail(x)) {
        vec![tail(x)]
    } else {
        tail(x)
    }
}

/// Value token of kind `kind` over the names `ns` (deduplicated and sorted, so equal sets are equal tokens), `unk` when
/// empty.
// local
fn xav_a64_csp_tmk(kind: Val, ns: Vec<Val>) -> Val {
    let ss = xav_list_fold(
        (|acc: Vec<Val>, nm| -> Vec<Val> {
            xav_a64_csp_sins(acc, nm)
        }),
        None,
        ns
    );
    if ss.is_none() {
        sym("unk")
    } else if tail(ss).is_none() {
        cons(kind, head(ss))
    } else {
        cons(kind, ss)
    }
}

/// Sorted string list `xs` with `nm` inserted once.
// local
fn xav_a64_csp_sins(xs: Vec<Val>, nm: Val) -> Vec<Val> {
    if xs.is_none() {
        vec![nm]
    } else if (head(xs) == nm) {
        xs
    } else if al_truthy(&(xav_a64_csp_str_lt(nm, head(xs), 0))) {
        cons(nm, xs)
    } else {
        cons(head(xs), xav_a64_csp_sins(tail(xs), nm))
    }
}

/// True when string `a` sorts before `b` (bytewise from `i`, a prefix first).
// local
fn xav_a64_csp_str_lt(a: String, b: String, i: i64) -> bool {
    if (i >= b.len()) {
        None
    } else if (i >= a.len()) {
        true
    } else if (al_at(a, i) < al_at(b, i)) {
        true
    } else if (al_at(a, i) > al_at(b, i)) {
        None
    } else {
        xav_a64_csp_str_lt(a, b, al_wrap((i + 1)))
    }
}

/// Names of `a` also in `b`.
// local
fn xav_a64_csp_tinter(a: Vec<Val>, b: Vec<Val>) -> Vec<Val> {
    xav_list_fold(
        (|acc: Vec<Val>, nm| -> Vec<Val> {
            if al_truthy(&(member(nm, b))) {
                cons(nm, acc)
            } else {
                acc
            }
        }),
        None,
        a
    )
}

/// True when value token `x` names `nm`.
// local
fn xav_a64_csp_tok_has_p(x: Val, nm: Val) -> bool {
    (!(member(nm, xav_a64_csp_tnames(x))).is_none())
}

/// Entry state of a function: registers hold their entry values, x28 the TC base, x29 the frame base, frame unwritten.
// local
fn xav_a64_csp_st_entry() -> Vec<Val> {
    xav_a64_csp_st_fill(0, vec![HashMap::new(), sym("undef")], (|r: i64| -> Val {
        if (r == 29) {
            cons(sym("f"), 0)
        } else if (r == 28) {
            cons(sym("tc"), 0)
        } else if (r == 31) {
            sym("unk")
        } else {
            cons(sym("e"), r)
        }
    }))
}

/// State of a block reached only by the unwinder or an address (no CFG predecessor): every token unknown.
// local
fn xav_a64_csp_st_unknown() -> Vec<Val> {
    xav_a64_csp_st_fill(0, vec![HashMap::new(), sym("unk")], (|r: i64| -> Val {
        if (r == 29) {
            cons(sym("f"), 0)
        } else if (r == 28) {
            cons(sym("tc"), 0)
        } else {
            sym("unk")
        }
    }))
}

/// 66-slot state with register `r < 64` set by `f` and the two frame slots `tail`, built from index `r`.
// local
fn xav_a64_csp_st_fill(r: i64, tail_2: Vec<Val>, f: impl Fn(i64) -> Val) -> Vec<Val> {
    apply(vec, append(xav_a64_csp_st_regs(63, f, None), tail_2))
}

/// Register tokens `f(0) .. f(r)` as a list.
// local
fn xav_a64_csp_st_regs(r: i64, f: impl Fn(i64) -> Val, acc: Vec<Val>) -> Vec<Val> {
    if (r < 0) {
        acc
    } else {
        xav_a64_csp_st_regs(al_wrap((r - 1)), f, cons(f(r), acc))
    }
}

/// Join of two states (slot by slot; frame words absent on one side read as its absent-word token).
// local
fn xav_a64_csp_st_join(a: Vec<Val>, b: Vec<Val>, gcs: HashMap<Val, Val>) -> Vec<Val> {
    let da = al_at(a, 65);
    let db = al_at(b, 65);
    let fa = al_at(a, 64);
    let fb = al_at(b, 64);
    let tda = al_map_get_or(fa, 1000000, sym("unk"));
    let tdb = al_map_get_or(fb, 1000000, sym("unk"));
    let fm = (if (al_eq(fa, fb) && (da == db)) { fa } else { al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
        if fb.contains_key(k) {
            m
        } else {
            let j1 = xav_a64_csp_tjoin(t1, (if (k >= 1000000) { tdb } else { db }), gcs);
            if (j1 == t1) {
                m
            } else {
                map_put(m, k, j1)
            }
        }
    }), al_map_fold((|m: HashMap<Val, Val>, k: i64, t2| -> HashMap<Val, Val> {
        let t1 = al_map_get_or(fa, k, (if (k >= 1000000) { tda } else { da }));
        let j1 = xav_a64_csp_tjoin(t1, t2, gcs);
        if (fa.contains_key(k) && (j1 == t1)) {
            m
        } else {
            map_put(m, k, j1)
        }
    }), fa, fb), fa) });
    map_put(map_put(xav_a64_csp_reg_join(a, b, 0, a, gcs), 64, fm), 65, xav_a64_csp_tjoin(da, db, gcs))
}

/// `acc` with registers [r, 64) joined from `a` and `b`.
// local
fn xav_a64_csp_reg_join(a: Vec<Val>, b: Vec<Val>, r: i64, acc: Vec<Val>, gcs: HashMap<Val, Val>) -> Vec<Val> {
    if (r >= 64) {
        acc
    } else if (al_at(a, r) == al_at(b, r)) {
        xav_a64_csp_reg_join(a, b, al_wrap((r + 1)), acc, gcs)
    } else {
        xav_a64_csp_reg_join(a, b, al_wrap((r + 1)), map_put(acc, r, xav_a64_csp_tjoin(al_at(a, r), al_at(b, r), gcs)), gcs)
    }
}

/// True when states `a` and `b` are equal.
// local
fn xav_a64_csp_st_eq_p(a: Vec<Val>, b: Vec<Val>) -> bool {
    if al_truthy(&(xav_a64_csp_reg_eq_p(a, b, 0))) {
        if (al_at(a, 65) == al_at(b, 65)) {
            if ((al_at(a, 64)).len() == (al_at(b, 64)).len()) {
                al_map_fold((|ok: bool, k: i64, t1| -> bool {
                    (if al_truthy(&(ok)) { (t1 == al_map_get_or(al_at(b, 64), k, sym("none"))) } else { None })
                }), true, al_at(a, 64))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when the register slots [r, 64) of `a` and `b` are equal.
// local
fn xav_a64_csp_reg_eq_p(a: Vec<Val>, b: Vec<Val>, r: i64) -> bool {
    if (r >= 64) {
        true
    } else if (!(al_at(a, r) == al_at(b, r))) {
        None
    } else {
        xav_a64_csp_reg_eq_p(a, b, al_wrap((r + 1)))
    }
}

/// State `st` renamed by the alist `pairs`, all at once. A `(from . to)` entry of value tokens adds the name of `to` to
/// every word holding `from`'s name (the edge argument keeps its own: it may still be live); a token entry (`(e . r)`,
/// the entry registers) replaces the token. A `(slot from . to)` entry names only register `slot`, when it holds
/// `from`'s name or, for `from` = `(c . gc-names)` (a constant `val` argument, which the allocator may take from any
/// register known to hold it), any GC-safe word, or, for `(sel . 0)`, a fresh word (the branchless select of two edges);
/// else, the parameter not in its register, it acts like a plain entry. Every parameter name is first dropped from
/// every word (it is redefined on this edge).
// local
fn xav_a64_csp_rename(st: Vec<Val>, pairs: Vec<Val>, gcs: HashMap<Val, Val>) -> Vec<Val> {
    if pairs.is_none() {
        st
    } else {
        let tn = (|pr| -> Val {
            if al_truthy(&(fixnump(head(pr)))) {
                tail(tail(tail(pr)))
            } else {
                tail(tail(pr))
            }
        });
        let hits = xav_list_fold(
            (|m: HashMap<Val, Val>, pr| -> HashMap<Val, Val> {
                let x = (if (!al_truthy(&(fixnump(head(pr))))) { None } else { (if (head(pr) >= 0) { al_at(st, head(pr)) } else { al_map_get_or(al_at(st, 64), head(pr), al_at(st, 65)) }) });
                let fr = (if al_truthy(&(fixnump(head(pr)))) { head(tail(pr)) } else { None });
                if (!al_truthy(&(fixnump(head(pr))))) {
                    m
                } else if (pairp(xav_a64_csp_tnames(fr)) &&
                    al_truthy(&(xav_a64_csp_tok_has_p(x, head(xav_a64_csp_tnames(fr)))))) {
                    map_put(m, head(pr), tn(pr))
                } else if (pairp(fr) && al_eq(head(fr), sym("c")) && al_truthy(&(xav_a64_csp_gc_safe_p(x, tail(fr))))) {
                    map_put(m, head(pr), tn(pr))
                } else if (pairp(fr) &&
                    al_eq(head(fr), sym("sel")) &&
                    al_truthy(&(xav_a64_csp_sel_match_p(x, tail(fr), gcs)))) {
                    map_put(m, head(pr), tn(pr))
                } else {
                    m
                }
            }),
            HashMap::new(),
            pairs
        );
        let ph = al_map_fold((|m: HashMap<Val, Val>, k: i64, x| -> HashMap<Val, Val> {
            map_put(m, x, true)
        }), HashMap::new(), hits);
        let ent = xav_list_fold(
            (|acc: Val, pr| -> Val {
                let fr = (if al_truthy(&(fixnump(head(pr)))) { head(tail(pr)) } else { head(pr) });
                let to = (if al_truthy(&(fixnump(head(pr)))) { tail(tail(pr)) } else { tail(pr) });
                let fn_ = xav_a64_csp_tnames(fr);
                if ((!al_truthy(&(fixnump(head(pr))))) &&
                    pairp(fr) &&
                    al_truthy(&(member(head(fr), vec![sym("e"), sym("k")])))) {
                    vec![al_at(acc, 0), map_put(al_at(acc, 1), fr, to), al_at(acc, 2)]
                } else if fn_.is_none() {
                    vec![
                        al_at(acc, 0),
                        al_at(acc, 1),
                        (if pairp(to) { map_put(al_at(acc, 2), tail(to), true) } else { al_at(acc, 2) })
                    ]
                } else if (al_truthy(&(fixnump(head(pr)))) && ph.contains_key(tail(to))) {
                    vec![al_at(acc, 0), al_at(acc, 1), map_put(al_at(acc, 2), tail(to), true)]
                } else {
                    vec![
                        map_put(al_at(acc, 0), head(fn_), xav_a64_csp_sins(al_map_get_or(al_at(acc, 0), head(fn_), None), tail(to))),
                        al_at(acc, 1),
                        map_put(al_at(acc, 2), tail(to), true)
                    ]
                }
            }),
            vec![HashMap::new(), HashMap::new(), HashMap::new()],
            pairs
        );
        let rn = (|x| -> Val {
            xav_a64_csp_ren_tok(x, al_at(ent, 0), al_at(ent, 1), al_at(ent, 2), gcs)
        });
        let s1 = map_put(xav_a64_csp_st_map_regs(st, 0, rn), 64, al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
            map_put(m, k, rn(t1))
        }), HashMap::new(), al_at(st, 64)));
        al_map_fold((|s2: Vec<Val>, k: i64, nm| -> Vec<Val> {
            if (k >= 0) {
                map_put(s2, k, xav_a64_csp_tok_add(al_at(s2, k), nm))
            } else {
                map_put(s2, 64, map_put(al_at(s2, 64), k, xav_a64_csp_tok_add(al_map_get_or(al_at(s2, 64), k, sym("unk")), nm)))
            }
        }), s1, hits)
    }
}

/// Token `x` renamed (xav-a64-csp-rename): a replaced entry token, or a value token without the redefined names `tos`
/// and with every name `gm` maps one of its names to (preserving `fxk`/`gcok` if the last name of a GC-safe word is
/// dropped); any other token unchanged.
// local
fn xav_a64_csp_ren_tok(x: Val, gm: HashMap<Val, Val>, tm: HashMap<Val, Val>, tos: HashMap<Val, Val>, gcs: HashMap<Val, Val>) -> Val {
    let ns = xav_a64_csp_tnames(x);
    if (pairp(x) && tm.contains_key(x)) {
        tm.get(x)
    } else if ns.is_none() {
        x
    } else {
        let r = xav_a64_csp_tmk(head(x), xav_list_fold(
            (|acc: Vec<Val>, nm| -> Vec<Val> {
                append(al_map_get_or(gm, nm, None), (if tos.contains_key(nm) { acc } else { cons(nm, acc) }))
            }),
            None,
            ns
        ));
        if (!(al_eq(r, sym("unk")))) {
            r
        } else if al_truthy(&(xav_a64_csp_gc_safe_p(x, gcs))) {
            sym("gcok")
        } else {
            sym("unk")
        }
    }
}

/// Token `x` with the name `nm` added (a weak token of `nm` when `x` names no value).
// local
fn xav_a64_csp_tok_add(x: Val, nm: Val) -> Val {
    if pairp(xav_a64_csp_tnames(x)) {
        xav_a64_csp_tmk(head(x), cons(nm, xav_a64_csp_tnames(x)))
    } else {
        cons(sym("w"), nm)
    }
}

/// True when tokens `a` and `b` share a value name.
// local
fn xav_a64_csp_same_val_p(a: Val, b: Val) -> bool {
    pairp(xav_a64_csp_tinter(xav_a64_csp_tnames(a), xav_a64_csp_tnames(b)))
}

/// `st` with every register token [r, 64) mapped through `f`, skipping vector copy when unchanged.
// local
fn xav_a64_csp_st_map_regs(st: Vec<Val>, r: i64, f: impl Fn(Val) -> Val) -> Vec<Val> {
    if (r >= 64) {
        st
    } else {
        let v = al_at(st, r);
        let nv = f(v);
        xav_a64_csp_st_map_regs((if al_eq(nv, v) { st } else { map_put(st, r, nv) }), al_wrap((r + 1)), f)
    }
}

/// Token of GPR operand `r` (`sp-p`: register 31 is sp, else the zero register).
// local
fn xav_a64_csp_gtok(st: Vec<Val>, r: Val, sp_p: bool) -> Val {
    if (!al_truthy(&(fixnump(r)))) {
        sym("unk")
    } else if (r == 31) {
        if al_truthy(&(sp_p)) {
            al_at(st, 31)
        } else {
            cons(sym("k"), 0)
        }
    } else if (r < 0) {
        sym("unk")
    } else {
        al_at(st, r)
    }
}

/// `st` with GPR `r` set to `x` (writes to register 31 as the zero register are dropped).
// local
fn xav_a64_csp_gset(st: Vec<Val>, r: Val, x: Val) -> Vec<Val> {
    if (al_truthy(&(fixnump(r))) && (r >= 0) && (r < 31)) {
        map_put(st, r, x)
    } else {
        st
    }
}

/// Token of `a + k` for a token `a`: frame addresses and constants offset exactly, `fpu` stays, tag-000 words plus a
/// multiple of 8 stay `tag0`, others become fresh.
// local
fn xav_a64_csp_tadd(a: Val, k: i64, fresh: Val) -> Val {
    if (pairp(a) && al_eq(head(a), sym("f"))) {
        cons(sym("f"), al_wrap((tail(a) + k)))
    } else if al_eq(a, sym("fpu")) {
        sym("fpu")
    } else if (pairp(a) && al_eq(head(a), sym("tc"))) {
        cons(sym("tc"), al_wrap((tail(a) + k)))
    } else if al_eq(a, sym("tcu")) {
        sym("tcu")
    } else if (pairp(a) && al_eq(head(a), sym("k"))) {
        cons(sym("k"), al_wrap((tail(a) + k)))
    } else if (al_eq(a, sym("tag0")) && ((k & 7) == 0)) {
        sym("tag0")
    } else {
        fresh
    }
}

/// Token of a register add / subtract of tokens `a` and `b`: frame/TC address plus constant exact, any other mix with a
/// frame/TC address `fpu`/`tcu`, two constants folded, two tag-000 words stay `tag0`, anything else fresh.
// local
fn xav_a64_csp_tadd_r(a: Val, b: Val, sub_p: bool, fresh: Val, gcs: HashMap<Val, Val>) -> Val {
    let kc = (|x| -> bool {
        (pairp(x) && al_eq(head(x), sym("k")))
    });
    if (al_truthy(&(kc(b))) && (!al_truthy(&(kc(a))))) {
        xav_a64_csp_tadd(a, (if al_truthy(&(sub_p)) { al_wrap((0 - tail(b))) } else { tail(b) }), (if al_truthy(&(xav_a64_csp_frame_tok_p(a))) { sym("fpu") } else { (if al_truthy(&(xav_a64_csp_tc_tok_p(a))) { sym("tcu") } else { fresh }) }))
    } else if (al_truthy(&(kc(a))) &&
        (!al_truthy(&(sub_p))) &&
        (al_truthy(&(xav_a64_csp_frame_tok_p(b))) || al_truthy(&(xav_a64_csp_tc_tok_p(b))))) {
        xav_a64_csp_tadd(b, tail(a), (if al_truthy(&(xav_a64_csp_frame_tok_p(b))) { sym("fpu") } else { sym("tcu") }))
    } else if (al_truthy(&(kc(a))) && al_truthy(&(kc(b)))) {
        cons(
            sym("k"),
            (if al_truthy(&(sub_p)) { al_wrap((tail(a) - tail(b))) } else { al_wrap((tail(a) + tail(b))) })
        )
    } else if (al_truthy(&(xav_a64_csp_frame_tok_p(a))) || al_truthy(&(xav_a64_csp_frame_tok_p(b)))) {
        sym("fpu")
    } else if (al_truthy(&(xav_a64_csp_tc_tok_p(a))) || al_truthy(&(xav_a64_csp_tc_tok_p(b)))) {
        sym("tcu")
    } else if (al_truthy(&(xav_a64_csp_tag0_p(a, gcs))) && al_truthy(&(xav_a64_csp_tag0_p(b, gcs)))) {
        sym("tag0")
    } else {
        fresh
    }
}

/// State after a fresh write of every GPR of mask `wm` and FP register of mask `fm` by instruction `j`, fresh tokens
/// becoming `fpu`/`tcu` when a source operand (`src` GPR mask) is a frame/TC address or `(dp . j)` when `dp-p` holds.
// local
fn xav_a64_csp_write_fresh(st: Vec<Val>, wm: i64, fm: i64, j: i64, src: i64, dp_p: bool) -> Vec<Val> {
    let x = (if al_truthy(&(xav_a64_csp_mask_frame_p(st, src, 0))) { sym("fpu") } else { (if al_truthy(&(xav_a64_csp_mask_tc_p(st, src, 0))) { sym("tcu") } else { (if al_truthy(&(dp_p)) { cons(sym("dp"), j) } else { cons(sym("i"), j) }) }) });
    xav_a64_csp_fresh_loop(xav_a64_csp_fresh_loop(st, wm, 0, 31, 0, x), fm, 0, 32, 32, (if al_truthy(&(dp_p)) { cons(sym("dp"), j) } else { cons(sym("i"), j) }))
}

/// True when a GPR of mask `m` (from `r`) holds a frame address token.
// local
fn xav_a64_csp_mask_frame_p(st: Vec<Val>, m: i64, r: i64) -> bool {
    if (r >= 31) {
        None
    } else if ((!((m & xav_bit(r)) == 0)) && al_truthy(&(xav_a64_csp_frame_tok_p(al_at(st, r))))) {
        true
    } else {
        xav_a64_csp_mask_frame_p(st, m, al_wrap((r + 1)))
    }
}

/// `st` with slot `base + r` set to `x` for every bit `r < lim` of mask `m` (a fresh `(i . J)` / `(dp . J)` made
/// distinct per slot, `(tag . 64 J + slot)`, since the written registers hold different words).
// local
fn xav_a64_csp_fresh_loop(st: Vec<Val>, m: i64, r: i64, lim: i64, base: i64, x: Val) -> Vec<Val> {
    if ((r >= lim) || (m == 0)) {
        st
    } else if ((m & xav_bit(r)) == 0) {
        xav_a64_csp_fresh_loop(st, m, al_wrap((r + 1)), lim, base, x)
    } else {
        xav_a64_csp_fresh_loop(map_put(st, al_wrap((base + r)), if (pairp(x) && (al_eq(head(x), sym("i")) || al_eq(head(x), sym("dp")))) {
            cons(head(x), al_wrap((al_wrap((tail(x) * 64)) + al_wrap((base + r)))))
        } else {
            x
        }), al_wrap((m - xav_bit(r))), al_wrap((r + 1)), lim, base, x)
    }
}

/// Frame word map `fm` after a store of bytes [lo, hi): every overlapped word dropped, then the aligned 8-byte words
/// of `ws` (`(off . token)`) written.
// local
fn xav_a64_csp_fm_store(fm: HashMap<Val, Val>, lo: i64, hi: i64, ws: Vec<Val>) -> HashMap<Val, Val> {
    let m1 = if (fm.len() < al_wrap((hi - lo))) {
        al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
            if ((k < hi) && (al_wrap((k + 8)) > lo)) {
                m
            } else {
                map_put(m, k, t1)
            }
        }), HashMap::new(), fm)
    } else {
        xav_a64_csp_fm_del(fm, al_wrap((lo - 7)), hi)
    };
    xav_list_fold(
        (|m: HashMap<Val, Val>, w| -> HashMap<Val, Val> {
            map_put(m, head(w), tail(w))
        }),
        m1,
        ws
    )
}

/// `m` without the word keys [k, hi) (the words a store of [k + 7, hi) overlaps).
// local
fn xav_a64_csp_fm_del(m: HashMap<Val, Val>, k: i64, hi: i64) -> HashMap<Val, Val> {
    if (k >= hi) {
        m
    } else {
        xav_a64_csp_fm_del((if m.contains_key(k) { map_del(m, k) } else { m }), al_wrap((k + 1)), hi)
    }
}

/// State after store `ins` at `j` through a frame base of offset `o` (its span from xav-a64-csp-store-span): 8-byte X
/// and D words take their source tokens, nil-vector Q words the vector's constant, partial and other words fresh.
// local
fn xav_a64_csp_step_store(st: Vec<Val>, ins: Vec<Val>, j: i64, o: i64, cx: Vec<Val>) -> Vec<Val> {
    let sp = xav_a64_csp_store_span(ins);
    let lo = al_wrap((o + head(tail(sp))));
    let hi = al_wrap((o + tail(tail(sp))));
    let op = head(ins);
    let fr = cons(sym("i"), al_wrap((al_wrap((j * 64)) + 62)));
    let ws = {
        let __xar_case_k = op;
        if __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-x") {
            vec![cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None))]
        } else if __xar_case_k == sym("stur-d") || __xar_case_k == sym("str-d") {
            vec![cons(lo, al_at(st, al_wrap((32 + xav_i1(ins)))))]
        } else if __xar_case_k == sym("stp-off") {
            vec![
                cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None)),
                cons(al_wrap((lo + 8)), xav_a64_csp_gtok(st, xav_i2(ins), None))
            ]
        } else if __xar_case_k == sym("stp-d-off") {
            vec![
                cons(lo, al_at(st, al_wrap((32 + xav_i1(ins))))),
                cons(al_wrap((lo + 8)), al_at(st, al_wrap((32 + xav_i2(ins)))))
            ]
        } else if __xar_case_k == sym("stur-q") || __xar_case_k == sym("str-q") {
            let q = xav_a64_csp_qtok(al_at(st, al_wrap((32 + xav_i1(ins)))), fr, al_at(cx, 2), al_at(cx, 6));
            vec![cons(lo, q), cons(al_wrap((lo + 8)), q)]
        } else if __xar_case_k == sym("stp-q-off") {
            let q1 = xav_a64_csp_qtok(al_at(st, al_wrap((32 + xav_i1(ins)))), fr, al_at(cx, 2), al_at(cx, 6));
            let q2 = xav_a64_csp_qtok(al_at(st, al_wrap((32 + xav_i2(ins)))), fr, al_at(cx, 2), al_at(cx, 6));
            vec![
                cons(lo, q1),
                cons(al_wrap((lo + 8)), q1),
                cons(al_wrap((lo + 16)), q2),
                cons(al_wrap((lo + 24)), q2)
            ]
        } else {
            xav_a64_csp_fresh_words(lo, hi, fr)
        }
    };
    map_put(st, 64, xav_a64_csp_fm_store(al_at(st, 64), lo, hi, ws))
}

/// Fresh tokens for the aligned words of a partial store of [lo, hi) that lie fully inside it (none for a sub-word).
// local
fn xav_a64_csp_fresh_words(lo: i64, hi: i64, fr: Val) -> Vec<Val> {
    if (((al_wrap((0 - lo)) & 7) == 0) && (al_wrap((hi - lo)) >= 8)) {
        vec![cons(lo, fr)]
    } else {
        None
    }
}

/// State after a call at `j`: the result registers `x0 .. x(g-1)` and `d0 .. d(f-1)` fresh, every other caller-saved
/// register (`x0..x18`, `x30`, `d0..d7`, `d16..d31`) clobbered; at a safepoint (`sp-p`) every `val` token outside the
/// root registers and the GC footprint (`nn` slots) turns stale.
// local
fn xav_a64_csp_step_call(st: Vec<Val>, j: i64, g: i64, f: i64, sp_p: bool, vt: Val, nn: i64, raw: HashMap<Val, Val>) -> Vec<Val> {
    let s1 = xav_a64_csp_clob_range(st, 0, 19, g, j);
    let s2a = map_put(xav_a64_csp_clob_range(xav_a64_csp_clob_range(s1, 32, 40, al_wrap((32 + f)), j), 48, 64, 0, j), 30, sym("clob"));
    let td = (if (al_truthy(&(sp_p)) && mapp(vt)) { sym("stale") } else { sym("clob") });
    let s2 = map_put(s2a, 64, map_put(al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
        map_put(m, k, (if (k >= 1000000) { td } else { t1 }))
    }), HashMap::new(), al_at(s2a, 64)), 1000000, td));
    if (al_truthy(&(sp_p)) && mapp(vt)) {
        xav_a64_csp_stale(s2, vt, nn, raw)
    } else {
        s2
    }
}

/// `st` with slots [r, e) clobbered, except the slots below `keep`, which become fresh results of `j` (one distinct
/// token per result register).
// local
fn xav_a64_csp_clob_range(st: Vec<Val>, r: i64, e: i64, keep: i64, j: i64) -> Vec<Val> {
    if (r >= e) {
        st
    } else {
        xav_a64_csp_clob_range(map_put(st, r, (if (r < keep) { cons(sym("i"), al_wrap((al_wrap((j * 64)) + r))) } else { sym("clob") })), al_wrap((r + 1)), e, keep, j)
    }
}

/// True for a value token naming a value whose AIR type (`vt`) is `val`, unless a name of it is in `raw` (an identity
/// class only raw members of which, `l.val.bits` copies, live across the call, or a pointer-free one: the token's bits,
/// which all its names share, stay a raw word).
// local
fn xav_a64_csp_val_tok_p(x: Val, vt: HashMap<Val, Val>, raw: HashMap<Val, Val>) -> bool {
    if (!(pairp(x) && al_eq(head(x), sym("f0")))) {
        if al_truthy(&(xav_list_fold(
                (|acc: bool, nm| -> bool {
                    (if al_truthy(&(acc)) { acc } else { (al_map_get_or(vt, nm, "val") == "val") })
                }),
                None,
                xav_a64_csp_tnames(x)
            ))) {
            (!(al_truthy(&(xav_list_fold(
                (|acc: bool, nm| -> bool {
                    (if al_truthy(&(acc)) { acc } else { raw.contains_key(nm) })
                }),
                None,
                xav_a64_csp_tnames(x)
            )))))
        } else {
            None
        }
    } else {
        None
    }
}

/// Safepoint invalidation: `val` tokens and GC-safe words of unknown value (`gcok`, a `val` a join lost the name of) in
/// `x23..x25`, FP registers and frame words outside the GC footprint become `stale` (the collector moves the object and
/// updates only roots and GC slots); reading a stale word is rejected like a clobbered one (xav-a64-csp-clob-read-err).
// local
fn xav_a64_csp_stale(st: Vec<Val>, vt: HashMap<Val, Val>, nn: i64, raw: HashMap<Val, Val>) -> Vec<Val> {
    let s1 = xav_a64_csp_stale_regs(st, vt, 23, 26, raw);
    let s2 = xav_a64_csp_stale_dp_regs(xav_a64_csp_stale_regs(s1, vt, 32, 64, raw), 19, 23);
    map_put(s2, 64, al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
        map_put(m, k, if (al_truthy(&(xav_a64_csp_stale_tok_p(t1, vt, raw))) &&
                (!(al_truthy(&(xav_a64_csp_in_fp_p(k, nn))))) &&
                (k < 1000000)) {
            sym("stale")
        } else {
            t1
        })
    }), HashMap::new(), al_at(s2, 64)))
}

/// `st` with the `val`, `gcok`, and entry-root tokens of slots [r, e) stale.
// local
fn xav_a64_csp_stale_regs(st: Vec<Val>, vt: HashMap<Val, Val>, r: i64, e: i64, raw: HashMap<Val, Val>) -> Vec<Val> {
    if (r >= e) {
        st
    } else if al_truthy(&(xav_a64_csp_stale_tok_p(al_at(st, r), vt, raw))) {
        xav_a64_csp_stale_regs(map_put(st, r, sym("stale")), vt, al_wrap((r + 1)), e, raw)
    } else {
        xav_a64_csp_stale_regs(st, vt, al_wrap((r + 1)), e, raw)
    }
}

/// State after instruction `ins` at `j` (`cx` = `(vec defs calls vt nn names raw)`: def anchors `j -> ((name . slot)
/// ...)`, call facts `j -> (g f sp-p)`, fresh-word names of xav-a64-csp-move-names, the raw roots of each safepoint call,
/// xav-a64-csp-raw-roots), before its def anchors are applied (xav-a64-csp-step).
// local
fn xav_a64_csp_step_raw(st: Vec<Val>, ins: Vec<Val>, j: i64, cx: Vec<Val>) -> Vec<Val> {
    let op = head(ins);
    let d = xav_i1(ins);
    let fr = cons(sym("i"), al_wrap((al_wrap((j * 64)) + 63)));
    let __xar_case_k = op;
    if __xar_case_k == sym("lbl") {
        if (al_at(cx, 2)).is_none() {
            st
        } else {
            map_put(map_put(st, 16, sym("clob")), 17, sym("clob"))
        }
    } else if __xar_case_k == sym("mov-rr") {
        if ((d == 29) && (xav_i2(ins) == 31)) {
            map_put(map_put(st, 29, cons(sym("f"), 0)), 31, cons(sym("f"), 0))
        } else if (d == 31) {
            map_put(st, 31, xav_a64_csp_gtok(st, xav_i2(ins), true))
        } else {
            xav_a64_csp_gset(st, d, xav_a64_csp_gtok(st, xav_i2(ins), true))
        }
    } else if __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") {
        let k = if al_truthy(&(member(op, vec![sym("add-i12"), sym("sub-i12")]))) {
            al_wrap((xav_i3(ins) * 4096))
        } else {
            xav_i3(ins)
        };
        let src = xav_a64_csp_gtok(st, xav_i2(ins), true);
        let x0 = xav_a64_csp_tadd(src, if al_truthy(&(member(op, vec![sym("sub-i"), sym("sub-i12"), sym("subs-i")]))) {
            al_wrap((0 - k))
        } else {
            k
        }, fr);
        let x = (if ((x0 == fr) && ((k & 7) == 0) && al_truthy(&(xav_a64_csp_tag0_p(src, al_at(cx, 6))))) { sym("tag0") } else { (if ((x0 == fr) && al_truthy(&(xav_a64_csp_ptr_src_p(src, al_at(cx, 2), al_at(cx, 6))))) { cons(sym("dp"), tail(fr)) } else { x0 }) });
        if (d == 31) {
            map_put(st, 31, x)
        } else {
            xav_a64_csp_gset(st, d, x)
        }
    } else if __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") {
        let a = xav_a64_csp_gtok(st, xav_i2(ins), None);
        let b = xav_a64_csp_gtok(st, xav_i3(ins), None);
        let x0 = xav_a64_csp_tadd_r(a, b, member(op, vec![sym("sub-r"), sym("subs-r")]), fr, al_at(cx, 6));
        let x = if ((x0 == fr) &&
                (al_truthy(&(xav_a64_csp_ptr_src_p(a, al_at(cx, 2), al_at(cx, 6)))) ||
                    al_truthy(&(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))))) {
            cons(sym("dp"), tail(fr))
        } else {
            x0
        };
        xav_a64_csp_gset(st, d, x)
    } else if __xar_case_k == sym("mul") {
        let a = xav_a64_csp_gtok(st, xav_i2(ins), None);
        let b = xav_a64_csp_gtok(st, xav_i3(ins), None);
        if ((!al_truthy(&(xav_a64_csp_frame_tok_p(a)))) &&
            (!al_truthy(&(xav_a64_csp_frame_tok_p(b)))) &&
            (!al_truthy(&(xav_a64_csp_tc_tok_p(a)))) &&
            (!al_truthy(&(xav_a64_csp_tc_tok_p(b)))) &&
            (!(al_truthy(&(xav_a64_csp_ptr_src_p(a, al_at(cx, 2), al_at(cx, 6)))))) &&
            (!(al_truthy(&(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))))) &&
            (al_truthy(&(xav_a64_csp_tag0_p(a, al_at(cx, 6)))) ||
                al_truthy(&(xav_a64_csp_tag0_p(b, al_at(cx, 6)))))) {
            xav_a64_csp_gset(st, d, sym("tag0"))
        } else {
            xav_a64_csp_step_mem(st, ins, j, cx)
        }
    } else if __xar_case_k == sym("adr-ldr-x") {
        let sym_2 = xav_i2(ins);
        if (sym_2 == "rt_val_t") {
            xav_a64_csp_gset(st, d, cons(sym("k"), 15))
        } else if (stringp(sym_2) &&
            ((sym_2 == "rt_val_empty_str") ||
                al_truthy(&(xav_str_starts_with_p(sym_2, "xsym_"))) ||
                al_truthy(&(xav_str_starts_with_p(sym_2, "xq_"))) ||
                al_truthy(&(xav_str_starts_with_p(sym_2, "xbig_"))))) {
            xav_a64_csp_gset(st, d, sym("gcok"))
        } else {
            xav_a64_csp_step_mem(st, ins, j, cx)
        }
    } else if __xar_case_k == sym("adr-lbl-add") {
        let sym_2 = xav_i2(ins);
        if (stringp(sym_2) && al_truthy(&(xav_str_starts_with_p(sym_2, "xstr_"))) && (xav_i3(ins) == 2)) {
            xav_a64_csp_gset(st, d, sym("gcok"))
        } else {
            xav_a64_csp_step_mem(st, ins, j, cx)
        }
    } else if __xar_case_k == sym("movz") {
        xav_a64_csp_gset(st, d, cons(sym("k"), al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))))
    } else if __xar_case_k == sym("movn") {
        xav_a64_csp_gset(st, d, cons(sym("k"), al_wrap((-1 - al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63)))))))
    } else if __xar_case_k == sym("ubfm") {
        let c = xav_a64_csp_gtok(st, xav_i2(ins), None);
        if ((!al_truthy(&(xav_a64_csp_frame_tok_p(c)))) &&
            (!al_truthy(&(xav_a64_csp_tc_tok_p(c)))) &&
            (!(al_truthy(&(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))))) &&
            al_truthy(&(fixnump(xav_i3(ins)))) &&
            al_truthy(&(fixnump(xav_i4(ins)))) &&
            (xav_i3(ins) == al_wrap((xav_i4(ins) + 1))) &&
            (xav_i4(ins) <= 60)) {
            xav_a64_csp_gset(st, d, sym("tag0"))
        } else {
            xav_a64_csp_step_mem(st, ins, j, cx)
        }
    } else if __xar_case_k == sym("csel") {
        xav_a64_csp_gset(st, d, xav_a64_csp_csel_tok(
            xav_a64_csp_gtok(st, xav_i2(ins), None),
            xav_a64_csp_gtok(st, xav_i3(ins), None),
            al_at(cx, 6)
        ))
    } else if __xar_case_k == sym("csneg") {
        let a = xav_a64_csp_gtok(st, xav_i2(ins), None);
        let b = xav_a64_csp_gtok(st, xav_i3(ins), None);
        if ((!al_truthy(&(xav_a64_csp_frame_tok_p(b)))) &&
            (!al_truthy(&(xav_a64_csp_tc_tok_p(b)))) &&
            (!(al_truthy(&(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))))) &&
            al_truthy(&(xav_a64_csp_tag0_p(b, al_at(cx, 6))))) {
            xav_a64_csp_gset(st, d, xav_a64_csp_csel_tok(a, sym("tag0"), al_at(cx, 6)))
        } else {
            xav_a64_csp_step_mem(st, ins, j, cx)
        }
    } else if __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("and-r-lsl") {
        let a = xav_a64_csp_gtok(st, xav_i2(ins), None);
        let b = xav_a64_csp_gtok(st, xav_i3(ins), None);
        let sh = xav_i4(ins);
        if ((!al_truthy(&(xav_a64_csp_frame_tok_p(a)))) &&
            (!al_truthy(&(xav_a64_csp_frame_tok_p(b)))) &&
            (!al_truthy(&(xav_a64_csp_tc_tok_p(a)))) &&
            (!al_truthy(&(xav_a64_csp_tc_tok_p(b)))) &&
            (!(al_truthy(&(xav_a64_csp_ptr_src_p(a, al_at(cx, 2), al_at(cx, 6)))))) &&
            (!(al_truthy(&(xav_a64_csp_ptr_src_p(b, al_at(cx, 2), al_at(cx, 6)))))) &&
            al_truthy(&(fixnump(sh))) &&
            (sh >= 0) &&
            (sh < 64)) {
            if ((al_eq(op, sym("add-r-lsl")) || al_eq(op, sym("sub-r-lsl"))) &&
                pairp(a) &&
                al_eq(head(a), sym("k")) &&
                pairp(b) &&
                al_eq(head(b), sym("k")) &&
                (sh < 60)) {
                xav_a64_csp_gset(st, d, cons(
                    sym("k"),
                    if al_eq(op, sym("add-r-lsl")) {
                        al_wrap((tail(a) + al_wrap((tail(b) << (sh & 63)))))
                    } else {
                        al_wrap((tail(a) - al_wrap((tail(b) << (sh & 63)))))
                    }
                ))
            } else if (((sh >= 3) || al_truthy(&(xav_a64_csp_tag0_p(b, al_at(cx, 6))))) &&
                (al_eq(op, sym("and-r-lsl")) || al_truthy(&(xav_a64_csp_tag0_p(a, al_at(cx, 6)))))) {
                xav_a64_csp_gset(st, d, sym("tag0"))
            } else {
                xav_a64_csp_step_mem(st, ins, j, cx)
            }
        } else {
            xav_a64_csp_step_mem(st, ins, j, cx)
        }
    } else if __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") {
        let c = xav_a64_csp_gtok(st, xav_i2(ins), None);
        if (al_eq(op, sym("and-bm")) &&
            (!al_truthy(&(xav_a64_csp_frame_tok_p(c)))) &&
            (!al_truthy(&(xav_a64_csp_tc_tok_p(c)))) &&
            (!(al_truthy(&(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))))) &&
            al_truthy(&(fixnump(xav_i3(ins)))) &&
            al_truthy(&(fixnump(xav_i4(ins)))) &&
            (xav_i3(ins) > 0) &&
            (xav_i3(ins) <= 61) &&
            (xav_i4(ins) < xav_i3(ins))) {
            xav_a64_csp_gset(st, d, sym("tag0"))
        } else if (pairp(c) &&
            al_eq(head(c), sym("k")) &&
            (xav_i3(ins) == 0) &&
            al_truthy(&(fixnump(xav_i4(ins)))) &&
            (xav_i4(ins) >= 0) &&
            (xav_i4(ins) < 60)) {
            let m = al_wrap((al_wrap((1 << (al_wrap((xav_i4(ins) + 1)) & 63))) - 1));
            xav_a64_csp_gset(st, d, cons(
                sym("k"),
                {
                    let __xar_case_k_2 = op;
                    if __xar_case_k_2 == sym("and-bm") {
                        (tail(c) & m)
                    } else if __xar_case_k_2 == sym("orr-bm") {
                        ((tail(c) & al_wrap((-1 - m))) | m)
                    } else {
                        (tail(c) ^ m)
                    }
                }
            ))
        } else {
            xav_a64_csp_step_mem(st, ins, j, cx)
        }
    } else if __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("lslv") {
        let s1 = xav_a64_csp_step_tag0(st, ins, d, al_at(cx, 2), al_at(cx, 6));
        if s1.is_none() {
            xav_a64_csp_step_mem(st, ins, j, cx)
        } else {
            s1
        }
    } else if __xar_case_k == sym("movk") {
        let c = xav_a64_csp_gtok(st, d, None);
        xav_a64_csp_gset(st, d, (if (pairp(c) && al_eq(head(c), sym("k"))) { cons(
            sym("k"),
            (al_wrap((tail(c) - (tail(c) & al_wrap((65535 << (al_wrap((16 * xav_i3(ins))) & 63)))))) | al_wrap((xav_i2(ins) << (al_wrap((16 * xav_i3(ins))) & 63))))
        ) } else { (if al_truthy(&(xav_a64_csp_frame_tok_p(c))) { sym("fpu") } else { (if al_truthy(&(xav_a64_csp_tc_tok_p(c))) { sym("tcu") } else { (if al_truthy(&(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))) { cons(sym("dp"), tail(fr)) } else { fr }) }) }) }))
    } else if __xar_case_k == sym("fmov-dd") {
        map_put(st, al_wrap((32 + d)), al_at(st, al_wrap((32 + xav_i2(ins)))))
    } else if __xar_case_k == sym("fmov-xd") {
        xav_a64_csp_gset(st, d, al_at(st, al_wrap((32 + xav_i2(ins)))))
    } else if __xar_case_k == sym("fmov-dx") {
        map_put(st, al_wrap((32 + d)), xav_a64_csp_gtok(st, xav_i2(ins), None))
    } else if __xar_case_k == sym("v-dup-gpr") {
        map_put(st, al_wrap((32 + xav_i2(ins))), {
            let c = xav_a64_csp_gtok(st, xav_i3(ins), None);
            if (pairp(c) && al_eq(head(c), sym("k"))) {
                c
            } else if al_truthy(&(xav_a64_csp_frame_tok_p(c))) {
                sym("fpu")
            } else if al_truthy(&(xav_a64_csp_tc_tok_p(c))) {
                sym("tcu")
            } else if al_truthy(&(xav_a64_csp_ptr_src_p(c, al_at(cx, 2), al_at(cx, 6)))) {
                cons(sym("dp"), tail(fr))
            } else {
                fr
            }
        })
    } else if __xar_case_k == sym("bl") || __xar_case_k == sym("blr") {
        let ci = al_map_get_or(al_at(cx, 1), j, vec![8, 8, true]);
        let s3 = xav_a64_csp_step_call(st, j, nth(0, ci), nth(1, ci), nth(2, ci), al_at(cx, 2), al_at(cx, 3), al_map_get_or(al_at(cx, 5), j, HashMap::new()));
        if (al_eq(op, sym("bl")) && al_truthy(&(xav_a64_csp_rt_val_ret_p(xav_i1(ins))))) {
            map_put(s3, 0, sym("gcok"))
        } else {
            s3
        }
    } else if __xar_case_k == sym("stp-pre") {
        xav_a64_csp_step_stp_pre(st, ins)
    } else if __xar_case_k == sym("ldp-post") {
        xav_a64_csp_step_ldp_post(st, ins, j, cx)
    } else if __xar_case_k == sym("add-ext") || __xar_case_k == sym("sub-ext") {
        if (d == 31) {
            map_put(st, 31, xav_a64_csp_tadd_r(xav_a64_csp_gtok(st, xav_i2(ins), true), xav_a64_csp_gtok(st, xav_i3(ins), None), al_eq(op, sym("sub-ext")), sym("unk"), al_at(cx, 6)))
        } else {
            let src = xav_a64_gpr_val_read_mask(ins);
            xav_a64_csp_write_fresh(st, xav_a64_gpr_write_mask(ins), 0, j, src, xav_a64_csp_mask_ptr_p(st, src, 0, al_at(cx, 2), al_at(cx, 6)))
        }
    } else {
        xav_a64_csp_step_mem(st, ins, j, cx)
    }
}

/// State after instruction `ins` at `j` with its checked def anchors applied: each `(token slot . root-p)` writes the token
/// into the slot (the anchor of an identity-class root first drops the name from every older copy).
/// An anchor on a register move or frame reload (xav-a64-csp-copy-src) also names the copied bits: when the source held a fresh word `(i . J)`, every copy of
/// that word takes the value's token (a pass may compute a value into a scratch register and move it to the RA's
/// register later, keeping a copy); when the source holds another AIR value, the move copies that value and the anchor
/// claim is dropped (conservative: the claimed value is then just not held there).
// local
fn xav_a64_csp_step(st: Vec<Val>, ins: Vec<Val>, j: i64, cx: Vec<Val>) -> Vec<Val> {
    let s0 = xav_a64_csp_step_raw(st, ins, j, cx);
    let nm = al_map_get_or(al_at(cx, 4), j, None);
    let s1 = if nm.is_none() {
        s0
    } else {
        xav_list_fold(
            (|s: Vec<Val>, pr| -> Vec<Val> {
                xav_a64_csp_subst_tok(xav_a64_csp_kill(s, tail(tail(pr)), al_at(cx, 6)), head(pr), tail(pr))
            }),
            s0,
            nm
        )
    };
    xav_list_fold(
        (|s: Vec<Val>, d| -> Vec<Val> {
            let sl = head(tail(d));
            let src = xav_a64_csp_copy_src(st, ins, sl);
            let tk = if (al_truthy(&(xav_a64_csp_tag0_p(al_at(s0, sl), al_at(cx, 6)))) &&
                    pairp(head(d)) &&
                    al_truthy(&(member(head(head(d)), vec![sym("v"), sym("w")])))) {
                cons(sym("f0"), tail(head(d)))
            } else {
                head(d)
            };
            if (al_truthy(&(xav_a64_csp_frame_tok_p(al_at(s0, sl)))) ||
                al_truthy(&(xav_a64_csp_tc_tok_p(al_at(s0, sl))))) {
                s
            } else if pairp(xav_a64_csp_tnames(src)) {
                s
            } else if (pairp(src) && al_eq(head(src), sym("i"))) {
                xav_a64_csp_subst_tok(map_put(xav_a64_csp_kill_if(s, tail(head(d)), tail(tail(d)), al_at(cx, 6)), sl, tk), src, tk)
            } else {
                map_put(xav_a64_csp_kill_if(s, tail(head(d)), tail(tail(d)), al_at(cx, 6)), sl, tk)
            }
        }),
        s1,
        al_map_get_or(al_at(cx, 0), j, None)
    )
}

/// `st` with the value name `nm` dropped from every word (a def anchor of `nm` redefines it: older copies hold an older
/// instance's bits, preserving `fxk`/`gcok` GC-safety when the last name of a GC-safe token is dropped).
// local
fn xav_a64_csp_kill(st: Vec<Val>, nm: Val, gcs: HashMap<Val, Val>) -> Vec<Val> {
    let rn = (|x| -> Val {
        if al_truthy(&(xav_a64_csp_tok_has_p(x, nm))) {
            let r = xav_a64_csp_tmk(head(x), xav_list_fold(
                (|a: Vec<Val>, n| -> Vec<Val> {
                    if (n == nm) {
                        a
                    } else {
                        cons(n, a)
                    }
                }),
                None,
                xav_a64_csp_tnames(x)
            ));
            if (!(al_eq(r, sym("unk")))) {
                r
            } else if al_truthy(&(xav_a64_csp_gc_safe_p(x, gcs))) {
                sym("gcok")
            } else {
                sym("unk")
            }
        } else {
            x
        }
    });
    let s1 = xav_a64_csp_st_map_regs(st, 0, rn);
    let m0 = al_at(s1, 64);
    let m1 = al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
        let t2 = rn(t1);
        if al_eq(t2, t1) {
            m
        } else {
            map_put(m, k, t2)
        }
    }), m0, m0);
    if al_eq(m1, m0) {
        s1
    } else {
        map_put(s1, 64, m1)
    }
}

/// `st` with `nm` dropped (xav-a64-csp-kill) when `kill-p` (an anchor of the identity class's root itself; a copy's
/// anchor names the same bits).
// local
fn xav_a64_csp_kill_if(st: Vec<Val>, nm: Val, kill_p: Val, gcs: HashMap<Val, Val>) -> Vec<Val> {
    if al_truthy(&(kill_p)) {
        xav_a64_csp_kill(st, nm, gcs)
    } else {
        st
    }
}

/// `st` with every word holding token `from` set to `to`.
// local
fn xav_a64_csp_subst_tok(st: Vec<Val>, from: Val, to: Val) -> Vec<Val> {
    let rn = (|x| -> Val {
        if (x == from) {
            to
        } else {
            x
        }
    });
    let s1 = xav_a64_csp_st_map_regs(st, 0, rn);
    let m0 = al_at(s1, 64);
    let m1 = al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
        let t2 = rn(t1);
        if al_eq(t2, t1) {
            m
        } else {
            map_put(m, k, t2)
        }
    }), m0, m0);
    if al_eq(m1, m0) {
        s1
    } else {
        map_put(s1, 64, m1)
    }
}

/// Token a copying instruction `ins` copies in state `st`: the source of a register move, or the frame word of an 8-byte
/// load through a frame address (a reload); nil for any other instruction.
// local
fn xav_a64_csp_copy_src(st: Vec<Val>, ins: Vec<Val>, sl: i64) -> Val {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("mov-rr") {
        xav_a64_csp_gtok(st, xav_i2(ins), true)
    } else if __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("fmov-dd") {
        al_at(st, al_wrap((32 + xav_i2(ins))))
    } else if __xar_case_k == sym("fmov-dx") {
        xav_a64_csp_gtok(st, xav_i2(ins), None)
    } else if __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldr-d") {
        let b = xav_a64_csp_gtok(st, xav_i2(ins), true);
        if (pairp(b) && al_eq(head(b), sym("f")) && al_truthy(&(fixnump(xav_i3(ins))))) {
            al_map_get_or(al_at(st, 64), al_wrap((tail(b) + head(tail(xav_a64_csp_load_span(ins))))), al_at(st, 65))
        } else {
            None
        }
    } else if __xar_case_k == sym("ldp-off") {
        let b = xav_a64_csp_gtok(st, xav_i3(ins), true);
        if (pairp(b) && al_eq(head(b), sym("f")) && al_truthy(&(fixnump(xav_i4(ins))))) {
            let lo = al_wrap((tail(b) + head(tail(xav_a64_csp_load_span(ins)))));
            if (sl == xav_i1(ins)) {
                al_map_get_or(al_at(st, 64), lo, al_at(st, 65))
            } else if (sl == xav_i2(ins)) {
                al_map_get_or(al_at(st, 64), al_wrap((lo + 8)), al_at(st, 65))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Leader flags of v[i, n): index 0, every label and every instruction after a branch, return or trap.
// local
fn xav_a64_csp_leaders(v: Vec<Val>, i: i64, n: i64, prev_br: bool, acc: Vec<Val>) -> Vec<Val> {
    if (i >= n) {
        reverse(acc)
    } else {
        let ld = if (i == 0) {
            true
        } else {
            (if al_truthy(&(prev_br)) { prev_br } else { al_eq(head(al_at(v, i)), sym("lbl")) })
        };
        xav_a64_csp_leaders(v, al_wrap((i + 1)), n, xav_a64_csp_br_p(al_at(v, i)), (if al_truthy(&(ld)) { cons(i, acc) } else { acc }))
    }
}

/// Machine CFG of `v`: `(vec starts ends block-of-index succs preds refs)` over the basic blocks starting at the leaders
/// (successors: fallthrough, local branch targets, and for `br` the arm labels of its jump table among the entry's
/// manifests `jl`, xav-a64-csp-br-table); `refs` is the set of every atom an instruction operand or a jump table names
/// (the labels a block without predecessors may still be entered through).
// local
fn xav_a64_csp_cfg(v: Vec<Val>, jl: Val) -> Vec<Val> {
    let n = v.len();
    let sv = apply(vec, xav_a64_csp_leaders(v, 0, n, None, None));
    let nb = sv.len();
    let ev = apply(vec, xav_a64_csp_ends(sv, 1, nb, n, None));
    let bo = xav_a64_csp_range_vec(xav_a64_csp_blk_ranges(sv, ev, al_wrap((nb - 1)), None), n);
    let lm = xav_a64_csp_lbl_map(v, 0, n, HashMap::new());
    let su = apply(vec, xav_a64_csp_succ_list(v, sv, ev, bo, lm, jl, 0, nb, None));
    vec![
        sv,
        ev,
        bo,
        su,
        apply(vec, xav_a64_csp_map_list(xav_a64_csp_preds(su, 0, nb, HashMap::new()), al_wrap((nb - 1)), None, None)),
        xav_a64_csp_atoms(jl, xav_a64_csp_op_atoms(v, 0, n, HashMap::new()))
    ]
}

/// `m` with every atom of the operands of the non-label instructions of v[i, n).
// local
fn xav_a64_csp_op_atoms(v: Vec<Val>, i: i64, n: i64, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (i >= n) {
        m
    } else if al_eq(head(al_at(v, i)), sym("lbl")) {
        xav_a64_csp_op_atoms(v, al_wrap((i + 1)), n, m)
    } else {
        xav_a64_csp_op_atoms(v, al_wrap((i + 1)), n, xav_a64_csp_atoms(tail(al_at(v, i)), m))
    }
}

/// `m` with every string and fixnum atom of the tree `x`.
// local
fn xav_a64_csp_atoms(x: Val, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (stringp(x) || al_truthy(&(fixnump(x)))) {
        map_put(m, x, true)
    } else if pairp(x) {
        xav_a64_csp_atoms(tail(x), xav_a64_csp_atoms(head(x), m))
    } else {
        m
    }
}

/// Block end indices (exclusive): the next leader, `n` for the last block.
// local
fn xav_a64_csp_ends(sv: Vec<Val>, i: i64, nb: i64, n: i64, acc: Vec<Val>) -> Vec<Val> {
    if (i > nb) {
        reverse(acc)
    } else {
        xav_a64_csp_ends(sv, al_wrap((i + 1)), nb, n, cons((if (i < nb) { al_at(sv, i) } else { n }), acc))
    }
}

/// Ascending `(start end bid)` ranges of the blocks 0 .. `b`, onto `acc` (for the block-of-index vector).
// local
fn xav_a64_csp_blk_ranges(sv: Vec<Val>, ev: Vec<Val>, b: i64, acc: Vec<Val>) -> Vec<Val> {
    if (b < 0) {
        acc
    } else {
        xav_a64_csp_blk_ranges(sv, ev, al_wrap((b - 1)), cons(vec![al_at(sv, b), al_at(ev, b), b], acc))
    }
}

/// Successor lists of blocks [b, nb).
// local
fn xav_a64_csp_succ_list(v: Vec<Val>, sv: Vec<Val>, ev: Vec<Val>, bo: Vec<Val>, lm: HashMap<Val, Val>, jl: Val, b: i64, nb: i64, acc: Vec<Val>) -> Vec<Val> {
    if (b >= nb) {
        reverse(acc)
    } else {
        let li = al_at(v, al_wrap((al_at(ev, b) - 1)));
        let tgt = xav_a64_csp_br_tgt(li);
        let ti = (if tgt.is_none() { -1 } else { al_map_get_or(lm, tgt, -1) });
        let s1 = if (al_truthy(&(xav_a64_csp_uncond_p(li))) || (al_wrap((b + 1)) >= nb)) {
            None
        } else {
            vec![al_wrap((b + 1))]
        };
        let s2 = (if (ti >= 0) { cons(al_at(bo, ti), s1) } else { s1 });
        let s3 = if al_eq(head(li), sym("br")) {
            xav_list_fold(
                (|a: Vec<Val>, l| -> Vec<Val> {
                    if lm.contains_key(l) {
                        cons(al_at(bo, lm.get(l)), a)
                    } else {
                        a
                    }
                }),
                s2,
                xav_a64_csp_br_table(v, al_wrap((al_at(ev, b) - 2)), al_at(sv, b), jl)
            )
        } else {
            s2
        };
        xav_a64_csp_succ_list(v, sv, ev, bo, lm, jl, al_wrap((b + 1)), nb, cons(s3, acc))
    }
}

/// Arm labels of the jump table a `br` dispatches through: the table named by the nearest `adr-lbl` of a jump-table
/// label in its block (v[j] back to the block start `s`), every label of every table `jl` when none is found.
// local
fn xav_a64_csp_br_table(v: Vec<Val>, j: i64, s: i64, jl: Val) -> Vec<Val> {
    if (j < s) {
        xav_a64_csp_jt_lbls(jl, None)
    } else if (al_truthy(&(member(head(al_at(v, j)), vec![sym("adr-lbl"), sym("adr-lbl-add")]))) &&
        stringp(xav_i2(al_at(v, j)))) {
        let t1 = xav_list_fold(
            (|acc, tb| -> Val {
                if (acc.is_none() && pairp(tb) && (head(tb) == xav_i2(al_at(v, j)))) {
                    tb
                } else {
                    acc
                }
            }),
            None,
            (if pairp(jl) { jl } else { None })
        );
        if pairp(t1) {
            xav_a64_csp_jt_lbls(tail(t1), None)
        } else {
            xav_a64_csp_jt_lbls(jl, None)
        }
    } else {
        xav_a64_csp_br_table(v, al_wrap((j - 1)), s, jl)
    }
}

/// Predecessor lists (a `bid -> list` map) from the successor lists.
// local
fn xav_a64_csp_preds(su: Vec<Val>, b: i64, nb: i64, pm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (b >= nb) {
        pm
    } else {
        xav_a64_csp_preds(su, al_wrap((b + 1)), nb, xav_list_fold(
            (|p: HashMap<Val, Val>, s| -> HashMap<Val, Val> {
                map_put(p, s, cons(b, al_map_get_or(p, s, None)))
            }),
            pm,
            al_at(su, b)
        ))
    }
}

/// Local labels named by the entry's jump-table manifests (any string inside them).
// local
fn xav_a64_csp_jt_lbls(x: Val, acc: Vec<Val>) -> Vec<Val> {
    if stringp(x) {
        cons(x, acc)
    } else if pairp(x) {
        xav_a64_csp_jt_lbls(tail(x), xav_a64_csp_jt_lbls(head(x), acc))
    } else {
        acc
    }
}

/// Rename alists, in application order, for the CFG edge ending at index `j - 1` (owner `o`) into the start of AIR block
/// `bid` (`ax` = `(vec af fparams-layout owners aliases hot-map machine-vector param-registers tc-params gc-names consts)`): the edge
/// arguments of the owner block's edge to `bid`
/// become the block's parameters when the owner is its terminator or the last of its instructions with code, through a
/// chain of codeless blocks when the owner block reaches `bid` only through them (their code fused away, so the machine
/// edge skips them). When the owner block reaches `bid` by no such path but has a single successor and the edge leaves the
/// owner's range (target owner `tw`), the edge goes to that successor (a pass may own its entry label by another block,
/// such as a shrink-wrapped loop header). From the prologue into the entry block the function parameters' entry
/// registers become the parameters.
// local
fn xav_a64_csp_edge_ren(ax: Vec<Val>, o: Val, bid: i64, tw: Val) -> Vec<Val> {
    let af = al_at(ax, 0);
    if (o.is_none() && (bid == 0)) {
        vec![al_at(ax, 1)]
    } else if o.is_none() {
        let ch = xav_a64_csp_edge_path(ax, 0, bid, 4);
        if al_eq(ch, sym("none")) {
            None
        } else {
            ch
        }
    } else if (!(vecp(o) &&
        (!(al_truthy(&(al_at(o, 3))))) &&
        al_truthy(&({
            let ni = (al_at(al_at(al_at(af, 10), al_at(o, 0)), 6)).len();
            if (!(al_at(o, 0) == bid)) {
                true
            } else {
                if (al_at(o, 1) == ni) {
                    true
                } else {
                    xav_a64_csp_empty_between_p(al_at(ax, 4), al_at(o, 0), al_wrap((al_at(o, 1) + 1)), al_wrap((ni + 1)))
                }
            }
        })))) {
        None
    } else {
        let ch = xav_a64_csp_edge_path(ax, al_at(o, 0), bid, 4);
        let es = al_at(al_at(af, 7), al_at(o, 0));
        let one = (al_eq(ch, sym("none")) && (pairp(es) && (tail(es).is_none() && (!(tw == o)))));
        if (!(al_eq(ch, sym("none")))) {
            ch
        } else if al_truthy(&(one)) {
            let c2 = xav_a64_csp_edge_path(ax, al_at(o, 0), head(head(es)), 4);
            if al_eq(c2, sym("none")) {
                None
            } else {
                c2
            }
        } else {
            xav_a64_csp_pred_edge_ren(ax, al_at(o, 0), bid)
        }
    }
}

/// Rename alists of the AIR path from block `x` to block `bid`: the direct edge, else the shortest path through codeless
/// blocks (breadth first, each block once), or `none`.
// local
fn xav_a64_csp_edge_path(ax: Vec<Val>, x: i64, bid: i64, fuel: i64) -> Val {
    xav_a64_csp_edge_paths(ax, x, bid)
}

/// Breadth-first search of xav-a64-csp-edge-path over the frontier `cur` (next frontier `nxt`, `par` mapping each reached
/// block to `(parent . edge-args)`, `k` blocks visited).
// local
fn xav_a64_csp_edge_bfs(ax: Vec<Val>, bid: i64, cur: Vec<Val>, nxt: Vec<Val>, par: HashMap<Val, Val>, k: i64) -> Val {
    if (cur.is_none() && nxt.is_none()) {
        sym("none")
    } else if cur.is_none() {
        xav_a64_csp_edge_bfs(ax, bid, reverse(nxt), None, par, k)
    } else if (k > 256) {
        sym("none")
    } else {
        let af = al_at(ax, 0);
        let u = head(cur);
        let es = al_at(al_at(af, 7), u);
        let hit = xav_a64_csp_alist(bid, es);
        if pairp(hit) {
            xav_a64_csp_edge_chain(ax, par, u, vec![xav_a64_csp_edges_ren(ax, es, bid)])
        } else {
            let r = xav_list_fold(
                (|acc, e2| -> Val {
                    if (head(acc).contains_key(head(e2)) || (!(al_truthy(&(xav_a64_csp_codeless_p(ax, head(e2), 0)))))) {
                        acc
                    } else {
                        cons(map_put(head(acc), head(e2), cons(u, tail(e2))), cons(head(e2), tail(acc)))
                    }
                }),
                cons(par, nxt),
                es
            );
            xav_a64_csp_edge_bfs(ax, bid, tail(cur), tail(r), head(r), al_wrap((k + 1)))
        }
    }
}

/// True when the hot ranges of block `bid` from position `i` through its terminator hold labels and unconditional
/// branches only (`ax` slot 5: the machine vector): a block whose code a pass threaded or fused away, or whose only code
/// is the jump a threaded branch skips (no data effect lies on the skipped path).
// local
fn xav_a64_csp_codeless_p(ax: Vec<Val>, bid: i64, i: i64) -> bool {
    let ni = (al_at(al_at(al_at(al_at(ax, 0), 10), bid), 6)).len();
    let h = al_map_get_or(al_at(ax, 4), xav_a64_csp_pk(bid, i), None);
    if (i > ni) {
        true
    } else if (pairp(h) && (!(al_truthy(&(xav_a64_csp_lbls_only_p(al_at(ax, 5), nth(0, h), nth(1, h))))))) {
        None
    } else {
        xav_a64_csp_codeless_p(ax, bid, al_wrap((i + 1)))
    }
}

/// True when v[s, e) holds labels and unconditional `b` branches only.
// local
fn xav_a64_csp_lbls_only_p(v: Vec<Val>, s: i64, e: i64) -> bool {
    if (s >= e) {
        true
    } else if (!(al_truthy(&(member(head(al_at(v, s)), vec![sym("lbl"), sym("b")]))))) {
        None
    } else {
        xav_a64_csp_lbls_only_p(v, al_wrap((s + 1)), e)
    }
}

/// Rename alist of the edges `es` into block `bid`: the first edge's, plus the register-specific pairs of every further
/// edge to `bid` (a two-way branch into one block with different arguments: the register holding an argument decides, or
/// a fresh word there, the branchless select of the two, `(sel . 0)`).
// local
fn xav_a64_csp_edges_ren(ax: Vec<Val>, es: Vec<Val>, bid: i64) -> Vec<Val> {
    let ps = al_at(al_at(al_at(al_at(ax, 0), 10), bid), 2);
    let n = xav_a64_csp_edges_to(es, bid, 0);
    let al = head(xav_list_fold(
        (|acc, e| -> Val {
            if (!(head(e) == bid)) {
                acc
            } else if (!al_truthy(&(tail(acc)))) {
                cons(xav_a64_csp_arg_ren(tail(e), ps, head(acc), ax, (n == 1)), true)
            } else {
                cons(xav_a64_csp_arg_ren(tail(e), ps, head(acc), ax, None), true)
            }
        }),
        cons(None, None),
        es
    ));
    if (n > 1) {
        xav_a64_csp_add_sel_pairs(al)
    } else {
        al
    }
}

/// Number of the edges of `es` into block `bid`, plus `k`.
// local
fn xav_a64_csp_edges_to(es: Vec<Val>, bid: i64, k: i64) -> i64 {
    if es.is_none() {
        k
    } else if (head(head(es)) == bid) {
        xav_a64_csp_edges_to(tail(es), bid, al_wrap((k + 1)))
    } else {
        xav_a64_csp_edges_to(tail(es), bid, k)
    }
}

/// Rename chain from the search root to block `u` (parents `par`), followed by the alists `tail`.
// local
fn xav_a64_csp_edge_chain(ax: Vec<Val>, par: HashMap<Val, Val>, u: i64, tail_2: Vec<Val>) -> Vec<Val> {
    let p = al_map_get_or(par, u, cons(-1, None));
    if (head(p) < 0) {
        tail_2
    } else {
        xav_a64_csp_edge_chain(ax, par, head(p), cons(xav_a64_csp_edges_ren(ax, al_at(al_at(al_at(ax, 0), 7), head(p)), u), tail_2))
    }
}

/// `st` renamed by each alist of `chain` in turn (xav-a64-csp-rename).
// local
fn xav_a64_csp_rename_chain(st: Vec<Val>, chain: Vec<Val>, gcs: HashMap<Val, Val>) -> Vec<Val> {
    xav_list_fold(
        (|s1: Vec<Val>, pairs| -> Vec<Val> {
            xav_a64_csp_rename(s1, pairs, gcs)
        }),
        st,
        chain
    )
}

/// `((v . arg) . (v . param))` pairs of edge arguments `as` and block parameters `ps` (variable arguments only, each
/// argument through the alias map, `ax` slot 3), as `(slot . pair)` for a parameter whose entry register the binding
/// records (`ax` slot 6, xav-a64-csp-param-locs): that register takes the parameter's name, and every other copy of the
/// argument too when the edge is the only one from its block into the target (`uniq`; of a two-way branch into one
/// block with different arguments only the register can tell which edge ran); a constant argument (`ax` slot 9) of a
/// GC-safe parameter (slot 8) also matches a register holding any GC-safe word.
// local
fn xav_a64_csp_arg_ren(as_: Val, ps: Vec<Val>, acc: Vec<Val>, ax: Vec<Val>, uniq: bool) -> Vec<Val> {
    if ((!pairp(as_)) || ps.is_none()) {
        acc
    } else {
        xav_a64_csp_arg_ren(tail(as_), tail(ps), if symbolp(head(as_)) {
            {
                let al = al_at(ax, 3);
                let fa = xav_a64_csp_root(al, head(as_).to_string(), 16);
                let tp = xav_a64_csp_root(al, head(head(ps)), 16);
                let sl = al_map_get_or(al_at(ax, 6), head(head(ps)), -1);
                let kw = al_map_get_or(al_at(ax, 9), fa, None);
                let acc0 = if al_truthy(&(fixnump(kw))) {
                    cons(cons(cons(sym("k"), kw), cons(sym("w"), tp)), acc)
                } else {
                    acc
                };
                if ((!(sl == -1)) && (al_at(ax, 8)).contains_key(tp)) {
                    let a1 = cons(
                        cons(sl, cons(cons(sym("c"), al_at(ax, 8)), cons(sym("w"), tp))),
                        cons(
                            cons(sl, cons(cons(sym("v"), fa), cons(sym("v"), tp))),
                            cons(cons(sl, cons(cons(sym("w"), fa), cons(sym("w"), tp))), acc0)
                        )
                    );
                    if al_truthy(&(uniq)) {
                        cons(
                            cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                            cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), a1)
                        )
                    } else {
                        a1
                    }
                } else if (!(sl == -1)) {
                    let a1 = cons(
                        cons(sl, cons(cons(sym("v"), fa), cons(sym("v"), tp))),
                        cons(cons(sl, cons(cons(sym("w"), fa), cons(sym("w"), tp))), acc0)
                    );
                    if al_truthy(&(uniq)) {
                        cons(
                            cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                            cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), a1)
                        )
                    } else {
                        a1
                    }
                } else {
                    cons(
                        cons(cons(sym("v"), fa), cons(sym("v"), tp)),
                        cons(cons(cons(sym("w"), fa), cons(sym("w"), tp)), acc0)
                    )
                }
            }
        } else {
            acc
        }, ax, uniq)
    }
}

/// Entry rename of the function parameters `fparams`: GPR-class parameters arrive in `x0..x7`, `f64`/`f32` ones in
/// `d0..d7` (0..7) and `d16..d23` (8..15, raw-f64-v2 ABI), in order (others stay unbound or on the caller stack).
// local
fn xav_a64_csp_param_ren(ps: Vec<Val>, g: i64, f: i64, acc: Vec<Val>, eqv: HashMap<Val, Val>) -> Vec<Val> {
    if ps.is_none() {
        acc
    } else {
        let ty = tail(head(ps));
        let fp_p = member(ty, vec!["f64", "f32"]);
        let vec_p = (ty == "vec");
        let slot = (if al_truthy(&(vec_p)) { -1 } else { (if al_truthy(&(fp_p)) { (if (f < 8) { al_wrap((32 + f)) } else { (if (f < 16) { al_wrap((40 + f)) } else { -1 }) }) } else { (if (g < 8) { g } else { -1 }) }) });
        xav_a64_csp_param_ren(tail(ps), (if (al_truthy(&(fp_p)) || al_truthy(&(vec_p))) { g } else { al_wrap((g + 1)) }), (if (al_truthy(&(fp_p)) || al_truthy(&(vec_p))) { al_wrap((f + 1)) } else { f }), if (slot >= 0) {
            cons(cons(cons(sym("e"), slot), cons(sym("v"), xav_a64_csp_root(eqv, head(head(ps)), 16))), acc)
        } else {
            acc
        }, eqv)
    }
}

/// Thread-context and Tier-2 stack words `(key . token)` of the overflow parameters `ps`: GPR parameters past the eighth
/// travel in `[x28 + 512 + 8 eidx]` (xav-a64-csp-tc-key); `f64`/`f32` parameters past the sixteenth travel on the caller
/// stack at `[x29 + 16 + 8*(f - 16)]`.
// local
fn xav_a64_csp_param_tc(ps: Vec<Val>, g: i64, f: i64, e: i64, acc: Vec<Val>, eqv: HashMap<Val, Val>) -> Vec<Val> {
    if ps.is_none() {
        acc
    } else {
        let ty = tail(head(ps));
        let fp_p = member(ty, vec!["f64", "f32"]);
        let vec_p = (ty == "vec");
        let fpv = (if al_truthy(&(fp_p)) { fp_p } else { vec_p });
        let over_tc = (if al_truthy(&(fp_p)) { None } else { (if al_truthy(&(vec_p)) { (f >= 8) } else { (g >= 8) }) });
        let tk = cons(sym("v"), xav_a64_csp_root(eqv, head(head(ps)), 16));
        let acc1 = (if (al_truthy(&(fp_p)) && (f >= 16)) { cons(cons(al_wrap((16 + al_wrap((8 * al_wrap((f - 16)))))), tk), acc) } else { (if (al_truthy(&(over_tc)) && (!al_truthy(&(vec_p)))) { cons(cons(xav_a64_csp_tc_key(al_wrap((512 + al_wrap((8 * e))))), tk), acc) } else { acc }) });
        xav_a64_csp_param_tc(tail(ps), (if al_truthy(&(fpv)) { g } else { al_wrap((g + 1)) }), (if al_truthy(&(fpv)) { al_wrap((f + 1)) } else { f }), if al_truthy(&(over_tc)) {
            al_wrap((e + (if al_truthy(&(vec_p)) { 2 } else { 1 })))
        } else {
            e
        }, acc1, eqv)
    }
}

/// The thread-context and caller incoming stack-argument words of frame map `fm` (a frame push or pop starts a new frame,
/// while the thread context and caller Tier-2 stack-argument window `[x29 + 16 ..)` stay).
// local
fn xav_a64_csp_tc_words(fm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    al_map_fold((|m: HashMap<Val, Val>, k: i64, t1| -> HashMap<Val, Val> {
        if ((k >= 1000000) || (k >= 16)) {
            map_put(m, k, t1)
        } else {
            m
        }
    }), HashMap::new(), fm)
}

/// Frame-map key of the thread-context word `[x28 + off]` of the extra-argument area (offsets 512 up to 8704; a call
/// clobbers them), or -1.
// local
fn xav_a64_csp_tc_key(off: i64) -> i64 {
    if ((off >= 512) && (off < 8704) && ((off & 7) == 0)) {
        al_wrap((1000000 + off))
    } else {
        -1
    }
}

/// In-state of machine block `b`: the join of its predecessors' out-states (each renamed on an edge into the AIR block
/// that `b` starts or lies in, xav-a64-csp-edge-ren: a pass may place a block's entry label, such as a shrink-wrapped
/// loop header, inside its range), the entry state for block 0 (its parameter registers already holding the parameters' tokens,
/// so a prologue spill of a parameter stores its token), nil while no predecessor has a state.
// local
fn xav_a64_csp_in_state(b: i64, cfg: Vec<Val>, outs: HashMap<Val, Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>, v: Vec<Val>) -> Val {
    let s = al_at(al_at(cfg, 0), b);
    let e = al_at(al_at(cfg, 1), b);
    let ov = al_at(ax, 2);
    let tw = al_at(ov, s);
    let bid = (if bstart.contains_key(s) { bstart.get(s) } else { (if ((e == al_wrap((s + 1))) && al_eq(head(al_at(v, s)), sym("lbl")) && bstart.contains_key(e)) { bstart.get(e) } else { (if vecp(tw) { al_at(tw, 0) } else { -1 }) }) });
    xav_list_fold(
        (|acc, p| -> Val {
            let o = al_map_get_or(outs, p, None);
            if o.is_none() {
                acc
            } else {
                let o1 = xav_a64_csp_edge_refine(o, v, cfg, p, b, ax, bid);
                let ps = al_at(al_at(cfg, 0), p);
                let pe = al_at(al_at(cfg, 1), p);
                let dup_lbl = (
                    bstart.contains_key(s) &&
                    (
                        (!bstart.contains_key(ps)) &&
                        ((pe == s) && ((pe == al_wrap((ps + 1))) && al_eq(head(al_at(v, ps)), sym("lbl"))))
                    )
                );
                let ch = if ((bid >= 0) && (!al_truthy(&(dup_lbl)))) {
                    xav_a64_csp_edge_ren(ax, xav_a64_csp_edge_owner(cfg, ov, p, 4), bid, tw)
                } else {
                    None
                };
                let r0 = if pairp(ch) {
                    xav_a64_csp_bad_sel_clob(
                        o1,
                        xav_a64_csp_rename_chain(o1, ch, al_at(ax, 8)),
                        v,
                        cfg,
                        p,
                        ch,
                        al_at(ax, 8)
                    )
                } else {
                    o1
                };
                let r = (if (bid >= 0) { xav_a64_csp_edge_mov_sync(r0, v, cfg, p) } else { r0 });
                if acc.is_none() {
                    r
                } else {
                    xav_a64_csp_st_join(acc, r, al_at(ax, 8))
                }
            }
        }),
        if (b == 0) {
            {
                let s0 = xav_a64_csp_rename(xav_a64_csp_st_entry(), al_at(ax, 1), al_at(ax, 8));
                map_put(s0, 64, xav_list_fold(
                    (|m: HashMap<Val, Val>, kt| -> HashMap<Val, Val> {
                        map_put(m, head(kt), tail(kt))
                    }),
                    al_at(s0, 64),
                    al_at(ax, 7)
                ))
            }
        } else {
            None
        },
        al_at(al_at(cfg, 4), b)
    )
}

/// AIR owner of the edge leaving machine block `p`: the owner of its last instruction with one, else (a block of prologue
/// code only, such as a shrink-wrap bridge pushing the frame) the edge owner of its single predecessor (`k` such steps at
/// most), else nil (the prologue).
// local
fn xav_a64_csp_edge_owner(cfg: Vec<Val>, ov: Vec<Val>, p: i64, k: i64) -> Val {
    let o = xav_a64_csp_last_owner(ov, al_wrap((al_at(al_at(cfg, 1), p) - 1)), al_at(al_at(cfg, 0), p));
    let ps = al_at(al_at(cfg, 4), p);
    if vecp(o) {
        o
    } else if ((k > 0) && pairp(ps) && tail(ps).is_none()) {
        xav_a64_csp_edge_owner(cfg, ov, head(ps), al_wrap((k - 1)))
    } else {
        None
    }
}

/// The owner of the last instruction of ov[s, j] with an AIR owner, or nil.
// local
fn xav_a64_csp_last_owner(ov: Vec<Val>, j: i64, s: i64) -> Val {
    if (j < s) {
        None
    } else if vecp(al_at(ov, j)) {
        al_at(ov, j)
    } else {
        xav_a64_csp_last_owner(ov, al_wrap((j - 1)), s)
    }
}

/// Apply a mid-block AIR edge rename from `j - 1` into AIR block `bid` at `j`, clobbering any wrong-operand `csel`.
// local
fn xav_a64_csp_mid_ren(st: Vec<Val>, v: Vec<Val>, j: i64, bid: i64, ax: Vec<Val>) -> Vec<Val> {
    let ch = xav_a64_csp_edge_ren(ax, al_at(al_at(ax, 2), al_wrap((j - 1))), bid, al_at(al_at(ax, 2), j));
    if pairp(ch) {
        xav_a64_csp_bad_sel_clob_ins(
            st,
            xav_a64_csp_rename_chain(st, ch, al_at(ax, 8)),
            al_at(v, al_wrap((j - 1))),
            ch,
            al_at(ax, 8)
        )
    } else {
        st
    }
}

/// Out-state of block `b` from in-state `st` (mid-block AIR block starts renamed from the previous owner, a wrong-operand
/// `csel` before the start clobbered on both arms, including the `csneg` arm that renames after its step).
// local
fn xav_a64_csp_run_blk(v: Vec<Val>, j: i64, e: i64, st: Vec<Val>, cx: Vec<Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>, s: i64) -> Vec<Val> {
    if (j >= e) {
        st
    } else {
        let bid = (if (j > s) { al_map_get_or(bstart, j, -1) } else { -1 });
        let ins = al_at(v, j);
        if ((bid >= 0) && al_eq(head(ins), sym("csneg"))) {
            let st1 = xav_a64_csp_step(st, ins, j, cx);
            let ch = xav_a64_csp_edge_ren(ax, al_at(al_at(ax, 2), al_wrap((j - 1))), bid, al_at(al_at(ax, 2), j));
            let st2 = xav_a64_csp_rename_chain(st1, ch, al_at(ax, 8));
            let st3 = if pairp(ch) {
                xav_a64_csp_bad_sel_clob_ins(st1, st2, al_at(v, al_wrap((j - 1))), ch, al_at(ax, 8))
            } else {
                st2
            };
            xav_a64_csp_run_blk(v, al_wrap((j + 1)), e, st3, cx, ax, bstart, s)
        } else {
            let st1 = (if (bid >= 0) { xav_a64_csp_mid_ren(st, v, j, bid, ax) } else { st });
            xav_a64_csp_run_blk(v, al_wrap((j + 1)), e, xav_a64_csp_step(st1, ins, j, cx), cx, ax, bstart, s)
        }
    }
}

/// Sweep budget of the token fixpoint: far above the loop nesting depth plus the lattice height that bound the sweeps
/// of a monotone run.
// local
fn xav_a64_csp_fix_sweeps() -> i64 {
    4096
}

/// Worklist fixpoint of block in/out states: `(vec ins outs)` (vectors over the blocks), nil when it needs more than
/// `fuel` sweeps; blocks without a reaching predecessor get the unknown state (handler and address-taken entries) once
/// the worklist drains. The states live in `bid -> state` maps and the pending blocks in a set swept in block order
/// (the emission order, close to a reverse postorder), so each step costs no copy of the block table.
// local
fn xav_a64_csp_fix(v: Vec<Val>, cfg: Vec<Val>, cx: Vec<Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>, wl: Vec<Val>, ins: HashMap<Val, Val>, outs: HashMap<Val, Val>, fuel: i64) -> Val {
    let nb = (al_at(cfg, 0)).len();
    xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, xav_a64_csp_set_of(wl), 0, ins, outs, fuel, nb, 0)
}

/// Set of the elements of `xs`.
// local
fn xav_a64_csp_set_of(xs: Vec<Val>) -> HashMap<Val, Val> {
    xav_list_fold(
        (|m: HashMap<Val, Val>, x| -> HashMap<Val, Val> {
            map_put(m, x, true)
        }),
        HashMap::new(),
        xs
    )
}

/// First pending block of `pend` in [b, nb), or -1.
// local
fn xav_a64_csp_next_pend(pend: HashMap<Val, Val>, b: i64, nb: i64) -> i64 {
    if (b >= nb) {
        -1
    } else if pend.contains_key(b) {
        b
    } else {
        xav_a64_csp_next_pend(pend, al_wrap((b + 1)), nb)
    }
}

/// Sweep loop of xav-a64-csp-fix from block `c` over the pending set `pend`; `u0` is the first block that may still
/// lack an in-state, `fuel` the sweeps left.
// local
fn xav_a64_csp_fix_run(v: Vec<Val>, cfg: Vec<Val>, cx: Vec<Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>, pend: HashMap<Val, Val>, c: i64, ins: HashMap<Val, Val>, outs: HashMap<Val, Val>, fuel: i64, nb: i64, u0: i64) -> Val {
    let b = (if (pend.len() == 0) { -1 } else { xav_a64_csp_next_pend(pend, c, nb) });
    if (fuel <= 0) {
        None
    } else if ((b < 0) && (pend.len() > 0)) {
        xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, pend, 0, ins, outs, al_wrap((fuel - 1)), nb, u0)
    } else if (b < 0) {
        let u = xav_a64_csp_first_null(ins, u0, nb, v, cfg);
        if (u < 0) {
            vec![
                apply(vec, xav_a64_csp_map_list(ins, al_wrap((nb - 1)), None, None)),
                apply(vec, xav_a64_csp_map_list(outs, al_wrap((nb - 1)), None, None))
            ]
        } else {
            xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, map_put(HashMap::new(), u, true), u, map_put(ins, u, xav_a64_csp_st_unknown()), outs, fuel, nb, al_wrap((u + 1)))
        }
    } else {
        let rest = map_del(pend, b);
        let in0 = if ((b > 0) && (al_at(al_at(cfg, 4), b)).is_none()) {
            al_map_get_or(ins, b, None)
        } else {
            xav_a64_csp_in_state(b, cfg, outs, ax, bstart, v)
        };
        if in0.is_none() {
            xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, rest, b, ins, outs, fuel, nb, u0)
        } else {
            let o1 = xav_a64_csp_run_blk(v, al_at(al_at(cfg, 0), b), al_at(al_at(cfg, 1), b), in0, cx, ax, bstart, al_at(al_at(cfg, 0), b));
            let o0 = al_map_get_or(outs, b, None);
            let o = (if o0.is_none() { o1 } else { xav_a64_csp_st_join(o0, o1, al_at(ax, 8)) });
            if ((!o0.is_none()) && al_truthy(&(xav_a64_csp_st_eq_p(o, o0)))) {
                xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, rest, b, map_put(ins, b, in0), outs, fuel, nb, u0)
            } else {
                xav_a64_csp_fix_run(v, cfg, cx, ax, bstart, xav_list_fold(
                    (|m: HashMap<Val, Val>, s| -> HashMap<Val, Val> {
                        map_put(m, s, true)
                    }),
                    rest,
                    al_at(al_at(cfg, 3), b)
                ), b, map_put(ins, b, in0), map_put(outs, b, o), fuel, nb, u0)
            }
        }
    }
}

/// First block in [i, nb) of `ins` without an in-state that may still be entered (it begins with a label some operand or
/// jump table names), or -1: a block nothing reaches (code a pass left behind an unconditional branch) gets no state
/// and is never checked, since it never runs.
// local
fn xav_a64_csp_first_null(ins: HashMap<Val, Val>, i: i64, nb: i64, v: Vec<Val>, cfg: Vec<Val>) -> i64 {
    if (i >= nb) {
        -1
    } else if ((!ins.contains_key(i)) &&
        (al_at(al_at(cfg, 4), i)).is_none() &&
        al_truthy(&({
            let l0 = al_at(v, al_at(al_at(cfg, 0), i));
            (
                al_eq(head(l0), sym("lbl")) &&
                (stringp(xav_i1(l0)) && (al_at(cfg, 5)).contains_key(xav_i1(l0)))
            )
        }))) {
        i
    } else {
        xav_a64_csp_first_null(ins, al_wrap((i + 1)), nb, v, cfg)
    }
}

/// Slot of a register location name ("x3" -> 3, "d5" -> 37), or -1.
// local
fn xav_a64_csp_loc_slot(s: String) -> i64 {
    let rg = xav_a64_csp_reg(s);
    if rg.is_none() {
        -1
    } else if (head(rg) == "x") {
        if (tail(rg) < 31) {
            tail(rg)
        } else {
            -1
        }
    } else {
        al_wrap((32 + tail(rg)))
    }
}

/// `(kind . num)` of a register name ("x3" -> (x . 3), "d16" -> (d . 16)), or nil.
// local
fn xav_a64_csp_reg(s: String) -> Val {
    if (s.len() < 2) {
        None
    } else {
        let k = (&s[0..1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let ds = (&s[1..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        if (((k == "x") || (k == "d")) && (ds.len() <= 2) && al_truthy(&(xav_a64_csp_digits_p(ds, 0)))) {
            cons(k, (ds as i64))
        } else {
            None
        }
    }
}

/// True when `s` from `i` holds only decimal digits.
// local
fn xav_a64_csp_digits_p(s: String, i: i64) -> bool {
    if (i >= s.len()) {
        true
    } else if ((al_at(s, i) >= 48) && (al_at(s, i) <= 57)) {
        xav_a64_csp_digits_p(s, al_wrap((i + 1)))
    } else {
        None
    }
}

/// Diagnostic for a store outside every prologue region at `i` (frame span `fs`, count `nn`) whose bytes touch the count
/// header or the GC footprint, or nil: no store writes the header; a footprint store is an aligned 8-byte X store whose
/// every footprint word receives nil, a `val` token or a value of unknown provenance, never a raw AIR value, a frame
/// address or a clobbered register.
// local
fn xav_a64_csp_body_store_err(st: Vec<Val>, ins: Vec<Val>, i: i64, nn: i64, fs: Val, vt: Val, vr: HashMap<Val, Val>) -> Option<String> {
    let op = head(ins);
    if ((head(fs) < 0) && (tail(fs) > -8)) {
        concat("@", i.to_string(), ": store to the count header [x29 - 8] outside the prologue")
    } else if (!((nn > 0) && (head(fs) < -8) && (tail(fs) > al_wrap((-8 * al_wrap((nn + 1))))))) {
        None
    } else if (!(al_truthy(&(xav_a64_csp_xstore_p(op))) && ((al_wrap((0 - head(fs))) & 7) == 0))) {
        concat("@", i.to_string(), ": ", op.to_string(), " writes a raw, partial or misaligned word into the GC slot footprint")
    } else {
        let bad = xav_list_fold(
            (|acc: Val, w| -> Val {
                if ((!acc.is_none()) || (!(al_truthy(&(xav_a64_csp_in_fp_p(head(w), nn)))))) {
                    acc
                } else {
                    xav_a64_csp_gc_word_bad(tail(w), vt, vr)
                }
            }),
            None,
            xav_a64_csp_xstore_words(st, ins, head(fs))
        );
        if bad.is_none() {
            None
        } else {
            concat("@", i.to_string(), ": ", op.to_string(), " stores ", bad, " into a GC slot")
        }
    }
}

/// `(off . token)` words an aligned X store `ins` of span start `lo` writes.
// local
fn xav_a64_csp_xstore_words(st: Vec<Val>, ins: Vec<Val>, lo: i64) -> Vec<Val> {
    if al_eq(head(ins), sym("stp-off")) {
        vec![
            cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None)),
            cons(al_wrap((lo + 8)), xav_a64_csp_gtok(st, xav_i2(ins), None))
        ]
    } else {
        vec![cons(lo, xav_a64_csp_gtok(st, xav_i1(ins), None))]
    }
}

/// Description of a token no GC slot may hold, or nil. A GC slot word is nil or a fixnum constant (low 3 bits clear),
/// the token of a `val` value (strong or weak, by its identity class, xav-a64-csp-val-roots), or a `b1` value (0, or 1,
/// whose tag-1 word points into page 0, outside every heap, so the collector skips it); any other token (a raw `i64`,
/// `ptr`, `f64` or vector value, a frame address, a fresh or unknown word, an entry or clobbered register, a raw
/// constant) is rejected. An AIR-free dump (`vt` nil) has no value tokens: only constants, frame addresses and
/// clobbered registers are judged.
// local
fn xav_a64_csp_gc_word_bad(x: Val, vt: Val, vr: HashMap<Val, Val>) -> Option<String> {
    let ty = if (pairp(xav_a64_csp_tnames(x)) && mapp(vt)) {
        al_map_get_or(vt, head(xav_a64_csp_tnames(x)), "?")
    } else {
        ""
    };
    if al_truthy(&(xav_a64_csp_frame_tok_p(x))) {
        "a frame address"
    } else if al_eq(x, sym("clob")) {
        "a clobbered register"
    } else if (al_eq(x, sym("gcok")) ||
        al_eq(x, sym("fxk")) ||
        al_eq(x, sym("tag0")) ||
        al_eq(x, sym("eroot"))) {
        None
    } else if (pairp(x) && al_eq(head(x), sym("f0"))) {
        None
    } else if (pairp(x) && al_eq(head(x), sym("e")) && (tail(x) >= 19) && (tail(x) <= 22)) {
        None
    } else if (pairp(x) && al_eq(head(x), sym("csel"))) {
        al_or(xav_a64_csp_gc_word_bad(nth(1, x), vt, vr), || xav_a64_csp_gc_word_bad(nth(2, x), vt, vr))
    } else if (pairp(x) && al_eq(head(x), sym("k"))) {
        if ((tail(x) == 7) || (tail(x) == 15) || ((tail(x) & 7) == 0)) {
            None
        } else {
            concat("the raw constant ", tail(x).to_string())
        }
    } else if (!mapp(vt)) {
        None
    } else if pairp(xav_a64_csp_tnames(x)) {
        if al_truthy(&(xav_list_fold(
            (|acc: bool, nm| -> bool {
                if al_truthy(&(acc)) {
                    acc
                } else {
                    al_or(member(al_map_get_or(vt, nm, "?"), vec!["val", "b1"]), || vr.contains_key(nm))
                }
            }),
            None,
            xav_a64_csp_tnames(x)
        ))) {
            None
        } else {
            concat("the raw ", ty, " value ", head(xav_a64_csp_tnames(x)))
        }
    } else {
        concat("a word of unproven type ", x.to_string())
    }
}

/// True when a register of `regs` or a frame word of `st` admitted by `ok-w` holds a token naming `name`.
// local
fn xav_a64_csp_held_p(st: Vec<Val>, name: String, regs: Vec<Val>, ok_w: impl Fn(i64) -> bool) -> bool {
    al_or(
        xav_list_fold(
            (|acc: bool, r| -> bool {
                (if al_truthy(&(acc)) { acc } else { xav_a64_csp_tok_has_p(al_at(st, r), name) })
            }),
            None,
            regs
        ),
        || al_map_fold((|acc: bool, k: i64, t1| -> bool {
            if al_truthy(&(acc)) {
                acc
            } else {
                (if al_truthy(&(xav_a64_csp_tok_has_p(t1, name))) { ok_w(k) } else { None })
            }
        }), None, al_at(st, 64))
    )
}

/// Register slot lists of xav-a64-csp-held-p: every slot, the root registers, the raw callee-saved ones.
// local
fn xav_a64_csp_all_slots(r: i64, acc: Vec<Val>) -> Vec<Val> {
    if (r < 0) {
        acc
    } else {
        xav_a64_csp_all_slots(al_wrap((r - 1)), (if (r == 31) { acc } else { cons(r, acc) }))
    }
}

/// A-CSP-2/3: diagnostic for the values `L(c)` (`(name . type)`) at a safepoint call `j` (pre-state `st`), or nil: no
/// `ptr` or vector is live across it (P1); every `val` of `L(c)` that some location holds by name is held in a root
/// register `x19..x22` or a counted GC slot (never only in a raw callee-saved register, a raw slot or a caller-saved
/// register). The call's token semantics then make every other copy, and every GC-relevant word of unknown name outside
/// the roots (`gcok`), stale, so no later instruction may read them (xav-a64-csp-stale).
// local
fn xav_a64_csp_r1_err(st: Vec<Val>, j: i64, lc: Vec<Val>, nn: i64, pl: HashMap<Val, Val>, gcs: HashMap<Val, Val>, fp: HashMap<Val, Val>) -> Option<String> {
    al_or(
        xav_list_fold(
            (|acc: Val, nt| -> Val {
                let sl = al_map_get_or(pl, head(nt), -1);
                if (!acc.is_none()) {
                    acc
                } else if al_truthy(&(member(tail(nt), vec!["ptr", "vec"]))) {
                    concat("@", j.to_string(), ": ", tail(nt), " value ", head(nt), " is live across a cold safepoint")
                } else if ((tail(nt) == "val") &&
                    (al_truthy(&(xav_a64_csp_held_p(st, head(nt), xav_a64_csp_all_slots(63, None), (|k: i64| -> bool {
                            true
                        })))) ||
                        (fp.contains_key(head(nt)) &&
                            (sl >= 19) &&
                            (sl <= 22) &&
                            (!(al_truthy(&(xav_a64_csp_gc_safe_p(al_at(st, sl), gcs))))))) &&
                    (!(al_truthy(&(xav_a64_csp_held_p(st, head(nt), vec![19, 20, 21, 22], (|k: i64| -> bool {
                        xav_a64_csp_in_fp_p(k, nn)
                    }))))))) {
                    concat("@", j.to_string(), ": val ", head(nt), " live across a cold safepoint is in no root register or GC slot")
                } else {
                    None
                }
            }),
            None,
            lc
        ),
        || None
    )
}

/// A-CSP-5: diagnostic for a value of `names` whose token no register or frame word holds at `j`, or nil.
// local
fn xav_a64_csp_avail_err(st: Vec<Val>, j: i64, names: Vec<Val>) -> Option<String> {
    xav_list_fold(
        (|acc: Val, nm| -> Val {
            if (!acc.is_none()) {
                acc
            } else if al_truthy(&(xav_a64_csp_held_p(st, nm, xav_a64_csp_all_slots(63, None), (|k: i64| -> bool {
                true
            })))) {
                None
            } else {
                concat("@", j.to_string(), ": AIR value ", nm, " used after a cold safepoint is no longer held anywhere (missing or wrong", " reload)")
            }
        }),
        None,
        names
    )
}

/// Address-index mask of a frame store `ins` (the stored registers themselves may hold anything: a store of a clobbered
/// register into the frame is caught where its word is used, the GC footprint rejecting it outright).
// local
fn xav_a64_csp_store_src_mask(ins: Vec<Val>) -> i64 {
    let d = xav_a64_dyn_index(ins);
    if (al_truthy(&(fixnump(d))) && (d >= 0) && (d < 31)) {
        xav_bit(d)
    } else {
        0
    }
}

/// Diagnostic for a read of a clobbered or stale register by `ins` at `j` (pre-state `st`), or nil: a value source of a
/// computation, compare, branch or call, an address base, or the stored register of any store outside the x29 frame
/// (only a frame store's token travels into a word the checks follow). A push through `sp` of a clobbered scratch
/// register (the Typed Alien-S `l.cas` lowering) is exempt only in an AIR-free dump (`air-p` nil).
// local
fn xav_a64_csp_clob_read_err(st: Vec<Val>, ins: Vec<Val>, j: i64, air_p: bool, v: Vec<Val>) -> Option<String> {
    let ss = xav_a64_csp_store_span(ins);
    let frame_p = (
        pairp(ss) &&
        (
            pairp(xav_a64_csp_gtok(st, head(ss), true)) &&
            al_eq(head(xav_a64_csp_gtok(st, head(ss), true)), sym("f"))
        )
    );
    let gm0 = (xav_a64_csp_gpr_reads(ins) | (if al_eq(head(ins), sym("ret")) { (xav_bit(30) | al_wrap((127 << 19))) } else { 0 }));
    let gm = (if al_truthy(&(frame_p)) { (xav_a64_csp_store_src_mask(ins) | (if (head(ss) < 31) { xav_bit(head(ss)) } else { 0 })) } else { (if ((!al_truthy(&(air_p))) && al_truthy(&(xav_a64_csp_sp_push_p(ins)))) { 0 } else { (if al_truthy(&(xav_a64_csp_far_x16_save_p(v, j))) { 0 } else { gm0 }) }) });
    let fm = (if al_truthy(&(frame_p)) { 0 } else { xav_a64_csp_fp_reads(ins) });
    let g = xav_a64_csp_first_clob(st, gm, 0, 31, 0);
    let f = xav_a64_csp_first_clob(st, fm, 0, 32, 32);
    if (g >= 0) {
        concat("@", j.to_string(), ": x", g.to_string(), " read after a call clobbered it (live across the call or a label)")
    } else if (f >= 0) {
        concat("@", j.to_string(), ": d", f.to_string(), " read after a call clobbered it")
    } else if (xav_a64_csp_first_stale(st, gm, 0, 31, 0) >= 0) {
        concat("@", j.to_string(), ": x", (xav_a64_csp_first_stale(st, gm, 0, 31, 0)).to_string(), " read after a safepoint left it stale (a GC word outside the roots)")
    } else if (xav_a64_csp_first_stale(st, fm, 0, 32, 32) >= 0) {
        concat("@", j.to_string(), ": d", (xav_a64_csp_first_stale(st, fm, 0, 32, 32)).to_string(), " read after a safepoint left it stale (a GC word outside the roots)")
    } else {
        None
    }
}

/// True for an X store or pair store through `sp` (a register push below the frame, as the Typed Alien-S `l.cas`
/// lowering saves its scratch registers): the pushed registers' values travel into the stack, not into a computation.
// local
fn xav_a64_csp_sp_push_p(ins: Vec<Val>) -> bool {
    let __xar_case_k = head(ins);
    if __xar_case_k == sym("stp-pre") || __xar_case_k == sym("stp-off") {
        (xav_i3(ins) == 31)
    } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("str-pre") {
        (xav_i2(ins) == 31)
    } else {
        None
    }
}

/// First register `r < lim` of mask `m` whose slot `base + r` is stale (a GC word a safepoint left outside the roots),
/// or -1.
// local
fn xav_a64_csp_first_stale(st: Vec<Val>, m: i64, r: i64, lim: i64, base: i64) -> i64 {
    if ((r >= lim) || (m == 0)) {
        -1
    } else if ((!((m & xav_bit(r)) == 0)) && al_eq(al_at(st, al_wrap((base + r))), sym("stale"))) {
        r
    } else {
        xav_a64_csp_first_stale(st, m, al_wrap((r + 1)), lim, base)
    }
}

/// First register `r < lim` of mask `m` whose slot `base + r` is clobbered, or -1.
// local
fn xav_a64_csp_first_clob(st: Vec<Val>, m: i64, r: i64, lim: i64, base: i64) -> i64 {
    if ((r >= lim) || (m == 0)) {
        -1
    } else if ((!((m & xav_bit(r)) == 0)) && al_eq(al_at(st, al_wrap((base + r))), sym("clob"))) {
        r
    } else {
        xav_a64_csp_first_clob(st, m, al_wrap((r + 1)), lim, base)
    }
}

/// Diagnostic for instruction `ins` at `j` in pre-state `st`, or nil (`k` = `(vec nn pro-map v vt watch gc-names)`, `vt`
/// nil for an AIR-free dump): clobbered reads, stores through an unknown x29-derived address, prologue and body
/// footprint stores, loads of a frame word below x29 that no path to the load wrote (GC or raw slot), and the root and
/// availability watches of the safepoint calls.
// local
fn xav_a64_csp_ins_err(st: Vec<Val>, ins: Vec<Val>, j: i64, k: Vec<Val>) -> Option<String> {
    let nn = al_at(k, 0);
    let ss = xav_a64_csp_store_span(ins);
    let bt = (if pairp(ss) { xav_a64_csp_gtok(st, head(ss), true) } else { None });
    let fs = if (pairp(bt) && al_eq(head(bt), sym("f"))) {
        cons(al_wrap((tail(bt) + head(tail(ss)))), al_wrap((tail(bt) + tail(tail(ss)))))
    } else {
        None
    };
    let ls = (if pairp(ss) { None } else { xav_a64_csp_load_span(ins) });
    let lt = (if pairp(ls) { xav_a64_csp_gtok(st, head(ls), true) } else { None });
    let lw = if (pairp(lt) && al_eq(head(lt), sym("f"))) {
        al_wrap((tail(lt) + head(tail(ls))))
    } else {
        None
    };
    let pro = al_at(al_at(k, 1), j);
    al_or(
        xav_a64_csp_clob_read_err(st, ins, j, (!(al_at(k, 3)).is_none()), al_at(k, 2)),
        || al_or(
            xav_a64_csp_dyn_addr_err(st, ins, j),
            || al_or(
                xav_a64_csp_pp_err(st, ins, j, nn),
                || al_or(
                    (if (al_eq(bt, sym("fpu")) && (!(al_truthy(&(xav_a64_csp_far_x16_save_p(al_at(k, 2), j)))))) { concat("@", j.to_string(), ": store through an x29-derived register of unknown offset") } else { (if (al_eq(lt, sym("fpu")) && (!(al_truthy(&(xav_a64_csp_far_x16_reload_p(al_at(k, 2), j)))))) { concat("@", j.to_string(), ": load through an x29-derived register of unknown offset") } else { (if al_eq(lt, sym("tcu")) { concat("@", j.to_string(), ": load through a thread-context register of unknown offset") } else { (if (pairp(fs) && (pro >= 0)) { xav_a64_csp_pro_store_err(al_at(k, 2), pro, j, nn, fs) } else { (if pairp(fs) { xav_a64_csp_body_store_err(st, ins, j, nn, fs, al_at(k, 3), al_at(k, 5)) } else { (if (al_truthy(&(fixnump(lw))) &&
                        (lw < 0) &&
                        al_eq(al_map_get_or(al_at(st, 64), lw, al_at(st, 65)), sym("undef"))) { concat("@", j.to_string(), ": load of ", (if al_truthy(&(xav_a64_csp_in_fp_p(lw, nn))) { "a GC" } else { "a raw" }), " frame slot [x29 - ", (al_wrap((0 - lw))).to_string(), "] that no store on some path to it writes") } else { None }) }) }) }) }) }),
                    || xav_list_fold(
                        (|acc: Val, w| -> Val {
                            if (!acc.is_none()) {
                                acc
                            } else if al_eq(head(w), sym("r1")) {
                                xav_a64_csp_r1_err(st, j, tail(w), nn, al_at(k, 6), al_at(k, 5), al_at(k, 7))
                            } else {
                                xav_a64_csp_avail_err(st, j, tail(w))
                            }
                        }),
                        None,
                        al_map_get_or(al_at(k, 4), j, None)
                    )
                )
            )
        )
    )
}

/// Check pass over blocks [b, nb) from their fixpoint in-states: the first diagnostic, or nil; records the x29 frame
/// span of every store and load on `spans` (`j -> (lo . hi)` / `j -> (lo . w)`).
// local
fn xav_a64_csp_check_blks(v: Vec<Val>, cfg: Vec<Val>, ins_v: Vec<Val>, cx: Vec<Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>, k: Vec<Val>, b: i64, nb: i64) -> Option<String> {
    if (b >= nb) {
        None
    } else {
        let st = al_at(ins_v, b);
        if st.is_none() {
            xav_a64_csp_check_blks(v, cfg, ins_v, cx, ax, bstart, k, al_wrap((b + 1)), nb)
        } else {
            let e = xav_a64_csp_check_run(v, al_at(al_at(cfg, 0), b), al_at(al_at(cfg, 1), b), st, cx, ax, bstart, k, al_at(al_at(cfg, 0), b));
            if (!e.is_none()) {
                e
            } else {
                xav_a64_csp_check_blks(v, cfg, ins_v, cx, ax, bstart, k, al_wrap((b + 1)), nb)
            }
        }
    }
}

/// xav-a64-csp-check-blks over one block's instructions v[j, e) (block start `s`): each instruction's pre-state checks,
/// then the post-instruction availability watches of xav-a64-csp-watches on its post-state.
// local
fn xav_a64_csp_check_run(v: Vec<Val>, j: i64, e: i64, st: Vec<Val>, cx: Vec<Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>, k: Vec<Val>, s: i64) -> Option<String> {
    if (j >= e) {
        None
    } else {
        let bid = (if (j > s) { al_map_get_or(bstart, j, -1) } else { -1 });
        let st1 = (if (bid >= 0) { xav_a64_csp_mid_ren(st, v, j, bid, ax) } else { st });
        let err = xav_a64_csp_ins_err(st1, al_at(v, j), j, k);
        let st2 = (if err.is_none() { xav_a64_csp_step(st1, al_at(v, j), j, cx) } else { st1 });
        let pw = (if err.is_none() { al_map_get_or(al_at(k, 4), al_wrap((-2 - j)), None) } else { None });
        let err2 = if pw.is_none() {
            None
        } else {
            xav_list_fold(
                (|acc: Val, w| -> Val {
                    if acc.is_none() {
                        xav_a64_csp_avail_err(st2, j, tail(w))
                    } else {
                        acc
                    }
                }),
                None,
                pw
            )
        };
        if (!err.is_none()) {
            err
        } else if (!err2.is_none()) {
            err2
        } else {
            xav_a64_csp_check_run(v, al_wrap((j + 1)), e, st2, cx, ax, bstart, k, s)
        }
    }
}

/// Straight-line x29 span vectors of `v`: `(vec stores loads)` with `stores[j] = (lo . hi)` and `loads[j] = (lo . w)`
/// for frame accesses through x29 or an adjacent x29-derived address register (xav-a64-csp-xb-step, reset at labels).
// local
fn xav_a64_csp_spans(v: Vec<Val>, j: i64, n: i64, xb: Val, kb: Val, sa: Vec<Val>, la: Vec<Val>) -> Vec<Val> {
    if (j >= n) {
        vec![apply(vec, reverse(sa)), apply(vec, reverse(la))]
    } else {
        let ins = al_at(v, j);
        let fs = xav_a64_csp_fspan(ins, xb);
        let ls = xav_a64_csp_load_span(ins);
        let lb = (if pairp(ls) { xav_a64_csp_fb(head(ls), xb) } else { None });
        let lsp = if al_truthy(&(fixnump(lb))) {
            cons(al_wrap((lb + head(tail(ls)))), tail(tail(ls)))
        } else {
            None
        };
        let lbl_p = al_eq(head(ins), sym("lbl"));
        xav_a64_csp_spans(v, al_wrap((j + 1)), n, (if al_truthy(&(lbl_p)) { None } else { xav_a64_csp_xb_step(ins, xb, kb) }), (if al_truthy(&(lbl_p)) { None } else { xav_a64_csp_kb_step(ins, kb) }), cons((if pairp(fs) { fs } else { None }), sa), cons(lsp, la))
    }
}

/// True for a multi-value receiver label or branch (`.Lmvsng_`, `.Lmvdon_`, `.Lmv8n_`), which a site scan walks across.
// local
fn xav_a64_csp_mv_cut_p(ins: Vec<Val>) -> bool {
    let l = (if al_eq(head(ins), sym("lbl")) { xav_i1(ins) } else { xav_a64_csp_br_tgt(ins) });
    if stringp(l) {
        al_or(
            xav_str_starts_with_p(l, ".Lmvsng_"),
            || al_or(xav_str_starts_with_p(l, ".Lmvdon_"), || xav_str_starts_with_p(l, ".Lmv8n_"))
        )
    } else {
        None
    }
}

/// True for an instruction that ends a site scan: a cut other than a multi-value receiver label or branch, or an
/// epilogue callee-saved restore `(ldp-off 20 19 29 -3)`.
// local
fn xav_a64_csp_site_cut_p(ins: Vec<Val>) -> bool {
    al_or(
        if al_truthy(&(xav_a64_csp_cut_p(ins))) {
            (!al_truthy(&(xav_a64_csp_mv_cut_p(ins))))
        } else {
            None
        },
        || (ins == vec![sym("ldp-off"), 20, 19, 29, -3])
    )
}

/// True for a caller-saved register a cold-safepoint plan may hold (`x0..x15`, `d0..d7`, `d16..d31`).
// local
fn xav_a64_csp_cs_reg_p(rg: Val) -> bool {
    if pairp(rg) {
        if al_truthy(&(fixnump(tail(rg)))) {
            if (tail(rg) >= 0) {
                if (head(rg) == "x") {
                    (tail(rg) <= 15)
                } else {
                    ((tail(rg) <= 31) && ((tail(rg) <= 7) || (tail(rg) >= 16)))
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// `(rg off)` entries of the 8-byte caller-saved register frame access at `j` (`ld-p`: loads, else stores), from the
/// span vectors `sp`.
// local
fn xav_a64_csp_acc_ents(v: Vec<Val>, sp: Vec<Val>, j: i64, ld_p: bool) -> Vec<Val> {
    let ins = al_at(v, j);
    let op = head(ins);
    let s = (if al_truthy(&(ld_p)) { al_at(al_at(sp, 1), j) } else { al_at(al_at(sp, 0), j) });
    let lo = (if pairp(s) { head(s) } else { 0 });
    let raw = (if (!pairp(s)) { None } else { (if al_truthy(&(member(
        op,
        if al_truthy(&(ld_p)) {
            vec![sym("ldur-x"), sym("ldr-x")]
        } else {
            vec![sym("stur-x"), sym("str-x")]
        }
    ))) { vec![vec![cons("x", xav_i1(ins)), lo]] } else { (if al_truthy(&(member(
        op,
        if al_truthy(&(ld_p)) {
            vec![sym("ldur-d"), sym("ldr-d")]
        } else {
            vec![sym("stur-d"), sym("str-d")]
        }
    ))) { vec![vec![cons("d", xav_i1(ins)), lo]] } else { (if al_eq(op, (if al_truthy(&(ld_p)) { sym("ldp-off") } else { sym("stp-off") })) { vec![vec![cons("x", xav_i1(ins)), lo], vec![cons("x", xav_i2(ins)), al_wrap((lo + 8))]] } else { (if al_eq(op, (if al_truthy(&(ld_p)) { sym("ldp-d-off") } else { sym("stp-d-off") })) { vec![vec![cons("d", xav_i1(ins)), lo], vec![cons("d", xav_i2(ins)), al_wrap((lo + 8))]] } else { None }) }) }) }) });
    xav_list_fold(
        (|acc: Vec<Val>, e| -> Vec<Val> {
            if al_truthy(&(xav_a64_csp_cs_reg_p(nth(0, e)))) {
                cons(e, acc)
            } else {
                acc
            }
        }),
        None,
        raw
    )
}

/// First index of the run containing `k` (just after the previous site cut).
// local
fn xav_a64_csp_run_start(v: Vec<Val>, k: i64) -> i64 {
    if ((k < 0) || al_truthy(&(xav_a64_csp_site_cut_p(al_at(v, k))))) {
        al_wrap((k + 1))
    } else {
        xav_a64_csp_run_start(v, al_wrap((k - 1)))
    }
}

/// First index at or after `i` ending the site scan (a site cut), or `n`.
// local
fn xav_a64_csp_run_end(v: Vec<Val>, i: i64, n: i64) -> i64 {
    if (i >= n) {
        n
    } else if al_truthy(&(xav_a64_csp_site_cut_p(al_at(v, i)))) {
        i
    } else {
        xav_a64_csp_run_end(v, al_wrap((i + 1)), n)
    }
}

/// True when the span `s` (`(lo . hi)` or `(lo . w)` when `w-p`) overlaps the word `[off, off + 8)`.
// local
fn xav_a64_csp_span_hits_p(s: Val, off: i64, w_p: bool) -> bool {
    (
        pairp(s) &&
        (
            (head(s) < al_wrap((off + 8))) &&
            ((if al_truthy(&(w_p)) { al_wrap((head(s) + tail(s))) } else { tail(s) }) > off)
        )
    )
}

/// Index of the last store to the word `off` in v[s, j], or -1 (scanning back from `j`).
// local
fn xav_a64_csp_last_store(sp: Vec<Val>, j: i64, s: i64, off: i64) -> i64 {
    if (j < s) {
        -1
    } else if al_truthy(&(xav_a64_csp_span_hits_p(al_at(al_at(sp, 0), j), off, None))) {
        j
    } else {
        xav_a64_csp_last_store(sp, al_wrap((j - 1)), s, off)
    }
}

/// True when no load in v(i, k) reads the word `off`.
// local
fn xav_a64_csp_no_load_p(sp: Vec<Val>, i: i64, k: i64, off: i64) -> bool {
    if (i >= k) {
        true
    } else if al_truthy(&(xav_a64_csp_span_hits_p(al_at(al_at(sp, 1), i), off, true))) {
        None
    } else {
        xav_a64_csp_no_load_p(sp, al_wrap((i + 1)), k, off)
    }
}

/// Index of the first instruction from `j` in its site scan that loads (`any-p`) or stores the word `off`, or -1.
// local
fn xav_a64_csp_first_touch(v: Vec<Val>, sp: Vec<Val>, j: i64, n: i64, off: i64, any_p: bool) -> i64 {
    if ((j >= n) || al_truthy(&(xav_a64_csp_site_cut_p(al_at(v, j))))) {
        -1
    } else if ((al_truthy(&(any_p)) &&
            al_truthy(&(xav_a64_csp_span_hits_p(al_at(al_at(sp, 1), j), off, true)))) ||
        al_truthy(&(xav_a64_csp_span_hits_p(al_at(al_at(sp, 0), j), off, None)))) {
        j
    } else {
        xav_a64_csp_first_touch(v, sp, al_wrap((j + 1)), n, off, any_p)
    }
}

/// Register stored to the frame word `off` by the X store at `j` (single or either half of a pair), or -1.
// local
fn xav_a64_csp_word_src(v: Vec<Val>, sp: Vec<Val>, j: i64, off: i64) -> i64 {
    let ins = al_at(v, j);
    let s = al_at(al_at(sp, 0), j);
    if (!pairp(s)) {
        -1
    } else if (al_truthy(&(member(head(ins), vec![sym("stur-x"), sym("str-x")]))) && (head(s) == off)) {
        xav_i1(ins)
    } else if (al_eq(head(ins), sym("stp-off")) && (head(s) == off)) {
        xav_i1(ins)
    } else if (al_eq(head(ins), sym("stp-off")) && (al_wrap((head(s) + 8)) == off)) {
        xav_i2(ins)
    } else {
        -1
    }
}

/// True when GPR `r` holds nil at the scrub store after `lo`: scanning back from `j`, a `(movz r 7 0)` comes before any
/// instruction other than a store or a frame address computation that names `r`.
// local
fn xav_a64_csp_nil_src_p(v: Vec<Val>, j: i64, lo: i64, r: i64) -> bool {
    if (j <= lo) {
        None
    } else if (al_at(v, j) == vec![sym("movz"), r, 7, 0]) {
        true
    } else if pairp(xav_a64_csp_store_span(al_at(v, j))) {
        xav_a64_csp_nil_src_p(v, al_wrap((j - 1)), lo, r)
    } else if (!((xav_a64_gpr_write_mask(al_at(v, j)) & xav_bit(r)) == 0)) {
        None
    } else {
        xav_a64_csp_nil_src_p(v, al_wrap((j - 1)), lo, r)
    }
}

/// Reload index of save entry `e` = `(rg off)` of the `bl` at `k` (run start `s`), or -1 when it is no save/reload pair:
/// the word's last store before the call is the save of `rg` and no load reads it before the call, and the first access
/// after the call is the reload of `rg`.
// local
fn xav_a64_csp_save_reload(v: Vec<Val>, sp: Vec<Val>, k: i64, s: i64, e: Vec<Val>) -> i64 {
    let off = nth(1, e);
    let si = xav_a64_csp_last_store(sp, al_wrap((k - 1)), s, off);
    let ri = if ((si >= 0) &&
            (!(member(e, xav_a64_csp_acc_ents(v, sp, si, None))).is_none()) &&
            al_truthy(&(xav_a64_csp_no_load_p(sp, al_wrap((si + 1)), k, off)))) {
        xav_a64_csp_first_touch(v, sp, al_wrap((k + 1)), v.len(), off, true)
    } else {
        -1
    };
    if ((ri >= 0) && (!(member(e, xav_a64_csp_acc_ents(v, sp, ri, true))).is_none())) {
        ri
    } else {
        -1
    }
}

/// True when the GC slot `off` reloaded at `ri` is next stored with the nil scrub from `x16` / `x17` (set to nil after the
/// call at `k`).
// local
fn xav_a64_csp_scrubbed_p(v: Vec<Val>, sp: Vec<Val>, ri: i64, off: i64, k: i64) -> bool {
    let sc = xav_a64_csp_first_touch(v, sp, al_wrap((ri + 1)), v.len(), off, None);
    if (sc >= 0) {
        {
            let r = xav_a64_csp_word_src(v, sp, sc, off);
            if ((r == 16) || (r == 17)) {
                xav_a64_csp_nil_src_p(v, al_wrap((sc - 1)), k, r)
            } else {
                None
            }
        }
    } else {
        None
    }
}

/// Class of a plan entry: `fp` for a D register, `val` for a GC slot, `raw` otherwise.
// local
fn xav_a64_csp_class(rg: Val, off: i64, nn: i64) -> String {
    if (head(rg) == "d") {
        "fp"
    } else if al_truthy(&(xav_a64_csp_in_fp_p(off, nn))) {
        "val"
    } else {
        "raw"
    }
}

/// `(plan . unscrubbed)` of the `bl` at `k`: the save/reload pairs of caller-saved registers in its run (GC slots
/// only when scrubbed with nil after the reload) as `(rg class off)`, and the GC slot pairs left unscrubbed.
pub fn xav_a64_csp_recognize(v: Vec<Val>, sp: Vec<Val>, k: i64, nn: i64) -> Val {
    let s = xav_a64_csp_run_start(v, al_wrap((k - 1)));
    let ss = xav_list_fold(
        (|acc: Vec<Val>, j| -> Vec<Val> {
            append(xav_a64_csp_acc_ents(v, sp, j, None), acc)
        }),
        None,
        xav_a64_csp_range(s, k, None)
    );
    xav_list_fold(
        (|acc: Val, e| -> Val {
            let cls = xav_a64_csp_class(nth(0, e), nth(1, e), nn);
            let ent = vec![nth(0, e), cls, nth(1, e)];
            let ri = if al_truthy(&(member(ent, head(acc)))) {
                -1
            } else {
                xav_a64_csp_save_reload(v, sp, k, s, e)
            };
            if (ri < 0) {
                acc
            } else if ((!(cls == "val")) || al_truthy(&(xav_a64_csp_scrubbed_p(v, sp, ri, nth(1, e), k)))) {
                cons(cons(ent, head(acc)), tail(acc))
            } else {
                cons(head(acc), cons(ent, tail(acc)))
            }
        }),
        cons(None, None),
        ss
    )
}

/// Indices [s, e) as a list.
// local
fn xav_a64_csp_range(s: i64, e: i64, acc: Vec<Val>) -> Vec<Val> {
    if (s >= e) {
        reverse(acc)
    } else {
        xav_a64_csp_range(al_wrap((s + 1)), e, cons(s, acc))
    }
}

/// True when the entry lists `a` and `b` hold the same members.
// local
fn xav_a64_csp_set_eq_p(a: Vec<Val>, b: Vec<Val>) -> bool {
    if (xav_list_len(a) == xav_list_len(b)) {
        xav_list_fold(
            (|ok: bool, x| -> bool {
                (if al_truthy(&(ok)) { (!(member(x, b)).is_none()) } else { None })
            }),
            true,
            a
        )
    } else {
        None
    }
}

/// True when `ins` writes plan register `rg`.
// local
fn xav_a64_csp_writes_p(ins: Vec<Val>, rg: Val) -> bool {
    if (head(rg) == "x") {
        (!((xav_a64_gpr_write_mask(ins) & xav_bit(tail(rg))) == 0))
    } else {
        al_or(
            member(head(ins), vec![sym("bl"), sym("blr")]),
            || (!((xav_a64_fp_dest_mask(ins) & xav_bit(tail(rg))) == 0))
        )
    }
}

/// A-CSP-5: between the call at `k` and the reload at `ri`, a saved register (an ABI result register `x0..x7` / `d0..d7`
/// included: a result is captured by reading it, never by writing the saved register) is never written, except by the
/// far-offset address `sub Xr, x29, #k` of its own `ldr Xr, [Xr]` reload.
// local
fn xav_a64_csp_reload_err(v: Vec<Val>, j: i64, ri: i64, rg: Val) -> Option<String> {
    if (j >= ri) {
        None
    } else if ((head(rg) == "x") &&
        (xav_i2(al_at(v, ri)) == tail(rg)) &&
        al_truthy(&(xav_a64_csp_addr_chain_p(v, j, ri, tail(rg))))) {
        None
    } else if ((head(rg) == "x") &&
        (tail(rg) >= 1) &&
        (tail(rg) <= 7) &&
        (al_at(v, j) == vec![sym("csel"), tail(rg), tail(rg), 16, "gt"]) &&
        (j > 0) &&
        al_eq(head(al_at(v, al_wrap((j - 1)))), sym("ccmp-i"))) {
        xav_a64_csp_reload_err(v, al_wrap((j + 1)), ri, rg)
    } else if al_truthy(&(xav_a64_csp_writes_p(al_at(v, j), rg))) {
        concat("@", j.to_string(), ": saved ", head(rg), tail(rg).to_string(), " written between the call and its reload")
    } else {
        xav_a64_csp_reload_err(v, al_wrap((j + 1)), ri, rg)
    }
}

/// True when v[j, ri) is the far-offset address chain of register `r` for its reload at `ri`: immediate adds and
/// subtracts into `r`, the first from x29, the others from `r`.
// local
fn xav_a64_csp_addr_chain_p(v: Vec<Val>, j: i64, ri: i64, r: i64) -> bool {
    if (j >= ri) {
        true
    } else if al_truthy(&({
        let ins = al_at(v, j);
        if al_truthy(&(member(head(ins), vec![sym("sub-i"), sym("sub-i12"), sym("add-i"), sym("add-i12")]))) {
            ((xav_i1(ins) == r) && ((xav_i2(ins) == 29) || (xav_i2(ins) == r)))
        } else {
            None
        }
    })) {
        xav_a64_csp_addr_chain_p(v, al_wrap((j + 1)), ri, r)
    } else {
        None
    }
}

/// All per-entry site rules for the plan `ents` of the `bl` at `k` (`nn` the counted slot count): the save area matches
/// the class and no saved register is overwritten before its reload.
// local
fn xav_a64_csp_site_ents_err(v: Vec<Val>, sp: Vec<Val>, k: i64, ents: Vec<Val>, nn: i64) -> Option<String> {
    if ents.is_none() {
        None
    } else {
        let e = head(ents);
        let off = nth(2, e);
        let val_p = (nth(1, e) == "val");
        let s = xav_a64_csp_run_start(v, al_wrap((k - 1)));
        let ri = xav_a64_csp_save_reload(v, sp, k, s, vec![nth(0, e), off]);
        let area_ok = if al_truthy(&(val_p)) {
            xav_a64_csp_in_fp_p(off, nn)
        } else {
            (al_wrap((off + 8)) <= al_wrap((-8 * al_wrap((nn + 1)))))
        };
        let re = if (al_truthy(&(area_ok)) && (ri >= 0)) {
            xav_a64_csp_reload_err(v, al_wrap((k + 1)), ri, nth(0, e))
        } else {
            None
        };
        if (!al_truthy(&(area_ok))) {
            concat("plan entry ", e.to_string(), " save slot does not match its class")
        } else if (ri < 0) {
            concat("plan entry ", e.to_string(), " is not saved and reloaded around its call")
        } else if (!re.is_none()) {
            re
        } else {
            xav_a64_csp_site_ents_err(v, sp, k, tail(ents), nn)
        }
    }
}

/// Normalized `(rg class off)` of a parsed plan entry, or nil when its register name is invalid.
// local
fn xav_a64_csp_norm_ent(e: Vec<Val>) -> Val {
    let rg = xav_a64_csp_reg(nth(0, e));
    if rg.is_none() {
        None
    } else {
        vec![rg, xav_a64_csp_atom(nth(1, e)), nth(2, e)]
    }
}

/// Map `idx -> normalized plan` of the claimed sites, or a diagnostic (duplicate index, bad register name).
// local
fn xav_a64_csp_sites_map(sites: Val, m: HashMap<Val, Val>) -> Val {
    if sites.is_none() {
        m
    } else {
        let s = head(sites);
        let pl = xav_list_fold(
            (|acc: Val, e| -> Val {
                if (stringp(acc) || xav_a64_csp_norm_ent(e).is_none()) {
                    "bad"
                } else {
                    cons(xav_a64_csp_norm_ent(e), acc)
                }
            }),
            None,
            tail(nth(2, s))
        );
        if m.contains_key(nth(1, s)) {
            concat("duplicate site record at ", (nth(1, s)).to_string())
        } else if stringp(pl) {
            concat("site ", (nth(1, s)).to_string(), " names an invalid plan register")
        } else {
            xav_a64_csp_sites_map(tail(sites), map_put(m, nth(1, s), (if pl.is_none() { sym("empty") } else { pl })))
        }
    }
}

/// True for a call origin whose cold path may carry a cold-safepoint save plan: an allocation slow path `(rt alloc)` or
/// an unbound origin (a hot backend call such as a write-barrier `rt_rem_slot` keeps its spilled values in GC slots,
/// which are roots, and needs no scrub).
// local
fn xav_a64_csp_cold_capable_p(o: Val) -> bool {
    let h = xav_a64_csp_head(o);
    ((h == "none") || ((h == "rt") && (pairp(tail(o)) && (xav_a64_csp_atom(nth(1, o)) == "alloc"))))
}

// local
fn xav_a64_csp_sites_loop(v: Vec<Val>, sp: Vec<Val>, i: i64, n: i64, nn: i64, sm: HashMap<Val, Val>, k: i64, cm: HashMap<Val, Val>, skip: HashMap<Val, Val>) -> Option<String> {
    if (i >= n) {
        if (k == sm.len()) {
            None
        } else {
            "site record names an instruction that is no bl"
        }
    } else if ((!(al_eq(head(al_at(v, i)), sym("bl")))) || (skip.contains_key(i) && (!sm.contains_key(i)))) {
        xav_a64_csp_sites_loop(v, sp, al_wrap((i + 1)), n, nn, sm, k, cm, skip)
    } else {
        let rr = xav_a64_csp_recognize(v, sp, i, nn);
        let rec = head(rr);
        let cl0 = al_map_get_or(sm, i, None);
        let cl = (if al_eq(cl0, sym("empty")) { None } else { cl0 });
        if (pairp(tail(rr)) &&
            (nth(2, al_map_get_or(cm, i, vec![i, vec![sym("none")], 1])) == 1) &&
            ((!cl0.is_none()) ||
                al_truthy(&(xav_a64_csp_cold_capable_p(nth(1, al_map_get_or(cm, i, vec![i, vec![sym("none")], 1]))))))) {
            concat("@", i.to_string(), ": GC slot saved and reloaded around the call without a nil scrub: ", tail(rr).to_string())
        } else if (rec.is_none() && cl0.is_none()) {
            xav_a64_csp_sites_loop(v, sp, al_wrap((i + 1)), n, nn, sm, k, cm, skip)
        } else if cl0.is_none() {
            concat("@", i.to_string(), ": bl saves and reloads caller-saved registers but has no site record")
        } else if (tail(xav_a64_csp_origin(v, i, n)) == 0) {
            concat("@", i.to_string(), ": site record on a noreturn trap call")
        } else if (!(al_truthy(&(xav_a64_csp_set_eq_p(cl, rec))))) {
            concat("@", i.to_string(), ": site plan ", cl.to_string(), " differs from the machine saves and reloads ", rec.to_string())
        } else {
            let ee = xav_a64_csp_site_ents_err(v, sp, i, cl, nn);
            if stringp(ee) {
                concat("@", i.to_string(), ": ", ee)
            } else {
                xav_a64_csp_sites_loop(v, sp, al_wrap((i + 1)), n, nn, sm, al_wrap((k + 1)), cm, skip)
            }
        }
    }
}

/// Set of the call indices whose record is an `(air ...)` origin of an AIR call that is no eligible cold safepoint: an
/// ordinary call, whose frame stores and loads around it are spills, not a save plan.
// local
fn xav_a64_csp_ordinary(prep: Vec<Val>, af: Val, cm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!vecp(af)) {
        HashMap::new()
    } else {
        al_map_fold((|m: HashMap<Val, Val>, j: i64, r| -> HashMap<Val, Val> {
            let o = nth(1, r);
            if ((xav_a64_csp_head(o) == "air") &&
                (xav_list_len(o) == 4) &&
                al_truthy(&(fixnump(nth(1, o)))) &&
                al_truthy(&(fixnump(nth(2, o)))) &&
                (!(al_truthy(&(xav_a64_csp_eligible_p(prep, af, nth(1, o), nth(2, o))))))) {
                map_put(m, j, true)
            } else {
                m
            }
        }), HashMap::new(), cm)
    }
}

/// A-CSP-1 eligibility in both directions: a site record on an AIR call is on the main-path call of an eligible one (a
/// backend call of an AIR instruction's lowering, such as an `(rt alloc)` slow path, keeps its machine-checked save
/// plan), and every eligible AIR call's machine call has a site record.
// local
fn xav_a64_csp_elig_err(prep: Vec<Val>, af: Vec<Val>, cm: HashMap<Val, Val>, sm: HashMap<Val, Val>, bound: HashMap<Val, Val>, ov: Vec<Val>) -> Option<String> {
    al_or(
        al_map_fold((|acc: Val, j: i64, pl| -> Val {
            if (!acc.is_none()) {
                acc
            } else {
                let rec = al_map_get_or(cm, j, None);
                let o = (if pairp(rec) { nth(1, rec) } else { None });
                let ow = (if (j < ov.len()) { al_at(ov, j) } else { None });
                if ((xav_a64_csp_head(o) == "air") &&
                    (xav_a64_csp_path(nth(3, o)) == "main") &&
                    al_truthy(&(xav_a64_csp_eligible_p(prep, af, nth(1, o), nth(2, o))))) {
                    None
                } else if (xav_a64_csp_head(o) == "air") {
                    concat("@", j.to_string(), ": site record on a call that is no eligible cold safepoint")
                } else if (vecp(ow) || al_eq(ow, sym("any"))) {
                    None
                } else {
                    concat("@", j.to_string(), ": site record on a call outside every AIR instruction")
                }
            }
        }), None, sm),
        || al_map_fold((|acc: Val, key: i64, cs| -> Val {
            if (!acc.is_none()) {
                acc
            } else {
                let bid = al_wrap(((key >> 16) - 1));
                let idx = al_wrap(((key & 65535) - 1));
                let m = xav_a64_csp_alist_v("main", cs);
                if (pairp(m) &&
                    al_truthy(&(xav_a64_csp_eligible_p(prep, af, bid, idx))) &&
                    (!sm.contains_key(head(m)))) {
                    concat("@", head(m).to_string(), ": eligible cold safepoint call (", bid.to_string(), " ", idx.to_string(), ") has no site record")
                } else {
                    None
                }
            }
        }), None, bound)
    )
}

/// Map `value name -> (bid idx pos)` of every instruction destination of `af`.
// local
fn xav_a64_csp_def_sites(af: Vec<Val>) -> HashMap<Val, Val> {
    xav_list_fold(
        (|m: HashMap<Val, Val>, b| -> HashMap<Val, Val> {
            head(xav_list_fold(
                (|acc: Val, pi| -> Val {
                    cons(
                        head(xav_list_fold(
                            (|a: Val, d| -> Val {
                                cons(map_put(head(a), head(d), vec![al_at(b, 0), tail(acc), tail(a)]), al_wrap((tail(a) + 1)))
                            }),
                            cons(head(acc), 0),
                            nth(0, pi)
                        )),
                        al_wrap((tail(acc) + 1))
                    )
                }),
                cons(m, 0),
                al_at(b, 3)
            ))
        }),
        HashMap::new(),
        al_at(af, 1)
    )
}

/// Diagnostic for one def anchor `(path j res)` of value `nm` at `(bid idx pos)` with location `loc`, or nil: the
/// anchor lies in the instruction's range for its path, carries the value's result position, and writes the location
/// in a role of the op: an AIR call's result is written by its bound machine call (`x0`, `d0` for an `f64` / `f32`),
/// any other result by an instruction writing the register (a backend runtime call of the op's lowering: its `x0`),
/// never by the machine call of another AIR call.
// local
fn xav_a64_csp_anchor_err(af: Vec<Val>, v: Vec<Val>, ov: Vec<Val>, bound: HashMap<Val, Val>, sp: Vec<Val>, nm: String, ds: Vec<Val>, a: Vec<Val>, loc: String, hm: HashMap<Val, Val>, cm: HashMap<Val, Val>) -> Option<String> {
    if al_truthy(&(xav_a64_csp_dup_anchor_p(a))) {
        xav_a64_csp_dup_anchor_err(af, v, ov, nm, ds, a)
    } else {
        xav_a64_csp_main_anchor_err(af, v, ov, bound, sp, nm, ds, a, loc, hm, cm)
    }
}

/// Diagnostic for a duplicate-range anchor `(dup J POS LOC)` of value `nm` at `(bid idx pos)`, or nil: index J lies in
/// a duplicate range of the value's AIR instruction, which is no call or identity copy, result position 0, and writes
/// register LOC.
// local
fn xav_a64_csp_dup_anchor_err(af: Vec<Val>, v: Vec<Val>, ov: Vec<Val>, nm: String, ds: Vec<Val>, a: Vec<Val>) -> Option<String> {
    let j = nth(1, a);
    let ow = (if ((j >= 0) && (j < v.len())) { al_at(ov, j) } else { None });
    let pi = xav_a64_csp_air_ins(af, nth(0, ds), nth(1, ds));
    let slot = xav_a64_csp_loc_slot(nth(3, a));
    if (!(vecp(ow) &&
        (al_at(ow, 2) == "dup") &&
        (al_at(ow, 0) == nth(0, ds)) &&
        (al_at(ow, 1) == nth(1, ds)))) {
        concat("duplicate def anchor of ", nm, " lies outside the duplicates of its AIR instruction")
    } else if (pi.is_none() ||
        al_truthy(&(xav_a64_csp_call_op_p(nth(1, pi)))) ||
        al_truthy(&(xav_a64_csp_copy_op_p(nth(1, pi)))) ||
        (!(nth(2, a) == 0)) ||
        (!(nth(2, ds) == 0))) {
        concat("duplicate def anchor of ", nm, " on no computed result")
    } else if (slot < 0) {
        concat("def location ", nth(3, a), " of ", nm, " is no register")
    } else if al_truthy(&(if (slot < 32) {
        ((xav_a64_gpr_write_mask(al_at(v, j)) & xav_bit(slot)) == 0)
    } else {
        ((xav_a64_fp_dest_mask(al_at(v, j)) & xav_bit(al_wrap((slot - 32)))) == 0)
    })) {
        concat("duplicate def anchor of ", nm, " does not write ", nth(3, a))
    } else {
        None
    }
}

/// xav-a64-csp-anchor-err of a main, fast, slow or cold path anchor.
// local
fn xav_a64_csp_main_anchor_err(af: Vec<Val>, v: Vec<Val>, ov: Vec<Val>, bound: HashMap<Val, Val>, sp: Vec<Val>, nm: String, ds: Vec<Val>, a: Vec<Val>, loc: String, hm: HashMap<Val, Val>, cm: HashMap<Val, Val>) -> Option<String> {
    let path = xav_a64_csp_path(nth(0, a));
    let j = nth(1, a);
    let pi = xav_a64_csp_air_ins(af, nth(0, ds), nth(1, ds));
    let op = nth(1, pi);
    let slot = xav_a64_csp_loc_slot(loc);
    let ow = (if ((j >= 0) && (j < v.len())) { al_at(ov, j) } else { None });
    let ins = (if vecp(ow) { al_at(v, j) } else { None });
    let fp_p = member(al_map_get_or(al_at(af, 3), nm, "val"), vec!["f64", "f32"]);
    if al_truthy(&(xav_str_starts_with_p(loc, "="))) {
        xav_a64_csp_alias_err(af, v, hm, nm, ds, a, (&loc[1..loc.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else if (!(vecp(ow) &&
        (al_at(ow, 0) == nth(0, ds)) &&
        (al_at(ow, 2) == path) &&
        ((al_at(ow, 1) == nth(1, ds)) ||
            al_truthy(&(xav_a64_csp_fused_into_p(hm, v, nth(0, ds), nth(1, ds), al_at(ow, 1))))))) {
        concat("def anchor of ", nm, " lies outside the ", path, " range of its AIR instruction")
    } else if (!(nth(2, a) == nth(2, ds))) {
        concat("def anchor of ", nm, " names result position ", (nth(2, a)).to_string())
    } else if (slot < 0) {
        concat("def location ", loc, " of ", nm, " is no register")
    } else if (al_truthy(&(xav_a64_csp_call_op_p(op))) && (nth(2, ds) == 0)) {
        if ((xav_a64_csp_alist_v(path, al_map_get_or(bound, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None)) == cons(j, path)) &&
            (loc == (if al_truthy(&(fp_p)) { "d0" } else { "x0" }))) {
            None
        } else {
            concat("def of call result ", nm, " is not its machine call writing ", (if al_truthy(&(fp_p)) { "d0" } else { "x0" }))
        }
    } else if (al_truthy(&(xav_a64_csp_call_op_p(op))) &&
        (xav_a64_csp_alist_v(path, al_map_get_or(bound, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None)) == cons(j, path))) {
        if (loc == xav_a64_csp_abi_res(nth(0, pi), nth(2, ds), 0, 0, 0)) {
            None
        } else {
            concat("def of call result ", nm, " at its call is not its ABI result register")
        }
    } else if (al_truthy(&(member(head(ins), vec![sym("bl"), sym("blr")]))) &&
        (xav_a64_csp_head(nth(1, al_map_get_or(cm, j, vec![j, vec![sym("air")], 0]))) == "air")) {
        concat("def of ", nm, " is bound to the call of another AIR instruction")
    } else if (al_truthy(&(member(head(ins), vec![sym("bl"), sym("blr")]))) && (!(loc == "x0"))) {
        concat("def of ", nm, " at a backend call is not its result x0")
    } else if al_truthy(&(if (slot < 32) {
        ((xav_a64_gpr_write_mask(ins) & xav_bit(slot)) == 0)
    } else {
        ((xav_a64_fp_dest_mask(ins) & xav_bit(al_wrap((slot - 32)))) == 0)
    })) {
        concat("def anchor of ", nm, " does not write ", loc)
    } else {
        None
    }
}

/// ABI register of result `pos` of the destinations `ds` (`(name . type)`) of a multi-result call: `x<g>` / `d<f>` with
/// `g` / `f` the GPR and FP results before it (from position `i`), "" past the eighth of its class.
// local
fn xav_a64_csp_abi_res(ds: Vec<Val>, pos: i64, i: i64, g: i64, f: i64) -> String {
    let fp_p = (if pairp(ds) { member(tail(head(ds)), vec!["f64", "f32"]) } else { None });
    if ds.is_none() {
        ""
    } else if (i == pos) {
        if ((if al_truthy(&(fp_p)) { f } else { g }) >= 8) {
            ""
        } else if al_truthy(&(fp_p)) {
            concat("d", f.to_string())
        } else {
            concat("x", g.to_string())
        }
    } else {
        xav_a64_csp_abi_res(tail(ds), pos, al_wrap((i + 1)), (if al_truthy(&(fp_p)) { g } else { al_wrap((g + 1)) }), (if al_truthy(&(fp_p)) { al_wrap((f + 1)) } else { f }))
    }
}

/// True for the one-operand AIR-L identity ops (same-width bit reinterpretations, moves and refinements), whose result
/// holds its operand's bits (a load is no identity: it reads memory at its operand).
// local
fn xav_a64_csp_copy_op_p(op: String) -> bool {
    member(
        op,
        vec!["l.val.bits", "l.bits.val", "l.bitcast", "l.mov", "h.refine", "l.ptr.val", "l.val.ptr"]
    )
}

/// True when no instruction of v[s, e) writes a register other than the scratch `x16` / `x17` (stores and compares
/// only: RA glue of a copy).
// local
fn xav_a64_csp_no_reg_write_p(v: Vec<Val>, s: i64, e: i64) -> bool {
    if (s >= e) {
        true
    } else if (al_at(v, s) == vec![sym("mov-rr"), 29, 31]) {
        xav_a64_csp_no_reg_write_p(v, al_wrap((s + 1)), e)
    } else if (!((xav_a64_gpr_write_mask(al_at(v, s)) & al_wrap((al_wrap((2147483647 - 65536)) - 131072))) == 0)) {
        None
    } else if (!(xav_a64_fp_dest_mask(al_at(v, s)) == 0)) {
        None
    } else {
        xav_a64_csp_no_reg_write_p(v, al_wrap((s + 1)), e)
    }
}

/// Diagnostic for a copy binding `(main -1 0)` / `=SRC` of value `nm` at `(bid idx pos)`, or nil: an identity AIR
/// instruction (xav-a64-csp-copy-op-p, or `l.fix.word` of a tag-0 word) whose range writes no register and whose only
/// operand is `src` (the result shares its operand's token).
// local
fn xav_a64_csp_alias_err(af: Vec<Val>, v: Vec<Val>, hm: HashMap<Val, Val>, nm: String, ds: Vec<Val>, a: Vec<Val>, src: String) -> Option<String> {
    let pi = xav_a64_csp_air_ins(af, nth(0, ds), nth(1, ds));
    let h = al_map_get_or(hm, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None);
    let op = nth(1, pi);
    if ((nth(1, a) == -1) &&
        (nth(2, a) == 0) &&
        pairp(h) &&
        al_truthy(&(xav_a64_csp_no_reg_write_p(v, nth(0, h), nth(1, h)))) &&
        (xav_a64_csp_uses(pi, None) == vec![src]) &&
        (al_truthy(&(xav_a64_csp_copy_op_p(op))) ||
            ((op == "l.fix.word") && al_truthy(&(xav_air_clauses_has_attr_p(nth(3, pi), "tag0")))))) {
        None
    } else {
        concat("copy binding of ", nm, " to ", src, " is no codeless identity instruction")
    }
}

/// True when AIR instruction `(bid, idx)` has a hot range of no code (empty, or its block's label only) and `i2` is the
/// nearest instruction of its block with code after it or before it (the neighbour its lowering was merged into).
// local
fn xav_a64_csp_fused_into_p(hm: HashMap<Val, Val>, v: Vec<Val>, bid: i64, idx: i64, i2: i64) -> bool {
    let h = al_map_get_or(hm, xav_a64_csp_pk(bid, idx), None);
    if pairp(h) {
        if al_truthy(&(xav_a64_csp_nocode_p(v, nth(0, h), nth(1, h)))) {
            al_or(
                if (i2 > idx) {
                    xav_a64_csp_nocode_between_p(hm, v, bid, al_wrap((idx + 1)), i2)
                } else {
                    None
                },
                || if (i2 < idx) {
                    xav_a64_csp_nocode_between_p(hm, v, bid, al_wrap((i2 + 1)), idx)
                } else {
                    None
                }
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// True when v[s, e) holds no instruction but labels.
// local
fn xav_a64_csp_nocode_p(v: Vec<Val>, s: i64, e: i64) -> bool {
    if (s >= e) {
        true
    } else if (!(al_eq(head(al_at(v, s)), sym("lbl")))) {
        None
    } else {
        xav_a64_csp_nocode_p(v, al_wrap((s + 1)), e)
    }
}

/// True when the hot ranges of instructions [i, k) of block `bid` hold no code (xav-a64-csp-nocode-p).
// local
fn xav_a64_csp_nocode_between_p(hm: HashMap<Val, Val>, v: Vec<Val>, bid: i64, i: i64, k: i64) -> bool {
    if (i >= k) {
        true
    } else if al_truthy(&({
        let h = al_map_get_or(hm, xav_a64_csp_pk(bid, i), None);
        (pairp(h) && (!(al_truthy(&(xav_a64_csp_nocode_p(v, nth(0, h), nth(1, h)))))))
    })) {
        None
    } else {
        xav_a64_csp_nocode_between_p(hm, v, bid, al_wrap((i + 1)), k)
    }
}

/// True when the hot ranges of instructions [i, k) of block `bid` are all empty.
// local
fn xav_a64_csp_empty_between_p(hm: HashMap<Val, Val>, bid: i64, i: i64, k: i64) -> bool {
    if (i >= k) {
        true
    } else if al_truthy(&({
        let h = al_map_get_or(hm, xav_a64_csp_pk(bid, i), None);
        (pairp(h) && (nth(0, h) < nth(1, h)))
    })) {
        None
    } else {
        xav_a64_csp_empty_between_p(hm, bid, al_wrap((i + 1)), k)
    }
}

/// A-CSP-0 def check: `(values err defmap aliases)` with `defmap` mapping each anchor index to its `(name . slot)` writes
/// (and -2 to the parameter register map of xav-a64-csp-param-locs); every record names an AIR value once, every anchor
/// checks (xav-a64-csp-anchor-err) and no two values share an anchor.
// local
fn xav_a64_csp_defs_check(af: Vec<Val>, v: Vec<Val>, ov: Vec<Val>, bound: HashMap<Val, Val>, sp: Vec<Val>, ds0: Vec<Val>, hm: HashMap<Val, Val>, cm: HashMap<Val, Val>) -> (Option<String>, HashMap<Val, Val>, HashMap<Val, Val>) {
    let dsites = xav_a64_csp_def_sites(af);
    let prm_p = (|d| -> bool {
        (nth(1, d) == vec![vec![sym("main"), -2, 0]])
    });
    let ds = xav_list_fold(
        (|a: Vec<Val>, d| -> Vec<Val> {
            if al_truthy(&(prm_p(d))) {
                a
            } else {
                append(a, vec![d])
            }
        }),
        None,
        ds0
    );
    let pl = xav_a64_csp_param_locs(af, xav_list_fold(
        (|a: Vec<Val>, d| -> Vec<Val> {
            if al_truthy(&(prm_p(d))) {
                cons(d, a)
            } else {
                a
            }
        }),
        None,
        ds0
    ));
    let r = if stringp(pl) {
        vec![pl, HashMap::new()]
    } else {
        xav_a64_csp_defs_fold(af, v, ov, bound, sp, ds, dsites, hm, cm)
    };
    (nth(0, r), (if stringp(pl) { nth(1, r) } else { map_put(nth(1, r), -2, pl) }), xav_list_fold(
        (|m: HashMap<Val, Val>, d| -> HashMap<Val, Val> {
            if al_truthy(&(xav_str_starts_with_p(nth(2, d), "="))) {
                map_put(m, nth(0, d), (&(nth(2, d))[1..(nth(2, d)).len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
            } else {
                m
            }
        }),
        HashMap::new(),
        ds
    ))
}

/// Map `parameter -> register slot` of the block-parameter records `ps` (`(NAME ((main -2 0)) LOC)`: the register a block
/// parameter takes at its block's entry), or a diagnostic (no block parameter of `af`, a duplicate, no register).
// local
fn xav_a64_csp_param_locs(af: Vec<Val>, ps: Vec<Val>) -> Val {
    let all = xav_list_fold(
        (|m: HashMap<Val, Val>, b| -> HashMap<Val, Val> {
            xav_list_fold(
                (|m2: HashMap<Val, Val>, p| -> HashMap<Val, Val> {
                    map_put(m2, head(p), true)
                }),
                m,
                al_at(b, 2)
            )
        }),
        HashMap::new(),
        al_at(af, 1)
    );
    xav_list_fold(
        (|acc, d| -> Val {
            if stringp(acc) {
                acc
            } else if (!(all.contains_key(nth(0, d)))) {
                concat("parameter record names no block parameter: ", nth(0, d))
            } else if acc.contains_key(nth(0, d)) {
                concat("duplicate parameter record of ", nth(0, d))
            } else if (xav_a64_csp_param_loc_slot(nth(2, d)) == -1) {
                concat("parameter location ", nth(2, d), " of ", nth(0, d), " is no register")
            } else {
                map_put(acc, nth(0, d), xav_a64_csp_param_loc_slot(nth(2, d)))
            }
        }),
        HashMap::new(),
        ps
    )
}

/// Fold of xav-a64-csp-defs-check over the def records `ds`: `(err defmap seen)`.
// local
fn xav_a64_csp_defs_fold(af: Vec<Val>, v: Vec<Val>, ov: Vec<Val>, bound: HashMap<Val, Val>, sp: Vec<Val>, ds: Vec<Val>, dsites: HashMap<Val, Val>, hm: HashMap<Val, Val>, cm: HashMap<Val, Val>) -> Vec<Val> {
    xav_list_fold(
        (|acc: Val, d: Val| -> Val {
            let err = nth(0, acc);
            let dm = nth(1, acc);
            let seen = nth(2, acc);
            if (!err.is_none()) {
                acc
            } else if seen.contains_key(nth(0, d)) {
                vec![concat("duplicate def record of ", nth(0, d)), dm, seen]
            } else if (!(dsites.contains_key(nth(0, d)))) {
                vec![concat("def record names no AIR-L value: ", nth(0, d)), dm, seen]
            } else {
                let ae = xav_list_fold(
                    (|e: Val, a| -> Val {
                        if e.is_none() {
                            xav_a64_csp_anchor_err(af, v, ov, bound, sp, nth(0, d), dsites.get(nth(0, d)), a, nth(2, d), hm, cm)
                        } else {
                            e
                        }
                    }),
                    None,
                    nth(1, d)
                );
                if (!ae.is_none()) {
                    vec![ae, dm, seen]
                } else if ((!(al_truthy(&(xav_str_starts_with_p(nth(2, d), "="))))) &&
                    al_truthy(&(xav_list_fold(
                        (|acc2: bool, a| -> bool {
                            if al_truthy(&(acc2)) {
                                acc2
                            } else {
                                xav_list_fold(
                                    (|x: bool, w| -> bool {
                                        if al_truthy(&(x)) {
                                            x
                                        } else {
                                            (nth(1, w) == xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(a, nth(2, d))))
                                        }
                                    }),
                                    None,
                                    al_map_get_or(dm, nth(1, a), None)
                                )
                            }
                        }),
                        None,
                        nth(1, d)
                    )))) {
                    vec![concat("two values share the def anchor of ", nth(0, d)), dm, seen]
                } else {
                    vec![
                        None,
                        if al_truthy(&(xav_str_starts_with_p(nth(2, d), "="))) {
                            dm
                        } else {
                            xav_list_fold(
                                (|m: HashMap<Val, Val>, a| -> HashMap<Val, Val> {
                                    map_put(m, nth(1, a), cons(
                                        vec![
                                            nth(0, d),
                                            xav_a64_csp_loc_slot(xav_a64_csp_anchor_loc(a, nth(2, d))),
                                            al_or(
                                                xav_a64_csp_dup_anchor_p(a),
                                                || xav_a64_csp_in_own_p(hm, dsites.get(nth(0, d)), nth(1, a))
                                            )
                                        ],
                                        al_map_get_or(m, nth(1, a), None)
                                    ))
                                }),
                                dm,
                                nth(1, d)
                            )
                        },
                        map_put(seen, nth(0, d), true)
                    ]
                }
            }
        }),
        vec![None, HashMap::new(), HashMap::new()],
        ds
    )
}

/// AIR positions `(bid . idx)` of `af` reading value `nm` (operands, and terminator reads under the live-in sets `li`).
// local
fn xav_a64_csp_use_pos(af: Vec<Val>, li: Val, nm: String) -> Vec<Val> {
    xav_list_fold(
        (|acc: Vec<Val>, b| -> Vec<Val> {
            let iv = al_at(b, 6);
            let a1 = xav_list_fold(
                (|a: Vec<Val>, i| -> Vec<Val> {
                    if al_truthy(&(member(nm, xav_a64_csp_uses(al_at(iv, i), None)))) {
                        cons(cons(al_at(b, 0), i), a)
                    } else {
                        a
                    }
                }),
                acc,
                xav_a64_csp_range(0, iv.len(), None)
            );
            if al_truthy(&(member(nm, xav_a64_csp_term_uses(af, li, al_at(b, 4))))) {
                cons(cons(al_at(b, 0), iv.len()), a1)
            } else {
                a1
            }
        }),
        None,
        al_at(af, 1)
    )
}

/// Watch map `j -> ((r1 . names) | (avail . names) ...)` of the site calls `sites` (`(j bid idx held)`, `held` the names
/// some register or frame word holds just before the call): no `ptr` or vector live across the call and every `val` of
/// `L(c)` rooted (xav-a64-csp-r1-err), and every value of `L(c)` held before the call and every result of the call still
/// available after the call, at every later instruction of the call's block that reads it and,
/// when it is live out, where the call's straight-line run ends or at the block's terminator, or after the block's last
/// instruction when the terminator has no code of its own (key `-2 - j`, checked once instruction `j` ran) (A-CSP-5: a
/// missing or wrong reload, or a reload overwriting a result before its capture, loses a token).
// local
fn xav_a64_csp_watches(af: Vec<Val>, li: Vec<Val>, hm: HashMap<Val, Val>, cm_cold: HashMap<Val, Val>, sites: Vec<Val>, w: HashMap<Val, Val>, al: HashMap<Val, Val>, v: Vec<Val>, cs: HashMap<Val, Val>, gcs: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if sites.is_none() {
        w
    } else {
        let s = head(sites);
        let j = nth(0, s);
        let bid = nth(1, s);
        let idx = nth(2, s);
        let la = xav_a64_csp_live_across(af, li, bid, idx);
        let lc0 = xav_list_fold(
            (|a: Vec<Val>, nm| -> Vec<Val> {
                if cs.contains_key(nm) {
                    a
                } else {
                    cons(xav_a64_csp_root(al, nm, 16), a)
                }
            }),
            None,
            la
        );
        let lty = xav_list_fold(
            (|m: HashMap<Val, Val>, nm| -> HashMap<Val, Val> {
                if cs.contains_key(nm) {
                    m
                } else {
                    let r = xav_a64_csp_root(al, nm, 16);
                    let ty = if al_truthy(&(member(al_map_get_or(gcs, r, None), vec![sym("b1"), sym("tag0")]))) {
                        "i64"
                    } else {
                        al_map_get_or(al_at(af, 3), nm, "val")
                    };
                    if (al_map_get_or(m, r, "") == "val") {
                        m
                    } else {
                        map_put(m, r, ty)
                    }
                }
            }),
            HashMap::new(),
            la
        );
        let lc = xav_list_fold(
            (|a: Vec<Val>, nm| -> Vec<Val> {
                if (nth(3, s)).contains_key(nm) {
                    cons(nm, a)
                } else {
                    a
                }
            }),
            None,
            lc0
        );
        let pi = xav_a64_csp_air_ins(af, bid, idx);
        let res = if al_truthy(&(xav_a64_csp_call_op_p(nth(1, pi)))) {
            xav_list_fold(
                (|a: Vec<Val>, d| -> Vec<Val> {
                    cons(xav_a64_csp_root(al, head(d), 16), a)
                }),
                None,
                nth(0, pi)
            )
        } else {
            None
        };
        let ni = (al_at(al_at(al_at(af, 10), bid), 6)).len();
        let w1 = map_put(w, j, cons(
            cons(
                sym("r1"),
                al_map_fold((|a: Vec<Val>, nm, ty| -> Vec<Val> {
                    cons(cons(nm, ty), a)
                }), None, lty)
            ),
            al_map_get_or(w, j, None)
        ));
        let tr = al_map_get_or(hm, xav_a64_csp_pk(bid, ni), None);
        let lt = xav_a64_csp_live_before(af, li, bid, al_wrap((ni - 1)));
        let lco = xav_list_fold(
            (|a: Vec<Val>, nm| -> Vec<Val> {
                if al_truthy(&(xav_a64_csp_live_root_p(lt, al, nm))) {
                    cons(nm, a)
                } else {
                    a
                }
            }),
            None,
            append(res, lc)
        );
        let tj0 = (if (!pairp(tr)) { -1 } else { (if (nth(0, tr) < nth(1, tr)) { nth(0, tr) } else { al_wrap((xav_a64_csp_blk_last_end(hm, bid, ni, -1) - 1)) }) });
        let cut = xav_a64_csp_first_cut(v, al_wrap((j + 1)), tj0);
        let lbl_cut_p = (
            ((cut >= 0) && al_eq(head(al_at(v, cut)), sym("lbl"))) ||
            ((cut < 0) && ((tj0 > j) && al_eq(head(al_at(v, tj0)), sym("lbl"))))
        );
        let tj = (if ((cut >= 0) && al_eq(head(al_at(v, cut)), sym("lbl"))) { al_wrap((cut - 1)) } else { (if (cut >= 0) { cut } else { (if al_truthy(&(lbl_cut_p)) { al_wrap((tj0 - 1)) } else { tj0 }) }) });
        let post_p = if al_truthy(&(lbl_cut_p)) {
            lbl_cut_p
        } else {
            ((cut < 0) && (pairp(tr) && (nth(0, tr) >= nth(1, tr))))
        };
        let wk = (if al_truthy(&(post_p)) { al_wrap((-2 - tj)) } else { tj });
        let w2 = if ((tj > j) || (al_truthy(&(post_p)) && (tj == j))) {
            map_put(w1, wk, cons(cons(sym("avail"), lco), al_map_get_or(w1, wk, None)))
        } else {
            w1
        };
        let iv = al_at(al_at(al_at(af, 10), bid), 6);
        let w3 = xav_a64_csp_cold_watch(v, cm_cold, bid, idx, j, lc, res, lco, iv, ni, al, w2);
        xav_a64_csp_watches(af, li, hm, cm_cold, tail(sites), xav_a64_csp_blk_watches(
            iv,
            al_wrap((idx + 1)),
            ni,
            hm,
            bid,
            idx,
            j,
            al,
            xav_a64_csp_set_of(append(res, lc)),
            w3
        ), al, v, cs, gcs)
    }
}

/// Watch point of a use at position `u` of block `bid` (hot range start `s0`) after the call at `j` (position `idx`):
/// `s0` when the use's range has code, else the start of the nearest earlier position's non-empty range after `j` (its
/// lowering merged into that code, which may read the value first), else `s0`.
// local
fn xav_a64_csp_use_point(hm: HashMap<Val, Val>, bid: i64, u: i64, idx: i64, j: i64, s0: i64) -> i64 {
    let h = al_map_get_or(hm, xav_a64_csp_pk(bid, u), None);
    if (pairp(h) && (nth(0, h) < nth(1, h))) {
        if (nth(0, h) > j) {
            nth(0, h)
        } else {
            s0
        }
    } else if (u <= al_wrap((idx + 1))) {
        s0
    } else {
        let p = xav_a64_csp_use_point(hm, bid, al_wrap((u - 1)), idx, j, s0);
        if (p > j) {
            p
        } else {
            s0
        }
    }
}

/// Set of the constant values of `af`: `h.const` results and the one-operand identities of no variable (a constant `f64`
/// bit pattern), whose words the collector never moves, so they need no root and the register allocator rebuilds them at
/// their uses.
// local
fn xav_a64_csp_consts(af: Vec<Val>) -> HashMap<Val, Val> {
    xav_list_fold(
        (|m: HashMap<Val, Val>, b| -> HashMap<Val, Val> {
            xav_list_fold(
                (|m2: HashMap<Val, Val>, pi: Vec<Val>| -> HashMap<Val, Val> {
                    let ds = nth(0, pi);
                    if (pairp(ds) &&
                        tail(ds).is_none() &&
                        pairp(head(ds)) &&
                        (xav_a64_csp_uses(pi, None)).is_none() &&
                        ((nth(1, pi) == "h.const") || al_truthy(&(xav_a64_csp_copy_op_p(nth(1, pi)))))) {
                        map_put(m2, head(head(ds)), xav_a64_csp_const_word(pi))
                    } else {
                        m2
                    }
                }),
                m,
                al_at(b, 3)
            )
        }),
        HashMap::new(),
        al_at(af, 1)
    )
}

/// Set of the value names state `st` holds (a register or frame word with its strong or weak token), nil: none.
// local
fn xav_a64_csp_held_names(st: Val) -> HashMap<Val, Val> {
    if (!vecp(st)) {
        HashMap::new()
    } else {
        let add = (|m: HashMap<Val, Val>, x| -> HashMap<Val, Val> {
            xav_list_fold(
                (|m2: HashMap<Val, Val>, nm| -> HashMap<Val, Val> {
                    map_put(m2, nm, true)
                }),
                m,
                xav_a64_csp_tnames(x)
            )
        });
        al_map_fold((|m: HashMap<Val, Val>, k: i64, x| -> HashMap<Val, Val> {
            add(m, x)
        }), xav_list_fold(
            (|m: HashMap<Val, Val>, r| -> HashMap<Val, Val> {
                add(m, al_at(st, r))
            }),
            HashMap::new(),
            xav_a64_csp_all_slots(63, None)
        ), al_at(st, 64))
    }
}

/// Index of the first instruction of v[i, e) that ends a site scan (xav-a64-csp-site-cut-p), or -1: where the straight
/// line after a site call leaves it (code a pass duplicated after the call stays inside its owner's range).
// local
fn xav_a64_csp_first_cut(v: Vec<Val>, i: i64, e: i64) -> i64 {
    if (i >= e) {
        -1
    } else if al_truthy(&(xav_a64_csp_site_cut_p(al_at(v, i)))) {
        i
    } else {
        xav_a64_csp_first_cut(v, al_wrap((i + 1)), e)
    }
}

/// End of the last non-empty hot range of block `bid` among its positions [0, i] (`best`: the largest so far), or -1.
// local
fn xav_a64_csp_blk_last_end(hm: HashMap<Val, Val>, bid: i64, i: i64, best: i64) -> i64 {
    if (i < 0) {
        best
    } else {
        let h = al_map_get_or(hm, xav_a64_csp_pk(bid, i), None);
        xav_a64_csp_blk_last_end(hm, bid, al_wrap((i - 1)), (if (pairp(h) && (nth(0, h) < nth(1, h)) && (nth(1, h) > best)) { nth(1, h) } else { best }))
    }
}

/// AIR positions reading a value of identity class `nm` (xav-a64-csp-use-pos over the class members).
// local
fn xav_a64_csp_use_pos_root(af: Vec<Val>, li: Val, nm: String, al: HashMap<Val, Val>) -> Vec<Val> {
    al_map_fold((|acc: Vec<Val>, k: String, ty| -> Vec<Val> {
        if (xav_a64_csp_root(al, k, 16) == nm) {
            append(xav_a64_csp_use_pos(af, li, k), acc)
        } else {
            acc
        }
    }), xav_a64_csp_use_pos(af, li, nm), al_at(af, 3))
}

/// `(vec af ranges)` of the imap section `im` under prepared module `prep`: the bound AIR function (nil for an AIR-free
/// dump or an `a64-aead-hw` leaf) and the range entries, or a diagnostic string.
// local
fn xav_a64_csp_bind_fn(prep: Vec<Val>, im: Val, ds: Val) -> Val {
    let fnf = (if pairp(tail(im)) { nth(1, im) } else { None });
    let named = (pairp(fnf) && ((xav_a64_csp_head(fnf) == "fn") && (xav_list_len(fnf) == 2)));
    let nm = (if al_truthy(&(named)) { xav_a64_csp_atom(nth(1, fnf)) } else { "" });
    let af = (if al_truthy(&(named)) { al_map_get_or(al_at(prep, 2), nm, None) } else { None });
    if (al_at(prep, 1)).is_none() {
        if (tail(im).is_none() && ds.is_none()) {
            vec![None, None]
        } else {
            "imap/def bindings in a dump without AIR-L"
        }
    } else if (!al_truthy(&(named))) {
        "csp-v1 imap does not name its AIR-L function"
    } else if af.is_none() {
        concat("csp-v1 imap names no AIR-L function of the dump: ", nm)
    } else if al_truthy(&(xav_air_list_has_id_p(al_at(af, 5), "a64-aead-hw"))) {
        if (tail(tail(im)).is_none() && ds.is_none()) {
            vec![None, None]
        } else {
            "an a64-aead-hw leaf carries no AIR binding"
        }
    } else {
        vec![af, tail(tail(im))]
    }
}

/// Diagnostic for the `(ev 1 ...)` element `ev` of entry `fent` over machine vector `v` (prepared module `prep`), or nil
/// when every csp-v1 record checks.
pub fn xav_a64_csp_check_ev(prep: Vec<Val>, fent: Vec<Val>, ev: Val, v: Vec<Val>) -> Option<String> {
    let sec = if (pairp(ev) && (xav_list_len(ev) >= 3)) {
        xav_a64_csp_find_sec(tail(tail(ev)), None)
    } else {
        "malformed evidence"
    };
    let ok_shape = if pairp(sec) {
        if (xav_list_len(sec) >= 7) {
            if al_truthy(&(fixnump(nth(1, sec)))) {
                if al_truthy(&(fixnump(nth(2, sec)))) {
                    (
                        (nth(1, sec) >= 0) &&
                        (
                            (nth(2, sec) >= -1) &&
                            (
                                (xav_a64_csp_head(nth(3, sec)) == "imap") &&
                                (
                                    (xav_a64_csp_head(nth(4, sec)) == "def") &&
                                    ((nth(5, sec) == vec![sym("use")]) && (xav_a64_csp_head(nth(6, sec)) == "calls"))
                                )
                            )
                        )
                    )
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    if stringp(sec) {
        sec
    } else if (!al_truthy(&(ok_shape))) {
        "malformed (csp-v1 N PEND (imap ...) (def ...) (use) (calls ...) site ...) section"
    } else if (!(xav_a64_csp_calls_shape_err(tail(nth(6, sec)))).is_none()) {
        xav_a64_csp_calls_shape_err(tail(nth(6, sec)))
    } else if (!(xav_a64_csp_sites_shape_err(xav_a64_csp_drop(sec, 7))).is_none()) {
        xav_a64_csp_sites_shape_err(xav_a64_csp_drop(sec, 7))
    } else if (!(xav_a64_csp_def_shape_err(tail(nth(4, sec)))).is_none()) {
        xav_a64_csp_def_shape_err(tail(nth(4, sec)))
    } else {
        let bf = xav_a64_csp_bind_fn(prep, nth(3, sec), tail(nth(4, sec)));
        if stringp(bf) {
            bf
        } else if (!(xav_a64_csp_imap_shape_err(al_at(bf, 1))).is_none()) {
            xav_a64_csp_imap_shape_err(al_at(bf, 1))
        } else {
            xav_a64_csp_check_body(prep, fent, sec, al_at(bf, 0), al_at(bf, 1), v)
        }
    }
}

/// Frame, binding and call checks of a well-formed csp-v1 section `sec` bound to `af` (nil: AIR-free).
// local
fn xav_a64_csp_check_body(prep: Vec<Val>, fent: Vec<Val>, sec: Vec<Val>, af: Val, es: Vec<Val>, v: Vec<Val>) -> Option<String> {
    let n = v.len();
    let nn = nth(1, sec);
    let fr = xav_a64_csp_frame(v);
    let cm = xav_a64_csp_calls_map(tail(nth(6, sec)), HashMap::new());
    let sm = xav_a64_csp_sites_map(xav_a64_csp_drop(sec, 7), HashMap::new());
    if (!((head(fr) == nn) && (tail(fr) == nth(2, sec)))) {
        concat("csp-v1 frame (N ", nn.to_string(), ", PEND ", (nth(2, sec)).to_string(), ") differs from the prologue (N ", head(fr).to_string(), ", PEND ", tail(fr).to_string(), ")")
    } else if ((nn > 0) && (!(nth(1, fent) == nn))) {
        concat("csp-v1 N ", nn.to_string(), " differs from the entry's counted slots ", (nth(1, fent)).to_string())
    } else if stringp(cm) {
        cm
    } else if stringp(sm) {
        sm
    } else if af.is_none() {
        xav_a64_csp_check_full(prep, None, v, cm, sm, None, tail(nth(4, sec)), nn, fent)
    } else {
        let (e1, b) = xav_a64_csp_imap_check(es, af, v);
        if (!e1.is_none()) {
            e1
        } else {
            xav_a64_csp_check_full(prep, af, v, cm, sm, b, tail(nth(4, sec)), nn, fent)
        }
    }
}

/// Call inventory, eligibility, def anchors and the site and token checks of an entry (`af` nil: AIR-free). Every
/// AIR-bearing function takes the full binding (no binding-free fallback): an imap, call or def record the machine code
/// does not match is a rejection.
// local
fn xav_a64_csp_check_full(prep: Vec<Val>, af: Val, v: Vec<Val>, cm: HashMap<Val, Val>, sm: HashMap<Val, Val>, b: Val, ds: Vec<Val>, nn: i64, fent: Vec<Val>) -> Option<String> {
    let n = v.len();
    let ov = (if vecp(b) { al_at(b, 0) } else { apply(vec, xav_a64_csp_nils(n, None)) });
    let (e2, bound) = xav_a64_csp_calls_loop(prep, af, v, 0, n, cm, ov, 0, HashMap::new());
    let sp = xav_a64_csp_spans(v, 0, n, None, None, None, None);
    let e2m = if (e2.is_none() && vecp(af)) {
        xav_a64_csp_missing_calls(prep, af, v, al_at(b, 1), al_at(b, 2), bound, 0)
    } else {
        None
    };
    if (!e2.is_none()) {
        e2
    } else if (!e2m.is_none()) {
        e2m
    } else if (vecp(af) && al_truthy(&(xav_a64_csp_elig_err(prep, af, cm, sm, bound, ov)))) {
        xav_a64_csp_elig_err(prep, af, cm, sm, bound, ov)
    } else if al_truthy(&(xav_a64_csp_sites_loop(v, sp, 0, n, nn, sm, 0, cm, xav_a64_csp_ordinary(prep, af, cm)))) {
        xav_a64_csp_sites_loop(v, sp, 0, n, nn, sm, 0, cm, xav_a64_csp_ordinary(prep, af, cm))
    } else if af.is_none() {
        xav_a64_csp_tokens(prep, None, v, cm, sm, None, HashMap::new(), HashMap::new(), nn, fent, sp, HashMap::new())
    } else {
        let (e3, dm, al) = xav_a64_csp_defs_check(af, v, ov, bound, sp, ds, al_at(b, 1), cm);
        if (!e3.is_none()) {
            e3
        } else {
            xav_a64_csp_tokens(prep, af, v, cm, sm, b, bound, dm, nn, fent, sp, al)
        }
    }
}

/// Map `j -> raw roots` over the safepoint calls of `cm` with an AIR owner in `ov`: the identity-class roots (`eqv`)
/// whose members live across the owner's instruction are all raw (an `l.val.bits` copy of a `val`, no `val` member) or
/// whose class is pointer-free anywhere (a `b1` or a fixnum, mapped to `b1` in the GC names `gcs`): the call leaves
/// their words alone (xav-a64-csp-stale).
// local
fn xav_a64_csp_raw_roots(af: Vec<Val>, cm: HashMap<Val, Val>, ov: Vec<Val>, eqv: HashMap<Val, Val>, gcs: HashMap<Val, Val>) -> HashMap<Val, Val> {
    let li = xav_a64_csp_live_in(af);
    let pf = al_map_fold((|a: HashMap<Val, Val>, nm, ty| -> HashMap<Val, Val> {
        if al_truthy(&(member(al_map_get_or(gcs, xav_a64_csp_root(eqv, nm, 16), None), vec![sym("b1"), sym("tag0")]))) {
            map_put(a, nm, true)
        } else {
            a
        }
    }), HashMap::new(), al_at(af, 3));
    al_map_fold((|m: HashMap<Val, Val>, j: i64, r| -> HashMap<Val, Val> {
        let ow = (if ((j >= 0) && (j < ov.len())) { al_at(ov, j) } else { None });
        if (vecp(ow) && (nth(2, r) == 1)) {
            let ty = xav_list_fold(
                (|t1: HashMap<Val, Val>, nm| -> HashMap<Val, Val> {
                    let rt = xav_a64_csp_root(eqv, nm, 16);
                    if (al_map_get_or(t1, rt, "") == "val") {
                        t1
                    } else {
                        map_put(t1, rt, al_map_get_or(al_at(af, 3), nm, "val"))
                    }
                }),
                HashMap::new(),
                xav_a64_csp_live_across(af, li, al_at(ow, 0), al_at(ow, 1))
            );
            map_put(m, j, al_map_fold((|a: HashMap<Val, Val>, rt, t2| -> HashMap<Val, Val> {
                if ((t2 == "val") &&
                    (!(al_truthy(&(member(al_map_get_or(gcs, rt, None), vec![sym("b1"), sym("tag0")])))))) {
                    a
                } else {
                    map_put(a, rt, true)
                }
            }), pf, ty))
        } else {
            m
        }
    }), HashMap::new(), cm)
}

/// The token abstract interpretation and its check pass (A-CSP-2..6) for one entry.
// local
fn xav_a64_csp_tokens(prep: Vec<Val>, af: Val, v: Vec<Val>, cm: HashMap<Val, Val>, sm: HashMap<Val, Val>, b: Val, bound: HashMap<Val, Val>, dm: HashMap<Val, Val>, nn: i64, fent: Vec<Val>, sp: Vec<Val>, al: HashMap<Val, Val>) -> Option<String> {
    let n = v.len();
    let ov = (if vecp(b) { al_at(b, 0) } else { apply(vec, xav_a64_csp_nils(n, None)) });
    let cfg = xav_a64_csp_cfg(v, (if (xav_list_len(fent) >= 6) { nth(5, fent) } else { None }));
    let nb = (al_at(cfg, 0)).len();
    let facts = al_map_fold((|m: HashMap<Val, Val>, j: i64, r| -> HashMap<Val, Val> {
        map_put(m, j, xav_a64_csp_call_fact(af, r))
    }), HashMap::new(), cm);
    let eqv = xav_a64_csp_eqv(af, al);
    let gcs = xav_a64_csp_gc_names(eqv, af);
    let cdm0 = xav_a64_csp_canon_defs((if dm.contains_key(-2) { map_del(dm, -2) } else { dm }), eqv);
    let cdm = (if vecp(af) { xav_a64_csp_dup_val_defs(af, v, ov, eqv, cdm0, 0, n) } else { cdm0 });
    let cx0 = vec![
        cdm,
        facts,
        (if vecp(af) { al_at(af, 3) } else { None }),
        nn,
        HashMap::new(),
        (if vecp(af) { xav_a64_csp_raw_roots(af, cm, ov, eqv, gcs) } else { HashMap::new() }),
        gcs
    ];
    let li = (if vecp(af) { xav_a64_csp_live_in(af) } else { None });
    let ax = vec![
        af,
        (if vecp(af) { xav_a64_csp_param_ren(al_at(af, 4), 0, 0, None, eqv) } else { None }),
        ov,
        eqv,
        (if vecp(b) { al_at(b, 1) } else { HashMap::new() }),
        v,
        al_map_get_or(dm, -2, HashMap::new()),
        (if vecp(af) { xav_a64_csp_param_tc(al_at(af, 4), 0, 0, 0, None, eqv) } else { None }),
        gcs,
        (if vecp(af) { xav_a64_csp_consts(af) } else { HashMap::new() }),
        li
    ];
    let bstart = if vecp(b) {
        xav_a64_csp_dup_starts(ov, 1, n, xav_a64_csp_bstarts(af, al_at(b, 1)))
    } else {
        HashMap::new()
    };
    let fx0 = xav_a64_csp_fix(v, cfg, cx0, ax, bstart, vec![0], HashMap::new(), HashMap::new(), xav_a64_csp_fix_sweeps());
    let sg = if vecp(fx0) {
        xav_a64_csp_move_names(v, cfg, al_at(fx0, 0), cx0, ax, bstart)
    } else {
        HashMap::new()
    };
    let cx = (if (sg.len() == 0) { cx0 } else { map_put(cx0, 4, sg) });
    let fx = if (sg.len() == 0) {
        fx0
    } else {
        xav_a64_csp_fix(v, cfg, cx, ax, bstart, vec![0], HashMap::new(), HashMap::new(), xav_a64_csp_fix_sweeps())
    };
    let sites = if vecp(fx) {
        al_map_fold((|acc: Vec<Val>, j: i64, r| -> Vec<Val> {
            let ow = al_at(ov, j);
            if (vecp(ow) && (nth(2, r) == 1)) {
                cons(
                    vec![
                        j,
                        al_at(ow, 0),
                        al_at(ow, 1),
                        xav_a64_csp_held_names(xav_a64_csp_state_at(v, cfg, al_at(fx, 0), cx, ax, bstart, j))
                    ],
                    acc
                )
            } else {
                acc
            }
        }), None, cm)
    } else {
        None
    };
    let watch = if vecp(af) {
        xav_a64_csp_watches(af, li, al_at(b, 1), al_at(b, 2), sites, HashMap::new(), eqv, v, al_at(ax, 9), gcs)
    } else {
        HashMap::new()
    };
    let k = vec![nn, xav_a64_csp_pro_map(v, 0, n, None, -1, -1), v, cx, watch];
    if (!vecp(fx)) {
        "the token fixpoint does not converge"
    } else {
        xav_a64_csp_check_blks(v, cfg, al_at(fx, 0), cx, ax, bstart, vec![
            nn,
            al_at(k, 1),
            v,
            al_at(cx, 2),
            watch,
            (if vecp(af) { al_at(ax, 8) } else { HashMap::new() }),
            al_at(ax, 6),
            if vecp(af) {
                xav_list_fold(
                    (|m: HashMap<Val, Val>, p| -> HashMap<Val, Val> {
                        map_put(m, xav_a64_csp_root(eqv, head(p), 16), true)
                    }),
                    HashMap::new(),
                    al_at(af, 4)
                )
            } else {
                HashMap::new()
            }
        ], 0, nb)
    }
}

/// Fresh-word names `J -> ((fresh . token) ...)` from the def anchors on register moves and frame reloads (first
/// fixpoint `ins`): the fresh word `(i . n)` an anchored copy copies is the anchored value's word wherever it flows (its instruction `J = n / 64`
/// computes it), so the second fixpoint names it where `J` writes it (xav-a64-csp-step).
// local
fn xav_a64_csp_move_names(v: Vec<Val>, cfg: Vec<Val>, ins: Vec<Val>, cx: Vec<Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>) -> HashMap<Val, Val> {
    al_map_fold((|m: HashMap<Val, Val>, j: i64, ws| -> HashMap<Val, Val> {
        let op = head(al_at(v, j));
        let st = if al_truthy(&(member(
                op,
                vec![
                    sym("mov-rr"),
                    sym("fmov-dd"),
                    sym("fmov-xd"),
                    sym("fmov-dx"),
                    sym("ldur-x"),
                    sym("ldr-x"),
                    sym("ldur-d"),
                    sym("ldr-d")
                ]
            ))) {
            xav_a64_csp_state_at(v, cfg, ins, cx, ax, bstart, j)
        } else {
            None
        };
        let t0 = if st.is_none() {
            None
        } else {
            xav_a64_csp_copy_src(st, al_at(v, j), (if pairp(ws) { head(tail(head(ws))) } else { -1 }))
        };
        if (pairp(t0) && al_eq(head(t0), sym("i")) && pairp(ws)) {
            let jj = (tail(t0) >> 6);
            map_put(m, jj, cons(cons(t0, head(head(ws))), al_map_get_or(m, jj, None)))
        } else {
            m
        }
    }), HashMap::new(), al_at(cx, 0))
}

/// The state just before instruction `j` (its block's fixpoint in-state run up to `j`), or nil when unreached.
// local
fn xav_a64_csp_state_at(v: Vec<Val>, cfg: Vec<Val>, ins: Vec<Val>, cx: Vec<Val>, ax: Vec<Val>, bstart: HashMap<Val, Val>, j: i64) -> Val {
    let b = al_at(al_at(cfg, 2), j);
    let s0 = (if b.is_none() { None } else { al_at(ins, b) });
    if s0.is_none() {
        None
    } else {
        xav_a64_csp_run_blk(v, al_at(al_at(cfg, 0), b), j, s0, cx, ax, bstart, al_at(al_at(cfg, 0), b))
    }
}

/// GC-safe value names of xav-a64-csp-gc-safe-p: the `val` identity-class roots (xav-a64-csp-val-roots), every `b1`
/// value (0, or 1: a tag-1 word into page 0, outside every heap; mapped to `b1`) and the root of every class holding an
/// `l.fix.word` of a tag-0 word or a value declared a fixnum (xav-a64-csp-fix-names): no heap pointer, mapped to `b1`
/// too (xav-a64-csp-fxk-p).
// local
fn xav_a64_csp_gc_names(eqv: HashMap<Val, Val>, af: Val) -> HashMap<Val, Val> {
    if vecp(af) {
        xav_a64_csp_tag0_prop(
            af,
            eqv,
            xav_a64_csp_entry_fix_names(
                af,
                eqv,
                0,
                16,
                xav_list_fold(
                    (|m: HashMap<Val, Val>, b| -> HashMap<Val, Val> {
                        xav_list_fold(
                            (|m2: HashMap<Val, Val>, pi: Vec<Val>| -> HashMap<Val, Val> {
                                if (pairp(nth(0, pi)) &&
                                    pairp(head(nth(0, pi))) &&
                                    (((nth(1, pi) == "l.fix.word") && al_truthy(&(xav_air_clauses_has_attr_p(nth(3, pi), "tag0")))) ||
                                        al_truthy(&(xav_a64_csp_air_tag0_p(pi))))) {
                                    map_put(m2, xav_a64_csp_root(eqv, head(head(nth(0, pi))), 16), sym("tag0"))
                                } else {
                                    m2
                                }
                            }),
                            m,
                            al_at(b, 3)
                        )
                    }),
                    al_map_fold((|m: HashMap<Val, Val>, nm: String, x| -> HashMap<Val, Val> {
                        map_put(m, xav_a64_csp_root(eqv, nm, 16), sym("tag0"))
                    }), al_map_fold((|m: HashMap<Val, Val>, nm: String, ty| -> HashMap<Val, Val> {
                        if (ty == "b1") {
                            map_put(m, nm, sym("b1"))
                        } else {
                            m
                        }
                    }), xav_a64_csp_val_roots(eqv, al_at(af, 3)), al_at(af, 3)), al_at(af, 11)),
                    al_at(af, 1)
                )
            ),
            3
        )
    } else {
        HashMap::new()
    }
}

/// Token names a GC slot may hold: the identity-class root (xav-a64-csp-eqv) of every `val`-typed value (an
/// `l.fix.word` of a tag-0 word or a re-typing copy reuses its operand's bits).
// local
fn xav_a64_csp_val_roots(eqv: HashMap<Val, Val>, vt: Val) -> HashMap<Val, Val> {
    if mapp(vt) {
        al_map_fold((|m: HashMap<Val, Val>, nm: String, ty| -> HashMap<Val, Val> {
            if (ty == "val") {
                map_put(m, xav_a64_csp_root(eqv, nm, 16), true)
            } else {
                m
            }
        }), HashMap::new(), vt)
    } else {
        HashMap::new()
    }
}

/// Identity classes of `af`: every destination of a one-operand identity instruction (xav-a64-csp-copy-op-p, or
/// `l.fix.word` of a tag-0 word) maps to its operand, extended with the producer's copy bindings `al`; a value's
/// class root (xav-a64-csp-root) names its token.
// local
fn xav_a64_csp_eqv(af: Val, al: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (!vecp(af)) {
        al
    } else {
        xav_list_fold(
            (|m: HashMap<Val, Val>, b| -> HashMap<Val, Val> {
                xav_list_fold(
                    (|m2: HashMap<Val, Val>, pi| -> HashMap<Val, Val> {
                        let vs = xav_a64_csp_uses(pi, None);
                        if (pairp(nth(0, pi)) &&
                            (tail(nth(0, pi))).is_none() &&
                            (xav_list_len(vs) == 1) &&
                            (al_truthy(&(xav_a64_csp_copy_op_p(nth(1, pi)))) ||
                                ((nth(1, pi) == "l.fix.word") && al_truthy(&(xav_air_clauses_has_attr_p(nth(3, pi), "tag0")))))) {
                            map_put(m2, head(head(nth(0, pi))), head(vs))
                        } else {
                            m2
                        }
                    }),
                    m,
                    al_at(b, 3)
                )
            }),
            al,
            al_at(af, 1)
        )
    }
}

/// Def map `dm` (`j -> ((name slot strong-p) ...)`) as the token writes `j -> ((token slot . root-p) ...)`: `(v . ROOT)` for an
/// anchor inside its instruction's own range, the weak `(w . ROOT)` for one in a neighbour its lowering merged into (a
/// weak token proves availability but carries no type), ROOT the name's identity-class root.
// local
fn xav_a64_csp_canon_defs(dm: HashMap<Val, Val>, eqv: HashMap<Val, Val>) -> HashMap<Val, Val> {
    al_map_fold((|m: HashMap<Val, Val>, j: i64, ws| -> HashMap<Val, Val> {
        map_put(m, j, xav_list_fold(
            (|a: Vec<Val>, w| -> Vec<Val> {
                cons(
                    cons(
                        cons(
                            (if al_truthy(&(nth(2, w))) { sym("v") } else { sym("w") }),
                            xav_a64_csp_root(eqv, nth(0, w), 16)
                        ),
                        cons(nth(1, w), (xav_a64_csp_root(eqv, nth(0, w), 16) == nth(0, w)))
                    ),
                    a
                )
            }),
            None,
            ws
        ))
    }), HashMap::new(), dm)
}

/// True when anchor index `j` lies inside the own hot range of the AIR position `ds` = `(bid idx pos)` and the next
/// position of the block has code of its own (an empty next range means a two-instruction fusion whose code, owned by
/// this position, computes the next instruction's result: the binding is then weak).
// local
fn xav_a64_csp_in_own_p(hm: HashMap<Val, Val>, ds: Vec<Val>, j: i64) -> bool {
    let h = al_map_get_or(hm, xav_a64_csp_pk(nth(0, ds), nth(1, ds)), None);
    let h2 = al_map_get_or(hm, xav_a64_csp_pk(nth(0, ds), al_wrap((nth(1, ds) + 1))), None);
    (
        pairp(h) &&
        ((j >= nth(0, h)) && ((j < nth(1, h)) && (!(pairp(h2) && (nth(0, h2) == nth(1, h2))))))
    )
}

/// True when some value of the live set `live` has `nm` as its alias root.
// local
fn xav_a64_csp_live_root_p(live: HashMap<Val, Val>, al: HashMap<Val, Val>, nm: String) -> bool {
    al_map_fold((|acc: bool, k: String, x| -> bool {
        (if al_truthy(&(acc)) { acc } else { (xav_a64_csp_root(al, k, 16) == nm) })
    }), None, live)
}

/// `(g f sp-p)` call fact of call record `r`: result registers kept fresh (one GPR and one FP result for a single-result
/// AIR call, all eight of each otherwise) and whether the call is a safepoint.
// local
fn xav_a64_csp_call_fact(af: Val, r: Vec<Val>) -> Vec<Val> {
    let o = nth(1, r);
    if (vecp(af) && (xav_a64_csp_head(o) == "air")) {
        let pi = xav_a64_csp_air_ins(af, nth(1, o), nth(2, o));
        if (pairp(pi) && (xav_list_len(nth(0, pi)) <= 1)) {
            vec![1, 1, (nth(2, r) == 1)]
        } else {
            vec![8, 8, (nth(2, r) == 1)]
        }
    } else {
        vec![8, 8, (nth(2, r) == 1)]
    }
}

/// Root of value name `nm` through the alias map `al` (at most 16 steps).
// local
fn xav_a64_csp_root(al: HashMap<Val, Val>, nm: String, k: i64) -> String {
    if ((k <= 0) || (!al.contains_key(nm))) {
        nm
    } else {
        xav_a64_csp_root(al, al.get(nm), al_wrap((k - 1)))
    }
}

/// `m` with the start of every duplicate run of the owners ov[j, n) (an instruction owned by a `dup` range whose
/// predecessor is no duplicate of the same block) mapped to its block: control entering the copy enters that block (its
/// edge renames apply there, a pass placed the copy after other code without a label).
// local
fn xav_a64_csp_dup_starts(ov: Vec<Val>, j: i64, n: i64, m: HashMap<Val, Val>) -> HashMap<Val, Val> {
    if (j >= n) {
        m
    } else {
        let o = al_at(ov, j);
        let p = al_at(ov, al_wrap((j - 1)));
        xav_a64_csp_dup_starts(ov, al_wrap((j + 1)), n, if (vecp(o) &&
                (al_at(o, 2) == "dup") &&
                (!(vecp(p) && (al_at(p, 2) == "dup") && (al_at(p, 0) == al_at(o, 0)))) &&
                (!m.contains_key(j))) {
            map_put(m, j, al_at(o, 0))
        } else {
            m
        })
    }
}

/// Map `index -> bid` of the start of every AIR block whose hot ranges hold code (the rename points of the token pass).
// local
fn xav_a64_csp_bstarts(af: Vec<Val>, hm: HashMap<Val, Val>) -> HashMap<Val, Val> {
    xav_list_fold(
        (|m: HashMap<Val, Val>, b| -> HashMap<Val, Val> {
            let bid = al_at(b, 0);
            let h0 = al_map_get_or(hm, xav_a64_csp_pk(bid, 0), None);
            let ht = al_map_get_or(hm, xav_a64_csp_pk(bid, (al_at(b, 6)).len()), None);
            if (pairp(h0) && pairp(ht) && (nth(0, h0) < nth(1, ht)) && (!(m.contains_key(nth(0, h0))))) {
                map_put(m, nth(0, h0), bid)
            } else {
                m
            }
        }),
        HashMap::new(),
        al_at(af, 1)
    )
}

/// Check one verified AArch64 MIR entry `fent` (instruction vector `imap`, liveness CFG `cfg` or nil) against the cold
/// safepoint rules under the prepared dump module `lmod` (xav-a64-csp-prep): (values ok msg). A `-v2` dump rejects an
/// entry without its 7th evidence element before this shard runs, and a `-v1` dump reaches it only with `--legacy-dump`.
pub fn xav_a64_csp_check(fent: Vec<Val>, imap: Val, cfg: Val, lmod: Val) -> (bool, String) {
    if (!(xav_list_len(fent) == 7)) {
        (true, "OK")
    } else {
        let prep = if (vecp(lmod) && (lmod.len() > 1) && al_eq(al_at(lmod, 0), sym("csp-prep"))) {
            lmod
        } else {
            xav_a64_csp_prep(lmod, None, None)
        };
        let ev = nth(6, fent);
        if (al_truthy(&(al_at(prep, 4))) &&
            pairp(ev) &&
            (xav_list_len(ev) >= 3) &&
            (xav_a64_csp_find_sec(tail(tail(ev)), None) == "evidence lacks its (csp-v1 ...) section")) {
            (true, "OK")
        } else {
            let err = xav_a64_csp_check_ev(prep, fent, ev, (if vecp(imap) { imap } else { apply(vec, nth(4, fent)) }));
            if err.is_none() {
                (true, "OK")
            } else {
                (None, concat((nth(0, fent)).to_string(), ": [A-CSP] ", err))
            }
        }
    }
}

