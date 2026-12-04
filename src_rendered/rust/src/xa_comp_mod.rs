// [Alien pure view (rust) | 950 fns, 0 structs | 142 effectful]
// effects: sys-exec=2, xa-jit-call=2, io=8
// Alien semantics helpers used below
// al_truthy(v): false only for nil (0, "", empty vec are true); al_or(a, f): first non-nil
// al_eq(a, b): identity (numbers by value); al_equal: structural; al_at(v, i): string -> byte, i < 0 counts from the end
// al_vec_ref(v, i): negative i counts from the end, out of range is an error
// al_map_get_or(m, k, d): lookup preserving nil; al_vec_get_or(v, i, d): safe indexed get; al_list_head_or(xs, d): head or default
fn al_div(a: i64, b: i64) -> i64 { let q = a / b; if a % b != 0 && ((a < 0) != (b < 0)) { q - 1 } else { q } } // floored
fn al_mod(a: i64, b: i64) -> i64 { let m = a % b; if m != 0 && ((m < 0) != (b < 0)) { m + b } else { m } } // floored
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// List of strings used across compiler-driver symbol, export, and path tables.
pub type XaCompStrList = Vec<String>;

/// Pair of strings used for compiler-driver name/label mappings.
pub type XaCompStrPair = (String, String);

/// Map from string labels or symbols to 64-bit offsets or indices.
pub type XaCompU64Map = HashMap<String, i64>;

/// Generic association list mapping keys of type `k` to values of type `v`.
pub type XaCompAlist<K, V> = Vec<(K, V)>;

/// String-keyed association list alias for compiler-driver tables.
pub type XaCompStrAlist<V> = Vec<(String, V)>;

/// Fixnum-keyed association list alias for compiler-driver tables.
pub type XaCompFxAlist<V> = Vec<(i64, V)>;

/// Checked unary predicate function type used by compiler-driver filters.
pub type XaCompPred<A> = Box<dyn Fn(A) -> bool>;

/// Assign function parameters to available GPRs or frame spill slots (always spilling boxed parameters).
pub fn xa_assign_params(params: Val, regs: Val, boxed: Val, slot: Val, env: Val, locs: Val) -> Val {
    if params.is_none() {
        vec![env, reverse(locs), slot, regs]
    } else {
        let pname = head(params).to_string();
        let isbox = (xa_avl_get(pname, boxed)).is_none().is_none();
        if (isbox.is_none() && regs.is_none().is_none()) {
            xa_assign_param_reg(pname, head(regs), tail(params), tail(regs), boxed, slot, env, locs)
        } else {
            let boxflag = 0;
            if al_truthy(isbox) {
                xa_assign_param_slot(pname, 1, tail(params), regs, boxed, slot, env, locs)
            } else {
                xa_assign_param_slot(pname, 0, tail(params), regs, boxed, slot, env, locs)
            }
        }
    }
}

/// Bind one parameter to a GPR location (`kind 0`) and recurse on the remaining parameters.
pub fn xa_assign_param_reg(pname: Val, reg: Val, rem: Val, rregs: Val, boxed: Val, slot: Val, env: Val, locs: Val) -> Val {
    let loc = vec![0, reg, 0];
    let nenv = cons(cons(pname, loc), env);
    xa_assign_params(rem, rregs, boxed, slot, nenv, cons(loc, locs))
}

/// Bind one parameter to a stack frame slot (`kind 1`, recording its boxed flag) and advance the slot counter.
pub fn xa_assign_param_slot(pname: Val, bflag: Val, rem: Val, regs: Val, boxed: Val, slot: Val, env: Val, locs: Val) -> Val {
    let loc = vec![1, slot, bflag];
    let nenv = cons(cons(pname, loc), env);
    xa_assign_params(rem, regs, boxed, (slot + 1), nenv, cons(loc, locs))
}

/// Populate a lambda's initial lexical environment with closure-captured free-variable slots (`kind 2`).
pub fn xa_add_fvar_env(fspecs: Val, idx: Val, env: Val) -> Val {
    if fspecs.is_none() {
        env
    } else {
        let sp = head(fspecs);
        let nm = head(sp);
        let box_ = tail(sp);
        let loc = vec![2, idx, box_];
        xa_add_fvar_env(tail(fspecs), (idx + 1), cons(cons(nm, loc), env))
    }
}

/// Emit a 3-bit low-tag runtime type check on `reg`, jumping to `rt_err_type` on mismatch.
pub fn xa_emit_tg_tag(reg: Val, scr: Val, tag: Val, acc: Val) -> Val {
    xa_asm(acc, lea_rm(scr, reg, (0 - tag)), test_ri(scr, 7), jcc("ne", "rt_err_type"))
}

/// Emit a tag-5 heap object + header subtag type check on `reg`, jumping to `rt_err_type` on mismatch.
pub fn xa_emit_tg_box_sub(reg: Val, scr: Val, sub: Val, acc: Val) -> Val {
    xa_asm(
        acc,
        xa_emit_tg_tag(reg, scr, 5),
        mov_rm(scr, reg, -5),
        and_ri(scr, 248),
        cmp_ri(scr, sub),
        jcc("ne", "rt_err_type")
    )
}

/// Map a `struct:<name>` type string to its runtime tag symbol name (`__struct_<name>`).
pub fn xa_struct_tag_sym_name(pt: Val) -> Val {
    let low = string_downcase(pt);
    if ((low.len() >= 7) &&
        ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) {
        concat("__struct_", (&low[7..low.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        concat("__struct_", low)
    }
}

/// Emit a struct-tag symbol pointer comparison at `off` against the interned `__struct_*` global slot.
pub fn xa_emit_tg_struct_tag(reg: Val, scr: Val, scr2: Val, off: Val, pt: Val, mod_: Val, acc: Val) -> Val {
    let symnm = xa_struct_tag_sym_name(pt);
    let hit = xa_sb_get(symnm, xa_cmod_xcmsyms(mod_));
    if hit.is_none() {
        acc
    } else {
        let slbl = xa_obj_sym("xsym_", tail(hit), mod_);
        xa_asm(
            acc,
            mov_rm(scr, reg, off),
            mov_rrip(scr2, slbl),
            cmp_rr(scr, scr2),
            jcc("ne", "rt_err_type")
        )
    }
}

/// Emit a runtime type guard for persistent vectors (`vec` subtag 104, length 5, slot 0 == `'__pvec`) that also
/// enforces the `xa-pvec-ok-p` invariants (N-10): a forged pvec never passes a `(pvec T)` parameter/return guard.
pub fn xa_emit_tg_pvec(reg: Val, scr: Val, scr2: Val, lok: Val, mod_: Val, acc: Val) -> Val {
    let hit = (if mod_.is_none() { None } else { xa_sb_get("__pvec", xa_cmod_xcmsyms(mod_)) });
    let b1 = xa_asm(
        acc,
        xa_emit_tg_box_sub(reg, scr, 104),
        mov_rm(scr, reg, 3),
        cmp_ri(scr, 5),
        jcc("ne", "rt_err_type")
    );
    let b2 = if (!hit.is_none()) {
        {
            let slbl = xa_obj_sym("xsym_", tail(hit), mod_);
            xa_asm(b1, mov_rm(scr, reg, 11), mov_rrip(scr2, slbl), cmp_rr(scr, scr2), jcc("ne", "rt_err_type"))
        }
    } else {
        xa_asm(
            b1,
            mov_rm(scr, reg, 11),
            lea_rm(scr2, scr, -3),
            test_ri(scr2, 7),
            jcc("ne", "rt_err_type"),
            mov_rm(scr, scr, 5),
            mov_rm(scr2, scr, 6),
            cmp_ri(scr2, 6),
            jcc("ne", "rt_err_type"),
            mov_rm(scr2, scr, 14),
            shl_ri(scr2, 16),
            shr_ri(scr2, 16),
            mov_ri(scr, 109287429922655),
            cmp_rr(scr2, scr),
            jcc("ne", "rt_err_type")
        )
    };
    xa_emit_tg_pvec_fields(reg, scr, scr2, lok, b2)
}

/// Emit a heap vector check (tag 5, vec subtag 104/120/152, like the `vec` guard) on `reg` using scratch `scr`.
pub fn xa_emit_tg_anyvec(reg: Val, scr: Val, lok: Val, acc: Val) -> Val {
    xa_asm(
        acc,
        xa_emit_tg_tag(reg, scr, 5),
        mov_rm(scr, reg, -5),
        and_ri(scr, 248),
        cmp_ri(scr, 104),
        jcc("e", lok),
        cmp_ri(scr, 120),
        jcc("e", lok),
        cmp_ri(scr, 152),
        jcc("ne", "rt_err_type"),
        label(lok)
    )
}

/// Emit the pvec field checks: `cnt` a non-negative fixnum, `shift` one of 5,10,...,60 (tagged 40..480), `tail` a
/// 32-slot vector and `root` nil or a 32-slot vector; any violation jumps to `rt_err_type`. Local labels derive from
/// the guard's unique label `lok` (a string or a numeric label id).
pub fn xa_emit_tg_pvec_fields(reg: Val, scr: Val, scr2: Val, lok: Val, acc: Val) -> Val {
    let base = concat(".Lpv", lok.to_string());
    let ls = concat(base, "s");
    let lt = concat(base, "t");
    let lr = concat(base, "r");
    let lr1 = concat(base, "q");
    let b1 = xa_asm(
        acc,
        mov_rm(scr, reg, 19),
        test_ri(scr, 7),
        jcc("ne", "rt_err_type"),
        test_rr(scr, scr),
        jcc("s", "rt_err_type"),
        mov_rm(scr, reg, 27)
    );
    let b2 = xa_emit_tg_pvec_shift_loop(scr, 40, ls, b1);
    xa_asm(
        b2,
        jmp("rt_err_type"),
        label(ls),
        mov_rm(scr, reg, 43),
        xa_emit_tg_anyvec(scr, scr2, lt),
        mov_rm(scr2, scr, 3),
        cmp_ri(scr2, 32),
        jcc("ne", "rt_err_type"),
        mov_rm(scr, reg, 35),
        cmp_ri(scr, 7),
        jcc("e", lr),
        xa_emit_tg_anyvec(scr, scr2, lr1),
        mov_rm(scr2, scr, 3),
        cmp_ri(scr2, 32),
        jcc("ne", "rt_err_type"),
        label(lr)
    )
}

/// Emit `cmp scr, v; je ls` for every tagged shift value v = 40, 80, ..., 480 (shift 5..60 in steps of 5).
pub fn xa_emit_tg_pvec_shift_loop(scr: Val, v: Val, ls: Val, acc: Val) -> Val {
    if (v > 480) {
        acc
    } else {
        xa_emit_tg_pvec_shift_loop(scr, (v + 40), ls, xa_asm(acc, cmp_ri(scr, v), jcc("e", ls)))
    }
}

/// Emit runtime type guards for raw `f64`/`i64` structs, boxed structs (length + tag symbol), and ADTs (variant tag range).
pub fn xa_emit_tg_struct(reg: Val, scr: Val, scr2: Val, pt: Val, mod_: Val, acc: Val) -> Val {
    let nf = xa_typ_struct_nf(pt, mod_);
    if numberp(nf) {
        if al_truthy(xa_raw_f64_struct_p(pt, mod_)) {
            xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 120),
                mov_rm(scr, reg, -5),
                shr_ri(scr, 8),
                cmp_ri(scr, (16 + (nf * 8))),
                jcc("ne", "rt_err_type"),
                xa_emit_tg_struct_tag(reg, scr, scr2, 3, pt, mod_)
            )
        } else if al_truthy(xa_raw_i64_struct_p(pt, mod_)) {
            xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 152),
                mov_rm(scr, reg, -5),
                shr_ri(scr, 8),
                cmp_ri(scr, (16 + (nf * 8))),
                jcc("ne", "rt_err_type"),
                xa_emit_tg_struct_tag(reg, scr, scr2, 3, pt, mod_)
            )
        } else {
            xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 104),
                mov_rm(scr, reg, 3),
                cmp_ri(scr, (nf + 1)),
                jcc("ne", "rt_err_type"),
                xa_emit_tg_struct_tag(reg, scr, scr2, 11, pt, mod_)
            )
        }
    } else if al_truthy(xa_adt_type_p(pt, mod_)) {
        let b1 = xa_emit_tg_box_sub(reg, scr, 104, acc);
        let b2 = xa_asm(b1, mov_rm(scr, reg, 3));
        let b3 = xa_asm(b2, cmp_ri(scr, 1));
        let b4 = xa_asm(b3, jcc("b", "rt_err_type"));
        let drec = xa_typ_data_rec(pt, mod_);
        let base = head(drec);
        let nvars = xa_list_len(nth(1, drec));
        xa_asm(
            b4,
            mov_rm(scr, reg, 11),
            test_ri(scr, 7),
            jcc("ne", "rt_err_type"),
            cmp_ri(scr, (base * 8)),
            jcc("l", "rt_err_type"),
            cmp_ri(scr, ((base + nvars) * 8)),
            jcc("ge", "rt_err_type")
        )
    } else {
        acc
    }
}

/// Parameter guard of a raw all-i64 struct constructor / -with- updater: the value must be a fixnum or a bignum that fits
/// in 64 bits. A non-integer raises the same "Type error: expected i64, got <type>" as every other typed i64 field
/// (rt_err_i64_r<reg>); a bignum outside the 64-bit range raises one "i64 overflow" message from every entry point.
pub fn xa_emit_raw_i64_guard(reg: Val, scr: Val, scr2: Val, lok: Val, acc: Val) -> Val {
    let errn = concat("rt_err_i64_r", reg.to_string());
    let lneg = concat(lok, "n");
    xa_asm(
        acc,
        test_ri(reg, 7),
        jcc("e", lok),
        lea_rm(scr, reg, -6),
        test_ri(scr, 7),
        jcc("ne", errn),
        mov_rm(scr, reg, 10),
        cmp_ri(scr, 2),
        jcc("a", "rt_err_i64raw_ovf"),
        jcc("b", lok),
        mov_rm(scr, reg, 18),
        mov_rm(scr2, reg, 2),
        cmp_ri(scr2, 0),
        jcc("l", lneg),
        test_rr(scr, scr),
        jcc("s", "rt_err_i64raw_ovf"),
        jmp(lok),
        label(lneg),
        mov_ri(scr2, -9223372036854775808),
        cmp_rr(scr, scr2),
        jcc("a", "rt_err_i64raw_ovf"),
        label(lok)
    )
}

/// Tail-recursively parse a non-empty unsigned decimal integer string, returning `nil` on invalid characters.
pub fn xa_tg_parse_uint_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        let c = al_at(s, i);
        if ((c >= 48) && (c <= 57)) {
            xa_tg_parse_uint_loop(s, al_wrap((i + 1)), n, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))))
        } else {
            None
        }
    }
}

/// Parse a non-empty unsigned decimal string into an integer, or `nil` if empty or non-decimal.
pub fn xa_tg_parse_uint(s: Val) -> Val {
    if (stringp(s) && (s.len() > 0)) {
        xa_tg_parse_uint_loop(s, 0, s.len(), 0)
    } else {
        None
    }
}

/// Strip one or more leading `"opt:"` prefixes from a normalized optional runtime type string.
pub fn xa_tg_strip_opt_pfx(s: Val) -> Val {
    if (stringp(s) &&
        (s.len() >= 5) &&
        ((&s[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
        xa_tg_strip_opt_pfx((&s[4..s.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    } else {
        s
    }
}

/// Non-optional runtime type guard emitter for fixnums, raw i64s, primitives, futures, tuples, vectors, structs, and ADTs.
pub fn xa_emit_type_guard_nonopt(pt: Val, reg: Val, scr: Val, scr2: Val, lok: Val, allowbig: Val, mod_: Val, acc: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        acc
    } else if (pt == 1) {
        if al_truthy(allowbig) {
            xa_emit_raw_i64_guard(reg, scr, scr2, lok, acc)
        } else {
            let b1 = xa_asm(acc, test_ri(reg, 7));
            xa_asm(b1, jcc("ne", concat("rt_err_i64_r", reg.to_string())))
        }
    } else if (pt == "f64") {
        xa_emit_tg_box_sub(reg, scr, 216, acc)
    } else if (pt == "str") {
        xa_emit_tg_tag(reg, scr, 2, acc)
    } else if (pt == "sym") {
        xa_emit_tg_tag(reg, scr, 3, acc)
    } else if (pt == "pair") {
        xa_emit_tg_tag(reg, scr, 1, acc)
    } else if (pt == "fn") {
        xa_emit_tg_tag(reg, scr, 4, acc)
    } else if (pt == "list") {
        xa_asm(acc, cmp_ri(reg, 7), jcc("e", lok), xa_emit_tg_tag(reg, scr, 1), label(lok))
    } else if (pt == "f64-vec") {
        xa_emit_tg_box_sub(reg, scr, 56, acc)
    } else if (pt == "i64-vec") {
        xa_emit_tg_box_sub(reg, scr, 136, acc)
    } else if (pt == "f32-vec") {
        xa_emit_tg_box_sub(reg, scr, 88, acc)
    } else if (pt == "i32-vec") {
        xa_emit_tg_box_sub(reg, scr, 184, acc)
    } else if (pt == "u8-vec") {
        xa_emit_tg_box_sub(reg, scr, 248, acc)
    } else if (pt == "map") {
        xa_emit_tg_box_sub(reg, scr, 168, acc)
    } else if (pt == "slice") {
        xa_emit_tg_box_sub(reg, scr, 200, acc)
    } else if (pt == "pid") {
        xa_emit_tg_box_sub(reg, scr, 72, acc)
    } else if (pt == "future") {
        xa_emit_tg_box_sub(reg, scr, 176, acc)
    } else if (pt == "vec") {
        xa_asm(
            acc,
            xa_emit_tg_tag(reg, scr, 5),
            mov_rm(scr, reg, -5),
            and_ri(scr, 248),
            cmp_ri(scr, 104),
            jcc("e", lok),
            cmp_ri(scr, 120),
            jcc("e", lok),
            cmp_ri(scr, 152),
            jcc("ne", "rt_err_type"),
            label(lok)
        )
    } else if (pt == "pvec") {
        xa_emit_tg_pvec(reg, scr, scr2, lok, mod_, acc)
    } else if (stringp(pt) &&
        (pt.len() >= 5) &&
        ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "tup:")) {
        let n = xa_tg_parse_uint((&pt[4..pt.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
        if n.is_none() {
            acc
        } else {
            xa_asm(
                acc,
                xa_emit_tg_box_sub(reg, scr, 104),
                mov_rm(scr, reg, 3),
                cmp_ri(scr, n),
                jcc("ne", "rt_err_type")
            )
        }
    } else if stringp(pt) {
        xa_emit_tg_struct(reg, scr, scr2, pt, mod_, acc)
    } else {
        acc
    }
}

/// Core emitter for declared parameter/return runtime type guards across fixnums, raw i64s, primitives, futures, tuples, optionals, vectors, structs, and ADTs.
pub fn xa_emit_type_guard_core(pt: Val, reg: Val, scr: Val, scr2: Val, lok: Val, allowbig: Val, mod_: Val, acc: Val) -> Val {
    if (stringp(pt) &&
        (pt.len() >= 5) &&
        ((&pt[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:")) {
        let inner = xa_tg_strip_opt_pfx(pt);
        if ((inner == "") || (inner == "any") || (inner == "bool")) {
            acc
        } else {
            let inner_pt = (if (inner == "i64") { 1 } else { inner });
            let inner_lok = (if stringp(lok) { concat(lok, "o") } else { al_wrap((lok + 536870912)) });
            let b1 = xa_asm(acc, cmp_ri(reg, 7), jcc("e", lok));
            let b2 = xa_emit_type_guard_nonopt(inner_pt, reg, scr, scr2, inner_lok, None, mod_, b1);
            xa_asm(b2, label(lok))
        }
    } else {
        xa_emit_type_guard_nonopt(pt, reg, scr, scr2, lok, allowbig, mod_, acc)
    }
}

/// Emit a labeled runtime type guard for a single function parameter at entry, choosing non-clobbering scratch registers.
pub fn xa_emit_param_type_guard(pt: Val, reg: Val, idx: Val, flbl: Val, allowbig: Val, mod_: Val, acc: Val) -> Val {
    if (pt.is_none() || (pt == 0) || (pt == "bool")) {
        acc
    } else {
        let scr = (if (reg == 0) { 11 } else { 0 });
        let scr2 = (if (reg == 0) { 7 } else { 11 });
        let lok = xa_cat3(flbl, "_tg", idx.to_string());
        xa_emit_type_guard_core(pt, reg, scr, scr2, lok, allowbig, mod_, acc)
    }
}

/// Detect whether a call-free `-O2` self-TCO function allocates parameters into caller-saved `r8`/`r9`/`r11` (and not leaf `r10`).
pub fn xa_parlocs_has_ext_nonleaf_p(parlocs: Val, hasext: Val, has10: Val) -> Val {
    if parlocs.is_none() {
        (if al_truthy(hasext) { has10.is_none() } else { None })
    } else {
        let loc = head(parlocs);
        if (head(loc) == 0) {
            let r = nth(1, loc);
            let nh10 = (if al_truthy(has10) { has10 } else { (r == 10) });
            let nhext = (if al_truthy(hasext) { hasext } else { ((r == 8) || ((r == 9) || (r == 11))) });
            xa_parlocs_has_ext_nonleaf_p(tail(parlocs), nhext, nh10)
        } else {
            xa_parlocs_has_ext_nonleaf_p(tail(parlocs), hasext, has10)
        }
    }
}

/// Run all parameter entry type guards on System V argument registers before moving arguments into their home locations.
pub fn xa_emit_param_guards_pass(ptypes: Val, idx: Val, flbl: Val, allowbig: Val, mod_: Val, acc: Val, arity: Val) -> Val {
    if (idx >= arity) {
        acc
    } else {
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        let reg = xa_arg_reg(idx);
        let b1 = xa_emit_param_type_guard(pt, reg, idx, flbl, allowbig, mod_, acc);
        xa_emit_param_guards_pass(rpt, (idx + 1), flbl, allowbig, mod_, b1, arity)
    }
}

/// Map parameter index to its staged source register (`r10` for arg 4, `rax` for arg 5) when `r8`/`r9` are used as parameter homes.
pub fn xa_cf_src_reg(idx: Val) -> Val {
    if (idx == 4) {
        10
    } else if (idx == 5) {
        0
    } else {
        xa_arg_reg(idx)
    }
}

/// Move staged arguments into their call-free extended parameter homes after preserving `r8`/`r9`.
pub fn xa_emit_param_stores_cf(parlocs: Val, idx: Val, acc: Val) -> Val {
    if parlocs.is_none() {
        acc
    } else {
        let b1 = xa_emit_store_loc_acc(head(parlocs), xa_cf_src_reg(idx), acc);
        xa_emit_param_stores_cf(tail(parlocs), (idx + 1), b1)
    }
}

/// Emit function-entry parameter type guards and stores from System V regs (0..5) and thread-local extra-arg slots (`gs:[512+]`).
pub fn xa_emit_param_entry_typed(parlocs: Val, ptypes: Val, idx: Val, flbl: Val, allowbig: Val, mod_: Val, acc: Val) -> Val {
    if ((idx == 0) &&
        (xa_list_len(parlocs) <= 6) &&
        al_truthy(xa_parlocs_has_ext_nonleaf_p(parlocs, None, None))) {
        let arity = xa_list_len(parlocs);
        let b1 = xa_emit_param_guards_pass(ptypes, 0, flbl, allowbig, mod_, acc, arity);
        let b2 = (if (arity >= 5) { xa_asm(b1, mov_rr(10, 8)) } else { b1 });
        let b3 = (if (arity >= 6) { xa_asm(b2, mov_rr(0, 9)) } else { b2 });
        xa_emit_param_stores_cf(parlocs, 0, b3)
    } else if parlocs.is_none() {
        acc
    } else {
        let loc = head(parlocs);
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if (idx < 6) {
            let reg = xa_arg_reg(idx);
            let __th_1 = acc;
            let __th_2 = xa_emit_param_type_guard(pt, reg, idx, flbl, allowbig, mod_, __th_1);
            let __th_3 = xa_emit_store_loc_acc(loc, reg, __th_2);
            xa_emit_param_entry_typed(tail(parlocs), rpt, (idx + 1), flbl, allowbig, mod_, __th_3)
        } else {
            let xidx = (idx - 6);
            if (xidx >= 1024) {
                panic!("{}", "Too many function parameters (max 1030)");
            } else {
                let x8 = (xidx * 8);
                let xoff = (512 + x8);
                xa_asm(
                    acc,
                    mov_rgs(11, 0),
                    mov_rm(0, 11, xoff),
                    xa_emit_param_type_guard(pt, 0, idx, flbl, allowbig, mod_),
                    xa_emit_store_loc_acc(loc, 0),
                    xa_emit_param_entry_typed(tail(parlocs), rpt, (idx + 1), flbl, allowbig, mod_)
                )
            }
        }
    }
}

/// Emit unchecked function-entry parameter stores (used by `$u` unchecked entries after guards already ran).
pub fn xa_emit_param_entry(parlocs: Val, idx: Val, acc: Val) -> Val {
    xa_emit_param_entry_typed(parlocs, None, idx, "", None, None, acc)
}

/// Append a single parameter-entry move into a GPR, unboxed XMM (`movsd [reg+3]`), `rsp`-relative slot, or `rbp` frame slot.
pub fn xa_emit_store_loc_acc(loc: Val, reg: Val, acc: Val) -> Val {
    let kind = head(loc);
    let idx = nth(1, loc);
    if (kind == 0) {
        xa_asm(acc, mov_rr(idx, reg))
    } else if (kind == 3) {
        cons(vec![95, idx, reg, 3], acc)
    } else if (kind == 4) {
        xa_asm(acc, mov_mr(4, (idx * 8), reg))
    } else {
        xa_asm(acc, mov_mr(5, xa_slot_off(idx), reg))
    }
}

/// Clear the thread-local extra-argument count (`gs:[200]`) after copying arguments beyond index 5.
pub fn xa_emit_reset_extra(arity: Val, acc: Val) -> Val {
    if (arity <= 6) {
        acc
    } else {
        let buf = xa_asm(acc, mov_ri(0, 0));
        xa_asm(buf, mov_gsr(200, 0))
    }
}

/// Look up a function's original uninstrumented body in the module table (used when `--trace` wraps the compiled body).
pub fn xa_orig_fn_body(fname: Val, body: Val, mod_: Val) -> Val {
    if (fname.len() == 0) {
        body
    } else {
        let fhit = xa_sb_get(fname, xa_cmod_xcmfuns(mod_));
        if fhit.is_none() {
            body
        } else {
            nth(3, tail(fhit))
        }
    }
}

/// Check whether a single-expression body is an internal `__xa_raw_i64_ref` getter (which may return a bignum outside fixnum range).
pub fn xa_body_is_raw_i64_ref_p(body: Val) -> Val {
    if (pairp(body) && tail(body).is_none()) {
        let e = head(body);
        (pairp(e) && (symbolp(head(e)) && (head(e).to_string() == "__xa_raw_i64_ref")))
    } else {
        None
    }
}

/// Check whether a named function is a raw `i64` struct field getter whose return value can promote to a bignum.
pub fn xa_fn_returns_raw_i64_p(fname: Val, mod_: Val) -> Val {
    let fhit = xa_sb_get(fname, xa_cmod_xcmfuns(mod_));
    if fhit.is_none() {
        None
    } else {
        xa_body_is_raw_i64_ref_p(nth(3, tail(fhit)))
    }
}

/// Identify generated raw `i64` struct constructors and `-with-` updaters whose `i64` parameters accept 64-bit bignums.
pub fn xa_body_is_raw_i64_ctor_p(fname: Val, body: Val, mod_: Val) -> Val {
    if (xa_raw_i64_struct_p(xa_typ_fn_ret(fname, mod_), mod_)).is_none() {
        None
    } else if (pairp(body) && tail(body).is_none()) {
        let e = head(body);
        if (pairp(e) && symbolp(head(e))) {
            let hn = head(e).to_string();
            if (hn == "__xa_raw_i64_struct") {
                true
            } else if (hn == "vec-set") {
                (
                    (xa_list_len(tail(e)) == 3) &&
                    (symbolp(nth(1, e)) && (numberp(nth(2, e)) && symbolp(nth(3, e))))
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
}

/// Seed the initial static type/fixnum table for function parameters from inferred fixnum flags and declared parameter types.
pub fn xa_seed_param_fix_loop(pnames: Val, flags: Val, typs: Val, mset: Val, allowbig: Val, acc: Val) -> Val {
    if pnames.is_none() {
        acc
    } else {
        let pn = head(pnames);
        let fp_flag = (if flags.is_none() { 0 } else { head(flags) });
        let decl_type = (if typs.is_none() { None } else { head(typs) });
        let rem_flags = (if flags.is_none() { None } else { tail(flags) });
        let rem_typs = (if typs.is_none() { None } else { tail(typs) });
        let ismut = (!(xa_avl_get(pn, mset)).is_none());
        let val = (if al_truthy(ismut) { 0 } else { (if ((!decl_type.is_none()) && (!(decl_type == 0))) { (if (al_truthy(allowbig) && (decl_type == 1)) { 0 } else { decl_type }) } else { (if ((fp_flag == 1) && allowbig.is_none()) { 1 } else { 0 }) }) });
        let ent = cons(pn, val);
        xa_seed_param_fix_loop(tail(pnames), rem_flags, rem_typs, mset, allowbig, cons(ent, acc))
    }
}

/// Seed initial FBIP unique-ownership entries (`__u:<param>`) at arena depth 0 for immutable `!`-annotated parameters.
pub fn xa_seed_uniq_param_fix_loop(pnames: Val, puniqs: Val, mset: Val, acc: Val) -> Val {
    if (pnames.is_none() || puniqs.is_none()) {
        acc
    } else {
        let pn = head(pnames);
        let ub = head(puniqs);
        let nacc = if ((!ub.is_none()) && (xa_avl_get(pn, mset)).is_none()) {
            cons(cons(concat("__u:", pn), cons(ub, 0)), acc)
        } else {
            acc
        };
        xa_seed_uniq_param_fix_loop(tail(pnames), tail(puniqs), mset, nacc)
    }
}

/// Look up a function's uniqueness signature in `utbl` and add its unique-parameter entries to the initial fix map.
pub fn xa_seed_uniq_param_fix(fname: Val, pnames: Val, mset: Val, mod_: Val, acc: Val) -> Val {
    let uhit = xa_uq_utbl_get(fname, xa_cmod_utbl(mod_));
    if (uhit.is_none() || tail(uhit).is_none()) {
        acc
    } else {
        xa_seed_uniq_param_fix_loop(pnames, head(tail(uhit)), mset, acc)
    }
}

/// Build the complete initial flow-sensitive type and uniqueness fact table for compiling a function body.
pub fn xa_seed_param_fix(fname: Val, pnames: Val, mset: Val, allowbig: Val, mod_: Val) -> Val {
    if (fname.len() == 0) {
        None
    } else {
        let hit = xa_sb_get(fname, xa_cmod_xcmfixparams(mod_));
        let flags = (if hit.is_none() { None } else { tail(hit) });
        let typs = xa_typ_fn_params(fname, mod_);
        let base = if (flags.is_none() && typs.is_none()) {
            None
        } else {
            xa_seed_param_fix_loop(pnames, flags, typs, mset, allowbig, None)
        };
        xa_seed_uniq_param_fix(fname, pnames, mset, mod_, base)
    }
}

/// Construct a placeholder lexical environment for a parameter list to support static return-type and call-free pre-checks.
pub fn xa_mk_dummy_env(pnames: Val, acc: Val) -> Val {
    if pnames.is_none() {
        acc
    } else {
        xa_mk_dummy_env(tail(pnames), cons(cons(head(pnames), vec![0, 0, 0]), acc))
    }
}

/// Determine whether a function needs a runtime return-type guard or whether static inference already proves its declared return type.
pub fn xa_fn_ret_guard_type(fname: Val, params: Val, body: Val, origbody: Val, mset: Val, allowbig: Val, mod_: Val) -> Val {
    if ((fname.len() == 0) || body.is_none()) {
        None
    } else {
        let rt = xa_typ_fn_ret(fname, mod_);
        if (rt.is_none() || (rt == 0) || (rt == "bool")) {
            None
        } else if ((rt == 1) && al_truthy(xa_body_is_raw_i64_ref_p(origbody))) {
            None
        } else {
            let pnames = xa_param_names_list(params, None);
            let pfix = xa_seed_param_fix(fname, pnames, mset, allowbig, mod_);
            let env = xa_mk_dummy_env(pnames, None);
            let tctx = make_xa_fnctx(fname, "", env, None, 0, 0, None, None, pnames, mset, None, None, 0, pfix);
            let bty = xa_expr_type(xa_type_last_expr(body), tctx, mod_);
            if (bty == rt) {
                None
            } else {
                rt
            }
        }
    }
}

/// Predicate checking whether calling/inlining a function requires enforcing a runtime return-type guard.
pub fn xa_fn_needs_ret_guard_p(fname: Val, mod_: Val) -> Val {
    let rt = xa_typ_fn_ret(fname, mod_);
    if (rt.is_none() || (rt == 0) || (rt == "bool")) {
        None
    } else {
        let fhit = xa_sb_get(fname, xa_cmod_xcmfuns(mod_));
        if fhit.is_none() {
            None
        } else {
            let frec = tail(fhit);
            let params = nth(2, frec);
            let body = nth(3, frec);
            let mset = nth(2, xa_analyze_fn_body_with(params, body));
            let allowbig = xa_body_is_raw_i64_ctor_p(fname, body, mod_);
            (!(xa_fn_ret_guard_type(fname, params, body, body, mset, allowbig, mod_)).is_none())
        }
    }
}

/// Emit function-entry profiling instrumentation incrementing the call counter and recording entry RDTSC at `[rsp]`.
pub fn xa_emit_prof_entry(fname: Val, mod_: Val, acc: Val) -> Val {
    if xa_cmod_xcmprof(mod_).is_none() {
        acc
    } else if (fname.len() == 0) {
        acc
    } else {
        let hit = xa_sb_get(fname, xa_cmod_xcmfuns(mod_));
        if hit.is_none() {
            acc
        } else {
            let fid = head(tail(hit));
            let clbl = xa_cat3("xpc_", fid.to_string(), "_c");
            xa_asm(
                acc,
                mov_rrip(10, clbl),
                add_ri(10, 1),
                mov_ripr(clbl, 10),
                rdtsc(),
                shl_ri(2, 32),
                or_rr(0, 2),
                mov_mr(4, 0, 0)
            )
        }
    }
}

/// Emit function-entry sandbox fuel decrement and stack-limit check into an accumulator.
pub fn xa_emit_sandbox_fuel(mod_: Val, acc: Val) -> Val {
    if xa_cmod_sandbox_p(mod_).is_none() {
        acc
    } else {
        xa_asm(
            acc,
            mov_rgs(0, 328),
            sub_ri(0, 1),
            mov_gsr(328, 0),
            jcc("l", "rt_sandbox_fuel_err"),
            mov_rgs(0, 504),
            cmp_rr(4, 0),
            jcc("be", "rt_sb_stack_err")
        )
    }
}

/// Emit a non-sandbox stack-overflow check comparing `rsp` against `gs:[504]` at function entry.
pub fn xa_emit_prologue_stack_guard(mod_: Val, acc: Val) -> Val {
    if al_truthy(xa_cmod_sandbox_p(mod_)) {
        acc
    } else {
        xa_asm(acc, mov_rgs(11, 504), cmp_rr(4, 11), jcc("be", "rt_sb_stack_err"))
    }
}

/// Sandbox stack budget: reject huge frames (> 4096 slots) at compile time and before the frame
/// is built check that rsp minus the frame size stays above gs:[65472] (the 16 MiB sandbox stack
/// limit published by rt_b_xa_jit_sandbox); r11 is dead at function entry.
pub fn xa_emit_sandbox_stackchk(mod_: Val, nslots: Val, acc: Val) -> Val {
    if xa_cmod_sandbox_p(mod_).is_none() {
        acc
    } else if (nslots > 4096) {
        panic!("{}", "Sandbox frame size limit exceeded");
    } else {
        xa_asm(
            acc,
            mov_rgs(11, 65472),
            add_ri(11, (8 * (nslots + 4))),
            cmp_rr(4, 11),
            jcc("be", "rt_sb_stack_err")
        )
    }
}

/// Dispatch a non-leaf function or lambda to `xa-compile-fn-setup` (reserving frame slot 0 for a lambda's closure pointer).
pub fn xa_compile_fn_nonleaf(flbl: Val, fname: Val, params: Val, body: Val, fspecs: Val, islam: Val, boxed: Val, cset: Val, mset: Val, mod_: Val) -> Val {
    if al_truthy(islam) {
        xa_compile_fn_setup(flbl, fname, params, body, fspecs, true, boxed, cset, mset, 1, mod_)
    } else {
        xa_compile_fn_setup(flbl, fname, params, body, fspecs, None, boxed, cset, mset, 0, mod_)
    }
}

/// Extract the list of captured free-variable names from a lambda's `(name . boxed)` free-variable spec list.
pub fn xa_fspecs_names(fspecs: Val, acc: Val) -> Val {
    if fspecs.is_none() {
        reverse(acc)
    } else {
        xa_fspecs_names(tail(fspecs), cons(head(head(fspecs)), acc))
    }
}

/// Partition a `$f64` ABI function's parameters into GPR parameters and unboxed XMM `f64` parameters with their ABI indices.
pub fn xa_f64abi_split_params(params: Val, ptypes: Val, idx: Val, gidx: Val, fidx: Val, gprs: Val, f64s: Val) -> Val {
    if params.is_none() {
        cons(reverse(gprs), reverse(f64s))
    } else {
        let pn = head(params).to_string();
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if (pt == "f64") {
            xa_f64abi_split_params(tail(params), rpt, (idx + 1), gidx, (fidx + 1), gprs, cons(vec![pn, idx, fidx], f64s))
        } else {
            xa_f64abi_split_params(tail(params), rpt, (idx + 1), (gidx + 1), fidx, cons(vec![pn, pt, idx, gidx], gprs), f64s)
        }
    }
}

/// Allocate `rsp`-relative slots for unboxed `f64` parameters and emit entry stores from `xmm0..k-1`.
pub fn xa_f64abi_bind_f64s(f64s: Val, slot: Val, env: Val, fix: Val, acc: Val) -> Val {
    if f64s.is_none() {
        vec![env, fix, slot, acc]
    } else {
        let it = head(f64s);
        let pn = nth(0, it);
        let fidx = nth(2, it);
        let loc = vec![4, slot, 0];
        let nacc = xa_asm(acc, movsd_mx(4, (slot * 8), fidx));
        xa_f64abi_bind_f64s(tail(f64s), (slot + 1), cons(cons(pn, loc), env), cons(cons(pn, "f64"), fix), nacc)
    }
}

/// Allocate `rsp`-relative slots for GPR parameters of a `$f64` ABI function and emit entry stores from System V regs.
pub fn xa_f64abi_bind_gprs(gprs: Val, slot: Val, env: Val, fix: Val, acc: Val) -> Val {
    if gprs.is_none() {
        vec![env, fix, slot, acc]
    } else {
        let it = head(gprs);
        let pn = nth(0, it);
        let pt = nth(1, it);
        let gidx = nth(3, it);
        let loc = vec![4, slot, 0];
        let ft = (if (pt.is_none() || (pt == 0) || (pt == "bool")) { 0 } else { pt });
        let nacc = xa_asm(acc, mov_mr(4, (slot * 8), xa_arg_reg(gidx)));
        xa_f64abi_bind_gprs(tail(gprs), (slot + 1), cons(cons(pn, loc), env), cons(cons(pn, ft), fix), nacc)
    }
}

/// Build the parameter-location vector in source parameter order from a `$f64` ABI lexical environment.
pub fn xa_f64abi_order_parlocs(params: Val, env: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let loc = xa_lex_lookup(head(params).to_string(), env);
        xa_f64abi_order_parlocs(tail(params), env, cons(loc, acc))
    }
}

/// Emit the boxed-wrapper stub instructions unboxing tagged `f64` arguments into `xmm0..k-1` before calling `$f64`.
pub fn xa_f64abi_emit_unbox_f64s(f64s: Val, acc: Val) -> Val {
    if f64s.is_none() {
        acc
    } else {
        let it = head(f64s);
        let oidx = nth(1, it);
        let fidx = nth(2, it);
        xa_f64abi_emit_unbox_f64s(tail(f64s), xa_asm(acc, movsd_xm(fidx, xa_arg_reg(oidx), 3)))
    }
}

/// Compact remaining GPR arguments into contiguous System V registers for the boxed-to-`$f64` wrapper stub.
pub fn xa_f64abi_emit_pack_gprs(gprs: Val, acc: Val) -> Val {
    if gprs.is_none() {
        acc
    } else {
        let it = head(gprs);
        let oidx = nth(2, it);
        let gidx = nth(3, it);
        let nacc = (if (oidx == gidx) { acc } else { xa_asm(acc, mov_rr(xa_arg_reg(gidx), xa_arg_reg(oidx))) });
        xa_f64abi_emit_pack_gprs(tail(gprs), nacc)
    }
}

/// Scan compiled `$f64` ABI IR for `call` instructions (opcode 9) to decide whether 16-byte stack alignment padding is needed.
pub fn xa_f64abi_ir_has_calls_p(insts: Val) -> Val {
    if insts.is_none() {
        None
    } else if (head(head(insts)) == 9) {
        true
    } else {
        xa_f64abi_ir_has_calls_p(tail(insts))
    }
}

/// Emit deferred tail-call trampolines that deallocate the frameless `$f64` stack frame before jumping to callee `$f64` entries.
pub fn xa_f64abi_emit_thunks(thunks: Val, framesz: Val, acc: Val) -> Val {
    if thunks.is_none() {
        acc
    } else {
        let it = head(thunks);
        let b1 = xa_asm(acc, label(head(it)));
        xa_asm(
            (if (framesz > 0) { xa_asm(b1, add_ri(4, framesz)) } else { b1 }),
            jmp(tail(it)),
            xa_f64abi_emit_thunks(tail(thunks), framesz)
        )
    }
}

/// Compile an `-O2` dual-entry `$f64` function: guarded boxed wrapper (`flbl`/`flbl$u`) plus unboxed XMM body (`flbl$f64`).
pub fn xa_compile_f64abi_fn(flbl: Val, fname: Val, params: Val, body: Val, mod_: Val) -> Val {
    let ptypes = xa_typ_fn_params(fname, mod_);
    let arity = xa_list_len(params);
    let pnames = xa_param_names_list(params, None);
    let sp = xa_f64abi_split_params(params, ptypes, 0, 0, 0, None, None);
    let gprs = head(sp);
    let f64s = tail(sp);
    let bf = xa_f64abi_bind_f64s(f64s, 0, None, None, None);
    let bg = xa_f64abi_bind_gprs(gprs, nth(2, bf), nth(0, bf), nth(1, bf), nth(3, bf));
    let env1 = nth(0, bg);
    let pfix = xa_seed_uniq_param_fix(fname, pnames, None, mod_, nth(1, bg));
    let nslot0 = nth(2, bg);
    let psavecode = reverse(nth(3, bg));
    let parlocs = xa_f64abi_order_parlocs(params, env1, None);
    let bodylbl = concat(flbl, "$f64_body");
    let retlbl = concat(flbl, "$f64_ret");
    let ctx0 = make_xa_fnctx(
        fname,
        bodylbl,
        env1,
        parlocs,
        nslot0,
        nslot0,
        None,
        None,
        pnames,
        None,
        None,
        None,
        0,
        pfix
    );
    let savedcode = xa_cmod_xcmcode(mod_);
    let savedcold = xa_cmod_xcmcold(mod_);
    let bmod0 = xa_cmod_upd(mod_, _code, None, _cold, None);
    let res = xa_cg_f64abi_fn(body, retlbl, ctx0, bmod0);
    let ctxf = head(res);
    let thunks = nth(1, res);
    let bmod1 = nth(2, res);
    let bodycode = reverse(xa_cmod_xcmcode(bmod1));
    let coldcode = reverse(xa_cmod_xcmcold(bmod1));
    let mx = xa_fnctx_xfcmaxslot(ctxf);
    let hascalls = al_or(xa_f64abi_ir_has_calls_p(bodycode), || xa_f64abi_ir_has_calls_p(coldcode));
    let slots = (if (al_truthy(hascalls) && (al_mod(mx, 2) == 0)) { (mx + 1) } else { mx });
    let framesz = (slots * 8);
    let f64lbl = concat(flbl, "$f64");
    let buf = xa_asm(savedcode, label(flbl));
    let buf_2 = xa_emit_param_guards_pass(ptypes, 0, flbl, None, bmod1, buf, arity);
    let buf_3 = xa_asm(buf_2, label(concat(flbl, "$u")));
    let buf_4 = xa_f64abi_emit_unbox_f64s(f64s, buf_3);
    let buf_5 = xa_f64abi_emit_pack_gprs(gprs, buf_4);
    let buf_6 = xa_asm(buf_5, sub_ri(4, 8));
    let buf_7 = xa_asm(buf_6, call(f64lbl));
    let buf_8 = xa_asm(buf_7, add_ri(4, 8));
    let buf_9 = xa_asm(buf_8, jmp("rt_f64_box"));
    let buf_10 = xa_asm(buf_9, align16());
    let buf_11 = xa_asm(buf_10, label(f64lbl));
    let buf_12 = xa_emit_prologue_stack_guard(bmod1, buf_11);
    let buf_13 = (if (framesz > 0) { xa_asm(buf_12, sub_ri(4, framesz)) } else { buf_12 });
    let buf_14 = xa_rev_prepend(psavecode, buf_13);
    let buf_15 = xa_asm(buf_14, label(bodylbl));
    let buf_16 = xa_rev_prepend(bodycode, buf_15);
    let buf_17 = xa_asm(buf_16, label(retlbl));
    let buf_18 = (if (framesz > 0) { xa_asm(buf_17, add_ri(4, framesz)) } else { buf_17 });
    let buf_19 = xa_asm(buf_18, ret());
    let buf_20 = xa_f64abi_emit_thunks(reverse(thunks), framesz, buf_19);
    let buf_21 = xa_rev_prepend(coldcode, buf_20);
    xa_cmod_upd(bmod1, _code, buf_21, _cold, savedcold, _o2, xa_cmod_xcmo2(mod_))
}

/// Top-level function/lambda compiler routing to charstr stubs, `$f64` dual-entry, leaf (`-O1`/`-O2`), or full frame setup.
pub fn xa_compile_fn_common(flbl: Val, fname: Val, params: Val, body: Val, fspecs: Val, islam: Val, mod_: Val) -> Val {
    if (fname == "xa-std-lparen") {
        xa_emit_charstr_fn(flbl, 33600, mod_)
    } else if (fname == "xa-std-rparen") {
        xa_emit_charstr_fn(flbl, 33608, mod_)
    } else {
        let fres = xa_analyze_fn_body_with(xa_append_fast(params, xa_fspecs_names(fspecs, None)), body);
        let boxed = head(fres);
        let cset = nth(1, fres);
        let mset = nth(2, fres);
        if boxed.is_none().is_none() {
            panic!("{}", "Pure error: TAG_CELL mutable closure box is not supported");
        } else if al_truthy(xa_cmod_sandbox_p(mod_)) {
            xa_compile_fn_nonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod_)
        } else {
            let profon = (if al_truthy(xa_cmod_xcmprof(mod_)) { (fname.len() > 0) } else { None });
            if (profon.is_none() &&
                al_truthy(xa_cmod_o2_p(mod_)) &&
                islam.is_none() &&
                boxed.is_none() &&
                cset.is_none() &&
                (xa_cmod_xcmobjpfx(mod_).len() == 0) &&
                xa_cmod_retguard(mod_).is_none() &&
                xa_cmod_contracts_p(mod_).is_none() &&
                al_truthy(xa_o2_fn_f64abi_p(fname, mod_))) {
                xa_compile_f64abi_fn(flbl, fname, params, body, mod_)
            } else {
                let isxmm = xa_xmm_tco_eligible_p(fname, params, body, mset, boxed, mod_);
                if (profon.is_none() && al_truthy(xa_cmod_o2_p(mod_))) {
                    if (isxmm.is_none() &&
                        al_truthy(xa_is_leaf_fn_o2_p(fname, params, body, mset, cset, islam, xa_cmod_xcmfuns(mod_)))) {
                        xa_compile_leaf_fn_o2(flbl, fname, params, body, mod_)
                    } else {
                        xa_compile_fn_nonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod_)
                    }
                } else {
                    let isleaf = if profon.is_none() {
                        if isxmm.is_none() {
                            xa_is_leaf_fn_p(params, body, mset, cset, islam, xa_cmod_xcmfuns(mod_))
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    if al_truthy(isleaf) {
                        xa_compile_leaf_fn(flbl, fname, params, body, mod_)
                    } else {
                        xa_compile_fn_nonleaf(flbl, fname, params, body, fspecs, islam, boxed, cset, mset, mod_)
                    }
                }
            }
        }
    }
}

/// Encode an optional return-type guard into the module's `o2` metadata word for expression codegen.
pub fn xa_o2_retguard_o2val(rg: Val, mod_: Val) -> Val {
    if rg.is_none() {
        xa_cmod_xcmo2(mod_)
    } else {
        xa_cmod_xcmo2(xa_cmod_set_retguard(mod_, rg))
    }
}

/// Compile a frameless `-O1` leaf function using scratch registers `r9`/`r10`/`r11` without building an `rbp` stack frame.
pub fn xa_compile_leaf_fn(flbl: Val, fname: Val, params: Val, body: Val, mod_: Val) -> Val {
    let lregs = vec![9, 10, 11];
    let pas = xa_assign_params(params, lregs, None, 0, None, None);
    let env1 = head(pas);
    let parlocs = nth(1, pas);
    let pnames = xa_param_names_list(params, None);
    let origbody = xa_orig_fn_body(fname, body, mod_);
    let allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod_);
    let pfix = xa_seed_param_fix(fname, pnames, None, allowbig, mod_);
    let rg = xa_fn_ret_guard_type(fname, params, body, origbody, None, allowbig, mod_);
    let ctx0 = make_xa_fnctx(fname, "", env1, parlocs, 0, 0, None, None, pnames, None, true, None, 0, pfix);
    let savedcode = xa_cmod_xcmcode(mod_);
    let savedcold = xa_cmod_xcmcold(mod_);
    let bo2 = xa_o2_retguard_o2val(rg, mod_);
    let bmod0 = xa_cmod_upd(mod_, _code, None, _cold, None, _o2, bo2);
    let rb = xa_cg_seq(body, true, ctx0, bmod0);
    let bmod1 = tail(rb);
    let bodycode = reverse(xa_cmod_xcmcode(bmod1));
    let coldcode = reverse(xa_cmod_xcmcold(bmod1));
    let buf = xa_asm(savedcode, label(flbl));
    let buf_2 = xa_emit_param_entry_typed(parlocs, xa_typ_fn_params(fname, bmod1), 0, flbl, allowbig, bmod1, buf);
    let buf_3 = xa_rev_prepend(bodycode, buf_2);
    let buf_4 = xa_rev_prepend(coldcode, buf_3);
    xa_cmod_upd(bmod1, _code, buf_4, _cold, savedcold, _o2, xa_cmod_xcmo2(mod_))
}

/// Decide whether to emit a dual unchecked `$u` entry point bypassing parameter type guards at `-O2`.
pub fn xa_fn_emit_u_entry_p(ptypes: Val, arity: Val, islam: Val, mod_: Val) -> Val {
    if al_truthy(xa_cmod_o2_p(mod_)) {
        if islam.is_none() {
            if (arity <= 6) {
                if xa_cmod_xcmprof(mod_).is_none() {
                    if xa_cmod_sandbox_p(mod_).is_none() {
                        (if xa_trace_active_p(mod_).is_none() { xa_ptypes_has_guard_p(ptypes) } else { None })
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

/// Seed interprocedural `-O2` non-negativity (`>= 0`) BCE facts onto function parameters at function entry.
pub fn xa_seed_bce_ge0_loop(ge0s: Val, fix: Val, ctx: Val) -> Val {
    if ge0s.is_none() {
        fix
    } else {
        xa_seed_bce_ge0_loop(tail(ge0s), xa_bce_add_ge0(head(ge0s), fix, ctx), ctx)
    }
}

/// Seed interprocedural `-O2` `n <= len v` BCE facts onto function parameters at function entry.
pub fn xa_seed_bce_lelen_loop(pairs: Val, fix: Val, ctx: Val) -> Val {
    if pairs.is_none() {
        fix
    } else {
        let p = head(pairs);
        let nnm = head(p);
        let vnm = tail(p);
        let nst = xa_bce_var_stamp(nnm, ctx);
        let nf = xa_bce_add_lelen(nnm, vnm, nst, fix, ctx);
        xa_seed_bce_lelen_loop(tail(pairs), nf, ctx)
    }
}

/// Enrich a function's initial context with module-inferred interprocedural BCE parameter facts at `-O2`.
pub fn xa_seed_o2_bce_facts(fname: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_cmod_o2_p(mod_).is_none() || (fname.len() == 0)) {
        ctx
    } else {
        let facts = xa_o2_fn_bce_facts(fname, mod_);
        if facts.is_none() {
            ctx
        } else {
            let fix1 = xa_seed_bce_ge0_loop(head(facts), xa_fnctx_xfcfix(ctx), ctx);
            let fix2 = xa_seed_bce_lelen_loop(tail(facts), fix1, ctx);
            xa_ctx_with_fix(ctx, fix2)
        }
    }
}

/// Construct the self-TCO loop-target label (`<flbl>_body` or `xbody:<flbl>` in XAO object mode).
pub fn xa_fn_body_label(flbl: Val, mod_: Val) -> Val {
    if (xa_cmod_xcmobjpfx(mod_).len() == 0) {
        concat(flbl, "_body")
    } else {
        concat("xbody:", flbl)
    }
}

/// Compile a frameless `-O2` leaf function with scratch regs `r8..r11`, `$u` entry, interprocedural BCE, and tight-TCO unrolling.
pub fn xa_compile_leaf_fn_o2(flbl: Val, fname: Val, params: Val, body: Val, mod_: Val) -> Val {
    let lregs = vec![8, 9, 10, 11];
    let pas = xa_assign_params(params, lregs, None, 0, None, None);
    let env1 = head(pas);
    let parlocs = nth(1, pas);
    let freeregs = nth(3, pas);
    let pnames = xa_param_names_list(params, None);
    let origbody = xa_orig_fn_body(fname, body, mod_);
    let allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod_);
    let pfix = xa_seed_param_fix(fname, pnames, None, allowbig, mod_);
    let rg = xa_fn_ret_guard_type(fname, params, body, origbody, None, allowbig, mod_);
    let bodylbl = (if (fname.len() > 0) { xa_fn_body_label(flbl, mod_) } else { "" });
    let ctx00 = make_xa_fnctx(
        fname,
        bodylbl,
        env1,
        parlocs,
        0,
        0,
        None,
        None,
        pnames,
        None,
        true,
        freeregs,
        0,
        pfix
    );
    let ctx0 = xa_seed_o2_bce_facts(fname, ctx00, mod_);
    let savedcode = xa_cmod_xcmcode(mod_);
    let savedcold = xa_cmod_xcmcold(mod_);
    let bo2 = xa_o2_retguard_o2val(rg, mod_);
    let bmod0 = xa_cmod_upd(mod_, _code, None, _cold, None, _o2, bo2);
    let rb = xa_cg_tight_tco_seq(body, true, ctx0, bmod0);
    let bmod1 = tail(rb);
    let bodycode = reverse(xa_cmod_xcmcode(bmod1));
    let coldcode = reverse(xa_cmod_xcmcold(bmod1));
    let ptypes = xa_typ_fn_params(fname, bmod1);
    let arity = xa_list_len(params);
    let hasu = xa_fn_emit_u_entry_p(ptypes, arity, None, bmod1);
    let buf = xa_asm(savedcode, label(flbl));
    let buf_2 = if al_truthy(hasu) {
        xa_asm(
            xa_emit_param_guards_pass(ptypes, 0, flbl, allowbig, bmod1, buf, arity),
            label(concat(flbl, "$u"))
        )
    } else {
        buf
    };
    let buf_3 = if al_truthy(hasu) {
        xa_emit_param_entry(parlocs, 0, buf_2)
    } else {
        xa_emit_param_entry_typed(parlocs, ptypes, 0, flbl, allowbig, bmod1, buf_2)
    };
    let buf_4 = xa_emit_opt_label(bodylbl, buf_3);
    let buf_5 = xa_rev_prepend(bodycode, buf_4);
    let buf_6 = xa_rev_prepend(coldcode, buf_5);
    xa_cmod_upd(bmod1, _code, buf_6, _cold, savedcold, _o2, xa_cmod_xcmo2(mod_))
}

/// Emit a tiny 3-instruction stub function returning the preallocated singleton `(` or `)` string from `xa_bss_base`.
pub fn xa_emit_charstr_fn(flbl: Val, bssoff: Val, mod_: Val) -> Val {
    xa_emit(mod_, label(flbl), lea_rip(0, "xa_bss_base"), mov_rm(0, 0, bssoff), ret())
}

/// Look up a parameter name in the `-O2` register-assignment alist.
pub fn xa_o2_alist_get(k: Val, al: Val) -> Val {
    if al.is_none() {
        None
    } else if (k == head(head(al))) {
        head(al)
    } else {
        xa_o2_alist_get(k, tail(al))
    }
}

/// Pair priority-ordered parameter names with available registers, returning the assignment alist and leftover registers.
pub fn xa_o2_build_regmap<A, B>(names: Vec<A>, regs: Vec<B>, rmap: XaCompAlist<A, B>) -> (XaCompAlist<A, B>, Vec<B>) {
    if (names.is_none() || regs.is_none()) {
        cons(rmap, regs)
    } else {
        xa_o2_build_regmap(tail(names), tail(regs), cons(cons(head(names), head(regs)), rmap))
    }
}

/// Assign parameters using the `-O2` hotness-ordered register map, spilling remaining or boxed parameters to frame slots.
pub fn xa_assign_params_o2(params: Val, rmap: Val, boxed: Val, slot: Val, env: Val, locs: Val, remregs: Val) -> Val {
    if params.is_none() {
        vec![env, reverse(locs), slot, remregs]
    } else {
        let pname = head(params).to_string();
        let isbox = (xa_avl_get(pname, boxed)).is_none().is_none();
        let hit = (if al_truthy(isbox) { None } else { xa_o2_alist_get(pname, rmap) });
        if hit.is_none().is_none() {
            let loc = vec![0, tail(hit), 0];
            xa_assign_params_o2(tail(params), rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), remregs)
        } else {
            let bflag = (if al_truthy(isbox) { 1 } else { 0 });
            let loc = vec![1, slot, bflag];
            xa_assign_params_o2(tail(params), rmap, boxed, (slot + 1), cons(cons(pname, loc), env), cons(loc, locs), remregs)
        }
    }
}

/// Order function parameters by `-O2` hotness/usage frequency and assign the hottest ones to available registers.
pub fn xa_assign_params_o2_entry(fname: Val, params: Val, body: Val, regs: Val, boxed: Val, startslot: Val, env0: Val) -> Val {
    let ordered = xa_o2_order_params(fname, params, body, boxed);
    let mp = xa_o2_build_regmap(ordered, regs, None);
    xa_assign_params_o2(params, head(mp), boxed, startslot, env0, None, tail(mp))
}

/// Filter out `f64`-typed parameters so GPR register prioritization runs only on non-`f64` parameters.
pub fn xa_filter_nonf64_params(params: Val, ptypes: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if (pt == "f64") {
            xa_filter_nonf64_params(tail(params), rpt, acc)
        } else {
            xa_filter_nonf64_params(tail(params), rpt, cons(head(params), acc))
        }
    }
}

/// Collect parameter names that do not require heap boxing for linear register assignment.
pub fn xa_filter_unboxed_names(params: Val, boxed: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let pn = head(params).to_string();
        if (xa_avl_get(pn, boxed)).is_none() {
            xa_filter_unboxed_names(tail(params), boxed, cons(pn, acc))
        } else {
            xa_filter_unboxed_names(tail(params), boxed, acc)
        }
    }
}

/// Assign `f64` parameters to unboxed `xmm8+` registers (`kind 3`) and remaining parameters to GPRs or frame slots.
pub fn xa_assign_params_xmm_loop(params: Val, ptypes: Val, rmap: Val, boxed: Val, slot: Val, env: Val, locs: Val, xmmreg: Val, remregs: Val) -> Val {
    if params.is_none() {
        vec![env, reverse(locs), slot, remregs]
    } else {
        let pname = head(params).to_string();
        let pt = (if ptypes.is_none() { 0 } else { head(ptypes) });
        let rpt = (if ptypes.is_none() { None } else { tail(ptypes) });
        if (pt == "f64") {
            let loc = vec![3, xmmreg, 0];
            xa_assign_params_xmm_loop(tail(params), rpt, rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), (xmmreg + 1), remregs)
        } else {
            let isbox = (xa_avl_get(pname, boxed)).is_none().is_none();
            let hit = (if al_truthy(isbox) { None } else { xa_o2_alist_get(pname, rmap) });
            if hit.is_none().is_none() {
                let loc = vec![0, tail(hit), 0];
                xa_assign_params_xmm_loop(tail(params), rpt, rmap, boxed, slot, cons(cons(pname, loc), env), cons(loc, locs), xmmreg, remregs)
            } else {
                let bflag = (if al_truthy(isbox) { 1 } else { 0 });
                let loc = vec![1, slot, bflag];
                xa_assign_params_xmm_loop(tail(params), rpt, rmap, boxed, (slot + 1), cons(cons(pname, loc), env), cons(loc, locs), xmmreg, remregs)
            }
        }
    }
}

/// Entry point assigning mixed XMM (`f64`) and GPR/slot parameter locations for XMM-TCO functions.
pub fn xa_assign_params_xmm(fname: Val, params: Val, body: Val, ptypes: Val, regs: Val, boxed: Val, startslot: Val, env0: Val, mod_: Val) -> Val {
    let nonf64 = xa_filter_nonf64_params(params, ptypes, None);
    let mp = if (al_truthy(xa_cmod_o2_p(mod_)) && (xa_list_len(nonf64) > 3)) {
        xa_o2_build_regmap(xa_o2_order_params(fname, nonf64, body, boxed), regs, None)
    } else {
        xa_o2_build_regmap(xa_filter_unboxed_names(nonf64, boxed, None), regs, None)
    };
    xa_assign_params_xmm_loop(params, ptypes, head(mp), boxed, startslot, env0, None, 8, tail(mp))
}

/// Determine whether a 4-6 arg self-TCO function is call-free and can safely use caller-saved `r11`/`r9`/`r8` as parameter homes.
pub fn xa_o2_cf_loop_regs(fname: Val, params: Val, body: Val, mset: Val, mod_: Val) -> Val {
    let pnames = xa_param_names_list(params, None);
    let origbody = xa_orig_fn_body(fname, body, mod_);
    let allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod_);
    let pfix = xa_seed_param_fix(fname, pnames, mset, allowbig, mod_);
    let env = xa_mk_dummy_env(pnames, None);
    let ctx0 = make_xa_fnctx(fname, "", env, None, 0, 0, None, None, pnames, mset, None, None, 0, pfix);
    xa_o2_cf_loop_ext_regs(fname, body, ctx0, mod_)
}

/// Run `-O2` self-TCO LICM on a function body: collect hoistable candidates, emit preheader code, and rewrite the body.
pub fn xa_maybe_licm_fn(body: Val, bodylbl: Val, pnames: Val, mset: Val, boxed: Val, ctx0: Val, bmod0: Val) -> Val {
    if (xa_cmod_o2_p(bmod0).is_none() || (bodylbl.len() == 0)) {
        vec![body, ctx0, None, None, bmod0]
    } else if (al_truthy(xa_str_is_licm_p(xa_fnctx_xfcfn(ctx0))) ||
        al_truthy(xa_str_list_mentions_licm_p(pnames)) ||
        al_truthy(xa_expr_mentions_licm_p(body))) {
        vec![body, ctx0, None, None, bmod0]
    } else {
        let invset = xa_licm_inv_params(xa_fnctx_xfcfn(ctx0), pnames, mset, boxed, body);
        if invset.is_none() {
            vec![body, ctx0, None, None, bmod0]
        } else {
            let cands = xa_licm_collect_cands(body, invset, ctx0, bmod0);
            if cands.is_none() {
                vec![body, ctx0, None, None, bmod0]
            } else {
                let al = xa_licm_assign_locs(cands, 0, ctx0, None);
                let acands = head(al);
                let ctxa = tail(al);
                let pr = xa_licm_emit_preheader(acands, xa_fnctx_xfcslot(ctxa), ctxa, bmod0);
                let bm = tail(pr);
                let licmcode = reverse(xa_cmod_xcmcode(bm));
                let licmcold = reverse(xa_cmod_xcmcold(bm));
                let bmod1 = xa_cmod_upd(bm, _code, None, _cold, None);
                let ctx1 = xa_licm_bind_ctx(acands, 0, head(pr), bmod1);
                let compbody = xa_licm_subst_seq(body, xa_licm_extract_exprs(acands, None));
                vec![compbody, ctx1, licmcode, licmcold, bmod1]
            }
        }
    }
}

/// Choose parameter register strategy (XMM-TCO, call-free extended regs, `-O2` hotness ordering, or default) and invoke body compilation.
pub fn xa_compile_fn_setup(flbl: Val, fname: Val, params: Val, body: Val, fspecs: Val, islam: Val, boxed: Val, cset: Val, mset: Val, startslot: Val, mod_: Val) -> Val {
    let env0 = xa_add_fvar_env(fspecs, 0, None);
    let isxmm = xa_xmm_tco_eligible_p(fname, params, body, mset, boxed, mod_);
    let arity = xa_list_len(params);
    let cfregs = if (al_truthy(xa_cmod_o2_p(mod_)) &&
            islam.is_none() &&
            cset.is_none() &&
            mset.is_none() &&
            boxed.is_none() &&
            xa_cmod_xcmprof(mod_).is_none() &&
            xa_cmod_sandbox_p(mod_).is_none() &&
            (xa_cmod_trace_fn(mod_) == None) &&
            (fname.len() > 0) &&
            isxmm.is_none() &&
            (arity >= 4) &&
            (arity <= 6) &&
            al_truthy(xa_fn_has_self_tco(fname, arity, body))) {
        xa_o2_cf_loop_regs(fname, params, body, mset, mod_)
    } else {
        None
    };
    let regs = (if cfregs.is_none() { vec![3, 14, 15] } else { cfregs });
    let pas = (if al_truthy(isxmm) { xa_assign_params_xmm(fname, params, body, xa_typ_fn_params(fname, mod_), regs, boxed, startslot, env0, mod_) } else { (if (al_truthy(xa_cmod_o2_p(mod_)) && (arity > 3)) { xa_assign_params_o2_entry(fname, params, body, regs, boxed, startslot, env0) } else { xa_assign_params(params, regs, boxed, startslot, env0, None) }) });
    let env1 = head(pas);
    let parlocs = nth(1, pas);
    let nextslot = nth(2, pas);
    let freeregs = nth(3, pas);
    let canself = (islam.is_none() && cset.is_none());
    if al_truthy(canself) {
        xa_compile_fn_body(flbl, fname, xa_fn_body_label(flbl, mod_), params, body, islam, boxed, cset, mset, env1, parlocs, nextslot, freeregs, mod_)
    } else {
        xa_compile_fn_body(flbl, fname, "", params, body, islam, boxed, cset, mset, env1, parlocs, nextslot, freeregs, mod_)
    }
}

/// Emit a streamlined `-O2` function prologue for proven non-allocating functions without zero-initializing GC spill slots.
pub fn xa_rt_pro_noalloc(nslots: Val, acc: Val) -> Val {
    let buf = xa_asm(acc, push(5));
    let buf_2 = xa_asm(buf, mov_rr(5, 4));
    let buf_3 = xa_asm(buf_2, push_i(0));
    let buf_4 = xa_asm(buf_3, push(3));
    let buf_5 = xa_asm(buf_4, push(14));
    let buf_6 = xa_asm(buf_5, push(15));
    let extra = (nslots - 3);
    if (extra > 0) {
        xa_asm(buf_6, sub_ri(4, (extra * 8)))
    } else {
        buf_6
    }
}

/// Check that a form or builtin name is not shadowed by function parameters, module functions, or globals for shrink-wrapping.
pub fn xa_sw_unshad_p(hn: Val, pnames: Val, mod_: Val) -> Val {
    let low = string_downcase(hn);
    (
        (xa_pnames_find_idx(hn, pnames, 0)).is_none() &&
        (
            (xa_pnames_find_idx(low, pnames, 0)).is_none() &&
            (
                (xa_sb_get(hn, xa_cmod_xcmfuns(mod_))).is_none() &&
                (
                    (xa_sb_get(low, xa_cmod_xcmfuns(mod_))).is_none() &&
                    (xa_sb_get(low, xa_cmod_xcmglobs(mod_))).is_none()
                )
            )
        )
    )
}

/// Classify a quoted datum (`nil`, fixnum, or symbol) as a shrink-wrap fast-return atom descriptor.
pub fn xa_sw_qval_atom(qv: Val) -> Val {
    if qv.is_none() {
        vec![sym("imm"), 7]
    } else if (numberp(qv) && al_truthy(xa_fixnum_fits(qv))) {
        vec![sym("imm"), (qv * 8)]
    } else if symbolp(qv) {
        let low = string_downcase(qv.to_string());
        if (low == "t") {
            vec![sym("rt-t")]
        } else {
            vec![sym("sym"), low]
        }
    } else {
        None
    }
}

/// Classify a trivial expression (parameter register, `nil`, `t`, fixnum, or quoted atom) returnable without building a frame.
pub fn xa_sw_leaf_val(expr: Val, pnames: Val, mod_: Val) -> Val {
    if expr.is_none() {
        vec![sym("imm"), 7]
    } else if (numberp(expr) && al_truthy(xa_fixnum_fits(expr))) {
        vec![sym("imm"), (expr * 8)]
    } else if symbolp(expr) {
        let nm = expr.to_string();
        let pidx = xa_pnames_find_idx(nm, pnames, 0);
        if pidx.is_none().is_none() {
            vec![sym("reg"), xa_arg_reg(pidx)]
        } else if ((nm == "nil") && (xa_sb_get("nil", xa_cmod_xcmglobs(mod_))).is_none()) {
            vec![sym("imm"), 7]
        } else if ((nm == "t") && (xa_sb_get("t", xa_cmod_xcmglobs(mod_))).is_none()) {
            vec![sym("rt-t")]
        } else {
            None
        }
    } else if (pairp(expr) &&
        symbolp(head(expr)) &&
        (head(expr).to_string() == "quote") &&
        pairp(tail(expr)) &&
        tail(tail(expr)).is_none()) {
        xa_sw_qval_atom(nth(1, expr))
    } else {
        None
    }
}

/// Match a shrink-wrap fixnum comparison operand (literal or unboxed fixnum-typed parameter register).
pub fn xa_sw_fx_operand(e: Val, pnames: Val, ctx: Val, allowbig: Val) -> Val {
    if (numberp(e) && al_truthy(xa_fixnum_fits(e))) {
        vec![sym("imm"), (e * 8)]
    } else if symbolp(e) {
        let nm = e.to_string();
        let pidx = xa_pnames_find_idx(nm, pnames, 0);
        if (pidx.is_none().is_none() &&
            allowbig.is_none() &&
            (xa_lex_lookup(nm, xa_fnctx_xfcfix(ctx)) == 1)) {
            vec![sym("reg"), xa_arg_reg(pidx)]
        } else {
            None
        }
    } else if (pairp(e) &&
        symbolp(head(e)) &&
        (head(e).to_string() == "quote") &&
        pairp(tail(e)) &&
        tail(tail(e)).is_none() &&
        numberp(nth(1, e)) &&
        al_truthy(xa_fixnum_fits(nth(1, e)))) {
        vec![sym("imm"), (nth(1, e) * 8)]
    } else {
        None
    }
}

/// Match both operands of an `(eq a b)` shrink-wrap guard as register/immediate/symbol atoms.
pub fn xa_sw_match_eq_args(e1: Val, e2: Val, pnames: Val, mod_: Val) -> Val {
    let v1 = xa_sw_leaf_val(e1, pnames, mod_);
    if v1.is_none() {
        None
    } else {
        let v2 = xa_sw_leaf_val(e2, pnames, mod_);
        if v2.is_none() {
            None
        } else {
            cons(v1, v2)
        }
    }
}

/// Match both operands of a fixnum comparison shrink-wrap guard as fixnum literals or fixnum-typed parameters.
pub fn xa_sw_match_fx_args(e1: Val, e2: Val, pnames: Val, ctx: Val, allowbig: Val) -> Val {
    let v1 = xa_sw_fx_operand(e1, pnames, ctx, allowbig);
    if v1.is_none() {
        None
    } else {
        let v2 = xa_sw_fx_operand(e2, pnames, ctx, allowbig);
        if v2.is_none() {
            None
        } else {
            cons(v1, v2)
        }
    }
}

/// Map a low-tag predicate name (`pairp`/`stringp`/`symbolp`/`functionp`) to its 3-bit runtime tag for shrink-wrapping.
pub fn xa_sw_tag_of_pred(hn: Val) -> Val {
    if (hn == "pairp") {
        1
    } else if (hn == "stringp") {
        2
    } else if (hn == "symbolp") {
        3
    } else if (hn == "functionp") {
        4
    } else {
        None
    }
}

/// Map a fixnum comparison builtin name to its x86-64 condition code string for shrink-wrapping.
pub fn xa_sw_fxcmp_cc(hn: Val) -> Val {
    if (hn == "fx<") {
        "l"
    } else if (hn == "fx<=") {
        "le"
    } else if (hn == "fx>") {
        "g"
    } else if (hn == "fx>=") {
        "ge"
    } else if (hn == "fx=") {
        "e"
    } else {
        None
    }
}

/// Push sub-conditions of `and`/`or` with incremented nesting depth onto the shrink-wrap guard validator worklist.
pub fn xa_sw_push_args_depth(args: Val, depth: Val, wl: Val) -> Val {
    if args.is_none() {
        wl
    } else {
        xa_sw_push_args_depth(tail(args), depth, cons(cons(head(args), depth), wl))
    }
}

/// Validate that an entry branch condition (up to depth 4) can execute framelessly using only argument registers and `r10`.
pub fn xa_sw_test_loop(wl: Val, pnames: Val, ctx: Val, allowbig: Val, mod_: Val) -> Val {
    if wl.is_none() {
        true
    } else {
        let it = head(wl);
        let rem = tail(wl);
        let expr = head(it);
        let depth = tail(it);
        if (depth > 4) {
            None
        } else if (expr.is_none() || (numberp(expr) && al_truthy(xa_fixnum_fits(expr)))) {
            xa_sw_test_loop(rem, pnames, ctx, allowbig, mod_)
        } else if symbolp(expr) {
            let nm = expr.to_string();
            if ((xa_pnames_find_idx(nm, pnames, 0)).is_none().is_none() ||
                (((nm == "t") || (nm == "nil")) &&
                    (xa_sb_get(string_downcase(nm), xa_cmod_xcmglobs(mod_))).is_none())) {
                xa_sw_test_loop(rem, pnames, ctx, allowbig, mod_)
            } else {
                None
            }
        } else if (pairp(expr).is_none() || symbolp(head(expr)).is_none()) {
            None
        } else {
            let hn = head(expr).to_string();
            let args = tail(expr);
            let argc = xa_list_len(args);
            if (xa_sw_unshad_p(hn, pnames, mod_)).is_none() {
                None
            } else if ((hn == "and") || (hn == "or")) {
                xa_sw_test_loop(xa_sw_push_args_depth(args, (depth + 1), rem), pnames, ctx, allowbig, mod_)
            } else if ((argc == 1) && ((hn == "null") || (hn == "not"))) {
                xa_sw_test_loop(cons(cons(head(args), (depth + 1)), rem), pnames, ctx, allowbig, mod_)
            } else if ((argc == 1) && (!xa_sw_tag_of_pred(hn).is_none())) {
                if (symbolp(head(args)) && (!(xa_pnames_find_idx(head(args).to_string(), pnames, 0)).is_none())) {
                    xa_sw_test_loop(rem, pnames, ctx, allowbig, mod_)
                } else {
                    None
                }
            } else if ((argc == 1) && (hn == "numberp")) {
                if (symbolp(head(args)) && (!(xa_pnames_find_idx(head(args).to_string(), pnames, 0)).is_none())) {
                    xa_sw_test_loop(rem, pnames, ctx, allowbig, mod_)
                } else {
                    None
                }
            } else if ((argc == 2) && (hn == "eq")) {
                if (xa_sw_match_eq_args(head(args), nth(1, args), pnames, mod_)).is_none().is_none() {
                    xa_sw_test_loop(rem, pnames, ctx, allowbig, mod_)
                } else {
                    None
                }
            } else if ((argc == 2) &&
                (!xa_sw_fxcmp_cc(hn).is_none()) &&
                (xa_sw_match_fx_args(head(args), nth(1, args), pnames, ctx, allowbig)).is_none().is_none()) {
                xa_sw_test_loop(rem, pnames, ctx, allowbig, mod_)
            } else {
                None
            }
        }
    }
}

/// Recognize an unshadowed 3-argument `(if test then else)` form for shrink-wrap analysis.
pub fn xa_sw_is_if3_p(expr: Val, pnames: Val, mod_: Val) -> Val {
    if pairp(expr) {
        if symbolp(head(expr)) {
            if (head(expr).to_string() == "if") {
                (if (xa_list_len(tail(expr)) == 3) { xa_sw_unshad_p("if", pnames, mod_) } else { None })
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

/// Recognize a frameless leaf return or 1-level nested `(if ...)` with at least one frameless leaf arm for shrink-wrapping.
pub fn xa_sw_branch1(e: Val, pnames: Val, ctx: Val, allowbig: Val, mod_: Val) -> Val {
    let lv = xa_sw_leaf_val(e, pnames, mod_);
    if lv.is_none().is_none() {
        vec![sym("leaf"), lv]
    } else if al_truthy(xa_sw_is_if3_p(e, pnames, mod_)) {
        let tst = nth(1, e);
        if (xa_sw_test_loop(vec![cons(tst, 0)], pnames, ctx, allowbig, mod_)).is_none() {
            None
        } else {
            let l1 = xa_sw_leaf_val(nth(2, e), pnames, mod_);
            let l2 = xa_sw_leaf_val(nth(3, e), pnames, mod_);
            if (l1.is_none() && l2.is_none()) {
                None
            } else {
                let p1 = (if l1.is_none() { None } else { vec![sym("leaf"), l1] });
                let p2 = (if l2.is_none() { None } else { vec![sym("leaf"), l2] });
                vec![sym("if"), tst, p1, p2]
            }
        }
    } else {
        None
    }
}

/// Analyze a function body for `-O2` shrink-wrapping: detect an entry `(if ...)` whose fast path returns without a stack frame.
pub fn xa_sw_analyze(body: Val, pnames: Val, ctx: Val, allowbig: Val, mod_: Val) -> Val {
    if (pairp(body).is_none() || (!tail(body).is_none())) {
        None
    } else {
        let e0 = head(body);
        if (xa_sw_is_if3_p(e0, pnames, mod_)).is_none() {
            None
        } else {
            let tst = nth(1, e0);
            if (xa_sw_test_loop(vec![cons(tst, 0)], pnames, ctx, allowbig, mod_)).is_none() {
                None
            } else {
                let tp = xa_sw_branch1(nth(2, e0), pnames, ctx, allowbig, mod_);
                let ep = xa_sw_branch1(nth(3, e0), pnames, ctx, allowbig, mod_);
                if (tp.is_none() && ep.is_none()) {
                    None
                } else {
                    vec![sym("if"), tst, tp, ep]
                }
            }
        }
    }
}

/// Emit frameless shrink-wrap code loading an atom descriptor (`reg`/`imm`/`rt-t`/`sym`) into a register.
pub fn xa_sw_emit_val_into(val: Val, reg: Val, mod_: Val) -> Val {
    let k = head(val);
    if al_eq(k, sym("reg")) {
        if (nth(1, val) == reg) {
            mod_
        } else {
            xa_emit(mod_, mov_rr(reg, nth(1, val)))
        }
    } else if al_eq(k, sym("imm")) {
        xa_emit(mod_, mov_ri(reg, nth(1, val)))
    } else if al_eq(k, sym("rt-t")) {
        xa_emit(mod_, mov_rrip(reg, "rt_val_t"))
    } else {
        let pair = xa_cmod_intern_sym(nth(1, val), mod_);
        let slbl = xa_obj_sym("xsym_", head(pair), tail(pair));
        xa_emit(tail(pair), mov_rrip(reg, slbl))
    }
}

/// Swap `<`/`>` and `<=`/`>=` condition codes when commuting operands of a shrink-wrap comparison.
pub fn xa_sw_flip_cmp_cc(cc: Val) -> Val {
    if (cc == "l") {
        "g"
    } else if (cc == "g") {
        "l"
    } else if (cc == "le") {
        "ge"
    } else if (cc == "ge") {
        "le"
    } else {
        cc
    }
}

/// Emit a shrink-wrap comparison between an argument register and a register/immediate/symbol value followed by `jcc`.
pub fn xa_sw_emit_cmp_reg_val(reg: Val, val: Val, cc: Val, lbl: Val, mod_: Val) -> Val {
    let k = head(val);
    if al_eq(k, sym("reg")) {
        let m1 = xa_emit(mod_, cmp_rr(reg, nth(1, val)));
        xa_emit(m1, jcc(cc, lbl))
    } else if (al_eq(k, sym("imm")) && al_truthy(xa_i32_fits(nth(1, val)))) {
        let m1 = xa_emit(mod_, cmp_ri(reg, nth(1, val)));
        xa_emit(m1, jcc(cc, lbl))
    } else {
        xa_emit(mod_, xa_sw_emit_val_into(val, 10), cmp_rr(reg, 10), jcc(cc, lbl))
    }
}

/// Emit a frameless `(eq a b)` shrink-wrap conditional branch.
pub fn xa_sw_emit_eq(v1: Val, v2: Val, wanttrue: Val, lbl: Val, mod_: Val) -> Val {
    let cc = (if al_truthy(wanttrue) { "e" } else { "ne" });
    if al_eq(head(v1), sym("reg")) {
        xa_sw_emit_cmp_reg_val(nth(1, v1), v2, cc, lbl, mod_)
    } else if al_eq(head(v2), sym("reg")) {
        xa_sw_emit_cmp_reg_val(nth(1, v2), v1, cc, lbl, mod_)
    } else {
        xa_emit(mod_, xa_sw_emit_val_into(v1, 0), xa_sw_emit_val_into(v2, 10), cmp_rr(0, 10), jcc(cc, lbl))
    }
}

/// Emit a frameless fixnum comparison shrink-wrap conditional branch.
pub fn xa_sw_emit_fxcmp(v1: Val, v2: Val, cc: Val, wanttrue: Val, lbl: Val, mod_: Val) -> Val {
    let jcc = (if al_truthy(wanttrue) { cc } else { xa_inv_cc(cc) });
    if al_eq(head(v1), sym("reg")) {
        xa_sw_emit_cmp_reg_val(nth(1, v1), v2, jcc, lbl, mod_)
    } else if al_eq(head(v2), sym("reg")) {
        xa_sw_emit_cmp_reg_val(nth(1, v2), v1, xa_sw_flip_cmp_cc(jcc), lbl, mod_)
    } else {
        xa_emit(mod_, xa_sw_emit_val_into(v1, 0), xa_sw_emit_val_into(v2, 10), cmp_rr(0, 10), jcc(jcc, lbl))
    }
}

/// Emit a frameless `numberp` (fixnum tag 0 or bignum tag 6) shrink-wrap conditional branch.
pub fn xa_sw_emit_nump(reg: Val, wanttrue: Val, lbl: Val, mod_: Val) -> Val {
    if al_truthy(wanttrue) {
        xa_emit(mod_, test_ri(reg, 7), jcc("e", lbl), lea_rm(10, reg, -6), test_ri(10, 7), jcc("e", lbl))
    } else {
        let lp = xa_cmod_label(".Lsn", mod_);
        let lok = head(lp);
        xa_emit(
            xa_emit(tail(lp), test_ri(reg, 7)),
            jcc("e", lok),
            lea_rm(10, reg, -6),
            test_ri(10, 7),
            jcc("ne", lbl),
            label(lok)
        )
    }
}

/// Push a sequence of short-circuit branch items onto the shrink-wrap branch emission stack.
pub fn xa_sw_push_chain_brs(revargs: Val, lastwt: Val, lastlbl: Val, midwt: Val, midlbl: Val, rem: Val) -> Val {
    if revargs.is_none() {
        rem
    } else {
        let it = vec![
            sym("br"),
            head(revargs),
            (if rem.is_none() { lastwt } else { midwt }),
            (if rem.is_none() { lastlbl } else { midlbl })
        ];
        xa_sw_push_chain_brs(tail(revargs), lastwt, lastlbl, midwt, midlbl, cons(it, rem))
    }
}

/// Expand `and`/`or` into short-circuit branch items and optional skip labels for shrink-wrap emission.
pub fn xa_sw_push_andor(isand: Val, args: Val, wanttrue: Val, lbl: Val, rem: Val, mod_: Val) -> Val {
    if args.is_none() {
        let hits = (if al_truthy(isand) { wanttrue } else { wanttrue.is_none() });
        cons((if al_truthy(hits) { xa_emit(mod_, jmp(lbl)) } else { mod_ }), rem)
    } else if tail(args).is_none() {
        cons(mod_, cons(vec![sym("br"), head(args), wanttrue, lbl], rem))
    } else if al_truthy((if al_truthy(isand) { wanttrue.is_none() } else { wanttrue })) {
        cons(mod_, xa_sw_push_chain_brs(reverse(args), wanttrue, lbl, wanttrue, lbl, rem))
    } else {
        let lp = xa_cmod_label(".Lsws", mod_);
        let lskip = head(lp);
        let nrem = cons(vec![sym("lbl"), lskip], rem);
        let midwt = (if al_truthy(isand) { None } else { true });
        let s1 = cons(vec![sym("br"), head(reverse(args)), wanttrue, lbl], nrem);
        cons(tail(lp), xa_sw_push_chain_brs(tail(reverse(args)), midwt, lskip, midwt, lskip, s1))
    }
}

/// Emit frameless shrink-wrap branch instructions for `and`/`or`/`not`/tag-pred/`numberp`/`eq`/`fx*` comparisons.
pub fn xa_sw_emit_br_head(expr: Val, wanttrue: Val, lbl: Val, rem: Val, pnames: Val, ctx: Val, allowbig: Val, mod_: Val) -> Val {
    let hn = head(expr).to_string();
    let args = tail(expr);
    if (hn == "and") {
        let ar = xa_sw_push_andor(true, args, wanttrue, lbl, rem, mod_);
        xa_sw_br_loop(tail(ar), pnames, ctx, allowbig, head(ar))
    } else if (hn == "or") {
        let ar = xa_sw_push_andor(None, args, wanttrue, lbl, rem, mod_);
        xa_sw_br_loop(tail(ar), pnames, ctx, allowbig, head(ar))
    } else if ((hn == "null") || (hn == "not")) {
        xa_sw_br_loop(cons(vec![sym("br"), head(args), wanttrue.is_none(), lbl], rem), pnames, ctx, allowbig, mod_)
    } else {
        let tag = xa_sw_tag_of_pred(hn);
        if tag.is_none().is_none() {
            let reg = xa_arg_reg(xa_pnames_find_idx(head(args).to_string(), pnames, 0));
            xa_emit(
                mod_,
                lea_rm(10, reg, (0 - tag)),
                test_ri(10, 7),
                jcc((if al_truthy(wanttrue) { "e" } else { "ne" }), lbl),
                xa_sw_br_loop(rem, pnames, ctx, allowbig)
            )
        } else if (hn == "numberp") {
            let reg = xa_arg_reg(xa_pnames_find_idx(head(args).to_string(), pnames, 0));
            xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_sw_emit_nump(reg, wanttrue, lbl, mod_))
        } else if (hn == "eq") {
            let ep = xa_sw_match_eq_args(head(args), nth(1, args), pnames, mod_);
            xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_sw_emit_eq(head(ep), tail(ep), wanttrue, lbl, mod_))
        } else {
            let cc = xa_sw_fxcmp_cc(hn);
            let fp = xa_sw_match_fx_args(head(args), nth(1, args), pnames, ctx, allowbig);
            xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_sw_emit_fxcmp(head(fp), tail(fp), cc, wanttrue, lbl, mod_))
        }
    }
}

/// Worklist emitter lowering validated shrink-wrap test expressions into conditional branches without clobbering arg regs.
pub fn xa_sw_br_loop(stk: Val, pnames: Val, ctx: Val, allowbig: Val, mod_: Val) -> Val {
    if stk.is_none() {
        mod_
    } else {
        let it = head(stk);
        let rem = tail(stk);
        if al_eq(head(it), sym("lbl")) {
            xa_sw_br_loop(rem, pnames, ctx, allowbig, xa_emit(mod_, label(nth(1, it))))
        } else {
            let expr = nth(1, it);
            let wanttrue = nth(2, it);
            let lbl = nth(3, it);
            if expr.is_none() {
                let m1 = (if wanttrue.is_none() { xa_emit(mod_, jmp(lbl)) } else { mod_ });
                xa_sw_br_loop(rem, pnames, ctx, allowbig, m1)
            } else if numberp(expr) {
                let m1 = (if al_truthy(wanttrue) { xa_emit(mod_, jmp(lbl)) } else { mod_ });
                xa_sw_br_loop(rem, pnames, ctx, allowbig, m1)
            } else if symbolp(expr) {
                let nm = expr.to_string();
                let pidx = xa_pnames_find_idx(nm, pnames, 0);
                if pidx.is_none().is_none() {
                    xa_emit(
                        mod_,
                        cmp_ri(xa_arg_reg(pidx), 7),
                        jcc((if al_truthy(wanttrue) { "ne" } else { "e" }), lbl),
                        xa_sw_br_loop(rem, pnames, ctx, allowbig)
                    )
                } else {
                    let truthy = (nm == "t");
                    let m1 = (if (truthy == wanttrue) { xa_emit(mod_, jmp(lbl)) } else { mod_ });
                    xa_sw_br_loop(rem, pnames, ctx, allowbig, m1)
                }
            } else {
                xa_sw_emit_br_head(expr, wanttrue, lbl, rem, pnames, ctx, allowbig, mod_)
            }
        }
    }
}

/// Lower a shrink-wrap decision tree into frameless fast-return `ret` paths and jumps to the heavy prologue label `lheavy`.
pub fn xa_sw_plan_loop(stk: Val, lheavy: Val, pnames: Val, ctx: Val, allowbig: Val, mod_: Val) -> Val {
    if stk.is_none() {
        mod_
    } else {
        let it = head(stk);
        let rem = tail(stk);
        if al_eq(head(it), sym("lbl")) {
            xa_sw_plan_loop(rem, lheavy, pnames, ctx, allowbig, xa_emit(mod_, label(nth(1, it))))
        } else {
            let p = nth(1, it);
            if p.is_none() {
                xa_sw_plan_loop(rem, lheavy, pnames, ctx, allowbig, xa_emit(mod_, jmp(lheavy)))
            } else if al_eq(head(p), sym("leaf")) {
                let m1 = xa_sw_emit_val_into(nth(1, p), 0, mod_);
                xa_sw_plan_loop(rem, lheavy, pnames, ctx, allowbig, xa_emit(m1, ret()))
            } else {
                let tst = nth(1, p);
                let tp = nth(2, p);
                let ep = nth(3, p);
                if tp.is_none() {
                    let m1 = xa_sw_br_loop(vec![vec![sym("br"), tst, true, lheavy]], pnames, ctx, allowbig, mod_);
                    xa_sw_plan_loop(cons(vec![sym("plan"), ep], rem), lheavy, pnames, ctx, allowbig, m1)
                } else if ep.is_none() {
                    let m1 = xa_sw_br_loop(vec![vec![sym("br"), tst, None, lheavy]], pnames, ctx, allowbig, mod_);
                    xa_sw_plan_loop(cons(vec![sym("plan"), tp], rem), lheavy, pnames, ctx, allowbig, m1)
                } else {
                    let lp = xa_cmod_label(".Lswe", mod_);
                    let lels = head(lp);
                    let m1 = xa_sw_br_loop(vec![vec![sym("br"), tst, None, lels]], pnames, ctx, allowbig, tail(lp));
                    let s1 = cons(vec![sym("plan"), tp], cons(vec![sym("lbl"), lels], cons(vec![sym("plan"), ep], rem)));
                    xa_sw_plan_loop(s1, lheavy, pnames, ctx, allowbig, m1)
                }
            }
        }
    }
}

/// Attempt `-O2` shrink-wrapping on a function body, returning `(lheavy . swmod)` when a frameless fast path is emitted.
pub fn xa_maybe_emit_shrinkwrap(compbody: Val, pnames: Val, ctx0: Val, allowbig: Val, mod_: Val) -> Val {
    let plan = xa_sw_analyze(compbody, pnames, ctx0, allowbig, mod_);
    if plan.is_none() {
        None
    } else {
        let swmod0 = xa_cmod_upd(mod_, _code, None, _cold, None);
        let lp = xa_cmod_label(".LswH", swmod0);
        let lheavy = head(lp);
        let swmod1 = xa_sw_plan_loop(vec![vec![sym("plan"), plan]], lheavy, pnames, ctx0, allowbig, tail(lp));
        cons(lheavy, swmod1)
    }
}

/// Compile a full non-leaf function: LICM preheader, body + cold paths, `$u` entry, shrink-wrap prefix, prologue, and entry guards.
pub fn xa_compile_fn_body(flbl: Val, fname: Val, bodylbl: Val, params: Val, body: Val, islam: Val, boxed: Val, cset: Val, mset: Val, env1: Val, parlocs: Val, nextslot: Val, freeregs: Val, mod_: Val) -> Val {
    let pnames = xa_param_names_list(params, None);
    let origbody = xa_orig_fn_body(fname, body, mod_);
    let allowbig = xa_body_is_raw_i64_ctor_p(fname, origbody, mod_);
    let pfix = xa_seed_param_fix(fname, pnames, mset, allowbig, mod_);
    let rg = xa_fn_ret_guard_type(fname, params, body, origbody, mset, allowbig, mod_);
    let ctx00 = make_xa_fnctx(
        fname,
        bodylbl,
        env1,
        parlocs,
        nextslot,
        nextslot,
        boxed,
        cset,
        pnames,
        mset,
        None,
        freeregs,
        0,
        pfix
    );
    let ctx0 = xa_seed_o2_bce_facts(fname, ctx00, mod_);
    let savedcode = xa_cmod_xcmcode(mod_);
    let savedcold = xa_cmod_xcmcold(mod_);
    let bo2 = xa_o2_retguard_o2val(rg, mod_);
    let bmod0 = xa_cmod_upd(mod_, _code, None, _cold, None, _o2, bo2);
    let lr = xa_maybe_licm_fn(body, bodylbl, pnames, mset, boxed, ctx0, bmod0);
    let compbody = head(lr);
    let ctx_in = nth(1, lr);
    let licmcode = nth(2, lr);
    let licmcold = nth(3, lr);
    let bmod_in = nth(4, lr);
    let rb = xa_cg_tight_tco_seq(compbody, true, ctx_in, bmod_in);
    let ctxf = head(rb);
    let bmod1 = tail(rb);
    let bodycode = reverse(xa_cmod_xcmcode(bmod1));
    let coldcode = reverse(xa_cmod_xcmcold(bmod1));
    let nslots = (3 + xa_fnctx_xfcmaxslot(ctxf));
    let arity = xa_list_len(params);
    let profraw = xa_prof_raw_bytes(fname, bmod1);
    let ptypes = xa_typ_fn_params(fname, bmod1);
    let hasu = xa_fn_emit_u_entry_p(ptypes, arity, islam, bmod1);
    let cansw = if al_truthy(xa_cmod_o2_p(bmod1)) {
        (
            xa_cmod_xcmprof(bmod1).is_none() &&
            (
                xa_cmod_sandbox_p(bmod1).is_none() &&
                (
                    xa_trace_active_p(bmod1).is_none() &&
                    (
                        islam.is_none() &&
                        (
                            boxed.is_none() &&
                            (
                                cset.is_none() &&
                                (xa_parlocs_has_kind3_p(parlocs).is_none() && (rg.is_none() && (arity <= 6)))
                            )
                        )
                    )
                )
            )
        )
    } else {
        None
    };
    let swres = if al_truthy(cansw) {
        xa_maybe_emit_shrinkwrap(compbody, pnames, ctx0, allowbig, bmod1)
    } else {
        None
    };
    let bmod2 = (if swres.is_none() { bmod1 } else { tail(swres) });
    let buf = xa_asm(savedcode, label(flbl));
    let buf_2 = if al_truthy(hasu) {
        xa_asm(
            xa_emit_param_guards_pass(ptypes, 0, flbl, allowbig, bmod2, buf, arity),
            label(concat(flbl, "$u"))
        )
    } else {
        buf
    };
    let buf_3 = if swres.is_none() {
        buf_2
    } else {
        xa_asm(xa_rev_prepend(reverse(xa_cmod_xcmcode(bmod2)), buf_2), label(head(swres)))
    };
    let isnoalloc = if al_truthy(xa_cmod_o2_p(bmod2)) {
        if xa_cmod_xcmprof(bmod2).is_none() {
            if xa_cmod_sandbox_p(bmod2).is_none() {
                if islam.is_none() {
                    if boxed.is_none() {
                        if cset.is_none() {
                            if xa_parlocs_has_kind3_p(parlocs).is_none() {
                                if (!(al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(bmod2), fname)))) {
                                    xa_o2_fn_noalloc_p(fname, bmod2)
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
            } else {
                None
            }
        } else {
            None
        }
    } else {
        None
    };
    let pfx = xa_emit_prologue_stack_guard(bmod2, None);
    let pfx_2 = xa_emit_lam_clo_save(islam, pfx);
    let pfx_3 = if al_truthy(hasu) {
        xa_emit_param_entry(parlocs, 0, pfx_2)
    } else {
        xa_emit_param_entry_typed(parlocs, ptypes, 0, flbl, allowbig, bmod2, pfx_2)
    };
    let pfx_4 = xa_emit_reset_extra(arity, pfx_3);
    let pfx_5 = xa_emit_prof_entry(fname, bmod2, pfx_4);
    let pfx_6 = xa_rev_prepend(licmcode, pfx_5);
    let pfx_7 = xa_emit_opt_label(bodylbl, pfx_6);
    let pfx_8 = xa_emit_sandbox_fuel(bmod2, pfx_7);
    let chunks = vec![reverse(pfx_8), bodycode, coldcode, licmcold];
    let dyn_ = if (al_truthy(isnoalloc) || (!al_truthy(xa_cmod_o2_p(bmod2)))) {
        None
    } else {
        xa_gcd_run(
            chunks,
            nslots,
            3,
            xa_cmod_xcmdata(bmod2),
            xa_cmod_xcmdata(mod_),
            HashMap::new(),
            al_wrap((head(chunks).len() + bodycode.len()))
        )
    };
    let buf_4 = (if al_truthy(isnoalloc) { xa_rt_pro_noalloc(nslots, buf_3) } else { (if dyn_.is_none() { xa_rt_pro_with(nslots, profraw, xa_emit_sandbox_stackchk(bmod2, nslots, buf_3)) } else { xa_rt_pro_dyn(nslots, profraw, nth(2, dyn_), head(dyn_), xa_emit_sandbox_stackchk(bmod2, nslots, buf_3)) }) });
    let buf_5 = if dyn_.is_none() {
        xa_gcd_push_chunks(chunks, buf_4)
    } else {
        xa_gcd_rewrite(head(chunks), tail(chunks), 0, nth(1, dyn_), buf_4)
    };
    xa_cmod_upd(bmod2, _code, buf_5, _cold, savedcold, _o2, xa_cmod_xcmo2(mod_))
}

/// Emit the counted-frame prologue of xa-gcd-run: push rbp, the initial count (3 = rbx/r14/r15 in running mode, the
/// largest needed count in static mode) and rbx/r14/r15, then reserve the other GC slots and raw scratch without
/// nil-filling them, nil-filling only the slots in INITMASK.
pub fn xa_rt_pro_dyn(nslots: Val, rawb: Val, count: Val, initmask: Val, acc: Val) -> Val {
    let buf = xa_asm(acc, push(5));
    let buf_2 = xa_asm(buf, mov_rr(5, 4));
    let buf_3 = xa_asm(buf_2, push_i(count));
    let buf_4 = xa_asm(buf_3, push(3));
    let buf_5 = xa_asm(buf_4, push(14));
    let buf_6 = xa_asm(buf_5, push(15));
    let sub = ((8 * (nslots - 3)) + rawb);
    let buf_7 = (if (sub > 0) { xa_asm(buf_6, sub_ri(4, sub)) } else { buf_6 });
    xa_gcd_emit_fills(initmask, 0, buf_7)
}

/// Reserve 8 raw stack bytes for the entry RDTSC timestamp when profiling a named function.
pub fn xa_prof_raw_bytes(fname: Val, mod_: Val) -> Val {
    if (al_truthy(xa_cmod_xcmprof(mod_)) && (fname.len() > 0)) {
        8
    } else {
        0
    }
}

/// Store a lambda's incoming closure pointer (`r10`) into frame slot 0 (`[rbp-40]`) at lambda entry.
pub fn xa_emit_lam_clo_save(islam: Val, acc: Val) -> Val {
    if islam.is_none() {
        acc
    } else {
        xa_asm(acc, mov_mr(5, -40, 10))
    }
}

/// Emit a 16-byte-aligned label when non-empty (used for self-TCO loop headers).
pub fn xa_emit_opt_label(lbl: Val, acc: Val) -> Val {
    if (lbl.len() == 0) {
        acc
    } else {
        let buf = xa_asm(acc, align16());
        xa_asm(buf, label(lbl))
    }
}

/// Convert a 0..15 nibble to its lowercase hexadecimal character for JSON string escaping.
pub fn xa_hex_digit(d: Val) -> Val {
    (&"0123456789abcdef"[d..(d + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
}

/// Format a control character code (`< 32`) as a JSON `\u00xx` escape sequence.
pub fn xa_json_u00(c: Val) -> Val {
    let hi = al_div(c, 16);
    let lo = al_mod(c, 16);
    concat("\\u00", concat(xa_hex_digit(hi), xa_hex_digit(lo)))
}

/// Iteratively escape quotes, backslashes, and control characters for `--trace` JSON output.
pub fn xa_json_esc_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_join_rev(acc)
    } else {
        let c = al_at(s, i);
        let p = (if (c == 34) { "\\\"" } else { (if (c == 92) { "\\\\" } else { (if (c == 10) { "\\n" } else { (if (c == 13) { "\\r" } else { (if (c == 9) { "\\t" } else { (if (c < 32) { xa_json_u00(c) } else { (&s[i..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */) }) }) }) }) }) });
        xa_json_esc_loop(s, (i + 1), n, cons(p, acc))
    }
}

/// Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
pub fn xa_json_esc_str(s: Val) -> Val {
    xa_std_jx_loop(s, 0, s.len(), None)
}

/// Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
pub fn xa_trace_fresh_params(params: Val, idx: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_trace_fresh_params(tail(params), (idx + 1), cons(string_to_symbol(concat("__xa_tr_p", idx.to_string())), acc))
    }
}

/// Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
pub fn xa_trace_param_bnds(params: Val, tparams: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        xa_trace_param_bnds(tail(params), tail(tparams), cons(vec![head(params), head(tparams)], acc))
    }
}

/// Reuse AIR's return-arity analysis on the uninstrumented functions. A
/// dynamic tail call reserves all result slots so its caller can still bind
/// any of the values, including the nils supplied for unavailable slots.
pub fn xa_trace_retcnt_defs(names: Val, funs: Val, declarations: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let fn_ = xa_sb_get_val(name, funs);
        let body = nth(3, fn_);
        let extern_p = body.is_none();
        let params = xa_param_names_list(nth(2, fn_), None);
        let scalar_p = (xa_sb_get_val(name, declarations) == 1);
        let arity = (if (al_truthy(extern_p) && (!al_truthy(scalar_p))) { -1 } else { 1 });
        let item = vec![
            name,
            None,
            arity,
            0,
            body,
            None,
            None,
            None,
            (if al_truthy(extern_p) { extern_p } else { scalar_p }),
            params
        ];
        xa_trace_retcnt_defs(tail(names), funs, declarations, cons(item, acc))
    }
}

/// Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
pub fn xa_trace_retcounts(mod_: Val) -> Val {
    let funs = xa_cmod_xcmfuns(mod_);
    let declarations = xa_nth_safe(5, xa_cmod_cflags(mod_));
    let defs = xa_trace_retcnt_defs((if funs.is_none() { None } else { map_keys(funs) }), funs, declarations, None);
    let seed = xa_air_l_fnsigs_to_retmap_defs(defs, HashMap::new());
    xa_air_l_retcnt_fp_loop(defs, seed, al_wrap((xa_list_len(defs) + 2)))
}

/// Test whether a compiler runtime flag consumes the following argv element as its value.
pub fn xa_cli_val_flag_p(a: Val) -> Val {
    xa_str_in(
        a,
        "--call",
        "--args",
        "--arg",
        "--int-arg",
        "--file-arg",
        "--file-arg2",
        "--aln-file-arg",
        "--aln-manifest",
        "--out",
        "--out-elf",
        "--out-elf-hex",
        "--out-elf-raw",
        "--jit-aln",
        "--gc-size",
        "--gc-thresh",
        "-s",
        "--bench",
        "--repl-init",
        "--repl-step",
        "--repl-reply",
        "--turn-sep",
        "--script-file"
    )
}

/// Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
pub fn xa_cli_no_typecheck_loop(argv: Val) -> Val {
    if pairp(argv).is_none() {
        None
    } else {
        let a = head(argv);
        if (a == "--") {
            None
        } else if (a == "--no-typecheck") {
            true
        } else if al_truthy(xa_cli_val_flag_p(a)) {
            let rest = tail(argv);
            if pairp(rest) {
                xa_cli_no_typecheck_loop(tail(rest))
            } else {
                None
            }
        } else {
            xa_cli_no_typecheck_loop(tail(argv))
        }
    }
}

/// Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
// !caps: !io
pub fn xa_cli_no_typecheck_direct_p() -> Val {
    let av = sys_argv();
    if pairp(av) {
        xa_cli_no_typecheck_loop(tail(av))
    } else {
        None
    }
}

/// Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
pub fn xa_cli_no_typecheck_p() -> Val {
    let r = xa_try(
        (|| {
            sys_argv()
        })
    );
    if (al_eq(r[0], sym("ok")) && pairp(r[1])) {
        xa_cli_no_typecheck_loop(tail(r[1]))
    } else {
        None
    }
}

/// Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
pub fn xa_cli_strict_types_loop(argv: Val) -> Val {
    if pairp(argv).is_none() {
        None
    } else {
        let a = head(argv);
        if (a == "--") {
            None
        } else if (a == "--strict-types") {
            true
        } else if al_truthy(xa_cli_val_flag_p(a)) {
            let rest = tail(argv);
            if pairp(rest) {
                xa_cli_strict_types_loop(tail(rest))
            } else {
                None
            }
        } else {
            xa_cli_strict_types_loop(tail(argv))
        }
    }
}

/// Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
// !caps: !io
pub fn xa_cli_strict_types_direct_p() -> Val {
    let av = sys_argv();
    if pairp(av) {
        xa_cli_strict_types_loop(tail(av))
    } else {
        None
    }
}

/// Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
pub fn xa_cli_strict_types_p() -> Val {
    let r = xa_try(
        (|| {
            sys_argv()
        })
    );
    if (al_eq(r[0], sym("ok")) && pairp(r[1])) {
        xa_cli_strict_types_loop(tail(r[1]))
    } else {
        None
    }
}

/// Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5 and slot 7 (`pend`).
pub fn xa_cflags_with_tc(cflags: Val, no_tc: Val, strict_tc: Val) -> Val {
    let pend = xa_nth_safe(7, cflags);
    if (no_tc.is_none() && strict_tc.is_none()) {
        cflags
    } else if strict_tc.is_none() {
        if pend.is_none() {
            vec![
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                true
            ]
        } else {
            vec![
                xa_nth_safe(0, cflags),
                xa_nth_safe(1, cflags),
                xa_nth_safe(2, cflags),
                xa_nth_safe(3, cflags),
                xa_nth_safe(4, cflags),
                xa_nth_safe(5, cflags),
                true,
                pend
            ]
        }
    } else {
        vec![
            xa_nth_safe(0, cflags),
            xa_nth_safe(1, cflags),
            xa_nth_safe(2, cflags),
            xa_nth_safe(3, cflags),
            xa_nth_safe(4, cflags),
            xa_nth_safe(5, cflags),
            (!no_tc.is_none()),
            pend,
            true
        ]
    }
}

/// Return `cflags` with slot 6 (`no-tc`) set to `t` when `no-tc` is truthy, preserving slots 0..5, slot 7 (`pend`), and slot 8 (`strict-tc`).
pub fn xa_cflags_with_no_tc(cflags: Val, no_tc: Val) -> Val {
    if no_tc.is_none() {
        cflags
    } else {
        xa_cflags_with_tc(cflags, true, xa_nth_safe(8, cflags))
    }
}

/// Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
pub fn xa_cmod_no_typecheck_p(mod_: Val) -> Val {
    (!(xa_nth_safe(6, xa_cmod_cflags(mod_))).is_none())
}

/// Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
pub fn xa_cmod_strict_types_p(mod_: Val) -> Val {
    let cf = xa_cmod_cflags(mod_);
    ((xa_nth_safe(6, cf)).is_none() && (!(xa_nth_safe(8, cf)).is_none()))
}

/// Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
pub fn xa_trace_cache_retcounts(mod_: Val) -> Val {
    if xa_cmod_trace_fn(mod_).is_none() {
        mod_
    } else {
        let cf = xa_cmod_cflags(mod_);
        xa_cmod_set_cflags(
            mod_,
            xa_cflags_with_tc(vec![
                nth(0, cf),
                nth(1, cf),
                nth(2, cf),
                nth(3, cf),
                xa_trace_retcounts(mod_),
                xa_nth_safe(5, cf),
                None,
                xa_nth_safe(7, cf)
            ], xa_nth_safe(6, cf), xa_nth_safe(8, cf))
        )
    }
}

/// Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
pub fn xa_trace_retcnt(name: Val, params: Val, body: Val, mod_: Val) -> Val {
    if (xa_cmod_declared_retcnt(name, mod_) == 1) {
        1
    } else {
        let cached = xa_nth_safe(4, xa_cmod_cflags(mod_));
        let counts = (if cached.is_none() { xa_trace_retcounts(mod_) } else { cached });
        xa_air_l_retcnt_capacity(xa_air_l_infer_fn_retcnt(body, xa_param_names_list(params, None), counts))
    }
}

/// Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
pub fn xa_trace_result_names(n: Val, idx: Val, acc: Val) -> Val {
    if (idx >= n) {
        reverse(acc)
    } else {
        xa_trace_result_names(n, al_wrap((idx + 1)), cons(string_to_symbol(concat("__xa_tr_r", idx.to_string())), acc))
    }
}

/// Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
pub fn xa_wrap_trace_body(fname: Val, params: Val, tparams: Val, body: Val, retcnt: Val) -> Val {
    let pbnds = xa_trace_param_bnds(params, tparams, None);
    let body_expr = (if pbnds.is_none() { (if body.is_none() { None } else { (if tail(body).is_none() { head(body) } else { cons(sym("let"), cons(None, body)) }) }) } else { (if body.is_none() { vec![sym("let"), pbnds, None] } else { cons(sym("let"), cons(pbnds, body)) }) });
    let efn = xa_json_esc_str(fname);
    let results = xa_trace_result_names(retcnt, 0, None);
    let primary = head(results);
    let emit = vec![
        sym("print-err"),
        vec![
            sym("cat"),
            concat("TRACE {\"fn\":\"", concat(efn, "\",\"args\":")),
            vec![
                sym("cat"),
                sym("__xa_tr_args"),
                vec![
                    sym("cat"),
                    ",\"ret\":",
                    vec![
                        sym("cat"),
                        vec![sym("xa-std-json-str"), vec![sym("format-sexp"), primary]],
                        vec![
                            sym("cat"),
                            ",\"ns\":",
                            vec![sym("cat"), vec![sym("str"), vec![sym("-"), vec![sym("sys-time-ns")], sym("__xa_tr_t0")]], "}"]
                        ]
                    ]
                ]
            ]
        ]
    ];
    let result_expr = if (retcnt == 1) {
        vec![sym("let"), vec![vec![primary, body_expr]], emit, primary]
    } else {
        vec![sym("mv-let"), results, body_expr, emit, cons(sym("values"), results)]
    };
    vec![
        vec![
            sym("let"),
            vec![
                vec![
                    sym("__xa_tr_args"),
                    vec![sym("xa-std-json-str"), vec![sym("format-sexp"), cons(sym("list"), tparams)]]
                ]
            ],
            vec![sym("let"), vec![vec![sym("__xa_tr_t0"), vec![sym("sys-time-ns")]]], result_expr]
        ]
    ]
}

/// Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
pub fn xa_maybe_trace_fn(fname: Val, params: Val, body: Val, mod_: Val) -> Val {
    if al_truthy(xa_trace_matches_p(xa_cmod_trace_fn(mod_), fname)) {
        let tparams = xa_trace_fresh_params(params, 0, None);
        let retcnt = xa_trace_retcnt(fname, params, body, mod_);
        cons(tparams, xa_wrap_trace_body(fname, params, tparams, body, retcnt))
    } else {
        cons(params, body)
    }
}

/// Compile every top-level function and its immediate lifted lambdas in module order into the module's IR buffer.
pub fn xa_compile_defuns_loop(names: Val, mod_: Val) -> Val {
    if names.is_none() {
        mod_
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let params = nth(2, frec);
        let body = nth(3, frec);
        let flbl = xa_fn_lbl_of(fid, fname, mod_);
        let tr = xa_maybe_trace_fn(fname, params, body, mod_);
        let __th_1 = mod_;
        let __th_2 = xa_compile_fn_common(flbl, fname, head(tr), tail(tr), None, None, __th_1);
        let __th_3 = xa_compile_lambdas_loop(__th_2);
        xa_compile_defuns_loop(tail(names), __th_3)
    }
}

/// Drain and compile all lifted lambda bodies (including nested lambdas discovered during lambda compilation) until empty.
pub fn xa_compile_lambdas_loop(mod_: Val) -> Val {
    let lams = xa_cmod_xcmlams(mod_);
    if lams.is_none() {
        mod_
    } else {
        let __th_1 = xa_cmod_upd(mod_, _lams, None);
        let __th_2 = xa_compile_lam_batch(reverse(lams), __th_1);
        xa_compile_lambdas_loop(__th_2)
    }
}

/// Compile one batch of lifted `(lid params body fspecs)` lambda records into `xlam_*` functions.
pub fn xa_compile_lam_batch(lams: Val, mod_: Val) -> Val {
    if lams.is_none() {
        mod_
    } else {
        let lr = head(lams);
        let lid = head(lr);
        let ps = nth(1, lr);
        let body = nth(2, lr);
        let fspecs = nth(3, lr);
        let llbl = xa_obj_sym("xlam_", lid, mod_);
        let mod2 = xa_compile_fn_common(llbl, "", ps, body, fspecs, true, mod_);
        xa_compile_lam_batch(tail(lams), mod2)
    }
}

/// Emit a fixed runtime-hook trampoline (`xfn___xa_*`) jumping to the stdlib implementation or `rt_err_type` if shaken out.
pub fn xa_emit_hook_alias(hlbl: Val, fname: Val, mod_: Val) -> Val {
    if al_truthy(xa_str_in_list_p(fname, xa_cmod_xcmfunord(mod_))) {
        let hit = xa_sb_get(fname, xa_cmod_xcmfuns(mod_));
        let fid = head(tail(hit));
        let flbl = xa_fn_lbl_of(fid, fname, mod_);
        let m1 = xa_emit(mod_, label(hlbl));
        xa_emit(m1, jmp(flbl))
    } else {
        let m1 = xa_emit(mod_, label(hlbl));
        xa_emit(m1, jmp("rt_err_type"))
    }
}

/// Emit all fixed runtime-to-stdlib bridge hooks (`parse-lisp`, `format-sexp`, `format-program`, `sort-keys`, `f64-parse`).
pub fn xa_emit_stdlib_hooks_in(mod_: Val) -> Val {
    let __th_1 = mod_;
    let __th_2 = xa_emit_hook_alias("xfn___xa_parse_lisp", "xa-std-parse-lisp", __th_1);
    let __th_3 = xa_emit_hook_alias("xfn___xa_format_sexp", "xa-std-format-sexp", __th_2);
    let __th_4 = xa_emit_hook_alias("xfn___xa_format_program", "xa-std-format-program", __th_3);
    let __th_5 = xa_emit_hook_alias("xfn___xa_sort_keys", "xa-std-sort-keys", __th_4);
    xa_emit_hook_alias("xfn___xa_f64_parse", "xa-std-f64-parse", __th_5)
}

/// Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
pub fn xa_obj_sym(pfx: Val, id: Val, mod_: Val) -> Val {
    let op = xa_cmod_xcmobjpfx(mod_);
    if (op.len() == 0) {
        concat(pfx, id.to_string())
    } else {
        xa_cat3(op, pfx, id.to_string())
    }
}

/// Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
pub fn xa_is_local_fn_p(fname: Val, mod_: Val) -> Val {
    let hit = xa_sb_get(fname, xa_cmod_xcmlocals(mod_));
    if hit.is_none() {
        None
    } else {
        tail(hit)
    }
}

/// Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
pub fn xa_fn_lbl_of(fid: Val, fname: Val, mod_: Val) -> Val {
    let op = xa_cmod_xcmobjpfx(mod_);
    if (op.len() == 0) {
        concat("xfn_", fid.to_string())
    } else if al_truthy(xa_is_local_fn_p(fname, mod_)) {
        xa_cat3(op, "xfn:", fname)
    } else {
        concat("xfn:", fname)
    }
}

/// Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
pub fn xa_clo_lbl_of(fid: Val, fname: Val, mod_: Val) -> Val {
    let op = xa_cmod_xcmobjpfx(mod_);
    if (op.len() == 0) {
        concat("xclo_", fid.to_string())
    } else if al_truthy(xa_is_local_fn_p(fname, mod_)) {
        xa_cat3(op, "xclo:", fname)
    } else {
        concat("xclo:", fname)
    }
}

/// Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
pub fn xa_ctx_alloc_slot(ctx: Val) -> Val {
    let s = xa_fnctx_xfcslot(ctx);
    let ns = (s + 1);
    let mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns);
    let nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx);
    cons(s, nctx)
}

/// Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
pub fn xa_ctx_alloc_slots(cnt: Val, ctx: Val) -> Val {
    let s = xa_fnctx_xfcslot(ctx);
    let ns = (s + cnt);
    let mx = xa_max2(xa_fnctx_xfcmaxslot(ctx), ns);
    let nctx = xa_fnctx_upd(ctx, _slot, ns, _maxslot, mx);
    cons(s, nctx)
}

/// Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
pub fn xa_ctx_restore_slot(saved: Val, ctx: Val) -> Val {
    xa_fnctx_upd(ctx, _slot, saved)
}

/// Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
pub fn xa_cg_int_into(n: Val, reg: Val, mod_: Val) -> Val {
    if al_truthy(xa_fixnum_fits(n)) {
        xa_cg_int_fix_into(n, reg, mod_)
    } else {
        let pair = xa_cmod_intern_big(n.to_string(), mod_);
        let bid = head(pair);
        let mod2 = tail(pair);
        let lbl = xa_obj_sym("xbig_", bid, mod2);
        xa_emit(mod2, mov_rrip(reg, lbl))
    }
}

/// Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
pub fn xa_cg_int_fix_into(n: Val, reg: Val, mod_: Val) -> Val {
    let n8 = (n * 8);
    xa_emit(mod_, mov_ri(reg, n8))
}

/// Materialize an integer literal into the primary result register rax.
pub fn xa_cg_int(n: Val, mod_: Val) -> Val {
    xa_cg_int_into(n, 0, mod_)
}

/// Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
pub fn xa_cg_str_into(s: Val, reg: Val, mod_: Val) -> Val {
    if (s.len() == 0) {
        xa_emit(mod_, mov_rrip(reg, "rt_val_empty_str"))
    } else {
        let pair = xa_cmod_intern_str(s, mod_);
        let sid = head(pair);
        let mod2 = tail(pair);
        let lbl = xa_obj_sym("xstr_", sid, mod2);
        let mod3 = xa_emit(mod2, lea_rip(reg, lbl));
        xa_emit(mod3, add_ri(reg, 2))
    }
}

/// Materialize a string literal into rax.
pub fn xa_cg_str(s: Val, mod_: Val) -> Val {
    xa_cg_str_into(s, 0, mod_)
}

/// Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
pub fn xa_cg_sym_lit_into(sname: Val, reg: Val, mod_: Val) -> Val {
    let low = string_downcase(sname);
    if (low == "t") {
        xa_emit(mod_, mov_rrip(reg, "rt_val_t"))
    } else {
        let pair = xa_cmod_intern_sym(low, mod_);
        let sid = head(pair);
        let mod2 = tail(pair);
        let lbl = xa_obj_sym("xsym_", sid, mod2);
        xa_emit(mod2, mov_rrip(reg, lbl))
    }
}

/// Materialize a symbol literal into rax.
pub fn xa_cg_sym_lit(sname: Val, mod_: Val) -> Val {
    xa_cg_sym_lit_into(sname, 0, mod_)
}

/// Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
pub fn xa_init_syms_buf(symord: Val, objpfx: Val, buf: Val) -> Val {
    if symord.is_none() {
        buf
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let nm = tail(ent);
        let idstr = sid.to_string();
        let slbl = (if (objpfx.len() == 0) { concat("xsym_", idstr) } else { xa_cat3(objpfx, "xsym_", idstr) });
        let nlbl = (if (objpfx.len() == 0) { concat("xsymn_", idstr) } else { xa_cat3(objpfx, "xsymn_", idstr) });
        let b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, nm.len()), call("rt_intern_buf"), mov_ripr(slbl, 0));
        xa_init_syms_buf(tail(symord), objpfx, b1)
    }
}

/// Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
pub fn xa_init_bigs_buf(bigord: Val, objpfx: Val, buf: Val) -> Val {
    if bigord.is_none() {
        buf
    } else {
        let ent = head(bigord);
        let bid = head(ent);
        let dec = tail(ent);
        let idstr = bid.to_string();
        let blbl = (if (objpfx.len() == 0) { concat("xbig_", idstr) } else { xa_cat3(objpfx, "xbig_", idstr) });
        let nlbl = (if (objpfx.len() == 0) { concat("xbign_", idstr) } else { xa_cat3(objpfx, "xbign_", idstr) });
        let b1 = xa_asm(buf, lea_rip(7, nlbl), mov_ri(6, dec.len()), call("rt_cstr_to_num"), mov_ripr(blbl, 0));
        xa_init_bigs_buf(tail(bigord), objpfx, b1)
    }
}

/// Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
pub fn xa_init_qenv_lbl(pfx: Val, id: Val, objpfx: Val) -> Val {
    if (objpfx.len() == 0) {
        concat(pfx, id.to_string())
    } else {
        xa_cat3(objpfx, pfx, id.to_string())
    }
}

/// Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
pub fn xa_init_preintern_qelems(xs: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    if xs.is_none() {
        vec![maxs, w, mod_]
    } else {
        let r = xa_init_preintern_qval(head(xs), slot, maxs, w, mod_);
        xa_init_preintern_qelems(tail(xs), slot, nth(0, r), nth(1, r), nth(2, r))
    }
}

/// Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
pub fn xa_init_preintern_qmap(pairs: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    xa_init_preintern_qval(pairs, slot, maxs, al_wrap((w + 2)), mod_)
}

/// Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark.
pub fn xa_init_preintern_qvec(elems: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    if (xa_chk_plen(elems, 0) < 0) {
        panic!("{}", "Malformed vector literal: improper argument list");
    } else {
        let n = xa_list_len(elems);
        if (n == 0) {
            vec![maxs, al_wrap((w + 3)), mod_]
        } else {
            let slot1 = al_wrap((slot + n));
            let max1 = (if (slot1 > maxs) { slot1 } else { maxs });
            xa_init_preintern_qelems(elems, slot1, max1, al_wrap((w + 3)), mod_)
        }
    }
}

/// Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
pub fn xa_init_preintern_qlist(qv: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    let sp = xa_qpair_split(qv, None);
    let revs = head(sp);
    let tail_2 = tail(sp);
    let slot1 = al_wrap((slot + 1));
    let max1 = (if (slot1 > maxs) { slot1 } else { maxs });
    let rt = xa_init_preintern_qval(tail_2, slot1, max1, al_wrap((w + 1)), mod_);
    xa_init_preintern_qelems(revs, slot1, nth(0, rt), nth(1, rt), nth(2, rt))
}

/// Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
pub fn xa_init_preintern_qval(qv: Val, slot: Val, maxs: Val, w: Val, mod_: Val) -> Val {
    if qv.is_none() {
        vec![maxs, al_wrap((w + 1)), mod_]
    } else if numberp(qv) {
        vec![
            maxs,
            al_wrap((w + 1)),
            if al_truthy(xa_fixnum_fits(qv)) {
                mod_
            } else {
                tail(xa_cmod_intern_big(qv.to_string(), mod_))
            }
        ]
    } else if stringp(qv) {
        vec![
            maxs,
            al_wrap((w + 1)),
            (if (qv.len() == 0) { mod_ } else { tail(xa_cmod_intern_str(qv, mod_)) })
        ]
    } else if symbolp(qv) {
        let low = string_downcase(qv.to_string());
        vec![
            maxs,
            al_wrap((w + 1)),
            (if (low == "t") { mod_ } else { tail(xa_cmod_intern_sym(low, mod_)) })
        ]
    } else if f64p(qv) {
        let fs = f64_to_str(qv);
        vec![
            maxs,
            al_wrap((w + 2)),
            (if (fs.len() == 0) { mod_ } else { tail(xa_cmod_intern_str(fs, mod_)) })
        ]
    } else if pairp(qv).is_none() {
        panic!("{}", concat("Unsupported quoted literal value: ", format_sexp(qv)));
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
        xa_init_preintern_qvec(tail(qv), slot, maxs, w, mod_)
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_map_lit")) {
        xa_init_preintern_qmap(tail(qv), slot, maxs, w, mod_)
    } else {
        xa_init_preintern_qlist(qv, slot, maxs, w, mod_)
    }
}

/// Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
pub fn xa_init_preintern_quotes(quos: Val, slot: Val, maxs: Val, totw: Val, wacc: Val, mod_: Val) -> Val {
    if quos.is_none() {
        vec![maxs, totw, reverse(wacc), mod_]
    } else {
        let ent = head(quos);
        let r = xa_init_preintern_qval(tail(ent), slot, maxs, 0, mod_);
        let nmax = nth(0, r);
        let qw = nth(1, r);
        let nmod = nth(2, r);
        xa_init_preintern_quotes(tail(quos), slot, nmax, al_wrap((totw + qw)), cons(cons(qw, ent), wacc), nmod)
    }
}

/// Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
pub fn xa_init_emit_str_buf(s: Val, reg: Val, qenv: Val, acc: Val) -> Val {
    if (s.len() == 0) {
        cons(vec![16, reg, "rt_val_empty_str"], acc)
    } else {
        let lbl = xa_init_qenv_lbl("xstr_", (al_at(qenv, 1)).get(s), al_at(qenv, 3));
        cons(vec![11, reg, 2], cons(vec![15, reg, lbl], acc))
    }
}

/// Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
pub fn xa_init_qval_atom_p(qv: Val) -> Val {
    (qv.is_none() || ((numberp(qv) && (!f64p(qv))) || (stringp(qv) || symbolp(qv))))
}

/// Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
pub fn xa_init_emit_qmap_buf(pairs: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    let a1 = xa_init_emit_qval_dst(pairs, 7, slot, qenv, acc);
    cons(vec![9, "rt_b_map_from_pairs"], a1)
}

/// Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
pub fn xa_init_emit_qvec_loop_buf(elems: Val, sl: Val, slot1: Val, qenv: Val, acc: Val) -> Val {
    if elems.is_none() {
        acc
    } else {
        let __th_1 = acc;
        let __th_2 = xa_init_emit_qval_dst(head(elems), 0, slot1, qenv, __th_1);
        let __th_3 = cons(vec![3, 5, xa_slot_off(sl), 0], __th_2);
        xa_init_emit_qvec_loop_buf(tail(elems), al_wrap((sl - 1)), slot1, qenv, __th_3)
    }
}

/// Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator.
pub fn xa_init_emit_qvec_buf(elems: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    let n = xa_list_len(elems);
    if (n == 0) {
        cons(vec![9, "rt_b_vec"], cons(vec![4, 6, 0], cons(vec![4, 7, 0], acc)))
    } else {
        let slot1 = al_wrap((slot + n));
        let topsl = al_wrap((slot1 - 1));
        let a1 = xa_init_emit_qvec_loop_buf(elems, topsl, slot1, qenv, acc);
        cons(vec![9, "rt_b_vec"], cons(vec![14, 6, 5, xa_slot_off(topsl)], cons(vec![4, 7, n], a1)))
    }
}

/// Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
/// steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
pub fn xa_init_emit_qlist_cons_buf(revs: Val, toff: Val, slot1: Val, qenv: Val, acc: Val) -> Val {
    if revs.is_none() {
        acc
    } else {
        let el = head(revs);
        if al_truthy(xa_init_qval_atom_p(el)) {
            let __th_1 = acc;
            let __th_2 = cons(vec![1, 6, 0], __th_1);
            let __th_3 = xa_init_emit_qval_dst(el, 7, slot1, qenv, __th_2);
            let __th_4 = cons(vec![9, "rt_b_cons"], __th_3);
            xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
        } else {
            let a1 = cons(vec![3, 5, toff, 0], acc);
            let a2 = xa_init_emit_qval_dst(el, 7, slot1, qenv, a1);
            let a3 = cons(vec![9, "rt_b_cons"], cons(vec![2, 6, 5, toff], a2));
            xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a3)
        }
    }
}

/// Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
pub fn xa_init_emit_qlist_buf(qv: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    let sp = xa_qpair_split(qv, None);
    let revs = head(sp);
    let tail_2 = tail(sp);
    let toff = xa_slot_off(slot);
    let slot1 = al_wrap((slot + 1));
    let el0 = head(revs);
    if al_truthy(xa_init_qval_atom_p(el0)) {
        let __th_1 = acc;
        let __th_2 = xa_init_emit_qval_dst(tail_2, 6, slot1, qenv, __th_1);
        let __th_3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, __th_2);
        let __th_4 = cons(vec![9, "rt_b_cons"], __th_3);
        xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, __th_4)
    } else {
        let a1 = xa_init_emit_qval_dst(tail_2, 0, slot1, qenv, acc);
        let a2 = cons(vec![3, 5, toff, 0], a1);
        let a3 = xa_init_emit_qval_dst(el0, 7, slot1, qenv, a2);
        let a4 = cons(vec![9, "rt_b_cons"], cons(vec![2, 6, 5, toff], a3));
        xa_init_emit_qlist_cons_buf(tail(revs), toff, slot1, qenv, a4)
    }
}

/// Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
pub fn xa_init_emit_qval_dst(qv: Val, dst: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    if qv.is_none() {
        cons(vec![4, dst, 7], acc)
    } else if (numberp(qv) && (!f64p(qv))) {
        if al_truthy(xa_fixnum_fits(qv)) {
            cons(vec![4, dst, (qv * 8)], acc)
        } else {
            let lbl = xa_init_qenv_lbl("xbig_", (al_at(qenv, 2)).get(qv.to_string()), al_at(qenv, 3));
            cons(vec![16, dst, lbl], acc)
        }
    } else if stringp(qv) {
        xa_init_emit_str_buf(qv, dst, qenv, acc)
    } else if symbolp(qv) {
        let low = string_downcase(qv.to_string());
        if (low == "t") {
            cons(vec![16, dst, "rt_val_t"], acc)
        } else {
            let lbl = xa_init_qenv_lbl("xsym_", (al_at(qenv, 0)).get(low), al_at(qenv, 3));
            cons(vec![16, dst, lbl], acc)
        }
    } else if f64p(qv) {
        let a1 = cons(vec![9, "rt_b_f64"], xa_init_emit_str_buf(f64_to_str(qv), 7, qenv, acc));
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    } else if pairp(qv).is_none() {
        panic!("{}", concat("Unsupported quoted literal value: ", format_sexp(qv)));
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
        let a1 = xa_init_emit_qvec_buf(tail(qv), slot, qenv, acc);
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_map_lit")) {
        let a1 = xa_init_emit_qmap_buf(tail(qv), slot, qenv, acc);
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    } else {
        let a1 = xa_init_emit_qlist_buf(qv, slot, qenv, acc);
        if (dst == 0) {
            a1
        } else {
            cons(vec![1, dst, 0], a1)
        }
    }
}

/// Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
pub fn xa_init_emit_qval_buf(qv: Val, slot: Val, qenv: Val, acc: Val) -> Val {
    xa_init_emit_qval_dst(qv, 0, slot, qenv, acc)
}

/// Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
pub fn xa_init_par_quotes_loop(quos: Val, slot: Val, o2p: Val, qenv: Val, csst: Val) -> Val {
    if quos.is_none() {
        csst
    } else {
        let ent = head(quos);
        let qid = head(ent);
        let qv = tail(ent);
        let qlbl = xa_init_qenv_lbl("xq_", qid, al_at(qenv, 3));
        let a1 = xa_init_emit_qval_dst(qv, 0, slot, qenv, None);
        let a2 = cons(vec![17, qlbl, 0], a1);
        let ir = reverse(a2);
        let nsst = xa_stream_add_fn_ir_norm(ir, head(csst), 0, nth(1, csst), nth(2, csst));
        xa_init_par_quotes_loop(tail(quos), slot, o2p, qenv, nsst)
    }
}

/// `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
pub fn xa_init_par_quote_chunk(task: Val) -> Val {
    let quos = nth(0, task);
    let slot = nth(1, task);
    let o2p = nth(2, task);
    let qenv = nth(3, task);
    let csst = xa_init_par_quotes_loop(quos, slot, o2p, qenv, xa_stream_new(0, None));
    let cpos = head(csst);
    let packed = xa_par_pack_cacc(nth(2, csst), 0, None, None);
    vec![cpos, nth(0, packed), nth(1, packed), nth(2, packed)]
}

/// Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
pub fn xa_init_split_wquos(wquos: Val, remk: Val, target: Val, cur: Val, curw: Val, acc: Val) -> Val {
    if wquos.is_none() {
        reverse((if cur.is_none() { acc } else { cons(reverse(cur), acc) }))
    } else if (remk <= 1) {
        xa_init_split_wquos(tail(wquos), 1, target, cons(tail(head(wquos)), cur), curw, acc)
    } else {
        let it = head(wquos);
        let w = head(it);
        let ent = tail(it);
        let nw = al_wrap((curw + w));
        if ((!cur.is_none()) && (nw >= target)) {
            xa_init_split_wquos(tail(wquos), al_wrap((remk - 1)), target, vec![ent], w, cons(reverse(cur), acc))
        } else {
            xa_init_split_wquos(tail(wquos), remk, target, cons(ent, cur), nw, acc)
        }
    }
}

/// Build a vector of parallel quote-worker tasks from partitioned quote chunks.
pub fn xa_init_mk_qtasks(chunks: Val, slot: Val, o2p: Val, qenv: Val, acc: Val) -> Val {
    if chunks.is_none() {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_init_mk_qtasks(tail(chunks), slot, o2p, qenv, cons(vec![head(chunks), slot, o2p, qenv], acc))
    }
}

/// Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
pub fn xa_init_merge_qchunks(res_vec: Val, idx: Val, n: Val, vbase: Val, pos: Val, gtbl: Val, acc: Val) -> Val {
    if (idx >= n) {
        vec![pos, gtbl, acc]
    } else {
        let ch = al_at(res_vec, idx);
        let cpos = nth(0, ch);
        let plen = nth(1, ch);
        let pvec = nth(2, ch);
        let rels = nth(3, ch);
        let cvbase = al_wrap((vbase + pos));
        let nacc = (if (plen == 0) { acc } else { cons(vec![pvec, plen, rels, cvbase], acc) });
        xa_init_merge_qchunks(res_vec, al_wrap((idx + 1)), n, vbase, al_wrap((pos + cpos)), gtbl, nacc)
    }
}

/// Compile pre-interned weighted quotes in parallel chunks and stream their packed byte chunks onto `sst`.
pub fn xa_init_stream_par_quotes(wquos: Val, totw: Val, slot: Val, o2p: Val, mod_: Val, vbase: Val, sst: Val) -> Val {
    let nw = (if (totw >= 4000) { 8 } else { 4 });
    let target = {
        let t0 = al_wrap(al_div(al_wrap((totw + al_wrap((nw - 1)))), nw));
        if (t0 < 1) {
            1
        } else {
            t0
        }
    };
    let chunks = xa_init_split_wquos(wquos, nw, target, None, 0, None);
    let qenv = vec![xa_cmod_xcmsyms(mod_), xa_cmod_xcmstrs(mod_), xa_cmod_xcmbigs(mod_), xa_cmod_xcmobjpfx(mod_)];
    let tasks = xa_init_mk_qtasks(chunks, slot, o2p, qenv, None);
    let res_vec = pmap_vec(xa_init_par_quote_chunk, tasks);
    xa_init_merge_qchunks(res_vec, 0, res_vec.len(), vbase, head(sst), nth(1, sst), nth(2, sst))
}

/// Emit startup code interning every module symbol literal via `rt_intern_buf` into its `xsym_*` global slot.
pub fn xa_init_syms_loop(symord: Val, mod_: Val) -> Val {
    if symord.is_none() {
        mod_
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let nm = tail(ent);
        let slbl = xa_obj_sym("xsym_", sid, mod_);
        let nlbl = xa_obj_sym("xsymn_", sid, mod_);
        xa_emit(
            mod_,
            lea_rip(7, nlbl),
            mov_ri(6, nm.len()),
            call("rt_intern_buf"),
            mov_ripr(slbl, 0),
            xa_init_syms_loop(tail(symord))
        )
    }
}

/// Emit startup code parsing every module bignum literal via `rt_cstr_to_num` into its `xbig_*` global slot.
pub fn xa_init_bigs_loop(bigord: Val, mod_: Val) -> Val {
    if bigord.is_none() {
        mod_
    } else {
        let ent = head(bigord);
        let bid = head(ent);
        let dec = tail(ent);
        let blbl = xa_obj_sym("xbig_", bid, mod_);
        let nlbl = xa_obj_sym("xbign_", bid, mod_);
        xa_emit(
            mod_,
            lea_rip(7, nlbl),
            mov_ri(6, dec.len()),
            call("rt_cstr_to_num"),
            mov_ripr(blbl, 0),
            xa_init_bigs_loop(tail(bigord))
        )
    }
}

/// Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
/// An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
pub fn xa_init_build_qval(qv: Val, ctx: Val, mod_: Val) -> Val {
    if qv.is_none() {
        cons(ctx, xa_emit(mod_, mov_ri(0, 7)))
    } else if numberp(qv) {
        cons(ctx, xa_cg_int(qv, mod_))
    } else if stringp(qv) {
        cons(ctx, xa_cg_str(qv, mod_))
    } else if symbolp(qv) {
        cons(ctx, xa_cg_sym_lit(qv.to_string(), mod_))
    } else if f64p(qv) {
        cons(ctx, xa_emit(xa_cg_str_into(f64_to_str(qv), 7, mod_), call("rt_b_f64")))
    } else if pairp(qv).is_none() {
        panic!("{}", concat("Unsupported quoted literal value: ", format_sexp(qv)));
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_vec_lit")) {
        xa_init_build_qvec(tail(qv), ctx, mod_)
    } else if (symbolp(head(qv)) && (head(qv).to_string() == "__xa_map_lit")) {
        xa_init_build_qmap(tail(qv), ctx, mod_)
    } else {
        xa_init_build_qlist_spine(qv, ctx, mod_)
    }
}

/// Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
pub fn xa_init_build_qmap(pairs: Val, ctx: Val, mod_: Val) -> Val {
    let saved = xa_fnctx_xfcslot(ctx);
    let rr = xa_init_build_qval(pairs, ctx, mod_);
    let ctx1 = xa_ctx_restore_slot(saved, head(rr));
    let m1 = xa_emit(tail(rr), mov_rr(7, 0), call("rt_b_map_from_pairs"));
    cons(ctx1, m1)
}

/// Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
pub fn xa_init_build_qvec_loop(elems: Val, sl: Val, ctx: Val, mod_: Val) -> Val {
    if elems.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_init_build_qval(head(elems), ctx, mod_);
        let ctx1 = xa_ctx_restore_slot(saved, head(rr));
        let m1 = xa_emit(tail(rr), mov_mr(5, xa_slot_off(sl), 0));
        xa_init_build_qvec_loop(tail(elems), (sl - 1), ctx1, m1)
    }
}

/// Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`.
pub fn xa_init_build_qvec(elems: Val, ctx: Val, mod_: Val) -> Val {
    if (xa_chk_plen(elems, 0) < 0) {
        panic!("{}", "Malformed vector literal: improper argument list");
    } else {
        let n = xa_list_len(elems);
        if (n == 0) {
            xa_init_build_qvec0_in(ctx, mod_)
        } else {
            let saved = xa_fnctx_xfcslot(ctx);
            let sp = xa_ctx_alloc_slots(n, ctx);
            let base = head(sp);
            let ctx1 = tail(sp);
            let topsl = ((base + n) - 1);
            let ev = xa_init_build_qvec_loop(elems, topsl, ctx1, mod_);
            let ctx2 = xa_ctx_restore_slot(saved, head(ev));
            cons(
                ctx2,
                xa_emit(xa_emit(tail(ev), mov_ri(7, n)), lea_rm(6, 5, xa_slot_off(topsl)), call("rt_b_vec"))
            )
        }
    }
}

/// Fast path emitting startup construction of an empty quoted vector `#()`.
pub fn xa_init_build_qvec0_in(ctx: Val, mod_: Val) -> Val {
    cons(ctx, xa_emit(mod_, mov_ri(7, 0), mov_ri(6, 0), call("rt_b_vec")))
}

/// Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
pub fn xa_qpair_split(xs: Val, acc: Val) -> Val {
    if pairp(xs).is_none() {
        cons(acc, xs)
    } else if (symbolp(head(xs)) &&
        ((head(xs).to_string() == "__xa_vec_lit") || (head(xs).to_string() == "__xa_map_lit"))) {
        cons(acc, xs)
    } else {
        xa_qpair_split(tail(xs), cons(head(xs), acc))
    }
}

/// Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
pub fn xa_init_qlist_cons_loop(revs: Val, stail: Val, ctx: Val, mod_: Val) -> Val {
    if revs.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let r1 = xa_init_build_qval(head(revs), ctx, mod_);
        let ctx1 = xa_ctx_restore_slot(saved, head(r1));
        let m1 = xa_emit(tail(r1), mov_rr(7, 0));
        let m2 = xa_emit(m1, mov_rm(6, 5, xa_slot_off(stail)));
        let m3 = xa_emit(m2, call("rt_b_cons"));
        if tail(revs).is_none() {
            cons(ctx1, m3)
        } else {
            let m4 = xa_emit(m3, mov_mr(5, xa_slot_off(stail), 0));
            xa_init_qlist_cons_loop(tail(revs), stail, ctx1, m4)
        }
    }
}

/// Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
pub fn xa_init_build_qlist_spine(qv: Val, ctx: Val, mod_: Val) -> Val {
    let sp = xa_qpair_split(qv, None);
    let revs = head(sp);
    let tail_2 = tail(sp);
    let saved = xa_fnctx_xfcslot(ctx);
    let slp = xa_ctx_alloc_slot(ctx);
    let stail = head(slp);
    let ctx1 = tail(slp);
    let rt = xa_init_build_qval(tail_2, ctx1, mod_);
    let ctx2 = xa_ctx_restore_slot(xa_fnctx_xfcslot(ctx1), head(rt));
    let m1 = xa_emit(tail(rt), mov_mr(5, xa_slot_off(stail), 0));
    let rl = xa_init_qlist_cons_loop(revs, stail, ctx2, m1);
    cons(xa_ctx_restore_slot(saved, head(rl)), tail(rl))
}

/// Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
pub fn xa_init_quotes_loop(quos: Val, ctx: Val, mod_: Val) -> Val {
    if quos.is_none() {
        cons(ctx, mod_)
    } else {
        let ent = head(quos);
        let qid = head(ent);
        let qv = tail(ent);
        let saved = xa_fnctx_xfcslot(ctx);
        let rr = xa_init_build_qval(qv, ctx, mod_);
        let ctx1 = xa_ctx_restore_slot(saved, head(rr));
        let qlbl = xa_obj_sym("xq_", qid, tail(rr));
        let m1 = xa_emit(tail(rr), mov_ripr(qlbl, 0));
        xa_init_quotes_loop(tail(quos), ctx1, m1)
    }
}

/// Emit startup code executing top-level expressions in source order (with sandbox fuel checks when sandboxed).
pub fn xa_init_tops_loop(tops: Val, ctx: Val, mod_: Val) -> Val {
    if tops.is_none() {
        cons(ctx, mod_)
    } else {
        let saved = xa_fnctx_xfcslot(ctx);
        let m0 = xa_cg_emit_sandbox_fuel(mod_);
        let rr = xa_cg_expr(head(tops), None, ctx, m0);
        let ctx1 = xa_ctx_restore_slot(saved, head(rr));
        xa_init_tops_loop(tail(tops), ctx1, tail(rr))
    }
}

/// Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
pub fn xa_emit_init_topcode(topcode: Val, allowskip: Val, mod_: Val, buf: Val) -> Val {
    if topcode.is_none() {
        cons(buf, mod_)
    } else if allowskip.is_none() {
        cons(xa_rev_prepend(topcode, buf), mod_)
    } else {
        let lp = xa_cmod_label(".Lst", mod_);
        let skiplbl = head(lp);
        let mod2 = tail(lp);
        let b1 = cons(vec![16, 0, "rt_opt_sbworker"], buf);
        let b2 = cons(vec![10, 0, 0], b1);
        let b3 = cons(vec![5, "ne", skiplbl], b2);
        let b4 = xa_rev_prepend(topcode, b3);
        cons(cons(vec![0, skiplbl], b4), mod2)
    }
}

/// Compile module initialization under `initlbl`; for XAO units, split top-level exprs into `xa_top_<objid>` so the linker freezes all units' constants first.
pub fn xa_compile_init_program_as(initlbl: Val, mod_: Val) -> Val {
    let fres = xa_analyze_fn_body_with(None, xa_cmod_xcmtops(mod_));
    let boxed = head(fres);
    let cset = nth(1, fres);
    let mset = nth(2, fres);
    if (al_truthy(xa_cmod_xcmpure(mod_)) && boxed.is_none().is_none()) {
        panic!("{}", "Pure mode forbids captured mutable cell");
    } else {
        let initregs = vec![3, 14, 15];
        let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, boxed, cset, None, mset, None, initregs, 0, None);
        let savedcode = xa_cmod_xcmcode(mod_);
        let tmod0 = xa_cmod_upd(mod_, _code, None, _cold, None);
        let rtop = xa_init_tops_loop(xa_cmod_xcmtops(tmod0), ctx0, tmod0);
        let ctx1 = head(rtop);
        let tmod1 = tail(rtop);
        let topcode = reverse(xa_cmod_xcmcode(tmod1));
        let topcold = reverse(xa_cmod_xcmcold(tmod1));
        let has_tlam = ((initlbl == "xa_init_program") && (!xa_cmod_xcmlams(tmod1).is_none()));
        let tmod2 = xa_cmod_upd(
            tmod1,
            _code,
            (if al_truthy(has_tlam) { cons(vec![0, "xa_bt_top_bar"], savedcode) } else { savedcode }),
            _cold,
            None
        );
        let tmod2b = if al_truthy(has_tlam) {
            xa_cmod_emit_data(vec![0, "xa_bt_top_bar_mark"], tmod2)
        } else {
            tmod2
        };
        let tmod3 = xa_compile_lambdas_loop(tmod2b);
        let savedcode2 = xa_cmod_xcmcode(tmod3);
        let qmod0 = xa_cmod_upd(tmod3, _code, None);
        let rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx1, qmod0);
        let ctx2 = head(rq);
        let qmod1 = tail(rq);
        let quocode = reverse(xa_cmod_xcmcode(qmod1));
        let smod0 = xa_cmod_upd(qmod1, _code, None);
        let smod1 = xa_init_syms_loop(reverse(xa_cmod_xcmsymord(smod0)), smod0);
        let smod2 = xa_init_bigs_loop(reverse(xa_cmod_xcmbigord(smod1)), smod1);
        let symbigcode = reverse(xa_cmod_xcmcode(smod2));
        let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
        let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
        let split_xao = (xa_cmod_sandbox_p(smod2).is_none() && (!(initlbl == "xa_init_program")));
        let buf = xa_asm(savedcode2, label(initlbl));
        let buf_2 = xa_emit_sandbox_stackchk(smod2, nslots, buf);
        let buf_3 = xa_rt_pro_with(nslots, 0, buf_2);
        let buf_4 = xa_rev_prepend(symbigcode, buf_3);
        let buf_5 = xa_rev_prepend(quocode, buf_4);
        if al_truthy(split_xao) {
            let buf1 = xa_rt_epi_onto(buf_5);
            if topcode.is_none() {
                xa_cmod_upd(smod2, _code, buf1)
            } else {
                let toplbl = concat("xa_top_", xa_cmod_xcmobjpfx(smod2));
                let buf2 = xa_rt_pro_with(nslots, 0, xa_asm(buf1, label(toplbl)));
                let tpr = xa_emit_init_topcode(topcode, true, smod2, buf2);
                let smod2b = tail(tpr);
                let buf3 = xa_rev_prepend(topcold, xa_rt_epi_onto(head(tpr)));
                xa_cmod_upd(smod2b, _code, buf3)
            }
        } else {
            let buf1 = if (xa_cmod_sandbox_p(smod2).is_none() && (initlbl == "xa_init_program")) {
                xa_asm(buf_5, call("rt_freeze_const_globals"))
            } else {
                buf_5
            };
            let tpr = xa_emit_init_topcode(topcode, xa_cmod_sandbox_p(smod2).is_none(), smod2, buf1);
            let smod2b = tail(tpr);
            let buf2 = xa_rev_prepend(topcold, xa_rt_epi_onto(head(tpr)));
            xa_cmod_upd(smod2b, _code, buf2)
        }
    }
}

/// Compile the standard standalone program entry initializer `xa_init_program`.
pub fn xa_compile_init_program(mod_: Val) -> Val {
    xa_compile_init_program_as("xa_init_program", mod_)
}

/// Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
pub fn xa_emit_data_globs(globord: Val, mod_: Val, acc: Val) -> Val {
    if globord.is_none() {
        acc
    } else {
        panic!("{}", concat("Pure error: mutable globals are not supported: ", tail(head(globord))));
    }
}

/// Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
pub fn xa_emit_data_bigslots(bigord: Val, mod_: Val, acc: Val) -> Val {
    if bigord.is_none() {
        acc
    } else {
        let bid = head(head(bigord));
        let lbl = xa_obj_sym("xbig_", bid, mod_);
        xa_asm(acc, label(lbl), quad_data(0), xa_emit_data_bigslots(tail(bigord), mod_))
    }
}

/// Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
pub fn xa_emit_data_quoslots(quos: Val, mod_: Val, acc: Val) -> Val {
    if quos.is_none() {
        acc
    } else {
        let qid = head(head(quos));
        let lbl = xa_obj_sym("xq_", qid, mod_);
        xa_asm(acc, label(lbl), quad_data(7), xa_emit_data_quoslots(tail(quos), mod_))
    }
}

/// Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
pub fn xa_emit_data_symslots(symord: Val, mod_: Val, acc: Val) -> Val {
    if symord.is_none() {
        acc
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let slbl = xa_obj_sym("xsym_", sid, mod_);
        xa_asm(acc, label(slbl), quad_data(7), xa_emit_data_symslots(tail(symord), mod_))
    }
}

/// Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
pub fn xa_emit_data_symstrs(symord: Val, mod_: Val, acc: Val) -> Val {
    if symord.is_none() {
        acc
    } else {
        let ent = head(symord);
        let sid = head(ent);
        let nm = tail(ent);
        let nlbl = xa_obj_sym("xsymn_", sid, mod_);
        let buf = xa_rt_data_cstr(nlbl, nm, acc);
        xa_emit_data_symstrs(tail(symord), mod_, buf)
    }
}

/// Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
pub fn xa_emit_data_bigstrs(bigord: Val, mod_: Val, acc: Val) -> Val {
    if bigord.is_none() {
        acc
    } else {
        let ent = head(bigord);
        let bid = head(ent);
        let dec = tail(ent);
        let nlbl = xa_obj_sym("xbign_", bid, mod_);
        let buf = xa_rt_data_cstr(nlbl, dec, acc);
        xa_emit_data_bigstrs(tail(bigord), mod_, buf)
    }
}

/// Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
pub fn xa_emit_data_strs(strord: Val, mod_: Val, acc: Val) -> Val {
    if strord.is_none() {
        acc
    } else {
        let ent = head(strord);
        let sid = head(ent);
        let sval = tail(ent);
        let slen = sval.len();
        let rawlen = (17 + slen);
        let pad8 = xa_align8_pad(rawlen);
        let aligned = (rawlen + pad8);
        let hshift = (aligned * 256);
        let hdr = (hshift + 16);
        let zpad = (1 + pad8);
        let lbl = xa_obj_sym("xstr_", sid, mod_);
        xa_asm(
            acc,
            label(lbl),
            quad_data(hdr),
            quad_data(slen),
            ascii(sval),
            zero_bytes(zpad),
            xa_emit_data_strs(tail(strord), mod_)
        )
    }
}

/// Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
pub fn xa_emit_data_fnclos(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let arity = nth(1, frec);
        let flbl = xa_fn_lbl_of(fid, fname, mod_);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let __th_1 = acc;
        let __th_2 = xa_rt_data_cstr(elbl, fname, __th_1);
        let __th_3 = xa_rt_data_bclo(clbl, flbl, arity, __th_2);
        xa_emit_data_fnclos(tail(names), mod_, __th_3)
    }
}

/// Convert a list of exported function names into an AVL string set for O(log n) filtering.
pub fn xa_build_name_set(names: Val, tbl: Val) -> Val {
    if names.is_none() {
        tbl
    } else {
        xa_build_name_set(tail(names), xa_sb_put(head(names), true, tbl))
    }
}

/// Filter the module's function order down to names present in the explicit `(export ...)` set.
pub fn xa_filter_export_names(names: Val, eset: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        if (xa_sb_get(nm, eset)).is_none().is_none() {
            xa_filter_export_names(tail(names), eset, cons(nm, acc))
        } else {
            xa_filter_export_names(tail(names), eset, acc)
        }
    }
}

/// Determine the list of externally visible exported function names (explicit exports, or all non-private functions).
pub fn xa_export_names_for(mod_: Val) -> Val {
    let exps = xa_cmod_xcmexports(mod_);
    if exps.is_none().is_none() {
        xa_filter_export_names(xa_cmod_xcmfunord(mod_), xa_build_name_set(exps, None), None)
    } else {
        xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None)
    }
}

/// Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
pub fn xa_jit_export_uniq_loop(names: Val, utbl: Val) -> Val {
    if names.is_none() {
        true
    } else {
        let uhit = xa_uq_utbl_get(head(names), utbl);
        if ((!uhit.is_none()) &&
            (!tail(uhit).is_none()) &&
            al_truthy(xa_uq_any_nonnull_p(head(tail(uhit))))) {
            panic!("{}", concat("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: ", concat(head(names), " (host-provided arguments are shared; use def- for helpers that take unique parameters)")));
        } else {
            xa_jit_export_uniq_loop(tail(names), utbl)
        }
    }
}

/// JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
/// check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
/// updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
/// xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
pub fn xa_check_jit_export_uniq(mod_: Val) -> Val {
    let _ok = xa_jit_export_uniq_loop(xa_export_names_for(mod_), xa_cmod_utbl(mod_));
    mod_
}

/// Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
pub fn xa_emit_data_exports_body(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let arity = nth(1, frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        xa_asm(
            acc,
            quad_label(elbl),
            quad_label(clbl),
            quad_data(arity),
            xa_emit_data_exports_body(tail(names), mod_)
        )
    }
}

/// Emit the function exports table entries followed by the three-qword zero terminator.
pub fn xa_emit_data_exports(names: Val, mod_: Val, acc: Val) -> Val {
    xa_emit_exports_term_onto(xa_emit_data_exports_body(names, mod_, acc))
}

/// Emit the three-qword zero terminator closing an exports or profiling table.
pub fn xa_emit_exports_term_onto(acc: Val) -> Val {
    xa_asm(acc, quad_data(0), quad_data(0), quad_data(0))
}

/// Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
pub fn xa_emit_exports_btbl_term_onto(acc: Val) -> Val {
    xa_asm(acc, quad_data(0), quad_data(1112817986), quad_data(0))
}

/// Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
pub fn xa_parse_uint_until(s: Val, i: Val, n: Val, end_ch: Val, acc: Val, got_p: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(s, i);
        if (c == end_ch) {
            if al_truthy(got_p) {
                acc
            } else {
                None
            }
        } else if ((c >= 48) && (c <= 57)) {
            xa_parse_uint_until(s, al_wrap((i + 1)), n, end_ch, al_wrap((al_wrap((acc * 10)) + al_wrap((c - 48)))), true)
        } else {
            None
        }
    }
}

/// Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`.
pub fn xa_parse_lam_btbl_fid(lbl: Val, objpfx: Val) -> Val {
    let pl = objpfx.len();
    let n = lbl.len();
    if ((n >= al_wrap((pl + 12))) &&
        ((pl == 0) || al_truthy(string_eq_at(lbl, 0, objpfx))) &&
        al_truthy(string_eq_at(lbl, pl, "xclo_lam_f"))) {
        xa_parse_uint_until(lbl, al_wrap((pl + 10)), n, 95, 0, None)
    } else {
        None
    }
}

/// Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
/// plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
pub fn xa_emit_data_lam_btbl_loop(items: Val, mod_: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && (head(it) == 0) && pairp(tail(it)) && stringp(nth(1, it))) {
            let clbl = nth(1, it);
            if (clbl == "xa_bt_top_bar_mark") {
                xa_asm(
                    acc,
                    quad_data(1),
                    quad_data(0),
                    quad_label("xa_bt_top_bar"),
                    xa_emit_data_lam_btbl_loop(tail(items), mod_)
                )
            } else {
                let fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod_));
                if fid.is_none() {
                    xa_emit_data_lam_btbl_loop(tail(items), mod_, acc)
                } else {
                    let elbl = xa_obj_sym("xen_", fid, mod_);
                    xa_asm(
                        acc,
                        quad_label(elbl),
                        quad_label(clbl),
                        quad_data(0),
                        xa_emit_data_lam_btbl_loop(tail(items), mod_)
                    )
                }
            }
        } else {
            xa_emit_data_lam_btbl_loop(tail(items), mod_, acc)
        }
    }
}

/// Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
pub fn xa_emit_data_prof_loop(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        xa_emit_exports_term_onto(acc)
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let clbl = xa_cat3("xpc_", fid.to_string(), "_c");
        let tlbl = xa_cat3("xpc_", fid.to_string(), "_t");
        xa_asm(
            acc,
            quad_label(elbl),
            label(clbl),
            quad_data(0),
            label(tlbl),
            quad_data(0),
            xa_emit_data_prof_loop(tail(names), mod_)
        )
    }
}

/// Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
pub fn xa_emit_data_prof_table(mod_: Val, acc: Val) -> Val {
    let b0 = xa_asm(acc, align8());
    let b1 = xa_asm(b0, label("xa_prof_table"));
    if xa_cmod_xcmprof(mod_).is_none() {
        xa_asm(b1, quad_data(0))
    } else {
        xa_emit_data_prof_loop(xa_cmod_xcmfunord(mod_), mod_, b1)
    }
}

/// Assemble the entire user `.data` IR section: GC-root global ranges, strings, jump tables, closures, exports, and prof table.
pub fn xa_build_user_data(mod_: Val) -> Val {
    let d0 = xa_asm(None, label("xa_user_globals_start"));
    let d1 = xa_asm(d0, label("xa_const_globals_start"));
    let d2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod_)), mod_, d1);
    let d3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod_)), mod_, d2);
    let d4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod_)), mod_, d3);
    let d4b = xa_asm(d4, label("xa_const_globals_end"));
    let d4c = xa_asm(d4b, label("xa_mut_globals_start"));
    let d4d = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod_)), mod_, d4c);
    let d4e = xa_asm(d4d, label("xa_mut_globals_end"));
    let d5 = xa_asm(d4e, label("xa_user_globals_end"));
    let d6 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod_)), mod_, d5);
    let d7 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod_)), mod_, d6);
    let d8 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod_)), mod_, d7);
    let d8b = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod_)), d8);
    let d9 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod_), mod_, d8b);
    let d10 = xa_asm(d9, label("xa_exports_table"));
    let expnames = xa_export_names_for(mod_);
    let __th_1 = d10;
    let __th_2 = xa_emit_data_exports_body(expnames, mod_, __th_1);
    let __th_3 = xa_emit_exports_btbl_term_onto(__th_2);
    let __th_4 = xa_emit_data_exports_body(xa_cmod_xcmfunord(mod_), mod_, __th_3);
    let __th_5 = xa_emit_data_lam_btbl_loop(xa_cmod_xcmdata(mod_), mod_, __th_4);
    let __th_6 = xa_emit_exports_term_onto(__th_5);
    let __th_7 = xa_emit_data_prof_table(mod_, __th_6);
    reverse(__th_7)
}

/// Pre-emit and relax the shared runtime code and data prefix once at virtual base `0x400000` for fast repeated compiles.
pub fn xa_rt_build_prefix() -> Val {
    let rtcode = reverse(xa_rt_emit_all_code_onto(None));
    let rel = xa_relax_code_chunk(rtcode, 176, 4194304, None);
    let rtend = head(rel);
    let rttbl = nth(1, rel);
    let rtrcode = nth(2, rel);
    let rtdata = reverse(xa_rt_emit_all_data_onto(None));
    vec![rtrcode, rtend, rttbl, rtdata]
}

/// Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
pub fn xa_peephole_for_mod(insts: Val, mod_: Val) -> Val {
    if al_truthy(xa_cmod_o2_p(mod_)) {
        xa_peephole_o2(insts)
    } else {
        xa_peephole(insts)
    }
}

/// Exclude functions matched by `--trace` from the inline table so traced calls are never silently inlined away.
pub fn xa_filter_untraced_names(names: Val, tfn: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        if al_truthy(xa_trace_matches_p(tfn, nm)) {
            xa_filter_untraced_names(tail(names), tfn, acc)
        } else {
            xa_filter_untraced_names(tail(names), tfn, cons(nm, acc))
        }
    }
}

/// Build the module's function-inlining table (`-O1` or `-O2`), excluding traced functions.
pub fn xa_build_inline_tbl_mod(mod_: Val, o2: Val) -> Val {
    let tfn = xa_cmod_trace_fn(mod_);
    let names = if (tfn.is_none() || (tfn.len() == 0)) {
        xa_cmod_xcmfunord(mod_)
    } else {
        xa_filter_untraced_names(xa_cmod_xcmfunord(mod_), tfn, None)
    };
    if al_truthy(o2) {
        xa_build_inline_tbl_o2(names, xa_cmod_xcmfuns(mod_), None)
    } else {
        xa_build_inline_tbl_loop(names, xa_cmod_xcmfuns(mod_), None)
    }
}

/// Compile user S-expression forms into `(code-ir . data-ir)` without tree-shaking.
// !caps: (!jit !io !try)
pub fn xa_build_user_ir(forms: Val) -> Val {
    xa_build_user_ir_shk(forms, None)
}

/// Full non-streaming frontend+codegen pipeline compiling user forms (with optional tree-shaking) into `(code-ir . data-ir)`.
// !caps: (!jit !io !try)
pub fn xa_build_user_ir_shk(forms: Val, shk: Val) -> Val {
    let uforms = xa_expand_user_macros(forms);
    let pforms = xa_prep_forms(uforms);
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let mod0a = xa_cmod_new();
    let mod0 = if (al_truthy(no_tc) || al_truthy(strict_tc)) {
        xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod1 = xa_scan_top_loop_pre(pforms, mod0);
    let mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None)), shk);
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_infer_types_mod(mod1f);
    let inltbl = xa_build_inline_tbl_mod(mod1ty, None);
    let mod1b = xa_cmod_upd(mod1ty, _inline, inltbl);
    let mod2 = xa_compile_defuns_loop(xa_cmod_xcmfunord(mod1b), mod1b);
    let mod3 = xa_compile_lambdas_loop(mod2);
    let mod4 = xa_emit_stdlib_hooks_in(mod3);
    let mod5 = xa_compile_init_program(mod4);
    let optuser = xa_peephole_for_mod(reverse(xa_cmod_xcmcode(mod5)), mod5);
    let udata = xa_build_user_data(mod5);
    cons(optuser, udata)
}

/// Combine user-compiled IR with the full runtime code and data IR into a standalone `(fullcode . fulldata)` pair.
// !caps: (!jit !io !try)
pub fn xa_build_module_ir(forms: Val) -> Val {
    let uir = xa_build_user_ir(forms);
    let rtcode = xa_rt_emit_all_code_onto(None);
    let fullcode = xa_rev_prepend(rtcode, head(uir));
    let rtdata = xa_rt_emit_all_data_onto(None);
    let fulldata = xa_rev_prepend(rtdata, tail(uir));
    cons(fullcode, fulldata)
}

/// Pre-stream the runtime code IR into a reusable streaming-assembler state paired with runtime data IR.
pub fn xa_rt_stream_prefix() -> Val {
    let rtcode = reverse(xa_rt_emit_all_code_onto(None));
    let sst0 = xa_stream_new(176, None);
    let sst1 = xa_stream_add_ir(rtcode, 4194304, sst0);
    let rtdata = reverse(xa_rt_emit_all_data_onto(None));
    cons(sst1, rtdata)
}

/// Peephole-optimize and feed the module's accumulated code IR into the streaming assembler, then clear the buffer.
pub fn xa_stream_flush_mod(mod_: Val, vbase: Val, sst: Val) -> Val {
    let raw = xa_cmod_xcmcode(mod_);
    if raw.is_none() {
        cons(mod_, sst)
    } else {
        let opt = xa_peephole_for_mod(reverse(raw), mod_);
        let nsst = xa_stream_add_ir(opt, vbase, sst);
        let mod2 = xa_cmod_upd(mod_, _code, None);
        cons(mod2, nsst)
    }
}

/// Compile and stream all lifted lambda bodies (including nested ones) into the streaming assembler.
pub fn xa_stream_compile_lambdas(mod_: Val, vbase: Val, sst: Val) -> Val {
    let lams = xa_cmod_xcmlams(mod_);
    if lams.is_none() {
        cons(mod_, sst)
    } else {
        let mod0 = xa_cmod_upd(mod_, _lams, None);
        let pr = xa_stream_lam_batch(reverse(lams), mod0, vbase, sst);
        xa_stream_compile_lambdas(head(pr), vbase, tail(pr))
    }
}

/// Compile and flush one batch of lifted lambda bodies into the streaming assembler.
pub fn xa_stream_lam_batch(lams: Val, mod_: Val, vbase: Val, sst: Val) -> Val {
    if lams.is_none() {
        cons(mod_, sst)
    } else {
        let lr = head(lams);
        let lid = head(lr);
        let ps = nth(1, lr);
        let body = nth(2, lr);
        let fspecs = nth(3, lr);
        let llbl = xa_obj_sym("xlam_", lid, mod_);
        let m0 = xa_cmod_upd(mod_, _code, None);
        let m1 = xa_compile_fn_common(llbl, "", ps, body, fspecs, true, m0);
        let fl = xa_stream_flush_mod(m1, vbase, sst);
        xa_stream_lam_batch(tail(lams), head(fl), vbase, tail(fl))
    }
}

/// Compile each top-level function and its nested lambdas one at a time, streaming bytes incrementally to bound memory.
pub fn xa_stream_compile_defuns(names: Val, mod_: Val, vbase: Val, sst: Val) -> Val {
    if names.is_none() {
        cons(mod_, sst)
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let params = nth(2, frec);
        let body = nth(3, frec);
        let flbl = xa_fn_lbl_of(fid, fname, mod_);
        let m0 = xa_cmod_upd(mod_, _code, None);
        let tr = xa_maybe_trace_fn(fname, params, body, m0);
        let m1 = xa_compile_fn_common(flbl, fname, head(tr), tail(tr), None, None, m0);
        let fl = xa_stream_flush_mod(m1, vbase, sst);
        let lm = xa_stream_compile_lambdas(head(fl), vbase, tail(fl));
        xa_stream_compile_defuns(tail(names), head(lm), vbase, tail(lm))
    }
}

/// Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
pub fn xa_take_drop(xs: Val, k: Val, acc: Val) -> Val {
    if ((k <= 0) || xs.is_none()) {
        cons(reverse(acc), xs)
    } else {
        xa_take_drop(tail(xs), (k - 1), cons(head(xs), acc))
    }
}

/// Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
pub fn xa_par_reset_code(mod_: Val) -> Val {
    cons(None, tail(mod_))
}

/// Clear the pending lambda list in `cmod` slot 5 during parallel chunk compilation.
pub fn xa_par_clear_lams(mod_: Val) -> Val {
    let v = tail(tail(tail(mod_)));
    xa_cmod_with_v(mod_, map_put(v, 5, None))
}

/// Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
pub fn xa_par_collect_str_defs(insts: Val, tbl: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        if (head(ins) == 0) {
            let lbl = nth(1, ins);
            if stringp(lbl) {
                let addr = xa_sb_get_val(lbl, tbl);
                if addr.is_none() {
                    xa_par_collect_str_defs(tail(insts), tbl, acc)
                } else {
                    xa_par_collect_str_defs(tail(insts), tbl, cons(cons(lbl, addr), acc))
                }
            } else {
                xa_par_collect_str_defs(tail(insts), tbl, acc)
            }
        } else {
            xa_par_collect_str_defs(tail(insts), tbl, acc)
        }
    }
}

/// Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
pub fn xa_par_stream_fn(insts: Val, sst: Val, sdefs: Val) -> Val {
    let pos = head(sst);
    let gtbl = nth(1, sst);
    let acc = nth(2, sst);
    let p1 = xa_stream_pass1_align_fn(insts, pos, 0, None, 0);
    if p1.is_none() {
        let out = xa_stream_add_fn_ir(insts, 0, sst);
        cons(out, xa_par_collect_str_defs(insts, nth(1, out), sdefs))
    } else {
        let nlbls = nth(3, p1);
        if (nlbls == 0) {
            cons(vec![head(p1), gtbl, xa_stream_fn_pass2_loop(insts, pos, gtbl, None, None, acc)], sdefs)
        } else {
            let evts = reverse(nth(2, p1));
            let usemap = (nlbls > 8);
            let ltbl = (if al_truthy(usemap) { HashMap::new() } else { None });
            let lay = if al_truthy(nth(4, p1)) {
                {
                    let tbla = if al_truthy(usemap) {
                        xa_build_tbla_map(evts, HashMap::new())
                    } else {
                        xa_build_tbla_alist(evts, None)
                    };
                    let rel = xa_relax_fn_events(evts, pos, 0, tbla, usemap, gtbl, ltbl, None);
                    cons(al_wrap((head(rel) + nth(1, p1))), tail(rel))
                }
            } else {
                {
                    let tp = xa_apply_evts_nobr(evts, 0, usemap, gtbl, ltbl);
                    vec![head(p1), head(tp), tail(tp), None]
                }
            };
            let g1 = nth(1, lay);
            let a1 = xa_stream_fn_pass2_loop(insts, pos, g1, nth(2, lay), nth(3, lay), acc);
            cons(vec![head(lay), g1, a1], xa_par_add_event_defs(evts, g1, sdefs))
        }
    }
}

/// Export only named labels, in reverse definition order matching the worker's original IR walk.
pub fn xa_par_add_event_defs(evts: Val, tbl: Val, acc: Val) -> Val {
    if evts.is_none() {
        acc
    } else {
        let ev = head(evts);
        if (pairp(ev) && ((head(ev) & 63) == 0)) {
            let lbl = tail(tail(ev));
            if stringp(lbl) {
                xa_par_add_event_defs(tail(evts), tbl, cons(cons(lbl, tbl.get(lbl)), acc))
            } else {
                xa_par_add_event_defs(tail(evts), tbl, acc)
            }
        } else {
            xa_par_add_event_defs(tail(evts), tbl, acc)
        }
    }
}

/// Peephole-optimize and assemble one function into a parallel worker's chunk stream, recording exported string label offsets.
pub fn xa_par_flush_ir(mod_: Val, sst: Val, sdefs: Val) -> Val {
    let raw = xa_cmod_xcmcode(mod_);
    if raw.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let opt = xa_peephole_for_mod(reverse(raw), mod_);
        let out = xa_par_stream_fn(opt, sst, sdefs);
        vec![xa_par_reset_code(mod_), head(out), tail(out)]
    }
}

/// Compile and flush a batch of lifted lambdas inside a parallel chunk worker.
pub fn xa_par_lam_batch(lams: Val, mod_: Val, sst: Val, sdefs: Val) -> Val {
    if lams.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let lr = head(lams);
        let lid = head(lr);
        let ps = nth(1, lr);
        let body = nth(2, lr);
        let fspecs = nth(3, lr);
        let llbl = xa_obj_sym("xlam_", lid, mod_);
        let m0 = xa_par_reset_code(mod_);
        let m1 = xa_compile_fn_common(llbl, "", ps, body, fspecs, true, m0);
        let fl = xa_par_flush_ir(m1, sst, sdefs);
        xa_par_lam_batch(tail(lams), head(fl), nth(1, fl), nth(2, fl))
    }
}

/// Drain and compile all lifted lambdas generated inside a parallel chunk worker.
pub fn xa_par_compile_lambdas(mod_: Val, sst: Val, sdefs: Val) -> Val {
    let lams = xa_cmod_xcmlams(mod_);
    if lams.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let mod0 = xa_par_clear_lams(mod_);
        let pr = xa_par_lam_batch(reverse(lams), mod0, sst, sdefs);
        xa_par_compile_lambdas(head(pr), nth(1, pr), nth(2, pr))
    }
}

/// Compile a worker's assigned slice of top-level functions and their lambdas into a relocatable chunk byte stream.
pub fn xa_par_compile_defuns_loop(names: Val, mod_: Val, sst: Val, sdefs: Val) -> Val {
    if names.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let params = nth(2, frec);
        let body = nth(3, frec);
        let flbl = xa_fn_lbl_of(fid, fname, mod_);
        let m0 = xa_par_reset_code(mod_);
        let tr = xa_maybe_trace_fn(fname, params, body, m0);
        let m1 = xa_compile_fn_common(flbl, fname, head(tr), tail(tr), None, None, m0);
        let fl = xa_par_flush_ir(m1, sst, sdefs);
        let lm = xa_par_compile_lambdas(head(fl), nth(1, fl), nth(2, fl));
        xa_par_compile_defuns_loop(tail(names), head(lm), nth(1, lm), nth(2, lm))
    }
}

/// Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
pub fn xa_par_pack_cacc(cacc: Val, rev_idx: Val, pk_fwd: Val, rels_fwd: Val) -> Val {
    if cacc.is_none() {
        vec![rev_idx, pk_fwd.clone(), rels_fwd]
    } else {
        let el = head(cacc);
        if pairp(el) {
            xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(0, pk_fwd), cons(cons(rev_idx, el), rels_fwd))
        } else {
            xa_par_pack_cacc(tail(cacc), al_wrap((rev_idx + 1)), cons(el, pk_fwd), rels_fwd)
        }
    }
}

/// Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
pub fn xa_push_nops(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else {
        xa_push_nops(al_wrap((n - 1)), cons(xa_pk1(144), acc))
    }
}

/// Parallel worker entry point compiling one slice of defuns into packed code bytes, relocations, label offsets, and interned tables.
pub fn xa_par_compile_chunk(task: Val) -> Val {
    let base_id = head(task);
    let chunk_names = nth(1, task);
    let mod1b = nth(2, task);
    let m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let res = xa_par_compile_defuns_loop(chunk_names, m0, xa_stream_new(0, None), None);
    let mf = head(res);
    let csst = nth(1, res);
    let sdefs = nth(2, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]
}

/// Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
pub fn xa_par_shift_defs(sdefs: Val, chunk_vbase: Val, gtbl: Val) -> Val {
    if sdefs.is_none() {
        gtbl
    } else {
        let d = head(sdefs);
        xa_par_shift_defs(tail(sdefs), chunk_vbase, xa_lbl_put(head(d), al_wrap((chunk_vbase + tail(d))), gtbl))
    }
}

/// Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
pub fn xa_par_unpack_pvec(pvec: Val, idx: Val, plen: Val, last: Val, rels: Val, chunk_vbase: Val, acc: Val) -> Val {
    if (idx >= plen) {
        acc
    } else if ((!rels.is_none()) && (idx == al_wrap((last - head(head(rels)))))) {
        let el = tail(head(rels));
        let ref_ = cons(head(el), al_wrap((chunk_vbase + tail(el))));
        xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, tail(rels), chunk_vbase, cons(ref_, acc))
    } else {
        xa_par_unpack_pvec(pvec, al_wrap((idx + 1)), plen, last, rels, chunk_vbase, cons(al_vec_ref(pvec, idx), acc))
    }
}

/// Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
pub fn xa_par_merge_intern_map(ord: Val, tbl: Val) -> Val {
    if ord.is_none() {
        tbl
    } else {
        let it = head(ord);
        if (xa_sb_get(tail(it), tbl)).is_none() {
            xa_par_merge_intern_map(tail(ord), xa_sb_put(tail(it), head(it), tbl))
        } else {
            xa_par_merge_intern_map(tail(ord), tbl)
        }
    }
}

/// Push all elements of a vector onto the pre-interning traversal stack.
pub fn xa_par_push_vec(v: Val, idx: Val, acc: Val) -> Val {
    if (idx < 0) {
        acc
    } else {
        xa_par_push_vec(v, (idx - 1), cons(al_at(v, idx), acc))
    }
}

/// Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
pub fn xa_par_preintern_case_key(k: Val, mod_: Val) -> Val {
    if k.is_none() {
        mod_
    } else if stringp(k) {
        tail(xa_cmod_intern_str(k, mod_))
    } else if numberp(k) {
        if al_truthy(xa_fixnum_fits(k)) {
            mod_
        } else {
            tail(xa_cmod_intern_big(k.to_string(), mod_))
        }
    } else if symbolp(k) {
        let low = string_downcase(k.to_string());
        if (al_eq(k, true) || (low == "else") || (low == "otherwise") || (low == "default")) {
            mod_
        } else {
            tail(xa_cmod_intern_sym(low, mod_))
        }
    } else {
        mod_
    }
}

/// Pre-intern a list of `case` datums before parallel compilation.
pub fn xa_par_preintern_case_keys(ks: Val, mod_: Val) -> Val {
    if pairp(ks).is_none() {
        mod_
    } else {
        xa_par_preintern_case_keys(tail(ks), xa_par_preintern_case_key(head(ks), mod_))
    }
}

/// Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
pub fn xa_par_preintern_case_cls(cls: Val, mod_: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        cons(mod_, stk)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            let kh = head(cl);
            let m1 = if pairp(kh) {
                xa_par_preintern_case_keys(kh, mod_)
            } else {
                xa_par_preintern_case_key(kh, mod_)
            };
            xa_par_preintern_case_cls(tail(cls), m1, cons(tail(cl), stk))
        } else {
            xa_par_preintern_case_cls(tail(cls), mod_, stk)
        }
    }
}

/// Read a pair head only when its length could match a special literal form.
pub fn xa_par_preintern_head(hd: Val) -> Val {
    if symbolp(hd) {
        let s = hd.to_string();
        let n = s.len();
        if ((n == 4) || (n == 5)) {
            string_downcase(s)
        } else {
            ""
        }
    } else {
        ""
    }
}

/// Pre-intern one node; descend into its left child without consing it onto the traversal stack.
pub fn xa_par_preintern_node(cur: Val, rem: Val, mod_: Val) -> Val {
    if stringp(cur) {
        xa_par_preintern_loop(rem, tail(xa_cmod_intern_str(cur, mod_)))
    } else if numberp(cur) {
        if al_truthy(xa_fixnum_fits(cur)) {
            xa_par_preintern_loop(rem, mod_)
        } else {
            xa_par_preintern_loop(rem, tail(xa_cmod_intern_big(cur.to_string(), mod_)))
        }
    } else if pairp(cur) {
        let hd = head(cur);
        let tl = tail(cur);
        let name = xa_par_preintern_head(hd);
        if (name == "quote") {
            xa_par_preintern_loop(rem, if pairp(tl) {
                {
                    let qv = head(tl);
                    if stringp(qv) {
                        tail(xa_cmod_intern_str(qv, mod_))
                    } else if numberp(qv) {
                        if al_truthy(xa_fixnum_fits(qv)) {
                            mod_
                        } else {
                            tail(xa_cmod_intern_big(qv.to_string(), mod_))
                        }
                    } else if (symbolp(qv) && (!qv.is_none()) && (!(al_eq(qv, true)))) {
                        tail(xa_cmod_intern_sym(qv.to_string(), mod_))
                    } else {
                        mod_
                    }
                }
            } else {
                mod_
            })
        } else if ((name == "case") && pairp(tl)) {
            let pr = xa_par_preintern_case_cls(tail(tl), mod_, cons(head(tl), rem));
            xa_par_preintern_loop(tail(pr), head(pr))
        } else if symbolp(hd) {
            xa_par_preintern_node(tl, rem, mod_)
        } else {
            xa_par_preintern_node(hd, cons(tl, rem), mod_)
        }
    } else if vecp(cur) {
        xa_par_preintern_loop(xa_par_push_vec(cur, (cur.len() - 1), rem), mod_)
    } else {
        xa_par_preintern_loop(rem, mod_)
    }
}

/// Visit literals in source order so parallel workers share the same pre-assigned IDs.
pub fn xa_par_preintern_loop(stk: Val, mod_: Val) -> Val {
    if stk.is_none() {
        mod_
    } else {
        xa_par_preintern_node(head(stk), tail(stk), mod_)
    }
}

/// Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
pub fn xa_par_preintern_defuns(names: Val, mod_: Val) -> Val {
    if names.is_none() {
        mod_
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let tr = xa_maybe_trace_fn(fname, nth(2, frec), nth(3, frec), mod_);
        xa_par_preintern_defuns(tail(names), xa_par_preintern_loop(vec![tail(tr)], mod_))
    }
}

/// Merge 4 parallel worker chunk outputs (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
pub fn xa_par_merge_chunks_opts(res_vec: Val, idx: Val, mod1b: Val, vbase: Val, pos: Val, gtbl: Val, acc: Val, cold: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val, keep_vec_p: Val) -> Val {
    if (idx >= res_vec.len()) {
        let mod2 = xa_cmod_upd(
            mod1b,
            _code,
            None,
            _cold,
            cold,
            _id,
            (xa_cmod_xcmid(mod1b) + ((res_vec.len() + 1) * 10000000)),
            _lams,
            None,
            _syms,
            syms,
            _symord,
            symord,
            _strs,
            strs,
            _strord,
            strord,
            _bigs,
            bigs,
            _bigord,
            bigord,
            _quos,
            quos,
            _data,
            data
        );
        cons(mod2, vec![pos, gtbl, acc])
    } else {
        let cres = al_at(res_vec, idx);
        let cpos = nth(0, cres);
        let plen = nth(1, cres);
        let pvec = nth(2, cres);
        let rels = nth(3, cres);
        let sdefs = nth(4, cres);
        let cvbase = al_wrap((vbase + pos));
        let gtbl1 = xa_par_shift_defs(sdefs, cvbase, gtbl);
        let acc1 = if al_truthy(keep_vec_p) {
            (if (plen == 0) { acc } else { cons(vec![pvec, plen, rels, cvbase], acc) })
        } else {
            xa_par_unpack_pvec(pvec, 0, plen, al_wrap((plen - 1)), rels, cvbase, acc)
        };
        let cold1 = xa_append_fast(nth(5, cres), cold);
        let csyms = nth(6, cres);
        let cstrs = nth(7, cres);
        let cbigs = nth(8, cres);
        let syms1 = xa_par_merge_intern_map(csyms, syms);
        let symord1 = xa_append_fast(csyms, symord);
        let strs1 = xa_par_merge_intern_map(cstrs, strs);
        let strord1 = xa_append_fast(cstrs, strord);
        let bigs1 = xa_par_merge_intern_map(cbigs, bigs);
        let bigord1 = xa_append_fast(cbigs, bigord);
        let quos1 = xa_append_fast(nth(9, cres), quos);
        let data1 = xa_append_fast(nth(10, cres), data);
        xa_par_merge_chunks_opts(res_vec, (idx + 1), mod1b, vbase, al_wrap((pos + cpos)), gtbl1, acc1, cold1, syms1, symord1, strs1, strord1, bigs1, bigord1, quos1, data1, keep_vec_p)
    }
}

/// Merge parallel worker chunks unpacking each chunk's `i64-vec` directly into the streaming code accumulator.
pub fn xa_par_merge_chunks(res_vec: Val, idx: Val, mod1b: Val, vbase: Val, pos: Val, gtbl: Val, acc: Val, cold: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val) -> Val {
    xa_par_merge_chunks_opts(res_vec, idx, mod1b, vbase, pos, gtbl, acc, cold, syms, symord, strs, strord, bigs, bigord, quos, data, None)
}

/// Partition top-level function names into `nw` contiguous parallel codegen tasks with disjoint label ID ranges.
pub fn xa_par_mk_defun_tasks(names: Val, idx: Val, nw: Val, q: Val, r: Val, id0: Val, mod1p: Val, acc: Val) -> Val {
    if (idx >= nw) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let sz = al_wrap((q + (if (idx < r) { 1 } else { 0 })));
        let sp = xa_take_drop(names, sz, None);
        let base_id = (id0 + ((idx + 1) * 10000000));
        xa_par_mk_defun_tasks(tail(sp), al_wrap((idx + 1)), nw, q, r, id0, mod1p, cons(vec![base_id, head(sp), mod1p], acc))
    }
}

/// Compile top-level functions via parallel `pmap-vec` workers (16-way work-stealing for >=640 defs, 8-way for >=320, 4-way for >=160) when non-sandbox, else stream sequentially.
pub fn xa_par_compile_defuns(names: Val, mod1b: Val, vbase: Val, sst0: Val) -> Val {
    let n_defuns = xa_list_len(names);
    if ((n_defuns >= 160) && xa_cmod_sandbox_p(mod1b).is_none()) {
        let mod1p = xa_par_preintern_defuns(names, mod1b);
        let nw = (if (n_defuns >= 640) { 16 } else { (if (n_defuns >= 320) { 8 } else { 4 }) });
        let q = al_wrap(al_div(n_defuns, nw));
        let r = al_mod(n_defuns, nw);
        let tasks = xa_par_mk_defun_tasks(names, 0, nw, q, r, xa_cmod_xcmid(mod1p), mod1p, None);
        let res_vec = pmap_vec(xa_par_compile_chunk, tasks);
        let pos0 = head(sst0);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst0));
        xa_par_merge_chunks_opts(res_vec, 0, mod1p, vbase, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(mod1p), xa_cmod_xcmsyms(mod1p), xa_cmod_xcmsymord(mod1p), xa_cmod_xcmstrs(mod1p), xa_cmod_xcmstrord(mod1p), xa_cmod_xcmbigs(mod1p), xa_cmod_xcmbigord(mod1p), xa_cmod_xcmquos(mod1p), xa_cmod_xcmdata(mod1p), true)
    } else {
        xa_stream_compile_defuns(names, mod1b, vbase, sst0)
    }
}

/// Emit startup code setting `rt_flag_pure_binary = 1` in standalone `--pure` ELF binaries.
pub fn xa_emit_pure_flag(initlbl: Val, vbase: Val, mod_: Val, acc: Val) -> Val {
    if (al_truthy(xa_cmod_xcmpure(mod_)) &&
        xa_cmod_sandbox_p(mod_).is_none() &&
        (initlbl == "xa_init_program") &&
        (vbase == 4194304)) {
        xa_asm(acc, mov_ri(0, 1), mov_ripr("rt_flag_pure_binary", 0))
    } else {
        acc
    }
}

/// Install the compiled `xa-std-sort-keys` function pointer into the sandbox TLS hook slot at sandbox unit initialization.
pub fn xa_emit_sb_sort_hook(mod_: Val, acc: Val) -> Val {
    if xa_cmod_sandbox_p(mod_).is_none() {
        acc
    } else {
        let hit = xa_sb_get("xa-std-sort-keys", xa_cmod_xcmfuns(mod_));
        if hit.is_none() {
            acc
        } else {
            let flbl = xa_fn_lbl_of(head(tail(hit)), "xa-std-sort-keys", mod_);
            xa_asm(acc, lea_rip(0, flbl), mov_gsr(xa_rt_tls_sortkeys_off(), 0))
        }
    }
}

/// Compile and stream the module init routine (`initlbl`) along with its lambdas, quotes, symbols, bignums, and top-level forms.
pub fn xa_stream_compile_init_as(initlbl: Val, mod_: Val, vbase: Val, sst: Val) -> Val {
    let fres = xa_analyze_fn_body_with(None, xa_cmod_xcmtops(mod_));
    let boxed = head(fres);
    let cset = nth(1, fres);
    let mset = nth(2, fres);
    if (al_truthy(xa_cmod_xcmpure(mod_)) && boxed.is_none().is_none()) {
        panic!("{}", "Pure mode forbids captured mutable cell");
    } else {
        let initregs = vec![3, 14, 15];
        let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, boxed, cset, None, mset, None, initregs, 0, None);
        let tmod0 = xa_cmod_upd(mod_, _code, None, _cold, None);
        let rtop = xa_init_tops_loop(xa_cmod_xcmtops(tmod0), ctx0, tmod0);
        let ctx1 = head(rtop);
        let tmod1 = tail(rtop);
        let topcode = reverse(xa_cmod_xcmcode(tmod1));
        let topcold = reverse(xa_cmod_xcmcold(tmod1));
        let tmod2 = xa_cmod_upd(tmod1, _code, None, _cold, None);
        let has_tlam = ((initlbl == "xa_init_program") && (!xa_cmod_xcmlams(tmod2).is_none()));
        let sst0b = if al_truthy(has_tlam) {
            xa_stream_add_ir(vec![vec![0, "xa_bt_top_bar"]], vbase, sst)
        } else {
            sst
        };
        let tmod2b = if al_truthy(has_tlam) {
            xa_cmod_emit_data(vec![0, "xa_bt_top_bar_mark"], tmod2)
        } else {
            tmod2
        };
        let lpr = xa_stream_compile_lambdas(tmod2b, vbase, sst0b);
        let tmod3 = head(lpr);
        let sst1 = tail(lpr);
        let qmod0 = xa_cmod_upd(tmod3, _code, None);
        let rquos = reverse(xa_cmod_xcmquos(qmod0));
        let allowskip = (xa_cmod_sandbox_p(qmod0).is_none() && ((initlbl == "xa_init_program") && (vbase == 4194304)));
        if (xa_cmod_sandbox_p(qmod0).is_none() && (vbase == 4194304) && (xa_list_len(rquos) >= 16)) {
            let pi = xa_init_preintern_quotes(rquos, xa_fnctx_xfcslot(ctx1), xa_fnctx_xfcmaxslot(ctx1), 0, None, qmod0);
            let maxs = nth(0, pi);
            let totw = nth(1, pi);
            let wquos = nth(2, pi);
            let smod2 = nth(3, pi);
            let nslots0 = (3 + maxs);
            let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
            let objpfx = xa_cmod_xcmobjpfx(smod2);
            let pbuf0 = xa_asm(None, label(initlbl));
            let pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0);
            let pbuf2 = xa_emit_sb_sort_hook(smod2, xa_emit_pure_flag(initlbl, vbase, smod2, pbuf1));
            let pbuf3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, pbuf2);
            let pbuf4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf3);
            let sst2 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf4), smod2), vbase, sst1);
            let sst3 = xa_init_stream_par_quotes(wquos, totw, xa_fnctx_xfcslot(ctx1), xa_cmod_o2_p(smod2), smod2, vbase, sst2);
            let fbuf = (if al_truthy(allowskip) { xa_asm(None, call("rt_freeze_const_globals")) } else { None });
            let tpr = xa_emit_init_topcode(topcode, allowskip, smod2, fbuf);
            let smod2b = tail(tpr);
            let tbuf = xa_rev_prepend(topcold, xa_rt_epi_onto(head(tpr)));
            let sst4 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), vbase, sst3);
            let smod3 = xa_cmod_upd(smod2b, _code, None);
            cons(smod3, sst4)
        } else {
            let rq = xa_init_quotes_loop(rquos, ctx1, qmod0);
            let ctx2 = head(rq);
            let qmod1 = tail(rq);
            let quocode = reverse(xa_cmod_xcmcode(qmod1));
            let smod2 = xa_cmod_upd(qmod1, _code, None);
            let objpfx = xa_cmod_xcmobjpfx(smod2);
            let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
            let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
            let buf = xa_asm(None, label(initlbl));
            let buf_2 = xa_emit_sandbox_stackchk(smod2, nslots, buf);
            let buf_3 = xa_rt_pro_with(nslots, 0, buf_2);
            let buf_4 = xa_emit_sb_sort_hook(smod2, xa_emit_pure_flag(initlbl, vbase, smod2, buf_3));
            let buf_5 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_4);
            let buf_6 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_5);
            let buf_7 = xa_rev_prepend(quocode, buf_6);
            let buf_8 = (if al_truthy(allowskip) { xa_asm(buf_7, call("rt_freeze_const_globals")) } else { buf_7 });
            let tpr = xa_emit_init_topcode(topcode, allowskip, smod2, buf_8);
            let smod2b = tail(tpr);
            let buf_9 = xa_rt_epi_onto(head(tpr));
            let buf_10 = xa_rev_prepend(topcold, buf_9);
            let opt = xa_peephole_for_mod(reverse(buf_10), smod2b);
            let sst2 = xa_stream_add_ir(opt, vbase, sst1);
            let smod3 = xa_cmod_upd(smod2b, _code, None);
            cons(smod3, sst2)
        }
    }
}

/// Expand user macros and compile forms into a streaming ELF/JIT image with full option flags (`pfx`, `shk`, `prof`, `pure`, `o2`, `cflags`).
// !caps: (!jit !io !try)
pub fn xa_compile_stream_opts3(forms: Val, pfx: Val, shk: Val, prof: Val, pure: Val, o2: Val, cflags: Val) -> Val {
    let cf = xa_cflags_with_tc(cflags, al_or(xa_nth_safe(6, cflags), || xa_cli_no_typecheck_p()), al_or(xa_nth_safe(8, cflags), || xa_cli_strict_types_p()));
    xa_compile_stream_opts3_core(xa_expand_user_macros(forms), pfx, shk, prof, pure, o2, cf)
}

/// Compile pre-macro-expanded forms into a streaming ELF/JIT image with full option flags.
pub fn xa_compile_stream_opts3_pre(forms: Val, pfx: Val, shk: Val, prof: Val, pure: Val, o2: Val, cflags: Val) -> Val {
    xa_compile_stream_opts3_core(forms, pfx, shk, prof, pure, o2, cflags)
}

/// Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
/// reusing precomputed `mres-tbl` entries during fixparam inference.
pub fn xa_o2_precheck_types_with(mod_: Val, mres_tbl: Val) -> Val {
    if (al_truthy(xa_cmod_no_typecheck_p(mod_)) ||
        al_truthy(xa_typ_table_empty_p(xa_cmod_typtbl(mod_)))) {
        None
    } else {
        xa_infer_types_mod_opts(xa_infer_fixparams_with(mod_, mres_tbl), true, None)
    }
}

/// Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away.
pub fn xa_o2_precheck_types(mod_: Val) -> Val {
    xa_o2_precheck_types_with(mod_, None)
}

/// Transfer precomputed fixparams and inferred types from `prety` onto an unchanged `-O2` module and attach `$f64` ABI.
pub fn xa_o2_reuse_prety(mod1t: Val, prety: Val) -> Val {
    let v = tail(tail(tail(mod1t)));
    let mod1f = xa_cmod_with_v(mod1t, map_put(v, 17, xa_cmod_xcmfixparams(prety)));
    let mod1ty = xa_cmod_set_typtbl(mod1f, xa_cmod_typtbl(prety));
    xa_o2_attach_f64abi(mod1ty)
}

/// Core streaming compilation pipeline: scan, uniqueness/caps/shake, `-O2` transforms, type/fixnum inference,
/// parallel codegen, and ELF finish (optionally allowing host stash ops in trusted evaluator builds).
pub fn xa_compile_stream_opts3_core_opts(forms: Val, pfx: Val, shk: Val, prof: Val, pure: Val, o2: Val, cflags: Val, allow_stash: Val) -> Val {
    let pforms = xa_prep_forms_opts(forms, true, allow_stash);
    let mod0a = xa_cmod_new();
    let xcmo2 = (if (al_truthy(o2) || (!cflags.is_none())) { vec![o2, None, None, cflags] } else { None });
    let mod0 = xa_cmod_upd(mod0a, _prof, prof, _pure, true, _o2, xcmo2);
    let mod1 = xa_scan_top_loop_pre(pforms, mod0);
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, shk.is_none()));
    let mod1s = xa_shake_mod(mod1u, shk);
    let mod1c = xa_check_caps_mod(
        if (shk.is_none() || xa_cmod_caps(mod1s).is_none()) {
            mod1s
        } else {
            xa_check_fn_caps_mod(mod1s, true)
        }
    );
    let mres0 = if al_truthy(o2) {
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
    } else {
        None
    };
    let prety = (if al_truthy(o2) { xa_o2_precheck_types_with(mod1c, mres0) } else { None });
    let mod1pre = (if al_truthy(o2) { xa_o2_precheck_mod_with(mod1c, mres0) } else { mod1c });
    let tr = if al_truthy(o2) {
        xa_o2_transform_mod_mres_opts(mod1pre, mres0, (!prety.is_none()))
    } else {
        vec![mod1pre, true, None]
    };
    let mod1t = nth(0, tr);
    let rwchg = nth(1, tr);
    let mres1 = nth(2, tr);
    let mod1ty = if (al_truthy(o2) && (!prety.is_none()) && rwchg.is_none()) {
        xa_o2_reuse_prety(mod1t, prety)
    } else {
        xa_infer_types_mod_opts(xa_infer_fixparams_with(mod1t, mres1), prety.is_none(), true)
    };
    let inltbl = xa_build_inline_tbl_mod(mod1ty, o2);
    let mod1b = xa_cmod_upd(mod1ty, _inline, inltbl);
    let sst0 = head(pfx);
    let rtdata = tail(pfx);
    let dpr = xa_par_compile_defuns(xa_cmod_xcmfunord(mod1b), xa_trace_cache_retcounts(mod1b), 4194304, sst0);
    let mod2 = head(dpr);
    let sst1 = tail(dpr);
    let mod2c = xa_cmod_upd(mod2, _code, None);
    let hmod = xa_emit_stdlib_hooks_in(mod2c);
    let hpr = xa_stream_flush_mod(hmod, 4194304, sst1);
    let ipr = xa_stream_compile_init_as("xa_init_program", head(hpr), 4194304, tail(hpr));
    let modf = head(ipr);
    let sstf = tail(ipr);
    let udata = xa_build_user_data(modf);
    xa_stream_finish_elf(sstf, rtdata, udata, 180224)
}

/// Compile forms into a streaming ELF image with optional shaking, profiling, purity, and `-O2` (no extra `cflags`).
// !caps: (!jit !io !try)
pub fn xa_compile_stream_opts2(forms: Val, pfx: Val, shk: Val, prof: Val, pure: Val, o2: Val) -> Val {
    xa_compile_stream_opts3(forms, pfx, shk, prof, pure, o2, None)
}

/// Compile forms into a streaming ELF image at `-O1` with shaking, profiling, and purity options.
// !caps: (!jit !io !try)
pub fn xa_compile_stream_opts(forms: Val, pfx: Val, shk: Val, prof: Val, pure: Val) -> Val {
    xa_compile_stream_opts2(forms, pfx, shk, prof, pure, None)
}

/// Compile forms into a pure streaming ELF image at `-O1` using a pre-built runtime stream prefix.
// !caps: (!jit !io !try)
pub fn xa_compile_stream_core(forms: Val, pfx: Val, shk: Val, prof: Val) -> Val {
    xa_compile_stream_opts(forms, pfx, shk, prof, true)
}

/// Compile forms at `-O1` without shaking or profiling against a pre-built runtime stream prefix.
// !caps: (!jit !io !try)
pub fn xa_stream_compile_pfx(forms: Val, pfx: Val) -> Val {
    xa_compile_stream_core(forms, pfx, None, None)
}

/// Compile forms into GNU assembler (`.s`) text using the non-streaming full module IR builder.
// !caps: (!jit !io !try)
pub fn xa_compile_to_gas(forms: Val) -> Val {
    let ir = xa_build_module_ir(forms);
    let code = head(ir);
    let data = tail(ir);
    xa_emit_gas(code, data, 180224)
}

/// Compile forms into a hex-encoded ELF64 binary string via the non-streaming module IR path.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_res(forms: Val) -> Val {
    let ir = xa_build_module_ir(forms);
    let code = head(ir);
    let data = tail(ir);
    xa_emit_elf_hex(code, data, 180224)
}

/// Core streaming compilation pipeline for normal user code (strict internal-op checks).
pub fn xa_compile_stream_opts3_core(forms: Val, pfx: Val, shk: Val, prof: Val, pure: Val, o2: Val, cflags: Val) -> Val {
    xa_compile_stream_opts3_core_opts(forms, pfx, shk, prof, pure, o2, cflags, None)
}

/// Compile forms at `-O1` into a packed `(size . byte-chunks)` ELF64 image with a fresh runtime stream prefix.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_packed(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_core(forms, pfx, None, None)
}

/// Compile trusted `tools/xa_eval_ext.aln` into a packed ELF64 image with host `TLS[65480]` stash ops enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_eval(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    let cf = xa_cflags_with_tc(None, xa_cli_no_typecheck_p(), xa_cli_strict_types_p());
    xa_compile_stream_opts3_core_opts(xa_expand_user_macros_opts(forms, true), pfx, None, None, None, None, cf, true)
}

/// Compile forms at `-O1` with tree-shaking enabled into a packed ELF64 image.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_shaken(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_core(forms, pfx, true, None)
}

/// Compile forms at `-O2` without tree-shaking into a packed ELF64 image.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_o2(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_opts2(forms, pfx, None, None, None, true)
}

/// Compile forms at `-O2` with tree-shaking enabled into a packed ELF64 image.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_shaken_o2(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_opts2(forms, pfx, true, None, None, true)
}

/// Compile forms at `-O1` with `--profile` RDTSC instrumentation into a packed ELF64 image.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_profiled(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_core(forms, pfx, None, true)
}

/// Compile forms at `-O1` with both tree-shaking and `--profile` enabled into a packed ELF64 image.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_shaken_profiled(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_core(forms, pfx, true, true)
}

/// Compile forms at `-O1` with runtime `requires`/`ensures` contract checks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_contracts(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_opts3(forms, pfx, None, None, None, None, vec![true, None, None])
}

/// Compile forms at `-O2` with runtime `requires`/`ensures` contract checks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_contracts_o2(forms: Val) -> Val {
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_opts3(forms, pfx, None, None, None, true, vec![true, None, None])
}

/// Full-featured ELF64 entrypoint accepting capability specs, shaking, profiling, purity, `-O2`, contracts, and `--trace`.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    let cspec = xa_parse_caps_spec(caps_str);
    let tfn = (if (stringp(trace_fn) && (trace_fn.len() > 0)) { trace_fn } else { None });
    let cflags = if (al_truthy(contracts) || (!cspec.is_none()) || (!tfn.is_none())) {
        vec![contracts, cspec, None, tfn]
    } else {
        None
    };
    let pfx = xa_rt_stream_prefix();
    xa_compile_stream_opts3(forms, pfx, shk, prof, pure, o2, cflags)
}

/// ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, contracts, and `--trace` flags (profiling off).
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    xa_compile_to_elf_full_prof(forms, caps_str, shk, None, pure, o2, contracts, trace_fn)
}

/// ELF64 compilation entrypoint with capability, shaking, purity, `-O2`, and contracts flags (profiling and tracing off).
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_caps(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val, contracts: Val) -> Val {
    xa_compile_to_elf_full(forms, caps_str, shk, pure, o2, contracts, None)
}

/// Compile forms at `-O1` and serialize the resulting ELF64 image to a lowercase hex string.
// !caps: (!jit !io !try)
pub fn xa_compile_to_elf_hex_str(forms: Val) -> Val {
    let packed = xa_compile_to_elf_packed(forms);
    xa_chunks_to_hex_loop(tail(packed), None)
}

/// Compile forms via non-streaming user IR against a pre-relaxed runtime prefix into an ELF64 image.
// !caps: (!jit !io !try)
pub fn xa_compile_pfx(forms: Val, pfx: Val) -> Val {
    let uir = xa_build_user_ir(forms);
    xa_emit_elf_pfx(pfx, head(uir), tail(uir), 180224)
}

/// Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_jit(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    xa_be_a64_compile_jit(forms, symalist, jitvbase)
}

/// Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: !io
pub fn xa_compile_air_a64_to_jit_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
}

/// Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: (!jit !io !try)
pub fn xa_compile_air_x64_to_jit(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    xa_be_x64_compile_jit(forms, symalist, jitvbase)
}

/// Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: !io
pub fn xa_compile_air_x64_to_jit_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
}

/// Find the two runtime architecture markers without building a throwaway assembler label map.
/// AArch64 takes precedence if both markers are present, just as in the legacy table lookup.
pub fn xa_jit_host_kind(symalist: Val, air_x64_p: Val) -> Val {
    if symalist.is_none() {
        if al_truthy(air_x64_p) {
            sym("air-x64")
        } else {
            sym("legacy")
        }
    } else {
        let nm = head(head(symalist));
        if (nm == "__xa_arch_a64") {
            sym("air-a64")
        } else if (nm == "__xa_arch_x64_air") {
            xa_jit_host_kind(tail(symalist), true)
        } else {
            xa_jit_host_kind(tail(symalist), air_x64_p)
        }
    }
}

/// Compile user forms into a relocatable W^X JIT code/data payload at `jitvbase`, routed by the host runtime's
/// `rt_jit_symtab` marker. Only the legacy path needs an assembler label map here.
// !caps: (!jit !io !try)
pub fn xa_jit_compile(forms: Val, symalist: Val, jitvbase: Val) -> Val {
    let __xar_case_k = xa_jit_host_kind(symalist, None);
    if __xar_case_k == sym("air-a64") {
        xa_be_a64_compile_jit(forms, symalist, jitvbase)
    } else if __xar_case_k == sym("air-x64") {
        xa_be_x64_compile_jit(forms, symalist, jitvbase)
    } else {
        let seedtbl = xa_build_sym_tbl_loop(symalist, None);
        let uforms = xa_expand_user_macros(forms);
        let mforms = xa_prep_forms_with(uforms, xa_forms_use_std_p(vec![uforms]));
        let no_tc = xa_cli_no_typecheck_p();
        let strict_tc = xa_cli_strict_types_p();
        let mod0a = xa_cmod_new();
        let mod0 = if (al_truthy(no_tc) || al_truthy(strict_tc)) {
            xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
        } else {
            mod0a
        };
        let mod1 = xa_scan_top_loop_pre(mforms, mod0);
        let mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), None)), None);
        let mod1f = xa_infer_fixparams(mod1s);
        let mod1ty = xa_infer_types_mod(mod1f);
        let inltbl = xa_build_inline_tbl_mod(mod1ty, None);
        let mod1b = xa_cmod_upd(mod1ty, _inline, inltbl);
        let sst0 = xa_stream_new(0, seedtbl);
        let dpr = xa_stream_compile_defuns(xa_cmod_xcmfunord(mod1b), mod1b, jitvbase, sst0);
        let ipr = xa_stream_compile_init_as("xa_init_program", head(dpr), jitvbase, tail(dpr));
        let modf = head(ipr);
        let sstf = tail(ipr);
        let udata = xa_build_user_data(modf);
        xa_stream_finish_jit(sstf, udata, jitvbase)
    }
}

/// Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
/// source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
/// deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
/// minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
/// nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
/// capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
/// Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
/// list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
/// total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
/// form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
/// captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
/// the captured references). Worst-case compile time at the limits is
/// ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
pub fn xa_sbx_push_kids(x: Val, d: Val, ld: Val, inq: Val, wlim: Val, n: Val, syms: Val, stk: Val) -> Val {
    if pairp(x) {
        if (n >= wlim) {
            "wide"
        } else {
            let stk1 = (if pairp(head(x)) { cons(vec![head(x), d, ld, inq], stk) } else { stk });
            let syms1 = (if symbolp(head(x)) { (syms + 1) } else { syms });
            xa_sbx_push_kids(tail(x), d, ld, inq, wlim, (n + 1), syms1, stk1)
        }
    } else {
        vec![stk, n, syms]
    }
}

/// Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
pub fn xa_sbx_head_is(form: Val, nm: Val) -> Val {
    if pairp(form) {
        let hd = head(form);
        if symbolp(hd) {
            (hd.to_string() == nm)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
pub fn xa_sbx_arith_head_p(form: Val) -> Val {
    if al_truthy(xa_sbx_head_is(form, "+")) {
        true
    } else if al_truthy(xa_sbx_head_is(form, "-")) {
        true
    } else {
        xa_sbx_head_is(form, "*")
    }
}

/// Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
pub fn xa_sbx_msg_shape() -> Val {
    "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)"
}

/// Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
pub fn xa_sbx_msg_cost() -> Val {
    "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)"
}

/// Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
pub fn xa_sbx_step(r: Val, form: Val, ld: Val, tot: Val, wtot: Val, lw: Val, maxd: Val) -> Val {
    let tot2 = (tot + nth(1, r));
    if (tot2 > 10000) {
        xa_sbx_msg_shape()
    } else {
        let argc = (nth(1, r) - 1);
        let w2 = (if al_truthy(xa_sbx_arith_head_p(form)) { (wtot + (argc * argc)) } else { wtot });
        let lw2 = (lw + (ld * nth(2, r)));
        if (w2 > 131072) {
            xa_sbx_msg_cost()
        } else if (lw2 > 1500) {
            xa_sbx_msg_cost()
        } else {
            xa_sbx_depth_loop(head(r), maxd, tot2, w2, lw2)
        }
    }
}

/// Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
pub fn xa_sbx_depth_loop(stk: Val, maxd: Val, tot: Val, wtot: Val, lw: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let top = head(stk);
        let form = head(top);
        let d = nth(1, top);
        let ld = (nth(2, top) + (if al_truthy(xa_sbx_head_is(form, "lambda")) { 1 } else { 0 }));
        let inq = al_or(nth(3, top), || xa_sbx_head_is(form, "quote"));
        if (d > maxd) {
            xa_sbx_msg_shape()
        } else if (ld > 24) {
            xa_sbx_msg_cost()
        } else {
            let r = xa_sbx_push_kids(form, (d + 1), ld, inq, (if al_truthy(inq) { 4096 } else { 2048 }), 0, 0, tail(stk));
            if stringp(r) {
                xa_sbx_msg_shape()
            } else {
                xa_sbx_step(r, form, ld, tot, wtot, lw, maxd)
            }
        }
    }
}

/// Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
pub fn xa_sbx_check_depth(forms: Val) -> Val {
    let r = xa_sbx_depth_loop(vec![vec![forms, 0, 0, None]], 256, 0, 0, 0);
    if stringp(r) {
        panic!("{}", r);
    } else {
        true
    }
}

/// Hardened sandbox JIT compiler enforcing AST shape/cost limits, purity, capability isolation, fuel checks, and
/// no-defmacro rules, routed like `xa-jit-compile` (AIR AArch64, AIR x86-64 on air-m4b hosts, else legacy x86-64).
// !caps: !io
pub fn xa_jit_compile_sandbox(forms0: Val, symalist: Val, jitvbase: Val, caps: Val) -> Val {
    let __xar_case_k = xa_jit_host_kind(symalist, None);
    if __xar_case_k == sym("air-a64") {
        xa_be_a64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    } else if __xar_case_k == sym("air-x64") {
        xa_be_x64_compile_jit_sandbox(forms0, symalist, jitvbase, caps)
    } else {
        let seedtbl = xa_build_sym_tbl_loop(symalist, None);
        let forms = xa_norm_vec_lits(forms0);
        let _dchk = xa_sbx_check_depth(forms);
        let _chk = xa_check_no_internal_ops(forms);
        let _pchk = xa_check_pure_syntax(forms);
        let _sbok = xa_sb_validate_ast(forms);
        let _nchk = xa_mod_chk_nested_modimp(forms);
        let mforms = (if al_truthy(xa_mod_has_forms_p(forms)) { xa_expand_modules(forms) } else { forms });
        let _nomac = if al_truthy(xa_umac_has_defmacro_p(mforms)) {
            panic!("{}", "defmacro is not supported inside xa-jit-sandbox; pre-expand macros first")
        } else {
            true
        };
        let expanded = xa_expand_macros_lim(mforms, 20000);
        let _dchk2 = xa_sbx_check_depth(expanded);
        let _nstd = xa_sb_check_no_std_redef(expanded);
        let pforms = xa_append_fast(xa_prep_std_forms(expanded), expanded);
        let cspec = xa_sandbox_caps_spec(caps);
        let cf = xa_cflags_with_tc(vec![None, cspec, true], xa_cli_no_typecheck_direct_p(), xa_cli_strict_types_direct_p());
        let mod0a = xa_cmod_new();
        let mod0 = xa_cmod_upd(mod0a, _pure, true, _o2, vec![None, None, None, cf]);
        let mod1 = xa_scan_top_loop(pforms, mod0);
        let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(xa_check_jit_export_uniq(mod1), true));
        let mod1s = xa_shake_mod(mod1u, None);
        let mod1c = xa_check_caps_mod(mod1s);
        let mod1f = xa_infer_fixparams(mod1c);
        let mod1ty = xa_infer_types_mod(mod1f);
        let inltbl = None;
        let mod1b = xa_cmod_upd(mod1ty, _inline, inltbl);
        let sst0 = xa_stream_new(0, seedtbl);
        let dpr = xa_stream_compile_defuns(xa_cmod_xcmfunord(mod1b), mod1b, jitvbase, sst0);
        let ipr = xa_stream_compile_init_as("xa_init_program", head(dpr), jitvbase, tail(dpr));
        let modf = head(ipr);
        let sstf = tail(ipr);
        let udata = xa_build_user_data(modf);
        xa_stream_finish_jit(sstf, udata, jitvbase)
    }
}

/// Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external.
pub fn xa_xao_text_rel5(opc: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if (!(al_truthy(xa_sb_has_p(lbl, tbl)))) {
        xa_xao_text_loop(rem, (pos + 5), tbl, cons(xa_pk1_u32(opc, 0), chs), defs, cons(cons((pos + 1), lbl), rels))
    } else {
        xa_xao_text_loop(rem, (pos + 5), tbl, xa_enc_rel5_raw(opc, lbl, pos, tbl, chs), defs, rels)
    }
}

/// Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations.
pub fn xa_xao_text_jcc(cc: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if (!(al_truthy(xa_sb_has_p(lbl, tbl)))) {
        xa_xao_text_jcc_ext(cc, lbl, pos, rem, tbl, chs, defs, rels)
    } else {
        xa_xao_text_loop(rem, (pos + 6), tbl, xa_enc_jcc_raw(cc, lbl, pos, tbl, chs), defs, rels)
    }
}

/// Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry.
pub fn xa_xao_text_jcc_ext(cc: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    let ccnum = xa_cc_code(cc);
    let opc2 = (128 + ccnum);
    let pk = xa_pk2_u32(15, opc2, 0);
    xa_xao_text_loop(rem, (pos + 6), tbl, cons(pk, chs), defs, cons(cons((pos + 2), lbl), rels))
}

/// Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external.
pub fn xa_xao_text_ripop(opc: Val, r: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if (!(al_truthy(xa_sb_has_p(lbl, tbl)))) {
        xa_xao_text_ripop_ext(opc, r, lbl, pos, rem, tbl, chs, defs, rels)
    } else {
        xa_xao_text_loop(rem, (pos + 7), tbl, xa_enc_ripop_raw(opc, r, lbl, pos, tbl, chs), defs, rels)
    }
}

/// Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry.
pub fn xa_xao_text_ripop_ext(opc: Val, r: Val, lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    let rex = xa_rex(1, xa_reg_hi(r), 0, 0);
    let mrm = xa_modrm(0, xa_reg_lo(r), 5);
    let pk = xa_pk3_u32(rex, opc, mrm, 0);
    xa_xao_text_loop(rem, (pos + 7), tbl, cons(pk, chs), defs, cons(cons((pos + 3), lbl), rels))
}

/// Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations.
pub fn xa_xao_text_loop(insts: Val, pos: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if insts.is_none() {
        vec![pos, reverse(chs), reverse(defs), reverse(rels)]
    } else {
        let ins = head(insts);
        let rem = tail(insts);
        let op = head(ins);
        if (op == 0) {
            xa_xao_text_lbl(nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 7) {
            xa_xao_text_rel5(233, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 9) {
            xa_xao_text_rel5(232, nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 5) {
            xa_xao_text_jcc(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 15) {
            xa_xao_text_ripop(141, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 16) {
            xa_xao_text_ripop(139, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
        } else if (op == 17) {
            xa_xao_text_ripop(137, nth(2, ins), nth(1, ins), pos, rem, tbl, chs, defs, rels)
        } else {
            let sz = xa_inst_size(ins, pos);
            let nchs = xa_enc_inst_raw(ins, pos, tbl, chs);
            xa_xao_text_loop(rem, (pos + sz), tbl, nchs, defs, rels)
        }
    }
}

/// Record a string-named label's `.text` byte offset into the XAO symbol-definition list.
pub fn xa_xao_text_lbl(lbl: Val, pos: Val, rem: Val, tbl: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if stringp(lbl) {
        xa_xao_text_loop(rem, pos, tbl, chs, cons(cons(lbl, pos), defs), rels)
    } else {
        xa_xao_text_loop(rem, pos, tbl, chs, defs, rels)
    }
}

/// Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations.
pub fn xa_xao_enc_text_chs(codeinsts: Val) -> Val {
    let rel = xa_relax_code_chunk(codeinsts, 0, 0, None);
    let tbl = nth(1, rel);
    let rcode = nth(2, rel);
    xa_xao_text_loop(rcode, 0, tbl, None, None, None)
}

/// Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
pub fn xa_xao_enc_text(codeinsts: Val) -> Val {
    let r = xa_xao_enc_text_chs(codeinsts);
    vec![nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]
}

/// Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
pub fn xa_xao_enc_text_bin(codeinsts: Val) -> Val {
    let r = xa_xao_enc_text_chs(codeinsts);
    vec![nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]
}

/// Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations.
pub fn xa_xao_data_loop(insts: Val, pos: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if insts.is_none() {
        vec![pos, reverse(chs), reverse(defs), reverse(rels)]
    } else {
        let ins = head(insts);
        let rem = tail(insts);
        let op = head(ins);
        if (op == 0) {
            xa_xao_data_lbl(nth(1, ins), pos, rem, chs, defs, rels)
        } else if (op == 47) {
            xa_xao_data_loop(rem, (pos + 8), cons(-8, chs), defs, cons(cons(pos, nth(1, ins)), rels))
        } else {
            let sz = xa_inst_size(ins, pos);
            let nchs = xa_enc_inst_raw(ins, pos, None, chs);
            xa_xao_data_loop(rem, (pos + sz), nchs, defs, rels)
        }
    }
}

/// Record a string-named label's data-section byte offset into the XAO symbol-definition list.
pub fn xa_xao_data_lbl(lbl: Val, pos: Val, rem: Val, chs: Val, defs: Val, rels: Val) -> Val {
    if stringp(lbl) {
        xa_xao_data_loop(rem, pos, chs, cons(cons(lbl, pos), defs), rels)
    } else {
        xa_xao_data_loop(rem, pos, chs, defs, rels)
    }
}

/// Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations.
pub fn xa_xao_enc_data_chs(datainsts: Val) -> Val {
    let dnorm = xa_norm_insts(datainsts);
    xa_xao_data_loop(dnorm, 0, None, None, None)
}

/// Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
pub fn xa_xao_enc_data(datainsts: Val) -> Val {
    let r = xa_xao_enc_data_chs(datainsts);
    vec![nth(0, r), xa_chunks_to_hex_loop(nth(1, r), None), nth(2, r), nth(3, r)]
}

/// Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
pub fn xa_xao_enc_data_bin(datainsts: Val) -> Val {
    let r = xa_xao_enc_data_chs(datainsts);
    vec![nth(0, r), xa_chunks_to_bytes(nth(1, r)), nth(2, r), nth(3, r)]
}

/// XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
/// (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
pub fn xa_xao_esc_rep(c: Val) -> Val {
    if (c == 92) {
        "\\\\"
    } else if (c == 32) {
        "\\s"
    } else if (c == 9) {
        "\\t"
    } else if (c == 10) {
        "\\n"
    } else if (c == 13) {
        "\\r"
    } else {
        None
    }
}

/// Iteratively escape whitespace/backslash characters in an XAO1 symbol token.
pub fn xa_xao_esc_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_join_rev(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        let r = xa_xao_esc_rep(al_at(s, i));
        if r.is_none() {
            xa_xao_esc_loop(s, (i + 1), n, start, acc)
        } else {
            xa_xao_esc_loop(s, (i + 1), n, (i + 1), cons(r, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`).
pub fn xa_xao_esc(s: Val) -> Val {
    if (s.len() == 0) {
        "\\e"
    } else {
        xa_xao_esc_loop(s, 0, s.len(), 0, None)
    }
}

/// Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines.
pub fn xa_xao_fmt_defs(tag: Val, defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        let d = head(defs);
        let ln = xa_cat5(tag, " ", xa_xao_esc(head(d)), " ", concat(tail(d).to_string(), "\n"));
        xa_xao_fmt_defs(tag, tail(defs), cons(ln, acc))
    }
}

/// Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines.
pub fn xa_xao_fmt_rels(tag: Val, rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        acc
    } else {
        let r = head(rels);
        let ln = xa_cat5(tag, " ", head(r).to_string(), " ", concat(xa_xao_esc(tail(r)), "\n"));
        xa_xao_fmt_rels(tag, tail(rels), cons(ln, acc))
    }
}

/// Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines.
pub fn xa_xao_fmt_exports(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let arity = nth(1, frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let p1 = xa_cat4("EXPORT ", xa_xao_esc(fname), " ", xa_xao_esc(clbl));
        let p2 = xa_cat5(" ", xa_xao_esc(elbl), " ", arity.to_string(), "\n");
        xa_xao_fmt_exports(tail(names), mod_, cons(concat(p1, p2), acc))
    }
}

/// Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs.
pub fn xa_xao_extract_user_text_end(defs: Val, lbl: Val, acc: Val) -> Val {
    if defs.is_none() {
        cons(None, reverse(acc))
    } else {
        let d = head(defs);
        if (head(d) == lbl) {
            cons(tail(d), xa_rev_prepend(acc, tail(defs)))
        } else {
            xa_xao_extract_user_text_end(tail(defs), lbl, cons(d, acc))
        }
    }
}

/// Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`).
pub fn xa_xao_fmt_btbl_funs(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n");
        xa_xao_fmt_btbl_funs(tail(names), mod_, cons(ln, acc))
    }
}

/// Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions.
pub fn xa_xao_fmt_btbl_lams(items: Val, mod_: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && (head(it) == 0) && pairp(tail(it)) && stringp(nth(1, it))) {
            let clbl = nth(1, it);
            let fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod_));
            if fid.is_none() {
                xa_xao_fmt_btbl_lams(tail(items), mod_, acc)
            } else {
                let elbl = xa_obj_sym("xen_", fid, mod_);
                let ln = xa_cat5("BTBL ", xa_xao_esc(clbl), " ", xa_xao_esc(elbl), "\n");
                xa_xao_fmt_btbl_lams(tail(items), mod_, cons(ln, acc))
            }
        } else {
            xa_xao_fmt_btbl_lams(tail(items), mod_, acc)
        }
    }
}

/// Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded.
pub fn xa_xao_fmt_user_text_end(ute: Val, acc: Val) -> Val {
    if ute.is_none() {
        acc
    } else {
        cons(xa_cat3("USER_TEXT_END ", ute.to_string(), "\n"), acc)
    }
}

/// Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata.
pub fn xa_xao_pu_mask(pu: Val, idx: Val, acc: Val) -> Val {
    if pu.is_none() {
        acc
    } else {
        let nacc = (if ((idx < 60) && (!head(pu).is_none())) { (acc | al_wrap((1 << (idx & 63)))) } else { acc });
        xa_xao_pu_mask(tail(pu), (idx + 1), nacc)
    }
}

/// Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters.
pub fn xa_xao_fmt_uniq_exports(names: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let uhit = if utbl.is_none() {
            None
        } else {
            {
                let h1 = xa_sb_get(fname, utbl);
                if h1.is_none() {
                    xa_sb_get(string_downcase(fname), utbl)
                } else {
                    h1
                }
            }
        };
        if (uhit.is_none() || tail(uhit).is_none()) {
            xa_xao_fmt_uniq_exports(tail(names), utbl, acc)
        } else {
            let umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0);
            if (umask > 0) {
                let ln = xa_cat5("UNIQ_EXPORT ", xa_xao_esc(string_downcase(fname)), " ", umask.to_string(), "\n");
                xa_xao_fmt_uniq_exports(tail(names), utbl, cons(ln, acc))
            } else {
                xa_xao_fmt_uniq_exports(tail(names), utbl, acc)
            }
        }
    }
}

/// Insertion-sort helper placing a `(key . val)` pair in lexicographical key order.
pub fn xa_xao_ins_pair_loop<V>(p: (String, V), xs: XaCompStrAlist<V>, revpfx: XaCompStrAlist<V>) -> XaCompStrAlist<V> {
    if (xs.is_none() || (xa_str_cmp(head(p), head(head(xs))) <= 0)) {
        xa_rev_prepend(revpfx, cons(p, xs))
    } else {
        xa_xao_ins_pair_loop(p, tail(xs), cons(head(xs), revpfx))
    }
}

/// Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible.
pub fn xa_xao_sort_pairs<V>(xs: XaCompStrAlist<V>, acc: XaCompStrAlist<V>) -> XaCompStrAlist<V> {
    if xs.is_none() {
        acc
    } else {
        xa_xao_sort_pairs(tail(xs), xa_xao_ins_pair_loop(head(xs), acc, None))
    }
}

/// Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map.
pub fn xa_xao_collect_checked_uniq(ks: Val, globs: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if ((k.len() >= 6) &&
            ((&k[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == " ?xu ")) {
            let vhit = xa_sb_get(k, globs);
            let umask = (if vhit.is_none() { 0 } else { tail(vhit) });
            if (numberp(umask) && (umask > 0)) {
                xa_xao_collect_checked_uniq(tail(ks), globs, cons(
                    cons((&k[5..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), umask),
                    acc
                ))
            } else {
                xa_xao_collect_checked_uniq(tail(ks), globs, acc)
            }
        } else {
            xa_xao_collect_checked_uniq(tail(ks), globs, acc)
        }
    }
}

/// Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines.
pub fn xa_xao_emit_uniq_checked(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let p = head(pairs);
        let ln = xa_cat5("UNIQ_CHECKED ", xa_xao_esc(head(p)), " ", tail(p).to_string(), "\n");
        xa_xao_emit_uniq_checked(tail(pairs), cons(ln, acc))
    }
}

/// Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs.
pub fn xa_xao_fmt_uniq_checked(mod_: Val, acc: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        acc
    } else {
        let pairs = xa_xao_collect_checked_uniq(map_keys(globs), globs, None);
        if pairs.is_none() {
            acc
        } else {
            xa_xao_emit_uniq_checked(xa_xao_sort_pairs(pairs, None), acc)
        }
    }
}

/// Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask.
pub fn xa_xao_fmt_cap_exports(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let low = string_downcase(fname);
        let globs = xa_cmod_xcmglobs(mod_);
        let xhit = (if globs.is_none() { None } else { xa_sb_get(concat(" ?xf ", low), globs) });
        let xmask = (if xhit.is_none() { 0 } else { tail(xhit) });
        let fchit = xa_sb_get(fname, xa_cmod_fncaps(mod_));
        let dcaps = (if (fchit.is_none() || tail(fchit).is_none()) { None } else { head(tail(fchit)) });
        let cmask = (xmask | xa_caps_to_mask(dcaps));
        if (cmask > 0) {
            let ln = xa_cat5("CAP_EXPORT ", xa_xao_esc(low), " ", cmask.to_string(), "\n");
            xa_xao_fmt_cap_exports(tail(names), mod_, cons(ln, acc))
        } else {
            xa_xao_fmt_cap_exports(tail(names), mod_, acc)
        }
    }
}

/// Collect `?xc <name>` cross-module capability masks checked against external callees.
pub fn xa_xao_collect_checked_caps(ks: Val, globs: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        if ((k.len() >= 6) &&
            ((&k[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == " ?xc ")) {
            let vhit = xa_sb_get(k, globs);
            let cmask = (if vhit.is_none() { 0 } else { tail(vhit) });
            if (numberp(cmask) && (cmask > 0)) {
                xa_xao_collect_checked_caps(tail(ks), globs, cons(
                    cons((&k[5..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), cmask),
                    acc
                ))
            } else {
                xa_xao_collect_checked_caps(tail(ks), globs, acc)
            }
        } else {
            xa_xao_collect_checked_caps(tail(ks), globs, acc)
        }
    }
}

/// Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines.
pub fn xa_xao_emit_cap_checked(pairs: Val, acc: Val) -> Val {
    if pairs.is_none() {
        acc
    } else {
        let p = head(pairs);
        let ln = xa_cat5("CAP_CHECKED ", xa_xao_esc(head(p)), " ", tail(p).to_string(), "\n");
        xa_xao_emit_cap_checked(tail(pairs), cons(ln, acc))
    }
}

/// Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees.
pub fn xa_xao_fmt_cap_checked(mod_: Val, acc: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        acc
    } else {
        let pairs = xa_xao_collect_checked_caps(map_keys(globs), globs, None);
        if pairs.is_none() {
            acc
        } else {
            xa_xao_emit_cap_checked(xa_xao_sort_pairs(pairs, None), acc)
        }
    }
}

/// Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals.
pub fn xa_xao_fmt_glob_flag(mod_: Val, key: Val, line: Val, acc: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    let hit = (if globs.is_none() { None } else { xa_sb_get(key, globs) });
    if ((!hit.is_none()) && (tail(hit) == 1)) {
        cons(line, acc)
    } else {
        acc
    }
}

/// Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`.
pub fn xa_xao_format(objid: Val, initsym: Val, tres: Val, gres: Val, mres: Val, cres: Val, expnames: Val, mod_: Val, user_text_end: Val) -> Val {
    let a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None);
    let a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0);
    let a2 = cons(xa_cat3("TEXT_LEN ", head(tres).to_string(), "\n"), a1);
    let a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2);
    let a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3);
    let a5 = xa_xao_fmt_rels("TEXT_REL32", nth(3, tres), a4);
    let a6 = cons(xa_cat3("GDATA_LEN ", head(gres).to_string(), "\n"), a5);
    let a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6);
    let a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7);
    let a8b = cons(xa_cat3("MDATA_LEN ", head(mres).to_string(), "\n"), a8);
    let a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b);
    let a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c);
    let a9 = cons(xa_cat3("CDATA_LEN ", head(cres).to_string(), "\n"), a8d);
    let a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9);
    let a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10);
    let a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11);
    let a13 = xa_xao_fmt_exports(expnames, mod_, a12);
    let a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod_), mod_, a13);
    let a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod_), mod_, a13b);
    let a13d = xa_xao_fmt_user_text_end(user_text_end, a13c);
    let pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None);
    let __th_1 = a13d;
    let __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod_), __th_1);
    let __th_3 = xa_xao_fmt_uniq_checked(mod_, __th_2);
    let __th_4 = xa_xao_fmt_cap_exports(pubs, mod_, __th_3);
    let __th_5 = xa_xao_fmt_cap_checked(mod_, __th_4);
    let __th_6 = xa_xao_fmt_glob_flag(mod_, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
    let __th_7 = xa_xao_fmt_glob_flag(mod_, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
    let __th_8 = cons("END\n", __th_7);
    xa_join_rev(__th_8)
}

/// Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks.
pub fn xa_xao_seed_externs(extlist: Val, mod_: Val) -> Val {
    if extlist.is_none() {
        mod_
    } else {
        let ent = head(extlist);
        let sym_2 = head(ent);
        let raw = tail(ent);
        let ar = (if pairp(raw) { head(raw) } else { raw });
        let rest = (if pairp(raw) { tail(raw) } else { 0 });
        let umask = (if pairp(rest) { head(rest) } else { rest });
        let cmask0 = (if pairp(rest) { tail(rest) } else { 0 });
        let cmask = (if numberp(cmask0) { cmask0 } else { 0 });
        let nm = xa_xao_ext_name(sym_2);
        if (ar == -2) {
            panic!("{}", concat("Pure error: extern mutable globals are not supported: ", nm));
        } else {
            let rec = vec![0, ar, None, None];
            let nfuns = xa_sb_put(nm, rec, xa_cmod_xcmfuns(mod_));
            let nglobs0 = if ((ar > 0) && numberp(umask) && (umask > 0)) {
                xa_sb_put(concat(" ?xu ", nm), umask, xa_cmod_xcmglobs(mod_))
            } else {
                xa_cmod_xcmglobs(mod_)
            };
            let nglobs = xa_sb_put(concat(" ?xc ", nm), cmask, nglobs0);
            let mod2 = xa_cmod_upd(mod_, _funs, nfuns, _globs, nglobs);
            xa_xao_seed_externs(tail(extlist), mod2)
        }
    }
}

/// Normalize an external symbol or string name to lowercase for XAO extern table lookup.
pub fn xa_xao_ext_name(sym_2: Val) -> Val {
    if symbolp(sym_2) {
        string_downcase(sym_2.to_string())
    } else {
        string_downcase(sym_2)
    }
}

/// Emit stdlib runtime-bridge hooks into an XAO unit when forced or when the unit defines `xa-std-parse-lisp`.
pub fn xa_xao_opt_hooks(mod_: Val, force_2: Val) -> Val {
    if al_truthy(force_2) {
        xa_emit_stdlib_hooks_in(mod_)
    } else {
        let hit = xa_sb_get("xa-std-parse-lisp", xa_cmod_xcmfuns(mod_));
        if hit.is_none() {
            mod_
        } else if (head(tail(hit)) > 0) {
            xa_emit_stdlib_hooks_in(mod_)
        } else {
            mod_
        }
    }
}

/// Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads.
pub fn xa_zero_bytes_loop(n: Val, acc: Val) -> Val {
    if (n <= 0) {
        acc
    } else if (n >= 8) {
        xa_zero_bytes_loop(al_wrap((n - 8)), cons(bytes_u64(0), acc))
    } else if (n >= 4) {
        xa_zero_bytes_loop(al_wrap((n - 4)), cons(bytes_u32(0), acc))
    } else {
        xa_zero_bytes_loop(al_wrap((n - 1)), cons(bytes_byte(0), acc))
    }
}

/// Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks.
pub fn xa_pk_bytes_loop(val: Val, cnt: Val, acc: Val) -> Val {
    if (cnt <= 0) {
        acc
    } else if (cnt >= 4) {
        xa_pk_bytes_loop((val >> 32), al_wrap((cnt - 4)), cons(bytes_u32((val & 4294967295)), acc))
    } else {
        xa_pk_bytes_loop((val >> 8), al_wrap((cnt - 1)), cons(bytes_byte((val & 255)), acc))
    }
}

/// Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string.
pub fn xa_chunks_to_bytes_loop(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let ch = head(xs);
        if stringp(ch) {
            xa_chunks_to_bytes_loop(tail(xs), cons(ch, acc))
        } else if (ch < 0) {
            xa_chunks_to_bytes_loop(tail(xs), xa_zero_bytes_loop((0 - ch), acc))
        } else {
            let cnt = (ch >> 56);
            if (cnt == 4) {
                xa_chunks_to_bytes_loop(tail(xs), cons(bytes_u32((ch & 4294967295)), acc))
            } else {
                xa_chunks_to_bytes_loop(tail(xs), xa_pk_bytes_loop(ch, cnt, acc))
            }
        }
    }
}

/// Entry point materializing an assembler chunk list into a contiguous raw binary string.
pub fn xa_chunks_to_bytes(xs: Val) -> Val {
    xa_chunks_to_bytes_loop(xs, None)
}

/// Decode one ASCII hexadecimal character into its 0..15 nibble value.
pub fn xa_xao6_hex_nib(c: Val) -> Val {
    if ((c >= 48) && (c <= 57)) {
        al_wrap((c - 48))
    } else if ((c >= 97) && (c <= 102)) {
        al_wrap((c - 87))
    } else if ((c >= 65) && (c <= 70)) {
        al_wrap((c - 55))
    } else {
        panic!("{}", "Invalid hex digit in XAO7");
    }
}

/// Decode the trailing `< 4` bytes of a hex string into raw bytes.
pub fn xa_xao6_hex_dec_tail(s: Val, i: Val, end: Val, acc: Val) -> Val {
    if (i >= end) {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let hi = xa_xao6_hex_nib(al_at(s, i));
        let lo = xa_xao6_hex_nib(al_at(s, al_wrap((i + 1))));
        xa_xao6_hex_dec_tail(s, al_wrap((i + 2)), end, cons(bytes_byte((al_wrap((hi << 4)) | lo)), acc))
    }
}

/// Fast-path decode 8 hex characters at a time into little-endian 32-bit binary chunks.
pub fn xa_xao6_hex_dec_u32(s: Val, i: Val, lim: Val, end: Val, acc: Val) -> Val {
    if (i > lim) {
        xa_xao6_hex_dec_tail(s, i, end, acc)
    } else {
        let b0 = (al_wrap((xa_xao6_hex_nib(al_at(s, i)) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 1)))));
        let b1 = (al_wrap((xa_xao6_hex_nib(al_at(s, al_wrap((i + 2)))) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 3)))));
        let b2 = (al_wrap((xa_xao6_hex_nib(al_at(s, al_wrap((i + 4)))) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 5)))));
        let b3 = (al_wrap((xa_xao6_hex_nib(al_at(s, al_wrap((i + 6)))) << 4)) | xa_xao6_hex_nib(al_at(s, al_wrap((i + 7)))));
        let w = (b0 | (al_wrap((b1 << 8)) | (al_wrap((b2 << 16)) | al_wrap((b3 << 24)))));
        xa_xao6_hex_dec_u32(s, al_wrap((i + 8)), lim, end, cons(bytes_u32(w), acc))
    }
}

/// Decode an even-length hexadecimal string into a raw byte string.
pub fn xa_xao6_hex_decode(s: Val) -> Val {
    let n = s.len();
    if (n == 0) {
        ""
    } else {
        xa_xao6_hex_dec_u32(s, 0, al_wrap((n - 8)), n, None)
    }
}

/// Lexicographically compare two strings byte-by-byte up to `lim`.
pub fn xa_xao6_str_cmp_loop(a: Val, b: Val, i: Val, lim: Val) -> Val {
    if (i >= lim) {
        0
    } else {
        let ca = al_at(a, i);
        let cb = al_at(b, i);
        if (ca == cb) {
            xa_xao6_str_cmp_loop(a, b, al_wrap((i + 1)), lim)
        } else if (ca < cb) {
            -1
        } else {
            1
        }
    }
}

/// Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting.
pub fn xa_xao6_str_lt_(a: Val, b: Val) -> Val {
    let la = a.len();
    let lb = b.len();
    let lim = (if (la < lb) { la } else { lb });
    let c = xa_xao6_str_cmp_loop(a, b, 0, lim);
    if (c == 0) {
        (la < lb)
    } else {
        (c < 0)
    }
}

/// Merge two sorted lists of strings in ascending lexicographical order.
pub fn xa_xao6_merge_str(a: XaCompStrList, b: XaCompStrList, acc: XaCompStrList) -> XaCompStrList {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if al_truthy(xa_xao6_str_lt_(head(b), head(a))) {
        xa_xao6_merge_str(a, tail(b), cons(head(b), acc))
    } else {
        xa_xao6_merge_str(tail(a), b, cons(head(a), acc))
    }
}

/// Perform one bottom-up natural merge-sort pass over sorted string runs.
pub fn xa_xao6_merge_str_pass(runs: Vec<XaCompStrList>, acc: Vec<XaCompStrList>) -> Vec<XaCompStrList> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_xao6_merge_str_pass(tail(tail(runs)), cons(xa_xao6_merge_str(head(runs), head(tail(runs)), None), acc))
    }
}

/// Partition a string list into ascending runs for bottom-up natural merge sort.
pub fn xa_xao6_runs_str(xs: XaCompStrList, cur_rev: XaCompStrList, runs: Vec<XaCompStrList>) -> Vec<XaCompStrList> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (!(al_truthy(xa_xao6_str_lt_(x, head(cur_rev)))))) {
            xa_xao6_runs_str(tail(xs), cons(x, cur_rev), runs)
        } else {
            xa_xao6_runs_str(tail(xs), vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Repeatedly merge string runs until a single sorted list remains.
pub fn xa_xao6_msort_str_runs(runs: Vec<XaCompStrList>) -> XaCompStrList {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_xao6_msort_str_runs(xa_xao6_merge_str_pass(runs, None))
    }
}

/// Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps.
pub fn xa_xao6_sort_str_list(xs: XaCompStrList) -> XaCompStrList {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xa_xao6_msort_str_runs(xa_xao6_runs_str(xs, None, None))
    }
}

/// Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`.
pub fn xa_xao6_merge_fx<V>(a: XaCompFxAlist<V>, b: XaCompFxAlist<V>, acc: XaCompFxAlist<V>) -> XaCompFxAlist<V> {
    if a.is_none() {
        xa_rev_prepend(acc, b)
    } else if b.is_none() {
        xa_rev_prepend(acc, a)
    } else if (head(head(b)) < head(head(a))) {
        xa_xao6_merge_fx(a, tail(b), cons(head(b), acc))
    } else {
        xa_xao6_merge_fx(tail(a), b, cons(head(a), acc))
    }
}

/// Perform one pairwise merge pass over sorted fixnum-keyed runs.
pub fn xa_xao6_merge_fx_pass<V>(runs: Vec<XaCompFxAlist<V>>, acc: Vec<XaCompFxAlist<V>>) -> Vec<XaCompFxAlist<V>> {
    if runs.is_none() {
        reverse(acc)
    } else if tail(runs).is_none() {
        reverse(cons(head(runs), acc))
    } else {
        xa_xao6_merge_fx_pass(tail(tail(runs)), cons(xa_xao6_merge_fx(head(runs), head(tail(runs)), None), acc))
    }
}

/// Split a fixnum-keyed pair list into ascending runs for natural merge sort.
pub fn xa_xao6_runs_fx<V>(xs: XaCompFxAlist<V>, cur_rev: XaCompFxAlist<V>, runs: Vec<XaCompFxAlist<V>>) -> Vec<XaCompFxAlist<V>> {
    if xs.is_none() {
        reverse((if cur_rev.is_none() { runs } else { cons(reverse(cur_rev), runs) }))
    } else {
        let x = head(xs);
        if (cur_rev.is_none() || (head(x) >= head(head(cur_rev)))) {
            xa_xao6_runs_fx(tail(xs), cons(x, cur_rev), runs)
        } else {
            xa_xao6_runs_fx(tail(xs), vec![x], cons(reverse(cur_rev), runs))
        }
    }
}

/// Iteratively merge fixnum-keyed runs until one sorted list remains.
pub fn xa_xao6_msort_fx_runs<V>(runs: Vec<XaCompFxAlist<V>>) -> XaCompFxAlist<V> {
    if runs.is_none() {
        None
    } else if tail(runs).is_none() {
        head(runs)
    } else {
        xa_xao6_msort_fx_runs(xa_xao6_merge_fx_pass(runs, None))
    }
}

/// Sort relocation pairs ascending by byte offset via natural merge sort.
pub fn xa_xao6_sort_by_car_fx<V>(xs: XaCompFxAlist<V>) -> XaCompFxAlist<V> {
    if (xs.is_none() || tail(xs).is_none()) {
        xs
    } else {
        xa_xao6_msort_fx_runs(xa_xao6_runs_fx(xs, None, None))
    }
}

/// Detect whether a `.text` symbol table defines `_start` (identifying the runtime object).
pub fn xa_xao6_has_start_def(defs: Val) -> Val {
    if defs.is_none() {
        None
    } else if (head(head(defs)) == "_start") {
        true
    } else {
        xa_xao6_has_start_def(tail(defs))
    }
}

/// Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`.
pub fn xa_xao6_obj_has_local_pfx(obj_id: Val) -> Val {
    let n = obj_id.len();
    (
        (n >= 3) &&
        (
            (!(obj_id == "_runtime")) &&
            ((al_at(obj_id, 0) == 111) && (al_at(obj_id, al_wrap((n - 1))) == 95))
        )
    )
}

/// Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label).
pub fn xa_xao6_is_private_sym(sym_2: Val, obj_id: Val, has_pfx: Val, is_text: Val) -> Val {
    al_or(
        (if al_truthy(has_pfx) { string_eq_at(sym_2, 0, obj_id) } else { None }),
        || (if al_truthy(is_text) { string_eq_at(sym_2, 0, "xbody:") } else { None })
    )
}

/// Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`.
pub fn xa_xao6_split_defs_loop(defs: Val, obj_id: Val, has_pfx: Val, sec: Val, sec_len: Val, loc_map: Val, gacc: Val) -> Val {
    if defs.is_none() {
        cons((if gacc.is_none() { "" } else { bytes_concat(reverse(gacc)) }), loc_map)
    } else {
        let d = head(defs);
        let sym_2 = head(d);
        let off = tail(d);
        if ((off < 0) ||
            (off > sec_len) ||
            (off >= 536870912) ||
            (((sec == 1) || (sec == 2)) && (sec_len == 0))) {
            panic!("{}", concat("Object ", concat(obj_id, concat(": def ", concat(sym_2, concat(" offset ", concat(off.to_string(), " out of range")))))));
        } else if al_truthy(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, (sec == 0))) {
            let code = (2147483648 | (al_wrap((sec << 29)) | off));
            xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, map_put(loc_map, sym_2, code), gacc)
        } else {
            xa_xao6_split_defs_loop(tail(defs), obj_id, has_pfx, sec, sec_len, loc_map, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), gacc))))
        }
    }
}

/// Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs.
pub fn xa_xao6_split_cdata_defs_loop(defs: Val, obj_id: Val, has_pfx: Val, clen: Val, loc_map: Val, xclo_map: Val, gacc: Val, xacc: Val) -> Val {
    if defs.is_none() {
        vec![
            (if gacc.is_none() { "" } else { bytes_concat(reverse(gacc)) }),
            (if xacc.is_none() { "" } else { bytes_concat(reverse(xacc)) }),
            loc_map,
            xclo_map
        ]
    } else {
        let d = head(defs);
        let sym_2 = head(d);
        let off = tail(d);
        if ((off < 0) || (off > clen) || (off >= 536870912) || (clen == 0)) {
            panic!("{}", concat("Object ", concat(obj_id, concat(": CDATA_DEF ", concat(sym_2, concat(" offset ", concat(off.to_string(), " out of range")))))));
        } else if al_truthy(xa_xao6_is_private_sym(sym_2, obj_id, has_pfx, None)) {
            let code = (2147483648 | (1610612736 | off));
            xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, map_put(loc_map, sym_2, code), xclo_map, gacc, xacc)
        } else if ((sym_2.len() >= 5) && al_truthy(string_eq_at(sym_2, 0, "xclo:"))) {
            xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, map_put(xclo_map, sym_2, off), gacc, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), xacc))))
        } else {
            xa_xao6_split_cdata_defs_loop(tail(defs), obj_id, has_pfx, clen, loc_map, xclo_map, cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(off), gacc))), xacc)
        }
    }
}

/// Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3).
pub fn xa_xao6_a64_rel_kind(tag: Val) -> Val {
    if (tag == "TEXT_REL_A64_CALL26") {
        0
    } else if (tag == "TEXT_REL_A64_JUMP26") {
        1
    } else if (tag == "TEXT_REL_A64_ADR21") {
        2
    } else if (tag == "TEXT_REL_A64_ABS64") {
        3
    } else {
        panic!("{}", concat("Unknown AArch64 reloc tag: ", tag));
    }
}

/// Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`.
pub fn xa_xao6_pack_a64_trels(rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        reverse(acc)
    } else {
        let r = head(rels);
        let kind = xa_xao6_a64_rel_kind(nth(0, r));
        let off = nth(1, r);
        let sym_2 = nth(2, r);
        if ((off >= 0) && (off < 536870912) && ((kind == 3) || ((off & 3) == 0))) {
            xa_xao6_pack_a64_trels(tail(rels), cons(cons((al_wrap((kind << 29)) | off), sym_2), acc))
        } else {
            panic!("{}", concat("Malformed AArch64 XAO7 text reloc offset: ", off.to_string()));
        }
    }
}

/// Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`.
pub fn xa_xao6_intern_rels_loop(rels: Val, loc_map: Val, smap: Val, srev: Val, cnt: Val, out: Val) -> Val {
    if rels.is_none() {
        vec![reverse(out), smap, srev, cnt]
    } else {
        let r = head(rels);
        let off = head(r);
        let sym_2 = tail(r);
        let lv = loc_map.get(sym_2);
        if al_truthy(lv) {
            xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, lv), out))
        } else {
            let sv = smap.get(sym_2);
            if al_truthy(sv) {
                xa_xao6_intern_rels_loop(tail(rels), loc_map, smap, srev, cnt, cons(cons(off, sv), out))
            } else {
                xa_xao6_intern_rels_loop(tail(rels), loc_map, map_put(smap, sym_2, cnt), cons(sym_2, srev), al_wrap((cnt + 1)), cons(cons(off, cnt), out))
            }
        }
    }
}

/// Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records.
pub fn xa_xao6_pack_rel_pairs_loop(rps: Val, acc: Val) -> Val {
    if rps.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let p = head(rps);
        xa_xao6_pack_rel_pairs_loop(tail(rps), cons(bytes_u32(tail(p)), cons(bytes_u32(head(p)), acc)))
    }
}

/// Sort x86-64 relocations by offset and serialize them into `XAO7` binary format.
pub fn xa_xao6_pack_rel_pairs(rps: Val) -> Val {
    if rps.is_none() {
        ""
    } else {
        xa_xao6_pack_rel_pairs_loop(xa_xao6_sort_by_car_fx(rps), None)
    }
}

/// Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key.
pub fn xa_xao6_tag_off29(rps: Val, acc: Val) -> Val {
    if rps.is_none() {
        reverse(acc)
    } else {
        let p = head(rps);
        xa_xao6_tag_off29(tail(rps), cons(cons((head(p) & 536870911), p), acc))
    }
}

/// Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations.
pub fn xa_xao6_untag_rel_pairs(tagged: Val, acc: Val) -> Val {
    if tagged.is_none() {
        reverse(acc)
    } else {
        xa_xao6_untag_rel_pairs(tail(tagged), cons(tail(head(tagged)), acc))
    }
}

/// Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format.
pub fn xa_xao6_pack_rel_pairs_a64(rps: Val) -> Val {
    if rps.is_none() {
        ""
    } else {
        xa_xao6_pack_rel_pairs_loop(xa_xao6_untag_rel_pairs(xa_xao6_sort_by_car_fx(xa_xao6_tag_off29(rps, None)), None), None)
    }
}

/// Serialize the deduplicated external relocation symbol table as length-prefixed binary strings.
pub fn xa_xao6_pack_syms_loop(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        bytes_concat(reverse(acc))
    } else {
        let s = head(syms);
        xa_xao6_pack_syms_loop(tail(syms), cons(s, cons(bytes_u32(s.len()), acc)))
    }
}

/// Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible.
pub fn xa_xao6_pack_exports_loop(names: Val, mod_: Val, loc_map: Val, xclo_map: Val, acc: Val) -> Val {
    if names.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let fn_ = head(names);
        let frec = tail(xa_sb_get(fn_, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let ar = nth(1, frec);
        let clo = xa_clo_lbl_of(fid, fn_, mod_);
        let cstr = xa_obj_sym("xen_", fid, mod_);
        let a0 = cons(fn_, cons(bytes_u32(fn_.len()), acc));
        let xoff = xclo_map.get(clo);
        let a1 = if al_truthy(xoff) {
            cons(bytes_u32(xoff), a0)
        } else {
            cons(clo, cons(bytes_u32(clo.len()), cons(bytes_u32(4294967295), a0)))
        };
        let lv = loc_map.get(cstr);
        if (al_truthy(lv) && (((lv >> 29) & 3) == 3)) {
            let coff = (lv & 536870911);
            xa_xao6_pack_exports_loop(tail(names), mod_, loc_map, xclo_map, cons(bytes_u32(ar), cons(bytes_u32(coff), a1)))
        } else {
            xa_xao6_pack_exports_loop(tail(names), mod_, loc_map, xclo_map, cons(bytes_u32(ar), cons(cstr, cons(bytes_u32(cstr.len()), cons(bytes_u32(4294967295), a1)))))
        }
    }
}

/// Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records.
pub fn xa_xao6_pack_u64_map_loop(keys: XaCompStrList, mp: XaCompU64Map, acc: XaCompStrList) -> String {
    if keys.is_none() {
        if acc.is_none() {
            ""
        } else {
            bytes_concat(reverse(acc))
        }
    } else {
        let k = head(keys);
        xa_xao6_pack_u64_map_loop(tail(keys), mp, cons(bytes_u64(mp.get(k)), cons(k, cons(bytes_u32(k.len()), acc))))
    }
}

/// Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections.
pub fn xa_xao6_pack_u64_map(mp: XaCompU64Map) -> String {
    let keys = map_keys(mp);
    if keys.is_none() {
        ""
    } else {
        xa_xao6_pack_u64_map_loop(xa_xao6_sort_str_list(keys), mp, None)
    }
}

/// Collect exported functions' unique-parameter bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_uexp(names: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let uhit = if utbl.is_none() {
            None
        } else {
            {
                let h1 = xa_sb_get(fname, utbl);
                if h1.is_none() {
                    xa_sb_get(string_downcase(fname), utbl)
                } else {
                    h1
                }
            }
        };
        if (uhit.is_none() || tail(uhit).is_none()) {
            xa_xao6_collect_uexp(tail(names), utbl, acc)
        } else {
            let umask = xa_xao_pu_mask(head(tail(uhit)), 0, 0);
            xa_xao6_collect_uexp(tail(names), utbl, (if (umask > 0) { map_put(acc, string_downcase(fname), umask) } else { acc }))
        }
    }
}

/// Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization.
pub fn xa_xao6_pairs_to_map<V>(pairs: XaCompStrAlist<V>, mp: HashMap<String, V>) -> HashMap<String, V> {
    if pairs.is_none() {
        mp
    } else {
        let p = head(pairs);
        xa_xao6_pairs_to_map(tail(pairs), map_put(mp, string_downcase(head(p)), tail(p)))
    }
}

/// Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_uchk(mod_: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        HashMap::new()
    } else {
        xa_xao6_pairs_to_map(xa_xao_collect_checked_uniq(map_keys(globs), globs, None), HashMap::new())
    }
}

/// Collect exported functions' required capability bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_cexp(names: Val, mod_: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let low = string_downcase(fname);
        let globs = xa_cmod_xcmglobs(mod_);
        let xhit = (if globs.is_none() { None } else { xa_sb_get(concat(" ?xf ", low), globs) });
        let xmask = (if xhit.is_none() { 0 } else { tail(xhit) });
        let fchit = xa_sb_get(fname, xa_cmod_fncaps(mod_));
        let dcaps = (if (fchit.is_none() || tail(fchit).is_none()) { None } else { head(tail(fchit)) });
        let cmask = (xmask | xa_caps_to_mask(dcaps));
        xa_xao6_collect_cexp(tail(names), mod_, (if (cmask > 0) { map_put(acc, low, cmask) } else { acc }))
    }
}

/// Collect caller-checked extern capability bitmasks into a map for `XAO7`.
pub fn xa_xao6_collect_cchk(mod_: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    if globs.is_none() {
        HashMap::new()
    } else {
        xa_xao6_pairs_to_map(xa_xao_collect_checked_caps(map_keys(globs), globs, None), HashMap::new())
    }
}

/// Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map.
pub fn xa_xao6_glob_flag_p(mod_: Val, key: Val) -> Val {
    let globs = xa_cmod_xcmglobs(mod_);
    let hit = (if globs.is_none() { None } else { xa_sb_get(key, globs) });
    ((!hit.is_none()) && (tail(hit) == 1))
}

/// Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing.
pub fn xa_xao7_build_cdata_map(defs: Val, mp: Val) -> Val {
    if defs.is_none() {
        mp
    } else {
        let d = head(defs);
        xa_xao7_build_cdata_map(tail(defs), map_put(mp, head(d), tail(d)))
    }
}

/// Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name.
pub fn xa_xao7_pack_btbl_field(sym_2: Val, cmap: Val, clen: Val, need: Val, acc: Val) -> Val {
    let off = cmap.get(sym_2);
    if (!off.is_none()) {
        if ((off >= 0) && (al_wrap((off + need)) <= clen)) {
            cons(bytes_u32(off), acc)
        } else {
            panic!("{}", concat("Malformed XAO7 BTBL local .cdata offset: ", sym_2));
        }
    } else {
        cons(sym_2, cons(bytes_u32(sym_2.len()), cons(bytes_u32(4294967295), acc)))
    }
}

/// Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks.
pub fn xa_xao7_pack_btbl_funs(names: Val, mod_: Val, cmap: Val, clen: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let frec = tail(xa_sb_get(fname, xa_cmod_xcmfuns(mod_)));
        let fid = head(frec);
        let clbl = xa_clo_lbl_of(fid, fname, mod_);
        let elbl = xa_obj_sym("xen_", fid, mod_);
        let __th_1 = acc;
        let __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1);
        let __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2);
        xa_xao7_pack_btbl_funs(tail(names), mod_, cmap, clen, __th_3)
    }
}

/// Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks.
pub fn xa_xao7_pack_btbl_lams(items: Val, mod_: Val, cmap: Val, clen: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if (pairp(it) && (head(it) == 0) && pairp(tail(it)) && stringp(nth(1, it))) {
            let clbl = nth(1, it);
            let fid = xa_parse_lam_btbl_fid(clbl, xa_cmod_xcmobjpfx(mod_));
            if fid.is_none() {
                xa_xao7_pack_btbl_lams(tail(items), mod_, cmap, clen, acc)
            } else {
                let elbl = xa_obj_sym("xen_", fid, mod_);
                let __th_1 = acc;
                let __th_2 = xa_xao7_pack_btbl_field(clbl, cmap, clen, 16, __th_1);
                let __th_3 = xa_xao7_pack_btbl_field(elbl, cmap, clen, 1, __th_2);
                xa_xao7_pack_btbl_lams(tail(items), mod_, cmap, clen, __th_3)
            }
        } else {
            xa_xao7_pack_btbl_lams(tail(items), mod_, cmap, clen, acc)
        }
    }
}

/// Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps).
pub fn xa_xao7_format(objid: Val, initsym: Val, is_rt: Val, tres: Val, gres: Val, mres: Val, cres: Val, expnames: Val, mod_: Val, is_a64: Val, user_text_end: Val) -> Val {
    let tb = nth(1, tres);
    let tdefs = nth(2, tres);
    let trels0 = nth(3, tres);
    let gb = nth(1, gres);
    let gdefs = nth(2, gres);
    let mb = nth(1, mres);
    let mdefs = nth(2, mres);
    let cb = nth(1, cres);
    let cdefs = nth(2, cres);
    let crels = nth(3, cres);
    let rt = if al_truthy(is_rt) {
        is_rt
    } else {
        if (objid == "_runtime") {
            true
        } else {
            if (objid == "rt") {
                true
            } else {
                (if (objid == "runtime") { true } else { xa_xao6_has_start_def(tdefs) })
            }
        }
    };
    let has_pfx = (if (!al_truthy(rt)) { xa_xao6_obj_has_local_pfx(objid) } else { None });
    let td_pr = xa_xao6_split_defs_loop(tdefs, objid, has_pfx, 0, tb.len(), HashMap::new(), None);
    let gd_pr = xa_xao6_split_defs_loop(gdefs, objid, has_pfx, 1, gb.len(), tail(td_pr), None);
    let md_pr = xa_xao6_split_defs_loop(mdefs, objid, has_pfx, 2, mb.len(), tail(gd_pr), None);
    let cd_res = xa_xao6_split_cdata_defs_loop(cdefs, objid, has_pfx, cb.len(), tail(md_pr), HashMap::new(), None, None);
    let lm4 = nth(2, cd_res);
    let xclo_map = nth(3, cd_res);
    let trels = (if al_truthy(is_a64) { xa_xao6_pack_a64_trels(trels0, None) } else { trels0 });
    let ir1 = xa_xao6_intern_rels_loop(trels, lm4, HashMap::new(), None, 0, None);
    let ir2 = xa_xao6_intern_rels_loop(crels, lm4, nth(1, ir1), nth(2, ir1), nth(3, ir1), None);
    let tr_bin = if al_truthy(is_a64) {
        xa_xao6_pack_rel_pairs_a64(nth(0, ir1))
    } else {
        xa_xao6_pack_rel_pairs(nth(0, ir1))
    };
    let cr_bin = xa_xao6_pack_rel_pairs(nth(0, ir2));
    let srev2 = nth(2, ir2);
    let rs_bin = (if srev2.is_none() { "" } else { xa_xao6_pack_syms_loop(reverse(srev2), None) });
    let ex_bin = if expnames.is_none() {
        ""
    } else {
        xa_xao6_pack_exports_loop(expnames, mod_, lm4, xclo_map, None)
    };
    let cmap = xa_xao7_build_cdata_map(cdefs, HashMap::new());
    let bt_acc0 = xa_xao7_pack_btbl_funs(xa_cmod_xcmfunord(mod_), mod_, cmap, cb.len(), None);
    let bt_acc1 = xa_xao7_pack_btbl_lams(xa_cmod_xcmdata(mod_), mod_, cmap, cb.len(), bt_acc0);
    let bt_bin = (if bt_acc1.is_none() { "" } else { bytes_concat(reverse(bt_acc1)) });
    let ute_u32 = (if user_text_end.is_none() { 4294967295 } else { user_text_end });
    let td_bin = head(td_pr);
    let gd_bin = head(gd_pr);
    let md_bin = head(md_pr);
    let cd_bin = nth(0, cd_res);
    let xc_bin = nth(1, cd_res);
    let pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None);
    let ue_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uexp(pubs, xa_cmod_utbl(mod_), HashMap::new()));
    let uc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_uchk(mod_));
    let ce_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cexp(pubs, mod_, HashMap::new()));
    let cc_bin = xa_xao6_pack_u64_map(xa_xao6_collect_cchk(mod_));
    let eff_esc = xa_xao6_glob_flag_p(mod_, " ?xe ");
    let pure_ind = xa_xao6_glob_flag_p(mod_, " ?xi ");
    let init_s = (if al_truthy(initsym) { initsym } else { "" });
    let flags = ((if al_truthy(rt) { 1 } else { 0 }) | ((if al_truthy(initsym) { 2 } else { 0 }) | ((if al_truthy(eff_esc) { 4 } else { 0 }) | ((if al_truthy(pure_ind) { 8 } else { 0 }) | (if al_truthy(is_a64) { 16 } else { 0 })))));
    bytes_concat(
        vec![
            "XAO7",
            bytes_u32(flags),
            bytes_u32(objid.len()),
            bytes_u32(init_s.len()),
            bytes_u32(tb.len()),
            bytes_u32(gb.len()),
            bytes_u32(mb.len()),
            bytes_u32(cb.len()),
            bytes_u32(td_bin.len()),
            bytes_u32(gd_bin.len()),
            bytes_u32(md_bin.len()),
            bytes_u32(cd_bin.len()),
            bytes_u32(tr_bin.len()),
            bytes_u32(cr_bin.len()),
            bytes_u32(rs_bin.len()),
            bytes_u32(ex_bin.len()),
            bytes_u32(xc_bin.len()),
            bytes_u32(ue_bin.len()),
            bytes_u32(uc_bin.len()),
            bytes_u32(ce_bin.len()),
            bytes_u32(cc_bin.len()),
            bytes_u32(bt_bin.len()),
            bytes_u32(ute_u32),
            objid,
            init_s,
            tb,
            gb,
            mb,
            cb,
            td_bin,
            gd_bin,
            md_bin,
            cd_bin,
            tr_bin,
            cr_bin,
            rs_bin,
            ex_bin,
            xc_bin,
            ue_bin,
            uc_bin,
            ce_bin,
            cc_bin,
            bt_bin
        ]
    )
}

/// Compile one x86-64 incremental module with externs and cross-module interface items into either `XAO1` text or `XAO7` binary.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_core_fmt(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val, xao7_p: Val) -> Val {
    let ifm = xa_xif_pick_item_metas(ifitems, None);
    let mforms = xa_expand_program_if(forms0, ifm);
    let _pchk = xa_check_pure_syntax(mforms);
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let mod0a = xa_cmod_new();
    let mod0b = if (al_truthy(no_tc) || al_truthy(strict_tc)) {
        xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod0 = xa_cmod_upd(mod0b, _objpfx, objid);
    let mod0e = xa_xao_seed_externs(extalist, mod0);
    let mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, mod0e);
    let mod1 = if (!(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a))).is_none()) {
        mod1a
    } else {
        xa_xao_seed_externs(vec![cons("xa-std-proper-list-p", 1)], mod1a)
    };
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None));
    let mod1s0 = xa_shake_mod(mod1u, None);
    let mod1s = if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u)) {
        mod1s0
    } else {
        xa_check_fn_caps_mod(mod1s0, None)
    };
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_infer_types_mod(mod1f);
    let inltbl = xa_build_inline_tbl_mod(mod1ty, None);
    let mod1b = xa_cmod_upd(mod1ty, _inline, inltbl);
    let mod2 = xa_compile_defuns_loop(xa_cmod_xcmfunord(mod1b), mod1b);
    let mod3 = xa_compile_lambdas_loop(mod2);
    let bt_end_lbl = concat(objid, "xbt_end");
    let mod3b = xa_emit(mod3, label(bt_end_lbl));
    let mod4 = xa_xao_opt_hooks(mod3b, forcehooks);
    let initlbl = concat("xa_init_", objid);
    let mod5 = xa_compile_init_program_as(initlbl, mod4);
    let optcode = xa_peephole_for_mod(reverse(xa_cmod_xcmcode(mod5)), mod5);
    let tres0 = (if al_truthy(xao7_p) { xa_xao_enc_text_bin(optcode) } else { xa_xao_enc_text(optcode) });
    let ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None);
    let user_text_end = head(ute_pr);
    let tres = vec![nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)];
    let g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None);
    let g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2);
    let g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3);
    let gres = if al_truthy(xao7_p) {
        xa_xao_enc_data_bin(reverse(g4))
    } else {
        xa_xao_enc_data(reverse(g4))
    };
    let m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None);
    let mres = if al_truthy(xao7_p) {
        xa_xao_enc_data_bin(reverse(m1))
    } else {
        xa_xao_enc_data(reverse(m1))
    };
    let c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None);
    let c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1);
    let c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2);
    let c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3);
    let c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4);
    let cres = if al_truthy(xao7_p) {
        xa_xao_enc_data_bin(reverse(c5))
    } else {
        xa_xao_enc_data(reverse(c5))
    };
    let expnames = xa_export_names_for(mod5);
    if al_truthy(xao7_p) {
        xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, None, user_text_end)
    } else {
        xa_xao_format(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)
    }
}

/// Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix.
pub fn xa_xao_std_conflict(std: Val, defs: Val) -> Val {
    if std.is_none() {
        None
    } else {
        let f = head(std);
        if (pairp(f) && pairp(tail(f)) && symbolp(nth(1, f))) {
            let nm = string_downcase((nth(1, f)).to_string());
            if (al_truthy(xa_prep_std_name_p(nm)) && al_truthy(xa_sb_has_p(nm, defs))) {
                nm
            } else {
                xa_xao_std_conflict(tail(std), defs)
            }
        } else {
            xa_xao_std_conflict(tail(std), defs)
        }
    }
}

/// Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
/// self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
pub fn xa_xao_chk_reserved_defs(forms: Val) -> Val {
    if xa_xao_has_xa_def_p(forms).is_none() {
        true
    } else {
        let defs = xa_prep_user_std_defs(forms, None);
        let std = xa_std_embedded_forms();
        let pdef = xa_prep_first_private_def(forms, xa_prep_std_private_names(std, None));
        let conflict = (if defs.is_none() { None } else { xa_xao_std_conflict(std, defs) });
        if al_truthy(pdef) {
            panic!("{}", concat("Reserved internal name: ", pdef));
        } else if (al_truthy(conflict) && al_truthy(xa_prep_std_missing(std, defs))) {
            panic!("{}", concat("Reserved internal name: ", conflict));
        } else {
            true
        }
    }
}

/// Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`?
pub fn xa_xao_has_xa_def_p(forms: Val) -> Val {
    if forms.is_none() {
        None
    } else {
        let f = head(forms);
        let nm = if (pairp(f) &&
                symbolp(head(f)) &&
                pairp(tail(f)) &&
                al_truthy(xa_prep_def_head_p(string_downcase(head(f).to_string())))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        let ns = (if nm.is_none() { "" } else { string_downcase(nm.to_string()) });
        if ((ns.len() >= 3) &&
            ((&ns[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-")) {
            true
        } else {
            xa_xao_has_xa_def_p(tail(forms))
        }
    }
}

/// Compile one x86-64 module into text-format `XAO1` object representation.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None)
}

/// Compile one x86-64 module into compact binary `XAO7` object representation.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_core_fmt(forms0, objid, extalist, forcehooks, ifitems, true)
}

/// Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO1` text object.
pub fn xa_compile_rt_xao() -> Val {
    let rtcode = reverse(xa_rt_emit_all_code_onto(None));
    let rtdata = reverse(xa_rt_emit_all_data_onto(None));
    let tres = xa_xao_enc_text(rtcode);
    let gres = vec![0, "", None, None];
    let mres = vec![0, "", None, None];
    let cres = xa_xao_enc_data(rtdata);
    xa_xao_format("_runtime", "NONE", tres, gres, mres, cres, None, xa_cmod_new(), 0)
}

/// Compile the standalone x86-64 runtime into a linkable `_runtime` `XAO7` binary object.
pub fn xa_compile_rt_xao7() -> Val {
    let rtcode = reverse(xa_rt_emit_all_code_onto(None));
    let rtdata = reverse(xa_rt_emit_all_data_onto(None));
    let tres = xa_xao_enc_text_bin(rtcode);
    let gres = vec![0, "", None, None];
    let mres = vec![0, "", None, None];
    let cres = xa_xao_enc_data_bin(rtdata);
    xa_xao7_format("_runtime", None, true, tres, gres, mres, cres, None, xa_cmod_new(), None, 0)
}

/// Compile the embedded standard library into a linkable `std_` `XAO1` text object with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao() -> Val {
    xa_compile_xao_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Compile the embedded standard library into a linkable `std_` `XAO7` binary object with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao7() -> Val {
    xa_compile_xao7_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair.
pub fn xa_xao_chk_extalist(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        panic!("{}", "Malformed XAO externs list");
    } else {
        let e = head(xs);
        if (!pairp(e)) {
            panic!("{}", "Malformed XAO externs entry");
        } else {
            let k = head(e);
            let v = tail(e);
            let kok = ((symbolp(k) && (!k.is_none())) || stringp(k));
            let vok = (if numberp(v) { true } else { (if (pairp(v) && numberp(head(v))) { {
                let r = tail(v);
                (numberp(r) || (pairp(r) && (numberp(head(r)) && numberp(tail(r)))))
            } } else { None }) });
            if (al_truthy(kok) && al_truthy(vok)) {
                xa_xao_chk_extalist(tail(xs))
            } else {
                panic!("{}", "Malformed XAO externs entry");
            }
        }
    }
}

/// Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple.
pub fn xa_xao_chk_ifitems(xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        panic!("{}", "Malformed XAO interface items");
    } else {
        let it = head(xs);
        if al_truthy(xa_xif_item_kind_p(it, "xif-meta")) {
            if (pairp(tail(it)) &&
                tail(tail(it)).is_none() &&
                al_truthy({
                    let m = nth(1, it);
                    if pairp(m) {
                        if symbolp(head(m)) {
                            {
                                let mh = string_downcase(head(m).to_string());
                                if (mh == "__xa_struct_meta") {
                                    true
                                } else {
                                    if (mh == "__xa_data_meta") {
                                        true
                                    } else {
                                        (if (mh == "__xa_type_meta") { xa_ta_valid_meta_p(m) } else { None })
                                    }
                                }
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                })) {
                xa_xao_chk_ifitems(tail(xs))
            } else {
                panic!("{}", "Malformed XAO interface meta item");
            }
        } else if al_truthy(xa_xif_item_kind_p(it, "xif-sig")) {
            if (pairp(tail(it)) &&
                pairp(tail(tail(it))) &&
                pairp(tail(tail(tail(it)))) &&
                tail(tail(tail(tail(it)))).is_none() &&
                stringp(nth(1, it)) &&
                numberp(nth(2, it)) &&
                al_truthy({
                    let st = nth(3, it);
                    if pairp(st) {
                        if symbolp(head(st)) {
                            if al_truthy({
                                    let sh = string_downcase(head(st).to_string());
                                    ((sh == "def") || (sh == "defun"))
                                }) {
                                if pairp(tail(st)) {
                                    if pairp(tail(tail(st))) {
                                        {
                                            let hdn = xa_def_hdr_name(nth(1, st));
                                            (symbolp(hdn) && (string_downcase(hdn.to_string()) == string_downcase(nth(1, it))))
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
                    } else {
                        None
                    }
                })) {
                xa_xao_chk_ifitems(tail(xs))
            } else {
                panic!("{}", "Malformed XAO interface sig item");
            }
        } else if al_truthy(xa_xif_item_kind_p(it, "xif-ustd")) {
            if (pairp(tail(it)) && tail(tail(it)).is_none() && stringp(nth(1, it)) && ((nth(1, it)).len() > 0)) {
                xa_xao_chk_ifitems(tail(xs))
            } else {
                panic!("{}", "Malformed XAO interface ustd item");
            }
        } else {
            panic!("{}", "Unknown XAO interface item");
        }
    }
}

/// Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items.
pub fn xa_xao_unpack_extforms(extforms: Val) -> Val {
    if extforms.is_none() {
        cons(None, None)
    } else if (!pairp(extforms)) {
        panic!("{}", "Malformed XAO extforms");
    } else if tail(extforms).is_none() {
        let _ok = xa_xao_chk_extalist(head(extforms));
        cons(head(extforms), None)
    } else if (pairp(tail(extforms)) && tail(tail(extforms)).is_none()) {
        let _ok1 = xa_xao_chk_extalist(head(extforms));
        let _ok2 = xa_xao_chk_ifitems(head(tail(extforms)));
        cons(head(extforms), head(tail(extforms)))
    } else {
        panic!("{}", "Malformed XAO extforms: unexpected trailing forms");
    }
}

/// Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO1` text object.
// !caps: (!jit !io !try)
pub fn xa_compile_xao(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_core(forms, objid, head(u), None, tail(u))
}

/// Public entrypoint compiling user forms and optional `(externs-alist [interface-items])` into an x86-64 `XAO7` binary object.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao7_core(forms, objid, head(u), None, tail(u))
}

/// Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines.
pub fn xa_xao_fmt_rels_a64(rels: Val, acc: Val) -> Val {
    if rels.is_none() {
        acc
    } else {
        let r = head(rels);
        let ln = xa_cat5(nth(0, r), " ", (nth(1, r)).to_string(), " ", concat(xa_xao_esc(nth(2, r)), "\n"));
        xa_xao_fmt_rels_a64(tail(rels), cons(ln, acc))
    }
}

/// Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format.
pub fn xa_xao_format_a64(objid: Val, initsym: Val, tres: Val, gres: Val, mres: Val, cres: Val, expnames: Val, mod_: Val, user_text_end: Val) -> Val {
    let a0 = cons(xa_cat3("XAO1 ", objid, "\n"), None);
    let a0a = cons("ARCH aarch64\n", a0);
    let a1 = cons(xa_cat3("INIT ", initsym, "\n"), a0a);
    let a2 = cons(xa_cat3("TEXT_LEN ", head(tres).to_string(), "\n"), a1);
    let a3 = cons(xa_cat3("TEXT_HEX ", nth(1, tres), "\n"), a2);
    let a4 = xa_xao_fmt_defs("TEXT_DEF", nth(2, tres), a3);
    let a5 = xa_xao_fmt_rels_a64(nth(3, tres), a4);
    let a6 = cons(xa_cat3("GDATA_LEN ", head(gres).to_string(), "\n"), a5);
    let a7 = cons(xa_cat3("GDATA_HEX ", nth(1, gres), "\n"), a6);
    let a8 = xa_xao_fmt_defs("GDATA_DEF", nth(2, gres), a7);
    let a8b = cons(xa_cat3("MDATA_LEN ", head(mres).to_string(), "\n"), a8);
    let a8c = cons(xa_cat3("MDATA_HEX ", nth(1, mres), "\n"), a8b);
    let a8d = xa_xao_fmt_defs("MDATA_DEF", nth(2, mres), a8c);
    let a9 = cons(xa_cat3("CDATA_LEN ", head(cres).to_string(), "\n"), a8d);
    let a10 = cons(xa_cat3("CDATA_HEX ", nth(1, cres), "\n"), a9);
    let a11 = xa_xao_fmt_defs("CDATA_DEF", nth(2, cres), a10);
    let a12 = xa_xao_fmt_rels("CDATA_REL64", nth(3, cres), a11);
    let a13 = xa_xao_fmt_exports(expnames, mod_, a12);
    let a13b = xa_xao_fmt_btbl_funs(xa_cmod_xcmfunord(mod_), mod_, a13);
    let a13c = xa_xao_fmt_btbl_lams(xa_cmod_xcmdata(mod_), mod_, a13b);
    let a13d = xa_xao_fmt_user_text_end(user_text_end, a13c);
    let pubs = xa_shake_collect_pub(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None);
    let __th_1 = a13d;
    let __th_2 = xa_xao_fmt_uniq_exports(pubs, xa_cmod_utbl(mod_), __th_1);
    let __th_3 = xa_xao_fmt_uniq_checked(mod_, __th_2);
    let __th_4 = xa_xao_fmt_cap_exports(pubs, mod_, __th_3);
    let __th_5 = xa_xao_fmt_cap_checked(mod_, __th_4);
    let __th_6 = xa_xao_fmt_glob_flag(mod_, " ?xe ", "EFF_ESCAPE 1\n", __th_5);
    let __th_7 = xa_xao_fmt_glob_flag(mod_, " ?xi ", "PURE_IND_CALL 1\n", __th_6);
    let __th_8 = cons("END\n", __th_7);
    xa_join_rev(__th_8)
}

/// Extract non-scalar return counts from sibling `xif-sig` interface stubs so AArch64 AIR lowering knows extern MV arities.
pub fn xa_xao_a64_mv_ret_map(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")) {
            let nm = string_downcase(nth(1, it));
            let stub = nth(3, it);
            let sig = xa_split_defun_sig(tail(tail(tail(stub))));
            let rawret = (if al_truthy(head(sig)) { nth(1, sig) } else { None });
            let rc = (if al_truthy(head(sig)) { xa_air_l_ret_count_from_type(rawret) } else { 1 });
            let sname = if (pairp(tail(stub)) && symbolp(nth(1, stub))) {
                string_downcase((nth(1, stub)).to_string())
            } else {
                nm
            };
            let acc1 = (if (!(rc == 1)) { xa_sb_put(nm, rc, acc) } else { acc });
            let acc2 = (if ((!(rc == 1)) && (!(sname == nm))) { xa_sb_put(sname, rc, acc1) } else { acc1 });
            xa_xao_a64_mv_ret_map(tail(items), acc2)
        } else {
            xa_xao_a64_mv_ret_map(tail(items), acc)
        }
    }
}

/// Build the extern `(arity retcnt capmask)` signature table consumed by AArch64 AIR lowering.
pub fn xa_xao_a64_ext_sigs_loop(extlist: Val, local_set: Val, mv_ret_map: Val, acc: Val) -> Val {
    if extlist.is_none() {
        acc
    } else {
        let ent = head(extlist);
        let sym_2 = head(ent);
        let raw = tail(ent);
        let ar = (if pairp(raw) { head(raw) } else { raw });
        let rest = (if pairp(raw) { tail(raw) } else { 0 });
        let cmask0 = (if pairp(rest) { tail(rest) } else { 0 });
        let cmask = (if numberp(cmask0) { cmask0 } else { 0 });
        let nm = xa_xao_ext_name(sym_2);
        if (!(xa_sb_get(nm, local_set)).is_none()) {
            xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, acc)
        } else {
            let mvh = xa_sb_get(nm, mv_ret_map);
            let rc = (if mvh.is_none() { 1 } else { tail(mvh) });
            xa_xao_a64_ext_sigs_loop(tail(extlist), local_set, mv_ret_map, xa_sb_put(nm, vec![ar, rc, cmask], acc))
        }
    }
}

/// Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels.
pub fn xa_xao_a64_ext_lbls_loop(extlist: Val, local_set: Val, acc: Val) -> Val {
    if extlist.is_none() {
        acc
    } else {
        let ent = head(extlist);
        let sym_2 = head(ent);
        let raw = tail(ent);
        let ar = (if pairp(raw) { head(raw) } else { raw });
        let nm = xa_xao_ext_name(sym_2);
        if (!(xa_sb_get(nm, local_set)).is_none()) {
            xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, acc)
        } else {
            xa_xao_a64_ext_lbls_loop(tail(extlist), local_set, xa_sb_put(nm, vec![concat("xfn:", nm), concat("xclo:", nm), ar], acc))
        }
    }
}

/// Overlay local module function labels on top of the extern label map so local definitions shadow externs.
pub fn xa_xao_a64_overlay_map<Tk, Tv>(keys: Vec<Tk>, src: HashMap<Tk, Tv>, dst: HashMap<Tk, Tv>) -> HashMap<Tk, Tv> {
    if keys.is_none() {
        dst
    } else {
        let k = head(keys);
        let h = xa_sb_get(k, src);
        xa_xao_a64_overlay_map(tail(keys), src, (if h.is_none() { dst } else { xa_sb_put(k, tail(h), dst) }))
    }
}

/// Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object.
pub fn xa_xao_opt_hooks_a64(local_set: Val, force_2: Val) -> Val {
    if (!(al_truthy(force_2) || (!(xa_sb_get("xa-std-parse-lisp", local_set)).is_none()))) {
        None
    } else {
        vec![
            vec![sym("lbl"), "xfn___xa_parse_lisp"],
            vec![sym("b"), "xfn:xa-std-parse-lisp"],
            vec![sym("lbl"), "xfn___xa_format_sexp"],
            vec![sym("b"), "xfn:xa-std-format-sexp"],
            vec![sym("lbl"), "xfn___xa_format_program"],
            vec![sym("b"), "xfn:xa-std-format-program"],
            vec![sym("lbl"), "xfn___xa_sort_keys"],
            vec![sym("b"), "xfn:xa-std-sort-keys"],
            vec![sym("lbl"), "xfn___xa_f64_parse"],
            vec![sym("b"), "xfn:xa-std-f64-parse"]
        ]
    }
}

/// Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_a64_core_fmt(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val, xao7_p: Val) -> Val {
    let ifm = xa_xif_pick_item_metas(ifitems, None);
    let mforms = xa_expand_program_if(forms0, ifm);
    let _pchk = xa_check_pure_syntax(mforms);
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let mod0a = xa_cmod_new();
    let mod0b = if (al_truthy(no_tc) || al_truthy(strict_tc)) {
        xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod0 = xa_cmod_upd(mod0b, _objpfx, objid);
    let mod0e = xa_xao_seed_externs(extalist, mod0);
    let mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, mod0e);
    let mod1 = if (!(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a))).is_none()) {
        mod1a
    } else {
        xa_xao_seed_externs(vec![cons("xa-std-proper-list-p", 1)], mod1a)
    };
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None));
    let mod1s0 = xa_shake_mod(mod1u, None);
    let mod1s = if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u)) {
        mod1s0
    } else {
        xa_check_fn_caps_mod(mod1s0, None)
    };
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_infer_types_mod(mod1f);
    let local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None);
    let extalist1 = if (!(xa_sb_get("xa-std-proper-list-p", local_set)).is_none()) {
        extalist
    } else {
        cons(cons("xa-std-proper-list-p", 1), extalist)
    };
    let mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, HashMap::new());
    let ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, HashMap::new());
    let fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, HashMap::new());
    let top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, concat("xa_top_", objid), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, vec![concat("xao_", objid), true, ext_sigs]);
    let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn);
    let fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext);
    let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0);
    let lam_dacc = xa_air_emit_lam_clos_loop(hfuncs0, fn_lbl_map, top_fn, xa_cmod_xcmfuns(mod1ty), xa_cmod_xcmdata(mod1ty));
    let cmod0b = xa_be_a64_cmod_set_data(mod1ty, lam_dacc);
    let data_map = xa_be_a64_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let lfuncs = xa_air_mod_funcs(lmod);
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let u_res = xa_be_a64_compile_mod_loop_opts(head(f_sp), fn_lbl_map, data_map, cmod0b, None, None, None);
    let u_pl = (if al_truthy(xa_air_err_p(u_res)) { panic!("{}", tail(u_res)) } else { tail(u_res) });
    let u_irs = nth(0, u_pl);
    let cmod0c1 = xa_be_a64_cmod_reset_code(nth(1, u_pl));
    let t_res = if tail(f_sp).is_none() {
        xa_air_ok(vec![None, cmod0c1])
    } else {
        xa_be_a64_compile_mod_loop_opts(tail(f_sp), fn_lbl_map, data_map, cmod0c1, None, None, None)
    };
    let t_pl = (if al_truthy(xa_air_err_p(t_res)) { panic!("{}", tail(t_res)) } else { tail(t_res) });
    let t_irs = nth(0, t_pl);
    let cmod0c = xa_be_a64_cmod_reset_code(nth(1, t_pl));
    let hook_ir = xa_xao_opt_hooks_a64(local_set, forcehooks);
    let initlbl = concat("xa_init_", objid);
    let ipr = xa_be_a64_init_program_ir_as(initlbl, true, cmod0c, top_fn, fn_lbl_map);
    let mod5 = head(ipr);
    let init_ir = tail(ipr);
    let bt_end_lbl = concat(objid, "xbt_end");
    let code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_be_a64_flatten_irs(t_irs, cons(vec![sym("lbl"), bt_end_lbl], xa_be_a64_flatten_irs(u_irs, None)))
            )
        )
    );
    let tres0 = if al_truthy(xao7_p) {
        xa_be_a64_enc_text_xao_bin(code_forms)
    } else {
        xa_be_a64_enc_text_xao(code_forms)
    };
    let ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None);
    let user_text_end = head(ute_pr);
    let tres = vec![nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)];
    let g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None);
    let g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2);
    let g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3);
    let ga = xa_be_a64_x86data_to_a64_loop(reverse(g4), None);
    let gres = (if al_truthy(xao7_p) { xa_be_a64_enc_data_xao_bin(ga) } else { xa_be_a64_enc_data_xao(ga) });
    let m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None);
    let ma = xa_be_a64_x86data_to_a64_loop(reverse(m1), None);
    let mres = (if al_truthy(xao7_p) { xa_be_a64_enc_data_xao_bin(ma) } else { xa_be_a64_enc_data_xao(ma) });
    let c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None);
    let c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1);
    let c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2);
    let c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3);
    let c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4);
    let ca = xa_be_a64_x86data_to_a64_loop(reverse(c5), None);
    let cres = (if al_truthy(xao7_p) { xa_be_a64_enc_data_xao_bin(ca) } else { xa_be_a64_enc_data_xao(ca) });
    let expnames = xa_export_names_for(mod5);
    if al_truthy(xao7_p) {
        xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, true, user_text_end)
    } else {
        xa_xao_format_a64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)
    }
}

/// Compile one AArch64 module into `XAO1` text format.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_a64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None)
}

/// Compile one AArch64 module into `XAO7` binary format.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_a64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_a64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, true)
}

/// Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`.
pub fn xa_compile_rt_xao_a64_fmt(xao7_p: Val) -> Val {
    let rt_pr = xa_air_rt_full_mod_and_lbl_map("aarch64");
    let rt_mod = head(rt_pr);
    let rt_fn_lbl_map = tail(rt_pr);
    let cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_");
    let rt_res = xa_be_a64_compile_mod_par_opts(rt_mod, rt_fn_lbl_map, cmod0, None, true, None, None);
    let rt_pl = (if al_truthy(xa_air_err_p(rt_res)) { panic!("{}", tail(rt_res)) } else { tail(rt_res) });
    let rt_irs = nth(0, rt_pl);
    let cmod1 = xa_be_a64_cmod_reset_code(nth(1, rt_pl));
    let rt_code = reverse(xa_be_a64_flatten_irs(rt_irs, xa_rev_prepend(xa_be_a64_trampoline_ir(), None)));
    let bclo_refs = map_keys(xa_air_rt_bclo_table());
    let extra_c = xa_be_a64_x86data_to_a64_loop(
        reverse(
            xa_rev_prepend(
                reverse(xa_cmod_xcmdata(cmod1)),
                xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod1)), cmod1, None)
            )
        ),
        None
    );
    let rt_data0 = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, None), extra_c);
    let def_lbls = {
        let __th_1 = xa_sb_put("xa_bss_base", true, HashMap::new());
        let __th_2 = xa_be_a64_collect_lbls_into(rt_code, __th_1);
        xa_be_a64_collect_lbls_into(rt_data0, __th_2)
    };
    let jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None);
    let rt_data = xa_append_fast(xa_be_a64_rt_data_for_opts(bclo_refs, jit_syms), extra_c);
    let tres = if al_truthy(xao7_p) {
        xa_be_a64_enc_text_xao_bin(rt_code)
    } else {
        xa_be_a64_enc_text_xao(rt_code)
    };
    let gres = vec![0, "", None, None];
    let mres = vec![0, "", None, None];
    let cres = if al_truthy(xao7_p) {
        xa_be_a64_enc_data_xao_bin(rt_data)
    } else {
        xa_be_a64_enc_data_xao(rt_data)
    };
    if al_truthy(xao7_p) {
        xa_xao7_format("_runtime", None, true, tres, gres, mres, cres, None, xa_cmod_new(), true, 0)
    } else {
        xa_xao_format_a64("_runtime", "NONE", tres, gres, mres, cres, None, xa_cmod_new(), 0)
    }
}

/// Compile the AArch64 runtime into `XAO1` text format.
pub fn xa_compile_rt_xao_a64() -> Val {
    xa_compile_rt_xao_a64_fmt(None)
}

/// Compile the AArch64 runtime into `XAO7` binary format.
pub fn xa_compile_rt_xao7_a64() -> Val {
    xa_compile_rt_xao_a64_fmt(true)
}

/// Compile the embedded standard library for AArch64 into a `std_` `XAO1` object.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao_a64() -> Val {
    xa_compile_xao_a64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Compile the embedded standard library for AArch64 into a `std_` `XAO7` object.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao7_a64() -> Val {
    xa_compile_xao7_a64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_a64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_a64_core(forms, objid, head(u), None, tail(u))
}

/// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_a64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao7_a64_core(forms, objid, head(u), None, tail(u))
}

/// Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
/// when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
pub fn xa_xao_opt_hooks_air_x64(local_set: Val, force_2: Val) -> Val {
    if (!(al_truthy(force_2) || (!(xa_sb_get("xa-std-parse-lisp", local_set)).is_none()))) {
        None
    } else {
        reverse(
            xa_asm(
                None,
                label("xfn___xa_parse_lisp"),
                jmp("xfn:xa-std-parse-lisp"),
                label("xfn___xa_format_sexp"),
                jmp("xfn:xa-std-format-sexp"),
                label("xfn___xa_format_program"),
                jmp("xfn:xa-std-format-program"),
                label("xfn___xa_sort_keys"),
                jmp("xfn:xa-std-sort-keys"),
                label("xfn___xa_f64_parse"),
                jmp("xfn:xa-std-f64-parse")
            )
        )
    }
}

/// Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator.
pub fn xa_air_xao_x64_flatten_irs(irs: Val, mod_: Val, acc: Val) -> Val {
    if irs.is_none() {
        acc
    } else {
        let opt = xa_peephole_for_mod(head(irs), mod_);
        xa_air_xao_x64_flatten_irs(tail(irs), mod_, xa_rev_prepend(opt, acc))
    }
}

/// Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
/// accumulator, using M4b's buffer-based quote emitter so AIR XAO7 init never reaches the legacy code generator.
pub fn xa_air_xao_x64_quotes_buf(wquos: Val, qenv: Val, acc: Val) -> Val {
    if wquos.is_none() {
        acc
    } else {
        let ent = tail(head(wquos));
        let qlbl = xa_init_qenv_lbl("xq_", head(ent), al_at(qenv, 3));
        let a1 = xa_init_emit_qval_buf(tail(ent), 0, qenv, acc);
        xa_air_xao_x64_quotes_buf(tail(wquos), qenv, xa_asm(a1, mov_ripr(qlbl, 0)))
    }
}

/// Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
/// a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
/// the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
/// any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
/// 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
pub fn xa_air_xao_x64_init_ir_as(initlbl: Val, allowskip: Val, cmod: Val, top_fn: Val, fn_lbl_map: Val) -> Val {
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let pi = xa_init_preintern_quotes(reverse(xa_cmod_xcmquos(qmod0)), 0, 0, 0, None, qmod0);
    let smod2 = nth(3, pi);
    let objpfx = xa_cmod_xcmobjpfx(smod2);
    let qenv = vec![xa_cmod_xcmsyms(smod2), xa_cmod_xcmstrs(smod2), xa_cmod_xcmbigs(smod2), objpfx];
    let nslots0 = (3 + nth(0, pi));
    let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
    let buf = xa_asm(None, label(initlbl));
    let buf_2 = xa_rt_pro_with(nslots, 0, buf);
    let buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2);
    let buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
    let buf_5 = xa_air_xao_x64_quotes_buf(nth(2, pi), qenv, buf_4);
    let has_top = (if (!xa_cmod_xcmtops(smod2).is_none()) { true } else { xa_sb_has_p(top_fn, fn_lbl_map) });
    let topcode = if al_truthy(has_top) {
        xa_asm(None, call(xa_be_x64_fn_lbl(top_fn, fn_lbl_map)))
    } else {
        None
    };
    let split_p = (if al_truthy(allowskip) { xa_cmod_sandbox_p(smod2).is_none() } else { None });
    let tpr = (if (!al_truthy(split_p)) { xa_emit_init_topcode(topcode, allowskip, smod2, buf_5) } else { (if topcode.is_none() { cons(buf_5, smod2) } else { xa_emit_init_topcode(topcode, true, smod2, xa_rt_pro_with(nslots, 0, xa_asm(xa_rt_epi_onto(buf_5), label(concat("xa_top_", objpfx))))) }) });
    let smod2b = tail(tpr);
    let buf_6 = xa_rt_epi_onto(head(tpr));
    let opt = xa_peephole_for_mod(reverse(buf_6), smod2b);
    let smod3 = xa_cmod_upd(smod2b, _code, None);
    cons(smod3, opt)
}

/// Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
/// the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
pub fn xa_air_xao_x64_par_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let cmod = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let m0 = xa_cmod_upd(
        cmod,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    xa_be_x64_compile_mod_loop_opts(chunk_funcs, fn_lbl_map, data_map, m0, None, None, None)
}

/// Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
/// symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
pub fn xa_air_xao_x64_par_merge(res_vec: Val, idx: Val, nchunks: Val, cmod: Val, new_id: Val, irs_rev: Val, syms: Val, symord: Val, strs: Val, strord: Val, bigs: Val, bigord: Val, quos: Val, data: Val) -> Val {
    if (idx >= nchunks) {
        xa_air_ok(
            vec![
                reverse(irs_rev),
                xa_cmod_upd(
                    cmod,
                    _code,
                    None,
                    _cold,
                    None,
                    _id,
                    new_id,
                    _syms,
                    syms,
                    _symord,
                    symord,
                    _strs,
                    strs,
                    _strord,
                    strord,
                    _bigs,
                    bigs,
                    _bigord,
                    bigord,
                    _quos,
                    quos,
                    _data,
                    data
                )
            ]
        )
    } else {
        let cr = al_at(res_vec, idx);
        if al_truthy(xa_air_err_p(cr)) {
            cr
        } else {
            let pl = tail(cr);
            let cirs = nth(0, pl);
            let cm = nth(1, pl);
            let csymord = xa_cmod_xcmsymord(cm);
            let cstrord = xa_cmod_xcmstrord(cm);
            let cbigord = xa_cmod_xcmbigord(cm);
            xa_air_xao_x64_par_merge(res_vec, al_wrap((idx + 1)), nchunks, cmod, new_id, xa_rev_prepend(cirs, irs_rev), xa_par_merge_intern_map(csymord, syms), xa_append_fast(csymord, symord), xa_par_merge_intern_map(cstrord, strs), xa_append_fast(cstrord, strord), xa_par_merge_intern_map(cbigord, bigs), xa_append_fast(cbigord, bigord), xa_append_fast(xa_cmod_xcmquos(cm), quos), xa_append_fast(xa_cmod_xcmdata(cm), data))
        }
    }
}

/// Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
/// else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
pub fn xa_air_xao_x64_compile_par(funcs: Val, mod_data: Val, fn_lbl_map: Val, data_map: Val, cmod: Val) -> Val {
    let nfuncs = xa_list_len(funcs);
    if (nfuncs < 32) {
        xa_be_x64_compile_mod_loop_opts(funcs, fn_lbl_map, data_map, cmod, None, None, None)
    } else {
        let cmodp = (if mod_data.is_none() { cmod } else { xa_air_preintern_data_loop(mod_data, cmod) });
        let nworkers = 8;
        let q = al_div(nfuncs, nworkers);
        let r = al_mod(nfuncs, nworkers);
        let id0 = xa_cmod_xcmid(cmodp);
        let tasks = xa_air_split_chunks_loop(funcs, 0, nworkers, q, r, id0, 10000000, cmodp, fn_lbl_map, data_map, None, None, None);
        let res_vec = pmap_vec(xa_air_xao_x64_par_chunk, tasks);
        let new_id = (id0 + ((nworkers + 1) * 10000000));
        xa_air_xao_x64_par_merge(res_vec, 0, nworkers, cmodp, new_id, None, xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp))
    }
}

/// Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
/// x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_air_x64_core_fmt(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val, xao7_p: Val) -> Val {
    let ifm = xa_xif_pick_item_metas(ifitems, None);
    let mforms = xa_expand_program_if(forms0, ifm);
    let _pchk = xa_check_pure_syntax(mforms);
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let mod0a = xa_cmod_new();
    let mod0b = if (al_truthy(no_tc) || al_truthy(strict_tc)) {
        xa_cmod_upd(mod0a, _o2, vec![None, None, None, xa_cflags_with_tc(None, no_tc, strict_tc)])
    } else {
        mod0a
    };
    let mod0 = xa_cmod_upd(mod0b, _objpfx, objid);
    let mod0e = xa_xao_seed_externs(extalist, mod0);
    let mod1a = xa_xif_scan_unit(mforms, objid, ifitems, ifm, mod0e);
    let mod1 = if (!(xa_sb_get("xa-std-proper-list-p", xa_cmod_xcmfuns(mod1a))).is_none()) {
        mod1a
    } else {
        xa_xao_seed_externs(vec![cons("xa-std-proper-list-p", 1)], mod1a)
    };
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None));
    let mod1s0 = xa_shake_mod(mod1u, None);
    let mod1s = if al_eq(xa_cmod_xcmfunord(mod1s0), xa_cmod_xcmfunord(mod1u)) {
        mod1s0
    } else {
        xa_check_fn_caps_mod(mod1s0, None)
    };
    let mod1f = xa_infer_fixparams(mod1s);
    let mod1ty = xa_infer_types_mod(mod1f);
    let local_set = xa_build_name_set(xa_cmod_xcmfunord(mod1ty), None);
    let extalist1 = if (!(xa_sb_get("xa-std-proper-list-p", local_set)).is_none()) {
        extalist
    } else {
        cons(cons("xa-std-proper-list-p", 1), extalist)
    };
    let mv_ret_map = xa_xao_a64_mv_ret_map(ifitems, HashMap::new());
    let ext_sigs = xa_xao_a64_ext_sigs_loop(extalist1, local_set, mv_ret_map, HashMap::new());
    let fn_lbl_map_ext = xa_xao_a64_ext_lbls_loop(extalist1, local_set, HashMap::new());
    let top_fn = xa_air_pick_top_fn_pfx(xa_cmod_xcmfuns(mod1ty), fn_lbl_map_ext, concat("xa_top_", objid), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(mod1ty, top_fn, vec![concat("xao_", objid), true, ext_sigs]);
    let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map_loc = xa_air_build_fn_lbl_map(mod1ty, top_fn);
    let fn_lbl_map0 = xa_xao_a64_overlay_map(map_keys(fn_lbl_map_loc), fn_lbl_map_loc, fn_lbl_map_ext);
    let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs0, fn_lbl_map0, objid, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, mod1ty);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let lfuncs = xa_air_mod_funcs(lmod);
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
    let u_res = xa_air_xao_x64_compile_par(head(f_sp), mod_data, fn_lbl_map, data_map, cmod0b);
    let u_pl = (if al_truthy(xa_air_err_p(u_res)) { panic!("{}", tail(u_res)) } else { tail(u_res) });
    let u_irs = nth(0, u_pl);
    let cmod0c1 = xa_cmod_upd(nth(1, u_pl), _code, None);
    let t_res = if tail(f_sp).is_none() {
        xa_air_ok(vec![None, cmod0c1])
    } else {
        xa_air_xao_x64_compile_par(tail(f_sp), mod_data, fn_lbl_map, data_map, cmod0c1)
    };
    let t_pl = (if al_truthy(xa_air_err_p(t_res)) { panic!("{}", tail(t_res)) } else { tail(t_res) });
    let t_irs = nth(0, t_pl);
    let cmod0c = xa_cmod_upd(nth(1, t_pl), _code, None);
    let hook_ir = xa_xao_opt_hooks_air_x64(local_set, forcehooks);
    let initlbl = concat("xa_init_", objid);
    let ipr = xa_air_xao_x64_init_ir_as(initlbl, true, cmod0c, top_fn, fn_lbl_map);
    let mod5 = head(ipr);
    let init_ir = tail(ipr);
    let bt_end_lbl = concat(objid, "xbt_end");
    let code_forms = reverse(
        xa_rev_prepend(
            init_ir,
            xa_rev_prepend(
                hook_ir,
                xa_air_xao_x64_flatten_irs(t_irs, mod5, xa_asm(xa_air_xao_x64_flatten_irs(u_irs, mod5, None), label(bt_end_lbl)))
            )
        )
    );
    let tres0 = (if al_truthy(xao7_p) { xa_xao_enc_text_bin(code_forms) } else { xa_xao_enc_text(code_forms) });
    let ute_pr = xa_xao_extract_user_text_end(nth(2, tres0), bt_end_lbl, None);
    let user_text_end = head(ute_pr);
    let tres = vec![nth(0, tres0), nth(1, tres0), tail(ute_pr), nth(3, tres0)];
    let g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(mod5)), mod5, None);
    let g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(mod5)), mod5, g2);
    let g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(mod5)), mod5, g3);
    let gres = if al_truthy(xao7_p) {
        xa_xao_enc_data_bin(reverse(g4))
    } else {
        xa_xao_enc_data(reverse(g4))
    };
    let m1 = xa_emit_data_globs(reverse(xa_cmod_xcmglobord(mod5)), mod5, None);
    let mres = if al_truthy(xao7_p) {
        xa_xao_enc_data_bin(reverse(m1))
    } else {
        xa_xao_enc_data(reverse(m1))
    };
    let c1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(mod5)), mod5, None);
    let c2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(mod5)), mod5, c1);
    let c3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(mod5)), mod5, c2);
    let c4 = xa_rev_prepend(reverse(xa_cmod_xcmdata(mod5)), c3);
    let c5 = xa_emit_data_fnclos(xa_cmod_xcmfunord(mod5), mod5, c4);
    let cres = if al_truthy(xao7_p) {
        xa_xao_enc_data_bin(reverse(c5))
    } else {
        xa_xao_enc_data(reverse(c5))
    };
    let expnames = xa_export_names_for(mod5);
    if al_truthy(xao7_p) {
        xa_xao7_format(objid, initlbl, None, tres, gres, mres, cres, expnames, mod5, None, user_text_end)
    } else {
        xa_xao_format(objid, initlbl, tres, gres, mres, cres, expnames, mod5, user_text_end)
    }
}

/// Compile one x86-64 AIR module into text-format `XAO1`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_air_x64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, None)
}

/// Compile one x86-64 AIR module into binary `XAO7`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_air_x64_core(forms0: Val, objid: Val, extalist: Val, forcehooks: Val, ifitems: Val) -> Val {
    xa_compile_xao_air_x64_core_fmt(forms0, objid, extalist, forcehooks, ifitems, true)
}

/// Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
/// a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
pub fn xa_compile_rt_xao_air_x64_fmt(xao7_p: Val) -> Val {
    let rt_pr = xa_air_rt_full_mod_and_lbl_map("x86-64");
    let rt_mod = head(rt_pr);
    let rt_fn_lbl_map = tail(rt_pr);
    let cmod0 = xa_cmod_upd(xa_cmod_new(), _objpfx, "_rt_");
    let rt_dm = xa_be_x64_build_data_map_loop(xa_air_mod_data(rt_mod), HashMap::new());
    let rt_res = xa_air_xao_x64_compile_par(xa_air_mod_funcs(rt_mod), xa_air_mod_data(rt_mod), rt_fn_lbl_map, rt_dm, cmod0);
    let rt_pl = (if al_truthy(xa_air_err_p(rt_res)) { panic!("{}", tail(rt_res)) } else { tail(rt_res) });
    let rt_irs = nth(0, rt_pl);
    let cmod1 = xa_cmod_upd(nth(1, rt_pl), _code, None);
    let need_init = (
        (!xa_cmod_xcmquos(cmod1).is_none()) ||
        ((!xa_cmod_xcmsymord(cmod1).is_none()) || (!xa_cmod_xcmbigord(cmod1).is_none()))
    );
    let ipr = if al_truthy(need_init) {
        xa_air_xao_x64_init_ir_as("xa_init__rt_", None, cmod1, "", HashMap::new())
    } else {
        cons(cmod1, None)
    };
    let cmod2 = head(ipr);
    let init_ir = tail(ipr);
    let tramp_code = xa_append_fast(xa_air_m4b_trampoline_ir(), xa_air_m4b_jit_compat_ir());
    let rt_code0 = xa_air_xao_x64_flatten_irs(rt_irs, cmod2, xa_rev_prepend(tramp_code, None));
    let rt_code = reverse((if al_truthy(need_init) { xa_rev_prepend(init_ir, rt_code0) } else { rt_code0 }));
    let bclo_refs = map_keys(xa_air_rt_bclo_table());
    let g2 = xa_emit_data_bigslots(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, None);
    let g3 = xa_emit_data_quoslots(reverse(xa_cmod_xcmquos(cmod2)), cmod2, g2);
    let g4 = xa_emit_data_symslots(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, g3);
    let ec1 = xa_emit_data_symstrs(reverse(xa_cmod_xcmsymord(cmod2)), cmod2, None);
    let ec2 = xa_emit_data_bigstrs(reverse(xa_cmod_xcmbigord(cmod2)), cmod2, ec1);
    let ec3 = xa_emit_data_strs(reverse(xa_cmod_xcmstrord(cmod2)), cmod2, ec2);
    let extra_c = reverse(xa_rev_prepend(reverse(xa_cmod_xcmdata(cmod2)), ec3));
    let rt_data0 = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, None), extra_c);
    let def_lbls = xa_air_m4b_collect_data_lbls(rt_code, xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", true, None)));
    let jit_syms = xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None);
    let rt_data = xa_append_fast(xa_air_m4b_rt_data_opts(bclo_refs, jit_syms), extra_c);
    let tres = (if al_truthy(xao7_p) { xa_xao_enc_text_bin(rt_code) } else { xa_xao_enc_text(rt_code) });
    let gres = (if g4.is_none() { vec![0, "", None, None] } else { (if al_truthy(xao7_p) { xa_xao_enc_data_bin(reverse(g4)) } else { xa_xao_enc_data(reverse(g4)) }) });
    let mres = vec![0, "", None, None];
    let cres = (if al_truthy(xao7_p) { xa_xao_enc_data_bin(rt_data) } else { xa_xao_enc_data(rt_data) });
    if al_truthy(xao7_p) {
        xa_xao7_format("_runtime", (if al_truthy(need_init) { "xa_init__rt_" } else { None }), true, tres, gres, mres, cres, None, xa_cmod_new(), None, 0)
    } else {
        xa_xao_format("_runtime", (if al_truthy(need_init) { "xa_init__rt_" } else { "NONE" }), tres, gres, mres, cres, None, xa_cmod_new(), 0)
    }
}

/// Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object.
pub fn xa_compile_rt_xao_air_x64() -> Val {
    xa_compile_rt_xao_air_x64_fmt(None)
}

/// Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object.
pub fn xa_compile_rt_xao7_air_x64() -> Val {
    xa_compile_rt_xao_air_x64_fmt(true)
}

/// Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao_air_x64() -> Val {
    xa_compile_xao_air_x64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_compile_stdlib_xao7_air_x64() -> Val {
    xa_compile_xao7_air_x64_core(xa_std_embedded_forms(), "std_", None, true, None)
}

/// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao_air_x64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao_air_x64_core(forms, objid, head(u), None, tail(u))
}

/// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`.
// !caps: (!jit !io !try)
pub fn xa_compile_xao7_air_x64(forms: Val, objid: Val, extforms: Val) -> Val {
    let u = xa_xao_unpack_extforms(extforms);
    xa_compile_xao7_air_x64_core(forms, objid, head(u), None, tail(u))
}

/// Check whether a form's head symbol (case-insensitively) matches one of the names in `names`.
pub fn xa_xif_head_in_p(f: Val, names: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = string_downcase(head(f).to_string());
        xa_xif_name_in_p(hn, names)
    } else {
        None
    }
}

/// Linear membership test for a lowercased string in a list of head names.
pub fn xa_xif_name_in_p(hn: Val, names: Val) -> Val {
    if names.is_none() {
        None
    } else if (hn == head(names)) {
        true
    } else {
        xa_xif_name_in_p(hn, tail(names))
    }
}

/// Filter a list of top-level forms down to those whose head symbol appears in `names`.
pub fn xa_xif_pick(forms: Val, names: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        xa_xif_pick(tail(forms), names, (if al_truthy(xa_xif_head_in_p(head(forms), names)) { cons(head(forms), acc) } else { acc }))
    }
}

/// Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs.
pub fn xa_xif_strip_params(ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        xa_xif_strip_params(tail(ps), cons((if (pairp(p) && pairp(tail(p))) { vec![head(p), nth(1, p)] } else { p }), acc))
    }
}

/// Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`.
pub fn xa_xif_params_typed_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if pairp(head(ps)) {
        true
    } else {
        xa_xif_params_typed_p(tail(ps))
    }
}

/// Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
pub fn xa_xif_strip_ret_ref(rawret: Val, fntpset: Val) -> Val {
    if (pairp(rawret) &&
        al_truthy(xa_proper_list_p(rawret)) &&
        pairp(tail(rawret)) &&
        tail(tail(rawret)).is_none() &&
        pairp(nth(1, rawret))) {
        let t0 = head(rawret);
        let p0 = nth(1, rawret);
        let res_is_tp = ((!fntpset.is_none()) && (!(xa_sb_has_p("result", fntpset)).is_none()));
        let ment_res = (if res_is_tp.is_none() { xa_ret_mentions_result_p(p0) } else { None });
        if (symbolp(t0) &&
            ((string_downcase(t0.to_string()) == "values") ||
                (string_downcase(t0.to_string()) == "fn") ||
                (string_downcase(t0.to_string()) == "struct") ||
                (string_downcase(t0.to_string()) == "?") ||
                (string_downcase(t0.to_string()) == "tuple") ||
                (string_downcase(t0.to_string()) == "future"))) {
            rawret
        } else if (al_truthy(ment_res) || al_truthy(xa_ret_pred_head_p(p0))) {
            t0
        } else {
            rawret
        }
    } else {
        rawret
    }
}

/// Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect vars.
pub fn xa_xif_hdr_tpset(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else {
        let p = head(ps);
        if (symbolp(p) && xa_sym_bang_p(p).is_none()) {
            xa_xif_hdr_tpset(tail(ps), xa_avl_put(string_downcase(p.to_string()), true, acc))
        } else {
            xa_xif_hdr_tpset(tail(ps), acc)
        }
    }
}

/// Test whether a generic function header tail declares any `!e` effect variable.
pub fn xa_xif_hdr_has_effvar_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else if al_truthy(xa_sym_bang_p(head(ps))) {
        true
    } else {
        xa_xif_hdr_has_effvar_p(tail(ps))
    }
}

/// Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form.
pub fn xa_xif_raw_has_fn_eff_p(stk: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (pairp(x) &&
            symbolp(head(x)) &&
            (string_downcase(head(x).to_string()) == "fn") &&
            pairp(tail(x)) &&
            pairp(tail(tail(x))) &&
            pairp(tail(tail(tail(x)))) &&
            al_truthy({
                let ef = nth(3, x);
                al_or(xa_sym_bang_p(ef), || (if pairp(ef) { xa_sym_bang_p(head(ef)) } else { None }))
            })) {
            true
        } else if pairp(x) {
            xa_xif_raw_has_fn_eff_p(cons(head(x), cons(tail(x), rem)))
        } else {
            xa_xif_raw_has_fn_eff_p(rem)
        }
    }
}

/// Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing.
pub fn xa_xif_esc_line_rep(c: Val) -> Val {
    if (c == 92) {
        "\\\\"
    } else if (c == 10) {
        "\\n"
    } else if (c == 13) {
        "\\r"
    } else {
        None
    }
}

/// Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload.
pub fn xa_xif_esc_line_loop(s: Val, i: Val, n: Val, start: Val, acc: Val) -> Val {
    if (i >= n) {
        xa_join_rev(cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc))
    } else {
        let r = xa_xif_esc_line_rep(al_at(s, i));
        if r.is_none() {
            xa_xif_esc_line_loop(s, (i + 1), n, start, acc)
        } else {
            xa_xif_esc_line_loop(s, (i + 1), n, (i + 1), cons(r, cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)))
        }
    }
}

/// Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing.
pub fn xa_xif_esc_line(s: Val) -> Val {
    xa_xif_esc_line_loop(s, 0, s.len(), 0, None)
}

/// Format a typed, generic, unique-annotated, effect-polymorphic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
/// without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
pub fn xa_xif_sig_line(f: Val, stypes: Val, isgen: Val) -> Val {
    let hdr = nth(1, f);
    let isgenfn = pairp(hdr);
    let hdn = xa_def_hdr_name(hdr);
    let fname = (if symbolp(hdn) { string_downcase(hdn.to_string()) } else { string_downcase(hdr.to_string()) });
    let fntpset = (if al_truthy(isgenfn) { xa_xif_hdr_tpset(tail(hdr), None) } else { None });
    let params = nth(2, f);
    let sig = xa_split_defun_sig(tail(tail(tail(f))));
    let hasret = head(sig);
    let rawret = (if al_truthy(hasret) { xa_xif_strip_ret_ref(nth(1, sig), fntpset) } else { None });
    let hascap = nth(2, sig);
    let rawcap = nth(3, sig);
    if (al_truthy(isgen) ||
        al_truthy(isgenfn) ||
        al_truthy(hasret) ||
        al_truthy(xa_xif_params_typed_p(params))) {
        let sp = xa_xif_strip_params(params, None);
        let pts = xa_xif_param_raw_types(sp, None);
        let rawtypes = (if al_truthy(hasret) { cons(rawret, pts) } else { pts });
        let keep_cap = if al_truthy(hascap) {
            al_or(
                (if al_truthy(isgenfn) { xa_xif_hdr_has_effvar_p(tail(hdr)) } else { None }),
                || xa_xif_raw_has_fn_eff_p(rawtypes)
            )
        } else {
            None
        };
        let stub = (if (al_truthy(hasret) && al_truthy(keep_cap)) { vec![sym("def"), hdr, sp, sym("->"), rawret, rawcap, None] } else { (if al_truthy(hasret) { vec![sym("def"), hdr, sp, sym("->"), rawret, None] } else { (if al_truthy(keep_cap) { vec![sym("def"), hdr, sp, rawcap, None] } else { vec![sym("def"), hdr, sp, None] }) }) });
        xa_cat5(
            "S ",
            xa_xao_esc(fname),
            " ",
            xa_list_len(params).to_string(),
            concat(" ", xa_xif_esc_line(xa_std_format_sexp(stub)), "\n")
        )
    } else {
        None
    }
}

/// Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator.
pub fn xa_xif_sig_lines(defs: Val, stypes: Val, isgen: Val, seen: Val, acc: Val) -> Val {
    if defs.is_none() {
        cons(acc, seen)
    } else {
        let f = head(defs);
        let nm = string_downcase((xa_def_hdr_name(nth(1, f))).to_string());
        if al_truthy(xa_sb_get(nm, seen)) {
            xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
        } else {
            let ln = xa_xif_sig_line(f, stypes, isgen);
            if ln.is_none() {
                xa_xif_sig_lines(tail(defs), stypes, isgen, seen, acc)
            } else {
                xa_xif_sig_lines(tail(defs), stypes, isgen, xa_sb_put(nm, true, seen), cons(ln, acc))
            }
        }
    }
}

/// Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list.
pub fn xa_xif_variant_names(vmeta: Val, acc: Val) -> Val {
    if vmeta.is_none() {
        acc
    } else {
        xa_xif_variant_names(tail(vmeta), cons(string_downcase(head(head(vmeta)).to_string()), acc))
    }
}

/// Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines.
pub fn xa_xif_meta_triggers(metas: Val, acc: Val) -> Val {
    if metas.is_none() {
        acc
    } else {
        let m = head(metas);
        if (head(m) == sym("__xa_data_meta")) {
            xa_xif_meta_triggers(tail(metas), xa_xif_variant_names(nth(3, m), cons(string_downcase((nth(1, m)).to_string()), acc)))
        } else {
            xa_xif_meta_triggers(tail(metas), cons(string_downcase((nth(1, m)).to_string()), acc))
        }
    }
}

/// Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names.
pub fn xa_xif_def_triggers(defs: Val, acc: Val) -> Val {
    if defs.is_none() {
        acc
    } else {
        xa_xif_def_triggers(tail(defs), cons(string_downcase((xa_def_hdr_name(nth(1, head(defs)))).to_string()), acc))
    }
}

/// Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas.
pub fn xa_xif_mod_triggers(forms: Val, seen: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(seen, acc)
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f))) {
            let mp = string_downcase((nth(1, f)).to_string());
            if (xa_avl_get(mp, seen)).is_none() {
                xa_xif_mod_triggers(tail(forms), xa_avl_put(mp, true, seen), cons(concat("mod:", mp), acc))
            } else {
                xa_xif_mod_triggers(tail(forms), seen, acc)
            }
        } else {
            xa_xif_mod_triggers(tail(forms), seen, acc)
        }
    }
}

/// Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened.
pub fn xa_xif_slash_mod_triggers(names: Val, seen: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let nm = head(names);
        let sl = string_find(nm, "/", 0);
        if ((sl > 0) &&
            (xa_avl_get((&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */), seen)).is_none()) {
            let mp = (&nm[0..sl] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            xa_xif_slash_mod_triggers(tail(names), xa_avl_put(mp, true, seen), cons(concat("mod:", mp), acc))
        } else {
            xa_xif_slash_mod_triggers(tail(names), seen, acc)
        }
    }
}

/// Format expanded struct/data metadata forms as `M <meta>` XIF1 lines.
pub fn xa_xif_meta_lines(metas: Val, acc: Val) -> Val {
    if metas.is_none() {
        acc
    } else {
        xa_xif_meta_lines(tail(metas), cons(concat("M ", xa_xif_esc_line(xa_std_format_sexp(head(metas))), "\n"), acc))
    }
}

/// Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line.
pub fn xa_xif_join_names(ns: XaCompStrList, acc: XaCompStrList) -> XaCompStrList {
    if ns.is_none() {
        acc
    } else {
        xa_xif_join_names(tail(ns), cons(concat(" ", xa_xao_esc(head(ns))), acc))
    }
}

/// Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction.
pub fn xa_xif_strip_forms(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        xa_xif_strip_forms(tail(forms), cons(xa_xif_strip_def(head(forms)), acc))
    }
}

/// Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction.
pub fn xa_xif_strip_def(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f))) {
        let hn = string_downcase(head(f).to_string());
        if ((hn == "def") || (hn == "defun")) {
            if (pairp(tail(f)) && pairp(tail(tail(f))) && pairp(tail(tail(tail(f))))) {
                let tail_2 = tail(tail(tail(f)));
                let sig = xa_split_defun_sig(tail_2);
                if (al_truthy(head(sig)) && al_truthy(nth(2, sig))) {
                    vec![head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), nth(3, sig), None]
                } else if al_truthy(head(sig)) {
                    vec![head(f), nth(1, f), nth(2, f), sym("->"), nth(1, sig), None]
                } else if al_truthy(nth(2, sig)) {
                    vec![head(f), nth(1, f), nth(2, f), nth(3, sig), None]
                } else {
                    vec![head(f), nth(1, f), nth(2, f), None]
                }
            } else {
                f
            }
        } else if ((hn == "module") && pairp(tail(f))) {
            cons(head(f), cons(nth(1, f), xa_xif_strip_forms(tail(tail(f)), None)))
        } else {
            f
        }
    } else {
        f
    }
}

/// Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking.
// !caps: !jit
pub fn xa_xao_iface(forms0: Val) -> Val {
    xa_xao_iface_core(forms0, None, true)
}

/// Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
/// unit's own compile will see, so its struct/data metas use cross-unit aliases and type names exactly as compiled.
// !caps: !jit
pub fn xa_xao_iface_with(forms0: Val, extforms: Val) -> Val {
    let _shape = if (extforms.is_none() || (pairp(extforms) && tail(extforms).is_none())) {
        true
    } else {
        panic!("{}", "Malformed XAO extforms")
    };
    let items = (if pairp(extforms) { head(extforms) } else { None });
    let _ok = xa_xao_chk_ifitems(items);
    xa_xao_iface_core(forms0, xa_xif_pick_item_metas(items, None), None)
}

/// Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table.
// !caps: !jit
pub fn xa_xao_iface_core(forms0: Val, ifm: Val, partial: Val) -> Val {
    let has_mac = xa_umac_has_defmacro_p(forms0);
    let has_mod = (if al_truthy(has_mac) { None } else { xa_mod_has_forms_p(forms0) });
    let mforms0 = (if al_truthy(has_mac) { xa_expand_program_if(forms0, ifm) } else { (if al_truthy(has_mod) { xa_expand_modules_if_opt(xa_xif_strip_forms(forms0, None), ifm, partial) } else { forms0 }) });
    let tares = xa_ta_xif_expand_if(mforms0, ifm);
    let mforms = head(tares);
    let tmetas = tail(tares);
    let sd0 = xa_xif_pick(mforms, vec!["struct", "defstruct", "data"], None);
    let sd = (if al_truthy(has_mac) { sd0 } else { xa_norm_vec_lits(sd0) });
    let init = (if al_truthy(partial) { xa_avl_put("__xif_partial_fields", true, None) } else { None });
    let seed = xa_mac_seed_metas(ifm, init, None);
    let alltp = tail(xa_avl_get("__all_tparams", seed));
    let stbl = xa_mac_collect_bodies(sd, xa_mac_collect_hdrs(sd, seed, alltp));
    let exp = xa_mac_expand_top_loop(sd, stbl, cons(1, None), None);
    let sdmetas = xa_xif_pick(exp, vec!["__xa_struct_meta", "__xa_data_meta"], None);
    let metas = xa_append_fast(tmetas, sdmetas);
    let mod1 = xa_scan_pre_metas(sdmetas, xa_cmod_new());
    let tt = xa_cmod_typtbl(mod1);
    let stypes = (if tt.is_none() { None } else { head(tail(tt)) });
    let gdefs = xa_xif_pick(exp, vec!["defun"], None);
    let _rsv = xa_xao_chk_reserved_defs(xa_append_fast(mforms, gdefs));
    let udefs = xa_xif_pick(mforms, vec!["def", "defun"], None);
    let r1 = xa_xif_sig_lines(gdefs, stypes, true, None, None);
    let r2 = xa_xif_sig_lines(udefs, stypes, None, tail(r1), head(r1));
    let trigs0 = xa_xif_def_triggers(gdefs, xa_xif_meta_triggers(metas, None));
    let mtrig = xa_xif_mod_triggers(forms0, None, trigs0);
    let trigs = xa_xif_slash_mod_triggers(trigs0, head(mtrig), tail(mtrig));
    let tline = xa_join_rev(cons("\n", xa_xif_join_names(trigs, vec!["T"])));
    let mlines = xa_xif_meta_lines(metas, None);
    xa_join_rev(xa_rev_prepend(reverse(head(r2)), xa_rev_prepend(reverse(mlines), vec![tline, "XIF1\n"])))
}

/// Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
/// Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
pub fn xa_xif_item_kind_p(it: Val, kind: Val) -> Val {
    (pairp(it) && (symbolp(head(it)) && (string_downcase(head(it).to_string()) == kind)))
}

/// Extract the list of raw `__xa_struct_meta`/`__xa_data_meta` forms from XIF interface items.
pub fn xa_xif_pick_item_metas(items: Val, acc: Val) -> Val {
    if items.is_none() {
        reverse(acc)
    } else {
        let it = head(items);
        xa_xif_pick_item_metas(tail(items), (if al_truthy(xa_xif_item_kind_p(it, "xif-meta")) { cons(nth(1, it), acc) } else { acc }))
    }
}

/// Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map.
pub fn xa_xif_record_xu(name: Val, pu: Val, mod_: Val) -> Val {
    let umask = xa_xao_pu_mask(pu, 0, 0);
    if (umask > 0) {
        let k = concat(" ?xu ", string_downcase(name));
        let nglobs = xa_sb_put(k, umask, xa_cmod_xcmglobs(mod_));
        xa_cmod_upd(mod_, _globs, nglobs)
    } else {
        mod_
    }
}

/// Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
pub fn xa_xif_raw_has_param_p(stk: Val, stypes: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if (pairp(x) && symbolp(head(x)) && pairp(tail(x))) {
            let hs = string_downcase(head(x).to_string());
            if ((hs == "vec") ||
                (hs == "!vec") ||
                (hs == "list") ||
                (hs == "pvec") ||
                (hs == "map") ||
                (hs == "!map") ||
                (hs == "pair") ||
                (hs == "slice") ||
                (hs == "fn") ||
                (hs == "?") ||
                (hs == "tuple") ||
                (hs == "future") ||
                (hs == "values")) {
                true
            } else if (hs == "struct") {
                xa_xif_raw_has_param_p(rem, stypes)
            } else {
                let tm = (if stypes.is_none() { None } else { xa_sb_get_val(concat(" ?typmeta:", hs), stypes) });
                if ((!tm.is_none()) && (nth(0, tm) > 0)) {
                    true
                } else {
                    xa_xif_raw_has_param_p(xa_rev_prepend(tail(x), rem), stypes)
                }
            }
        } else if pairp(x) {
            xa_xif_raw_has_param_p(cons(head(x), cons(tail(x), rem)), stypes)
        } else {
            xa_xif_raw_has_param_p(rem, stypes)
        }
    }
}

/// Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed).
pub fn xa_xif_record_gfn(fname: Val, rawptypes: Val, rawret: Val, hasret: Val, fntps: Val, need_gen: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let ft = (if tt.is_none() { None } else { head(tt) });
    let st0 = (if tt.is_none() { None } else { head(tail(tt)) });
    let st1 = if ((al_truthy(need_gen) || (!fntps.is_none())) &&
            (st0.is_none() || (xa_sb_get(" ?has_gen", st0)).is_none())) {
        xa_sb_put(" ?has_gen", true, st0)
    } else {
        st0
    };
    if (st1.is_none() || (xa_sb_get(" ?has_gen", st1)).is_none()) {
        mod_
    } else {
        let st2 = xa_sb_put(
            concat(" ?gfn:", fname),
            cons(rawptypes, (if al_truthy(hasret) { rawret } else { None })),
            st1
        );
        let st3 = (if fntps.is_none() { st2 } else { xa_sb_put(concat(" ?gfntp:", fname), fntps, st2) });
        xa_cmod_set_typtbl(mod_, vec![ft, st3])
    }
}

/// Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
/// (strictly: an unknown bare name is not assumed to be a struct).
pub fn xa_xif_type_known_p(rawt: Val, stypes: Val, fntpset: Val) -> Val {
    xa_is_type_expr_loop(vec![cons(rawt, None)], stypes, true, fntpset, true, true)
}

/// Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
/// struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
/// an alias name as a struct.
pub fn xa_xif_chk_known_type(rawt: Val, stypes: Val, fntpset: Val, name: Val) -> Val {
    if al_truthy(xa_xif_type_known_p(rawt, stypes, fntpset)) {
        true
    } else {
        panic!("{}", concat("Link error: interface of ", concat(name, concat(" references unknown type ", xa_std_format_sexp(rawt)))));
    }
}

/// Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a legacy string-spelled type
/// (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
pub fn xa_xif_sanitize_params(ps: Val, stypes: Val, fntpset: Val, name: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p))).is_none() {
            xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))
        } else if stringp(nth(1, p)) {
            xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(head(p), acc))
        } else {
            let _ok = xa_xif_chk_known_type(nth(1, p), stypes, fntpset, name);
            xa_xif_sanitize_params(tail(ps), stypes, fntpset, name, cons(p, acc))
        }
    }
}

/// Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module.
pub fn xa_xif_apply_sig_if(name: Val, stub0: Val, ifm: Val, mod_: Val) -> Val {
    let stub = if ifm.is_none() {
        stub0
    } else {
        {
            let ex = xa_expand_type_aliases_if(vec![stub0], ifm);
            if pairp(ex) {
                head(ex)
            } else {
                stub0
            }
        }
    };
    let tt0 = xa_cmod_typtbl(mod_);
    let stypes = (if tt0.is_none() { None } else { head(tail(tt0)) });
    let hdr = (if pairp(tail(stub)) { nth(1, stub) } else { None });
    let isgenfn = pairp(hdr);
    let hinfo = (if al_truthy(isgenfn) { xa_parse_fn_hdr(hdr, "Function error") } else { None });
    let fntps = (if al_truthy(isgenfn) { nth(2, hinfo) } else { None });
    let fneff = (if al_truthy(isgenfn) { nth(3, hinfo) } else { None });
    let fntpset = (if fntps.is_none() { None } else { xa_str_list_to_avl(fntps, None) });
    let effset = (if fneff.is_none() { None } else { xa_str_list_to_avl(fneff, None) });
    let rawparams = nth(2, stub);
    let pu = xa_parse_param_uniques(rawparams, None, None);
    let params = xa_xif_sanitize_params(rawparams, stypes, fntpset, name, None);
    let pr = xa_parse_typed_params_tp(params, stypes, fntpset, None, None, None, None, None);
    let sig = xa_split_defun_sig(tail(tail(tail(stub))));
    let rawret0 = if al_truthy(head(sig)) {
        head(xa_split_ret_refinement_tp(nth(1, sig), stypes, true, fntpset))
    } else {
        None
    };
    let ret_ok = if al_truthy(head(sig)) {
        (if (!stringp(rawret0)) { xa_xif_chk_known_type(rawret0, stypes, fntpset, name) } else { None })
    } else {
        None
    };
    let rawret = (if al_truthy(ret_ok) { rawret0 } else { None });
    let rtype = (if al_truthy(ret_ok) { xa_norm_type_val_in(rawret, stypes, true, fntpset, true) } else { 0 });
    let runiq = if (al_truthy(head(sig)) && al_truthy(xa_type_is_unique_p(rawret0))) {
        xa_type_unique_base(rawret0)
    } else {
        None
    };
    let sname = (if al_truthy(isgenfn) { head(hdr).to_string() } else { (if symbolp(hdr) { hdr.to_string() } else { name }) });
    let rawptypes = nth(4, pr);
    let _effok = xa_validate_fn_type_effs(
        (if al_truthy(ret_ok) { cons(rawret, rawptypes) } else { rawptypes }),
        effset
    );
    let cres = (if al_truthy(nth(2, sig)) { xa_parse_fn_cap_spec_in(nth(3, sig), effset) } else { None });
    let fneffdecl = (if cres.is_none() { None } else { nth(1, cres) });
    let need_gen = if al_truthy(isgenfn) {
        isgenfn
    } else {
        if (!fneff.is_none()) {
            true
        } else {
            if (!fneffdecl.is_none()) {
                true
            } else {
                xa_xif_raw_has_param_p((if al_truthy(ret_ok) { cons(rawret, rawptypes) } else { rawptypes }), stypes)
            }
        }
    };
    let mod1 = xa_xif_record_xu(name, head(pu), xa_scan_record_fnmeta(sname, cons(tail(pu), head(pu)), runiq, None, mod_));
    let mod2 = xa_xif_put_extft(name, nth(1, pr), rtype, nth(2, pr), mod1);
    let mod3 = if (sname == name) {
        mod2
    } else {
        xa_xif_put_extft(sname, nth(1, pr), rtype, nth(2, pr), mod2)
    };
    let mod4 = xa_xif_record_gfn(name, rawptypes, rawret, ret_ok, fntps, need_gen, mod3);
    let mod5 = if (sname == name) {
        mod4
    } else {
        xa_xif_record_gfn(sname, rawptypes, rawret, ret_ok, fntps, need_gen, mod4)
    };
    let mod6 = xa_scan_record_fneff(name, fneff, fneffdecl, mod5);
    if (sname == name) {
        mod6
    } else {
        xa_scan_record_fneff(sname, fneff, fneffdecl, mod6)
    }
}

/// Wrapper registering a single `xif-sig` stub without sibling type-alias metas.
pub fn xa_xif_apply_sig(name: Val, stub: Val, mod_: Val) -> Val {
    xa_xif_apply_sig_if(name, stub, None, mod_)
}

/// Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table.
pub fn xa_xif_put_extft(name: Val, ptypes: Val, rtype: Val, hastyp: Val, mod_: Val) -> Val {
    if (al_truthy(hastyp) || (!(rtype == 0))) {
        let tt = xa_cmod_typtbl(mod_);
        let ft = (if tt.is_none() { None } else { head(tt) });
        let st = (if tt.is_none() { None } else { head(tail(tt)) });
        let old = {
            let h = xa_sb_get(" ?extft", st);
            if h.is_none() {
                None
            } else {
                tail(h)
            }
        };
        xa_cmod_set_typtbl(
            mod_,
            vec![ft, xa_sb_put(" ?extft", cons(cons(name, cons(ptypes, rtype)), old), st)]
        )
    } else {
        mod_
    }
}

/// Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
/// `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
pub fn xa_xif_apply_sigs_loop(items: Val, ifm: Val, mod_: Val) -> Val {
    if items.is_none() {
        mod_
    } else {
        let it = head(items);
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")) {
            xa_xif_apply_sigs_loop(tail(items), ifm, xa_xif_apply_sig_if(nth(1, it), nth(3, it), ifm, mod_))
        } else if al_truthy(xa_xif_item_kind_p(it, "xif-ustd")) {
            xa_xif_apply_sigs_loop(tail(items), ifm, xa_scan_pre_mark_user_std(nth(1, it), mod_))
        } else {
            xa_xif_apply_sigs_loop(tail(items), ifm, mod_)
        }
    }
}

/// Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types.
pub fn xa_xif_stub_raw_types(stub: Val) -> Val {
    let ps = (if pairp(tail(tail(stub))) { nth(2, stub) } else { None });
    let sig = xa_split_defun_sig((if pairp(tail(tail(stub))) { tail(tail(tail(stub))) } else { None }));
    let pts = xa_xif_param_raw_types(ps, None);
    if (al_truthy(head(sig)) && (!(stringp(nth(1, sig))))) {
        cons(nth(1, sig), pts)
    } else {
        pts
    }
}

/// Collects the declared raw types of a stub parameter list (non-string annotations only).
pub fn xa_xif_param_raw_types(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else if (pairp(head(ps)) && pairp(tail(head(ps))) && (!(stringp(nth(1, head(ps)))))) {
        xa_xif_param_raw_types(tail(ps), cons(nth(1, head(ps)), acc))
    } else {
        xa_xif_param_raw_types(tail(ps), acc)
    }
}

/// Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
/// whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
pub fn xa_xif_sigs_need_gen_p(items: Val, ifm: Val, stypes: Val) -> Val {
    if items.is_none() {
        None
    } else {
        let it = head(items);
        if al_truthy(xa_xif_item_kind_p(it, "xif-sig")) {
            let stub0 = nth(3, it);
            let stub = if ifm.is_none() {
                stub0
            } else {
                {
                    let ex = xa_expand_type_aliases_if(vec![stub0], ifm);
                    if pairp(ex) {
                        head(ex)
                    } else {
                        stub0
                    }
                }
            };
            let hdr = (if pairp(tail(stub)) { nth(1, stub) } else { None });
            if (pairp(hdr) || al_truthy(xa_xif_raw_has_param_p(xa_xif_stub_raw_types(stub), stypes))) {
                true
            } else {
                xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)
            }
        } else {
            xa_xif_sigs_need_gen_p(tail(items), ifm, stypes)
        }
    }
}

/// Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
/// BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
pub fn xa_xif_pre_mark_gen(items: Val, ifm: Val, mod_: Val) -> Val {
    let tt = xa_cmod_typtbl(mod_);
    let st = (if tt.is_none() { None } else { head(tail(tt)) });
    if ((!st.is_none()) && al_truthy(xa_sb_has_p(" ?has_gen", st))) {
        mod_
    } else if al_truthy(xa_xif_sigs_need_gen_p(items, ifm, st)) {
        xa_scan_pre_mark_gen(mod_)
    } else {
        mod_
    }
}

/// Apply all `xif-sig` items from sibling modules before scanning and type-checking the current XAO unit.
pub fn xa_xif_apply_sigs(items: Val, mod_: Val) -> Val {
    xa_xif_apply_sigs_loop(items, xa_xif_pick_item_metas(items, None), mod_)
}

/// Expand built-in macros (`struct`/`data`/type aliases) against sibling metas, enforce reserved stdlib names on
/// expanded defs (unless compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
pub fn xa_xif_scan_unit(forms: Val, objid: Val, items: Val, ifm: Val, mod_: Val) -> Val {
    let _pchk = xa_check_pure_syntax(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let mforms = (if al_truthy(xa_mod_has_forms_p(forms)) { xa_expand_modules_if(forms, ifm) } else { forms });
    let xforms = xa_expand_macros_seeded(mforms, ifm);
    let _rsv = (if (objid == "std_") { true } else { xa_xao_chk_reserved_defs(xforms) });
    let alias_metas = xa_append_fast(ifm, xa_ta_own_metas(mforms, ifm));
    let __th_1 = mod_;
    let __th_2 = xa_scan_pre_metas(ifm, __th_1);
    let __th_3 = xa_xif_pre_mark_gen(items, alias_metas, __th_2);
    let __th_4 = xa_scan_pre_metas(xforms, __th_3);
    let __th_5 = xa_scan_top_raw(xforms, __th_4);
    xa_xif_apply_sigs_loop(items, alias_metas, __th_5)
}

/// Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing.
pub fn xa_uxd_ws_p(ch: i64) -> bool {
    ((ch == 32) || ((ch == 9) || (ch == 13)))
}

/// Advance an index past leading horizontal whitespace in a daemon manifest line.
pub fn xa_uxd_skip_ws_l(s: String, i: i64, end: i64) -> i64 {
    if (i >= end) {
        i
    } else if al_truthy(xa_uxd_ws_p(al_at(s, i))) {
        xa_uxd_skip_ws_l(s, (i + 1), end)
    } else {
        i
    }
}

/// Trim trailing horizontal whitespace from a daemon manifest line.
pub fn xa_uxd_trim_ws_r(s: String, l0: i64, i: i64) -> i64 {
    if (i <= l0) {
        i
    } else if al_truthy(xa_uxd_ws_p(al_at(s, (i - 1)))) {
        xa_uxd_trim_ws_r(s, l0, (i - 1))
    } else {
        i
    }
}

/// Join a base directory and relative file path for daemon manifest resolution.
pub fn xa_uxd_join_path(dir: String, rel: String) -> String {
    if (dir == ".") {
        rel
    } else if (dir == "/") {
        concat("/", rel)
    } else {
        concat(dir, concat("/", rel))
    }
}

/// Check via `sys-stat` whether a path exists and is a regular non-directory file.
// !caps: !fs-ro
pub fn xa_uxd_regfile_p(p: Val) -> Val {
    let st = sys_stat(p);
    if st.is_none() {
        None
    } else {
        (nth(3, st)).is_none()
    }
}

/// Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files.
// !caps: !fs-ro
pub fn xa_uxd_man_loop(text: Val, pos: Val, n: Val, mdir: Val, acc: Val) -> Val {
    if (pos >= n) {
        cons(true, reverse(acc))
    } else {
        let nl = string_find(text, "\n", pos);
        let raw_end = (if (nl < 0) { n } else { nl });
        let nxt = (if (nl < 0) { n } else { (nl + 1) });
        let l0 = xa_uxd_skip_ws_l(text, pos, raw_end);
        let l1 = xa_uxd_trim_ws_r(text, l0, raw_end);
        if ((l0 >= l1) || (al_at(text, l0) == 35)) {
            xa_uxd_man_loop(text, nxt, n, mdir, acc)
        } else {
            let entry = (&text[l0..l1] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
            let fpath = (if (al_at(entry, 0) == 47) { entry } else { xa_uxd_join_path(mdir, entry) });
            if xa_uxd_regfile_p(fpath).is_none() {
                cons(None, concat("manifest entry not found: ", entry))
            } else {
                let pforms = xa_std_parse_lisp(read_file(fpath));
                xa_uxd_man_loop(text, nxt, n, mdir, xa_rev_prepend(pforms, acc))
            }
        }
    }
}

/// Load and parse all source files listed in a compiler-daemon manifest file.
// !caps: !fs-ro
pub fn xa_uxd_read_manifest(mpath: Val, cwd: Val) -> Val {
    if xa_uxd_regfile_p(mpath).is_none() {
        cons(None, concat("manifest file not found: ", mpath))
    } else {
        let text = read_file(mpath);
        xa_uxd_man_loop(text, 0, text.len(), cwd, None)
    }
}

/// Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed.
pub fn xa_uxd_one_line_loop(s: String, i: i64, n: i64, acc: XaCompStrList) -> String {
    if (i >= n) {
        xa_join_rev(acc)
    } else {
        let c = al_at(s, i);
        let p = if ((c == 10) || (c == 13)) {
            " "
        } else {
            (&s[i..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        };
        xa_uxd_one_line_loop(s, (i + 1), n, cons(p, acc))
    }
}

/// Sanitize an arbitrary message string into a single-line daemon response.
pub fn xa_uxd_one_line(s: String) -> String {
    xa_uxd_one_line_loop(s, 0, s.len(), None)
}

/// Write a bounded-timeout reply to a client Unix socket fd and close it.
// !caps: !net
pub fn xa_uxd_reply_close(cfd: Val, msg: Val) -> Val {
    let _ = unix_write_bounded(cfd, msg, 2000);
    unix_close(cfd)
}

/// Verify a single capability token requested for daemon eval is empty or `none`.
pub fn xa_uxd_eval_cap_safe_p(c: String) -> bool {
    ((c == "") || (c == "none"))
}

/// Verify every comma-separated capability token in a daemon eval request is safe (`none`).
pub fn xa_uxd_eval_caps_list_ok_p(xs: XaCompStrList) -> bool {
    if xs.is_none() {
        true
    } else if al_truthy(xa_uxd_eval_cap_safe_p(head(xs))) {
        xa_uxd_eval_caps_list_ok_p(tail(xs))
    } else {
        None
    }
}

/// Reject any daemon `(eval ...)` request asking for capabilities beyond `none`.
pub fn xa_uxd_eval_caps_ok_p(caps: Val) -> Val {
    if caps.is_none() {
        true
    } else if stringp(caps) {
        if ((caps == "") || (caps == "none")) {
            true
        } else {
            xa_uxd_eval_caps_list_ok_p(xa_split_comma(caps))
        }
    } else {
        None
    }
}

/// Check that a daemon compile request path is a non-empty absolute path starting with `/`.
pub fn xa_uxd_absolute_path_p(path: Val) -> Val {
    (stringp(path) && ((path.len() > 0) && (al_at(path, 0) == 47)))
}

/// Backend a `compile-v2` request selects: its optional 15th element ("elf" or "air-m4b"), "elf" for the 13- and
/// 14-element forms, or nil for any other value.
pub fn xa_uxd_req_backend(req: Val) -> Val {
    let b = xa_nth_safe(14, req);
    if (b.is_none() || (b == "elf")) {
        "elf"
    } else if (b == "air-m4b") {
        "air-m4b"
    } else {
        None
    }
}

/// Validate a 13-, 14- or 15-element `compile-v2` daemon request (compiler binary fingerprint, a backend this daemon
/// serves: `elf` needs the legacy daemon, `legacy-p`) and read/parse its source or manifest.
// !caps: !fs
pub fn xa_uxd_read_compile_req(req: Val, fingerprint: Val, legacy_p: Val) -> Val {
    let rlen = xa_list_len(req);
    let backend = xa_uxd_req_backend(req);
    if (((!(rlen == 13)) && (!(rlen == 14)) && (!(rlen == 15))) || (!(nth(11, req) == fingerprint))) {
        cons(None, "bad compile request or compiler identity mismatch")
    } else if backend.is_none() {
        cons(None, "unsupported compile backend")
    } else if ((backend == "elf") && (!al_truthy(legacy_p))) {
        cons(None, "backend elf unavailable: this daemon serves --backend air-m4b only")
    } else {
        let src_path = nth(1, req);
        let out_path = nth(2, req);
        let is_man = nth(9, req);
        if (xa_uxd_absolute_path_p(src_path).is_none() ||
            xa_uxd_absolute_path_p(out_path).is_none() ||
            (xa_uxd_absolute_path_p(nth(12, req))).is_none()) {
            cons(None, "bad compile paths")
        } else if al_truthy(is_man) {
            xa_uxd_read_manifest(src_path, nth(12, req))
        } else if xa_uxd_regfile_p(src_path).is_none() {
            cons(None, "file not found")
        } else {
            cons(true, xa_std_parse_lisp(read_file(src_path)))
        }
    }
}

/// Compile pre-macro-expanded forms for a daemon `compile-v2` request against the cached runtime prefix and write the ELF output.
// !caps: !fs
pub fn xa_uxd_handle_compile_pre(forms: Val, req: Val, pfx: Val) -> Val {
    let out_path = nth(2, req);
    let caps = nth(3, req);
    let shk = nth(4, req);
    let pure = nth(5, req);
    let o2 = nth(6, req);
    let contracts = nth(7, req);
    let trace_fn = nth(8, req);
    let prof = nth(10, req);
    let tc_raw = xa_nth_safe(13, req);
    let strict_tc = al_eq(tc_raw, sym("strict"));
    let no_tc = ((!al_truthy(strict_tc)) && (!tc_raw.is_none()));
    let cspec = (if caps.is_none() { None } else { xa_parse_caps_spec(caps) });
    let tfn = (if (stringp(trace_fn) && (trace_fn.len() > 0)) { trace_fn } else { None });
    let cflags0 = if (al_truthy(contracts) || (!cspec.is_none()) || (!tfn.is_none())) {
        vec![contracts, cspec, None, tfn]
    } else {
        None
    };
    let cflags = xa_cflags_with_tc(cflags0, no_tc, strict_tc);
    let packed = xa_compile_stream_opts3_pre(forms, pfx, shk, prof, pure, o2, cflags);
    let _ = xa_write_elf_raw(out_path, packed);
    concat("OK ", concat(head(packed).to_string(), "\n"))
}

/// Compile pre-macro-expanded forms for an `air-m4b` daemon request through the portable M4b pipeline (request caps,
/// shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold `alien --backend air-m4b` build) and write the ELF.
// !caps: (!jit !try !fs)
pub fn xa_uxd_handle_compile_air(forms: Val, req: Val) -> Val {
    let caps = nth(3, req);
    let trace_fn = nth(8, req);
    let tfn = (if (stringp(trace_fn) && (trace_fn.len() > 0)) { trace_fn } else { None });
    let tc_raw = xa_nth_safe(13, req);
    let tc_mode = (if al_eq(tc_raw, sym("strict")) { sym("strict") } else { (if (!tc_raw.is_none()) { true } else { None }) });
    let cmod = xa_air_prep_cmod_tc(forms, (if caps.is_none() { "all" } else { caps }), nth(4, req), nth(10, req), nth(5, req), nth(6, req), nth(7, req), tfn, true, tc_mode, true);
    let packed = xa_compile_air_m4b_cmod_elf(cmod, nth(10, req));
    let _ = xa_write_elf_raw(nth(2, req), packed);
    concat("OK ", concat(head(packed).to_string(), "\n"))
}

/// Error payload of a failed `xa-try` (or an error message) as text.
pub fn xa_uxd_err_text(v: Val) -> Val {
    if stringp(v) {
        v
    } else {
        format_sexp(v)
    }
}

/// Single-line `ERR <msg>` daemon reply for an error payload.
pub fn xa_uxd_err_line(v: Val) -> Val {
    concat("ERR ", concat(xa_uxd_one_line(xa_uxd_err_text(v)), "\n"))
}

/// Compile a prepared `air-m4b` request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line.
// !caps: (!jit !try !fs)
pub fn xa_uxd_compile_air_reply(req: Val, forms: Val) -> Val {
    let res = xa_try(
        (|| {
            xa_uxd_handle_compile_air(forms, req)
        })
    );
    if (al_at(res, 0) == sym("ok")) {
        al_at(res, 1)
    } else {
        xa_uxd_err_line(al_at(res, 1))
    }
}

/// Compile a prepared `elf` request against the legacy runtime prefix `pfx` (built under `xa-try` on the first `elf`
/// request), reply, and return the prefix boxed in a list so the daemon keeps it warm for later `elf` requests.
// !caps: (!try !fs !net)
pub fn xa_uxd_compile_elf_reply(cfd: Val, req: Val, forms: Val, pfx: Val) -> Val {
    let pres = if pfx.is_none() {
        xa_try(
            (|| {
                xa_rt_stream_prefix()
            })
        )
    } else {
        vec![sym("ok"), pfx]
    };
    if (!(al_at(pres, 0) == sym("ok"))) {
        let _ = xa_uxd_reply_close(cfd, xa_uxd_err_line(al_at(pres, 1)));
        vec![None]
    } else {
        let p = al_at(pres, 1);
        let res = xa_try(
            (|| {
                xa_uxd_handle_compile_pre(forms, req, p)
            })
        );
        let _ = xa_uxd_reply_close(cfd, (if (al_at(res, 0) == sym("ok")) { al_at(res, 1) } else { xa_uxd_err_line(al_at(res, 1)) }));
        vec![p]
    }
}

/// Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`).
pub fn xa_uxd_eval_parse(req: Val) -> Val {
    let rlen = xa_list_len(req);
    if ((!(rlen == 7)) && (!(rlen == 8))) {
        cons(None, "bad eval request")
    } else {
        let forms_raw = nth(1, req);
        let fn_name = nth(2, req);
        let args_raw = nth(3, req);
        let caps = nth(4, req);
        let mb_raw = nth(5, req);
        let ms_raw = nth(6, req);
        let tc_raw = xa_nth_safe(7, req);
        let tc_mode = (if al_eq(tc_raw, sym("strict")) { sym("strict") } else { (if (!tc_raw.is_none()) { true } else { None }) });
        if stringp(fn_name).is_none() {
            cons(None, "bad eval fn name")
        } else if xa_uxd_eval_caps_ok_p(caps).is_none() {
            cons(None, "eval daemon forbids requested capability")
        } else {
            let max_bytes = if (numberp(mb_raw) && (mb_raw > 0)) {
                (if (mb_raw > 67108864) { 67108864 } else { mb_raw })
            } else {
                1048576
            };
            let max_steps = if (numberp(ms_raw) && (ms_raw > 0)) {
                (if (ms_raw > 10000000) { 10000000 } else { ms_raw })
            } else {
                1000000
            };
            let forms = (if stringp(forms_raw) { xa_std_parse_lisp(forms_raw) } else { forms_raw });
            let args = if stringp(args_raw) {
                if ((args_raw == "") || (args_raw == "()")) {
                    None
                } else {
                    {
                        let ap = xa_std_parse_lisp(args_raw);
                        if ap.is_none() {
                            None
                        } else {
                            head(ap)
                        }
                    }
                }
            } else {
                args_raw
            };
            cons(
                true,
                vec![
                    forms,
                    fn_name,
                    args,
                    (if caps.is_none() { "none" } else { caps }),
                    max_bytes,
                    max_steps,
                    tc_mode
                ]
            )
        }
    }
}

/// Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`.
// !caps: !jit
pub fn xa_uxd_run_eval(line: Val) -> Val {
    let parsed = xa_std_parse_lisp(line);
    if (pairp(head(parsed)).is_none() ||
        al_truthy(tail(parsed)) ||
        (!(al_eq(head(head(parsed)), sym("eval"))))) {
        "ERR bad eval request"
    } else {
        let p = xa_uxd_eval_parse(head(parsed));
        if head(p).is_none() {
            concat("ERR ", tail(p))
        } else {
            let spec = tail(p);
            let res = xa_jit_sandbox(nth(0, spec), nth(1, spec), nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec));
            if (al_at(res, 0) == sym("ok")) {
                concat("OK ", xa_uxd_one_line(format_sexp(al_at(res, 1))))
            } else {
                let value = al_at(res, 1);
                concat("ERR ", xa_uxd_one_line((if stringp(value) { value } else { format_sexp(value) })))
            }
        }
    }
}

/// Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin.
// !caps: (!io !jit)
pub fn xa_uxd_eval_worker() -> Val {
    xa_uxd_run_eval(read_line())
}

/// Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`).
pub fn xa_uxd_eval_tc_mode(line: String) -> Val {
    let pres = xa_std_parse_lisp_try(line);
    if (!(al_eq(al_at(pres, 0), sym("ok")))) {
        None
    } else {
        let parsed = al_at(pres, 1);
        if (pairp(head(parsed)) && tail(parsed).is_none() && al_eq(head(head(parsed)), sym("eval"))) {
            let v = xa_nth_safe(7, head(parsed));
            if al_eq(v, sym("strict")) {
                sym("strict")
            } else if (!v.is_none()) {
                true
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Inspect a raw daemon `(eval ...)` wire line to check whether its optional 8th element requests `--no-typecheck`.
pub fn xa_uxd_eval_no_tc_p(line: String) -> bool {
    al_eq(xa_uxd_eval_tc_mode(line), true)
}

/// Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely.
// !caps: (!exec !net)
pub fn xa_uxd_handle_eval(cfd: Val, line: String) -> Val {
    let tcm = xa_uxd_eval_tc_mode(line);
    let cmd = (if al_eq(tcm, sym("strict")) { "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker" } else { (if (!tcm.is_none()) { "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker" } else { "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker" }) });
    let res = sys_exec(vec!["/bin/sh", "-c", cmd], concat(line, "\n"));
    let out = head(tail(res));
    if ((head(res) == 0) && (out.len() > 0) && (out.len() <= 262144)) {
        xa_uxd_reply_close(cfd, concat(xa_uxd_one_line(out), "\n"))
    } else {
        xa_uxd_reply_close(cfd, "ERR eval worker failed or exceeded a resource limit\n")
    }
}

/// Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try` (`legacy-p`: this
/// daemon also serves `elf`), read its sources and expand user macros: `(t req . forms)` or `(nil . err-msg)`.
// !caps: (!try !fs !jit)
pub fn xa_uxd_prep_compile(line: String, fingerprint: Val, legacy_p: Val) -> Val {
    let pres = xa_std_parse_lisp_try(line);
    if (!(al_eq(al_at(pres, 0), sym("ok")))) {
        cons(None, "parse error")
    } else {
        let parsed = al_at(pres, 1);
        if (!(pairp(head(parsed)) && tail(parsed).is_none() && al_eq(head(head(parsed)), sym("compile-v2")))) {
            cons(None, "bad compile request")
        } else {
            let req = head(parsed);
            let rres = xa_try(
                (|| {
                    xa_uxd_read_compile_req(req, fingerprint, legacy_p)
                })
            );
            if (!(al_at(rres, 0) == sym("ok"))) {
                cons(None, xa_uxd_err_text(al_at(rres, 1)))
            } else if (head(al_at(rres, 1))).is_none() {
                cons(None, tail(al_at(rres, 1)))
            } else {
                let ures = xa_expand_user_macros_try(tail(al_at(rres, 1)));
                if head(ures).is_none() {
                    ures
                } else {
                    cons(true, cons(req, tail(ures)))
                }
            }
        }
    }
}

/// Handle the backend-neutral daemon commands of one request line (`(ping)`, `(identity)`, `(flavor)` (the backend the
/// daemon compiles: "elf" or "air-m4b"), `(eval ...)`, oversized and unknown requests reply and return t; `(quit)`
/// replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
// !caps: (!exec !net)
pub fn xa_uxd_dispatch_control(cfd: Val, line: Val, fingerprint: Val, flavor: Val) -> Val {
    if (line == "(ping)") {
        let _ = xa_uxd_reply_close(cfd, "PONG\n");
        true
    } else if (line == "(identity)") {
        let _ = xa_uxd_reply_close(cfd, concat("PONG ", concat(fingerprint, "\n")));
        true
    } else if (line == "(flavor)") {
        let _ = xa_uxd_reply_close(cfd, concat("FLAVOR ", concat(flavor, "\n")));
        true
    } else if (line == "(quit)") {
        let _ = xa_uxd_reply_close(cfd, "BYE\n");
        None
    } else if (line.len() > 65535) {
        let _ = xa_uxd_reply_close(cfd, "ERR daemon request too large\n");
        true
    } else if al_truthy(string_eq_at(line, 0, "(eval ")) {
        let _ = xa_uxd_handle_eval(cfd, line);
        true
    } else if al_truthy(string_eq_at(line, 0, "(compile-v2 ")) {
        sym("compile")
    } else {
        let _ = xa_uxd_reply_close(cfd, "ERR unknown command\n");
        true
    }
}

/// Route one portable-daemon request: control and eval commands plus `air-m4b` compiles (an `elf` compile is refused,
/// so the client falls back to a cold compile); returns nil after `(quit)`.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_uxd_dispatch_air(cfd: Val, line: Val, fingerprint: Val) -> Val {
    let ctl = xa_uxd_dispatch_control(cfd, line, fingerprint, "air-m4b");
    if (!(al_eq(ctl, sym("compile")))) {
        ctl
    } else {
        let pr = xa_uxd_prep_compile(line, fingerprint, None);
        let _ = xa_uxd_reply_close(cfd, if al_truthy(head(pr)) {
            xa_uxd_compile_air_reply(head(tail(pr)), tail(tail(pr)))
        } else {
            xa_uxd_err_line(tail(pr))
        });
        true
    }
}

/// Route one legacy-daemon request like `xa-uxd-dispatch-air`, also serving `elf` compiles against the lazily built
/// legacy runtime prefix `pfx`; returns nil after `(quit)`, else the (possibly new) prefix boxed in a list.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_uxd_dispatch(cfd: Val, line: Val, pfx: Val, fingerprint: Val) -> Val {
    let ctl = xa_uxd_dispatch_control(cfd, line, fingerprint, "elf");
    if ctl.is_none() {
        None
    } else if (!(al_eq(ctl, sym("compile")))) {
        vec![pfx]
    } else {
        let pr = xa_uxd_prep_compile(line, fingerprint, true);
        if head(pr).is_none() {
            let _ = xa_uxd_reply_close(cfd, xa_uxd_err_line(tail(pr)));
            vec![pfx]
        } else if (xa_uxd_req_backend(head(tail(pr))) == "air-m4b") {
            let _ = xa_uxd_reply_close(cfd, xa_uxd_compile_air_reply(head(tail(pr)), tail(tail(pr))));
            vec![pfx]
        } else {
            xa_uxd_compile_elf_reply(cfd, head(tail(pr)), tail(tail(pr)), pfx)
        }
    }
}

/// Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0.
// !caps: (!net !fs)
pub fn xa_uxd_shutdown(lfd: Val, sock_path: Val) -> Val {
    let _ = unix_close(lfd);
    let _2 = sys_unlink(sock_path);
    0
}

/// Accept loop of the portable warm daemon: serve one bounded request line per connection until `(quit)`.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_uxd_loop_air(lfd: Val, sock_path: Val, fingerprint: Val) -> Val {
    let cfd = unix_accept(lfd);
    if cfd.is_none() {
        xa_uxd_shutdown(lfd, sock_path)
    } else {
        let line = unix_read_line_bounded(cfd, 65535, 2000);
        if (line.is_none() || (line.len() == 0)) {
            let _ = unix_close(cfd);
            xa_uxd_loop_air(lfd, sock_path, fingerprint)
        } else if al_truthy(xa_uxd_dispatch_air(cfd, line, fingerprint)) {
            xa_uxd_loop_air(lfd, sock_path, fingerprint)
        } else {
            xa_uxd_shutdown(lfd, sock_path)
        }
    }
}

/// Accept loop of the legacy warm daemon, threading the lazily built legacy runtime prefix `pfx` between requests.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_uxd_loop(lfd: Val, sock_path: Val, pfx: Val, fingerprint: Val) -> Val {
    let cfd = unix_accept(lfd);
    if cfd.is_none() {
        xa_uxd_shutdown(lfd, sock_path)
    } else {
        let line = unix_read_line_bounded(cfd, 65535, 2000);
        if (line.is_none() || (line.len() == 0)) {
            let _ = unix_close(cfd);
            xa_uxd_loop(lfd, sock_path, pfx, fingerprint)
        } else {
            let st = xa_uxd_dispatch(cfd, line, pfx, fingerprint);
            if st.is_none() {
                xa_uxd_shutdown(lfd, sock_path)
            } else {
                xa_uxd_loop(lfd, sock_path, head(st), fingerprint)
            }
        }
    }
}

/// Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`.
// !caps: !exec
pub fn xa_uxd_self_fingerprint() -> Val {
    let identity = sys_exec(vec!["/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""], "");
    if (!(head(identity) == 0)) {
        panic!("{}", "could not fingerprint running compiler");
    } else {
        let fp = head(tail(identity));
        (&fp[0..(fp.len() - 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
    }
}

/// Portable warm compiler daemon (`alien --backend air-m4b --daemon-start`): listens on `sock-path` and serves
/// `air-m4b` compiles, evals and control requests with zero legacy x86-64 codegen.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_unix_daemon_serve_air(sock_path: Val) -> Val {
    let fingerprint = xa_uxd_self_fingerprint();
    let lfd = unix_listen(sock_path);
    if lfd.is_none() {
        panic!("{}", concat("unix-listen failed: ", sock_path));
    } else {
        xa_uxd_loop_air(lfd, sock_path, fingerprint)
    }
}

/// Legacy warm compiler daemon (`alien --daemon-start`): like `xa-unix-daemon-serve-air`, plus `elf` compiles against
/// the legacy runtime prefix, built on the first `elf` request.
// !caps: (!exec !net !try !fs !jit)
pub fn xa_unix_daemon_serve(sock_path: Val) -> Val {
    let fingerprint = xa_uxd_self_fingerprint();
    let lfd = unix_listen(sock_path);
    if lfd.is_none() {
        panic!("{}", concat("unix-listen failed: ", sock_path));
    } else {
        xa_uxd_loop(lfd, sock_path, None, fingerprint)
    }
}

/// Tail-recursive generic list filter retaining elements satisfying `pred` in original order.
pub fn xa_comp_filter_list<A>(pred: XaCompPred<A>, xs: Vec<A>, acc: Vec<A>) -> Vec<A> {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if al_truthy(pred(x)) {
            xa_comp_filter_list(pred, tail(xs), cons(x, acc))
        } else {
            xa_comp_filter_list(pred, tail(xs), acc)
        }
    }
}

/// Predicate recognizing embedded `xa-std-*` stdlib function names.
pub fn xa_comp_std_funname_p(nm: String) -> bool {
    (
        (nm.len() >= 7) &&
        ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
    )
}

/// Predicate recognizing non-stdlib (user/compiler) function names.
pub fn xa_comp_user_funname_p(nm: String) -> bool {
    (!al_truthy(xa_comp_std_funname_p(nm)))
}

/// Filter module function names to exclude embedded `xa-std-*` stdlib functions for Lean 4 IR export.
pub fn xa_filter_user_funnames(names: XaCompStrList, acc: XaCompStrList) -> XaCompStrList {
    xa_comp_filter_list(xa_comp_user_funname_p, names, acc)
}

/// Filter module function names to keep only embedded `xa-std-*` stdlib functions for Lean 4 IR export.
pub fn xa_filter_std_funnames(names: XaCompStrList, acc: XaCompStrList) -> XaCompStrList {
    xa_comp_filter_list(xa_comp_std_funname_p, names, acc)
}

/// Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed).
pub fn xa_lean_nat(n: Val) -> Val {
    if (numberp(n) && (n >= 0)) {
        n.to_string()
    } else {
        "999"
    }
}

/// Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel).
pub fn xa_lean_int(n: Val) -> Val {
    if numberp(n).is_none() {
        "18446744073709551616"
    } else if (n < 0) {
        xa_cat3("(", n.to_string(), ")")
    } else {
        n.to_string()
    }
}

/// Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed.
pub fn xa_lean_push_invalid(op: Val, acc: Val) -> Val {
    cons(concat(".invalidOp ", xa_lean_nat(op)), acc)
}

/// Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement.
pub fn xa_lean_push_br(op: Val, lbl: Val, nextva: Val, tbl: Val, acc: Val) -> Val {
    let dst = xa_sb_get_val(lbl, tbl);
    if dst.is_none() {
        xa_lean_push_invalid(op, acc)
    } else {
        let rel = (dst - nextva);
        cons(xa_cat4(".branchRel ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)
    }
}

/// Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement.
pub fn xa_lean_push_br8(op: Val, lbl: Val, nextva: Val, tbl: Val, acc: Val) -> Val {
    let dst = xa_sb_get_val(lbl, tbl);
    if dst.is_none() {
        xa_lean_push_invalid(op, acc)
    } else {
        let rel = (dst - nextva);
        cons(xa_cat4(".branchRel8 ", xa_lean_nat(op), " ", xa_lean_int(rel)), acc)
    }
}

/// Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices.
pub fn xa_lean_push_regreg(op: Val, dst: Val, src: Val, acc: Val) -> Val {
    cons(
        xa_cat5(".regReg ", xa_lean_nat(op), " ", xa_lean_nat(dst), concat(" ", xa_lean_nat(src))),
        acc
    )
}

/// Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement.
pub fn xa_lean_push_regmem(op: Val, reg: Val, base: Val, disp: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".regMem ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ");
    cons(xa_cat4(p1, xa_lean_nat(base), " ", xa_lean_int(disp)), acc)
}

/// Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
/// `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
pub fn xa_lean_push_memimm(op: Val, base: Val, disp: Val, imm: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".memImm32 ", xa_lean_nat(op), " ", xa_lean_nat(base), " ");
    cons(xa_cat4(p1, xa_lean_int(disp), " ", xa_lean_int(imm)), acc)
}

/// Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement.
pub fn xa_lean_push_sib(op: Val, reg: Val, base: Val, idx: Val, scale: Val, disp: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".sibOp ", xa_lean_nat(op), " ", xa_lean_nat(reg), " ");
    let p2 = xa_cat5(xa_lean_nat(base), " ", xa_lean_nat(idx), " ", xa_lean_nat(scale));
    cons(xa_cat4(p1, p2, " ", xa_lean_int(disp)), acc)
}

/// Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices.
pub fn xa_lean_push_vex(op: Val, dst: Val, src1: Val, src2: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".vexOp ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(xa_cat4(p1, xa_lean_nat(src1), " ", xa_lean_nat(src2)), acc)
}

/// Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate.
pub fn xa_lean_push_veximm(op: Val, dst: Val, src: Val, imm8: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".vexImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(xa_cat4(p1, xa_lean_nat(src), " ", xa_lean_nat(imm8)), acc)
}

/// Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction.
pub fn xa_lean_push_aluimm(op: Val, dst: Val, imm: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".aluImm32 ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(concat(p1, xa_lean_int(imm)), acc)
}

/// Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction.
pub fn xa_lean_push_shiftimm(op: Val, dst: Val, imm: Val, acc: Val) -> Val {
    let p1 = xa_cat5(".shiftImm ", xa_lean_nat(op), " ", xa_lean_nat(dst), " ");
    cons(concat(p1, xa_lean_int(imm)), acc)
}

/// Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move.
pub fn xa_lean_push_movimm(dst: Val, imm: Val, acc: Val) -> Val {
    cons(xa_cat4(".movImm64 ", xa_lean_nat(dst), " ", xa_lean_int(imm)), acc)
}

/// Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations.
pub fn xa_lean_inst_checks(ins: Val, va: Val, tbl: Val, acc: Val) -> Val {
    let op = head(ins);
    match op {
        0 | 21 | 46 | 48 | 49 | 50 | 51 | 52 | 53 | 54 | 55 | 68 | 75 | 103 | 104 | 105 => {
            acc
        }
        47 => {
            if (!(al_truthy(xa_sb_has_p(nth(1, ins), tbl)))) {
                xa_lean_push_invalid(47, acc)
            } else {
                acc
            }
        }
        1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 78 | 139 | 79 | 80 | 82 | 83 | 84 | 85 | 86 | 87 | 88 | 89 | 90 | 91 | 92 | 93 | 94 | 99 | 100 | 101 | 102 | 116 | 117 | 118 | 119 | 132 | 133 | 152 | 153 | 154 | 156 | 158 | 159 | 160 | 163 => {
            xa_lean_push_regreg(op, nth(1, ins), nth(2, ins), acc)
        }
        2 | 14 | 38 | 81 | 95 | 97 | 106 | 111 | 114 | 121 | 126 | 127 | 134 | 135 => {
            xa_lean_push_regmem(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        3 | 39 | 72 | 73 | 74 | 96 | 98 | 107 | 115 | 122 | 128 | 151 => {
            xa_lean_push_regmem(op, nth(3, ins), nth(1, ins), nth(2, ins), acc)
        }
        4 => {
            xa_lean_push_movimm(nth(1, ins), nth(2, ins), acc)
        }
        142 => {
            xa_lean_push_memimm(142, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        5 => {
            xa_lean_push_br(5, nth(2, ins), (va + 6), tbl, acc)
        }
        6 => {
            xa_lean_push_br8(6, nth(2, ins), (va + 2), tbl, acc)
        }
        7 => {
            xa_lean_push_br(7, nth(1, ins), (va + 5), tbl, acc)
        }
        8 => {
            xa_lean_push_br8(8, nth(1, ins), (va + 2), tbl, acc)
        }
        9 => {
            xa_lean_push_br(9, nth(1, ins), (va + 5), tbl, acc)
        }
        10 | 11 | 12 | 13 | 31 | 32 | 33 | 70 => {
            xa_lean_push_aluimm(op, nth(1, ins), nth(2, ins), acc)
        }
        15 | 16 => {
            let a1 = xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc);
            xa_lean_push_br(op, nth(2, ins), (va + 7), tbl, a1)
        }
        17 => {
            let a1 = xa_lean_push_regreg(17, nth(2, ins), nth(2, ins), acc);
            xa_lean_push_br(17, nth(1, ins), (va + 7), tbl, a1)
        }
        18 | 19 | 57 | 58 | 59 | 60 | 61 | 62 | 63 | 64 | 65 | 66 | 67 => {
            xa_lean_push_regreg(op, nth(1, ins), nth(1, ins), acc)
        }
        20 => {
            xa_lean_push_aluimm(20, 0, nth(1, ins), acc)
        }
        34 | 35 | 36 => {
            xa_lean_push_shiftimm(op, nth(1, ins), nth(2, ins), acc)
        }
        40 => {
            xa_lean_push_sib(40, nth(1, ins), nth(2, ins), nth(3, ins), 0, xa_idx_disp(ins), acc)
        }
        41 => {
            xa_lean_push_sib(41, nth(3, ins), nth(1, ins), nth(2, ins), 0, xa_idx_disp(ins), acc)
        }
        42 => {
            xa_lean_push_sib(42, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
        }
        120 => {
            xa_lean_push_sib(120, nth(1, ins), nth(2, ins), nth(3, ins), 2, xa_idx_disp(ins), acc)
        }
        43 => {
            xa_lean_push_sib(43, nth(3, ins), nth(1, ins), nth(2, ins), 2, xa_idx_disp(ins), acc)
        }
        44 => {
            xa_lean_push_sib(44, nth(1, ins), nth(2, ins), nth(3, ins), 3, xa_idx_disp(ins), acc)
        }
        45 => {
            xa_lean_push_sib(45, nth(3, ins), nth(1, ins), nth(2, ins), 3, xa_idx_disp(ins), acc)
        }
        71 => {
            xa_lean_push_aluimm(71, nth(2, ins), nth(1, ins), acc)
        }
        76 => {
            xa_lean_push_regreg(76, nth(2, ins), nth(3, ins), acc)
        }
        77 => {
            let a1 = xa_lean_push_regreg(77, nth(1, ins), nth(2, ins), acc);
            xa_lean_push_aluimm(77, nth(1, ins), nth(3, ins), a1)
        }
        108 | 109 | 110 | 113 | 123 | 124 | 125 | 129 | 130 | 131 | 161 | 162 => {
            xa_lean_push_vex(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        112 | 155 | 157 => {
            xa_lean_push_veximm(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
        }
        _ => {
            xa_lean_push_invalid(op, acc)
        }
    }
}

/// Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items.
pub fn xa_lean_collect_ir_raw(insts: Val, pos: Val, vbase: Val, tbl: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let sz = xa_inst_size(ins, pos);
        let va = al_wrap((vbase + pos));
        let nacc = xa_lean_inst_checks(ins, va, tbl, acc);
        xa_lean_collect_ir_raw(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)
    }
}

/// Collect Lean 4 `RawEncCheck` items for an IR stream in forward instruction order.
pub fn xa_lean_collect_ir_loop(insts: Val, pos: Val, vbase: Val, tbl: Val, acc: Val) -> Val {
    reverse(xa_lean_collect_ir_raw(insts, pos, vbase, tbl, acc))
}

/// Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime.
pub fn xa_lean_collect_rt_vex_loop(insts: Val, pos: Val, vbase: Val, tbl: Val, acc: Val) -> Val {
    if insts.is_none() {
        acc
    } else {
        let ins = head(insts);
        let sz = xa_inst_size(ins, pos);
        let op = head(ins);
        if (((op >= 106) && (op <= 135)) ||
            (op == 142) ||
            ((op >= 151) && (op <= 163)) ||
            ((op >= 40) && (op <= 45))) {
            let va = al_wrap((vbase + pos));
            let nacc = xa_lean_inst_checks(ins, va, tbl, acc);
            xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, nacc)
        } else {
            xa_lean_collect_rt_vex_loop(tail(insts), al_wrap((pos + sz)), vbase, tbl, acc)
        }
    }
}

/// Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal.
pub fn xa_lean_fmt_items_loop(items: Val, first: Val, acc: Val) -> Val {
    if items.is_none() {
        xa_join_rev(cons("  ]\n", acc))
    } else {
        let pfx = (if al_truthy(first) { "  [ " } else { "  , " });
        xa_lean_fmt_items_loop(tail(items), None, cons(xa_cat3(pfx, head(items), "\n"), acc))
    }
}

/// Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty).
pub fn xa_lean_fmt_checks(items: Val) -> Val {
    if items.is_none() {
        "  []\n"
    } else {
        xa_lean_fmt_items_loop(items, true, None)
    }
}

/// Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`.
pub fn xa_lean_format_live_ir(items: Val) -> Val {
    let hdr = "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n";
    let body = xa_lean_fmt_checks(items);
    let ftr = "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n";
    xa_cat3(hdr, body, ftr)
}

/// Compile forms separating stdlib (`optstd`) and user (`optuser`) IR + `udata` for Lean 4 live-IR verification.
// !caps: (!jit !io !try)
pub fn xa_build_user_ir_for_lean(forms: Val, o2: Val) -> Val {
    let uforms = xa_expand_user_macros(forms);
    let pforms = xa_prep_forms(uforms);
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let cflags = xa_cflags_with_tc(None, no_tc, strict_tc);
    let mod0a = xa_cmod_new();
    let xcmo2 = (if (al_truthy(o2) || (!cflags.is_none())) { vec![o2, None, None, cflags] } else { None });
    let mod0 = xa_cmod_upd(mod0a, _o2, xcmo2);
    let mod1 = xa_scan_top_loop_pre(pforms, mod0);
    let mod1s = xa_shake_mod(xa_check_unique_mod(xa_check_fn_caps_mod(mod1, None)), None);
    let _prety = (if al_truthy(o2) { xa_o2_precheck_types(mod1s) } else { None });
    let mod1t = if al_truthy(o2) {
        nth(0, xa_o2_transform_mod_mres_opts(mod1s, None, (!_prety.is_none())))
    } else {
        mod1s
    };
    let mod1f = xa_infer_fixparams(mod1t);
    let mod1ty = xa_infer_types_mod(mod1f);
    let inltbl = xa_build_inline_tbl_mod(mod1ty, o2);
    let mod1b = xa_cmod_upd(mod1ty, _inline, inltbl);
    let allnames = xa_cmod_xcmfunord(mod1b);
    let unames = xa_filter_user_funnames(allnames, None);
    let snames = (if unames.is_none() { None } else { xa_filter_std_funnames(allnames, None) });
    let cnames = (if unames.is_none() { allnames } else { unames });
    let mods1 = xa_compile_defuns_loop(snames, mod1b);
    let mods2 = xa_compile_lambdas_loop(mods1);
    let mods3 = (if snames.is_none() { mods2 } else { xa_emit_stdlib_hooks_in(mods2) });
    let rawstd = xa_append_fast(reverse(xa_cmod_xcmcode(mods3)), reverse(xa_cmod_xcmcold(mods3)));
    let optstd = xa_peephole_for_mod(rawstd, mods3);
    let modu0 = xa_cmod_upd(mods3, _code, None, _cold, None);
    let mod2 = xa_compile_defuns_loop(cnames, modu0);
    let mod3 = xa_compile_lambdas_loop(mod2);
    let mod3h = (if snames.is_none() { xa_emit_stdlib_hooks_in(mod3) } else { mod3 });
    let mod4 = xa_compile_init_program(mod3h);
    let rawuser = xa_append_fast(reverse(xa_cmod_xcmcode(mod4)), reverse(xa_cmod_xcmcold(mod4)));
    let optuser = xa_peephole_for_mod(rawuser, mod4);
    let udata = xa_build_user_data(mod4);
    vec![optstd, optuser, udata]
}

/// Relax full runtime, stdlib, user code, and data sections to compute exact VAs and emit a Lean 4 verification file.
// !caps: (!jit !io !try)
pub fn xa_dump_ir_lean_core(forms: Val, o2: Val) -> Val {
    let pfx = xa_rt_build_prefix();
    let rtrcode = head(pfx);
    let rtend = nth(1, pfx);
    let rttbl = nth(2, pfx);
    let rtdata = nth(3, pfx);
    let uir = xa_build_user_ir_for_lean(forms, o2);
    let optstd = head(uir);
    let optuser = nth(1, uir);
    let udata = nth(2, uir);
    let srel = xa_relax_code_chunk(optstd, rtend, 4194304, rttbl);
    let stdend = head(srel);
    let tbls = nth(1, srel);
    let urel = xa_relax_code_chunk(optuser, stdend, 4194304, tbls);
    let codeend = head(urel);
    let tbl1 = nth(1, urel);
    let rcode = nth(2, urel);
    let rtnorm = xa_norm_insts(rtdata);
    let unorm = xa_norm_insts(udata);
    let dataoff = xa_page_align(codeend);
    let datavaddr = (4194304 + dataoff);
    let p1rd = xa_pass1_loop(rtnorm, 0, datavaddr, tbl1);
    let rtdsz = head(p1rd);
    let p1ud = xa_pass1_loop(unorm, rtdsz, datavaddr, tail(p1rd));
    let datasz = head(p1ud);
    let tbl2 = tail(p1ud);
    let bsspad = xa_align8_pad(datasz);
    let bssvaddr = ((datavaddr + datasz) + bsspad);
    let fulltbl = xa_lbl_put("xa_bss_base", bssvaddr, tbl2);
    let __th_1 = None;
    let __th_2 = xa_lean_collect_rt_vex_loop(rtrcode, 176, 4194304, fulltbl, __th_1);
    let __th_3 = xa_lean_collect_ir_raw(rcode, stdend, 4194304, fulltbl, __th_2);
    let __th_4 = xa_lean_collect_ir_raw(unorm, rtdsz, datavaddr, fulltbl, __th_3);
    let __th_5 = reverse(__th_4);
    xa_lean_format_live_ir(__th_5)
}

/// Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O1`.
// !caps: (!jit !io !try)
pub fn xa_dump_ir_lean(forms: Val) -> Val {
    xa_dump_ir_lean_core(forms, None)
}

/// Generate a Lean 4 live-IR encoding proof module for forms compiled at `-O2`.
// !caps: (!jit !io !try)
pub fn xa_dump_ir_lean_o2(forms: Val) -> Val {
    xa_dump_ir_lean_core(forms, true)
}

/// Compile forms at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_ir_lean_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_ir_lean_core(forms, None);
    let _ = write_file(out_path, src);
    "OK"
}

/// Compile forms at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_ir_lean_o2_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_ir_lean_core(forms, true);
    let _ = write_file(out_path, src);
    "OK"
}

/// Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions.
pub fn xa_ir_sexp_esc_loop(s: Val, i: Val, start: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        if acc.is_none() {
            xa_cat3("\"", s, "\"")
        } else {
            let tail_2 = if (start < n) {
                cons((&s[start..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */), acc)
            } else {
                acc
            };
            xa_join_rev(cons("\"", tail_2))
        }
    } else {
        let c = al_at(s, i);
        let esc = {
            match c {
                92 => {
                    "\\\\"
                }
                34 => {
                    "\\\""
                }
                10 => {
                    "\\n"
                }
                13 => {
                    "\\r"
                }
                9 => {
                    "\\t"
                }
                _ => {
                    None
                }
            }
        };
        if esc.is_none() {
            xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), start, n, acc)
        } else {
            let a1 = (if acc.is_none() { cons("\"", acc) } else { acc });
            let a2 = if (start < i) {
                cons((&s[start..i] /* approximate: byte-string sub, panics off a UTF-8 boundary */), a1)
            } else {
                a1
            };
            xa_ir_sexp_esc_loop(s, al_wrap((i + 1)), al_wrap((i + 1)), n, cons(esc, a2))
        }
    }
}

/// Serialize a string as a double-quoted escaped S-expression literal.
pub fn xa_ir_sexp_esc(s: Val) -> Val {
    xa_ir_sexp_esc_loop(s, 0, 0, s.len(), None)
}

/// Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text.
pub fn xa_ir_sexp_arg(v: Val) -> Val {
    if numberp(v) {
        v.to_string()
    } else if stringp(v) {
        xa_ir_sexp_esc(v)
    } else if v.is_none() {
        "nil"
    } else if al_eq(v, true) {
        "t"
    } else if symbolp(v) {
        v.to_string()
    } else {
        xa_ir_sexp_esc(v.to_string())
    }
}

/// Format remaining operands of an instruction with 4+ arguments into an S-expression line.
pub fn xa_ir_sexp_args_loop(args: Val, acc: Val) -> Val {
    if args.is_none() {
        xa_join_rev(cons(")\n", acc))
    } else {
        xa_ir_sexp_args_loop(tail(args), cons(xa_ir_sexp_arg(head(args)), cons(" ", acc)))
    }
}

/// Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length).
pub fn xa_ir_sexp_inst(ins: Val) -> Val {
    let op = head(ins);
    if (op == 48) {
        let arg = nth(1, ins);
        let n = (if stringp(arg) { arg.len() } else { (if numberp(arg) { arg } else { 0 }) });
        xa_cat3("(48 ", n.to_string(), ")\n")
    } else {
        let args = tail(ins);
        if args.is_none() {
            xa_cat3("(", op.to_string(), ")\n")
        } else {
            let a0 = xa_ir_sexp_arg(head(args));
            let r1 = tail(args);
            if r1.is_none() {
                xa_cat5("(", op.to_string(), " ", a0, ")\n")
            } else {
                let a1 = xa_ir_sexp_arg(head(r1));
                let r2 = tail(r1);
                if r2.is_none() {
                    xa_cat4(xa_cat4("(", op.to_string(), " ", a0), " ", a1, ")\n")
                } else {
                    let a2 = xa_ir_sexp_arg(head(r2));
                    let r3 = tail(r2);
                    if r3.is_none() {
                        xa_cat4(xa_cat4("(", op.to_string(), " ", a0), xa_cat3(" ", a1, " "), a2, ")\n")
                    } else {
                        xa_ir_sexp_args_loop(args, cons(op.to_string(), cons("(", None)))
                    }
                }
            }
        }
    }
}

/// Serialize a list of IR instructions into an S-expression list body.
pub fn xa_ir_sexp_list_loop(insts: Val, acc: Val) -> Val {
    if insts.is_none() {
        xa_join_rev(cons(")", acc))
    } else {
        xa_ir_sexp_list_loop(tail(insts), cons(xa_ir_sexp_inst(head(insts)), acc))
    }
}

/// Serialize an IR instruction sequence as a parenthesized S-expression list.
pub fn xa_ir_sexp_list(insts: Val) -> Val {
    if insts.is_none() {
        "()"
    } else {
        xa_ir_sexp_list_loop(insts, cons("(\n", None))
    }
}

/// Build `(xa-ir-dump <o2?> <std-ir> <user-ir>)` S-expression text for differential and encoder tooling.
// !caps: (!jit !io !try)
pub fn xa_dump_ir_sexp_core(forms: Val, o2: Val) -> Val {
    let uir = xa_build_user_ir_for_lean(forms, o2);
    let optstd = xa_norm_insts(head(uir));
    let optuser = xa_norm_insts(nth(1, uir));
    let flag = (if al_truthy(o2) { "t" } else { "nil" });
    let sstd = xa_ir_sexp_list(optstd);
    let susr = xa_ir_sexp_list(optuser);
    xa_cat5(xa_cat3("(xa-ir-dump ", flag, "\n"), sstd, "\n", susr, ")\n")
}

/// Dump `-O1` compiled IR as S-expressions to `out-path`.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_ir_sexp_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_ir_sexp_core(forms, None);
    let _ = write_file(out_path, src);
    "OK"
}

/// Dump `-O2` compiled IR as S-expressions to `out-path`.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_ir_sexp_o2_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_ir_sexp_core(forms, true);
    let _ = write_file(out_path, src);
    "OK"
}

/// Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests).
pub fn xa_assemble_raw_ir_elf(codeinsts: Val) -> Val {
    xa_emit_elf_packed(codeinsts, None, 0)
}

/// Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`.
// !caps: !fs-rw
pub fn xa_emit_raw_ir_gas_to(codeinsts: Val, out_path: Val) -> Val {
    let txt = xa_emit_gas(codeinsts, None, 0);
    let _ = write_file(out_path, txt);
    "OK"
}

/// Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word).
pub fn xa_enc_chunk_len(ch: Val) -> Val {
    if stringp(ch) {
        ch.len()
    } else if (ch < 0) {
        (0 - ch)
    } else {
        (ch >> 56)
    }
}

/// Sum the encoded byte lengths of all chunks produced for a single IR instruction.
pub fn xa_enc_chunks_len(chs: Val, acc: Val) -> Val {
    if chs.is_none() {
        acc
    } else {
        xa_enc_chunks_len(tail(chs), (acc + xa_enc_chunk_len(head(chs))))
    }
}

/// Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`.
pub fn xa_check_enc_sizes_loop(insts: Val, pos: Val, codeend: Val, tbl: Val, idx: Val) -> Val {
    if insts.is_none() {
        if (!(pos == codeend)) {
            panic!("{}", xa_cat4("enc-size total mismatch: pos=", pos.to_string(), " codeend=", codeend.to_string()));
        } else {
            concat("OK:", idx.to_string())
        }
    } else {
        let ins = head(insts);
        let sz = xa_inst_size(ins, pos);
        let va = (4194304 + pos);
        let chs = xa_enc_inst_raw(ins, va, tbl, None);
        let actual = xa_enc_chunks_len(chs, 0);
        if (!(actual == sz)) {
            panic!("{}", xa_cat5(
    xa_cat4("enc-size mismatch at idx=", idx.to_string(), " op=", head(ins).to_string()),
    " expected=",
    sz.to_string(),
    " actual=",
    actual.to_string()
));
        } else {
            xa_check_enc_sizes_loop(tail(insts), (pos + sz), codeend, tbl, (idx + 1))
        }
    }
}

/// Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence.
pub fn xa_check_enc_sizes(codeinsts: Val) -> Val {
    let ninsts = xa_norm_insts(codeinsts);
    let rel = xa_relax_code_chunk(ninsts, 176, 4194304, None);
    let codeend = head(rel);
    let tbl1 = nth(1, rel);
    let rcode = nth(2, rel);
    xa_check_enc_sizes_loop(rcode, 176, codeend, tbl1, 0)
}

/// Check whether an S-expression form is a `(defmacro ...)` definition.
pub fn xa_umac_form_is_defmacro_p(f: Val) -> Val {
    (pairp(f) && (symbolp(head(f)) && (string_downcase(head(f).to_string()) == "defmacro")))
}

/// Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition.
pub fn xa_umac_has_defmacro_loop(stk: Val) -> Val {
    if pairp(stk).is_none() {
        None
    } else {
        let f = head(stk);
        let rem = tail(stk);
        if al_truthy(xa_umac_form_is_defmacro_p(f)) {
            true
        } else if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            pairp(tail(tail(f)))) {
            xa_umac_has_defmacro_loop(xa_mod_push_any(tail(tail(f)), rem))
        } else {
            xa_umac_has_defmacro_loop(rem)
        }
    }
}

/// Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion.
pub fn xa_umac_has_defmacro_p(forms: Val) -> Val {
    xa_umac_has_defmacro_loop(forms)
}

/// Push all elements of a vector literal onto a symbol-scanning worklist.
pub fn xa_umac_push_vec(v: Val, i: Val, n: Val, stk: Val) -> Val {
    if (i >= n) {
        stk
    } else {
        xa_umac_push_vec(v, (i + 1), n, cons(al_at(v, i), stk))
    }
}

/// Check whether a symbol name begins with the expander's reserved `__xam_` prefix.
pub fn xa_umac_xam_pfx_p(s: Val) -> Val {
    (
        (s.len() >= 6) &&
        (
            (al_at(s, 0) == 95) &&
            (
                (al_at(s, 1) == 95) &&
                ((&string_downcase(s)[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")
            )
        )
    )
}

/// Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter.
pub fn xa_umac_xam_pre_digits_p(low: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let c = al_at(low, i);
        if (c == 95) {
            ((i > 7) && ((i + 1) < n))
        } else if ((c >= 48) && (c <= 57)) {
            xa_umac_xam_pre_digits_p(low, (i + 1), n)
        } else {
            None
        }
    }
}

/// Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol.
pub fn xa_umac_xam_pre_p(s: Val) -> Val {
    let low = string_downcase(s);
    let n = low.len();
    if (n >= 10) {
        if ((&low[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_p") {
            xa_umac_xam_pre_digits_p(low, 7, n)
        } else {
            None
        }
    } else {
        None
    }
}

/// Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders).
pub fn xa_umac_xam_bad_p(s: Val, allow_pre: Val) -> Val {
    if al_truthy(xa_umac_xam_pfx_p(s)) {
        (allow_pre.is_none() || xa_umac_xam_pre_p(s).is_none())
    } else {
        None
    }
}

/// Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol.
pub fn xa_umac_chk_no_xam_in(stk: Val, allow_pre: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            if al_truthy(xa_umac_xam_bad_p(e.to_string(), allow_pre)) {
                panic!("{}", concat("Forbidden internal macro symbol in user code: ", e.to_string()));
            } else {
                xa_umac_chk_no_xam_in(rem, allow_pre)
            }
        } else if pairp(e) {
            xa_umac_chk_no_xam_in(cons(head(e), cons(tail(e), rem)), allow_pre)
        } else if vecp(e) {
            xa_umac_chk_no_xam_in(xa_umac_push_vec(e, 0, e.len(), rem), allow_pre)
        } else {
            xa_umac_chk_no_xam_in(rem, allow_pre)
        }
    }
}

/// Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting.
pub fn xa_umac_chk_no_xam_pre_only(stk: Val) -> Val {
    if stk.is_none() {
        true
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            if al_truthy(xa_umac_xam_pre_p(e.to_string())) {
                panic!("{}", concat("Forbidden internal macro symbol in user code: ", e.to_string()));
            } else {
                xa_umac_chk_no_xam_pre_only(rem)
            }
        } else if pairp(e) {
            xa_umac_chk_no_xam_pre_only(cons(head(e), cons(tail(e), rem)))
        } else if vecp(e) {
            xa_umac_chk_no_xam_pre_only(xa_umac_push_vec(e, 0, e.len(), rem))
        } else {
            xa_umac_chk_no_xam_pre_only(rem)
        }
    }
}

/// Reject every `__xam_*` symbol anywhere in user source before macro expansion.
pub fn xa_umac_chk_no_xam_loop(stk: Val) -> Val {
    xa_umac_chk_no_xam_in(stk, None)
}

/// Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`).
pub fn xa_umac_cap_atom_p(x: Val) -> Val {
    (symbolp(x) && ((x.to_string().len() > 1) && (al_at(x.to_string(), 0) == 33)))
}

/// Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header.
pub fn xa_umac_cap_spec_p(x: Val) -> Val {
    al_or(xa_umac_cap_atom_p(x), || (if pairp(x) { xa_umac_cap_atom_p(head(x)) } else { None }))
}

/// Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine.
pub fn xa_umac_reserved_p(hn: Val) -> Val {
    (
        (hn == "nil") ||
        (
            (hn == "t") ||
            (
                (hn == "quote") ||
                (
                    (hn == "quasiquote") ||
                    (
                        (hn == "unquote") ||
                        (
                            (hn == "unquote-splicing") ||
                            (
                                (hn == "if") ||
                                (
                                    (hn == "cond") ||
                                    (
                                        (hn == "case") ||
                                        (
                                            (hn == "match") ||
                                            (
                                                (hn == "recv-match") ||
                                                (
                                                    (hn == "let") ||
                                                    (
                                                        (hn == "let*") ||
                                                        (
                                                            (hn == "par-let") ||
                                                            (
                                                                (hn == "mv-let") ||
                                                                (
                                                                    (hn == "bind") ||
                                                                    (
                                                                        (hn == "lambda") ||
                                                                        (
                                                                            (hn == "progn") ||
                                                                            (
                                                                                (hn == "and") ||
                                                                                (
                                                                                    (hn == "or") ||
                                                                                    (
                                                                                        (hn == "def") ||
                                                                                        (
                                                                                            (hn == "defun") ||
                                                                                            (
                                                                                                (hn == "def-") ||
                                                                                                (
                                                                                                    (hn == "defun-local") ||
                                                                                                    (
                                                                                                        (hn == "defmacro") ||
                                                                                                        (
                                                                                                            (hn == "struct") ||
                                                                                                            (
                                                                                                                (hn == "defstruct") ||
                                                                                                                (
                                                                                                                    (hn == "data") ||
                                                                                                                    (
                                                                                                                        (hn == "type") ||
                                                                                                                        (
                                                                                                                            (hn == "module") ||
                                                                                                                            (
                                                                                                                                (hn == "import") ||
                                                                                                                                (
                                                                                                                                    (hn == "export") ||
                                                                                                                                    (
                                                                                                                                        (hn == "law") ||
                                                                                                                                        (
                                                                                                                                            (hn == "bidi-law") ||
                                                                                                                                            (
                                                                                                                                                (hn == "verify-theorem") ||
                                                                                                                                                (
                                                                                                                                                    (hn == "requires") ||
                                                                                                                                                    (
                                                                                                                                                        (hn == "ensures") ||
                                                                                                                                                        (
                                                                                                                                                            (hn == "decreases") ||
                                                                                                                                                            (
                                                                                                                                                                (hn == "setq") ||
                                                                                                                                                                (
                                                                                                                                                                    (hn == "defvar") ||
                                                                                                                                                                    (
                                                                                                                                                                        (hn == "while") ||
                                                                                                                                                                        (
                                                                                                                                                                            (hn == "with-arena") ||
                                                                                                                                                                            (
                                                                                                                                                                                (hn == "catch-return") ||
                                                                                                                                                                                (
                                                                                                                                                                                    (hn == "return-val") ||
                                                                                                                                                                                    (
                                                                                                                                                                                        (hn == "values") ||
                                                                                                                                                                                        (
                                                                                                                                                                                            (hn == "future") ||
                                                                                                                                                                                            (
                                                                                                                                                                                                (hn == "map") ||
                                                                                                                                                                                                (
                                                                                                                                                                                                    (hn == "->>") ||
                                                                                                                                                                                                    (
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (hn.len() >= 5) &&
                                                                                                                                                                                                            ((&hn[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xa_")
                                                                                                                                                                                                        ) ||
                                                                                                                                                                                                        (
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (hn.len() >= 6) &&
                                                                                                                                                                                                                ((&hn[0..6] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__xam_")
                                                                                                                                                                                                            ) ||
                                                                                                                                                                                                            (
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (hn.len() >= 7) &&
                                                                                                                                                                                                                    ((&hn[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")
                                                                                                                                                                                                                ) ||
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    (hn.len() >= 8) &&
                                                                                                                                                                                                                    ((&hn[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-")
                                                                                                                                                                                                                )
                                                                                                                                                                                                            )
                                                                                                                                                                                                        )
                                                                                                                                                                                                    )
                                                                                                                                                                                                )
                                                                                                                                                                                            )
                                                                                                                                                                                        )
                                                                                                                                                                                    )
                                                                                                                                                                                )
                                                                                                                                                                            )
                                                                                                                                                                        )
                                                                                                                                                                    )
                                                                                                                                                                )
                                                                                                                                                            )
                                                                                                                                                        )
                                                                                                                                                    )
                                                                                                                                                )
                                                                                                                                            )
                                                                                                                                        )
                                                                                                                                    )
                                                                                                                                )
                                                                                                                            )
                                                                                                                        )
                                                                                                                    )
                                                                                                                )
                                                                                                            )
                                                                                                        )
                                                                                                    )
                                                                                                )
                                                                                            )
                                                                                        )
                                                                                    )
                                                                                )
                                                                            )
                                                                        )
                                                                    )
                                                                )
                                                            )
                                                        )
                                                    )
                                                )
                                            )
                                        )
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )
}

/// Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names.
pub fn xa_umac_parse_params_loop(ps: Val, seen: Val, fixed: Val, mname: Val) -> Val {
    if ps.is_none() {
        cons(reverse(fixed), None)
    } else if symbolp(ps) {
        let pn = string_downcase(ps.to_string());
        if ((pn == "nil") ||
            (pn == "t") ||
            (pn == "&rest") ||
            al_truthy(xa_umac_xam_pfx_p(pn)) ||
            al_truthy(xa_chk_bad_bind_p(pn, None))) {
            panic!("{}", concat("Invalid defmacro rest parameter in ", mname));
        } else if (!(xa_avl_get(pn, seen)).is_none()) {
            panic!("{}", concat("Duplicate defmacro parameter ", concat(pn, concat(" in ", mname))));
        } else {
            cons(reverse(fixed), ps)
        }
    } else if pairp(ps) {
        let p = head(ps);
        let tl = tail(ps);
        if (symbolp(p).is_none() || p.is_none() || al_eq(p, true)) {
            panic!("{}", concat("Invalid defmacro parameter in ", mname));
        } else {
            let pn = string_downcase(p.to_string());
            if (pn == "&rest") {
                if (pairp(tl).is_none() ||
                    (!tail(tl).is_none()) ||
                    symbolp(head(tl)).is_none() ||
                    head(tl).is_none() ||
                    al_eq(head(tl), true)) {
                    panic!("{}", concat("Malformed &rest parameter in defmacro ", mname));
                } else {
                    let rn = string_downcase(head(tl).to_string());
                    if ((rn == "&rest") || al_truthy(xa_umac_xam_pfx_p(rn)) || al_truthy(xa_chk_bad_bind_p(rn, None))) {
                        panic!("{}", concat("Invalid &rest parameter name in defmacro ", mname));
                    } else if (!(xa_avl_get(rn, seen)).is_none()) {
                        panic!("{}", concat("Duplicate defmacro parameter ", concat(rn, concat(" in ", mname))));
                    } else {
                        cons(reverse(fixed), head(tl))
                    }
                }
            } else if (al_truthy(xa_umac_xam_pfx_p(pn)) || al_truthy(xa_chk_bad_bind_p(pn, None))) {
                panic!("{}", concat("Invalid defmacro parameter ", concat(pn, concat(" in ", mname))));
            } else if (!(xa_avl_get(pn, seen)).is_none()) {
                panic!("{}", concat("Duplicate defmacro parameter ", concat(pn, concat(" in ", mname))));
            } else {
                xa_umac_parse_params_loop(tl, xa_avl_put(pn, true, seen), cons(p, fixed), mname)
            }
        }
    } else {
        panic!("{}", concat("Malformed parameter list in defmacro ", mname));
    }
}

/// Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem.
pub fn xa_umac_gs_prefix(s: Val) -> Val {
    if symbolp(s).is_none() {
        None
    } else {
        let st = s.to_string();
        let n = st.len();
        if ((n >= 2) && (al_at(st, (n - 1)) == 35)) {
            (&st[0..(n - 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    }
}

/// CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`.
pub fn xa_umac_rw_gs_eval(expr: Val, qqmode: Val, depth: Val, kstk: Val) -> Val {
    if pairp(expr).is_none() {
        if (al_truthy(qqmode) && (depth == 0)) {
            let pfx = xa_umac_gs_prefix(expr);
            if pfx.is_none() {
                xa_umac_rw_gs_cont(expr, kstk)
            } else {
                xa_umac_rw_gs_cont(vec![sym("unquote"), vec![sym("__xam_mg"), sym("__xam_mid"), pfx]], kstk)
            }
        } else {
            xa_umac_rw_gs_cont(expr, kstk)
        }
    } else if al_truthy(qqmode) {
        let hd = head(expr);
        let tl = tail(expr);
        if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "unquote") ||
                (string_downcase(hd.to_string()) == "unquote-splicing")) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                xa_umac_rw_gs_eval(head(tl), None, 0, cons(vec![(if (string_downcase(hd.to_string()) == "unquote-splicing") { 3 } else { 2 }), hd], kstk))
            } else {
                xa_umac_rw_gs_eval(head(tl), true, (depth - 1), cons(vec![2, hd], kstk))
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xa_umac_rw_gs_eval(head(tl), true, (depth + 1), cons(vec![2, hd], kstk))
        } else {
            xa_umac_rw_gs_eval(hd, true, depth, cons(vec![0, tl, true, depth], kstk))
        }
    } else {
        let hd = head(expr);
        let tl = tail(expr);
        if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "quote") ||
                (string_downcase(hd.to_string()) == "__xa_vec_lit"))) {
            xa_umac_rw_gs_cont(expr, kstk)
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xa_umac_rw_gs_eval(head(tl), true, 0, cons(vec![2, hd], kstk))
        } else {
            xa_umac_rw_gs_eval(hd, None, 0, cons(vec![0, tl, None, 0], kstk))
        }
    }
}

/// Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter.
pub fn xa_umac_rw_gs_cont(val: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let kind = head(fr);
        if (kind == 0) {
            xa_umac_rw_gs_eval(nth(1, fr), nth(2, fr), nth(3, fr), cons(vec![1, val], rem))
        } else if (kind == 1) {
            xa_umac_rw_gs_cont(cons(nth(1, fr), val), rem)
        } else if (kind == 3) {
            xa_umac_rw_gs_cont(vec![nth(1, fr), vec![sym("__xam_spl"), val]], rem)
        } else {
            xa_umac_rw_gs_cont(vec![nth(1, fr), val], rem)
        }
    }
}

/// Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch).
pub fn xa_umac_parse_mg_id_loop(s: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        -1
    } else {
        let c = al_at(s, i);
        if (c == 95) {
            if (i > 5) {
                acc
            } else {
                -1
            }
        } else if ((c >= 48) && (c <= 57)) {
            xa_umac_parse_mg_id_loop(s, (i + 1), n, ((acc * 10) + (c - 48)))
        } else {
            -1
        }
    }
}

/// Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide.
pub fn xa_umac_max_mg_loop(stk: Val, best: Val) -> Val {
    if stk.is_none() {
        best
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let raw = x.to_string();
            let n = raw.len();
            if ((n > 6) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95)) {
                let s = string_downcase(raw);
                if ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_") {
                    let v = xa_umac_parse_mg_id_loop(s, 5, n, 0);
                    xa_umac_max_mg_loop(rem, (if (v > best) { v } else { best }))
                } else {
                    xa_umac_max_mg_loop(rem, best)
                }
            } else {
                xa_umac_max_mg_loop(rem, best)
            }
        } else if pairp(x) {
            xa_umac_max_mg_loop(cons(head(x), cons(tail(x), rem)), best)
        } else if vecp(x) {
            xa_umac_max_mg_loop(xa_umac_push_vec(x, 0, x.len(), rem), best)
        } else {
            xa_umac_max_mg_loop(rem, best)
        }
    }
}

/// Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions.
pub fn xa_umac_mg_uniq_loop(stk: Val, seen: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let raw = x.to_string();
            let n = raw.len();
            if ((n > 6) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95)) {
                let s = string_downcase(raw);
                let v = if ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_") {
                    xa_umac_parse_mg_id_loop(s, 5, n, 0)
                } else {
                    -1
                };
                if ((v >= 0) && (xa_sb_has_p(s, seen)).is_none()) {
                    xa_umac_mg_uniq_loop(rem, xa_avl_put(s, true, seen), cons(s, acc))
                } else {
                    xa_umac_mg_uniq_loop(rem, seen, acc)
                }
            } else {
                xa_umac_mg_uniq_loop(rem, seen, acc)
            }
        } else if pairp(x) {
            xa_umac_mg_uniq_loop(cons(head(x), cons(tail(x), rem)), seen, acc)
        } else if vecp(x) {
            xa_umac_mg_uniq_loop(xa_umac_push_vec(x, 0, x.len(), rem), seen, acc)
        } else {
            xa_umac_mg_uniq_loop(rem, seen, acc)
        }
    }
}

/// Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches.
pub fn xa_umac_list_to_avl(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        acc
    } else {
        xa_umac_list_to_avl(tail(xs), xa_avl_put(head(xs), true, acc))
    }
}

/// Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them.
pub fn xa_umac_mg_ids_loop(stk: Val, acc: Val) -> Val {
    if stk.is_none() {
        acc
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if symbolp(x) {
            let raw = x.to_string();
            let n = raw.len();
            if ((n > 6) && (al_at(raw, 0) == 95) && (al_at(raw, 1) == 95)) {
                let s = string_downcase(raw);
                let v = if ((&s[0..5] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__mg_") {
                    xa_umac_parse_mg_id_loop(s, 5, n, 0)
                } else {
                    -1
                };
                xa_umac_mg_ids_loop(rem, (if (v >= 0) { cons(s, acc) } else { acc }))
            } else {
                xa_umac_mg_ids_loop(rem, acc)
            }
        } else if pairp(x) {
            xa_umac_mg_ids_loop(cons(head(x), cons(tail(x), rem)), acc)
        } else if vecp(x) {
            xa_umac_mg_ids_loop(xa_umac_push_vec(x, 0, x.len(), rem), acc)
        } else {
            xa_umac_mg_ids_loop(rem, acc)
        }
    }
}

/// Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form.
pub fn xa_umac_add_struct_ops(sname: Val, fields: Val, f: Val, hmap: Val) -> Val {
    if fields.is_none() {
        hmap
    } else {
        let fl = head(fields);
        let fn_ = string_downcase((if pairp(fl) { head(fl) } else { fl }).to_string());
        let __th_1 = hmap;
        let __th_2 = xa_avl_put(concat(sname, concat("-", fn_)), f, __th_1);
        let __th_3 = xa_avl_put(concat(sname, concat("-with-", fn_)), f, __th_2);
        xa_umac_add_struct_ops(sname, tail(fields), f, __th_3)
    }
}

/// Index generated ADT constructor variant names back to their defining `data` form.
pub fn xa_umac_add_data_ops(vars: Val, f: Val, hmap: Val) -> Val {
    if vars.is_none() {
        hmap
    } else {
        let v = head(vars);
        let vn = string_downcase((if pairp(v) { head(v) } else { v }).to_string());
        let h1 = xa_avl_put(vn, f, hmap);
        xa_umac_add_data_ops(tail(vars), f, h1)
    }
}

/// Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers.
pub fn xa_umac_index_helpers_in(forms: Val, vmap: Val, tmap: Val, allow_pre: Val) -> Val {
    if forms.is_none() {
        cons(vmap, tmap)
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xa_proper_list_p(f)) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (xa_list_len(f) >= 4) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let nm = string_downcase((xa_def_hdr_name(nth(1, f))).to_string());
                if (al_truthy(nth(2, sig)) || al_truthy(xa_umac_xam_bad_p(nm, allow_pre))) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    xa_umac_index_helpers_in(tail(forms), xa_avl_put(nm, f, vmap), tmap, allow_pre)
                }
            } else if ((hn == "type") &&
                (xa_list_len(f) == 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                let tn = nth(0, hinfo);
                if al_truthy(xa_umac_xam_bad_p(tn, allow_pre)) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    xa_umac_index_helpers_in(tail(forms), vmap, xa_avl_put(tn, f, tmap), allow_pre)
                }
            } else if (((hn == "struct") || (hn == "defstruct")) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sn = nth(0, hinfo);
                if al_truthy(xa_umac_xam_bad_p(sn, allow_pre)) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                    let fields = xa_mac_struct_fields_in_with(f, None, tpset);
                    let v1 = xa_avl_put(concat("make-", sn), f, xa_avl_put(concat(sn, "-p"), f, vmap));
                    let v2 = xa_umac_add_struct_ops(sn, fields, f, v1);
                    let t1 = xa_avl_put(sn, f, tmap);
                    xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
                }
            } else if ((hn == "data") &&
                (xa_list_len(f) >= 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tn = nth(0, hinfo);
                if al_truthy(xa_umac_xam_bad_p(tn, allow_pre)) {
                    xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
                } else {
                    let v1 = xa_avl_put(concat(tn, "-p"), f, vmap);
                    let v2 = xa_umac_add_data_ops(tail(tail(f)), f, v1);
                    let t1 = xa_avl_put(tn, f, tmap);
                    xa_umac_index_helpers_in(tail(forms), v2, t1, allow_pre)
                }
            } else {
                xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
            }
        } else {
            xa_umac_index_helpers_in(tail(forms), vmap, tmap, allow_pre)
        }
    }
}

/// Wrapper around `xa-umac-index-helpers-in` disallowing `__xam_p*` placeholder names.
pub fn xa_umac_index_helpers(forms: Val, vmap: Val) -> Val {
    xa_umac_index_helpers_in(forms, vmap, None, None)
}

/// Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis.
pub fn xa_umac_bind_one_avl(p: Val, lex: Val) -> Val {
    let s = (if pairp(p) { head(p) } else { p });
    if (symbolp(s) && (!s.is_none())) {
        let sn = string_downcase(s.to_string());
        if (sn == "&rest") {
            lex
        } else {
            xa_avl_put(sn, true, lex)
        }
    } else {
        lex
    }
}

/// Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set.
pub fn xa_umac_bind_ps_avl(ps: Val, lex: Val) -> Val {
    if ps.is_none() {
        lex
    } else if pairp(ps) {
        xa_umac_bind_ps_avl(tail(ps), xa_umac_bind_one_avl(head(ps), lex))
    } else {
        xa_umac_bind_one_avl(ps, lex)
    }
}

/// Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
/// a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
pub fn xa_umac_pat_lex_avl(stk: Val, lex: Val) -> Val {
    if stk.is_none() {
        lex
    } else {
        let p = head(stk);
        let rem = tail(stk);
        if (p.is_none() || al_eq(p, true) || numberp(p) || stringp(p)) {
            xa_umac_pat_lex_avl(rem, lex)
        } else if symbolp(p) {
            let sn = string_downcase(p.to_string());
            if (sn == "_") {
                xa_umac_pat_lex_avl(rem, lex)
            } else {
                xa_umac_pat_lex_avl(rem, xa_avl_put(sn, true, lex))
            }
        } else if pairp(p) {
            if (symbolp(head(p)) &&
                ((string_downcase(head(p).to_string()) == "quote") ||
                    (string_downcase(head(p).to_string()) == "__xa_vec_lit"))) {
                xa_umac_pat_lex_avl(rem, lex)
            } else {
                xa_umac_pat_lex_avl(xa_mod_push_any(tail(p), rem), lex)
            }
        } else {
            xa_umac_pat_lex_avl(rem, lex)
        }
    }
}

/// Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
/// `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
pub fn xa_umac_clause_pat_lex_avl(pat: Val, lex: Val) -> Val {
    if (symbolp(pat) && (!pat.is_none()) && (string_downcase(pat.to_string()) == "else")) {
        lex
    } else {
        xa_umac_pat_lex_avl(vec![pat], lex)
    }
}

/// Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist.
pub fn xa_umac_push_lex_list(xs: Val, lex: Val, stk: Val) -> Val {
    if xs.is_none() {
        stk
    } else if pairp(xs) {
        xa_umac_push_lex_list(tail(xs), lex, cons(cons(head(xs), lex), stk))
    } else {
        cons(cons(xs, lex), stk)
    }
}

/// Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions.
pub fn xa_umac_push_qq_unq(stk: Val, lex: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let d = tail(it);
        if pairp(e).is_none() {
            xa_umac_push_qq_unq(rem, lex, out)
        } else {
            let hd = head(e);
            let tl = tail(e);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "unquote") ||
                    (string_downcase(hd.to_string()) == "unquote-splicing")) &&
                pairp(tl) &&
                tail(tl).is_none()) {
                if (d == 0) {
                    xa_umac_push_qq_unq(rem, lex, cons(cons(head(tl), lex), out))
                } else {
                    xa_umac_push_qq_unq(cons(cons(head(tl), (d - 1)), rem), lex, out)
                }
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tl) &&
                tail(tl).is_none()) {
                xa_umac_push_qq_unq(cons(cons(head(tl), (d + 1)), rem), lex, out)
            } else {
                xa_umac_push_qq_unq(cons(cons(hd, d), cons(cons(tl, d), rem)), lex, out)
            }
        }
    }
}

/// Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set.
pub fn xa_umac_scan_let_bnds(bnds: Val, lex: Val, blex: Val, is_st: Val, stk: Val) -> Val {
    if pairp(bnds).is_none() {
        cons(stk, blex)
    } else {
        let b = head(bnds);
        if (pairp(b) && pairp(tail(b)) && tail(tail(b)).is_none()) {
            let s1 = cons(cons(nth(1, b), (if al_truthy(is_st) { blex } else { lex })), stk);
            let nb = xa_umac_bind_one_avl(head(b), blex);
            xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, s1)
        } else {
            let nb = (if pairp(b) { xa_umac_bind_one_avl(head(b), blex) } else { xa_umac_bind_one_avl(b, blex) });
            xa_umac_scan_let_bnds(tail(bnds), lex, nb, is_st, stk)
        }
    }
}

/// Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning.
pub fn xa_umac_scan_case_cls(cls: Val, lex: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_umac_scan_case_cls(tail(cls), lex, xa_umac_push_lex_list(tail(cl), lex, stk))
        } else {
            xa_umac_scan_case_cls(tail(cls), lex, stk)
        }
    }
}

/// Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in.
pub fn xa_umac_push_pat_ctors(pstk: Val, lex: Val, stk: Val) -> Val {
    if pstk.is_none() {
        stk
    } else {
        let p = head(pstk);
        let rem = tail(pstk);
        if pairp(p).is_none() {
            xa_umac_push_pat_ctors(rem, lex, stk)
        } else {
            let hd = head(p);
            if symbolp(hd).is_none() {
                xa_umac_push_pat_ctors(rem, lex, stk)
            } else {
                let hn = string_downcase(hd.to_string());
                if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                    xa_umac_push_pat_ctors(rem, lex, stk)
                } else if ((hn == "or") ||
                    (hn == "cons") ||
                    (hn == "list") ||
                    (hn == "vec") ||
                    (hn == "and") ||
                    (hn == "as")) {
                    xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, stk)
                } else {
                    xa_umac_push_pat_ctors(xa_mod_push_any(tail(p), rem), lex, cons(cons(hd, lex), stk))
                }
            }
        }
    }
}

/// Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed.
pub fn xa_umac_scan_match_cls(cls: Val, isrecv: Val, lex: Val, stk: Val) -> Val {
    if pairp(cls).is_none() {
        stk
    } else {
        let cl = head(cls);
        if pairp(cl).is_none() {
            xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk)
        } else {
            let pat = head(cl);
            let crem = tail(cl);
            if (al_truthy(isrecv) &&
                pairp(pat) &&
                symbolp(head(pat)) &&
                (string_downcase(head(pat).to_string()) == ":after") &&
                pairp(tail(pat))) {
                xa_umac_scan_match_cls(tail(cls), isrecv, lex, cons(cons(nth(1, pat), lex), xa_umac_push_lex_list(crem, lex, stk)))
            } else {
                let nlex = xa_umac_clause_pat_lex_avl(pat, lex);
                let stk1 = xa_umac_push_pat_ctors(vec![pat], lex, xa_umac_push_lex_list(crem, nlex, stk));
                xa_umac_scan_match_cls(tail(cls), isrecv, lex, stk1)
            }
        }
    }
}

/// Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability.
pub fn xa_umac_scan_eval_syms(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let it = head(stk);
        let rem = tail(stk);
        let e = head(it);
        let lex = tail(it);
        if symbolp(e) {
            let sn = string_downcase(e.to_string());
            if (!(xa_avl_get(sn, lex)).is_none()) {
                xa_umac_scan_eval_syms(rem, out)
            } else {
                xa_umac_scan_eval_syms(rem, cons(sn, out))
            }
        } else if pairp(e).is_none() {
            xa_umac_scan_eval_syms(rem, out)
        } else if symbolp(head(e)).is_none() {
            xa_umac_scan_eval_syms(xa_umac_push_lex_list(e, lex, rem), out)
        } else {
            let hd = head(e);
            let args = tail(e);
            let hn = string_downcase(head(e).to_string());
            if ((hn == "quote") || (hn == "__xa_vec_lit")) {
                xa_umac_scan_eval_syms(rem, out)
            } else if ((hn == "quasiquote") && pairp(args) && tail(args).is_none()) {
                xa_umac_scan_eval_syms(xa_umac_push_qq_unq(vec![cons(head(args), 0)], lex, rem), out)
            } else if (((hn == "let") || (hn == "let*") || (hn == "par-let")) && pairp(args)) {
                let pr = xa_umac_scan_let_bnds(head(args), lex, lex, (hn == "let*"), rem);
                xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), tail(pr), head(pr)), out)
            } else if (((hn == "mv-let") || (hn == "bind")) && pairp(args) && pairp(tail(args))) {
                let nlex = xa_umac_bind_ps_avl(head(args), lex);
                xa_umac_scan_eval_syms(cons(cons(nth(1, args), lex), xa_umac_push_lex_list(tail(tail(args)), nlex, rem)), out)
            } else if ((hn == "lambda") && pairp(args)) {
                let nlex = xa_umac_bind_ps_avl(head(args), lex);
                xa_umac_scan_eval_syms(xa_umac_push_lex_list(tail(args), nlex, rem), out)
            } else if ((hn == "case") && pairp(args)) {
                xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_case_cls(tail(args), lex, rem)), out)
            } else if ((hn == "match") && pairp(args)) {
                xa_umac_scan_eval_syms(cons(cons(head(args), lex), xa_umac_scan_match_cls(tail(args), None, lex, rem)), out)
            } else if (hn == "recv-match") {
                xa_umac_scan_eval_syms(xa_umac_scan_match_cls(args, true, lex, rem), out)
            } else {
                xa_umac_scan_eval_syms(cons(cons(hd, lex), xa_umac_push_lex_list(args, lex, rem)), out)
            }
        }
    }
}

/// Check whether any symbol in a list matches an active macro name in `mset`.
pub fn xa_umac_syms_hit_mset_p(syms: Val, mset: Val) -> Val {
    if syms.is_none() {
        None
    } else if (!(xa_avl_get(head(syms), mset)).is_none()) {
        true
    } else {
        xa_umac_syms_hit_mset_p(tail(syms), mset)
    }
}

/// Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree.
pub fn xa_umac_all_syms_loop(stk: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            xa_umac_all_syms_loop(rem, cons(string_downcase(e.to_string()), out))
        } else if pairp(e) {
            xa_umac_all_syms_loop(cons(head(e), cons(tail(e), rem)), out)
        } else if vecp(e) {
            xa_umac_all_syms_loop(xa_umac_push_vec(e, 0, e.len(), rem), out)
        } else {
            xa_umac_all_syms_loop(rem, out)
        }
    }
}

/// Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist.
pub fn xa_umac_tag_type_syms(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_umac_tag_type_syms(tail(syms), cons(cons(true, head(syms)), acc))
    }
}

/// Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist.
pub fn xa_umac_tag_val_syms(syms: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_umac_tag_val_syms(tail(syms), cons(cons(None, head(syms)), acc))
    }
}

/// Collect type-namespace symbols referenced in a `struct` definition's field annotations.
pub fn xa_umac_struct_field_type_syms(fields: Val, acc: Val) -> Val {
    if pairp(fields).is_none() {
        acc
    } else {
        let fl = head(fields);
        if (pairp(fl) && pairp(tail(fl))) {
            xa_umac_struct_field_type_syms(tail(fields), xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(1, fl)], None), acc))
        } else {
            xa_umac_struct_field_type_syms(tail(fields), acc)
        }
    }
}

/// Collect type-namespace symbols referenced in a `data` ADT's variant field annotations.
pub fn xa_umac_data_var_type_syms(vars: Val, acc: Val) -> Val {
    if pairp(vars).is_none() {
        acc
    } else {
        let v = head(vars);
        if (pairp(v) && pairp(tail(v))) {
            xa_umac_data_var_type_syms(tail(vars), xa_umac_struct_field_type_syms(tail(v), acc))
        } else {
            xa_umac_data_var_type_syms(tail(vars), acc)
        }
    }
}

/// Collect type-namespace symbols referenced in a function's parameter type annotations.
pub fn xa_umac_param_type_syms(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        acc
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p))) {
            xa_umac_param_type_syms(tail(ps), xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(1, p)], None), acc))
        } else {
            xa_umac_param_type_syms(tail(ps), acc)
        }
    }
}

/// Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox.
pub fn xa_umac_param_ref_evals(ps: Val, lex: Val, stk: Val) -> Val {
    if pairp(ps).is_none() {
        stk
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            xa_umac_param_ref_evals(tail(ps), lex, cons(cons(nth(2, p), lex), stk))
        } else {
            xa_umac_param_ref_evals(tail(ps), lex, stk)
        }
    }
}

/// Check whether a return type annotation carries a refinement predicate.
pub fn xa_umac_ret_ref_p(rt: Val) -> Val {
    (!(tail(xa_split_ret_refinement_in(rt, None, None))).is_none())
}

/// Collect type-namespace symbols referenced inside a return-type annotation.
pub fn xa_umac_ret_type_syms(rt: Val, acc: Val) -> Val {
    xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![rt], None), acc)
}

/// Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability.
pub fn xa_umac_ret_ref_evals(rt: Val, lex: Val, stk: Val) -> Val {
    if al_truthy(xa_umac_ret_ref_p(rt)) {
        cons(cons(nth(1, rt), xa_avl_put("result", true, lex)), stk)
    } else {
        stk
    }
}

/// Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in.
pub fn xa_umac_filter_data_syms(syms: Val, vmap: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let nm = head(syms);
        let hit = xa_avl_get(nm, vmap);
        if ((!hit.is_none()) &&
            pairp(tail(hit)) &&
            symbolp(head(tail(hit))) &&
            (string_downcase(head(tail(hit)).to_string()) == "data")) {
            xa_umac_filter_data_syms(tail(syms), vmap, cons(cons(None, nm), acc))
        } else {
            xa_umac_filter_data_syms(tail(syms), vmap, acc)
        }
    }
}

/// Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form.
pub fn xa_umac_helper_extra_syms(hf: Val, vmap: Val) -> Val {
    let hhd = string_downcase(head(hf).to_string());
    if ((hhd == "struct") || (hhd == "defstruct")) {
        xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    } else if (hhd == "data") {
        xa_umac_data_var_type_syms(tail(tail(hf)), None)
    } else if (hhd == "type") {
        xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(2, hf)], None), None)
    } else if ((hhd == "def") || (hhd == "defun") || (hhd == "def-") || (hhd == "defun-local")) {
        let sig = xa_split_defun_sig(tail(tail(tail(hf))));
        let hlex = xa_umac_bind_ps_avl(nth(2, hf), None);
        let ts1 = xa_umac_param_type_syms(nth(2, hf), None);
        let ts2 = (if al_truthy(head(sig)) { xa_umac_ret_type_syms(nth(1, sig), ts1) } else { ts1 });
        let rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None);
        let rstk = (if al_truthy(head(sig)) { xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) } else { rstk0 });
        let rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2);
        let hbody = nth(4, sig);
        xa_umac_filter_data_syms(xa_umac_all_syms_loop(vec![hbody], None), vmap, rsyms)
    } else {
        None
    }
}

/// Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro).
pub fn xa_umac_reach_loop(todo: Val, vmap: Val, tmap: Val, all_mset: Val, vseen: Val, tseen: Val, forms_acc: Val) -> Val {
    if todo.is_none() {
        cons(true, forms_acc)
    } else {
        let it = head(todo);
        let is_treq = head(it);
        let nm = tail(it);
        let rem = tail(todo);
        if al_truthy(is_treq) {
            if (!(xa_avl_get(nm, tseen)).is_none()) {
                xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
            } else {
                let hit = xa_avl_get(nm, tmap);
                if hit.is_none() {
                    xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, xa_avl_put(nm, true, tseen), forms_acc)
                } else {
                    let hf = tail(hit);
                    let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                    let already = (!(xa_avl_get(hnm0, tseen)).is_none());
                    let tseen1 = xa_avl_put(nm, true, xa_avl_put(hnm0, true, tseen));
                    let facc1 = (if al_truthy(already) { forms_acc } else { cons(hf, forms_acc) });
                    let hsyms = (if al_truthy(already) { None } else { xa_umac_helper_extra_syms(hf, vmap) });
                    xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen, tseen1, facc1)
                }
            }
        } else if (!(xa_avl_get(nm, all_mset)).is_none()) {
            cons(None, None)
        } else if (!(xa_avl_get(nm, vseen)).is_none()) {
            xa_umac_reach_loop(rem, vmap, tmap, all_mset, vseen, tseen, forms_acc)
        } else {
            let hit = xa_avl_get(nm, vmap);
            if hit.is_none() {
                xa_umac_reach_loop(rem, vmap, tmap, all_mset, xa_avl_put(nm, true, vseen), tseen, forms_acc)
            } else {
                let hf = tail(hit);
                let hhd = string_downcase(head(hf).to_string());
                let is_type = ((hhd == "struct") || ((hhd == "defstruct") || ((hhd == "data") || (hhd == "type"))));
                let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                let vseen1 = if al_truthy(is_type) {
                    xa_avl_put(nm, true, vseen)
                } else {
                    xa_avl_put(nm, true, xa_avl_put(hnm0, true, vseen))
                };
                let tseen1 = (if al_truthy(is_type) { xa_avl_put(hnm0, true, tseen) } else { tseen });
                let already = if al_truthy(is_type) {
                    (!(xa_avl_get(hnm0, tseen)).is_none())
                } else {
                    (!(xa_avl_get(hnm0, vseen)).is_none())
                };
                let facc1 = (if al_truthy(already) { forms_acc } else { cons(hf, forms_acc) });
                let is_def = ((hhd == "def") || ((hhd == "defun") || ((hhd == "def-") || (hhd == "defun-local"))));
                let hbody = if (al_truthy(is_def) && already.is_none()) {
                    nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                } else {
                    None
                };
                let hlex = if (al_truthy(is_def) && already.is_none()) {
                    xa_umac_bind_ps_avl(nth(2, hf), None)
                } else {
                    None
                };
                let hsyms0 = if al_truthy(already) {
                    None
                } else {
                    xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                };
                let hsyms1 = if (al_truthy(is_def) && already.is_none()) {
                    xa_umac_filter_type_syms(xa_umac_all_syms_loop(vec![hbody], None), tmap, hsyms0)
                } else {
                    hsyms0
                };
                let hsyms = if al_truthy(already) {
                    None
                } else {
                    xa_rev_prepend(xa_umac_helper_extra_syms(hf, vmap), hsyms1)
                };
                xa_umac_reach_loop(xa_rev_prepend(hsyms, rem), vmap, tmap, all_mset, vseen1, tseen1, facc1)
            }
        }
    }
}

/// Deduplicate reachable helper forms across multiple ready macros in the same expansion wave.
pub fn xa_umac_merge_helpers(hfs: Val, hseen: Val, acc: Val) -> Val {
    if hfs.is_none() {
        cons(hseen, acc)
    } else {
        let hf = head(hfs);
        let hhd = string_downcase(head(hf).to_string());
        let is_type = ((hhd == "struct") || ((hhd == "defstruct") || ((hhd == "data") || (hhd == "type"))));
        let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
        let vs = head(hseen);
        let ts = tail(hseen);
        if al_truthy(is_type) {
            if (!(xa_avl_get(hnm0, ts)).is_none()) {
                xa_umac_merge_helpers(tail(hfs), hseen, acc)
            } else {
                xa_umac_merge_helpers(tail(hfs), cons(vs, xa_avl_put(hnm0, true, ts)), cons(hf, acc))
            }
        } else if (!(xa_avl_get(hnm0, vs)).is_none()) {
            xa_umac_merge_helpers(tail(hfs), hseen, acc)
        } else {
            xa_umac_merge_helpers(tail(hfs), cons(xa_avl_put(hnm0, true, vs), ts), cons(hf, acc))
        }
    }
}

/// Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params.
pub fn xa_umac_collect_macros(forms: Val, mset: Val, macs: Val) -> Val {
    if forms.is_none() {
        cons(mset, reverse(macs))
    } else {
        let f = head(forms);
        if al_truthy(xa_umac_form_is_defmacro_p(f)) {
            if (xa_proper_list_p(f).is_none() || (xa_list_len(f) < 4) || (symbolp(nth(1, f))).is_none()) {
                panic!("{}", "Malformed defmacro: expected (defmacro name (params...) body...)");
            } else {
                let mnm = string_downcase((nth(1, f)).to_string());
                let body = tail(tail(tail(f)));
                if al_truthy(xa_umac_reserved_p(mnm)) {
                    panic!("{}", concat("Cannot define defmacro with reserved name: ", mnm));
                } else if (!(xa_avl_get(mnm, mset)).is_none()) {
                    panic!("{}", concat("Duplicate defmacro: ", mnm));
                } else if (pairp(tail(body)) && al_truthy(xa_umac_cap_spec_p(head(body)))) {
                    panic!("{}", concat("defmacro must be pure; capability annotations are not allowed on ", mnm));
                } else {
                    let _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm);
                    xa_umac_collect_macros(tail(forms), xa_avl_put(mnm, true, mset), cons(f, macs))
                }
            }
        } else {
            xa_umac_collect_macros(tail(forms), mset, macs)
        }
    }
}

/// Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox.
pub fn xa_umac_filter_type_syms(syms: Val, tmap: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let nm = head(syms);
        if (!(xa_avl_get(nm, tmap)).is_none()) {
            xa_umac_filter_type_syms(tail(syms), tmap, cons(cons(true, nm), acc))
        } else {
            xa_umac_filter_type_syms(tail(syms), tmap, acc)
        }
    }
}

/// Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves.
pub fn xa_umac_split_ready(macs: Val, all_mset: Val, vmap: Val, tmap: Val, ready: Val, defer: Val, hseen: Val, hacc: Val) -> Val {
    if macs.is_none() {
        vec![reverse(ready), reverse(defer), reverse(hacc)]
    } else {
        let mf = head(macs);
        let body = tail(tail(tail(mf)));
        let mlex = xa_umac_bind_ps_avl(nth(2, mf), None);
        let all_s = xa_umac_all_syms_loop(vec![body], None);
        let bsyms0 = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None), None);
        let bsyms1 = xa_umac_filter_data_syms(all_s, vmap, bsyms0);
        let bsyms = xa_umac_filter_type_syms(all_s, tmap, bsyms1);
        let rr = xa_umac_reach_loop(bsyms, vmap, tmap, all_mset, None, None, None);
        if head(rr).is_none() {
            xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, ready, cons(mf, defer), hseen, hacc)
        } else {
            let mg = xa_umac_merge_helpers(tail(rr), hseen, hacc);
            xa_umac_split_ready(tail(macs), all_mset, vmap, tmap, cons(mf, ready), defer, head(mg), tail(mg))
        }
    }
}

/// Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function.
pub fn xa_umac_build_bnds(fixed: Val, rest_sym: Val, idx: Val, acc: Val) -> Val {
    if fixed.is_none() {
        reverse(
            if rest_sym.is_none() {
                acc
            } else {
                cons(vec![rest_sym, vec![sym("__xam_drop"), idx, sym("__xam_args")]], acc)
            }
        )
    } else {
        xa_umac_build_bnds(tail(fixed), rest_sym, (idx + 1), cons(vec![head(fixed), vec![sym("nth"), idx, sym("__xam_args")]], acc))
    }
}

/// Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite.
pub fn xa_umac_compile_one(idx: Val, mf: Val) -> Val {
    let mname = string_downcase((nth(1, mf)).to_string());
    let ps = xa_umac_parse_params_loop(nth(2, mf), None, None, mname);
    let fixed = head(ps);
    let rest_sym = tail(ps);
    let nfix = xa_list_len(fixed);
    let raw_body = tail(tail(tail(mf)));
    let body0 = (if tail(raw_body).is_none() { head(raw_body) } else { cons(sym("progn"), raw_body) });
    let body1 = xa_umac_rw_gs_eval(body0, None, 0, None);
    let bnds = xa_umac_build_bnds(fixed, rest_sym, 0, None);
    let inner = (if bnds.is_none() { body1 } else { vec![sym("let"), bnds, body1] });
    let chk = if rest_sym.is_none() {
        vec![
            sym("if"),
            vec![sym("not"), vec![sym("fx="), vec![sym("__xam_len"), sym("__xam_args"), 0], nfix]],
            vec![
                sym("error"),
                concat("Macro ", concat(mname, concat(" expects ", concat(nfix.to_string(), " arg(s)"))))
            ],
            inner
        ]
    } else {
        vec![
            sym("if"),
            vec![sym("fx<"), vec![sym("__xam_len"), sym("__xam_args"), 0], nfix],
            vec![
                sym("error"),
                concat("Macro ", concat(mname, concat(" expects at least ", concat(nfix.to_string(), " arg(s)"))))
            ],
            inner
        ]
    };
    let fn_sym = string_to_symbol(concat("__xam_m", idx.to_string()));
    vec![sym("def"), fn_sym, vec![sym("__xam_args"), sym("__xam_mid")], chk]
}

/// Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, and `__xam_defids` dispatchers.
pub fn xa_umac_compile_ready(ready: Val, idx: Val, fns_acc: Val, disp_acc: Val, is_acc: Val, ids_acc: Val) -> Val {
    if ready.is_none() {
        let is_fn = vec![sym("def"), sym("__xam_is"), vec![sym("h")], cons(sym("or"), reverse(is_acc))];
        let disp_fn = vec![
            sym("def"),
            sym("__xam_call"),
            vec![sym("h"), sym("a"), sym("m")],
            cons(
                sym("cond"),
                reverse(cons(vec![true, vec![sym("error"), vec![sym("cat"), "Unknown macro: ", sym("h")]]], disp_acc))
            )
        ];
        let ids_fn = vec![
            sym("def"),
            sym("__xam_defids"),
            vec![sym("h")],
            cons(sym("cond"), reverse(cons(vec![true, None], ids_acc)))
        ];
        xa_append_fast(reverse(fns_acc), vec![is_fn, disp_fn, ids_fn])
    } else {
        let mf = head(ready);
        let mname = string_downcase((nth(1, mf)).to_string());
        let fn_sym = string_to_symbol(concat("__xam_m", idx.to_string()));
        let fdef = xa_umac_compile_one(idx, mf);
        let dcl = vec![vec![sym("equal"), sym("h"), mname], vec![fn_sym, sym("a"), sym("m")]];
        let icl = vec![sym("equal"), sym("h"), mname];
        let mids = xa_umac_mg_ids_loop(vec![tail(tail(tail(mf)))], None);
        let idcl = vec![vec![sym("equal"), sym("h"), mname], vec![sym("quote"), mids]];
        xa_umac_compile_ready(tail(ready), (idx + 1), cons(fdef, fns_acc), cons(dcl, disp_acc), cons(icl, is_acc), cons(idcl, ids_acc))
    }
}

/// Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks).
pub fn xa_umac_walker_src() -> Val {
    xa_join_rev(
        {
            let __th_1 = None;
            let __th_2 = cons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1);
            let __th_3 = cons(
                "(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n",
                __th_2
            );
            let __th_4 = cons(
                "(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n",
                __th_3
            );
            let __th_5 = cons(
                "(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n",
                __th_4
            );
            let __th_6 = cons(
                "(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n",
                __th_5
            );
            let __th_7 = cons(
                "(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n",
                __th_6
            );
            let __th_8 = cons(
                "(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n",
                __th_7
            );
            let __th_9 = cons(
                "(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n",
                __th_8
            );
            let __th_10 = cons(
                "(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n",
                __th_9
            );
            let __th_11 = cons(
                "(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n",
                __th_10
            );
            let __th_12 = cons(
                "(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) (t (__xam_chk_out_l rem args mid am hn gm))))))\n",
                __th_11
            );
            let __th_13 = cons(
                "(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n",
                __th_12
            );
            let __th_14 = cons(
                "(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n",
                __th_13
            );
            let __th_15 = cons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_14);
            let __th_16 = cons(
                "(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n",
                __th_15
            );
            let __th_17 = cons(
                "(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n",
                __th_16
            );
            let __th_18 = cons(
                "(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n",
                __th_17
            );
            let __th_19 = cons(
                "(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n",
                __th_18
            );
            let __th_20 = cons(
                "(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n",
                __th_19
            );
            let __th_21 = cons(
                "(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n",
                __th_20
            );
            let __th_22 = cons(
                "(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n",
                __th_21
            );
            let __th_23 = cons(
                "(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n",
                __th_22
            );
            let __th_24 = cons(
                "(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n",
                __th_23
            );
            let __th_25 = cons(
                "(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n",
                __th_24
            );
            let __th_26 = cons(
                "(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                __th_25
            );
            let __th_27 = cons(
                "(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n",
                __th_26
            );
            let __th_28 = cons(
                "(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n",
                __th_27
            );
            let __th_29 = cons(
                "(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n",
                __th_28
            );
            let __th_30 = cons(
                "(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n",
                __th_29
            );
            let __th_31 = cons(
                "(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (__xam_ev_list (cdr args) (__xam_bind_ps (car args) lex) mid tot (cons (list 1 (list hd (car args))) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n",
                __th_30
            );
            let __th_32 = cons(
                "(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n",
                __th_31
            );
            let __th_33 = cons(
                "(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n",
                __th_32
            );
            let __th_34 = cons(
                "(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n",
                __th_33
            );
            let __th_35 = cons(
                "(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n",
                __th_34
            );
            let __th_36 = cons(
                "(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n",
                __th_35
            );
            let __th_37 = cons(
                "(def __xam_tctor_p (x) (and (pairp x) (symbolp (car x)) (let ((hn (string-downcase (str (car x))))) (or (equal hn \"vec\") (equal hn \"list\") (equal hn \"values\") (equal hn \"fn\") (equal hn \"struct\")))))\n",
                __th_36
            );
            let __th_38 = cons(
                "(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (symbolp t0) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"struct\")) nil) ((or (equal ts \"list\") (equal ts \"vec\")) (or (__xam_has_res_l (list p0)) (not (__xam_tctor_p p0)))) (t t))) t)) nil))\n",
                __th_37
            );
            let __th_39 = cons(
                "(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n",
                __th_38
            );
            let __th_40 = cons(
                "(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"export\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n",
                __th_39
            );
            let __th_41 = cons(
                "(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n",
                __th_40
            );
            cons(
                "(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n",
                __th_41
            )
        }
    )
}

/// Build an AVL set of lowercase macro names ready to expand in the current wave.
pub fn xa_umac_ready_set(ready: Val, acc: Val) -> Val {
    if ready.is_none() {
        acc
    } else {
        let mn = string_downcase((nth(1, head(ready))).to_string());
        xa_umac_ready_set(tail(ready), xa_avl_put(mn, true, acc))
    }
}

/// Scan one cdr spine for macro name mentions, queuing only nested pairs.
pub fn xa_umac_mentions_spine(x: Val, rem: Val, rset: Val) -> Val {
    if pairp(x) {
        let hd = head(x);
        if pairp(hd) {
            xa_umac_mentions_spine(hd, cons(tail(x), rem), rset)
        } else if (symbolp(hd) && al_truthy(xa_sb_has_p(string_downcase(hd.to_string()), rset))) {
            true
        } else {
            xa_umac_mentions_spine(tail(x), rem, rset)
        }
    } else if (symbolp(x) && al_truthy(xa_sb_has_p(string_downcase(x.to_string()), rset))) {
        true
    } else {
        xa_umac_mentions_any(rem, rset)
    }
}

/// Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox.
pub fn xa_umac_mentions_any(stk: Val, rset: Val) -> Val {
    if stk.is_none() {
        None
    } else {
        xa_umac_mentions_spine(head(stk), tail(stk), rset)
    }
}

/// Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items.
pub fn xa_umac_partition(forms: Val, rset: Val, idx: Val, skel: Val, work: Val) -> Val {
    if forms.is_none() {
        cons(reverse(skel), reverse(work))
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "defmacro") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            (!(xa_avl_get(string_downcase((nth(1, f)).to_string()), rset)).is_none())) {
            xa_umac_partition(tail(forms), rset, idx, skel, work)
        } else if al_truthy(xa_umac_mentions_any(vec![f], rset)) {
            xa_umac_partition(tail(forms), rset, (idx + 1), cons(cons(sym("slot"), idx), skel), cons(cons(idx, f), work))
        } else {
            xa_umac_partition(tail(forms), rset, idx, cons(cons(sym("keep"), f), skel), work)
        }
    }
}

/// Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch.
pub fn xa_umac_take_n(xs: Val, n: Val, acc: Val) -> Val {
    if (xs.is_none() || (n <= 0)) {
        cons(reverse(acc), xs)
    } else {
        xa_umac_take_n(tail(xs), (n - 1), cons(head(xs), acc))
    }
}

/// Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map.
pub fn xa_umac_put_batch(pairs: Val, amap: Val) -> Val {
    if pairs.is_none() {
        amap
    } else {
        let p = head(pairs);
        xa_umac_put_batch(tail(pairs), xa_avl_put(head(p).to_string(), tail(p), amap))
    }
}

/// Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order.
pub fn xa_umac_splice_skel(skel: Val, amap: Val, acc: Val) -> Val {
    if skel.is_none() {
        reverse(acc)
    } else {
        let it = head(skel);
        if al_eq(head(it), sym("keep")) {
            xa_umac_splice_skel(tail(skel), amap, cons(tail(it), acc))
        } else {
            let hit = xa_avl_get(tail(it).to_string(), amap);
            xa_umac_splice_skel(tail(skel), amap, xa_rev_prepend((if hit.is_none() { None } else { tail(hit) }), acc))
        }
    }
}

/// Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry.
pub fn xa_umac_is_oom_err_p(msg: Val) -> Val {
    (stringp(msg) && (msg == "Sandbox memory limit exceeded"))
}

/// Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
/// xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
/// head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
/// bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
/// xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
/// call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
pub fn xa_umac_batch_fuel() -> Val {
    50000000
}

/// Return the initial per-compilation macro-expansion CPU step pool (2e8 steps).
pub fn xa_umac_total_fuel() -> Val {
    200000000
}

/// Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool.
pub fn xa_umac_site_fuel() -> Val {
    1000000
}

/// Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool.
pub fn xa_umac_fuel_cap() -> Val {
    1000000000
}

/// Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size.
pub fn xa_umac_pair_fuel() -> Val {
    30000
}

/// Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry.
pub fn xa_umac_fuel_err_p(msg: Val) -> Val {
    (stringp(msg) && (msg == "Sandbox fuel limit exceeded"))
}

/// Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting.
pub fn xa_umac_unq_forms(ents: Val, acc: Val) -> Val {
    if ents.is_none() {
        acc
    } else {
        xa_umac_unq_forms(tail(ents), cons(head(head(ents)), acc))
    }
}

/// (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
/// operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
pub fn xa_umac_count_sites(stk: Val, rset: Val, n: Val, p: Val) -> Val {
    if stk.is_none() {
        cons(n, p)
    } else {
        let x = head(stk);
        let rem = tail(stk);
        if pairp(x).is_none() {
            xa_umac_count_sites(rem, rset, n, p)
        } else {
            let hd = head(x);
            if (symbolp(hd) &&
                ((string_downcase(hd.to_string()) == "quote") ||
                    (string_downcase(hd.to_string()) == "__xa_vec_lit"))) {
                xa_umac_count_sites(rem, rset, n, (p + 1))
            } else if (symbolp(hd) &&
                (string_downcase(hd.to_string()) == "quasiquote") &&
                pairp(tail(x)) &&
                tail(tail(x)).is_none()) {
                xa_umac_count_sites(xa_umac_unq_forms(xa_umac_push_qq_unq(vec![cons(nth(1, x), 0)], None, None), rem), rset, n, (p + 1))
            } else {
                xa_umac_count_sites(xa_mod_push_any(x, rem), rset, if (symbolp(hd) && (!(xa_avl_get(string_downcase(hd.to_string()), rset)).is_none())) {
                    (n + 1)
                } else {
                    n
                }, (p + 1))
            }
        }
    }
}

/// Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`.
pub fn xa_umac_allow(stk: Val, rset: Val) -> Val {
    let cp = xa_umac_count_sites(stk, rset, 0, 0);
    let a = (xa_umac_site_fuel() * head(cp));
    let b = (xa_umac_pair_fuel() * tail(cp));
    if (a < b) {
        a
    } else {
        b
    }
}

/// Run macro-expansion batches inside `--caps none` `xa-jit-sandbox-stats`, halving batch size on OOM and accounting fuel.
// !caps: !jit
pub fn xa_umac_exec_batches(bundle: Val, work: Val, cur_id: Val, cur_tot: Val, amap: Val, first_p: Val, bsize: Val, left: Val, rset: Val, seed_mgs: Val) -> Val {
    if (work.is_none() && first_p.is_none()) {
        cons(true, vec![amap, cur_id, cur_tot, left])
    } else {
        let tk = xa_umac_take_n(work, bsize, None);
        let chunk = head(tk);
        let rem = tail(tk);
        let allow = xa_umac_allow(vec![chunk], rset);
        let avail = {
            let a = (left + allow);
            if (a < xa_umac_fuel_cap()) {
                a
            } else {
                xa_umac_fuel_cap()
            }
        };
        let blim = (xa_umac_batch_fuel() + allow);
        let cap = (if (avail < blim) { avail } else { blim });
        let res = if (cap <= 0) {
            vec![sym("err"), "Macro expansion step budget exceeded", 0, 0]
        } else {
            xa_jit_sandbox_stats(bundle, "__xam_expand_batch", vec![chunk, cur_id, cur_tot, seed_mgs], "none", 67108864, cap)
        };
        let used = (if (vecp(res) && (res.len() > 2) && numberp(al_at(res, 2))) { al_at(res, 2) } else { 0 });
        let left2 = (avail - used);
        if (!(al_at(res, 0) == sym("ok"))) {
            let emsg0 = (if stringp(al_at(res, 1)) { al_at(res, 1) } else { format_sexp(al_at(res, 1)) });
            let emsg = if (al_truthy(xa_umac_fuel_err_p(emsg0)) && (avail < blim)) {
                "Macro expansion step budget exceeded"
            } else {
                emsg0
            };
            let clen = xa_list_len(chunk);
            if ((clen > 1) && al_truthy(xa_umac_is_oom_err_p(emsg))) {
                xa_umac_exec_batches(bundle, work, cur_id, cur_tot, amap, first_p, al_div(clen, 2), left2, rset, seed_mgs)
            } else {
                cons(None, emsg)
            }
        } else {
            let out = al_at(res, 1);
            let pairs = nth(0, out);
            let nid = nth(1, out);
            let ntot = nth(2, out);
            let amap2 = xa_umac_put_batch(pairs, amap);
            let seed2 = if rem.is_none() {
                seed_mgs
            } else {
                xa_umac_mg_uniq_loop(vec![pairs], xa_umac_list_to_avl(seed_mgs, None), seed_mgs)
            };
            xa_umac_exec_batches(bundle, rem, nid, ntot, amap2, None, bsize, left2, rset, seed2)
        }
    }
}

/// Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions.
pub fn xa_umac_chk_no_xam_defs_loop(stk: Val) -> Val {
    if pairp(stk).is_none() {
        true
    } else {
        let f = head(stk);
        let rem = tail(stk);
        if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) {
                let fn_ = xa_def_hdr_name(nth(1, f));
                if ((!fn_.is_none()) && al_truthy(xa_umac_xam_pfx_p(fn_.to_string()))) {
                    panic!("{}", concat("Forbidden internal macro symbol in user code: ", fn_.to_string()));
                } else {
                    xa_umac_chk_no_xam_defs_loop(rem)
                }
            } else if ((hn == "module") && pairp(tail(tail(f)))) {
                xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(tail(f)), rem))
            } else if (hn == "progn") {
                xa_umac_chk_no_xam_defs_loop(xa_mod_push_any(tail(f), rem))
            } else if ((hn == "__xa_mod_top") && pairp(tail(tail(f)))) {
                xa_umac_chk_no_xam_defs_loop(cons(nth(2, f), rem))
            } else {
                xa_umac_chk_no_xam_defs_loop(rem)
            }
        } else {
            xa_umac_chk_no_xam_defs_loop(rem)
        }
    }
}

/// A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the
/// sandbox walker's helpers); matches alien-eval's "Forbidden internal macro symbol in user code".
pub fn xa_umac_chk_no_xam_defs(forms: Val) -> Val {
    xa_umac_chk_no_xam_defs_loop(forms)
}

/// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
/// check fn/macro clashes), optionally allowing host stash ops in trusted evaluator builds.
pub fn xa_umac_prep_opts(forms0: Val, allow_stash: Val, ifm: Val) -> Val {
    let forms = xa_norm_vec_lits(forms0);
    let _chk = xa_check_no_internal_syms_only_opts(forms, allow_stash);
    let _chkx = xa_umac_chk_no_xam_defs(forms);
    let _nchk = xa_mod_chk_nested_modimp(forms);
    let hasm = xa_mod_has_forms_p(forms);
    let mforms = (if al_truthy(hasm) { xa_expand_modules_if(forms, ifm) } else { forms });
    let _pchk = (if al_truthy(hasm) { xa_mod_enforce_privs(mforms) } else { None });
    let _clash = xa_umac_chk_fn_macro_clash(mforms, xa_umac_top_macro_names(mforms, None));
    let start_id = (xa_umac_max_mg_loop(vec![mforms], 0) + 1);
    vec![hasm, mforms, start_id]
}

/// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes).
pub fn xa_umac_prep(forms0: Val) -> Val {
    xa_umac_prep_opts(forms0, None, None)
}

/// Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking.
pub fn xa_umac_top_macro_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) && pairp(tail(f)) && symbolp(nth(1, f))) {
            xa_umac_top_macro_names(tail(forms), xa_avl_put(string_downcase((nth(1, f)).to_string()), true, acc))
        } else {
            xa_umac_top_macro_names(tail(forms), acc)
        }
    }
}

/// Reject programs that define the same name as both a function and a macro.
pub fn xa_umac_chk_fn_macro_clash(forms: Val, mset: Val) -> Val {
    if forms.is_none() {
        true
    } else {
        let f = head(forms);
        let fn_ = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if (!fn_.is_none()) {
            let hn = string_downcase(head(f).to_string());
            let nm = string_downcase(fn_.to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (!(xa_avl_get(nm, mset)).is_none())) {
                panic!("{}", concat("Name defined as both a function and a macro: ", nm));
            } else {
                xa_umac_chk_fn_macro_clash(tail(forms), mset)
            }
        } else {
            xa_umac_chk_fn_macro_clash(tail(forms), mset)
        }
    }
}

/// Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
/// pulled into a macro expansion wave and are unreferenced by surviving runtime code.
pub fn xa_umac_priv_def_name(f: Val) -> Val {
    if (pairp(f) &&
        symbolp(head(f)) &&
        pairp(tail(f)) &&
        pairp(tail(tail(f))) &&
        pairp(tail(tail(tail(f))))) {
        let hd = string_downcase(head(f).to_string());
        let fn_ = xa_def_hdr_name(nth(1, f));
        if ((!fn_.is_none()) && ((hd == "def-") || (hd == "defun-local"))) {
            string_downcase(fn_.to_string())
        } else {
            None
        }
    } else {
        None
    }
}

/// Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form.
pub fn xa_umac_any_def_name(f: Val) -> Val {
    if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
        let hd = string_downcase(head(f).to_string());
        let fn_ = xa_def_hdr_name(nth(1, f));
        if ((!fn_.is_none()) &&
            ((hd == "def") || (hd == "defun") || (hd == "def-") || (hd == "defun-local"))) {
            string_downcase(fn_.to_string())
        } else {
            None
        }
    } else {
        None
    }
}

/// a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
/// the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
pub fn xa_umac_mh_orig_name(nm: Val) -> Val {
    let i = string_find(nm, "/__xa_mh_", 0);
    if (i < 0) {
        None
    } else {
        concat((&nm[0..(i + 1)] /* approximate: byte-string sub, panics off a UTF-8 boundary */), (&nm[(i + 9)..nm.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
    }
}

/// Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates.
pub fn xa_umac_record_priv_helpers(helpers: Val, hset: Val) -> Val {
    if helpers.is_none() {
        hset
    } else {
        let nm = xa_umac_priv_def_name(head(helpers));
        if nm.is_none() {
            xa_umac_record_priv_helpers(tail(helpers), hset)
        } else {
            let orig = xa_umac_mh_orig_name(nm);
            xa_umac_record_priv_helpers(tail(helpers), xa_avl_put(nm, true, (if orig.is_none() { hset } else { xa_avl_put(orig, true, hset) })))
        }
    }
}

/// Check whether any parameter in a definition carries a refinement predicate.
pub fn xa_umac_params_have_ref_p(ps: Val) -> Val {
    if pairp(ps).is_none() {
        None
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            true
        } else {
            xa_umac_params_have_ref_p(tail(ps))
        }
    }
}

/// Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning).
pub fn xa_umac_def_has_spec_p(f: Val) -> Val {
    if (pairp(f).is_none() ||
        pairp(tail(f)).is_none() ||
        pairp(tail(tail(f))).is_none() ||
        pairp(tail(tail(tail(f)))).is_none()) {
        None
    } else {
        let sig = xa_split_defun_sig(tail(tail(tail(f))));
        let cs = xa_split_defun_contracts(nth(4, sig), None, None, None);
        al_or(
            xa_umac_params_have_ref_p(nth(2, f)),
            || al_or(
                (if al_truthy(head(sig)) { xa_umac_ret_ref_p(nth(1, sig)) } else { None }),
                || ((!(nth(0, cs)).is_none()) || ((!(nth(1, cs)).is_none()) || (!(nth(2, cs)).is_none())))
            )
        )
    }
}

/// Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable.
pub fn xa_umac_index_prune_cands(forms: Val, hset: Val, cmap: Val, dups: Val) -> Val {
    if forms.is_none() {
        cons(cmap, dups)
    } else {
        let f = head(forms);
        let anm = xa_umac_any_def_name(f);
        if (anm.is_none() || (xa_avl_get(anm, hset)).is_none()) {
            xa_umac_index_prune_cands(tail(forms), hset, cmap, dups)
        } else {
            let pnm = xa_umac_priv_def_name(f);
            if (pnm.is_none() ||
                al_truthy(xa_umac_def_has_spec_p(f)) ||
                (!(xa_avl_get(anm, cmap)).is_none()) ||
                (!(xa_avl_get(anm, dups)).is_none())) {
                xa_umac_index_prune_cands(tail(forms), hset, cmap, xa_avl_put(anm, true, dups))
            } else {
                xa_umac_index_prune_cands(tail(forms), hset, xa_avl_put(pnm, f, cmap), dups)
            }
        }
    }
}

/// Check whether a top-level form is a non-duplicate prunable private macro helper.
pub fn xa_umac_is_prunable_cand_p(f: Val, cmap: Val, dups: Val) -> Val {
    let nm = xa_umac_priv_def_name(f);
    ((!nm.is_none()) && ((!(xa_avl_get(nm, cmap)).is_none()) && (xa_avl_get(nm, dups)).is_none()))
}

/// Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list.
pub fn xa_umac_all_syms_in_loop(stk: Val, cmap: Val, out: Val) -> Val {
    if stk.is_none() {
        out
    } else {
        let e = head(stk);
        let rem = tail(stk);
        if symbolp(e) {
            let s = string_downcase(e.to_string());
            if al_truthy(xa_sb_has_p(s, cmap)) {
                xa_umac_all_syms_in_loop(rem, cmap, cons(s, out))
            } else {
                xa_umac_all_syms_in_loop(rem, cmap, out)
            }
        } else if pairp(e) {
            xa_umac_all_syms_in_loop(cons(head(e), cons(tail(e), rem)), cmap, out)
        } else if vecp(e) {
            xa_umac_all_syms_in_loop(xa_umac_push_vec(e, 0, e.len(), rem), cmap, out)
        } else {
            xa_umac_all_syms_in_loop(rem, cmap, out)
        }
    }
}

/// Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers.
pub fn xa_umac_collect_noncand_syms(forms: Val, cmap: Val, dups: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)) {
            xa_umac_collect_noncand_syms(tail(forms), cmap, dups, acc)
        } else {
            xa_umac_collect_noncand_syms(tail(forms), cmap, dups, xa_umac_all_syms_in_loop(vec![f], cmap, acc))
        }
    }
}

/// Compute the transitive set of private macro helpers still referenced by surviving runtime code.
pub fn xa_umac_live_priv_loop(todo: Val, cmap: Val, dups: Val, live: Val) -> Val {
    if todo.is_none() {
        live
    } else {
        let nm = head(todo);
        let rem = tail(todo);
        let hit = xa_avl_get(nm, cmap);
        if ((!hit.is_none()) && (xa_avl_get(nm, dups)).is_none() && (xa_avl_get(nm, live)).is_none()) {
            let f = tail(hit);
            xa_umac_live_priv_loop(xa_umac_all_syms_loop(vec![tail(tail(f))], rem), cmap, dups, xa_avl_put(nm, true, live))
        } else {
            xa_umac_live_priv_loop(rem, cmap, dups, live)
        }
    }
}

/// Drop unreferenced compile-time-only private macro helpers from the post-expansion form list.
pub fn xa_umac_filter_live_privs(forms: Val, cmap: Val, dups: Val, live: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (al_truthy(xa_umac_is_prunable_cand_p(f, cmap, dups)) &&
            (xa_avl_get(xa_umac_priv_def_name(f), live)).is_none()) {
            xa_umac_filter_live_privs(tail(forms), cmap, dups, live, acc)
        } else {
            xa_umac_filter_live_privs(tail(forms), cmap, dups, live, cons(f, acc))
        }
    }
}

/// Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete.
pub fn xa_umac_prune_dead_helpers(forms: Val, hset: Val) -> Val {
    if hset.is_none() {
        forms
    } else {
        let idx = xa_umac_index_prune_cands(forms, hset, None, None);
        let cmap = head(idx);
        let dups = tail(idx);
        if cmap.is_none() {
            forms
        } else {
            let seeds = xa_umac_collect_noncand_syms(forms, cmap, dups, None);
            let live = xa_umac_live_priv_loop(seeds, cmap, dups, None);
            xa_umac_filter_live_privs(forms, cmap, dups, live, None)
        }
    }
}

/// Plan one macro-expansion wave: split ready macros, compile dispatchers+walker bundle, and partition forms into work batches.
pub fn xa_umac_plan_pass_in(forms: Val, allow_pre: Val) -> Val {
    let col = xa_umac_collect_macros(forms, None, None);
    let all_mset = head(col);
    let macs = tail(col);
    let hm = xa_umac_index_helpers_in(forms, None, None, allow_pre);
    let sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None);
    let ready = nth(0, sp);
    let helpers = nth(2, sp);
    if ready.is_none() {
        cons(
            None,
            "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
        )
    } else {
        let _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre);
        let _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre);
        let mac_fns = xa_umac_compile_ready(ready, 0, None, None, None, None);
        let walker = xa_std_parse_lisp(xa_umac_walker_src());
        let bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker));
        let rset = xa_umac_ready_set(ready, None);
        let part = xa_umac_partition(forms, rset, 0, None, None);
        cons(true, vec![bundle, head(part), tail(part), rset, helpers])
    }
}

/// Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed.
pub fn xa_umac_plan_pass(forms: Val) -> Val {
    xa_umac_plan_pass_in(forms, None)
}

/// Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, accumulating private macro helper candidates.
// !caps: !jit
pub fn xa_umac_run_pass_h(forms: Val, start_id: Val, pass_num: Val, allow_pre: Val, hset: Val, left: Val) -> Val {
    if xa_umac_has_defmacro_p(forms).is_none() {
        cons(true, cons(forms, hset))
    } else if (pass_num >= 16) {
        cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    } else {
        let plan = xa_umac_plan_pass_in(forms, allow_pre);
        if head(plan).is_none() {
            plan
        } else {
            let pinfo = tail(plan);
            let bundle = nth(0, pinfo);
            let skel = nth(1, pinfo);
            let work = nth(2, pinfo);
            let hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset);
            let smgs = xa_umac_mg_uniq_loop(vec![forms], None, None);
            let bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, true, 512, left, nth(3, pinfo), smgs);
            if head(bres).is_none() {
                bres
            } else {
                let bo = tail(bres);
                let nforms = xa_umac_splice_skel(skel, nth(0, bo), None);
                let nid = nth(1, bo);
                if al_truthy(xa_umac_has_defmacro_p(nforms)) {
                    xa_umac_run_pass_h(nforms, nid, (pass_num + 1), allow_pre, hset2, nth(3, bo))
                } else {
                    cons(true, cons(nforms, hset2))
                }
            }
        }
    }
}

/// Run macro-expansion waves returning `(t . expanded-forms)` or `(nil . err-msg)` without exposing the helper set.
// !caps: !jit
pub fn xa_umac_run_pass_in(forms: Val, start_id: Val, pass_num: Val, allow_pre: Val, left: Val) -> Val {
    let r = xa_umac_run_pass_h(forms, start_id, pass_num, allow_pre, None, left);
    if al_truthy(head(r)) {
        cons(true, head(tail(r)))
    } else {
        r
    }
}

/// Standard macro-expansion wave driver starting with the full per-compilation fuel budget.
// !caps: !jit
pub fn xa_umac_run_pass(forms: Val, start_id: Val, pass_num: Val) -> Val {
    xa_umac_run_pass_in(forms, start_id, pass_num, None, xa_umac_total_fuel())
}

/// Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server.
// !caps: (!try !jit)
pub fn xa_umac_run_pass_try_h(forms: Val, start_id: Val, pass_num: Val, hset: Val, left: Val) -> Val {
    let htry = xa_try(
        (|| {
            xa_umac_has_defmacro_p(forms)
        })
    );
    if (!(al_at(htry, 0) == sym("ok"))) {
        cons(None, (if stringp(al_at(htry, 1)) { al_at(htry, 1) } else { format_sexp(al_at(htry, 1)) }))
    } else if (al_at(htry, 1)).is_none() {
        cons(true, cons(forms, hset))
    } else if (pass_num >= 16) {
        cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    } else {
        let ptry = xa_try(
            (|| {
                xa_umac_plan_pass(forms)
            })
        );
        if (!(al_at(ptry, 0) == sym("ok"))) {
            cons(None, (if stringp(al_at(ptry, 1)) { al_at(ptry, 1) } else { format_sexp(al_at(ptry, 1)) }))
        } else {
            let plan = al_at(ptry, 1);
            if head(plan).is_none() {
                plan
            } else {
                let pinfo = tail(plan);
                let bundle = nth(0, pinfo);
                let skel = nth(1, pinfo);
                let work = nth(2, pinfo);
                let hset2 = xa_umac_record_priv_helpers(nth(4, pinfo), hset);
                let smgs = xa_umac_mg_uniq_loop(vec![forms], None, None);
                let bres = xa_umac_exec_batches(bundle, work, start_id, 0, None, true, 512, left, nth(3, pinfo), smgs);
                if head(bres).is_none() {
                    bres
                } else {
                    let bo = tail(bres);
                    let stry = xa_try(
                        (|| {
                            xa_umac_splice_skel(skel, nth(0, bo), None)
                        })
                    );
                    if (!(al_at(stry, 0) == sym("ok"))) {
                        cons(None, (if stringp(al_at(stry, 1)) { al_at(stry, 1) } else { format_sexp(al_at(stry, 1)) }))
                    } else {
                        let nforms = al_at(stry, 1);
                        let nid = nth(1, bo);
                        xa_umac_run_pass_try_h(nforms, nid, (pass_num + 1), hset2, nth(3, bo))
                    }
                }
            }
        }
    }
}

/// Exception-safe macro-expansion wave driver returning `(t . expanded-forms)` or `(nil . err-msg)`.
// !caps: (!try !jit)
pub fn xa_umac_run_pass_try(forms: Val, start_id: Val, pass_num: Val, left: Val) -> Val {
    let r = xa_umac_run_pass_try_h(forms, start_id, pass_num, None, left);
    if al_truthy(head(r)) {
        cons(true, head(tail(r)))
    } else {
        r
    }
}

/// macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
/// from the expanded program so the run-time code is exactly the module's own definitions
pub fn xa_mh_copy_form_p(f: Val) -> Val {
    let fn_ = if (pairp(f) && symbolp(head(f)) && pairp(tail(f))) {
        xa_def_hdr_name(nth(1, f))
    } else {
        None
    };
    if (!fn_.is_none()) {
        if al_truthy({
                let hn = string_downcase(head(f).to_string());
                ((hn == "def") || ((hn == "defun") || ((hn == "def-") || (hn == "defun-local"))))
            }) {
            (string_find(string_downcase(fn_.to_string()), "/__xa_mh_", 0) >= 0)
        } else {
            None
        }
    } else {
        None
    }
}

/// Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list.
pub fn xa_mh_strip_loop(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else if al_truthy(xa_mh_copy_form_p(head(forms))) {
        xa_mh_strip_loop(tail(forms), acc)
    } else {
        xa_mh_strip_loop(tail(forms), cons(head(forms), acc))
    }
}

/// Entry point removing module-internal macro-time helper copies after macro expansion finishes.
pub fn xa_mh_strip(forms: Val) -> Val {
    xa_mh_strip_loop(forms, None)
}

/// Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
/// dead private helpers (optionally allowing host stash ops in trusted evaluator builds).
// !caps: !jit
pub fn xa_expand_user_macros_safe_opts(forms0: Val, allow_stash: Val, ifm: Val) -> Val {
    if xa_umac_has_defmacro_p(forms0).is_none() {
        let _chkx = xa_umac_chk_no_xam_defs(forms0);
        cons(true, forms0)
    } else {
        let pr = xa_umac_prep_opts(forms0, allow_stash, ifm);
        let hasm = nth(0, pr);
        let mforms = nth(1, pr);
        let start_id = nth(2, pr);
        let res = xa_umac_run_pass_h(mforms, start_id, 0, None, None, xa_umac_total_fuel());
        if head(res).is_none() {
            res
        } else {
            let out0 = head(tail(res));
            let hset = tail(tail(res));
            let out1 = (if al_truthy(hasm) { xa_mod_enforce_privs(xa_mh_strip(out0)) } else { out0 });
            let _chk = xa_check_no_internal_ops_opts(out1, allow_stash);
            let out = xa_umac_prune_dead_helpers(out1, hset);
            cons(true, out)
        }
    }
}

/// Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune dead private helpers.
// !caps: !jit
pub fn xa_expand_user_macros_safe(forms0: Val) -> Val {
    xa_expand_user_macros_safe_opts(forms0, None, None)
}

/// Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t . forms)` or `(nil . err-msg)`.
// !caps: (!try !jit)
pub fn xa_expand_user_macros_try(forms0: Val) -> Val {
    let htry = xa_try(
        (|| {
            xa_umac_has_defmacro_p(forms0)
        })
    );
    if (!(al_at(htry, 0) == sym("ok"))) {
        cons(None, (if stringp(al_at(htry, 1)) { al_at(htry, 1) } else { format_sexp(al_at(htry, 1)) }))
    } else if (al_at(htry, 1)).is_none() {
        let xtry = xa_try(
            (|| {
                xa_umac_chk_no_xam_defs(forms0)
            })
        );
        if (al_at(xtry, 0) == sym("ok")) {
            cons(true, forms0)
        } else {
            cons(None, (if stringp(al_at(xtry, 1)) { al_at(xtry, 1) } else { format_sexp(al_at(xtry, 1)) }))
        }
    } else {
        let ptry = xa_try(
            (|| {
                xa_umac_prep(forms0)
            })
        );
        if (!(al_at(ptry, 0) == sym("ok"))) {
            cons(None, (if stringp(al_at(ptry, 1)) { al_at(ptry, 1) } else { format_sexp(al_at(ptry, 1)) }))
        } else {
            let pr = al_at(ptry, 1);
            let hasm = nth(0, pr);
            let mforms = nth(1, pr);
            let start_id = nth(2, pr);
            let res = xa_umac_run_pass_try_h(mforms, start_id, 0, None, xa_umac_total_fuel());
            if head(res).is_none() {
                res
            } else {
                let etry = xa_try(
                    (|| {
                        let out0 = head(tail(res));
                        let hset = tail(tail(res));
                        let out1 = (if al_truthy(hasm) { xa_mod_enforce_privs(xa_mh_strip(out0)) } else { out0 });
                        let _chk = xa_check_no_internal_ops(out1);
                        xa_umac_prune_dead_helpers(out1, hset)
                    })
                );
                if (al_at(etry, 0) == sym("ok")) {
                    cons(true, al_at(etry, 1))
                } else {
                    cons(None, (if stringp(al_at(etry, 1)) { al_at(etry, 1) } else { format_sexp(al_at(etry, 1)) }))
                }
            }
        }
    }
}

/// Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops).
// !caps: !jit
pub fn xa_expand_user_macros_opts(forms0: Val, allow_stash: Val) -> Val {
    xa_expand_user_macros_if(forms0, allow_stash, None)
}

/// Expand user macros after recognizing field type names supplied by sibling XIF metadata.
// !caps: !jit
pub fn xa_expand_user_macros_if(forms0: Val, allow_stash: Val, ifm: Val) -> Val {
    if xa_umac_has_defmacro_p(forms0).is_none() {
        let _chkx = xa_umac_chk_no_xam_defs(forms0);
        forms0
    } else {
        let r = xa_expand_user_macros_safe_opts(forms0, allow_stash, ifm);
        if al_truthy(head(r)) {
            tail(r)
        } else {
            panic!("{}", concat("Macro expansion error: ", tail(r)));
        }
    }
}

/// Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists).
// !caps: !jit
pub fn xa_expand_user_macros(forms0: Val) -> Val {
    xa_expand_user_macros_opts(forms0, None)
}

/// Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules.
// !caps: !jit
pub fn xa_expand_program(forms0: Val) -> Val {
    xa_expand_program_if(forms0, None)
}

/// Shares the frontend with standalone builds while keeping XIF type names visible during module flattening.
// !caps: !jit
pub fn xa_expand_program_if(forms0: Val, ifm: Val) -> Val {
    if al_truthy(xa_umac_has_defmacro_p(forms0)) {
        xa_expand_user_macros_if(forms0, None, ifm)
    } else {
        let forms = xa_norm_vec_lits(forms0);
        let _chk = xa_check_no_internal_ops(forms);
        let _chkx = xa_umac_chk_no_xam_defs(forms);
        let _nchk = xa_mod_chk_nested_modimp(forms);
        let hasm = xa_mod_has_forms_p(forms);
        if al_truthy(hasm) {
            xa_mod_enforce_privs(xa_expand_modules_if(forms, ifm))
        } else {
            forms
        }
    }
}

/// Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix.
pub fn xa_fmt_f64_has_dot_exp_p(s: Val, i: Val, n: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let cc = al_at(s, i);
        if ((cc == 46) || (cc == 101) || (cc == 69)) {
            true
        } else {
            xa_fmt_f64_has_dot_exp_p(s, (i + 1), n)
        }
    }
}

/// Format an `f64` value as valid readable Alien source (`(f64 "nan")`, `1e999`, `-1e999`, or decimal with `.0`).
pub fn xa_fmt_src_f64(x: Val) -> Val {
    if (!(x == x)) {
        "(f64 \"nan\")"
    } else {
        let s = f64_to_str(x);
        if (s == "inf") {
            "1e999"
        } else if (s == "-inf") {
            "-1e999"
        } else if al_truthy(xa_fmt_f64_has_dot_exp_p(s, 0, s.len())) {
            s
        } else {
            concat(s, ".0")
        }
    }
}

/// Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`.
pub fn xa_fmt_src_is_veclit_p(v: Val) -> Val {
    if pairp(v).is_none() {
        None
    } else {
        let hd = head(v);
        if symbolp(hd) {
            (if (hd.to_string() == "__xa_vec_lit") { xa_std_proper_list_p(tail(v)) } else { None })
        } else {
            None
        }
    }
}

/// Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist.
pub fn xa_fmt_src_push_rev_elems(relems: Val, mode: Val, stk: Val) -> Val {
    if relems.is_none() {
        stk
    } else {
        let itm = head(relems);
        let nxt = tail(relems);
        let s1 = cons(cons(1, cons(mode, itm)), stk);
        if nxt.is_none() {
            s1
        } else {
            let s2 = cons(cons(0, " "), s1);
            xa_fmt_src_push_rev_elems(nxt, mode, s2)
        }
    }
}

/// Push vector elements separated by spaces onto the iterative source-printer worklist in quoted-datum mode.
pub fn xa_fmt_src_push_vec_elems(v: Val, i: Val, stk: Val) -> Val {
    if (i < 0) {
        stk
    } else {
        let s1 = cons(cons(1, cons(4, al_vec_ref(v, i))), stk);
        let s2 = (if (i > 0) { cons(cons(0, " "), s1) } else { s1 });
        xa_fmt_src_push_vec_elems(v, (i - 1), s2)
    }
}

/// Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist.
pub fn xa_fmt_src_pair_tail(tail_2: Val, mode: Val, stk: Val) -> Val {
    if tail_2.is_none() {
        stk
    } else {
        let s1 = cons(cons(1, cons(mode, tail_2)), stk);
        cons(cons(0, " . "), s1)
    }
}

/// Collect a list spine in reverse order paired with its terminating tail, stopping before embedded `__xa_vec_lit` forms.
pub fn xa_fmt_src_collect_list(cur: Val, acc: Val) -> Val {
    if pairp(cur).is_none() {
        cons(acc, cur)
    } else if al_truthy(xa_fmt_src_is_veclit_p(cur)) {
        cons(acc, cur)
    } else {
        xa_fmt_src_collect_list(tail(cur), cons(head(cur), acc))
    }
}

/// Render a pair form as `#(...)`, `'datum` (or unquoted f64 in code mode), or a proper/dotted parenthesized list.
pub fn xa_fmt_src_pair(item: Val, mode: Val, stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    if al_truthy(xa_fmt_src_is_veclit_p(item)) {
        let elems = tail(item);
        if elems.is_none() {
            xa_fmt_src_loop(stk, cons("#()", out), lp, rp)
        } else {
            let s1 = cons(cons(0, rp), stk);
            let s2 = xa_fmt_src_push_rev_elems(reverse(elems), 4, s1);
            xa_fmt_src_loop(s2, cons(concat("#", lp), out), lp, rp)
        }
    } else if al_truthy(xa_std_is_quote_form(item)) {
        let qval = nth(1, item);
        if ((mode == 1) && f64p(qval)) {
            xa_fmt_src_loop(stk, cons(xa_fmt_src_f64(qval), out), lp, rp)
        } else {
            xa_fmt_src_loop(cons(cons(1, cons(4, qval)), stk), cons("'", out), lp, rp)
        }
    } else {
        let col = xa_fmt_src_collect_list(item, None);
        let relems = head(col);
        let tail_2 = tail(col);
        let s1 = cons(cons(0, rp), stk);
        let s2 = xa_fmt_src_pair_tail(tail_2, mode, s1);
        let s3 = xa_fmt_src_push_rev_elems(relems, mode, s2);
        xa_fmt_src_loop(s3, cons(lp, out), lp, rp)
    }
}

/// Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text.
pub fn xa_fmt_src_loop(stk: Val, out: Val, lp: Val, rp: Val) -> Val {
    if stk.is_none() {
        xa_std_join_rev(out)
    } else {
        let top = head(stk);
        let rem = tail(stk);
        let tag = head(top);
        if (tag == 0) {
            xa_fmt_src_loop(rem, cons(tail(top), out), lp, rp)
        } else {
            let payload = tail(top);
            let mode = head(payload);
            let item = tail(payload);
            if item.is_none() {
                xa_fmt_src_loop(rem, cons("nil", out), lp, rp)
            } else if symbolp(item) {
                xa_fmt_src_loop(rem, cons(xa_std_sym_repr(item.to_string()), out), lp, rp)
            } else if f64p(item) {
                xa_fmt_src_loop(rem, cons(xa_fmt_src_f64(item), out), lp, rp)
            } else if numberp(item) {
                xa_fmt_src_loop(rem, cons(item.to_string(), out), lp, rp)
            } else if stringp(item) {
                xa_fmt_src_loop(rem, cons(xa_std_escape_str(item), out), lp, rp)
            } else if vecp(item) {
                let n = item.len();
                if (n == 0) {
                    xa_fmt_src_loop(rem, cons("#()", out), lp, rp)
                } else {
                    let s1 = cons(cons(0, rp), rem);
                    let s2 = xa_fmt_src_push_vec_elems(item, (n - 1), s1);
                    xa_fmt_src_loop(s2, cons(concat("#", lp), out), lp, rp)
                }
            } else if pairp(item) {
                xa_fmt_src_pair(item, mode, rem, out, lp, rp)
            } else {
                xa_fmt_src_loop(rem, cons(format_sexp(item), out), lp, rp)
            }
        }
    }
}

/// Format a single expanded AST expression as Alien source text.
pub fn xa_fmt_src_sexp(val: Val) -> Val {
    let lp = xa_std_lparen();
    let rp = xa_std_rparen();
    let job = cons(1, cons(1, val));
    xa_fmt_src_loop(vec![job], None, lp, rp)
}

/// Format a sequence of top-level expanded forms separated by blank lines into a source program string.
pub fn xa_fmt_src_prog_loop(forms: Val, acc: Val, lp: Val, rp: Val) -> Val {
    if forms.is_none() {
        xa_std_join_rev(cons("\n", acc))
    } else {
        let job = cons(1, cons(1, head(forms)));
        let fstr = xa_fmt_src_loop(vec![job], None, lp, rp);
        let nxt = tail(forms);
        if nxt.is_none() {
            xa_fmt_src_prog_loop(nxt, cons(fstr, acc), lp, rp)
        } else {
            xa_fmt_src_prog_loop(nxt, cons("\n\n", cons(fstr, acc)), lp, rp)
        }
    }
}

/// Expand macros and modules in `forms0` and print the resulting canonical Alien source program.
// !caps: !jit
pub fn xa_expand_program_source(forms0: Val) -> Val {
    let forms = xa_expand_program(forms0);
    if forms.is_none() {
        ""
    } else {
        let lp = xa_std_lparen();
        let rp = xa_std_rparen();
        xa_fmt_src_prog_loop(forms, None, lp, rp)
    }
}

/// Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set.
pub fn xa_xao_add_mod_exps(mname: Val, syms: Val, acc: Val) -> Val {
    if pairp(syms).is_none() {
        acc
    } else {
        let s = head(syms);
        if symbolp(s) {
            xa_xao_add_mod_exps(mname, tail(syms), xa_avl_put(concat(mname, concat("/", string_downcase(s.to_string()))), true, acc))
        } else {
            xa_xao_add_mod_exps(mname, tail(syms), acc)
        }
    }
}

/// Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported.
pub fn xa_xao_scan_mod_exps(mname: Val, body: Val, acc: Val) -> Val {
    if pairp(body).is_none() {
        acc
    } else {
        let f = head(body);
        if (pairp(f) && symbolp(head(f)) && (string_downcase(head(f).to_string()) == "export")) {
            xa_xao_scan_mod_exps(mname, tail(body), xa_xao_add_mod_exps(mname, tail(f), acc))
        } else {
            xa_xao_scan_mod_exps(mname, tail(body), acc)
        }
    }
}

/// Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit.
pub fn xa_xao_unit_mod_exports(forms: Val, acc: Val) -> Val {
    if pairp(forms).is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "module") &&
            pairp(tail(f)) &&
            symbolp(nth(1, f))) {
            xa_xao_unit_mod_exports(tail(forms), xa_xao_scan_mod_exps(string_downcase((nth(1, f)).to_string()), tail(tail(f)), acc))
        } else {
            xa_xao_unit_mod_exports(tail(forms), acc)
        }
    }
}

/// Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`).
pub fn xa_xao_collect_priv_rmap(forms: Val, uid: Val, rmap: Val) -> Val {
    if pairp(forms).is_none() {
        rmap
    } else {
        let f = head(forms);
        let fn_ = if (pairp(f) && al_truthy(xa_proper_list_p(f)) && symbolp(head(f)) && (xa_list_len(f) >= 4)) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if (!fn_.is_none()) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "def-") || (hn == "defun-local")) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let nm = string_downcase(fn_.to_string());
                if al_truthy(nth(2, sig)) {
                    xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
                } else {
                    let mangled = string_to_symbol(concat("__xam_p", concat(uid.to_string(), concat("_", nm))));
                    xa_xao_collect_priv_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
                }
            } else {
                xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
            }
        } else {
            xa_xao_collect_priv_rmap(tail(forms), uid, rmap)
        }
    }
}

/// CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling.
pub fn xa_xao_arw_list(xs: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if xs.is_none() {
        xa_xao_arw_co(None, kstk)
    } else if pairp(xs) {
        xa_xao_arw_ev(head(xs), rmap, lex, cons(vec![0, None, tail(xs), rmap, lex], kstk))
    } else {
        xa_xao_arw_ev(xs, rmap, lex, kstk)
    }
}

/// CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes.
pub fn xa_xao_arw_qq(form: Val, depth: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if pairp(form).is_none() {
        xa_xao_arw_co(form, kstk)
    } else {
        let hd = head(form);
        let tl = tail(form);
        if (symbolp(hd) &&
            ((string_downcase(hd.to_string()) == "unquote") ||
                (string_downcase(hd.to_string()) == "unquote-splicing")) &&
            pairp(tl) &&
            tail(tl).is_none()) {
            if (depth == 0) {
                xa_xao_arw_ev(head(tl), rmap, lex, cons(vec![5, hd], kstk))
            } else {
                xa_xao_arw_qq(head(tl), (depth - 1), rmap, lex, cons(vec![5, hd], kstk))
            }
        } else if (symbolp(hd) &&
            (string_downcase(hd.to_string()) == "quasiquote") &&
            pairp(tl) &&
            tail(tl).is_none()) {
            xa_xao_arw_qq(head(tl), (depth + 1), rmap, lex, cons(vec![5, hd], kstk))
        } else {
            xa_xao_arw_qq(hd, depth, rmap, lex, cons(vec![3, tl, depth, rmap, lex], kstk))
        }
    }
}

/// CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing.
pub fn xa_xao_arw_let_step(hd: Val, nd: Val, td: Val, body: Val, blex: Val, is_st: Val, olex: Val, rmap: Val, kstk: Val) -> Val {
    if td.is_none() {
        xa_xao_arw_list(body, rmap, blex, cons(vec![1, vec![hd, reverse(nd)]], kstk))
    } else {
        let b0 = head(td);
        let nlex = (if al_truthy(is_st) { blex } else { olex });
        if (pairp(b0) && pairp(tail(b0)) && tail(tail(b0)).is_none()) {
            xa_xao_arw_ev(nth(1, b0), rmap, nlex, cons(
                vec![2, hd, nd, tail(td), body, head(b0), xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap],
                kstk
            ))
        } else if (pairp(b0) && tail(b0).is_none()) {
            xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(head(b0), blex), is_st, olex, rmap, kstk)
        } else if symbolp(b0) {
            xa_xao_arw_let_step(hd, cons(b0, nd), tail(td), body, xa_umac_bind_one_avl(b0, blex), is_st, olex, rmap, kstk)
        } else {
            xa_xao_arw_list(body, rmap, blex, cons(vec![1, vec![hd, xa_append_fast(reverse(nd), td)]], kstk))
        }
    }
}

/// CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched.
pub fn xa_xao_arw_case(cls: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if pairp(cls).is_none() {
        xa_xao_arw_co(cls, kstk)
    } else {
        let cl = head(cls);
        if pairp(cl) {
            xa_xao_arw_list(tail(cl), rmap, lex, cons(vec![6, None, tail(cls), head(cl), rmap, lex], kstk))
        } else {
            xa_xao_arw_co(cls, kstk)
        }
    }
}

/// CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables.
pub fn xa_xao_arw_match_cl(cl: Val, done: Val, rest: Val, isrecv: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if (pairp(cl).is_none() || pairp(tail(cl)).is_none()) {
        xa_xao_arw_co(cl, cons(vec![8, done, rest, isrecv, rmap, lex], kstk))
    } else {
        let pat = head(cl);
        let crem = tail(cl);
        if (al_truthy(isrecv) &&
            pairp(pat) &&
            symbolp(head(pat)) &&
            (string_downcase(head(pat).to_string()) == ":after") &&
            pairp(tail(pat))) {
            xa_xao_arw_ev(nth(1, pat), rmap, lex, cons(vec![9, done, rest, head(pat), crem, isrecv, rmap, lex], kstk))
        } else {
            let nlex = xa_umac_clause_pat_lex_avl(pat, lex);
            xa_xao_arw_list(crem, rmap, nlex, cons(vec![7, done, rest, pat, isrecv, rmap, lex], kstk))
        }
    }
}

/// CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies.
pub fn xa_xao_arw_ev(expr: Val, rmap: Val, lex: Val, kstk: Val) -> Val {
    if symbolp(expr) {
        let sn = string_downcase(expr.to_string());
        if (xa_avl_get(sn, lex)).is_none() {
            let hit = xa_avl_get(sn, rmap);
            xa_xao_arw_co((if hit.is_none() { expr } else { tail(hit) }), kstk)
        } else {
            xa_xao_arw_co(expr, kstk)
        }
    } else if pairp(expr).is_none() {
        xa_xao_arw_co(expr, kstk)
    } else if symbolp(head(expr)).is_none() {
        xa_xao_arw_list(expr, rmap, lex, kstk)
    } else {
        let hd = head(expr);
        let args = tail(expr);
        let hn = string_downcase(head(expr).to_string());
        if ((hn == "quote") || (hn == "__xa_vec_lit")) {
            xa_xao_arw_co(expr, kstk)
        } else if ((hn == "quasiquote") && pairp(args) && tail(args).is_none()) {
            xa_xao_arw_qq(head(args), 0, rmap, lex, cons(vec![5, hd], kstk))
        } else if (((hn == "let") || (hn == "par-let") || (hn == "let*")) && pairp(args)) {
            if pairp(head(args)) {
                xa_xao_arw_let_step(hd, None, head(args), tail(args), lex, (hn == "let*"), lex, rmap, kstk)
            } else {
                xa_xao_arw_list(tail(args), rmap, lex, cons(vec![1, vec![hd, head(args)]], kstk))
            }
        } else if (((hn == "bind") || (hn == "mv-let")) && pairp(args) && pairp(tail(args))) {
            let nlex = xa_umac_bind_ps_avl(head(args), lex);
            xa_xao_arw_ev(nth(1, args), rmap, lex, cons(vec![10, hd, head(args), tail(tail(args)), rmap, nlex], kstk))
        } else if ((hn == "lambda") && pairp(args)) {
            let nlex = xa_umac_bind_ps_avl(head(args), lex);
            xa_xao_arw_list(tail(args), rmap, nlex, cons(vec![1, vec![hd, head(args)]], kstk))
        } else if ((hn == "case") && pairp(args)) {
            xa_xao_arw_ev(head(args), rmap, lex, cons(vec![11, hd, tail(args), rmap, lex], kstk))
        } else if ((hn == "match") && pairp(args)) {
            xa_xao_arw_ev(head(args), rmap, lex, cons(vec![12, hd, tail(args), rmap, lex], kstk))
        } else if (hn == "recv-match") {
            if pairp(args) {
                xa_xao_arw_match_cl(head(args), None, tail(args), true, rmap, lex, cons(vec![1, vec![hd]], kstk))
            } else {
                xa_xao_arw_co(expr, kstk)
            }
        } else {
            let hit = (if (xa_avl_get(hn, lex)).is_none() { xa_avl_get(hn, rmap) } else { None });
            let nhd = (if hit.is_none() { hd } else { tail(hit) });
            xa_xao_arw_list(args, rmap, lex, cons(vec![1, vec![nhd]], kstk))
        }
    }
}

/// Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer.
pub fn xa_xao_arw_co(val: Val, kstk: Val) -> Val {
    if kstk.is_none() {
        val
    } else {
        let fr = head(kstk);
        let rem = tail(kstk);
        let k = head(fr);
        if (k == 0) {
            let nd = cons(val, nth(1, fr));
            let td = nth(2, fr);
            if td.is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else if pairp(td) {
                xa_xao_arw_ev(head(td), nth(3, fr), nth(4, fr), cons(vec![0, nd, tail(td), nth(3, fr), nth(4, fr)], rem))
            } else {
                xa_xao_arw_ev(td, nth(3, fr), nth(4, fr), cons(vec![13, reverse(nd)], rem))
            }
        } else if (k == 1) {
            xa_xao_arw_co(xa_append_fast(nth(1, fr), val), rem)
        } else if (k == 2) {
            xa_xao_arw_let_step(nth(1, fr), cons(vec![nth(5, fr), val], nth(2, fr)), nth(3, fr), nth(4, fr), nth(6, fr), nth(7, fr), nth(8, fr), nth(9, fr), rem)
        } else if (k == 3) {
            xa_xao_arw_qq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![4, val], rem))
        } else if (k == 4) {
            xa_xao_arw_co(cons(nth(1, fr), val), rem)
        } else if (k == 5) {
            xa_xao_arw_co(vec![nth(1, fr), val], rem)
        } else if (k == 6) {
            let nd = cons(cons(nth(3, fr), val), nth(1, fr));
            let td = nth(2, fr);
            if pairp(td).is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else {
                let cl = head(td);
                if pairp(cl) {
                    xa_xao_arw_list(tail(cl), nth(4, fr), nth(5, fr), cons(vec![6, nd, tail(td), head(cl), nth(4, fr), nth(5, fr)], rem))
                } else {
                    xa_xao_arw_co(xa_append_fast(reverse(nd), td), rem)
                }
            }
        } else if (k == 7) {
            let nd = cons(cons(nth(3, fr), val), nth(1, fr));
            let td = nth(2, fr);
            if pairp(td).is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else {
                xa_xao_arw_match_cl(head(td), nd, tail(td), nth(4, fr), nth(5, fr), nth(6, fr), rem)
            }
        } else if (k == 8) {
            let nd = cons(val, nth(1, fr));
            let td = nth(2, fr);
            if pairp(td).is_none() {
                xa_xao_arw_co(reverse(nd), rem)
            } else {
                xa_xao_arw_match_cl(head(td), nd, tail(td), nth(3, fr), nth(4, fr), nth(5, fr), rem)
            }
        } else if (k == 9) {
            xa_xao_arw_list(nth(4, fr), nth(6, fr), nth(7, fr), cons(
                vec![7, nth(1, fr), nth(2, fr), vec![nth(3, fr), val], nth(5, fr), nth(6, fr), nth(7, fr)],
                rem
            ))
        } else if (k == 10) {
            xa_xao_arw_list(nth(3, fr), nth(4, fr), nth(5, fr), cons(vec![1, vec![nth(1, fr), nth(2, fr), val]], rem))
        } else if (k == 11) {
            xa_xao_arw_case(nth(2, fr), nth(3, fr), nth(4, fr), cons(vec![1, vec![nth(1, fr), val]], rem))
        } else if (k == 12) {
            let cls = nth(2, fr);
            if pairp(cls) {
                xa_xao_arw_match_cl(head(cls), None, tail(cls), None, nth(3, fr), nth(4, fr), cons(vec![1, vec![nth(1, fr), val]], rem))
            } else {
                xa_xao_arw_co(vec![nth(1, fr), val], rem)
            }
        } else {
            xa_xao_arw_co(xa_xao_append_dotted(nth(1, fr), val), rem)
        }
    }
}

/// Prepend a proper list prefix onto an arbitrary (possibly dotted) tail.
pub fn xa_xao_append_dotted(xs: Val, tl: Val) -> Val {
    xa_xao_rev_dotted(reverse(xs), tl)
}

/// Tail-recursive helper reversing a prefix onto a possibly improper tail.
pub fn xa_xao_rev_dotted(rxs: Val, acc: Val) -> Val {
    if rxs.is_none() {
        acc
    } else {
        xa_xao_rev_dotted(tail(rxs), cons(head(rxs), acc))
    }
}

/// Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope.
pub fn xa_xao_arw_exprs(exprs: Val, rmap: Val, lex: Val, acc: Val) -> Val {
    if exprs.is_none() {
        reverse(acc)
    } else {
        xa_xao_arw_exprs(tail(exprs), rmap, lex, cons(xa_xao_arw_ev(head(exprs), rmap, lex, None), acc))
    }
}

/// Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails.
pub fn xa_xao_arw_params_loop(ps: Val, rmap: Val, lex: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        if ps.is_none() {
            reverse(acc)
        } else {
            xa_xao_append_dotted(reverse(acc), ps)
        }
    } else {
        let p = head(ps);
        if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) {
            let np = vec![head(p), nth(1, p), xa_xao_arw_ev(nth(2, p), rmap, lex, None)];
            xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(np, acc))
        } else {
            xa_xao_arw_params_loop(tail(ps), rmap, lex, cons(p, acc))
        }
    }
}

/// Alpha-rename a return-type refinement predicate (with `result` shadowed).
pub fn xa_xao_arw_ret(rt: Val, rmap: Val, lex: Val) -> Val {
    if al_truthy(xa_umac_ret_ref_p(rt)) {
        vec![head(rt), xa_xao_arw_ev(nth(1, rt), rmap, xa_avl_put("result", true, lex), None)]
    } else {
        rt
    }
}

/// Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body.
pub fn xa_xao_arw_def_form(f: Val, rmap: Val) -> Val {
    if rmap.is_none() {
        f
    } else {
        let hdr = nth(1, f);
        let fn_ = xa_def_hdr_name(hdr);
        let nm = string_downcase(fn_.to_string());
        let hit = xa_avl_get(nm, rmap);
        let out_hd = (if hit.is_none() { head(f) } else { sym("def") });
        let out_hdr = (if hit.is_none() { hdr } else { (if pairp(hdr) { cons(tail(hit), tail(hdr)) } else { tail(hit) }) });
        let ps = nth(2, f);
        let lex = xa_umac_bind_ps_avl(ps, None);
        let nps = xa_xao_arw_params_loop(ps, rmap, lex, None);
        let sig = xa_split_defun_sig(tail(tail(tail(f))));
        let nret = (if al_truthy(head(sig)) { xa_xao_arw_ret(nth(1, sig), rmap, lex) } else { None });
        let nbody = xa_xao_arw_exprs(nth(4, sig), rmap, lex, None);
        let withcap = (if al_truthy(nth(2, sig)) { cons(nth(3, sig), nbody) } else { nbody });
        let nrest = (if al_truthy(head(sig)) { cons(sym("->"), cons(nret, withcap)) } else { withcap });
        cons(out_hd, cons(out_hdr, cons(nps, nrest)))
    }
}

/// Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies.
pub fn xa_xao_arw_mac_form(mf: Val, rmap: Val) -> Val {
    if rmap.is_none() {
        mf
    } else {
        let ps = nth(2, mf);
        let lex = xa_umac_bind_ps_avl(ps, None);
        let nbody = xa_xao_arw_exprs(tail(tail(tail(mf))), rmap, lex, None);
        cons(sym("defmacro"), cons(nth(1, mf), cons(ps, nbody)))
    }
}

/// Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`).
pub fn xa_xao_mac_exported_p(mf: Val, mod_exps: Val) -> Val {
    let mnm = string_downcase((nth(1, mf)).to_string());
    let sl = string_find(mnm, "/", 0);
    if (sl < 0) {
        true
    } else {
        (!(xa_avl_get(mnm, mod_exps)).is_none())
    }
}

/// Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units.
pub fn xa_xao_collect_pub_rmap(forms: Val, uid: Val, rmap: Val) -> Val {
    if pairp(forms).is_none() {
        rmap
    } else {
        let f = head(forms);
        let fn_ = if (pairp(f) && al_truthy(xa_proper_list_p(f)) && symbolp(head(f)) && (xa_list_len(f) >= 4)) {
            xa_def_hdr_name(nth(1, f))
        } else {
            None
        };
        if (!fn_.is_none()) {
            let hn = string_downcase(head(f).to_string());
            if ((hn == "def") || (hn == "defun")) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                let nm = string_downcase(fn_.to_string());
                if al_truthy(nth(2, sig)) {
                    xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
                } else {
                    let mangled = string_to_symbol(concat("__xam_p", concat(uid.to_string(), concat("_", nm))));
                    xa_xao_collect_pub_rmap(tail(forms), uid, xa_avl_put(nm, mangled, rmap))
                }
            } else {
                xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
            }
        } else {
            xa_xao_collect_pub_rmap(tail(forms), uid, rmap)
        }
    }
}

/// Copy entries for `ks` from one AVL map into another.
pub fn xa_xao_merge_avl_keys(ks: Val, src: Val, dst: Val) -> Val {
    if ks.is_none() {
        dst
    } else {
        let k = head(ks);
        let hit = xa_avl_get(k, src);
        xa_xao_merge_avl_keys(tail(ks), src, (if hit.is_none() { dst } else { xa_avl_put(k, tail(hit), dst) }))
    }
}

/// Overlay a unit's private mangling map on top of the shared public mangling map.
pub fn xa_xao_merge_avl(over: Val, base: Val) -> Val {
    if over.is_none() {
        base
    } else {
        xa_xao_merge_avl_keys(xa_avl_keys_stk(vec![over], None), over, base)
    }
}

/// Partition a unit's forms into module-private macros, exported macros, and non-macro forms.
pub fn xa_xao_split_unit_macs(forms: Val, mod_exps: Val, priv_macs: Val, exp_macs: Val, other_forms: Val) -> Val {
    if forms.is_none() {
        vec![reverse(priv_macs), reverse(exp_macs), reverse(other_forms)]
    } else {
        let f = head(forms);
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) &&
            al_truthy(xa_proper_list_p(f)) &&
            (xa_list_len(f) >= 4) &&
            symbolp(nth(1, f))) {
            if al_truthy(xa_xao_mac_exported_p(f, mod_exps)) {
                xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, cons(f, exp_macs), other_forms)
            } else {
                xa_xao_split_unit_macs(tail(forms), mod_exps, cons(f, priv_macs), exp_macs, other_forms)
            }
        } else {
            xa_xao_split_unit_macs(tail(forms), mod_exps, priv_macs, exp_macs, cons(f, other_forms))
        }
    }
}

/// Filter a form list down to `defmacro` forms whose names appear in `mset`.
pub fn xa_xao_pick_mset_macs(forms: Val, mset: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (al_truthy(xa_umac_form_is_defmacro_p(f)) &&
            pairp(tail(f)) &&
            symbolp(nth(1, f)) &&
            (!(xa_avl_get(string_downcase((nth(1, f)).to_string()), mset)).is_none())) {
            xa_xao_pick_mset_macs(tail(forms), mset, cons(f, acc))
        } else {
            xa_xao_pick_mset_macs(tail(forms), mset, acc)
        }
    }
}

/// Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active.
// !caps: !jit
pub fn xa_xao_run_base_waves(forms: Val, base_mset: Val, start_id: Val, pass_num: Val, allow_pre: Val, left: Val) -> Val {
    let act_macs = xa_xao_pick_mset_macs(forms, base_mset, None);
    if act_macs.is_none() {
        cons(true, forms)
    } else if (pass_num >= 16) {
        cons(None, "Macro expansion meta-pass limit exceeded (max 16)")
    } else {
        let col = xa_umac_collect_macros(act_macs, None, None);
        let all_mset = head(col);
        let macs = tail(col);
        let hm = xa_umac_index_helpers_in(forms, None, None, allow_pre);
        let sp = xa_umac_split_ready(macs, all_mset, head(hm), tail(hm), None, None, cons(None, None), None);
        let ready = nth(0, sp);
        let helpers = nth(2, sp);
        if ready.is_none() {
            cons(
                None,
                "Macro dependency cycle: no defmacro can compile without expanding another active defmacro"
            )
        } else {
            let _xchk1 = xa_umac_chk_no_xam_in(ready, allow_pre);
            let _xchk2 = xa_umac_chk_no_xam_in(helpers, allow_pre);
            let mac_fns = xa_umac_compile_ready(ready, 0, None, None, None, None);
            let walker = xa_std_parse_lisp(xa_umac_walker_src());
            let bundle = xa_append_fast(helpers, xa_append_fast(mac_fns, walker));
            let rset = xa_umac_ready_set(ready, None);
            let part = xa_umac_partition(forms, rset, 0, None, None);
            let smgs = xa_umac_mg_uniq_loop(vec![forms], None, None);
            let bres = xa_umac_exec_batches(bundle, tail(part), start_id, 0, None, true, 512, left, rset, smgs);
            if head(bres).is_none() {
                bres
            } else {
                let bo = tail(bres);
                let nforms = xa_umac_splice_skel(head(part), nth(0, bo), None);
                let nid = nth(1, bo);
                xa_xao_run_base_waves(nforms, base_mset, nid, (pass_num + 1), allow_pre, nth(3, bo))
            }
        }
    }
}

/// Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units.
// !caps: !jit
pub fn xa_xao_expand_priv_mod_macs(um: Val, mod_exps: Val) -> Val {
    let sp = xa_xao_split_unit_macs(um, mod_exps, None, None, None);
    let pmacs = nth(0, sp);
    let emacs = nth(1, sp);
    let others = nth(2, sp);
    if pmacs.is_none() {
        um
    } else {
        let pmset = head(xa_umac_collect_macros(pmacs, None, None));
        if (al_or(xa_umac_mentions_any(emacs, pmset), || xa_umac_mentions_any(others, pmset))).is_none() {
            um
        } else {
            let start_id = (xa_umac_max_mg_loop(vec![um], 0) + 1);
            let comb = xa_append_fast(pmacs, cons(vec![sym("__xa_xao_unit_sep__")], xa_append_fast(others, emacs)));
            let res = xa_xao_run_base_waves(comb, pmset, start_id, 0, None, xa_umac_total_fuel());
            if head(res).is_none() {
                panic!("{}", concat("Macro expansion error: ", tail(res)));
            } else {
                let new_after = xa_xao_after_sep(tail(res));
                xa_append_fast(pmacs, new_after)
            }
        }
    }
}

/// Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction.
pub fn xa_xao_index_unit_helpers(forms: Val, uid: Val, rmap: Val, hmap: Val, tmap: Val, priv_raw: Val, pub_raw: Val) -> Val {
    if forms.is_none() {
        vec![hmap, tmap, cons(priv_raw, pub_raw)]
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xa_proper_list_p(f)) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (xa_list_len(f) >= 4) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                let sig = xa_split_defun_sig(tail(tail(tail(f))));
                if al_truthy(nth(2, sig)) {
                    xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
                } else {
                    let orig_nm = string_downcase((xa_def_hdr_name(nth(1, f))).to_string());
                    let is_pub = ((hn == "def") || (hn == "defun"));
                    let is_mod_priv = (is_pub.is_none() && (string_find(orig_nm, "/", 0) >= 0));
                    let nf = xa_xao_arw_def_form(f, rmap);
                    let nfn = xa_def_hdr_name(nth(1, nf));
                    let nm = string_downcase(nfn.to_string());
                    let entry = vec![uid, orig_nm, nth(2, f), nfn];
                    let pr1 = if (al_truthy(is_pub) || al_truthy(is_mod_priv)) {
                        priv_raw
                    } else {
                        xa_avl_put(concat(uid.to_string(), concat(":", orig_nm)), entry, priv_raw)
                    };
                    let pu1 = (if al_truthy(is_pub) { xa_avl_put(orig_nm, entry, pub_raw) } else { pub_raw });
                    xa_xao_index_unit_helpers(tail(forms), uid, rmap, xa_avl_put(nm, cons(uid, nf), hmap), tmap, pr1, pu1)
                }
            } else if (((hn == "struct") || (hn == "defstruct")) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sn = nth(0, hinfo);
                let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                let fields = xa_mac_struct_fields_in_with(f, None, tpset);
                let tagf = cons(uid, f);
                let h1 = xa_avl_put(concat("make-", sn), tagf, xa_avl_put(concat(sn, "-p"), tagf, hmap));
                let h2 = xa_umac_add_struct_ops(sn, fields, tagf, h1);
                let t1 = xa_avl_put(sn, tagf, tmap);
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            } else if ((hn == "data") &&
                (xa_list_len(f) >= 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tn = nth(0, hinfo);
                let tagf = cons(uid, f);
                let h1 = xa_avl_put(concat(tn, "-p"), tagf, hmap);
                let h2 = xa_umac_add_data_ops(tail(tail(f)), tagf, h1);
                let t1 = xa_avl_put(tn, tagf, tmap);
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, h2, t1, priv_raw, pub_raw)
            } else if ((hn == "type") &&
                (xa_list_len(f) == 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Type error");
                let tn = nth(0, hinfo);
                let tagf = cons(uid, f);
                let t1 = xa_avl_put(tn, tagf, tmap);
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, t1, priv_raw, pub_raw)
            } else {
                xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
            }
        } else {
            xa_xao_index_unit_helpers(tail(forms), uid, rmap, hmap, tmap, priv_raw, pub_raw)
        }
    }
}

/// Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed.
pub fn xa_xao_collect_unit_macs(forms: Val, uid: Val, mod_exps: Val, rmap: Val, mset: Val, macs_acc: Val) -> Val {
    if forms.is_none() {
        cons(mset, macs_acc)
    } else {
        let f = head(forms);
        if al_truthy(xa_umac_form_is_defmacro_p(f)) {
            if (xa_proper_list_p(f).is_none() || (xa_list_len(f) < 4) || (symbolp(nth(1, f))).is_none()) {
                panic!("{}", "Malformed defmacro: expected (defmacro name (params...) body...)");
            } else {
                let mnm = string_downcase((nth(1, f)).to_string());
                let body = tail(tail(tail(f)));
                if al_truthy(xa_umac_reserved_p(mnm)) {
                    panic!("{}", concat("Cannot define defmacro with reserved name: ", mnm));
                } else if (!(xa_avl_get(mnm, mset)).is_none()) {
                    panic!("{}", concat("Duplicate defmacro: ", mnm));
                } else if (pairp(tail(body)) && al_truthy(xa_umac_cap_spec_p(head(body)))) {
                    panic!("{}", concat("defmacro must be pure; capability annotations are not allowed on ", mnm));
                } else {
                    let _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm);
                    if al_truthy(xa_xao_mac_exported_p(f, mod_exps)) {
                        let nf = xa_xao_arw_mac_form(f, rmap);
                        xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, true, mset), cons(cons(uid, nf), macs_acc))
                    } else {
                        xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)
                    }
                }
            }
        } else {
            xa_xao_collect_unit_macs(tail(forms), uid, mod_exps, rmap, mset, macs_acc)
        }
    }
}

/// Collect global type headers before the macro pass flattens any unit's modules.
pub fn xa_xao_prescan_types(units: Val, acc: Val) -> Val {
    if units.is_none() {
        acc
    } else {
        xa_xao_prescan_types(tail(units), xa_mod_prescan_types(head(units), acc))
    }
}

/// Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps.
// !caps: !jit
pub fn xa_xao_pass1_units(units: Val, uid: Val, pub_rmap: Val, uinfo_acc: Val, outer_types: Val) -> Val {
    if units.is_none() {
        cons(pub_rmap, reverse(uinfo_acc))
    } else {
        let u0 = xa_norm_vec_lits(head(units));
        let _chk1 = xa_check_no_internal_syms_only(u0);
        let _chk2 = xa_mod_chk_nested_modimp(u0);
        let _chk3 = xa_umac_chk_no_xam_pre_only(u0);
        let hasm = xa_mod_has_forms_p(u0);
        let mod_exps = (if al_truthy(hasm) { xa_xao_unit_mod_exports(u0, None) } else { None });
        let um0 = if al_truthy(hasm) {
            xa_mod_enforce_privs(xa_expand_modules_with_types(u0, outer_types))
        } else {
            u0
        };
        let um = (if al_truthy(hasm) { xa_xao_expand_priv_mod_macs(um0, mod_exps) } else { um0 });
        let priv_rmap = xa_xao_collect_priv_rmap(um, uid, None);
        let pub_rmap1 = xa_xao_collect_pub_rmap(um, uid, pub_rmap);
        xa_xao_pass1_units(tail(units), (uid + 1), pub_rmap1, cons(vec![uid, mod_exps, um, priv_rmap], uinfo_acc), outer_types)
    }
}

/// Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros.
pub fn xa_xao_pass2_units(uinfos: Val, pub_rmap: Val, mset: Val, macs_acc: Val, hmap: Val, tmap: Val, raw_pair: Val, rmaps_acc: Val) -> Val {
    if uinfos.is_none() {
        vec![reverse(macs_acc), hmap, tmap, raw_pair, rmaps_acc]
    } else {
        let ui = head(uinfos);
        let uid = nth(0, ui);
        let mod_exps = nth(1, ui);
        let um = nth(2, ui);
        let priv_rmap = nth(3, ui);
        let rmap = xa_xao_merge_avl(priv_rmap, pub_rmap);
        let hr = xa_xao_index_unit_helpers(um, uid, rmap, hmap, tmap, head(raw_pair), tail(raw_pair));
        let mr = xa_xao_collect_unit_macs(um, uid, mod_exps, rmap, mset, macs_acc);
        xa_xao_pass2_units(tail(uinfos), pub_rmap, head(mr), tail(mr), nth(0, hr), nth(1, hr), nth(2, hr), xa_avl_put(uid.to_string(), rmap, rmaps_acc))
    }
}

/// Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map.
pub fn xa_xao_index_mac_map(tmacs: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mf = tail(head(tmacs));
        let mnm = string_downcase((nth(1, mf)).to_string());
        xa_xao_index_mac_map(tail(tmacs), xa_avl_put(mnm, mf, acc))
    }
}

/// Linear membership test checking whether `target` occurs in a list of lowercase symbol strings.
pub fn xa_xao_sym_in_list_p(target: String, xs: XaCompStrList) -> bool {
    if xs.is_none() {
        None
    } else if (head(xs) == target) {
        true
    } else {
        xa_xao_sym_in_list_p(target, tail(xs))
    }
}

/// Filter symbols down to ADT constructors registered in the unit-tagged helper map.
pub fn xa_xao_filter_tagged_data_syms(syms: Val, hmap: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        let nm = head(syms);
        let hit = xa_avl_get(nm, hmap);
        if ((!hit.is_none()) &&
            pairp(tail(hit)) &&
            pairp(tail(tail(hit))) &&
            symbolp(head(tail(tail(hit)))) &&
            (string_downcase(head(tail(tail(hit))).to_string()) == "data")) {
            xa_xao_filter_tagged_data_syms(tail(syms), hmap, cons(cons(None, nm), acc))
        } else {
            xa_xao_filter_tagged_data_syms(tail(syms), hmap, acc)
        }
    }
}

/// Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`).
pub fn xa_xao_seed_mac_syms(tmacs: Val, hmap: Val, tmap: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mf = tail(head(tmacs));
        let body = tail(tail(tail(mf)));
        let mlex = xa_umac_bind_ps_avl(nth(2, mf), None);
        let bsyms = xa_umac_scan_eval_syms(xa_umac_push_lex_list(body, mlex, None), None);
        let all_s = xa_umac_all_syms_loop(vec![body], None);
        let acc0 = xa_umac_tag_val_syms(bsyms, acc);
        let acc1 = xa_xao_filter_tagged_data_syms(all_s, hmap, acc0);
        let acc1b = xa_umac_filter_type_syms(all_s, tmap, acc1);
        let acc2 = if al_truthy(xa_xao_sym_in_list_p("defmacro", all_s)) {
            xa_umac_tag_val_syms(all_s, acc1b)
        } else {
            acc1b
        };
        xa_xao_seed_mac_syms(tail(tmacs), hmap, tmap, acc2)
    }
}

/// Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form.
pub fn xa_xao_tagged_extra_syms(hf: Val, hmap: Val) -> Val {
    let hhd = string_downcase(head(hf).to_string());
    if ((hhd == "struct") || (hhd == "defstruct")) {
        xa_umac_struct_field_type_syms(tail(tail(hf)), None)
    } else if (hhd == "data") {
        xa_umac_data_var_type_syms(tail(tail(hf)), None)
    } else if (hhd == "type") {
        xa_umac_tag_type_syms(xa_umac_all_syms_loop(vec![nth(2, hf)], None), None)
    } else if ((hhd == "def") || (hhd == "defun") || (hhd == "def-") || (hhd == "defun-local")) {
        let sig = xa_split_defun_sig(tail(tail(tail(hf))));
        let hlex = xa_umac_bind_ps_avl(nth(2, hf), None);
        let ts1 = xa_umac_param_type_syms(nth(2, hf), None);
        let ts2 = (if al_truthy(head(sig)) { xa_umac_ret_type_syms(nth(1, sig), ts1) } else { ts1 });
        let rstk0 = xa_umac_param_ref_evals(nth(2, hf), hlex, None);
        let rstk = (if al_truthy(head(sig)) { xa_umac_ret_ref_evals(nth(1, sig), hlex, rstk0) } else { rstk0 });
        let rsyms = xa_umac_tag_val_syms(xa_umac_scan_eval_syms(rstk, None), ts2);
        let hbody = nth(4, sig);
        xa_xao_filter_tagged_data_syms(xa_umac_all_syms_loop(vec![hbody], None), hmap, rsyms)
    } else {
        None
    }
}

/// Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros.
pub fn xa_xao_reach_all(todo: Val, hmap: Val, tmap: Val, mmap: Val, vseen: Val, tseen: Val, mseen: Val, facc: Val) -> Val {
    if todo.is_none() {
        reverse(facc)
    } else {
        let it = head(todo);
        let is_treq = head(it);
        let nm = tail(it);
        let rem = tail(todo);
        if al_truthy(is_treq) {
            let tvis = head(tseen);
            let temit = tail(tseen);
            if (!(xa_avl_get(nm, tvis)).is_none()) {
                xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            } else {
                let hit = xa_avl_get(nm, tmap);
                if hit.is_none() {
                    xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, cons(xa_avl_put(nm, true, tvis), temit), mseen, facc)
                } else {
                    let tagf = tail(hit);
                    let uid = head(tagf);
                    let hf = tail(tagf);
                    let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                    let tkey = concat(uid.to_string(), concat(":", hnm0));
                    let already = (!(xa_avl_get(tkey, temit)).is_none());
                    let tseen1 = cons(xa_avl_put(nm, true, tvis), xa_avl_put(tkey, true, temit));
                    let facc1 = (if al_truthy(already) { facc } else { cons(tagf, facc) });
                    let hsyms = (if al_truthy(already) { None } else { xa_xao_tagged_extra_syms(hf, hmap) });
                    xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1)
                }
            }
        } else {
            let vvis = head(vseen);
            let vemit = tail(vseen);
            if (!(xa_avl_get(nm, vvis)).is_none()) {
                xa_xao_reach_all(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
            } else {
                let mhit = xa_avl_get(nm, mmap);
                if ((!mhit.is_none()) && (xa_avl_get(nm, mseen)).is_none()) {
                    let mf = tail(mhit);
                    let msyms = xa_umac_tag_val_syms(xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None), None);
                    xa_xao_reach_all(xa_rev_prepend(msyms, rem), hmap, tmap, mmap, cons(xa_avl_put(nm, true, vvis), vemit), tseen, xa_avl_put(nm, true, mseen), facc)
                } else {
                    let hit = xa_avl_get(nm, hmap);
                    if hit.is_none() {
                        xa_xao_reach_all(rem, hmap, tmap, mmap, cons(xa_avl_put(nm, true, vvis), vemit), tseen, mseen, facc)
                    } else {
                        let tagf = tail(hit);
                        let uid = head(tagf);
                        let hf = tail(tagf);
                        let hhd = string_downcase(head(hf).to_string());
                        let is_type = ((hhd == "struct") || ((hhd == "defstruct") || ((hhd == "data") || (hhd == "type"))));
                        let hnm0 = string_downcase((if pairp(nth(1, hf)) { head(nth(1, hf)) } else { nth(1, hf) }).to_string());
                        let fkey = concat(uid.to_string(), concat(":", hnm0));
                        if al_truthy(is_type) {
                            let tvis = head(tseen);
                            let temit = tail(tseen);
                            let already = (!(xa_avl_get(fkey, temit)).is_none());
                            let vseen1 = cons(xa_avl_put(nm, true, vvis), vemit);
                            let tseen1 = cons(tvis, xa_avl_put(fkey, true, temit));
                            let facc1 = (if al_truthy(already) { facc } else { cons(tagf, facc) });
                            let hsyms = (if al_truthy(already) { None } else { xa_xao_tagged_extra_syms(hf, hmap) });
                            xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1)
                        } else {
                            let already = (!(xa_avl_get(fkey, vemit)).is_none());
                            let vseen1 = cons(xa_avl_put(nm, true, vvis), xa_avl_put(fkey, true, vemit));
                            let facc1 = (if al_truthy(already) { facc } else { cons(tagf, facc) });
                            let is_def = ((hhd == "def") || ((hhd == "defun") || ((hhd == "def-") || (hhd == "defun-local"))));
                            let hbody = if (al_truthy(is_def) && already.is_none()) {
                                nth(4, xa_split_defun_sig(tail(tail(tail(hf)))))
                            } else {
                                None
                            };
                            let hlex = if (al_truthy(is_def) && already.is_none()) {
                                xa_umac_bind_ps_avl(nth(2, hf), None)
                            } else {
                                None
                            };
                            let hsyms0 = if al_truthy(already) {
                                None
                            } else {
                                xa_umac_tag_val_syms(xa_umac_scan_eval_syms(xa_umac_push_lex_list(hbody, hlex, None), None), None)
                            };
                            let hsyms = if al_truthy(already) {
                                None
                            } else {
                                xa_rev_prepend(xa_xao_tagged_extra_syms(hf, hmap), hsyms0)
                            };
                            xa_xao_reach_all(xa_rev_prepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1)
                        }
                    }
                }
            }
        }
    }
}

/// Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units.
pub fn xa_xao_macgen_set(tmacs: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mf = tail(head(tmacs));
        let mnm = string_downcase((nth(1, mf)).to_string());
        let all_s = xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None);
        if al_truthy(xa_xao_sym_in_list_p("defmacro", all_s)) {
            xa_xao_macgen_set(tail(tmacs), xa_avl_put(mnm, true, acc))
        } else {
            xa_xao_macgen_set(tail(tmacs), acc)
        }
    }
}

/// Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested.
pub fn xa_xao_pick_top_calls(forms: Val, mgset: Val, acc: Val) -> Val {
    if forms.is_none() {
        reverse(acc)
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (!(xa_avl_get(string_downcase(head(f).to_string()), mgset)).is_none())) {
            xa_xao_pick_top_calls(tail(forms), mgset, cons(f, acc))
        } else {
            xa_xao_pick_top_calls(tail(forms), mgset, acc)
        }
    }
}

/// Strip leading unit-id tags from `(uid . form)` pairs.
pub fn xa_xao_strip_tags(tforms: Val, acc: Val) -> Val {
    if tforms.is_none() {
        reverse(acc)
    } else {
        xa_xao_strip_tags(tail(tforms), cons(tail(head(tforms)), acc))
    }
}

/// Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit.
pub fn xa_xao_pick_gen_macs(forms: Val, uid: Val, mod_exps: Val, rmap: Val, mset: Val, acc: Val) -> Val {
    if forms.is_none() {
        cons(mset, acc)
    } else {
        let f = head(forms);
        if al_truthy(xa_umac_form_is_defmacro_p(f)) {
            if (xa_proper_list_p(f).is_none() || (xa_list_len(f) < 4) || (symbolp(nth(1, f))).is_none()) {
                panic!("{}", "Malformed defmacro: expected (defmacro name (params...) body...)");
            } else {
                let mnm = string_downcase((nth(1, f)).to_string());
                let body = tail(tail(tail(f)));
                if al_truthy(xa_umac_reserved_p(mnm)) {
                    panic!("{}", concat("Cannot define defmacro with reserved name: ", mnm));
                } else if (!(xa_avl_get(mnm, mset)).is_none()) {
                    panic!("{}", concat("Duplicate defmacro: ", mnm));
                } else if (pairp(tail(body)) && al_truthy(xa_umac_cap_spec_p(head(body)))) {
                    panic!("{}", concat("defmacro must be pure; capability annotations are not allowed on ", mnm));
                } else {
                    let _pchk = xa_umac_parse_params_loop(nth(2, f), None, None, mnm);
                    if al_truthy(xa_xao_mac_exported_p(f, mod_exps)) {
                        let nf = xa_xao_arw_mac_form(f, rmap);
                        xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, xa_avl_put(mnm, true, mset), cons(cons(uid, nf), acc))
                    } else {
                        xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)
                    }
                }
            }
        } else {
            xa_xao_pick_gen_macs(tail(forms), uid, mod_exps, rmap, mset, acc)
        }
    }
}

/// Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s.
// !caps: !jit
pub fn xa_xao_harvest_macgen_units(uinfos: Val, mgset: Val, base_forms: Val, base_mset: Val, rmaps: Val, mset: Val, acc: Val) -> Val {
    if uinfos.is_none() {
        acc
    } else {
        let ui = head(uinfos);
        let uid = nth(0, ui);
        let mod_exps = nth(1, ui);
        let uforms = nth(2, ui);
        let calls = xa_xao_pick_top_calls(uforms, mgset, None);
        if calls.is_none() {
            xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, mset, acc)
        } else {
            let start_id = (xa_umac_max_mg_loop(vec![base_forms, calls], 0) + 1);
            let combined = xa_append_fast(base_forms, cons(vec![sym("__xa_xao_unit_sep__")], calls));
            let res = xa_xao_run_base_waves(combined, base_mset, start_id, 0, true, xa_umac_total_fuel());
            if head(res).is_none() {
                panic!("{}", concat("Macro expansion error: ", tail(res)));
            } else {
                let out = xa_xao_after_sep(tail(res));
                let rhit = xa_avl_get(uid.to_string(), rmaps);
                let urmap = (if rhit.is_none() { None } else { tail(rhit) });
                let pk = xa_xao_pick_gen_macs(out, uid, mod_exps, urmap, mset, acc);
                xa_xao_harvest_macgen_units(tail(uinfos), mgset, base_forms, base_mset, rmaps, head(pk), tail(pk))
            }
        }
    }
}

/// Strip type/refinement wrappers from a parameter list to build forwarding alias definitions.
pub fn xa_xao_param_names_only(ps: Val, acc: Val) -> Val {
    if pairp(ps).is_none() {
        reverse(acc)
    } else {
        let p = head(ps);
        xa_xao_param_names_only(tail(ps), cons((if pairp(p) { head(p) } else { p }), acc))
    }
}

/// Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros.
pub fn xa_xao_collect_mg_pub_syms(syms: Val, pub_raw: Val, seen: Val, extra_todo: Val, aliases: Val) -> Val {
    if syms.is_none() {
        vec![seen, extra_todo, aliases]
    } else {
        let nm = head(syms);
        if (!(xa_avl_get(nm, seen)).is_none()) {
            xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
        } else {
            let hit = xa_avl_get(nm, pub_raw);
            if hit.is_none() {
                xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, seen, extra_todo, aliases)
            } else {
                let info = tail(hit);
                let huid = nth(0, info);
                let onm = nth(1, info);
                let ps = xa_xao_param_names_only(nth(2, info), None);
                let msym = nth(3, info);
                let fdef = vec![sym("def"), string_to_symbol(onm), ps, cons(msym, ps)];
                let aitem = vec![sym("xao-pre-alias"), huid, onm, fdef];
                xa_xao_collect_mg_pub_syms(tail(syms), pub_raw, xa_avl_put(nm, true, seen), cons(cons(None, string_downcase(msym.to_string())), extra_todo), cons(aitem, aliases))
            }
        }
    }
}

/// Collect public helper forwarding aliases across all macro-generating macros.
pub fn xa_xao_collect_mg_pub(tmacs: Val, mgset: Val, pub_raw: Val, seen: Val, extra_todo: Val, aliases: Val) -> Val {
    if tmacs.is_none() {
        vec![seen, extra_todo, aliases]
    } else {
        let tm = head(tmacs);
        let mf = tail(tm);
        let mnm = string_downcase((nth(1, mf)).to_string());
        if (xa_avl_get(mnm, mgset)).is_none() {
            xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, seen, extra_todo, aliases)
        } else {
            let all_s = xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None);
            let r = xa_xao_collect_mg_pub_syms(all_s, pub_raw, seen, extra_todo, aliases);
            xa_xao_collect_mg_pub(tail(tmacs), mgset, pub_raw, nth(0, r), nth(1, r), nth(2, r))
        }
    }
}

/// Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros.
pub fn xa_xao_collect_mg_priv_syms(syms: Val, muid: Val, priv_raw: Val, pub_raw: Val, seen: Val, priv_owners: Val, extra_todo: Val, aliases: Val) -> Val {
    if syms.is_none() {
        vec![seen, priv_owners, extra_todo, aliases]
    } else {
        let nm = head(syms);
        let phit = xa_avl_get(concat(muid.to_string(), concat(":", nm)), priv_raw);
        if (phit.is_none() || (!(xa_avl_get(nm, pub_raw)).is_none())) {
            xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        } else {
            let info = tail(phit);
            let huid = nth(0, info);
            let ohit = xa_avl_get(nm, priv_owners);
            if ((!ohit.is_none()) && (!(tail(ohit) == huid))) {
                panic!("{}", concat("Ambiguous cross-unit private macro-generator helper: ", nm));
            } else if (!(xa_avl_get(nm, seen)).is_none()) {
                xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
            } else {
                let onm = nth(1, info);
                let ps = xa_xao_param_names_only(nth(2, info), None);
                let msym = nth(3, info);
                let fdef = vec![sym("def"), string_to_symbol(onm), ps, cons(msym, ps)];
                let aitem = vec![sym("xao-pre-alias"), huid, onm, fdef];
                xa_xao_collect_mg_priv_syms(tail(syms), muid, priv_raw, pub_raw, xa_avl_put(nm, true, seen), xa_avl_put(nm, huid, priv_owners), cons(cons(None, string_downcase(msym.to_string())), extra_todo), cons(aitem, aliases))
            }
        }
    }
}

/// Collect private helper forwarding aliases across all macro-generating macros.
pub fn xa_xao_collect_mg_priv(tmacs: Val, mgset: Val, priv_raw: Val, pub_raw: Val, seen: Val, priv_owners: Val, extra_todo: Val, aliases: Val) -> Val {
    if tmacs.is_none() {
        cons(extra_todo, reverse(aliases))
    } else {
        let tm = head(tmacs);
        let muid = head(tm);
        let mf = tail(tm);
        let mnm = string_downcase((nth(1, mf)).to_string());
        if (xa_avl_get(mnm, mgset)).is_none() {
            xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases)
        } else {
            let all_s = xa_umac_all_syms_loop(vec![tail(tail(tail(mf)))], None);
            let r = xa_xao_collect_mg_priv_syms(all_s, muid, priv_raw, pub_raw, seen, priv_owners, extra_todo, aliases);
            xa_xao_collect_mg_priv(tail(tmacs), mgset, priv_raw, pub_raw, nth(0, r), nth(1, r), nth(2, r), nth(3, r))
        }
    }
}

/// Collect both public and private forwarding aliases needed by macro-generating macros.
pub fn xa_xao_collect_mg_aliases(tmacs: Val, mgset: Val, priv_raw: Val, pub_raw: Val) -> Val {
    let pr = xa_xao_collect_mg_pub(tmacs, mgset, pub_raw, None, None, None);
    xa_xao_collect_mg_priv(tmacs, mgset, priv_raw, pub_raw, nth(0, pr), None, nth(1, pr), nth(2, pr))
}

/// Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering.
pub fn xa_xao_wrap_pre_items(tforms: Val, acc: Val) -> Val {
    if tforms.is_none() {
        reverse(acc)
    } else {
        let it = head(tforms);
        xa_xao_wrap_pre_items(tail(tforms), cons(vec![sym("xao-pre-item"), head(it), tail(it)], acc))
    }
}

/// Build an AVL set of lowercase macro names from unit-tagged macro records.
pub fn xa_xao_mac_names_set(tmacs: Val, acc: Val) -> Val {
    if tmacs.is_none() {
        acc
    } else {
        let mnm = string_downcase((nth(1, tail(head(tmacs)))).to_string());
        xa_xao_mac_names_set(tail(tmacs), xa_avl_put(mnm, true, acc))
    }
}

/// Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol.
pub fn xa_xao_mangled_orig_name(s: Val) -> Val {
    let low = string_downcase(s);
    let n = low.len();
    if al_truthy(xa_umac_xam_pre_p(low)) {
        let us = string_find(low, "_", 7);
        if ((us > 7) && ((us + 1) < n)) {
            (&low[(us + 1)..n] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    } else {
        None
    }
}

/// Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units.
pub fn xa_xao_collect_pub_aliases(helpers: Val, pub_raw: Val, seen: Val, acc: Val) -> Val {
    if helpers.is_none() {
        cons(seen, reverse(acc))
    } else {
        let it = head(helpers);
        let hf = tail(it);
        if al_truthy(xa_xao_is_mangled_helper_p(hf)) {
            let onm = xa_xao_mangled_orig_name((xa_def_hdr_name(nth(1, hf))).to_string());
            if (onm.is_none() || (!(xa_avl_get(onm, seen)).is_none())) {
                xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
            } else {
                let hit = xa_avl_get(onm, pub_raw);
                if (hit.is_none() || (!(nth(0, tail(hit)) == head(it)))) {
                    xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
                } else {
                    let info = tail(hit);
                    let huid = nth(0, info);
                    let ps = xa_xao_param_names_only(nth(2, info), None);
                    let msym = nth(3, info);
                    let fdef = vec![sym("def"), string_to_symbol(onm), ps, cons(msym, ps)];
                    let aitem = vec![sym("xao-pre-alias"), huid, onm, fdef];
                    xa_xao_collect_pub_aliases(tail(helpers), pub_raw, xa_avl_put(onm, true, seen), cons(aitem, acc))
                }
            }
        } else {
            xa_xao_collect_pub_aliases(tail(helpers), pub_raw, seen, acc)
        }
    }
}

/// Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object.
pub fn xa_xao_pre_type_entries(keys: Val, types: Val, acc: Val) -> Val {
    if keys.is_none() {
        reverse(acc)
    } else {
        let key = head(keys);
        xa_xao_pre_type_entries(tail(keys), types, cons(vec![key, tail(xa_avl_get(key, types))], acc))
    }
}

/// Include the header lookup in the prelude so its consumer uses the same struct field syntax as prelude extraction.
// !caps: !jit
pub fn xa_xao_macro_prelude(units: Val) -> Val {
    let outer_types = xa_xao_prescan_types(units, None);
    let items = xa_xao_macro_prelude_with_types(units, outer_types);
    if (al_truthy(items) && al_truthy(outer_types)) {
        cons(
            vec![
                sym("xao-pre-types"),
                xa_xao_pre_type_entries(xa_avl_keys_stk(vec![outer_types], None), outer_types, None)
            ],
            items
        )
    } else {
        items
    }
}

/// Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds.
// !caps: !jit
pub fn xa_xao_macro_prelude_with_types(units: Val, outer_types: Val) -> Val {
    let p1 = xa_xao_pass1_units(units, 0, None, None, outer_types);
    let pub_rmap = head(p1);
    let uinfos = tail(p1);
    let p2 = xa_xao_pass2_units(uinfos, pub_rmap, None, None, None, None, cons(None, None), None);
    let tmacs0 = nth(0, p2);
    let hmap = nth(1, p2);
    let tmap = nth(2, p2);
    let raw_pair = nth(3, p2);
    let priv_raw = head(raw_pair);
    let pub_raw = tail(raw_pair);
    let rmaps = nth(4, p2);
    if tmacs0.is_none() {
        None
    } else {
        let mmap0 = xa_xao_index_mac_map(tmacs0, None);
        let todo0 = xa_xao_seed_mac_syms(tmacs0, hmap, tmap, None);
        let helpers0 = xa_xao_reach_all(todo0, hmap, tmap, mmap0, cons(None, None), cons(None, None), None, None);
        let mgset = xa_xao_macgen_set(tmacs0, None);
        if mgset.is_none() {
            let pal = xa_xao_collect_pub_aliases(helpers0, pub_raw, None, None);
            let items = xa_xao_wrap_pre_items(xa_append_fast(helpers0, tmacs0), None);
            xa_append_fast(items, tail(pal))
        } else {
            let alr = xa_xao_collect_mg_aliases(tmacs0, mgset, priv_raw, pub_raw);
            let al_todo = head(alr);
            let mg_aliases = tail(alr);
            let base_forms = xa_append_fast(xa_xao_strip_tags(helpers0, None), xa_xao_strip_tags(tmacs0, None));
            let mset0 = xa_xao_mac_names_set(tmacs0, None);
            let extra_tmacs = xa_xao_harvest_macgen_units(uinfos, mgset, base_forms, mset0, rmaps, mset0, None);
            let tmacs1 = (if extra_tmacs.is_none() { tmacs0 } else { xa_append_fast(tmacs0, reverse(extra_tmacs)) });
            let mmap1 = xa_xao_index_mac_map(tmacs1, None);
            let todo1 = xa_rev_prepend(al_todo, xa_xao_seed_mac_syms(tmacs1, hmap, tmap, None));
            let helpers1 = xa_xao_reach_all(todo1, hmap, tmap, mmap1, cons(None, None), cons(None, None), None, None);
            let mg_seen = xa_xao_alias_names_set(mg_aliases, None);
            let pal = xa_xao_collect_pub_aliases(helpers1, pub_raw, mg_seen, None);
            let items = xa_xao_wrap_pre_items(xa_append_fast(helpers1, tmacs1), None);
            xa_append_fast(items, xa_append_fast(mg_aliases, tail(pal)))
        }
    }
}

/// Validate that every entry in `srcs` is a string and count the list length before parallel parsing.
pub fn xa_xao_check_unit_srcs(srcs: Val, n: Val) -> Val {
    if srcs.is_none() {
        n
    } else if pairp(srcs).is_none() {
        panic!("{}", "Malformed XAO unit source entry");
    } else if stringp(head(srcs)).is_none() {
        panic!("{}", "Malformed XAO unit source entry");
    } else {
        xa_xao_check_unit_srcs(tail(srcs), al_wrap((n + 1)))
    }
}

/// Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200.
pub fn xa_xao_parse_unit_worker(s: Val) -> Val {
    let parsed = xa_std_parse_lisp(s);
    if al_truthy(xa_ast_exceeds_depth_p(parsed, 200)) {
        sym("__xa_deep_unit")
    } else {
        parsed
    }
}

/// Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread.
pub fn xa_xao_vec_to_list_rev(v: Val, srcv: Val, i: Val, acc: Val) -> Val {
    if (i < 0) {
        acc
    } else {
        let it = al_at(v, i);
        let val = (if al_eq(it, sym("__xa_deep_unit")) { xa_std_parse_lisp(al_at(srcv, i)) } else { it });
        xa_xao_vec_to_list_rev(v, srcv, al_wrap((i - 1)), cons(val, acc))
    }
}

/// Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units.
pub fn xa_xao_parse_unit_srcs(srcs: Val, acc: Val) -> Val {
    if (acc.is_none() && pairp(srcs)) {
        let n = xa_xao_check_unit_srcs(srcs, 0);
        if (n >= 4) {
            let srcv = xa_air_list_to_vec(srcs);
            let pv = pmap_vec(xa_xao_parse_unit_worker, srcv);
            xa_xao_vec_to_list_rev(pv, srcv, al_wrap((pv.len() - 1)), None)
        } else {
            xa_xao_parse_unit_srcs_seq(srcs, None)
        }
    } else {
        xa_xao_parse_unit_srcs_seq(srcs, acc)
    }
}

/// Sequential fallback parsing unit source strings into S-expression lists.
pub fn xa_xao_parse_unit_srcs_seq(srcs: Val, acc: Val) -> Val {
    if srcs.is_none() {
        reverse(acc)
    } else if pairp(srcs).is_none() {
        panic!("{}", "Malformed XAO unit source entry");
    } else {
        let s = head(srcs);
        if stringp(s).is_none() {
            panic!("{}", "Malformed XAO unit source entry");
        } else {
            xa_xao_parse_unit_srcs_seq(tail(srcs), cons(xa_std_parse_lisp(s), acc))
        }
    }
}

/// Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings.
// !caps: !jit
pub fn xa_xao_macro_prelude_srcs(unit_srcs: Val) -> Val {
    xa_xao_macro_prelude(xa_xao_parse_unit_srcs(unit_srcs, None))
}

/// Build an AVL set of original function names covered by a list of `xao-pre-alias` items.
pub fn xa_xao_alias_names_set(aliases: Val, acc: Val) -> Val {
    if aliases.is_none() {
        acc
    } else {
        xa_xao_alias_names_set(tail(aliases), xa_avl_put(nth(2, head(aliases)), true, acc))
    }
}

/// Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`.
pub fn xa_xao_after_sep(forms: Val) -> Val {
    if forms.is_none() {
        panic!("{}", "Internal error: XAO macro unit separator missing");
    } else {
        let f = head(forms);
        if (pairp(f) &&
            symbolp(head(f)) &&
            (string_downcase(head(f).to_string()) == "__xa_xao_unit_sep__")) {
            tail(forms)
        } else {
            xa_xao_after_sep(tail(forms))
        }
    }
}

/// Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases.
pub fn xa_xao_unit_fn_names(forms: Val, acc: Val) -> Val {
    if forms.is_none() {
        acc
    } else {
        let f = head(forms);
        if (pairp(f) && al_truthy(xa_proper_list_p(f)) && symbolp(head(f)) && pairp(tail(f))) {
            let hn = string_downcase(head(f).to_string());
            if (((hn == "def") || (hn == "defun") || (hn == "def-") || (hn == "defun-local")) &&
                (!(xa_def_hdr_name(nth(1, f))).is_none())) {
                xa_xao_unit_fn_names(tail(forms), xa_avl_put(string_downcase((xa_def_hdr_name(nth(1, f))).to_string()), true, acc))
            } else if (((hn == "struct") || (hn == "defstruct")) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Struct error");
                let sn = nth(0, hinfo);
                let tpset = xa_str_list_to_avl(nth(2, hinfo), None);
                let fields = xa_mac_struct_fields_in_with(f, None, tpset);
                let __th_1 = xa_avl_put(concat("make-", sn), true, xa_avl_put(concat(sn, "-p"), true, acc));
                let __th_2 = xa_umac_add_struct_ops(sn, fields, true, __th_1);
                xa_xao_unit_fn_names(tail(forms), __th_2)
            } else if ((hn == "data") &&
                (xa_list_len(f) >= 3) &&
                (symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(head(nth(1, f)))))) {
                let hinfo = xa_parse_type_hdr(nth(1, f), "Data error");
                let tn = nth(0, hinfo);
                let __th_1 = acc;
                let __th_2 = xa_avl_put(concat(tn, "-p"), true, __th_1);
                let __th_3 = xa_umac_add_data_ops(tail(tail(f)), true, __th_2);
                xa_xao_unit_fn_names(tail(forms), __th_3)
            } else {
                xa_xao_unit_fn_names(tail(forms), acc)
            }
        } else {
            xa_xao_unit_fn_names(tail(forms), acc)
        }
    }
}

/// Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition.
pub fn xa_xao_is_mangled_helper_p(f: Val) -> Val {
    let fn_ = if (pairp(f) &&
            symbolp(head(f)) &&
            pairp(tail(f)) &&
            (string_downcase(head(f).to_string()) == "def")) {
        xa_def_hdr_name(nth(1, f))
    } else {
        None
    };
    (if (!fn_.is_none()) { xa_umac_xam_pre_p(fn_.to_string()) } else { None })
}

/// Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases.
pub fn xa_xao_extract_other_prelude(pitems: Val, uid_str: Val, ufn_names: Val, acc: Val) -> Val {
    if pitems.is_none() {
        reverse(acc)
    } else {
        let it = head(pitems);
        if (pairp(it) && al_truthy(xa_proper_list_p(it)) && symbolp(head(it))) {
            let tag = string_downcase(head(it).to_string());
            if ((tag == "xao-pre-item") && (xa_list_len(it) == 3)) {
                let form = nth(2, it);
                if (((nth(1, it)).to_string() == uid_str) && xa_xao_is_mangled_helper_p(form).is_none()) {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                } else {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(form, acc))
                }
            } else if ((tag == "xao-pre-alias") && (xa_list_len(it) == 4)) {
                if (((nth(1, it)).to_string() == uid_str) ||
                    (!(xa_avl_get(string_downcase((nth(2, it)).to_string()), ufn_names)).is_none())) {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, acc)
                } else {
                    xa_xao_extract_other_prelude(tail(pitems), uid_str, ufn_names, cons(nth(3, it), acc))
                }
            } else {
                panic!("{}", "Malformed XAO macro prelude item");
            }
        } else {
            panic!("{}", "Malformed XAO macro prelude item");
        }
    }
}

/// Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation.
pub fn xa_xao_read_pre_types(entries: Val, acc: Val) -> Val {
    if entries.is_none() {
        acc
    } else if (!pairp(entries)) {
        panic!("{}", "Malformed XAO macro prelude type headers");
    } else {
        let e = head(entries);
        if (pairp(e) &&
            stringp(head(e)) &&
            pairp(tail(e)) &&
            tail(tail(e)).is_none() &&
            numberp(nth(1, e)) &&
            al_truthy(xa_fixnum_fits(nth(1, e))) &&
            (nth(1, e) >= 0)) {
            xa_xao_read_pre_types(tail(entries), xa_avl_put(string_downcase(head(e)), nth(1, e), acc))
        } else {
            panic!("{}", "Malformed XAO macro prelude type header");
        }
    }
}

/// Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers.
// !caps: !jit
pub fn xa_xao_expand_unit(unit_forms: Val, prelude_items: Val, unit_idx_str: Val) -> Val {
    let uforms = xa_norm_vec_lits(unit_forms);
    let prelude = xa_norm_vec_lits(prelude_items);
    let _chk1 = xa_check_no_internal_syms_only(uforms);
    let _chk2 = xa_check_no_internal_syms_only(prelude);
    let has_types = (pairp(prelude) && (pairp(head(prelude)) && (head(head(prelude)) == sym("xao-pre-types"))));
    let _thdr = if (al_truthy(has_types) && (!(pairp(tail(head(prelude))) && tail(tail(head(prelude))).is_none()))) {
        panic!("{}", "Malformed XAO macro prelude type headers")
    } else {
        true
    };
    let outer_types = (if al_truthy(has_types) { xa_xao_read_pre_types(nth(1, head(prelude)), None) } else { None });
    let pitems = (if al_truthy(has_types) { tail(prelude) } else { prelude });
    let _chk3 = xa_umac_chk_no_xam_pre_only(uforms);
    let _chk3b = xa_umac_chk_no_xam_defs(uforms);
    let _chk3p = xa_umac_chk_no_xam_in(pitems, true);
    let _nchk = xa_mod_chk_nested_modimp(uforms);
    let hasm = xa_mod_has_forms_p(uforms);
    let umforms = (if al_truthy(hasm) { xa_expand_modules_with_types(uforms, outer_types) } else { uforms });
    let umchk = (if al_truthy(hasm) { xa_mod_enforce_privs(umforms) } else { umforms });
    let ufn_names = xa_xao_unit_fn_names(umchk, None);
    let other_p = xa_xao_extract_other_prelude(pitems, unit_idx_str, ufn_names, None);
    let pcol = xa_umac_collect_macros(other_p, None, None);
    let pmset = head(pcol);
    if (xa_umac_has_defmacro_p(uforms).is_none() &&
        hasm.is_none() &&
        (xa_umac_mentions_any(uforms, pmset)).is_none()) {
        uforms
    } else {
        let _clash0 = xa_umac_chk_fn_macro_clash(umforms, xa_umac_top_macro_names(umforms, None));
        let start_id = (xa_umac_max_mg_loop(vec![other_p, umforms], 0) + 1);
        let combined = xa_append_fast(other_p, cons(vec![sym("__xa_xao_unit_sep__")], umforms));
        let res = xa_umac_run_pass_h(combined, start_id, 0, true, None, xa_umac_total_fuel());
        if head(res).is_none() {
            panic!("{}", concat("Macro expansion error: ", tail(res)));
        } else {
            let uout0 = xa_xao_after_sep(head(tail(res)));
            let hset = tail(tail(res));
            let uout1 = (if al_truthy(hasm) { xa_mod_enforce_privs(xa_mh_strip(uout0)) } else { uout0 });
            let _chk4 = xa_check_no_internal_ops(uout1);
            xa_umac_prune_dead_helpers(uout1, hset)
        }
    }
}

/// Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string.
pub fn xa_air_drv_join_errs(errs: Val, acc: Val) -> Val {
    if errs.is_none() {
        acc
    } else if pairp(errs) {
        let hd = head(errs);
        let s = (if stringp(hd) { hd } else { hd.to_string() });
        let nxt = (if (acc == "") { s } else { xa_cat3(acc, "; ", s) });
        xa_air_drv_join_errs(tail(errs), nxt)
    } else {
        let s = (if stringp(errs) { errs } else { errs.to_string() });
        if (acc == "") {
            s
        } else {
            xa_cat3(acc, "; ", s)
        }
    }
}

/// Convert a legacy compiler type code (`1` -> `i64`, primitive string -> symbol; skip struct/adt/bool/pvec/future/tup/opt) for AIR def reconstruction.
pub fn xa_air_type_code_to_sym(tc: Val) -> Val {
    if (tc.is_none() || (tc == 0) || (tc == "bool") || (tc == "pvec") || (tc == "future")) {
        None
    } else if (tc == 1) {
        sym("i64")
    } else if stringp(tc) {
        if (((tc.len() >= 7) &&
                ((&tc[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "struct:")) ||
            ((tc.len() >= 4) &&
                ((&tc[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "adt:")) ||
            ((tc.len() >= 5) &&
                ((&tc[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "tup:")) ||
            ((tc.len() >= 5) &&
                ((&tc[0..4] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "opt:"))) {
            None
        } else {
            string_to_symbol(tc)
        }
    } else {
        None
    }
}

/// Linear membership test for a string in a capability list.
pub fn xa_air_in_str_list_p(s: Val, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (s == head(xs)) {
        true
    } else {
        xa_air_in_str_list_p(s, tail(xs))
    }
}

/// Synthesize an explicit S-expression runtime type-check predicate for a struct, ADT, or `pvec` annotation lowered to AIR.
pub fn xa_air_struct_guard_expr(var_sym: Val, pt: Val, cmod: Val) -> Val {
    xa_air_l_cmod_struct_guard_expr(var_sym, pt, cmod)
}

/// Wrap a multi-expression function body list in `(progn ...)` (or return its single expression / `nil`).
pub fn xa_air_body_expr(body: Val) -> Val {
    xa_air_l_cmod_body_expr(body)
}

/// Wrap a function body with an explicit runtime struct/ADT return-type check when lowering to AIR.
pub fn xa_air_wrap_ret_guard(body: Val, rtype: Val, cmod: Val) -> Val {
    xa_air_l_cmod_wrap_ret_guard(body, rtype, cmod)
}

/// Pair and reverse parameter names with their declared types for nested guard wrapping.
pub fn xa_air_rev_param_types(params: Val, ptypes: Val, pacc: Val, tacc: Val) -> Val {
    xa_air_l_cmod_rev_param_types(params, ptypes, pacc, tacc)
}

/// Wrap a function body in nested `(if guard ... (__xa_b_error ...))` checks for struct/ADT parameter annotations in AIR.
pub fn xa_air_wrap_param_guards_rev(rparams: Val, rptypes: Val, body: Val, cmod: Val) -> Val {
    xa_air_l_cmod_wrap_param_guards_rev(rparams, rptypes, body, cmod)
}

/// Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`.
pub fn xa_air_pick_top_fn(funs: Val, idx: Val) -> Val {
    let cand = (if (idx == 0) { "__air_top_init" } else { concat("__air_top_init_", idx.to_string()) });
    if (xa_sb_get(cand, funs)).is_none() {
        cand
    } else {
        xa_air_pick_top_fn(funs, al_wrap((idx + 1)))
    }
}

/// Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
/// and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
pub fn xa_air_pick_top_fn_pfx(funs: Val, ext_map: Val, pfx: Val, idx: Val) -> Val {
    let cand = (if (idx == 0) { pfx } else { concat(pfx, concat("_", idx.to_string())) });
    if ((xa_sb_get(cand, funs)).is_none() &&
        (ext_map.is_none() || (xa_sb_get(cand, ext_map)).is_none())) {
        cand
    } else {
        xa_air_pick_top_fn_pfx(funs, ext_map, pfx, al_wrap((idx + 1)))
    }
}

/// Reattach non-struct/non-ADT type annotations onto parameter names for AIR frontend reconstruction.
pub fn xa_air_rebuild_params(params: Val, ptypes: Val, allowbig: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let p = head(params);
        let pt = (if pairp(ptypes) { head(ptypes) } else { 0 });
        let tsym = (if (al_truthy(allowbig) && (pt == 1)) { None } else { xa_air_type_code_to_sym(pt) });
        let item = (if tsym.is_none() { p } else { vec![p, tsym] });
        let npt = (if pairp(ptypes) { tail(ptypes) } else { None });
        xa_air_rebuild_params(tail(params), npt, allowbig, cons(item, acc))
    }
}

/// Format a list of capability names as `!cap` or `(!cap ...)` syntax for AIR def reconstruction.
pub fn xa_air_caps_to_form(dcaps: Val, acc: Val) -> Val {
    if dcaps.is_none() {
        let cs = reverse(acc);
        if tail(cs).is_none() {
            head(cs)
        } else {
            cs
        }
    } else {
        xa_air_caps_to_form(tail(dcaps), cons(string_to_symbol(concat("!", head(dcaps))), acc))
    }
}

/// Check whether any parameter type in `ptypes` needs a reconstructed struct, ADT, or `pvec` runtime guard.
pub fn xa_air_has_struct_param_p(ptypes: Val, cmod: Val) -> Val {
    if ptypes.is_none() {
        None
    } else {
        let pt = head(ptypes);
        if (stringp(pt) && (!(xa_air_struct_guard_expr(sym("p"), pt, cmod)).is_none())) {
            true
        } else {
            xa_air_has_struct_param_p(tail(ptypes), cmod)
        }
    }
}

/// Reconstruct a standalone typed, capability-annotated, guard-wrapped, optionally traced `(def ...)` form for AIR lowering.
pub fn xa_air_reconstruct_def(fname: Val, frec: Val, cmod: Val) -> Val {
    if (fname == "xa-std-lparen") {
        vec![sym("def"), string_to_symbol(fname), None, xa_std_lparen()]
    } else if (fname == "xa-std-rparen") {
        vec![sym("def"), string_to_symbol(fname), None, xa_std_rparen()]
    } else {
        let oparams0 = nth(2, frec);
        let body0 = nth(3, frec);
        let obody1 = (if body0.is_none() { vec![None] } else { body0 });
        let tt = xa_cmod_typtbl(cmod);
        let ftypes = (if tt.is_none() { None } else { head(tt) });
        let fthit = (if ftypes.is_none() { None } else { xa_sb_get(fname, ftypes) });
        let ptypes = (if fthit.is_none() { None } else { head(tail(fthit)) });
        let rtype = (if fthit.is_none() { 0 } else { tail(tail(fthit)) });
        let guard_p = al_or(
            xa_air_l_cmod_has_struct_param_p(ptypes, cmod),
            || (!(xa_air_struct_guard_expr(sym("__air_ret"), rtype, cmod)).is_none())
        );
        let rename_p = (if al_truthy(guard_p) { xa_air_l_cmod_any_reserved_param_p(oparams0) } else { None });
        let params0 = if al_truthy(rename_p) {
            xa_air_l_cmod_guard_fresh_params(oparams0, 0, None)
        } else {
            oparams0
        };
        let body1 = if al_truthy(rename_p) {
            vec![cons(sym("let"), cons(xa_trace_param_bnds(oparams0, params0, None), obody1))]
        } else {
            obody1
        };
        let body2 = xa_air_wrap_ret_guard(body1, rtype, cmod);
        let tfn = xa_cmod_trace_fn(cmod);
        let traced_p = xa_trace_matches_p(tfn, fname);
        let tr = if al_truthy(traced_p) {
            xa_maybe_trace_fn(fname, params0, body2, cmod)
        } else {
            cons(params0, body2)
        };
        let use_params = head(tr);
        let body3 = tail(tr);
        let body = if (xa_air_l_cmod_has_struct_param_p(ptypes, cmod)).is_none() {
            body3
        } else {
            {
                let rp = xa_air_rev_param_types(use_params, ptypes, None, None);
                xa_air_wrap_param_guards_rev(head(rp), tail(rp), body3, cmod)
            }
        };
        let allowbig = xa_body_is_raw_i64_ctor_p(fname, obody1, cmod);
        let tparams = xa_air_rebuild_params(use_params, ptypes, allowbig, None);
        let rsym = (if ((rtype == 1) && al_truthy(xa_body_is_raw_i64_ref_p(obody1))) { None } else { (if ((rtype == 0) && (xa_cmod_declared_retcnt(fname, cmod) == 1)) { sym("any") } else { xa_air_type_code_to_sym(rtype) }) });
        let fncaps = xa_cmod_fncaps(cmod);
        let chit = (if fncaps.is_none() { None } else { xa_sb_get(fname, fncaps) });
        let cspec = (if (chit.is_none() || tail(chit).is_none()) { None } else { tail(chit) });
        let dcaps0 = (if cspec.is_none() { None } else { head(cspec) });
        let need_io = if (!tfn.is_none()) {
            if al_truthy(traced_p) {
                traced_p
            } else {
                (
                    (fname.len() < 7) ||
                    (!((&fname[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-"))
                )
            }
        } else {
            None
        };
        let dcaps = if (al_truthy(need_io) && (xa_air_in_str_list_p("io", dcaps0)).is_none()) {
            cons("io", dcaps0)
        } else {
            dcaps0
        };
        let tail1 = (if dcaps.is_none() { body } else { cons(xa_air_caps_to_form(dcaps, None), body) });
        let tail2 = (if rsym.is_none() { tail1 } else { cons(sym("->"), cons(rsym, tail1)) });
        cons(sym("def"), cons(string_to_symbol(fname), cons(tparams, tail2)))
    }
}

/// Reconstruct all top-level function definitions from a scanned `cmod` in declaration order for AIR lowering.
pub fn xa_air_reconstruct_defs_loop(names: Val, cmod: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let fname = head(names);
        let fhit = xa_sb_get(fname, xa_cmod_xcmfuns(cmod));
        if fhit.is_none() {
            xa_air_reconstruct_defs_loop(tail(names), cmod, acc)
        } else {
            xa_air_reconstruct_defs_loop(tail(names), cmod, cons(xa_air_reconstruct_def(fname, tail(fhit), cmod), acc))
        }
    }
}

/// Reconstruct the full list of top-level defs and init expressions from a `cmod` for AIR lowering.
pub fn xa_air_reconstruct_forms(cmod: Val) -> Val {
    xa_append_fast(
        xa_air_reconstruct_defs_loop(xa_cmod_xcmfunord(cmod), cmod, None),
        xa_cmod_xcmtops(cmod)
    )
}

/// Build a map from function name to `(fn-label clo-label arity)` for AIR code generation.
pub fn xa_air_build_fn_lbl_map_loop(names: Val, cmod: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let fname = head(names);
        let fhit = xa_sb_get(fname, xa_cmod_xcmfuns(cmod));
        if fhit.is_none() {
            xa_air_build_fn_lbl_map_loop(tail(names), cmod, acc)
        } else {
            let frec = tail(fhit);
            let fid = head(frec);
            let arity = nth(1, frec);
            let flbl = xa_fn_lbl_of(fid, fname, cmod);
            let clbl = xa_clo_lbl_of(fid, fname, cmod);
            xa_air_build_fn_lbl_map_loop(tail(names), cmod, xa_sb_put(fname, vec![flbl, clbl, arity, fid], acc))
        }
    }
}

/// Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist.
pub fn xa_air_build_fn_lbl_map(cmod: Val, top_fn: Val) -> Val {
    let m0 = xa_air_build_fn_lbl_map_loop(xa_cmod_xcmfunord(cmod), cmod, HashMap::new());
    if xa_cmod_xcmtops(cmod).is_none() {
        m0
    } else {
        xa_sb_put(top_fn, vec![concat("xfn_", top_fn), concat("xclo_", top_fn), 0, None], m0)
    }
}

/// Index AIR module data items by label into `(kind payload)` entries for backend data lowering.
pub fn xa_air_build_data_map_loop(items: Val, acc: Val) -> Val {
    if items.is_none() {
        acc
    } else {
        let it = head(items);
        let lbl = nth(0, it);
        let kind = nth(1, it);
        let payload = nth(2, it);
        xa_air_build_data_map_loop(tail(items), xa_sb_put(lbl, vec![kind, payload], acc))
    }
}

/// Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds.
pub fn xa_air_extra_pub_std_p(nm: Val) -> Val {
    (
        (nm == "map-get-or") ||
        (
            (nm == "get-or") ||
            (
                (nm == "vec-get-or") ||
                ((nm == "pvec-get-or") || ((nm == "list-head-or") || (nm == "try-parse-lisp")))
            )
        )
    )
}

/// Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
/// functions vs user-defined roots.
pub fn xa_air_embedded_std_fn_p(nm: Val, locals: Val) -> Val {
    let n = nm.len();
    if ((n >= 7) &&
            ((&nm[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-std-")) {
        true
    } else {
        al_or(
            if (n >= 8) {
                if ((&nm[0..8] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-pvec-") {
                    xa_sb_get_val(nm, locals)
                } else {
                    None
                }
            } else {
                None
            },
            || al_or(xa_std_twin_name_p(nm), || al_or(xa_pub_std_name_p(nm), || xa_air_extra_pub_std_p(nm)))
        )
    }
}

/// Collect non-stdlib user function names as reachability roots for AIR dead-function shaking.
pub fn xa_air_collect_user_roots(names: Val, locals: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let nm = head(names);
        xa_air_collect_user_roots(tail(names), locals, (if al_truthy(xa_air_embedded_std_fn_p(nm, locals)) { acc } else { cons(nm, acc) }))
    }
}

/// Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a symbol needs.
pub fn xa_air_hook_mask_sym(sn0: Val, mask: Val) -> Val {
    let sn = xa_bi_name(sn0);
    if (sn == "parse-lisp") {
        (mask | 1)
    } else if (sn == "format-program") {
        (mask | 2)
    } else if (sn == "map-keys") {
        (mask | 4)
    } else if ((sn == "eval") ||
        ((sn.len() >= 7) &&
            ((&sn[0..7] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "xa-jit-"))) {
        (mask | 16)
    } else if ((sn == "try-parse-lisp") || (sn == "xa-std-parse-lisp-try")) {
        (mask | 33)
    } else if al_truthy(xa_std_twin_name_p(sn)) {
        (mask | 32)
    } else if (al_truthy(xa_pub_std_name_p(sn)) ||
        al_truthy(xa_air_extra_pub_std_p(sn)) ||
        (sn == "unquote-splicing")) {
        (mask | 32)
    } else {
        mask
    }
}

/// Walk expanded forms only until all requested hooks are found. Keep the active subtree out of the worklist.
pub fn xa_air_hook_mask_walk(x: Val, stk: Val, mask: Val, want: Val) -> Val {
    if ((mask & want) == want) {
        mask
    } else if pairp(x) {
        xa_air_hook_mask_walk(head(x), cons(tail(x), stk), mask, want)
    } else {
        let next = (if symbolp(x) { xa_air_hook_mask_sym(string_downcase(x.to_string()), mask) } else { mask });
        if stk.is_none() {
            next
        } else {
            xa_air_hook_mask_walk(head(stk), tail(stk), next, want)
        }
    }
}

/// Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary.
pub fn xa_air_needed_hook_mask(forms: Val, no_std_hooks_p: Val, has_user_std: Val) -> Val {
    if al_truthy(has_user_std) {
        0
    } else {
        xa_air_hook_mask_walk(forms, None, 0, (if al_truthy(no_std_hooks_p) { 32 } else { 53 }))
    }
}

/// Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking.
pub fn xa_air_std_roots(no_std_hooks_p: Val, mask: Val, tfn: Val) -> Val {
    let r0 = (if ((!tfn.is_none()) && (tfn.len() > 0)) { vec!["xa-std-json-str"] } else { None });
    let r1 = if (no_std_hooks_p.is_none() && ((!((mask & 4) == 0)) || (!((mask & 16) == 0)))) {
        cons("xa-std-sort-keys", r0)
    } else {
        r0
    };
    let r2 = (if no_std_hooks_p.is_none() { cons("xa-std-format-program", r1) } else { r1 });
    let r3 = if (no_std_hooks_p.is_none() && ((!((mask & 1) == 0)) || (!((mask & 16) == 0)))) {
        cons("xa-std-parse-lisp", r2)
    } else {
        r2
    };
    let r4 = if no_std_hooks_p.is_none() {
        cons("xa-std-f64-parse", cons("xa-std-format-sexp", r3))
    } else {
        r3
    };
    if (!((mask & 32) == 0)) {
        cons(
            "pvec-empty",
            cons(
                "pvecp",
                cons(
                    "pvec-len",
                    cons(
                        "pvec-ref",
                        cons(
                            "pvec-set",
                            cons(
                                "pvec-push",
                                cons(
                                    "map-get-or",
                                    cons(
                                        "get-or",
                                        cons("vec-get-or", cons("pvec-get-or", cons("list-head-or", cons("try-parse-lisp", r4))))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    } else {
        r4
    }
}

/// Seed and visit public roots, stopping when every definition is already proven reachable.
pub fn xa_air_shake_all_loop(work: Val, funs: Val, vis: Val, remaining: Val) -> Val {
    if (vis.len() == remaining) {
        None
    } else if work.is_none() {
        vis
    } else {
        let frec = xa_sb_get_val(head(work), funs);
        let res = xa_ref_scan_loop(nth(3, frec), funs, vis, tail(work));
        xa_air_shake_all_loop(tail(res), funs, head(res), remaining)
    }
}

/// Use a saturated reachable set to retain the original function order without walking every public body.
pub fn xa_air_shake_all_std(mod_: Val) -> Val {
    let names = xa_cmod_xcmfunord(mod_);
    let funs = xa_cmod_xcmfuns(mod_);
    let pubs = xa_shake_collect_pub(names, xa_cmod_xcmlocals(mod_), None);
    let stds = vec![
        "xa-std-parse-lisp",
        "xa-std-format-sexp",
        "xa-std-format-program",
        "xa-std-sort-keys",
        "xa-std-f64-parse"
    ];
    let tfn = xa_cmod_trace_fn(mod_);
    let roots = (if ((!tfn.is_none()) && (tfn.len() > 0)) { cons("xa-std-json-str", stds) } else { stds });
    let seeds = xa_shake_seed_names(roots, funs, HashMap::new(), None);
    let r1 = xa_shake_seed_names(pubs, funs, head(seeds), tail(seeds));
    let r2 = xa_ref_scan_loop(xa_cmod_xcmtops(mod_), funs, head(r1), tail(r1));
    let vis = xa_air_shake_all_loop(tail(r2), funs, head(r2), funs.len());
    if vis.is_none() {
        mod_
    } else {
        let kept = xa_shake_filter_ord(names, vis, None);
        let v = tail(tail(tail(mod_)));
        xa_cmod_with_v(mod_, map_put(v, 1, kept))
    }
}

/// Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required stdlib hook roots.
pub fn xa_air_shake_mod(mod_: Val, force_2: Val, std_roots: Val, keep_all_std_p: Val) -> Val {
    if al_truthy(keep_all_std_p) {
        if (al_truthy(force_2) && xa_cmod_xcmexports(mod_).is_none() && (!xa_cmod_xcmfuns(mod_).is_none())) {
            xa_air_shake_all_std(mod_)
        } else {
            xa_shake_mod_opts(mod_, force_2, true)
        }
    } else {
        let exps = xa_cmod_xcmexports(mod_);
        let funs = xa_cmod_xcmfuns(mod_);
        let r0 = xa_shake_seed_names(std_roots, funs, None, None);
        if (exps.is_none() && force_2.is_none()) {
            xa_shake_mod_finish(
                mod_,
                xa_air_collect_user_roots(xa_cmod_xcmfunord(mod_), xa_cmod_xcmlocals(mod_), None),
                r0
            )
        } else if exps.is_none() {
            xa_shake_mod_pub(mod_, r0)
        } else {
            xa_shake_mod_finish(mod_, exps, r0)
        }
    }
}

/// Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR.
// !caps: (!jit !io !try)
pub fn xa_air_prep_cmod_opts(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, no_std_hooks_p: Val) -> Val {
    let no_tc = xa_cli_no_typecheck_p();
    let strict_tc = xa_cli_strict_types_p();
    let tc_mode = (if (al_truthy(no_tc) && al_truthy(strict_tc)) { panic!("{}", "CLI error: --strict-types cannot be combined with --no-typecheck") } else { (if al_truthy(no_tc) { true } else { (if al_truthy(strict_tc) { sym("strict") } else { None }) }) });
    xa_air_prep_cmod_tc(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, no_std_hooks_p, tc_mode, None)
}

/// `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
/// instead of reading process argv (so it needs no `!io`), and `pre-p` for pre-macro-expanded forms.
// !caps: (!jit !try)
pub fn xa_air_prep_cmod_tc(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val, no_std_hooks_p: Val, tc_mode: Val, pre_p: Val) -> Val {
    let cspec = xa_parse_caps_spec(caps_str);
    let tfn = (if (stringp(trace_fn) && (trace_fn.len() > 0)) { trace_fn } else { None });
    let cflags0 = if (al_truthy(contracts) || (!cspec.is_none()) || (!tfn.is_none())) {
        vec![contracts, cspec, None, tfn]
    } else {
        None
    };
    let strict_tc = al_eq(tc_mode, sym("strict"));
    let no_tc = ((!al_truthy(strict_tc)) && (!tc_mode.is_none()));
    let cflags = xa_cflags_with_tc(cflags0, no_tc, strict_tc);
    let uforms = (if al_truthy(pre_p) { forms } else { xa_expand_user_macros(forms) });
    let has_user_std = (!(xa_prep_user_std_defs(uforms, None)).is_none());
    let hmask = xa_air_needed_hook_mask(uforms, no_std_hooks_p, has_user_std);
    let need_embed = if no_std_hooks_p.is_none() {
        true
    } else {
        if al_truthy(has_user_std) {
            has_user_std
        } else {
            ((!tfn.is_none()) || (!((hmask & 32) == 0)))
        }
    };
    let pforms = xa_prep_forms_with(uforms, need_embed);
    let std_roots = xa_air_std_roots(no_std_hooks_p, hmask, tfn);
    let mod0a = xa_cmod_new();
    let xcmo2 = (if (al_truthy(o2) || (!cflags.is_none())) { vec![o2, None, None, cflags] } else { None });
    let mod0 = xa_cmod_upd(mod0a, _prof, prof, _pure, (if al_truthy(pure) { true } else { true }), _o2, xcmo2);
    let mod1 = xa_scan_top_loop_pre(pforms, mod0);
    let mod1u = xa_check_unique_mod(xa_check_fn_caps_mod(mod1, shk.is_none()));
    let mod1s = xa_air_shake_mod(mod1u, shk, std_roots, has_user_std);
    let mod1c = xa_check_caps_mod(
        if (shk.is_none() || xa_cmod_caps(mod1s).is_none()) {
            mod1s
        } else {
            xa_check_fn_caps_mod(mod1s, true)
        }
    );
    let mres0 = if al_truthy(o2) {
        xa_o2_mres_build(xa_cmod_xcmfunord(mod1c), xa_cmod_xcmfuns(mod1c), None)
    } else {
        None
    };
    let prety = (if al_truthy(o2) { xa_o2_precheck_types_with(mod1c, mres0) } else { None });
    let mod1pre = (if al_truthy(o2) { xa_o2_precheck_mod_with(mod1c, mres0) } else { mod1c });
    let mod1t = if al_truthy(o2) {
        nth(0, xa_o2_transform_mod_mres_opts(mod1pre, mres0, (!prety.is_none())))
    } else {
        mod1pre
    };
    xa_trace_cache_retcounts(xa_infer_types_mod_opts(mod1t, prety.is_none(), true))
}

/// Standard AIR frontend preparation wrapper with stdlib hooks enabled.
// !caps: (!jit !io !try)
pub fn xa_air_prep_cmod(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, None)
}

/// Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
/// function's intermediate forms are live at a time (no materialized H-opt or H2L module).
pub fn xa_air_opt_hl_fns_loop(fns: Val, data_kinds: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_hl_fns_loop(tail(fns), data_kinds, cons(xa_air_opt_l_fn(xa_air_h2l_fn_with_data(xa_air_opt_h_fn(head(fns)), data_kinds)), acc))
    }
}

/// Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
/// The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
/// final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
/// before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
pub fn xa_air_opt_compile_hmod_opts(fast_p: Val, hmod: Val, no_inline_p: Val) -> Val {
    if al_truthy(fast_p) {
        let hlr = xa_air_h2l_mod(hmod);
        if al_truthy(xa_air_err_p(hlr)) {
            panic!("{}", tail(hlr));
        } else {
            tail(hlr)
        }
    } else if (!(pairp(hmod) && al_eq(head(hmod), sym("air-mod")))) {
        panic!("{}", "xa-air-opt-h-mod: expected air-mod record");
    } else {
        let hmod1 = (if al_truthy(no_inline_p) { hmod } else { xa_air_opt_h_inline_mod(hmod) });
        let data_kinds = xa_air_h2l_build_data_kinds(xa_air_mod_data(hmod1), HashMap::new());
        let priv_p = xa_air_v_has_attr_p(xa_air_mod_attrs(hmod1), "privileged");
        let lfns = xa_air_l_fix_effects_opts(xa_air_opt_hl_fns_loop(xa_air_mod_funcs(hmod1), data_kinds, None), priv_p);
        xa_air_mk_mod(xa_air_mod_name(hmod1), xa_air_mod_data(hmod1), lfns, xa_air_mod_attrs(hmod1))
    }
}

/// Optimize and lower an AIR-H module to AIR-L with inlining enabled.
pub fn xa_air_opt_compile_hmod(fast_p: Val, hmod: Val) -> Val {
    xa_air_opt_compile_hmod_opts(fast_p, hmod, None)
}

/// Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds).
pub fn xa_air_opt_verify_hmod_opts(sb: Val, hmod: Val, no_inline_p: Val) -> Val {
    let hor = (if al_truthy(sb) { xa_air_ok(hmod) } else { xa_air_opt_h_mod_opts(hmod, no_inline_p) });
    if al_truthy(xa_air_err_p(hor)) {
        panic!("{}", tail(hor));
    } else {
        let hmod1 = tail(hor);
        let vr1 = xa_air_verify_mod(hmod1);
        if head(vr1).is_none() {
            panic!("{}", xa_air_drv_join_errs(nth(1, vr1), ""));
        } else {
            let hlr = xa_air_h2l_mod(hmod1);
            if al_truthy(xa_air_err_p(hlr)) {
                panic!("{}", tail(hlr));
            } else {
                let lor = (if al_truthy(sb) { hlr } else { xa_air_opt_l_mod(tail(hlr)) });
                if al_truthy(xa_air_err_p(lor)) {
                    panic!("{}", tail(lor));
                } else {
                    let lmod = tail(lor);
                    let vr2 = xa_air_verify_mod(lmod);
                    if head(vr2).is_none() {
                        panic!("{}", xa_air_drv_join_errs(nth(1, vr2), ""));
                    } else {
                        lmod
                    }
                }
            }
        }
    }
}

/// Optimize, lower, and verify an AIR-H module with inlining enabled.
pub fn xa_air_opt_verify_hmod(sb: Val, hmod: Val) -> Val {
    xa_air_opt_verify_hmod_opts(sb, hmod, None)
}

/// Lower reconstructed forms into AIR-H and run verified H->L optimization for AIR text emission.
pub fn xa_air_lower_and_opt(cmod: Val, rforms: Val, top_fn: Val) -> Val {
    let lr = xa_air_lower_mod_forms_opts("module", rforms, top_fn, xa_air_l_cmod_pure_clo_p(cmod, true));
    if al_truthy(xa_air_err_p(lr)) {
        panic!("{}", tail(lr));
    } else {
        xa_air_opt_verify_hmod(xa_cmod_sandbox_p(cmod), tail(lr))
    }
}

/// Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent.
pub fn xa_str_last_byte(s: Val, ch: Val, i: Val) -> Val {
    if (i < 0) {
        -1
    } else if (al_at(s, i) == ch) {
        i
    } else {
        xa_str_last_byte(s, ch, (i - 1))
    }
}

/// Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`.
pub fn xa_air_lam_owner(fname: Val) -> Val {
    let n = fname.len();
    if ((n > 10) &&
        ((&fname[0..10] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "__air_lam_")) {
        let us = xa_str_last_byte(fname, 95, al_wrap((n - 1)));
        if (us > 10) {
            (&fname[10..us] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
        } else {
            None
        }
    } else {
        None
    }
}

/// Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering.
pub fn xa_air_reg_lifted_lams_pfx_loop(funcs: Val, fn_lbl_map: Val, objpfx: Val, idx: Val) -> Val {
    if funcs.is_none() {
        fn_lbl_map
    } else {
        let afn = head(funcs);
        let fname = xa_air_fn_name(afn);
        if (xa_sb_get(fname, fn_lbl_map)).is_none() {
            let owner = xa_air_lam_owner(fname);
            let ohit = (if owner.is_none() { None } else { xa_sb_get(owner, fn_lbl_map) });
            let ofid = if ((!ohit.is_none()) && pairp(tail(tail(tail(tail(ohit)))))) {
                nth(3, tail(ohit))
            } else {
                None
            };
            let flbl = xa_cat3(objpfx, "xfn_lam_", idx.to_string());
            let clbl = if ofid.is_none() {
                xa_cat3(objpfx, "xclo_lam_t_", idx.to_string())
            } else {
                xa_cat4(objpfx, "xclo_lam_f", ofid.to_string(), concat("_", idx.to_string()))
            };
            let arity = xa_list_len(xa_air_fn_params(afn));
            xa_air_reg_lifted_lams_pfx_loop(tail(funcs), xa_sb_put(fname, vec![flbl, clbl, arity], fn_lbl_map), objpfx, (idx + 1))
        } else {
            xa_air_reg_lifted_lams_pfx_loop(tail(funcs), fn_lbl_map, objpfx, idx)
        }
    }
}

/// Register lifted AIR lambda labels with an empty object prefix.
pub fn xa_air_reg_lifted_lams_loop(funcs: Val, fn_lbl_map: Val, idx: Val) -> Val {
    xa_air_reg_lifted_lams_pfx_loop(funcs, fn_lbl_map, "", idx)
}

/// Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions.
pub fn xa_air_emit_lam_clos_loop(funcs: Val, fn_lbl_map: Val, top_fn: Val, funs: Val, dacc: Val) -> Val {
    if funcs.is_none() {
        dacc
    } else {
        let afn = head(funcs);
        let fname = xa_air_fn_name(afn);
        if ((xa_sb_get(fname, funs)).is_none() && (!(fname == top_fn))) {
            let hit = xa_sb_get(fname, fn_lbl_map);
            if hit.is_none() {
                xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)
            } else {
                let spec = tail(hit);
                let flbl = nth(0, spec);
                let clbl = nth(1, spec);
                let arity = nth(2, spec);
                xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, xa_rt_data_bclo(clbl, flbl, arity, dacc))
            }
        } else {
            xa_air_emit_lam_clos_loop(tail(funcs), fn_lbl_map, top_fn, funs, dacc)
        }
    }
}

/// Append static closure records for all lifted AIR lambdas onto `cmod`'s data section.
pub fn xa_air_emit_lam_clos(funcs: Val, fn_lbl_map: Val, top_fn: Val, cmod: Val) -> Val {
    let dacc = xa_air_emit_lam_clos_loop(funcs, fn_lbl_map, top_fn, xa_cmod_xcmfuns(cmod), xa_cmod_xcmdata(cmod));
    xa_cmod_upd(cmod, _data, dacc)
}

/// Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters.
pub fn xa_air_attach_prof_fid_one(afn: Val, funs: Val, top_fn: Val) -> Val {
    let fname = xa_air_fn_name(afn);
    let fhit = (if (fname == top_fn) { None } else { xa_sb_get(fname, funs) });
    if fhit.is_none() {
        afn
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(afn),
            xa_air_fn_params(afn),
            xa_air_fn_rets(afn),
            xa_air_fn_effects(afn),
            xa_air_fn_caps(afn),
            xa_air_fn_blocks(afn),
            xa_air_fn_valtbl(afn),
            xa_air_fn_valord(afn),
            xa_air_fn_blkidx(afn),
            cons(vec!["prof-fid", head(tail(fhit))], xa_air_fn_attrs(afn))
        )
    }
}

/// Attach profiling function IDs across a list of AIR functions.
pub fn xa_air_attach_prof_fids_loop(funcs: Val, funs: Val, top_fn: Val, acc: Val) -> Val {
    if funcs.is_none() {
        reverse(acc)
    } else {
        xa_air_attach_prof_fids_loop(tail(funcs), funs, top_fn, cons(xa_air_attach_prof_fid_one(head(funcs), funs, top_fn), acc))
    }
}

/// Pre-intern AIR module strings, symbols, and bignums into `cmod` before parallel x86-64 codegen workers fork.
pub fn xa_air_preintern_data_loop(items: Val, mod_: Val) -> Val {
    if items.is_none() {
        mod_
    } else {
        let it = head(items);
        let kind = nth(1, it);
        let payload = nth(2, it);
        if ((kind == "string") || ((kind == "bytes") && stringp(payload))) {
            if (payload.len() > 0) {
                xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_str(payload, mod_)))
            } else {
                xa_air_preintern_data_loop(tail(items), mod_)
            }
        } else if (kind == "symbol") {
            let low = string_downcase(payload.to_string());
            if (low == "t") {
                xa_air_preintern_data_loop(tail(items), mod_)
            } else {
                xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_sym(low, mod_)))
            }
        } else if (kind == "bigint") {
            let dec = (if stringp(payload) { payload } else { number_to_string(payload) });
            xa_air_preintern_data_loop(tail(items), tail(xa_cmod_intern_big(dec, mod_)))
        } else {
            xa_air_preintern_data_loop(tail(items), mod_)
        }
    }
}

/// Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`).
// !caps: (!jit !io !try)
pub fn xa_emit_air_text(forms: Val, caps_str: Val, shk: Val, o2: Val) -> Val {
    let cmod = xa_air_prep_cmod(forms, caps_str, shk, None, true, o2, None, None);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, vec!["module", true, None]);
    if al_truthy(xa_air_err_p(lr)) {
        panic!("{}", tail(lr));
    } else {
        let hmod = tail(lr);
        let vr = xa_air_verify_mod(hmod);
        if head(vr).is_none() {
            panic!("{}", xa_air_drv_join_errs(nth(1, vr), ""));
        } else {
            xa_air_print_mod(hmod)
        }
    }
}

/// Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`).
// !caps: (!jit !io !try)
pub fn xa_emit_air_l_text(forms: Val, caps_str: Val, shk: Val, o2: Val) -> Val {
    let cmod = xa_air_prep_cmod(forms, caps_str, shk, None, true, o2, None, None);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod, top_fn, vec!["module", true, None]);
    if al_truthy(xa_air_err_p(lr)) {
        panic!("{}", tail(lr));
    } else {
        let lmod = xa_air_opt_verify_hmod(xa_cmod_sandbox_p(cmod), tail(lr));
        xa_air_print_mod(lmod)
    }
}

/// Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text.
pub fn xa_air_h2l_text(src: Val) -> Val {
    let pr = xa_air_parse_str(src);
    if head(pr).is_none() {
        panic!("{}", tail(pr));
    } else {
        let hmod = tail(pr);
        let vr1 = xa_air_verify_mod(hmod);
        if head(vr1).is_none() {
            panic!("{}", xa_air_drv_join_errs(nth(1, vr1), ""));
        } else {
            let lr = xa_air_h2l_mod(hmod);
            if al_truthy(xa_air_err_p(lr)) {
                panic!("{}", tail(lr));
            } else {
                let lmod = tail(lr);
                let vr2 = xa_air_verify_mod(lmod);
                if head(vr2).is_none() {
                    panic!("{}", xa_air_drv_join_errs(nth(1, vr2), ""));
                } else {
                    xa_air_print_mod(lmod)
                }
            }
        }
    }
}

/// Convenience wrapper lowering raw Alien source text directly to textual AIR-H.
pub fn xa_air_lower_src_h_text(src: Val) -> Val {
    let r = xa_air_lower_to_text("src_mod", src);
    if al_truthy(xa_air_err_p(r)) {
        panic!("{}", tail(r));
    } else {
        tail(r)
    }
}

/// Convenience wrapper lowering raw Alien source text directly to textual AIR-L.
pub fn xa_air_lower_src_l_text(src: Val) -> Val {
    let r = xa_air_lower_to_l_text("src_mod", src);
    if al_truthy(xa_air_err_p(r)) {
        panic!("{}", tail(r));
    } else {
        tail(r)
    }
}

/// Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --air).
/// Format:
///   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts>) ...))
pub fn xa_dump_air_mir_fns_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, acc: Val) -> Val {
    if funcs.is_none() {
        xa_join_rev(cons(")", acc))
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_opts(afn, fn_lbl_map, data_map, cmod, None, true);
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_cmod = nth(1, payload);
            let meta = nth(2, payload);
            let n_gc_slots = nth(1, meta);
            let tot_bytes = nth(2, meta);
            let noguard_p = xa_air_v_has_attr_p(xa_air_fn_attrs(afn), "noguard");
            let opt = xa_peephole_for_mod(ir_list, new_cmod);
            let ninsts = xa_norm_insts(opt);
            let flbl = xa_be_x64_fn_lbl(xa_air_fn_name(afn), fn_lbl_map);
            let entry = xa_cat5(
                xa_cat5("(", xa_ir_sexp_esc(flbl), " ", n_gc_slots.to_string(), " "),
                tot_bytes.to_string(),
                (if al_truthy(noguard_p) { " t\n" } else { " nil\n" }),
                xa_ir_sexp_list(ninsts),
                ")\n"
            );
            xa_dump_air_mir_fns_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, cons(entry, acc))
        }
    }
}

/// Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
/// stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
// !caps: (!jit !io !try)
pub fn xa_dump_air_mir_sexp_core(forms: Val, m4b_p: Val, o2: Val) -> Val {
    let cmod0 = if al_truthy(m4b_p) {
        xa_air_prep_cmod_opts(forms, "all", true, None, true, o2, None, None, true)
    } else {
        xa_air_prep_cmod(forms, "all", None, None, true, o2, None, None)
    };
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
    let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let lmod = xa_air_opt_compile_hmod(None, hmod);
    let sh = xa_air_print_mod(hmod);
    let sl = xa_air_print_mod(lmod);
    let smir = xa_dump_air_mir_fns_loop(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0b, cons("(\n", None));
    let mode_str = (if al_truthy(m4b_p) { (if al_truthy(o2) { "\"air-m4b-o2\"" } else { "\"air-m4b\"" }) } else { (if al_truthy(o2) { "\"air-o2\"" } else { "\"air\"" }) });
    xa_cat5(xa_cat4("(xa-air-mir-dump ", mode_str, "\n", sh), "\n", sl, "\n", concat(smir, ")\n"))
}

/// Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`).
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_mir_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_mir_sexp_core(forms, None, None);
    let _ = write_file(out_path, src);
    "OK"
}

/// Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_mir_o2_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_mir_sexp_core(forms, None, true);
    let _ = write_file(out_path, src);
    "OK"
}

/// Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks.
// !caps: (!fs-rw !jit !io !try)
pub fn xa_dump_air_m4b_mir_to(forms: Val, out_path: Val) -> Val {
    let src = xa_dump_air_mir_sexp_core(forms, true, None);
    let _ = write_file(out_path, src);
    "OK"
}

/// Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
pub fn xa_air_compile_fns_tgt_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst: Val, target: Val) -> Val {
    if funcs.is_none() {
        cons(cmod, sst)
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            (!xa_cmod_sandbox_p(cmod).is_none()),
            target
        );
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_cmod = nth(1, payload);
            let opt = xa_peephole_for_mod(ir_list, new_cmod);
            let nsst = xa_stream_add_fn_ir(opt, 4194304, sst);
            xa_air_compile_fns_tgt_loop(tail(funcs), fn_lbl_map, data_map, new_cmod, fast_ra_p, nsst, target)
        }
    }
}

/// Sequentially compile AIR-L functions using the default x86-64 RA target.
pub fn xa_air_compile_fns_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst: Val) -> Val {
    xa_air_compile_fns_tgt_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst, xa_air_ra_target_x64())
}

/// Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
pub fn xa_air_par_compile_chunk_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, fast_ra_p: Val, sst: Val, sdefs: Val, target: Val) -> Val {
    if funcs.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let afn = head(funcs);
        let res = xa_be_x64_compile_fn_with_tgt(
            afn,
            fn_lbl_map,
            data_map,
            mod_,
            fast_ra_p,
            (!xa_cmod_sandbox_p(mod_).is_none()),
            target
        );
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt = if al_truthy(xa_cmod_sandbox_p(new_mod)) {
                xa_peephole_for_mod(ir_list, new_mod)
            } else {
                xa_peephole_o2(ir_list)
            };
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_par_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target)
        }
    }
}

/// Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
pub fn xa_air_par_compile_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let mod1b = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let fast_ra_p = nth(5, task);
    let m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let target = xa_air_ra_target_x64();
    let res = xa_air_par_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, m0, fast_ra_p, xa_stream_new(0, None), None, target);
    let mf = head(res);
    let csst = nth(1, res);
    let sdefs = nth(2, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]
}

/// Deterministic round-robin bucket distributor for balanced parallel compilation chunks
pub fn xa_air_rr_deal_loop(items: Val, k: Val, nworkers: Val, bmap: Val) -> Val {
    if items.is_none() {
        bmap
    } else {
        let cur = xa_sb_get_val(k, bmap);
        let nbmap = xa_sb_put(k, cons(head(items), cur), bmap);
        let nk = al_wrap((k + 1));
        let nk2 = (if (nk >= nworkers) { 0 } else { nk });
        xa_air_rr_deal_loop(tail(items), nk2, nworkers, nbmap)
    }
}

/// Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
pub fn xa_air_rr_build_chunks_loop(bmap: Val, k: Val, nworkers: Val, id0: Val, id_step: Val, a1: Val, a2: Val, a3: Val, a4: Val, a5: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let task = vec![(id0 + ((k + 1) * id_step)), reverse(xa_sb_get_val(k, bmap)), a1, a2, a3, a4, a5];
        xa_air_rr_build_chunks_loop(bmap, al_wrap((k + 1)), nworkers, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))
    }
}

/// Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
pub fn xa_air_split_chunks_rr(items: Val, nworkers: Val, id0: Val, id_step: Val, a1: Val, a2: Val, a3: Val, a4: Val, a5: Val) -> Val {
    let bmap = xa_air_rr_deal_loop(items, 0, nworkers, HashMap::new());
    xa_air_rr_build_chunks_loop(bmap, 0, nworkers, id0, id_step, a1, a2, a3, a4, a5, None)
}

/// Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
pub fn xa_air_strip_cmod_worker(cmodp: Val, prof: Val) -> Val {
    if prof.is_none() {
        let m1 = xa_cmod_upd(cmodp, _funs, None, _tops, None);
        if xa_cmod_typtbl(m1).is_none() {
            m1
        } else {
            xa_cmod_set_typtbl(m1, None)
        }
    } else {
        cmodp
    }
}

/// Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
pub fn xa_air_par_compile_fns(funcs: Val, mod_data: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, sst0: Val) -> Val {
    let n_air_fns = xa_list_len(funcs);
    if ((n_air_fns >= 48) && xa_cmod_sandbox_p(cmod).is_none()) {
        let cmodp = xa_air_preintern_data_loop(mod_data, cmod);
        let cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
        let nworkers = 8;
        let id0 = xa_cmod_xcmid(cmodp);
        let tasks = xa_air_split_chunks_rr(funcs, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, fast_ra_p, None);
        let res_vec = pmap_vec(xa_air_par_compile_chunk, tasks);
        let pos0 = head(sst0);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst0));
        xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), true)
    } else {
        xa_air_compile_fns_loop(funcs, fn_lbl_map, data_map, cmod, fast_ra_p, sst0)
    }
}

/// Compile one native runtime routine on the live path, retaining any module data it emits.
pub fn xa_air_par_rt_compile_one(form: Val, target_s: Val, sigs: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, target: Val) -> Val {
    let afn = xa_air_rt_lower_routine_sigs(form, target_s, sigs);
    let res = xa_be_x64_compile_fn_with_tgt(
        afn,
        fn_lbl_map,
        data_map,
        mod_,
        None,
        (!xa_cmod_sandbox_p(mod_).is_none()),
        target
    );
    if al_truthy(xa_air_err_p(res)) {
        panic!("{}", tail(res));
    } else {
        let payload = tail(res);
        let new_mod = nth(1, payload);
        let ir = head(payload);
        let opt = if al_truthy(xa_cmod_sandbox_p(new_mod)) {
            xa_peephole_for_mod(ir, new_mod)
        } else {
            xa_peephole_o2(ir)
        };
        vec![opt, xa_par_reset_code(new_mod), afn]
    }
}

/// Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
/// has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
/// boundary, so a single template layout reproduces the live bytes at any chunk position.
pub fn xa_air_par_rt_lower_compile_loop(rforms: Val, target_s: Val, sigs: Val, bclo_tbl: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, sst: Val, sdefs: Val, target: Val, bacc: Val, tmpl: Val) -> Val {
    if rforms.is_none() {
        vec![mod_, sst, sdefs, reverse(bacc)]
    } else {
        let form = head(rforms);
        let start = xa_air_m4b_tmpl_find(tmpl, xa_air_rt_routine_name(form), mod_);
        if start.is_none() {
            let res = xa_air_par_rt_compile_one(form, target_s, sigs, fn_lbl_map, data_map, mod_, target);
            let opt = head(res);
            let sst1 = (if al_truthy(xa_air_m4b_tmpl_align_p(opt)) { xa_air_m4b_tmpl_align(sst) } else { sst });
            let nsst = xa_stream_add_fn_ir(opt, 0, sst1);
            let nsdefs = xa_par_collect_str_defs(opt, nth(1, nsst), sdefs);
            let nbacc = if bclo_tbl.is_none() {
                bacc
            } else {
                cons(xa_air_rt_fn_bclo_list(nth(2, res), bclo_tbl), bacc)
            };
            xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, nth(1, res), nsst, nsdefs, target, nbacc, tmpl)
        } else {
            let res = xa_air_m4b_tmpl_link(tmpl, start, mod_, sst, sdefs);
            xa_air_par_rt_lower_compile_loop(tail(rforms), target_s, sigs, bclo_tbl, fn_lbl_map, data_map, head(res), nth(1, res), nth(2, res), target, (if bclo_tbl.is_none() { bacc } else { cons(nth(3, res), bacc) }), tmpl)
        }
    }
}

/// Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
/// record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
pub fn xa_air_par_rt_lower_compile_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_rforms = nth(1, task);
    let mod1b = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let sigs = nth(5, task);
    let opts = nth(6, task);
    let m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let target = xa_air_ra_target_x64();
    let res = xa_air_par_rt_lower_compile_loop(chunk_rforms, nth(0, opts), sigs, nth(1, opts), fn_lbl_map, data_map, m0, xa_stream_new(0, None), None, target, None, nth(2, opts));
    let mf = nth(0, res);
    let csst = nth(1, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        nth(2, res),
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf),
        nth(3, res)
    ]
}

/// Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
pub fn xa_air_rr_unchunk_loop(cvecs: Val, j: Val, n: Val, nworkers: Val, acc: Val) -> Val {
    if (j >= n) {
        reverse(acc)
    } else {
        xa_air_rr_unchunk_loop(cvecs, al_wrap((j + 1)), n, nworkers, cons(al_at(al_at(cvecs, al_mod(j, nworkers)), al_div(j, nworkers)), acc))
    }
}

/// Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
pub fn xa_air_rr_chunk_vecs_loop(res_vec: Val, idx: Val, acc: Val) -> Val {
    if (idx >= res_vec.len()) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        xa_air_rr_chunk_vecs_loop(res_vec, al_wrap((idx + 1)), cons(xa_air_list_to_vec(nth(11, al_at(res_vec, idx))), acc))
    }
}

/// Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
/// but with lowering fused into the parallel workers instead of serialized on the main thread.
/// Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
pub fn xa_air_par_lower_compile_rt(rforms: Val, target_s: Val, sigs: Val, bclo_tbl: Val, mod_data: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, sst0: Val) -> Val {
    let n = xa_list_len(rforms);
    if ((n >= 48) && xa_cmod_sandbox_p(cmod).is_none()) {
        let cmodp = xa_air_preintern_data_loop(mod_data, cmod);
        let cmodw = xa_air_strip_cmod_worker(cmodp, xa_cmod_xcmprof(cmodp));
        let nworkers = 8;
        let id0 = xa_cmod_xcmid(cmodp);
        let tmpl = xa_air_m4b_tmpl_index(xa_air_m4b_tmpl_text());
        let tasks = xa_air_split_chunks_rr(rforms, nworkers, id0, 10000000, cmodw, fn_lbl_map, data_map, sigs, vec![target_s, bclo_tbl, tmpl]);
        let res_vec = pmap_vec(xa_air_par_rt_lower_compile_chunk, tasks);
        let pos0 = head(sst0);
        let pad0 = xa_align16_pad(pos0);
        let pos0a = al_wrap((pos0 + pad0));
        let acc0a = xa_push_nops(pad0, nth(2, sst0));
        let mpr = xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), true);
        vec![
            head(mpr),
            tail(mpr),
            if bclo_tbl.is_none() {
                None
            } else {
                xa_air_rr_unchunk_loop(xa_air_rr_chunk_vecs_loop(res_vec, 0, None), 0, n, nworkers, None)
            }
        ]
    } else {
        let fns = xa_air_rt_lower_routines(rforms, target_s, sigs);
        let cpr = xa_air_compile_fns_loop(fns, fn_lbl_map, data_map, cmod, None, sst0);
        vec![
            head(cpr),
            tail(cpr),
            (if bclo_tbl.is_none() { None } else { xa_air_rt_fns_bclo_lists(fns, bclo_tbl, None) })
        ]
    }
}

/// Compile the AIR ELF `xa_init_program` routine initializing symbols, bignums, quotes, pure/sandbox hooks, and calling `top-fn`.
pub fn xa_air_compile_init_program(cmod: Val, top_fn: Val, sst: Val) -> Val {
    let initregs = vec![3, 14, 15];
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0);
    let ctx2 = head(rq);
    let qmod1 = tail(rq);
    let quocode = reverse(xa_cmod_xcmcode(qmod1));
    let smod0 = xa_cmod_upd(qmod1, _code, None);
    let smod1 = xa_init_syms_loop(reverse(xa_cmod_xcmsymord(smod0)), smod0);
    let smod2 = xa_init_bigs_loop(reverse(xa_cmod_xcmbigord(smod1)), smod1);
    let symbigcode = reverse(xa_cmod_xcmcode(smod2));
    let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
    let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
    let buf = xa_asm(None, label("xa_init_program"));
    let buf_2 = xa_emit_sandbox_stackchk(smod2, nslots, buf);
    let buf_3 = xa_rt_pro_with(nslots, 0, buf_2);
    let buf_4 = xa_emit_sb_sort_hook(smod2, xa_emit_pure_flag("xa_init_program", 4194304, smod2, buf_3));
    let buf_5 = xa_rev_prepend(symbigcode, buf_4);
    let buf_6 = xa_rev_prepend(quocode, buf_5);
    let allowskip = xa_cmod_sandbox_p(smod2).is_none();
    let buf_7 = (if al_truthy(allowskip) { xa_asm(buf_6, call("rt_freeze_const_globals")) } else { buf_6 });
    let topcode = if xa_cmod_xcmtops(smod2).is_none() {
        None
    } else {
        xa_asm(None, call(concat("xfn_", top_fn)))
    };
    let tpr = xa_emit_init_topcode(topcode, allowskip, smod2, buf_7);
    let smod2b = tail(tpr);
    let buf_8 = xa_rt_epi_onto(head(tpr));
    let opt = xa_peephole_for_mod(reverse(buf_8), smod2b);
    let sst2 = xa_stream_add_ir(opt, 4194304, sst);
    let smod3 = xa_cmod_upd(smod2b, _code, None);
    cons(smod3, sst2)
}

/// Build a signature-only function header map (checking for duplicate names) for parallel per-function AIR verification.
pub fn xa_air_build_fn_hdr_map_loop(fns: Val, fm: Val, errs: Val) -> Val {
    if fns.is_none() {
        cons(fm, errs)
    } else {
        let f = head(fns);
        let nm = xa_air_fn_name(f);
        let stub = xa_air_mk_fn(
            nm,
            xa_air_fn_params(f),
            xa_air_fn_rets(f),
            xa_air_fn_effects(f),
            xa_air_fn_caps(f),
            vec![],
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            xa_air_fn_attrs(f)
        );
        if (!(xa_sb_get(nm, fm)).is_none()) {
            xa_air_build_fn_hdr_map_loop(tail(fns), fm, cons(concat("Duplicate AIR function: ", nm), errs))
        } else {
            xa_air_build_fn_hdr_map_loop(tail(fns), xa_sb_put(nm, stub, fm), errs)
        }
    }
}

/// Concatenate a vector of worker-produced function lists back into a single flat list in chunk order.
pub fn xa_air_par_flatten_vec(v: Val, idx: Val, acc_rev: Val) -> Val {
    if (idx >= v.len()) {
        reverse(acc_rev)
    } else {
        xa_air_par_flatten_vec(v, al_wrap((idx + 1)), xa_rev_prepend(al_at(v, idx), acc_rev))
    }
}

/// Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
pub fn xa_air_par_vhl_list(fns: Val, data_kinds: Val, vctx: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let afn1 = xa_air_opt_h_fn(head(fns));
        let _vr1 = if vctx.is_none() {
            None
        } else {
            {
                let vr = xa_air_v_verify_fn_opts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), None);
                if head(vr).is_none() {
                    panic!("{}", xa_air_drv_join_errs(nth(1, vr), ""));
                } else {
                    None
                }
            }
        };
        let afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds);
        let afn3 = xa_air_opt_l_fn(afn2);
        xa_air_par_vhl_list(tail(fns), data_kinds, vctx, cons(afn3, acc))
    }
}

/// Parallel worker entrypoint running H-opt -> verify -> H2L -> L-opt on one slice of AIR functions.
pub fn xa_air_par_vhl_chunk(task: Val) -> Val {
    let fns = nth(1, task);
    let data_kinds = nth(2, task);
    let vctx = nth(3, task);
    xa_air_par_vhl_list(fns, data_kinds, vctx, None)
}

/// Worker inner loop verifying AIR-L functions (when `vctx` is set) and compiling them to x86-64 IR/bytes.
pub fn xa_air_par_opt_compile_chunk_loop(funcs: Val, fn_lbl_map: Val, data_map: Val, vctx: Val, mod_: Val, fast_ra_p: Val, sst: Val, sdefs: Val, target: Val) -> Val {
    if funcs.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let afn = head(funcs);
        let _vr = if vctx.is_none() {
            None
        } else {
            {
                let vr = xa_air_v_verify_fn_opts(afn, nth(0, vctx), nth(1, vctx), nth(2, vctx), None);
                if head(vr).is_none() {
                    panic!("{}", xa_air_drv_join_errs(nth(1, vr), ""));
                } else {
                    None
                }
            }
        };
        let res = xa_be_x64_compile_fn_with_tgt(afn, fn_lbl_map, data_map, mod_, fast_ra_p, None, target);
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt = if al_truthy(xa_cmod_sandbox_p(new_mod)) {
                xa_peephole_for_mod(ir_list, new_mod)
            } else {
                xa_peephole_o2(ir_list)
            };
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_par_opt_compile_chunk_loop(tail(funcs), fn_lbl_map, data_map, vctx, xa_par_reset_code(new_mod), fast_ra_p, nsst, nsdefs, target)
        }
    }
}

/// Parallel worker entrypoint combining optional AIR-L verification with x86-64 backend compilation into a packed chunk.
pub fn xa_air_par_opt_compile_chunk(task: Val) -> Val {
    let base_id = nth(0, task);
    let chunk_funcs = nth(1, task);
    let mod1b = nth(2, task);
    let fn_lbl_map = nth(3, task);
    let data_map = nth(4, task);
    let vctx = nth(5, task);
    let fast_ra_p = nth(6, task);
    let m0 = xa_cmod_upd(
        mod1b,
        _code,
        None,
        _cold,
        None,
        _id,
        base_id,
        _lams,
        None,
        _symord,
        None,
        _strord,
        None,
        _bigord,
        None,
        _quos,
        None,
        _data,
        None
    );
    let target = xa_air_ra_target_x64();
    let res = xa_air_par_opt_compile_chunk_loop(chunk_funcs, fn_lbl_map, data_map, vctx, m0, fast_ra_p, xa_stream_new(0, None), None, target);
    let mf = head(res);
    let csst = nth(1, res);
    let sdefs = nth(2, res);
    let cpos0 = head(csst);
    let cpad = xa_align16_pad(cpos0);
    let cpos = al_wrap((cpos0 + cpad));
    let cacc = xa_push_nops(cpad, nth(2, csst));
    let packed = xa_par_pack_cacc(cacc, 0, None, None);
    vec![
        cpos,
        nth(0, packed),
        nth(1, packed),
        nth(2, packed),
        sdefs,
        xa_cmod_xcmcold(mf),
        xa_cmod_xcmsymord(mf),
        xa_cmod_xcmstrord(mf),
        xa_cmod_xcmbigord(mf),
        xa_cmod_xcmquos(mf),
        xa_cmod_xcmdata(mf)
    ]
}

/// Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
pub fn xa_air_split_chunks_loop(items: Val, k: Val, nworkers: Val, q: Val, r: Val, id0: Val, id_step: Val, a1: Val, a2: Val, a3: Val, a4: Val, a5: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let ck = (q + (if (k < r) { 1 } else { 0 }));
        let pr = xa_take_drop(items, ck, None);
        let task = vec![(id0 + ((k + 1) * id_step)), head(pr), a1, a2, a3, a4, a5];
        xa_air_split_chunks_loop(tail(pr), (k + 1), nworkers, q, r, id0, id_step, a1, a2, a3, a4, a5, cons(task, acc))
    }
}

/// Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
pub fn xa_air_par_lower_chunk(task: Val) -> Val {
    let base_did = nth(0, task);
    let chunk_defs = nth(1, task);
    let fn_sigs = nth(2, task);
    let top_fn = nth(3, task);
    let pure_clo_p = nth(4, task);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, pure_clo_p, None, None, top_fn);
    xa_air_l_lower_defs_loop(chunk_defs, st0a, None)
}

/// Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
pub fn xa_air_merge_lower_chunks(res_vec: Val, idx: Val, facc_rev: Val, dacc_rev: Val) -> Val {
    if (idx >= res_vec.len()) {
        cons(reverse(facc_rev), reverse(dacc_rev))
    } else {
        let cr = al_at(res_vec, idx);
        if al_truthy(xa_air_err_p(cr)) {
            panic!("{}", tail(cr));
        } else {
            let payload = tail(cr);
            xa_air_merge_lower_chunks(res_vec, al_wrap((idx + 1)), xa_rev_prepend(head(payload), facc_rev), xa_rev_prepend(tail(payload), dacc_rev))
        }
    }
}

/// Scan top-level forms and lower definitions in 8-way parallel into AIR-H, optionally running cross-function effect fixpoint.
pub fn xa_air_par_lower_mod_opts(rforms: Val, top_fn: Val, fix_eff_p: Val) -> Val {
    let sr = xa_air_l_scan_top_loop(rforms, HashMap::new(), None, None, top_fn);
    if al_truthy(xa_air_err_p(sr)) {
        panic!("{}", tail(sr));
    } else {
        let fn_sigs = nth(0, tail(sr));
        let defs = nth(1, tail(sr));
        let n_defs = xa_list_len(defs);
        let nworkers = 8;
        let qd = al_div(n_defs, nworkers);
        let rd = al_mod(n_defs, nworkers);
        let tasks = xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, None, None, None, None);
        let res_vec = pmap_vec(xa_air_par_lower_chunk, tasks);
        let mpr = xa_air_merge_lower_chunks(res_vec, 0, None, None);
        cons((if al_truthy(fix_eff_p) { xa_air_l_fix_effects(head(mpr)) } else { head(mpr) }), tail(mpr))
    }
}

/// Scan a compiled module (`cmod0`) directly and lower definitions in 8-way parallel into AIR-H with optional effect fixpoint.
pub fn xa_air_par_lower_cmod_opts(cmod0: Val, top_fn: Val, fix_eff_p: Val) -> Val {
    let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
    if al_truthy(xa_air_err_p(sr)) {
        panic!("{}", tail(sr));
    } else {
        let fn_sigs = nth(0, tail(sr));
        let defs = nth(1, tail(sr));
        let pure_clo_p = xa_air_l_cmod_pure_clo_p(cmod0, true);
        let n_defs = xa_list_len(defs);
        let nworkers = 8;
        let qd = al_div(n_defs, nworkers);
        let rd = al_mod(n_defs, nworkers);
        let tasks = xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, pure_clo_p, None, None, None);
        let res_vec = pmap_vec(xa_air_par_lower_chunk, tasks);
        let mpr = xa_air_merge_lower_chunks(res_vec, 0, None, None);
        cons((if al_truthy(fix_eff_p) { xa_air_l_fix_effects(head(mpr)) } else { head(mpr) }), tail(mpr))
    }
}

/// Parallel AIR-H module lowering wrapper with cross-function effect fixpoint enabled.
pub fn xa_air_par_lower_mod(rforms: Val, top_fn: Val) -> Val {
    xa_air_par_lower_mod_opts(rforms, top_fn, true)
}

/// Partition definitions into 8 fused worker tasks carrying disjoint code IDs and data-label ID ranges.
pub fn xa_air_rr_build_fused_loop(bmap: Val, k: Val, nworkers: Val, id0: Val, cmodp: Val, fn_sigs: Val, fn_lbl_map0: Val, top_fn: Val, prof: Val, acc: Val) -> Val {
    if (k >= nworkers) {
        xa_air_list_to_vec(reverse(acc))
    } else {
        let task = vec![
            k,
            (id0 + ((k + 1) * 10000000)),
            ((k + 1) * 1000000),
            reverse(xa_sb_get_val(k, bmap)),
            cmodp,
            fn_sigs,
            fn_lbl_map0,
            top_fn,
            prof
        ];
        xa_air_rr_build_fused_loop(bmap, al_wrap((k + 1)), nworkers, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, cons(task, acc))
    }
}

/// Partition definitions round-robin into fused parallel worker tasks with disjoint ID ranges.
pub fn xa_air_split_fused_chunks_loop(items: Val, k: Val, nworkers: Val, q: Val, r: Val, id0: Val, cmodp: Val, fn_sigs: Val, fn_lbl_map0: Val, top_fn: Val, prof: Val, acc: Val) -> Val {
    let bmap = xa_air_rr_deal_loop(items, 0, nworkers, HashMap::new());
    xa_air_rr_build_fused_loop(bmap, 0, nworkers, id0, cmodp, fn_sigs, fn_lbl_map0, top_fn, prof, None)
}

/// Inner loop of a fused worker: H-opt -> H2L -> L-opt -> optional prof-fid -> x86-64 codegen -> peephole -> stream.
pub fn xa_air_par_fused_chunk_loop(hfuncs: Val, data_kinds: Val, funs: Val, top_fn: Val, prof: Val, fn_lbl_map: Val, data_map: Val, mod_: Val, sst: Val, sdefs: Val, target: Val) -> Val {
    if hfuncs.is_none() {
        vec![mod_, sst, sdefs]
    } else {
        let afn1 = xa_air_opt_h_fn(head(hfuncs));
        let afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds);
        let afn3 = xa_air_opt_l_fn(afn2);
        let afn4 = (if prof.is_none() { afn3 } else { xa_air_attach_prof_fid_one(afn3, funs, top_fn) });
        let res = xa_be_x64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod_, None, None, target);
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt = if al_truthy(xa_cmod_sandbox_p(new_mod)) {
                xa_peephole_for_mod(ir_list, new_mod)
            } else {
                xa_peephole_o2(ir_list)
            };
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_par_fused_chunk_loop(tail(hfuncs), data_kinds, funs, top_fn, prof, fn_lbl_map, data_map, xa_par_reset_code(new_mod), nsst, nsdefs, target)
        }
    }
}

/// Fused 8-way worker performing lowering, lifted-lambda registration, H/L optimization, and x86-64 codegen in one pass.
pub fn xa_air_par_fused_chunk(task: Val) -> Val {
    let k = nth(0, task);
    let base_id = nth(1, task);
    let base_did = nth(2, task);
    let chunk_defs = nth(3, task);
    let cmodp = nth(4, task);
    let fn_sigs = nth(5, task);
    let fn_lbl_map0 = nth(6, task);
    let top_fn = nth(7, task);
    let prof = nth(8, task);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, xa_air_l_cmod_pure_clo_p(cmodp, true), None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(xa_air_err_p(lr)) {
        panic!("{}", tail(lr));
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_map = xa_air_build_data_map_loop(chunk_data, HashMap::new());
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let objpfx = xa_cat3("_c", k.to_string(), "_");
        let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs, fn_lbl_map0, objpfx, 0);
        let m0a = xa_cmod_upd(
            cmodp,
            _code,
            None,
            _cold,
            None,
            _id,
            base_id,
            _lams,
            None,
            _symord,
            None,
            _strord,
            None,
            _bigord,
            None,
            _quos,
            None,
            _data,
            None
        );
        let m0 = xa_cmod_upd(
            m0a,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a))
        );
        let target = xa_air_ra_target_x64();
        let res = xa_air_par_fused_chunk_loop(hfuncs, data_kinds, xa_cmod_xcmfuns(m0), top_fn, prof, fn_lbl_map, data_map, m0, xa_stream_new(0, None), None, target);
        let mf = head(res);
        let csst = nth(1, res);
        let sdefs = nth(2, res);
        let cpos0 = head(csst);
        let cpad = xa_align16_pad(cpos0);
        let cpos = al_wrap((cpos0 + cpad));
        let cacc = xa_push_nops(cpad, nth(2, csst));
        let packed = xa_par_pack_cacc(cacc, 0, None, None);
        vec![
            cpos,
            nth(0, packed),
            nth(1, packed),
            nth(2, packed),
            sdefs,
            xa_cmod_xcmcold(mf),
            xa_cmod_xcmsymord(mf),
            xa_cmod_xcmstrord(mf),
            xa_cmod_xcmbigord(mf),
            xa_cmod_xcmquos(mf),
            xa_cmod_xcmdata(mf)
        ]
    }
}

/// Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
pub fn xa_air_top_fn_p(fname: Val, top_fn: Val, funs: Val) -> Val {
    if (fname == top_fn) {
        true
    } else {
        if (xa_sb_get(fname, funs)).is_none() {
            {
                let pfx = concat("__air_lam_", concat(top_fn, "_"));
                let pl = pfx.len();
                (
                    (fname.len() >= pl) &&
                    ((&fname[0..pl] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pfx)
                )
            }
        } else {
            None
        }
    }
}

/// Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
pub fn xa_air_split_top_fn(funcs: Val, top_fn: Val, funs: Val, non_acc: Val, top_acc: Val) -> Val {
    if funcs.is_none() {
        cons(reverse(non_acc), reverse(top_acc))
    } else {
        let afn = head(funcs);
        if al_truthy(xa_air_top_fn_p(xa_air_fn_name(afn), top_fn, funs)) {
            xa_air_split_top_fn(tail(funcs), top_fn, funs, non_acc, cons(afn, top_acc))
        } else {
            xa_air_split_top_fn(tail(funcs), top_fn, funs, cons(afn, non_acc), top_acc)
        }
    }
}

/// Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
pub fn xa_air_split_top_defs(defs: Val, top_fn: Val, non_acc: Val, top_acc: Val) -> Val {
    if defs.is_none() {
        cons(reverse(non_acc), reverse(top_acc))
    } else {
        let d = head(defs);
        if (nth(0, d) == top_fn) {
            xa_air_split_top_defs(tail(defs), top_fn, non_acc, cons(d, top_acc))
        } else {
            xa_air_split_top_defs(tail(defs), top_fn, cons(d, non_acc), top_acc)
        }
    }
}

/// Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
pub fn xa_air_compile_top_irs(funcs: Val, fn_lbl_map: Val, data_map: Val, cmod: Val, fast_ra_p: Val, acc: Val) -> Val {
    if funcs.is_none() {
        cons(cmod, reverse(acc))
    } else {
        let res = xa_be_x64_compile_fn_opts(
            head(funcs),
            fn_lbl_map,
            data_map,
            cmod,
            fast_ra_p,
            (!xa_cmod_sandbox_p(cmod).is_none())
        );
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_cmod = nth(1, payload);
            xa_air_compile_top_irs(tail(funcs), fn_lbl_map, data_map, xa_cmod_upd(new_cmod, _code, None), fast_ra_p, cons(xa_peephole_for_mod(ir_list, new_cmod), acc))
        }
    }
}

/// Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
pub fn xa_air_stream_irs(irs: Val, sst: Val) -> Val {
    if irs.is_none() {
        sst
    } else {
        xa_air_stream_irs(tail(irs), xa_stream_add_fn_ir(head(irs), 4194304, sst))
    }
}

/// Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
pub fn xa_air_merge_chunk_cmod(cres: Val, mod_: Val) -> Val {
    let csyms = nth(6, cres);
    let cstrs = nth(7, cres);
    let cbigs = nth(8, cres);
    xa_cmod_upd(
        mod_,
        _code,
        None,
        _cold,
        xa_append_fast(nth(5, cres), xa_cmod_xcmcold(mod_)),
        _id,
        (xa_cmod_xcmid(mod_) + 10000000),
        _syms,
        xa_par_merge_intern_map(csyms, xa_cmod_xcmsyms(mod_)),
        _symord,
        xa_append_fast(csyms, xa_cmod_xcmsymord(mod_)),
        _strs,
        xa_par_merge_intern_map(cstrs, xa_cmod_xcmstrs(mod_)),
        _strord,
        xa_append_fast(cstrs, xa_cmod_xcmstrord(mod_)),
        _bigs,
        xa_par_merge_intern_map(cbigs, xa_cmod_xcmbigs(mod_)),
        _bigord,
        xa_append_fast(cbigs, xa_cmod_xcmbigord(mod_)),
        _quos,
        xa_append_fast(nth(9, cres), xa_cmod_xcmquos(mod_)),
        _data,
        xa_append_fast(nth(10, cres), xa_cmod_xcmdata(mod_))
    )
}

/// Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
pub fn xa_air_append_chunk_code(cres: Val, vbase: Val, sst: Val) -> Val {
    let pos0 = head(sst);
    let pad0 = xa_align16_pad(pos0);
    let pos0a = al_wrap((pos0 + pad0));
    let acc0a = xa_push_nops(pad0, nth(2, sst));
    let cpos = nth(0, cres);
    let plen = nth(1, cres);
    let pvec = nth(2, cres);
    let rels = nth(3, cres);
    let sdefs = nth(4, cres);
    let cvbase = al_wrap((vbase + pos0a));
    let gtbl1 = xa_par_shift_defs(sdefs, cvbase, nth(1, sst));
    let acc1 = (if (plen == 0) { acc0a } else { cons(vec![pvec, plen, rels, cvbase], acc0a) });
    vec![al_wrap((pos0a + cpos)), gtbl1, acc1]
}

/// Full x86-64 AIR-to-ELF64 compiler choosing fused parallel, split parallel-verified, or sequential pipelines with full flags.
// !caps: (!jit !io !try)
pub fn xa_compile_air_to_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    let cmod0 = xa_air_prep_cmod(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let sb = xa_cmod_sandbox_p(cmod0);
    let verify_p = (if al_truthy(sb) { sb } else { (!xa_cmod_caps(cmod0).is_none()) });
    let par_lower_p = (sb.is_none() && (n_f0 >= 160));
    let pfx = xa_rt_stream_prefix();
    let sst0 = head(pfx);
    let rtdata = tail(pfx);
    let fast_ra_p = sb;
    let fpr = if (al_truthy(par_lower_p) && verify_p.is_none()) {
        {
            let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
            if al_truthy(xa_air_err_p(sr)) {
                panic!("{}", tail(sr));
            } else {
                let fn_sigs = nth(0, tail(sr));
                let d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None);
                let defs = head(d_sp);
                let top_defs = tail(d_sp);
                let n_defs = xa_list_len(defs);
                let nworkers = 8;
                let qd = al_div(n_defs, nworkers);
                let rd = al_mod(n_defs, nworkers);
                let cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0));
                let cmodw = xa_air_strip_cmod_worker(cmodp, prof);
                let id0 = xa_cmod_xcmid(cmodp);
                let tasks = xa_air_split_fused_chunks_loop(defs, 0, nworkers, qd, rd, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, prof, None);
                let res_vec = pmap_vec(xa_air_par_fused_chunk, tasks);
                let top_cres = if top_defs.is_none() {
                    None
                } else {
                    xa_air_par_fused_chunk(vec![
                        nworkers,
                        (id0 + ((nworkers + 1) * 10000000)),
                        ((nworkers + 1) * 1000000),
                        top_defs,
                        cmodw,
                        fn_sigs,
                        fn_lbl_map0,
                        top_fn,
                        prof
                    ])
                };
                let pos0 = head(sst0);
                let pad0 = xa_align16_pad(pos0);
                let pos0a = al_wrap((pos0 + pad0));
                let acc0a = xa_push_nops(pad0, nth(2, sst0));
                let mpr = xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), true);
                let cm1 = (if top_cres.is_none() { head(mpr) } else { xa_air_merge_chunk_cmod(top_cres, head(mpr)) });
                vec![cm1, tail(mpr), (if top_cres.is_none() { None } else { sym("chunk") }), top_cres]
            }
        }
    } else {
        {
            let lres = if al_truthy(par_lower_p) {
                {
                    let pr = xa_air_par_lower_cmod_opts(cmod0, top_fn, verify_p);
                    vec![None, head(pr), tail(pr)]
                }
            } else {
                {
                    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
                    if al_truthy(xa_air_err_p(lr)) {
                        panic!("{}", tail(lr));
                    } else {
                        let hm = tail(lr);
                        vec![hm, xa_air_mod_funcs(hm), xa_air_mod_data(hm)]
                    }
                }
            };
            let hmod = nth(0, lres);
            let hfuncs0 = nth(1, lres);
            let mod_data = nth(2, lres);
            let n_air_fns = xa_list_len(hfuncs0);
            let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
            let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
            let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
            if (sb.is_none() && (al_truthy(par_lower_p) || (n_air_fns >= 160))) {
                let mod_attrs = (if al_truthy(verify_p) { vec!["target-independent"] } else { None });
                let v_data_map = if al_truthy(verify_p) {
                    {
                        let dm_res = xa_air_v_build_data_map(mod_data, HashMap::new(), None);
                        if tail(dm_res).is_none() {
                            head(dm_res)
                        } else {
                            panic!("{}", xa_air_drv_join_errs(reverse(tail(dm_res)), ""));
                        }
                    }
                } else {
                    None
                };
                let data_kinds = xa_air_h2l_build_data_kinds(mod_data, HashMap::new());
                let vctx_h = if al_truthy(verify_p) {
                    {
                        let fm_res = xa_air_build_fn_hdr_map_loop(hfuncs0, HashMap::new(), None);
                        if tail(fm_res).is_none() {
                            vec![mod_attrs, head(fm_res), v_data_map]
                        } else {
                            panic!("{}", xa_air_drv_join_errs(reverse(tail(fm_res)), ""));
                        }
                    }
                } else {
                    None
                };
                let nworkers = 8;
                let q = al_div(n_air_fns, nworkers);
                let r = al_mod(n_air_fns, nworkers);
                let t_vhl = xa_air_split_chunks_loop(hfuncs0, 0, nworkers, q, r, 0, 1, data_kinds, vctx_h, None, None, None, None);
                let lfuncs0 = {
                    let lf0 = xa_air_par_flatten_vec(pmap_vec(xa_air_par_vhl_chunk, t_vhl), 0, None);
                    if al_truthy(verify_p) {
                        xa_air_l_fix_effects(lf0)
                    } else {
                        lf0
                    }
                };
                let lfuncs = if prof.is_none() {
                    lfuncs0
                } else {
                    xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0b), top_fn, None)
                };
                let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
                let vctx = if al_truthy(verify_p) {
                    {
                        let lfm_res = xa_air_build_fn_hdr_map_loop(lfuncs, HashMap::new(), None);
                        if tail(lfm_res).is_none() {
                            vec![mod_attrs, head(lfm_res), v_data_map]
                        } else {
                            panic!("{}", xa_air_drv_join_errs(reverse(tail(lfm_res)), ""));
                        }
                    }
                } else {
                    None
                };
                let cmodp = xa_air_preintern_data_loop(mod_data, cmod0b);
                let cmodw = xa_air_strip_cmod_worker(cmodp, prof);
                let id0 = xa_cmod_xcmid(cmodp);
                let n_main = xa_list_len(head(f_sp));
                let qm = al_div(n_main, nworkers);
                let rm = al_mod(n_main, nworkers);
                let tasks = xa_air_split_chunks_loop(head(f_sp), 0, nworkers, qm, rm, id0, 10000000, cmodw, fn_lbl_map, data_map, vctx, fast_ra_p, None);
                let res_vec = pmap_vec(xa_air_par_opt_compile_chunk, tasks);
                let top_cres = if tail(f_sp).is_none() {
                    None
                } else {
                    xa_air_par_opt_compile_chunk(vec![(id0 + ((nworkers + 1) * 10000000)), tail(f_sp), cmodw, fn_lbl_map, data_map, vctx, fast_ra_p])
                };
                let pos0 = head(sst0);
                let pad0 = xa_align16_pad(pos0);
                let pos0a = al_wrap((pos0 + pad0));
                let acc0a = xa_push_nops(pad0, nth(2, sst0));
                let mpr = xa_par_merge_chunks_opts(res_vec, 0, cmodp, 4194304, pos0a, nth(1, sst0), acc0a, xa_cmod_xcmcold(cmodp), xa_cmod_xcmsyms(cmodp), xa_cmod_xcmsymord(cmodp), xa_cmod_xcmstrs(cmodp), xa_cmod_xcmstrord(cmodp), xa_cmod_xcmbigs(cmodp), xa_cmod_xcmbigord(cmodp), xa_cmod_xcmquos(cmodp), xa_cmod_xcmdata(cmodp), true);
                let cm1 = (if top_cres.is_none() { head(mpr) } else { xa_air_merge_chunk_cmod(top_cres, head(mpr)) });
                vec![cm1, tail(mpr), (if top_cres.is_none() { None } else { sym("chunk") }), top_cres]
            } else {
                let no_inl = (!prof.is_none());
                let lmod = if al_truthy(verify_p) {
                    xa_air_opt_verify_hmod_opts(sb, hmod, no_inl)
                } else {
                    xa_air_opt_compile_hmod_opts(None, hmod, no_inl)
                };
                let lfuncs0 = xa_air_mod_funcs(lmod);
                let lfuncs = if prof.is_none() {
                    lfuncs0
                } else {
                    xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0b), top_fn, None)
                };
                let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0b), None, None);
                let mpr = xa_air_compile_fns_loop(head(f_sp), fn_lbl_map, data_map, cmod0b, fast_ra_p, sst0);
                let tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, head(mpr), fast_ra_p, None);
                vec![head(tpr), tail(mpr), (if tail(tpr).is_none() { None } else { sym("irs") }), tail(tpr)]
            }
        }
    };
    let cmod1 = xa_cmod_upd(nth(0, fpr), _code, None);
    let sst1 = nth(1, fpr);
    let top_kind = nth(2, fpr);
    let top_val = nth(3, fpr);
    let hmod_ir = xa_emit_stdlib_hooks_in(cmod1);
    let hpr = xa_stream_flush_mod(hmod_ir, 4194304, sst1);
    let ipr = xa_air_compile_init_program(head(hpr), top_fn, tail(hpr));
    let modf = head(ipr);
    let sst_init = tail(ipr);
    let sstf = (if al_eq(top_kind, sym("chunk")) { xa_air_append_chunk_code(top_val, 4194304, sst_init) } else { (if al_eq(top_kind, sym("irs")) { xa_air_stream_irs(top_val, sst_init) } else { sst_init }) });
    let udata = xa_build_user_data(modf);
    xa_stream_finish_elf(sstf, rtdata, udata, 180224)
}

/// x86-64 AIR-to-ELF64 entrypoint with caps, shaking, purity, `-O2`, contracts, and `--trace` (profiling off).
// !caps: (!jit !io !try)
pub fn xa_compile_air_to_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    xa_compile_air_to_elf_full_prof(forms, caps_str, shk, None, pure, o2, contracts, trace_fn)
}

/// Default x86-64 AIR-to-ELF64 packed-binary entrypoint (`--caps all`, pure, `-O1`).
// !caps: (!jit !io !try)
pub fn xa_compile_air_to_elf_packed(forms: Val) -> Val {
    xa_compile_air_to_elf_full(forms, "all", None, true, None, None, None)
}

/// Emit minimal static runtime `.data` symbols (`rt_str_empty`, `rt_val_empty_str`, `rt_val_t`) for M4a ELF binaries.
pub fn xa_air_m4a_rt_data() -> Val {
    reverse(
        {
            let __th_1 = xa_asm(None, align8(), label("m4a_str_t_raw"), ascii("t"), zero_bytes(7));
            let __th_2 = xa_rt_data_cstr("m4a_fl_dashdash", "--", __th_1);
            let __th_3 = xa_rt_data_cstr("m4a_fl_gcsize", "--gc-size", __th_2);
            let __th_4 = xa_rt_data_cstr("m4a_fl_gcs", "-s", __th_3);
            let __th_5 = xa_rt_data_cstr("m4a_fl_call", "--call", __th_4);
            let __th_6 = xa_rt_data_cstr("m4a_fl_profile", "--profile", __th_5);
            let __th_7 = xa_rt_data_cstr("m4a_fl_profjson", "--profile-json", __th_6);
            let __th_8 = xa_air_m4b_data_tstr("m4a_msg_nl", "\n", __th_7);
            let __th_9 = xa_air_m4b_data_tstr("m4a_msg_bad_call", "Unknown exported function", __th_8);
            let __th_10 = xa_air_m4b_data_tstr("m4a_msg_bad_cli", "Invalid CLI option\n", __th_9);
            let __th_11 = xa_rt_data_q("rt_cli_envp", 0, __th_10);
            let __th_12 = xa_rt_data_q("m4a_opt_call_cstr", 0, __th_11);
            let __th_13 = xa_rt_data_q("m4a_opt_profile", 0, __th_12);
            let __th_14 = xa_rt_data_q("m4a_opt_profjson", 0, __th_13);
            xa_asm_m4a_tail(__th_14)
        }
    )
}

/// Append the M4a static GC-root region (`rt_str_empty`, `rt_val_empty_str`, `m4a_static_roots_start`, `rt_val_t`).
pub fn xa_asm_m4a_tail(acc: Val) -> Val {
    xa_asm(
        acc,
        align8(),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("rt_val_empty_str"),
        quad_data(7),
        label("m4a_static_roots_start"),
        label("rt_val_t"),
        quad_data(7)
    )
}

/// Emit the minimal M4a `_start` bootstrap (parsing `-s`/`--gc-size`, mmap TC+nursery, init, exit) and `rt_gc_entry`.
pub fn xa_air_m4a_trampoline_ir() -> Val {
    reverse(
        xa_asm(
            None,
            label("_start"),
            mov_rm(14, 4, 0),
            lea_rm(15, 4, 8),
            mov_rr(2, 14),
            add_ri(2, 1),
            shl_ri(2, 3),
            add_rr(2, 15),
            mov_ripr("rt_cli_envp", 2),
            and_ri(4, -16),
            mov_ri(3, 4194304),
            mov_ri(8, 1),
            label(".Lm4a_arg_lp"),
            cmp_rr(8, 14),
            jcc("ge", ".Lm4a_arg_dn"),
            mov_rx64(9, 15, 8),
            cmp_ri(9, 0),
            jcc("e", ".Lm4a_arg_dn"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_dashdash"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("ne", ".Lm4a_arg_dn"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_profile"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_pj"),
            mov_ri(0, 1),
            mov_ripr("m4a_opt_profile", 0),
            jmp(".Lm4a_arg_nx"),
            label(".Lm4a_arg_pj"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_profjson"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_cl"),
            mov_ri(0, 1),
            mov_ripr("m4a_opt_profile", 0),
            mov_ripr("m4a_opt_profjson", 0),
            jmp(".Lm4a_arg_nx"),
            label(".Lm4a_arg_cl"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_call"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_gc"),
            add_ri(8, 1),
            cmp_rr(8, 14),
            jcc("ge", ".Lm4a_bad_cli"),
            mov_rx64(0, 15, 8),
            mov_ripr("m4a_opt_call_cstr", 0),
            jmp(".Lm4a_arg_nx"),
            label(".Lm4a_arg_gc"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_gcsize"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("ne", ".Lm4a_arg_sz"),
            mov_rr(7, 9),
            lea_rip(6, "m4a_fl_gcs"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_arg_nx"),
            label(".Lm4a_arg_sz"),
            add_ri(8, 1),
            cmp_rr(8, 14),
            jcc("ge", ".Lm4a_bad_cli"),
            mov_rx64(9, 15, 8),
            cmp_ri(9, 0),
            jcc("e", ".Lm4a_arg_dn"),
            mov_ri(0, 0),
            mov_ri(1, 0),
            label(".Lm4a_num_lp"),
            movzx_rx8(2, 9, 1),
            sub_ri(2, 48),
            cmp_ri(2, 0),
            jcc("l", ".Lm4a_num_dn"),
            cmp_ri(2, 9),
            jcc("g", ".Lm4a_num_dn"),
            imul_rri(0, 0, 10),
            add_rr(0, 2),
            cmp_ri(0, 1073741824),
            jcc("le", ".Lm4a_num_nx"),
            mov_ri(0, 1073741824),
            label(".Lm4a_num_nx"),
            add_ri(1, 1),
            jmp(".Lm4a_num_lp"),
            label(".Lm4a_num_dn"),
            cmp_ri(1, 0),
            jcc("e", ".Lm4a_arg_nx"),
            cmp_ri(0, 65536),
            jcc("ae", ".Lm4a_num_ok"),
            mov_ri(0, 65536),
            label(".Lm4a_num_ok"),
            add_ri(0, 4095),
            and_ri(0, -4096),
            mov_rr(3, 0),
            label(".Lm4a_arg_nx"),
            add_ri(8, 1),
            jmp(".Lm4a_arg_lp"),
            label(".Lm4a_arg_dn"),
            mov_ri(7, 0),
            mov_ri(6, 131072),
            mov_ri(2, 3),
            mov_ri(10, 34),
            mov_ri(8, -1),
            mov_ri(9, 0),
            mov_ri(0, 9),
            syscall(),
            cmp_ri(0, 0),
            jcc("le", ".Lm4a_oom"),
            mov_rr(14, 0),
            mov_ri(7, 4097),
            mov_rr(6, 14),
            mov_ri(0, 158),
            syscall(),
            cmp_ri(0, 0),
            jcc("l", ".Lm4a_oom"),
            mov_gsr(0, 14),
            mov_ri(7, 0),
            mov_rr(6, 3),
            mov_ri(2, 3),
            mov_ri(10, 34),
            mov_ri(8, -1),
            mov_ri(9, 0),
            mov_ri(0, 9),
            syscall(),
            cmp_ri(0, 0),
            jcc("le", ".Lm4a_oom"),
            mov_rr(2, 0),
            add_rr(2, 3),
            mov_gsr(16, 0),
            mov_gsr(24, 2),
            mov_gsr(32, 3),
            mov_rr(12, 0),
            mov_rr(13, 2),
            mov_rr(0, 4),
            sub_ri(0, 6291456),
            mov_gsr(504, 0),
            lea_rip(0, "m4a_static_roots_start"),
            mov_gsr(280, 0),
            lea_rip(0, "xa_const_globals_end"),
            mov_gsr(288, 0),
            lea_rip(0, "rt_str_empty"),
            add_ri(0, 2),
            mov_ripr("rt_val_empty_str", 0),
            mov_ri(5, 0),
            mov_ri(3, 7),
            mov_ri(14, 7),
            mov_ri(15, 7),
            call("rt_cli_env_telemetry"),
            test_ri(0, 2),
            jcc("e", ".Lm4a_env_noprof"),
            mov_ri(1, 1),
            mov_ripr("m4a_opt_profile", 1),
            mov_ripr("m4a_opt_profjson", 1),
            label(".Lm4a_env_noprof"),
            lea_rip(7, "m4a_str_t_raw"),
            mov_ri(6, 1),
            call("rt_intern_buf"),
            mov_ripr("rt_val_t", 0),
            call("xa_init_program"),
            mov_rrip(0, "m4a_opt_call_cstr"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_after_call"),
            call("m4a_run_call"),
            label(".Lm4a_after_call"),
            mov_rrip(0, "m4a_opt_profile"),
            mov_rrip(1, "m4a_opt_profjson"),
            or_rr(0, 1),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_exit0"),
            mov_rr(7, 1),
            call("rt_print_profile"),
            label(".Lm4a_exit0"),
            mov_ri(7, 0),
            mov_ri(0, 231),
            syscall(),
            label(".Lm4a_bad_cli"),
            mov_ri(7, 2),
            lea_rip(6, "m4a_msg_bad_cli"),
            add_ri(6, 16),
            mov_ri(2, 19),
            mov_ri(0, 1),
            syscall(),
            mov_ri(7, 2),
            mov_ri(0, 231),
            syscall(),
            label(".Lm4a_oom"),
            mov_ri(7, 1),
            mov_ri(0, 231),
            syscall(),
            label("m4a_cstr_eq"),
            mov_ri(2, 0),
            label(".Lm4a_ce_lp"),
            movzx_rx8(0, 7, 2),
            movzx_rx8(1, 6, 2),
            cmp_rr(0, 1),
            jcc("ne", ".Lm4a_ce_no"),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_ce_yes"),
            add_ri(2, 1),
            jmp(".Lm4a_ce_lp"),
            label(".Lm4a_ce_yes"),
            mov_ri(0, 1),
            ret(),
            label(".Lm4a_ce_no"),
            mov_ri(0, 0),
            ret(),
            label("m4a_run_call"),
            push(5),
            mov_rr(5, 4),
            push_i(0),
            sub_ri(4, 8),
            lea_rip(8, "xa_exports_table"),
            label(".Lm4a_fe_lp"),
            mov_rm(7, 8, 0),
            cmp_ri(7, 0),
            jcc("e", ".Lm4a_fe_miss"),
            mov_rrip(6, "m4a_opt_call_cstr"),
            call("m4a_cstr_eq"),
            cmp_ri(0, 0),
            jcc("ne", ".Lm4a_fe_hit"),
            add_ri(8, 24),
            jmp(".Lm4a_fe_lp"),
            label(".Lm4a_fe_miss"),
            lea_rip(7, "m4a_msg_bad_call"),
            add_ri(7, 2),
            call("rt_fatal_str"),
            label(".Lm4a_fe_hit"),
            mov_rm(0, 8, 16),
            cmp_ri(0, 0),
            jcc("e", ".Lm4a_fe_ar_ok"),
            call("rt_err_arity"),
            label(".Lm4a_fe_ar_ok"),
            mov_rm(10, 8, 8),
            mov_rm(11, 10, 8),
            add_ri(10, 4),
            call_r(11),
            mov_rr(7, 0),
            call("rt_b_format_sexp"),
            mov_ri(7, 1),
            mov_rr(6, 0),
            call("rt_write_cstr"),
            mov_ri(7, 1),
            lea_rip(6, "m4a_msg_nl"),
            add_ri(6, 2),
            call("rt_write_cstr"),
            mov_rr(4, 5),
            pop(5),
            ret(),
            label("rt_gc_entry"),
            push(5),
            mov_rr(5, 4),
            push_i(3),
            push(3),
            push(14),
            push(15),
            call("rt_gc_run"),
            pop(15),
            pop(14),
            pop(3),
            add_ri(4, 8),
            pop(5),
            ret(),
            xa_air_rt_emit_tail_guard_x64_onto
        )
    )
}

/// Peephole-optimize and stream compiled M4a AIR core-runtime IR lists into the streaming assembler.
pub fn xa_air_m4a_stream_rt_irs(irs: Val, cmod: Val, sst: Val) -> Val {
    if irs.is_none() {
        cons(cmod, sst)
    } else {
        let opt = xa_peephole_for_mod(head(irs), cmod);
        let nsst = xa_stream_add_ir(opt, 4194304, sst);
        xa_air_m4a_stream_rt_irs(tail(irs), cmod, nsst)
    }
}

/// Compile `xa_init_program` for M4a standalone AIR-runtime ELF binaries with odd-slot 16-byte stack alignment.
pub fn xa_air_m4a_compile_init_program(cmod: Val, top_fn: Val, sst: Val) -> Val {
    let initregs = vec![3, 14, 15];
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let rq = xa_init_quotes_loop(reverse(xa_cmod_xcmquos(qmod0)), ctx0, qmod0);
    let ctx2 = head(rq);
    let qmod1 = tail(rq);
    let quocode = reverse(xa_cmod_xcmcode(qmod1));
    let smod0 = xa_cmod_upd(qmod1, _code, None);
    let smod1 = xa_init_syms_loop(reverse(xa_cmod_xcmsymord(smod0)), smod0);
    let smod2 = xa_init_bigs_loop(reverse(xa_cmod_xcmbigord(smod1)), smod1);
    let symbigcode = reverse(xa_cmod_xcmcode(smod2));
    let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
    let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
    let buf = xa_asm(None, label("xa_init_program"));
    let buf_2 = xa_rt_pro_with(nslots, 0, buf);
    let buf_3 = xa_rev_prepend(symbigcode, buf_2);
    let buf_4 = xa_rev_prepend(quocode, buf_3);
    let topcode = if xa_cmod_xcmtops(smod2).is_none() {
        None
    } else {
        xa_asm(None, call(concat("xfn_", top_fn)))
    };
    let tpr = xa_emit_init_topcode(topcode, None, smod2, buf_4);
    let smod2b = tail(tpr);
    let buf_5 = xa_rt_epi_onto(head(tpr));
    let opt = xa_peephole_for_mod(reverse(buf_5), smod2b);
    let sst2 = xa_stream_add_ir(opt, 4194304, sst);
    let smod3 = xa_cmod_upd(smod2b, _code, None);
    cons(smod3, sst2)
}

/// True if a relocation names a runtime symbol that the minimal M4a image does not define.
pub fn xa_air_m4a_missing_rt_label_p(lbl: Val, tbl: Val) -> Val {
    (
        stringp(lbl) &&
        (
            (lbl.len() >= 3) &&
            (
                ((&lbl[0..3] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == "rt_") &&
                (xa_lbl_get_val(lbl, tbl)).is_none()
            )
        )
    )
}

/// Scan the serial M4a code stream's deferred rel32/RIP-relative references.
pub fn xa_air_m4a_missing_code_rt_p(rev_code: Val, tbl: Val) -> Val {
    if rev_code.is_none() {
        None
    } else {
        let chunk = head(rev_code);
        if (pairp(chunk) && al_truthy(xa_air_m4a_missing_rt_label_p(head(chunk), tbl))) {
            true
        } else {
            xa_air_m4a_missing_code_rt_p(tail(rev_code), tbl)
        }
    }
}

/// Include absolute runtime relocations in static closure and export data.
pub fn xa_air_m4a_missing_data_rt_p(data: Val, tbl: Val) -> Val {
    if data.is_none() {
        None
    } else {
        let ins = head(data);
        if ((head(ins) == 47) && al_truthy(xa_air_m4a_missing_rt_label_p(nth(1, ins), tbl))) {
            true
        } else {
            xa_air_m4a_missing_data_rt_p(tail(data), tbl)
        }
    }
}

/// Keep the historical small runtime for core-only binaries; link the shared full runtime on demand.
/// Inspect emitted relocations rather than maintaining a separate list of AIR-lowering dependencies.
// !caps: (!jit !try)
pub fn xa_air_m4a_finish_elf(sst: Val, rtdata: Val, udata: Val, cmod: Val, prof: Val) -> Val {
    let rt = xa_norm_insts(rtdata);
    let user = xa_norm_insts(udata);
    let tbl = xa_air_m4b_collect_data_lbls(user, xa_air_m4b_collect_data_lbls(rt, nth(1, sst)));
    if (al_truthy(xa_air_m4a_missing_code_rt_p(nth(2, sst), tbl)) ||
        al_truthy(xa_air_m4a_missing_data_rt_p(rt, tbl)) ||
        al_truthy(xa_air_m4a_missing_data_rt_p(user, tbl))) {
        xa_compile_air_m4b_cmod_elf(cmod, prof)
    } else {
        xa_stream_finish_elf(sst, rt, user, 0)
    }
}

/// Compile forms into a self-contained M4a x86-64 ELF64 binary, honoring
/// `--profile` (per-function fids, no inlining), `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4a_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    let cmod0 = xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, true);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
    let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let sst0 = xa_stream_new(176, None);
    let sst1 = xa_stream_add_ir(xa_air_m4a_trampoline_ir(), 4194304, sst0);
    let rt_mod = xa_air_rt_core_mod("x86-64");
    let rt_fn_lbl_map = xa_air_rt_core_fn_lbl_map();
    let rt_res = xa_be_x64_compile_mod_full_opts(rt_mod, rt_fn_lbl_map, cmod0b, None, true, None, None);
    let rt_pl = (if al_truthy(xa_air_err_p(rt_res)) { panic!("{}", tail(rt_res)) } else { tail(rt_res) });
    let rt_irs = nth(0, rt_pl);
    let cmod0c = nth(1, rt_pl);
    let rpr = xa_air_m4a_stream_rt_irs(rt_irs, cmod0c, sst1);
    let cmod0d = head(rpr);
    let sst2 = tail(rpr);
    let rtdata = xa_air_m4a_rt_data();
    let no_inl = ((!prof.is_none()) || (!xa_cmod_trace_fn(cmod0).is_none()));
    let lmod = xa_air_opt_compile_hmod_opts(None, hmod, no_inl);
    let lfuncs0 = xa_air_mod_funcs(lmod);
    let lfuncs = if prof.is_none() {
        lfuncs0
    } else {
        xa_air_attach_prof_fids_loop(lfuncs0, xa_cmod_xcmfuns(cmod0d), top_fn, None)
    };
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), None, None);
    let fpr = xa_air_compile_fns_loop(head(f_sp), fn_lbl_map, data_map, cmod0d, None, sst2);
    let cmod1 = xa_cmod_upd(head(fpr), _code, None);
    let sst3 = tail(fpr);
    let tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, cmod1, None, None);
    let ipr = xa_air_m4a_compile_init_program(head(tpr), top_fn, sst3);
    let modf = head(ipr);
    let sstf = xa_air_stream_irs(tail(tpr), tail(ipr));
    let udata = xa_build_user_data(modf);
    xa_air_m4a_finish_elf(sstf, rtdata, udata, cmod0, prof)
}

/// Default-option M4a build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4a_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_compile_air_m4a_elf_full_prof(forms, caps_str, shk, None, pure, o2, None, None)
}

/// Compile forms into a packed shaken M4a AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4a_elf_packed(forms: Val) -> Val {
    xa_compile_air_m4a_elf_full(forms, "all", true, true, None)
}

/// Compile forms into a hex-encoded M4a AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4a_elf(forms: Val) -> Val {
    let packed = xa_compile_air_m4a_elf_packed(forms);
    xa_chunks_to_hex_loop(tail(packed), None)
}

/// Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    xa_be_a64_build_elf_from_air_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn)
}

/// Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_be_a64_build_elf_from_air(forms, caps_str, shk, pure, o2)
}

/// Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf_packed(forms: Val) -> Val {
    xa_be_a64_compile_elf_packed(forms)
}

/// Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex.
// !caps: (!jit !io !try)
pub fn xa_compile_air_a64_to_elf(forms: Val) -> Val {
    let packed = xa_compile_air_a64_to_elf_packed(forms);
    xa_chunks_to_hex_loop(tail(packed), None)
}

/// Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
pub fn xa_air_m4b_data_tstr(lbl: Val, sval: Val, acc: Val) -> Val {
    let slen = sval.len();
    let rawlen = (17 + slen);
    let pad8 = xa_align8_pad(rawlen);
    let aligned = (rawlen + pad8);
    let hdr = ((aligned * 256) + 16);
    let zpad = (1 + pad8);
    xa_asm(acc, align8(), label(lbl), quad_data(hdr), quad_data(slen), ascii(sval), zero_bytes(zpad))
}

/// Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
pub fn xa_air_m4b_data_bclos(refs: Val, tbl: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let clbl = head(refs);
        let hit = xa_sb_get(clbl, tbl);
        if hit.is_none() {
            xa_air_m4b_data_bclos(tail(refs), tbl, acc)
        } else {
            let spec = tail(hit);
            let flbl = nth(0, spec);
            let arity = nth(1, spec);
            xa_air_m4b_data_bclos(tail(refs), tbl, xa_rt_data_bclo(clbl, flbl, arity, acc))
        }
    }
}

/// Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
pub fn xa_air_m4b_data_z(lbl: Val, n: Val, acc: Val) -> Val {
    xa_asm(acc, label(lbl), zero_bytes(n))
}

/// Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
pub fn xa_air_m4b_rt_data_scalars(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_rt_data_q("rt_cli_argc", 0, __th_1);
    let __th_3 = xa_rt_data_q("rt_cli_argv", 0, __th_2);
    let __th_4 = xa_rt_data_q("rt_cli_envp", 0, __th_3);
    let __th_5 = xa_rt_data_q("rt_main_stk_limit", 0, __th_4);
    let __th_6 = xa_rt_data_q("rt_const_frozen", 0, __th_5);
    let __th_7 = xa_rt_data_q("rt_perm_lock", 0, __th_6);
    let __th_8 = xa_rt_data_q("rt_perm_ptr", 0, __th_7);
    let __th_9 = xa_rt_data_q("rt_perm_end", 0, __th_8);
    let __th_10 = xa_rt_data_q("rt_sym_lock", 0, __th_9);
    let __th_11 = xa_rt_data_q("rt_hash_seed", 0, __th_10);
    let __th_12 = xa_rt_data_q("rt_semi_size", 33554432, __th_11);
    let __th_13 = xa_rt_data_q("rt_multicore_active", 0, __th_12);
    let __th_14 = xa_rt_data_q("rt_weak_swept", 0, __th_13);
    let __th_15 = xa_rt_data_q("rt_node_id", 0, __th_14);
    let __th_16 = xa_rt_data_q("rt_next_local_id", 2, __th_15);
    let __th_17 = xa_rt_data_q("rt_actor_lock", 0, __th_16);
    let __th_18 = xa_rt_data_q("rt_mon_fl_lock", 0, __th_17);
    let __th_19 = xa_rt_data_q("rt_mon_freelist", 0, __th_18);
    let __th_20 = xa_rt_data_q("rt_msg_slab_lock", 0, __th_19);
    let __th_21 = xa_rt_data_q("rt_msg_slab_head", 0, __th_20);
    let __th_22 = xa_rt_data_q("rt_msg_slab_cnt", 0, __th_21);
    let __th_23 = xa_rt_data_q("rt_xf_blk_lock", 0, __th_22);
    let __th_24 = xa_air_m4b_data_z("rt_xf_blk_head", 40, __th_23);
    let __th_25 = xa_air_m4b_data_z("rt_xf_blk_cnt", 40, __th_24);
    let __th_26 = xa_rt_data_q("rt_dead_thr_lock", 0, __th_25);
    let __th_27 = xa_rt_data_q("rt_dead_thr_head", 0, __th_26);
    let __th_28 = xa_rt_data_q("rt_pool_lock", 0, __th_27);
    let __th_29 = xa_rt_data_q("rt_pool_inited", 0, __th_28);
    let __th_30 = xa_rt_data_q("rt_pool_nworkers", 0, __th_29);
    let __th_31 = xa_rt_data_q("rt_pool_wake_seq", 0, __th_30);
    let __th_32 = xa_rt_data_q("rt_pool_l0_lock", 0, __th_31);
    let __th_33 = xa_rt_data_q("rt_pool_l0_job", 0, __th_32);
    let __th_34 = xa_rt_data_q("rt_pool_l0_gen", 0, __th_33);
    let __th_35 = xa_rt_data_q("rt_pool_l0_done", 0, __th_34);
    let __th_36 = xa_rt_data_q("rt_pool_l0_scratch", 0, __th_35);
    let __th_37 = xa_rt_data_q("rt_pool_l1_lock", 0, __th_36);
    let __th_38 = xa_rt_data_q("rt_pool_l1_job", 0, __th_37);
    let __th_39 = xa_rt_data_q("rt_pool_l1_done", 0, __th_38);
    let __th_40 = xa_rt_data_q("rt_pool_l1_helpers", 0, __th_39);
    let __th_41 = xa_rt_data_q("rt_pool_fut_lock", 0, __th_40);
    let __th_42 = xa_rt_data_q("rt_pool_fut_ring", 0, __th_41);
    let __th_43 = xa_rt_data_q("rt_pool_fut_head", 0, __th_42);
    let __th_44 = xa_rt_data_q("rt_pool_fut_tail", 0, __th_43);
    let __th_45 = xa_rt_data_q("rt_peer_lock", 0, __th_44);
    let __th_46 = xa_rt_data_q("rt_listen_fd", -1, __th_45);
    let __th_47 = xa_rt_data_q("rt_listen_port", 0, __th_46);
    let __th_48 = xa_rt_data_q("rt_tcp_conn_cnt", 0, __th_47);
    let __th_49 = xa_rt_data_q("rt_remote_pend", 0, __th_48);
    let __th_50 = xa_rt_data_q("rt_cpend_next", 0, __th_49);
    let __th_51 = xa_rt_data_q("rt_hs_next", 0, __th_50);
    let __th_52 = xa_rt_data_q("rt_ux_fd_lock", 0, __th_51);
    let __th_53 = xa_rt_data_q("rt_ux_fd_generation", 0, __th_52);
    let __th_54 = xa_rt_data_q("rt_proc_lock", 0, __th_53);
    let __th_55 = xa_rt_data_q("rt_proc_generation", 0, __th_54);
    let __th_56 = xa_rt_data_q("rt_rl_stdin_poison", 0, __th_55);
    let __th_57 = xa_rt_data_q("rt_opt_sbworker", 0, __th_56);
    let __th_58 = xa_rt_data_q("m4b_opt_call_cstr", 0, __th_57);
    let __th_59 = xa_rt_data_q("m4b_opt_out_cstr", 0, __th_58);
    let __th_60 = xa_rt_data_q("m4b_opt_outelf_cstr", 0, __th_59);
    let __th_61 = xa_rt_data_q("m4b_opt_outelfhex_cstr", 0, __th_60);
    let __th_62 = xa_rt_data_q("m4b_opt_jit_cstr", 0, __th_61);
    let __th_63 = xa_rt_data_q("m4b_opt_bench", 0, __th_62);
    let __th_64 = xa_rt_data_q("m4b_opt_gcstats", 0, __th_63);
    let __th_65 = xa_rt_data_q("m4b_opt_raw", 0, __th_64);
    let __th_66 = xa_rt_data_q("m4b_opt_fmtprog", 0, __th_65);
    let __th_67 = xa_rt_data_q("m4b_opt_profile", 0, __th_66);
    let __th_68 = xa_rt_data_q("m4b_opt_profjson", 0, __th_67);
    let __th_69 = xa_rt_data_q("m4b_opt_compd", 0, __th_68);
    let __th_70 = xa_rt_data_q("m4b_opt_rinit", 0, __th_69);
    let __th_71 = xa_rt_data_q("m4b_opt_rstep", 0, __th_70);
    let __th_72 = xa_rt_data_q("m4b_opt_rreply", 0, __th_71);
    let __th_73 = xa_rt_data_q("m4b_opt_tsep", 0, __th_72);
    let __th_74 = xa_rt_data_q("m4b_opt_sfile", 0, __th_73);
    let __th_75 = xa_rt_data_q("rt_has_avx2_fma", 0, __th_74);
    let __th_76 = xa_rt_data_q("rt_has_sha_ni", 0, __th_75);
    let __th_77 = xa_rt_data_q("rt_nur_rsv_base", 0, __th_76);
    xa_rt_data_q("rt_nur_rsv_end", 0, __th_77)
}

/// Emit CLI flag C-strings and tagged runtime error/bench/GC-stats messages for M4b.
pub fn xa_air_m4b_rt_data_cstrs(acc: Val) -> Val {
    let __th_1 = acc;
    let __th_2 = xa_rt_data_cstr("m4b_str_t_raw", "t", __th_1);
    let __th_3 = xa_rt_data_cstr("m4b_str_ok_raw", "ok", __th_2);
    let __th_4 = xa_rt_data_cstr("m4b_str_err_raw", "err", __th_3);
    let __th_5 = xa_rt_data_cstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4);
    let __th_6 = xa_rt_data_cstr("m4b_fl_dashdash", "--", __th_5);
    let __th_7 = xa_rt_data_cstr("m4b_fl_gcsize", "--gc-size", __th_6);
    let __th_8 = xa_rt_data_cstr("m4b_fl_gcthresh", "--gc-thresh", __th_7);
    let __th_9 = xa_rt_data_cstr("m4b_fl_gcs", "-s", __th_8);
    let __th_10 = xa_rt_data_cstr("m4b_fl_sbworker", "--sandbox-worker", __th_9);
    let __th_11 = xa_rt_data_cstr("m4b_fl_call", "--call", __th_10);
    let __th_12 = xa_rt_data_cstr("m4b_fl_arg", "--arg", __th_11);
    let __th_13 = xa_rt_data_cstr("m4b_fl_intarg", "--int-arg", __th_12);
    let __th_14 = xa_rt_data_cstr("m4b_fl_args", "--args", __th_13);
    let __th_15 = xa_rt_data_cstr("m4b_fl_filearg", "--file-arg", __th_14);
    let __th_16 = xa_rt_data_cstr("m4b_fl_filearg2", "--file-arg2", __th_15);
    let __th_17 = xa_rt_data_cstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_16);
    let __th_18 = xa_rt_data_cstr("m4b_fl_alnmanifest", "--aln-manifest", __th_17);
    let __th_19 = xa_rt_data_cstr("m4b_fl_out", "--out", __th_18);
    let __th_20 = xa_rt_data_cstr("m4b_fl_outelf", "--out-elf", __th_19);
    let __th_21 = xa_rt_data_cstr("m4b_fl_outelfhex", "--out-elf-hex", __th_20);
    let __th_22 = xa_rt_data_cstr("m4b_fl_jitaln", "--jit-aln", __th_21);
    let __th_23 = xa_rt_data_cstr("m4b_fl_bench", "--bench", __th_22);
    let __th_24 = xa_rt_data_cstr("m4b_fl_gcstats", "--gc-stats", __th_23);
    let __th_25 = xa_rt_data_cstr("m4b_fl_raw", "--raw", __th_24);
    let __th_26 = xa_rt_data_cstr("m4b_fl_fmtprog", "--format-program", __th_25);
    let __th_27 = xa_rt_data_cstr("m4b_fl_profile", "--profile", __th_26);
    let __th_28 = xa_rt_data_cstr("m4b_fl_profjson", "--profile-json", __th_27);
    let __th_29 = xa_rt_data_cstr("m4b_fl_compd", "--compile-daemon", __th_28);
    let __th_30 = xa_rt_data_cstr("m4b_fl_rinit", "--repl-init", __th_29);
    let __th_31 = xa_rt_data_cstr("m4b_fl_rstep", "--repl-step", __th_30);
    let __th_32 = xa_rt_data_cstr("m4b_fl_rreply", "--repl-reply", __th_31);
    let __th_33 = xa_rt_data_cstr("m4b_fl_tsep", "--turn-sep", __th_32);
    let __th_34 = xa_rt_data_cstr("m4b_fl_sfile", "--script-file", __th_33);
    let __th_35 = xa_rt_data_cstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_34);
    let __th_36 = xa_air_m4b_data_tstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_35);
    let __th_37 = xa_air_m4b_data_tstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_36);
    let __th_38 = xa_air_m4b_data_tstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_37);
    let __th_39 = xa_air_m4b_data_tstr("m4b_msg_bad_call", "Unknown exported function\n", __th_38);
    let __th_40 = xa_air_m4b_data_tstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_39);
    let __th_41 = xa_air_m4b_data_tstr("m4b_msg_nl", "\n", __th_40);
    let __th_42 = xa_air_m4b_data_tstr("m4b_msg_dot", ".", __th_41);
    let __th_43 = xa_air_m4b_data_tstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_42);
    let __th_44 = xa_air_m4b_data_tstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_43);
    let __th_45 = xa_air_m4b_data_tstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_44);
    let __th_46 = xa_air_m4b_data_tstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_45);
    let __th_47 = xa_air_m4b_data_tstr("m4b_msg_gc_minor", " MINOR=", __th_46);
    let __th_48 = xa_air_m4b_data_tstr("m4b_msg_gc_major", " MAJOR=", __th_47);
    xa_air_m4b_data_tstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_48)
}

/// Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
pub fn xa_air_m4b_rt_jsym_strs(syms: Val, idx: Val, acc: Val) -> Val {
    if syms.is_none() {
        acc
    } else {
        xa_air_m4b_rt_jsym_strs(tail(syms), (idx + 1), xa_rt_data_cstr(concat("rt_js_", idx.to_string()), head(syms), acc))
    }
}

/// Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
pub fn xa_air_m4b_rt_jsym_ents(syms: Val, idx: Val, acc: Val) -> Val {
    if syms.is_none() {
        xa_asm(acc, quad_data(0), quad_data(0))
    } else {
        let lbl = concat("rt_js_", idx.to_string());
        xa_asm(acc, quad_label(lbl), quad_label(head(syms)), xa_air_m4b_rt_jsym_ents(tail(syms), (idx + 1)))
    }
}

/// Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
/// AIR x86-64 JIT, never the legacy codegen) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
pub fn xa_air_m4b_rt_symtab_onto(jit_syms: Val, acc: Val) -> Val {
    if jit_syms.is_none() {
        xa_asm(acc, label("rt_jit_symtab"), quad_data(0), quad_data(0))
    } else {
        let acc1 = xa_asm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zero_bytes(1), align8());
        let __th_1 = acc1;
        let __th_2 = xa_air_m4b_rt_jsym_strs(jit_syms, 0, __th_1);
        let __th_3 = xa_asm_lbl("rt_jit_symtab", __th_2);
        let __th_4 = xa_op1("quad-label", "rt_js_arch", __th_3);
        let __th_5 = xa_op1("quad-data", 1, __th_4);
        xa_air_m4b_rt_jsym_ents(jit_syms, 0, __th_5)
    }
}

/// Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
pub fn xa_asm_lbl(nm: Val, acc: Val) -> Val {
    cons(vec![0, nm], acc)
}

/// Record all string-named label definitions from an IR data list into an assembler label table.
pub fn xa_air_m4b_collect_data_lbls(xs: Val, tbl: Val) -> Val {
    if xs.is_none() {
        tbl
    } else {
        let f = head(xs);
        if (pairp(f) && (head(f) == 0) && stringp(nth(1, f))) {
            xa_air_m4b_collect_data_lbls(tail(xs), xa_lbl_put(nth(1, f), true, tbl))
        } else {
            xa_air_m4b_collect_data_lbls(tail(xs), tbl)
        }
    }
}

/// Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
pub fn xa_air_m4b_rt_data_opts(bclo_refs: Val, jit_syms: Val) -> Val {
    let __th_1 = xa_asm(
        None,
        align8(),
        label("rt_static_roots_start"),
        label("rt_val_t"),
        quad_data(7),
        label("rt_val_empty_str"),
        quad_data(7),
        label("rt_user_cli_list"),
        quad_data(7),
        label("rt_cli_call_args"),
        quad_data(7),
        label("rt_static_roots_end"),
        label("rt_str_empty"),
        quad_data(6160),
        quad_data(0),
        quad_data(0),
        label("m4b_bench_ts0"),
        zero_bytes(16),
        label("m4b_bench_ts1"),
        zero_bytes(16),
        label("rt_sym_buckets"),
        zero_bytes(8),
        label("rt_actor_buckets"),
        zero_bytes(8192),
        label("rt_pool_l0_inline_job"),
        zero_bytes(2112),
        label("rt_pool_l1_inline_job"),
        zero_bytes(320),
        label("rt_peer_buckets"),
        zero_bytes(2048),
        label("rt_conn_pend"),
        zero_bytes(2048),
        label("rt_hs_slots"),
        zero_bytes(256),
        label("rt_unix_fd_tab"),
        zero_bytes(32768),
        label("rt_proc_tab"),
        zero_bytes(2048),
        align8(),
        label("m4b_shani_shuf"),
        xa_rt_act_emit_u32s_onto(vec![66051, 67438087, 134810123, 202182159]),
        label("m4b_shani_k32"),
        xa_rt_act_emit_u32s_onto(xa_rt_act_sha_k_list()),
        align8()
    );
    let __th_2 = xa_air_m4b_rt_data_scalars(__th_1);
    let __th_3 = xa_air_m4b_rt_data_cstrs(__th_2);
    let __th_4 = xa_air_m4b_data_bclos(bclo_refs, xa_air_rt_bclo_table(), __th_3);
    let __th_5 = xa_air_m4b_rt_symtab_onto(jit_syms, __th_4);
    reverse(__th_5)
}

/// Assemble M4b runtime `.data` without a JIT symbol table.
pub fn xa_air_m4b_rt_data(bclo_refs: Val) -> Val {
    xa_air_m4b_rt_data_opts(bclo_refs, None)
}

/// Emit the M4b `_start` entry: pre-scan GC/worker flags, mmap TC+nursery, detect CPU features, run init, dispatch `xa-cli-main` or `--call`.
pub fn xa_air_m4b_tramp_start_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("_start"),
        mov_rm(7, 4, 0),
        lea_rm(6, 4, 8),
        mov_ripr("rt_cli_argc", 7),
        mov_ripr("rt_cli_argv", 6),
        mov_rr(2, 7),
        add_ri(2, 1),
        shl_ri(2, 3),
        add_rr(2, 6),
        mov_ripr("rt_cli_envp", 2),
        and_ri(4, -16),
        mov_ri(15, 1),
        label(".Lm4b_pre_lp"),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_sbworker"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_gc"),
        mov_ri(0, 1),
        mov_ripr("rt_opt_sbworker", 0),
        jmp(".Lm4b_pre_nx"),
        label(".Lm4b_pre_gc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_pre_gcsz"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_pre_nx"),
        label(".Lm4b_pre_gcsz"),
        add_ri(15, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(15, 8),
        jcc("ge", ".Lm4b_pre_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 15),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_pre_dn"),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_num_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_num_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_pre_nx"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_pre_nx"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        cmp_ri(0, 1073741824),
        jcc("le", ".Lm4b_num_nx"),
        mov_ri(0, 1073741824),
        label(".Lm4b_num_nx"),
        add_ri(1, 1),
        jmp(".Lm4b_num_lp"),
        label(".Lm4b_num_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_pre_nx"),
        cmp_ri(0, 65536),
        jcc("ae", ".Lm4b_num_ok"),
        mov_ri(0, 65536),
        label(".Lm4b_num_ok"),
        add_ri(0, 4095),
        and_ri(0, -4096),
        mov_ripr("rt_semi_size", 0),
        label(".Lm4b_pre_nx"),
        add_ri(15, 1),
        jmp(".Lm4b_pre_lp"),
        label(".Lm4b_pre_dn"),
        mov_ri(7, 0),
        mov_ri(6, 131072),
        mov_ri(2, 3),
        mov_ri(10, 34),
        mov_ri(8, -1),
        mov_ri(9, 0),
        mov_ri(0, 9),
        syscall(),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(14, 0),
        mov_ri(7, 4097),
        mov_rr(6, 14),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_oom"),
        mov_gsr(0, 14),
        mov_ri(11, 7),
        mov_gsr(65480, 11),
        mov_rrip(3, "rt_semi_size"),
        mov_rr(7, 3),
        call("rt_w1s_init_heap"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_oom"),
        mov_rr(2, 0),
        add_rr(2, 3),
        mov_gsr(16, 0),
        mov_gsr(24, 2),
        mov_gsr(32, 3),
        mov_rr(12, 0),
        mov_rr(13, 2),
        mov_rr(0, 4),
        sub_ri(0, 6291456),
        mov_gsr(504, 0),
        lea_rip(0, "rt_str_empty"),
        add_ri(0, 2),
        mov_ripr("rt_val_empty_str", 0),
        mov_ri(5, 0),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call("rt_sigaction_ign_pipe"),
        call("rt_init_main_stk"),
        call("m4b_detect_cpu_features"),
        call("rt_cli_env_telemetry"),
        test_ri(0, 1),
        jcc("e", ".Lm4b_env_nogc"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_gcstats", 1),
        label(".Lm4b_env_nogc"),
        test_ri(0, 2),
        jcc("e", ".Lm4b_env_noprof"),
        mov_ri(1, 1),
        mov_ripr("m4b_opt_profile", 1),
        mov_ripr("m4b_opt_profjson", 1),
        label(".Lm4b_env_noprof"),
        lea_rip(7, "m4b_str_t_raw"),
        mov_ri(6, 1),
        call("rt_intern_buf"),
        mov_ripr("rt_val_t", 0),
        call("m4b_parse_cli_dashdash"),
        call("xa_init_program"),
        call("rt_freeze_const_globals"),
        mov_rrip(0, "rt_opt_sbworker"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_chk_climain"),
        jmp("rt_sandbox_worker_main"),
        label(".Lm4b_chk_climain"),
        lea_rip(7, "xa_exports_table"),
        lea_rip(6, "m4b_cstr_xa_cli_main"),
        call("rt_find_export"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_nocli"),
        mov_rr(7, 0),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_rr(14, 0),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_climain_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_climain_exit"),
        call("m4b_print_gc_stats"),
        label(".Lm4b_climain_exit"),
        mov_ri(7, 0),
        test_ri(14, 7),
        jcc("ne", ".Lm4b_do_exit"),
        mov_rr(7, 14),
        sar_ri(7, 3),
        jmp(".Lm4b_do_exit"),
        label(".Lm4b_nocli"),
        call("rt_cli_validate_flags"),
        call("m4b_run_cli_call"),
        mov_rrip(0, "m4b_opt_profile"),
        mov_rrip(1, "m4b_opt_profjson"),
        or_rr(0, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_nocli_gc"),
        mov_rr(7, 1),
        call("rt_print_profile"),
        label(".Lm4b_nocli_gc"),
        mov_rrip(0, "m4b_opt_gcstats"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_exit0"),
        call("m4b_print_gc_stats"),
        label(".Lm4b_exit0"),
        mov_ri(7, 0),
        label(".Lm4b_do_exit"),
        mov_ri(0, 231),
        syscall(),
        label(".Lm4b_oom"),
        mov_ri(7, 1),
        mov_ri(0, 231),
        syscall()
    )
}

/// Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
pub fn xa_air_m4b_tramp_cli_helpers_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("m4b_detect_cpu_features"),
        push(3),
        mov_ri(0, 0),
        mov_ripr("rt_has_avx2_fma", 0),
        mov_ripr("rt_has_sha_ni", 0),
        cpuid(),
        mov_rr(8, 0),
        cmp_ri(8, 7),
        jcc("b", ".Lm4b_cpu_done"),
        mov_ri(0, 1),
        cpuid(),
        mov_rr(9, 1),
        mov_rr(10, 9),
        and_ri(10, 402657280),
        cmp_ri(10, 402657280),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        xor_rr(1, 1),
        xgetbv(),
        and_ri(0, 6),
        cmp_ri(0, 6),
        jcc("ne", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 32),
        jcc("e", ".Lm4b_cpu_chk_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_avx2_fma", 0),
        label(".Lm4b_cpu_chk_shani"),
        mov_rr(10, 9),
        and_ri(10, 524800),
        cmp_ri(10, 524800),
        jcc("ne", ".Lm4b_cpu_done"),
        mov_ri(0, 7),
        xor_rr(1, 1),
        cpuid(),
        test_ri(3, 536870912),
        jcc("e", ".Lm4b_cpu_done"),
        mov_rrip(8, "rt_cli_envp"),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        label(".Lm4b_shani_env_lp"),
        mov_rm(9, 8, 0),
        cmp_ri(9, 0),
        jcc("e", ".Lm4b_cpu_set_shani"),
        add_ri(8, 8),
        lea_rip(10, "m4b_env_no_shani"),
        mov_ri(11, 16),
        label(".Lm4b_shani_env_cmp"),
        cmp_ri(11, 0),
        jcc("e", ".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        movzx_rm8(2, 10, 0),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_shani_env_lp"),
        add_ri(9, 1),
        add_ri(10, 1),
        sub_ri(11, 1),
        jmp(".Lm4b_shani_env_cmp"),
        label(".Lm4b_shani_env_hit"),
        movzx_rm8(0, 9, 0),
        cmp_ri(0, 49),
        jcc("ne", ".Lm4b_cpu_set_shani"),
        movzx_rm8(0, 9, 1),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cpu_done"),
        label(".Lm4b_cpu_set_shani"),
        mov_ri(0, 1),
        mov_ripr("rt_has_sha_ni", 0),
        label(".Lm4b_cpu_done"),
        pop(3),
        ret(),
        label("m4b_cstr_eq"),
        mov_ri(2, 0),
        label(".Lm4b_ce_lp"),
        movzx_rx8(0, 7, 2),
        movzx_rx8(1, 6, 2),
        cmp_rr(0, 1),
        jcc("ne", ".Lm4b_ce_no"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ce_yes"),
        add_ri(2, 1),
        jmp(".Lm4b_ce_lp"),
        label(".Lm4b_ce_yes"),
        mov_ri(0, 1),
        ret(),
        label(".Lm4b_ce_no"),
        mov_ri(0, 0),
        ret(),
        label("m4b_cstr_len"),
        mov_ri(0, 0),
        label(".Lm4b_cl_lp"),
        movzx_rx8(1, 7, 0),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cl_dn"),
        add_ri(0, 1),
        jmp(".Lm4b_cl_lp"),
        label(".Lm4b_cl_dn"),
        ret(),
        label("m4b_write_u64"),
        push(5),
        mov_rr(5, 4),
        sub_ri(4, 32),
        mov_mr(5, -32, 7),
        mov_rr(0, 6),
        mov_rr(8, 5),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_wu_lp"),
        sub_ri(8, 1),
        mov_ri(2, 48),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_wr"),
        label(".Lm4b_wu_lp"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_wu_wr"),
        mov_ri(2, 0),
        mov_ri(1, 10),
        div_r(1),
        add_ri(2, 48),
        sub_ri(8, 1),
        mov_mr8(8, 0, 2),
        jmp(".Lm4b_wu_lp"),
        label(".Lm4b_wu_wr"),
        mov_rm(7, 5, -32),
        mov_rr(6, 8),
        mov_rr(2, 5),
        sub_rr(2, 8),
        call("rt_write_all"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label("m4b_print_gc_stats"),
        push(5),
        mov_rr(5, 4),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        mov_rgs(0, 152),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_peak"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 168),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_alloc"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 160),
        mov_rr(0, 12),
        mov_rgs(1, 16),
        sub_rr(0, 1),
        add_rr(6, 0),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_minor"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 144),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_major"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rgs(6, 152),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_gc_wswept"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_rrip(6, "rt_weak_swept"),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        pop(5),
        ret(),
        label("m4b_parse_cli_dashdash"),
        push(5),
        mov_rr(5, 4),
        push_i(1),
        push_i(7),
        sub_ri(4, 16),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        mov_ri(10, 1),
        label(".Lm4b_dd_find"),
        cmp_rr(10, 8),
        jcc("ge", ".Lm4b_dd_dn"),
        mov_mr(5, -24, 10),
        mov_rx64(7, 9, 10),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        mov_rm(10, 5, -24),
        mov_rrip(8, "rt_cli_argc"),
        mov_rrip(9, "rt_cli_argv"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_dd_build"),
        add_ri(10, 1),
        jmp(".Lm4b_dd_find"),
        label(".Lm4b_dd_build"),
        add_ri(10, 1),
        mov_mr(5, -24, 10),
        sub_ri(8, 1),
        mov_mr(5, -32, 8),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        label(".Lm4b_dd_lp"),
        mov_rm(1, 5, -32),
        mov_rm(2, 5, -24),
        cmp_rr(1, 2),
        jcc("l", ".Lm4b_dd_st"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        mov_rm(1, 5, -32),
        sub_ri(1, 1),
        mov_mr(5, -32, 1),
        jmp(".Lm4b_dd_lp"),
        label(".Lm4b_dd_st"),
        mov_rm(0, 5, -16),
        mov_ripr("rt_user_cli_list", 0),
        label(".Lm4b_dd_dn"),
        mov_rr(4, 5),
        pop(5),
        ret()
    )
}

/// Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
pub fn xa_air_m4b_tramp_cli_call_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("m4b_run_cli_call"),
        push(5),
        mov_rr(5, 4),
        push_i(3),
        push_i(7),
        push_i(7),
        push_i(7),
        sub_ri(4, 48),
        mov_ri(0, 1),
        mov_mr(5, -40, 0),
        label(".Lm4b_cf_lp"),
        mov_rm(1, 5, -40),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_dn"),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_dashdash"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_dn"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_call"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_call_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_arg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_arg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_intarg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_intarg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_mr(5, -48, 7),
        call("m4b_cstr_len"),
        mov_rm(7, 5, -48),
        mov_rr(6, 0),
        call("rt_cstr_to_num"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_args"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_args"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_w1s_str_from_cstr"),
        mov_rr(7, 0),
        call("rt_b_parse_lisp"),
        mov_rr(7, 0),
        call("rt_cli_args_list"),
        mov_mr(5, -24, 0),
        label(".Lm4b_cfa_lp"),
        mov_rm(0, 5, -24),
        mov_rr(1, 0),
        and_ri(1, 7),
        cmp_ri(1, 1),
        jcc("ne", ".Lm4b_cf_nx"),
        mov_rm(7, 0, 7),
        mov_rm(2, 0, 15),
        mov_mr(5, -24, 2),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cfa_lp"),
        label(".Lm4b_cf_bench"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_bench"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        mov_ri(0, 0),
        mov_ri(1, 0),
        label(".Lm4b_bn_lp"),
        movzx_rx8(2, 7, 1),
        cmp_ri(2, 0),
        jcc("e", ".Lm4b_bn_dn"),
        sub_ri(2, 48),
        cmp_ri(2, 0),
        jcc("l", ".Lm4b_cf_bad"),
        cmp_ri(2, 9),
        jcc("g", ".Lm4b_cf_bad"),
        imul_rri(0, 0, 10),
        add_rr(0, 2),
        add_ri(1, 1),
        cmp_ri(1, 18),
        jcc("g", ".Lm4b_cf_bad"),
        jmp(".Lm4b_bn_lp"),
        label(".Lm4b_bn_dn"),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cf_bad"),
        mov_ripr("m4b_opt_bench", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_gcs"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcstats"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_raw"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_gcstats", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_raw"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_raw"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skipgc"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_raw", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skipgc"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_filearg2"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnfilearg"),
        label(".Lm4b_cf_do_filearg"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnfilearg"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnfilearg"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_alnmanifest"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_alnmanifest"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        call("rt_cli_aln_manifest"),
        mov_rr(7, 0),
        mov_rm(6, 5, -16),
        call("rt_b_cons"),
        mov_mr(5, -16, 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_out"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_out"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_out_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelf"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelf"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelf_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_outelfhex"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_outelfhex"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_outelfhex_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_jitaln"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_jitaln"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_jit_cstr", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_prof"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_profj"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_profj"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_profjson"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_fmtp"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_profile", 0),
        mov_ripr("m4b_opt_profjson", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_fmtp"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_fmtprog"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_compd"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_fmtprog", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_compd"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_compd"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rinit"),
        mov_ri(0, 1),
        mov_ripr("m4b_opt_compd", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rinit"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rinit"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rinit", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rstep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rstep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rstep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_rreply"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_rreply"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_rreply", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_tsep"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_tsep"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_tsep", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_sfile"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_sfile"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(0, 9, 1),
        mov_ripr("m4b_opt_sfile", 0),
        jmp(".Lm4b_cf_nx"),
        label(".Lm4b_cf_skgc2"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcsize"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcthresh"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        mov_rrip(9, "rt_cli_argv"),
        mov_rx64(7, 9, 1),
        lea_rip(6, "m4b_fl_gcs"),
        call("m4b_cstr_eq"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_cf_nx"),
        label(".Lm4b_cf_sk1"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_rrip(8, "rt_cli_argc"),
        cmp_rr(1, 8),
        jcc("ge", ".Lm4b_cf_bad"),
        mov_mr(5, -40, 1),
        label(".Lm4b_cf_nx"),
        mov_rm(1, 5, -40),
        add_ri(1, 1),
        mov_mr(5, -40, 1),
        jmp(".Lm4b_cf_lp"),
        label(".Lm4b_cf_dn"),
        mov_rm(7, 5, -16),
        call("rt_b_reverse"),
        mov_ripr("rt_cli_call_args", 0),
        mov_rrip(0, "m4b_opt_compd"),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_rc_chkrepl"),
        call("rt_cli_run_comp_daemon"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkrepl"),
        mov_rrip(7, "m4b_opt_rinit"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_chkjit"),
        mov_rrip(6, "m4b_opt_rstep"),
        mov_rrip(2, "m4b_opt_rreply"),
        mov_rrip(1, "m4b_opt_tsep"),
        mov_rrip(8, "m4b_opt_sfile"),
        mov_rrip(9, "m4b_opt_raw"),
        call("rt_cli_run_repl"),
        jmp(".Lm4b_rc_ret"),
        label(".Lm4b_rc_chkjit"),
        mov_rrip(7, "m4b_opt_jit_cstr"),
        cmp_ri(7, 0),
        jcc("e", ".Lm4b_rc_nojit"),
        call("rt_cli_aln_file_arg"),
        mov_rr(7, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        mov_rrip(2, "rt_cli_call_args"),
        call("rt_w2s_jit_cli_exec"),
        mov_mr(5, -32, 0),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        jmp(".Lm4b_rc_out"),
        label(".Lm4b_rc_nojit"),
        mov_rrip(6, "m4b_opt_call_cstr"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_ret"),
        lea_rip(7, "xa_exports_table"),
        call("rt_find_export"),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_rc_found"),
        lea_rip(7, "m4b_msg_bad_call"),
        add_ri(7, 2),
        call("rt_fatal_str"),
        label(".Lm4b_rc_found"),
        mov_mr(5, -64, 0),
        mov_rrip(1, "m4b_opt_bench"),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_hi"),
        mov_ri(1, 1),
        label(".Lm4b_rc_hi"),
        mov_mr(5, -48, 1),
        mov_mr(5, -56, 1),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_blp"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts0"),
        syscall(),
        label(".Lm4b_rc_blp"),
        mov_rm(7, 5, -64),
        mov_rrip(6, "rt_cli_call_args"),
        call("rt_apply_list"),
        mov_mr(5, -32, 0),
        mov_rm(1, 5, -56),
        sub_ri(1, 1),
        mov_mr(5, -56, 1),
        cmp_ri(1, 0),
        jcc("g", ".Lm4b_rc_blp"),
        mov_rrip(0, "m4b_opt_bench"),
        cmp_ri(0, 0),
        jcc("le", ".Lm4b_rc_out"),
        mov_ri(0, 228),
        mov_ri(7, 1),
        lea_rip(6, "m4b_bench_ts1"),
        syscall(),
        mov_rrip(0, "m4b_bench_ts1"),
        mov_rrip(1, "m4b_bench_ts0"),
        sub_rr(0, 1),
        mov_ri(2, 1000000000),
        imul_rr(0, 2),
        lea_rip(8, "m4b_bench_ts1"),
        mov_rm(1, 8, 8),
        add_rr(0, 1),
        lea_rip(8, "m4b_bench_ts0"),
        mov_rm(1, 8, 8),
        sub_rr(0, 1),
        mov_rm(1, 5, -48),
        mov_ri(2, 1000),
        imul_rr(1, 2),
        mov_ri(2, 0),
        div_r(1),
        mov_ri(1, 1000),
        mov_ri(2, 0),
        div_r(1),
        mov_mr(5, -72, 0),
        mov_mr(5, -80, 2),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bench_pfx"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -72),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_dot"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_rm(6, 5, -80),
        mov_ri(7, 2),
        call("m4b_write_u64"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_nl"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        label(".Lm4b_rc_out"),
        mov_rm(7, 5, -32),
        mov_rrip(6, "m4b_opt_fmtprog"),
        cmp_ri(6, 0),
        jcc("e", ".Lm4b_rc_raw"),
        mov_ri(6, 2),
        jmp(".Lm4b_rc_emit"),
        label(".Lm4b_rc_raw"),
        mov_rrip(6, "m4b_opt_raw"),
        label(".Lm4b_rc_emit"),
        mov_rrip(2, "m4b_opt_out_cstr"),
        mov_rrip(1, "m4b_opt_outelf_cstr"),
        mov_rrip(8, "m4b_opt_outelfhex_cstr"),
        call("rt_cli_emit_result"),
        call("rt_w2s_jit_cli_cleanup"),
        label(".Lm4b_rc_ret"),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_cf_bad"),
        mov_ri(7, 2),
        lea_rip(6, "m4b_msg_bad_cli"),
        add_ri(6, 2),
        call("rt_write_cstr"),
        mov_ri(7, 2),
        mov_ri(0, 231),
        syscall()
    )
}

/// Emit M4b assembly trampolines `rt_gc_entry`, `rt_call_clo` (with 6+ arg unpacker), and `rt_call_clo_vec`.
pub fn xa_air_m4b_tramp_clo_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_gc_entry"),
        push(5),
        mov_rr(5, 4),
        push_i(3),
        push(3),
        push(14),
        push(15),
        call("rt_gc_run"),
        pop(15),
        pop(14),
        pop(3),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label("rt_call_clo"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        cmp_ri(0, -1),
        jcc("ne", ".Lm4b_cclo_chk"),
        mov_rr(7, 6),
        mov_rr(6, 2),
        jmp_r(11),
        label(".Lm4b_cclo_chk"),
        cmp_rr(0, 6),
        jcc("ne", "rt_err_arity_clo"),
        label(".Lm4b_cclo_unpack"),
        cmp_ri(6, 6),
        jcc("le", ".Lm4b_cclo_regs"),
        mov_rgs(8, 0),
        add_ri(8, 512),
        mov_rr(1, 6),
        sub_ri(1, 6),
        cmp_ri(1, 1024),
        jcc("a", "rt_err_arity"),
        mov_gsr(200, 1),
        mov_ri(9, 0),
        label(".Lm4b_cclo_xlp"),
        cmp_rr(9, 1),
        jcc("ae", ".Lm4b_cclo_regs"),
        mov_rr(0, 9),
        add_ri(0, 6),
        mov_rx64(7, 2, 0),
        mov_xr64(8, 9, 7),
        add_ri(9, 1),
        jmp(".Lm4b_cclo_xlp"),
        label(".Lm4b_cclo_regs"),
        mov_rr(0, 2),
        cmp_ri(6, 1),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(7, 0, 0),
        cmp_ri(6, 2),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rr(1, 6),
        mov_rm(6, 0, 8),
        cmp_ri(1, 3),
        jcc("l", ".Lm4b_cclo_go"),
        mov_rm(2, 0, 16),
        cmp_ri(1, 4),
        jcc("l", ".Lm4b_cclo_go"),
        cmp_ri(1, 5),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(8, 0, 32),
        cmp_ri(1, 6),
        jcc("l", ".Lm4b_cclo_4"),
        mov_rm(9, 0, 40),
        label(".Lm4b_cclo_4"),
        mov_rm(1, 0, 24),
        label(".Lm4b_cclo_go"),
        jmp_r(11),
        xa_air_rt_emit_tail_guard_x64_onto,
        label("rt_call_clo_vec"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", "rt_err_notfn"),
        mov_rr(0, 6),
        and_ri(0, 7),
        cmp_ri(0, 5),
        jcc("ne", "rt_err_type"),
        mov_rm(0, 6, -5),
        and_ri(0, 248),
        cmp_ri(0, 104),
        jcc("ne", "rt_err_type"),
        mov_rr(10, 7),
        mov_rm(11, 10, 4),
        mov_rm(0, 10, 12),
        mov_rm(2, 6, 3),
        lea_rm(6, 6, 11),
        cmp_ri(0, -1),
        jcc("e", ".Lm4b_ccv_var"),
        cmp_rr(0, 2),
        jcc("ne", ".Lm4b_ccv_arerr"),
        mov_rr(0, 6),
        mov_rr(6, 2),
        mov_rr(2, 0),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_ccv_arerr"),
        mov_rr(6, 2),
        jmp("rt_err_arity_clo"),
        label(".Lm4b_ccv_var"),
        cmp_ri(2, 1030),
        jcc("a", "rt_prim_oob"),
        mov_rr(0, 2),
        shl_ri(0, 3),
        add_ri(0, 32),
        mov_rgs(8, 504),
        cmp_ri(8, 0),
        jcc("e", ".Lm4b_ccv_stk"),
        add_rr(8, 0),
        cmp_rr(4, 8),
        jcc("be", "rt_sb_stack_err"),
        label(".Lm4b_ccv_stk"),
        push(5),
        mov_rr(5, 4),
        mov_rr(1, 2),
        or_ri(1, 1),
        push(1),
        mov_rr(0, 1),
        shl_ri(0, 3),
        sub_rr(4, 0),
        mov_ri(0, 7),
        mov_mr(5, -16, 0),
        mov_ri(8, 0),
        label(".Lm4b_ccv_cp"),
        cmp_rr(8, 2),
        jcc("ae", ".Lm4b_ccv_call"),
        mov_rx64(0, 6, 8),
        mov_xr64(4, 8, 0),
        add_ri(8, 1),
        jmp(".Lm4b_ccv_cp"),
        label(".Lm4b_ccv_call"),
        mov_rr(7, 2),
        mov_rr(6, 4),
        call_r(11),
        mov_rgs(11, 224),
        cmp_rr(11, 4),
        jcc("ne", ".Lm4b_ccv_nomv"),
        lea_rm(11, 5, 16),
        mov_gsr(224, 11),
        label(".Lm4b_ccv_nomv"),
        mov_rr(4, 5),
        pop(5),
        ret()
    )
}

/// Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
pub fn xa_air_m4b_tramp_try_unwind_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_catch_barrier"),
        push(0),
        push(1),
        push(2),
        mov_rgs(1, 208),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_cb_zero"),
        lea_rm(2, 1, 32),
        mov_rgs(0, 0),
        add_ri(0, 63392),
        cmp_rr(2, 0),
        jcc("ne", ".Lm4b_cb_nj"),
        mov_rgs(2, 0),
        add_ri(2, 66624),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_nj"),
        cmp_rr(2, 0),
        jcc("b", ".Lm4b_cb_push"),
        mov_rgs(0, 0),
        add_ri(0, 69632),
        cmp_rr(2, 0),
        jcc("ae", "rt_err_catch_depth"),
        jmp(".Lm4b_cb_push"),
        label(".Lm4b_cb_zero"),
        mov_rgs(2, 0),
        add_ri(2, 8704),
        label(".Lm4b_cb_push"),
        mov_mr(2, 0, 1),
        mov_mr(2, 8, 5),
        lea_rm(0, 4, 32),
        mov_mr(2, 16, 0),
        lea_rip(0, "rt_bad_ret"),
        mov_mr(2, 24, 0),
        mov_gsr(208, 2),
        pop(2),
        pop(1),
        pop(0),
        ret(),
        label("rt_bad_ret"),
        lea_rip(7, "m4b_msg_bad_ret"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label("rt_unwind_return"),
        mov_rgs(9, 208),
        cmp_ri(9, 0),
        jcc("e", "rt_bad_ret"),
        mov_rgs(0, 65496),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_ur_noar"),
        push(7),
        push(9),
        mov_rr(10, 4),
        and_ri(4, -16),
        push(10),
        sub_ri(4, 8),
        mov_rm(7, 9, 8),
        mov_rr(6, 9),
        call("rt_arena_unwind_to"),
        add_ri(4, 8),
        pop(10),
        mov_rr(4, 10),
        pop(9),
        pop(7),
        label(".Lm4b_ur_noar"),
        mov_rm(10, 9, 0),
        mov_gsr(208, 10),
        mov_rm(5, 9, 8),
        mov_rm(4, 9, 16),
        mov_ri(11, 0),
        mov_gsr(224, 11),
        mov_rm(11, 9, 24),
        mov_rr(0, 7),
        jmp_r(11),
        label("rt_b_xa_try"),
        mov_rgs(0, 320),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_try_mok"),
        cmp_ri(0, 3),
        jcc("ne", ".Lm4b_try_nested"),
        label(".Lm4b_try_mok"),
        mov_rr(0, 7),
        and_ri(0, 7),
        cmp_ri(0, 4),
        jcc("ne", ".Lm4b_try_notfn"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push(7),
        push_i(7),
        sub_ri(4, 176),
        mov_rgs(8, 320),
        mov_mr(5, -56, 8),
        mov_rgs(8, 344),
        mov_mr(5, -64, 8),
        mov_rgs(8, 352),
        mov_mr(5, -72, 8),
        mov_rgs(8, 360),
        mov_mr(5, -80, 8),
        mov_rgs(8, 376),
        mov_mr(5, -88, 8),
        mov_rgs(8, 384),
        mov_mr(5, -96, 8),
        mov_rgs(8, 392),
        mov_mr(5, -104, 8),
        mov_rgs(8, 208),
        mov_mr(5, -112, 8),
        mov_rgs(8, 224),
        mov_mr(5, -120, 8),
        mov_rgs(8, 504),
        mov_mr(5, -128, 8),
        mov_rgs(8, 65496),
        mov_mr(5, -136, 8),
        mov_rgs(8, 496),
        mov_mr(5, -144, 8),
        mov_rgs(8, 63400),
        mov_mr(5, -152, 8),
        mov_rgs(8, 65528),
        mov_mr(5, -160, 8),
        mov_rgs(8, 69696),
        mov_mr(5, -168, 8),
        mov_rgs(8, 63408),
        mov_mr(5, -176, 8),
        mov_rgs(8, 69656),
        mov_mr(5, -184, 8),
        mov_rgs(8, 69664),
        mov_mr(5, -192, 8),
        mov_rgs(8, 69672),
        mov_mr(5, -200, 8),
        mov_rgs(8, 69680),
        mov_mr(5, -208, 8),
        mov_rgs(8, 69688),
        mov_mr(5, -216, 8),
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_try_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_ri(0, 0),
        mov_gsr(69656, 0),
        mov_gsr(69664, 0),
        mov_gsr(69672, 0),
        mov_gsr(69680, 0),
        mov_gsr(69688, 0),
        mov_gsr(69696, 0),
        mov_rgs(0, 400),
        mov_gsr(63408, 0),
        mov_rr(0, 4),
        sub_ri(0, 1048576),
        cmp_rr(0, 4),
        jcc("b", ".Lm4b_try_nw"),
        mov_ri(0, 0),
        label(".Lm4b_try_nw"),
        mov_rgs(1, 504),
        cmp_ri(1, 0),
        jcc("e", ".Lm4b_try_fok"),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_try_fok"),
        mov_rr(0, 1),
        label(".Lm4b_try_fok"),
        mov_gsr(504, 0),
        mov_ri(0, 3),
        mov_gsr(320, 0),
        mov_rm(7, 5, -40),
        mov_ri(6, 0),
        mov_rr(2, 4),
        call("rt_call_clo"),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_try_mkvec"),
        label("rt_try_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(8, 5, -56),
        mov_gsr(320, 8),
        mov_rm(8, 5, -64),
        mov_gsr(344, 8),
        mov_rm(8, 5, -72),
        mov_gsr(352, 8),
        mov_rm(8, 5, -80),
        mov_gsr(360, 8),
        mov_rm(8, 5, -88),
        mov_gsr(376, 8),
        mov_rm(8, 5, -96),
        mov_gsr(384, 8),
        mov_rm(8, 5, -104),
        mov_gsr(392, 8),
        mov_rm(8, 5, -112),
        mov_gsr(208, 8),
        mov_rm(8, 5, -120),
        mov_gsr(224, 8),
        mov_rm(8, 5, -128),
        mov_gsr(504, 8),
        mov_rm(8, 5, -144),
        mov_gsr(496, 8),
        mov_rm(8, 5, -152),
        mov_gsr(63400, 8),
        mov_rm(8, 5, -160),
        mov_gsr(65528, 8),
        mov_rm(8, 5, -168),
        mov_gsr(69696, 8),
        mov_rm(8, 5, -176),
        mov_gsr(63408, 8),
        mov_rm(8, 5, -184),
        mov_gsr(69656, 8),
        mov_rm(8, 5, -192),
        mov_gsr(69664, 8),
        mov_rm(8, 5, -200),
        mov_gsr(69672, 8),
        mov_rm(8, 5, -208),
        mov_gsr(69680, 8),
        mov_rm(8, 5, -216),
        mov_gsr(69688, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -136),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_try_noar"),
        mov_rr(7, 5),
        mov_ri(6, 0),
        call("rt_arena_unwind_to"),
        label(".Lm4b_try_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_try_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret(),
        label(".Lm4b_try_notfn"),
        lea_rip(7, "m4b_msg_bad_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str"),
        label(".Lm4b_try_nested"),
        lea_rip(7, "m4b_msg_sb_try"),
        add_ri(7, 2),
        jmp("rt_fatal_str")
    )
}

/// Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
pub fn xa_air_m4b_tramp_par_sb_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_clone_thread"),
        and_ri(2, -16),
        sub_ri(2, 32),
        mov_mr(2, 0, 7),
        mov_mr(2, 8, 6),
        mov_mr(2, 16, 1),
        mov_ri(0, 0),
        mov_mr(2, 24, 0),
        mov_ri(7, 331520),
        mov_rr(6, 2),
        mov_ri(2, 0),
        mov_ri(10, 0),
        mov_ri(8, 0),
        mov_ri(0, 56),
        syscall(),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_parent"),
        mov_rm(14, 4, 0),
        mov_rm(15, 4, 8),
        mov_rm(3, 4, 16),
        add_ri(4, 32),
        mov_ri(7, 4097),
        mov_rr(6, 3),
        mov_ri(0, 158),
        syscall(),
        cmp_ri(0, 0),
        jcc("l", ".Lm4b_ct_fail"),
        mov_gsr(0, 3),
        mov_ri(5, 0),
        mov_rgs(12, 16),
        mov_rgs(13, 24),
        mov_rgs(0, 504),
        cmp_ri(0, 0),
        jcc("ne", ".Lm4b_ct_slok"),
        mov_rr(0, 4),
        sub_ri(0, 262144),
        mov_gsr(504, 0),
        label(".Lm4b_ct_slok"),
        mov_rr(0, 14),
        mov_rr(7, 15),
        mov_ri(3, 7),
        mov_ri(14, 7),
        mov_ri(15, 7),
        call_r(0),
        xor_rr(7, 7),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_fail"),
        mov_ri(7, 1),
        mov_ri(0, 60),
        syscall(),
        label(".Lm4b_ct_parent"),
        ret(),
        label("rt_sb_longjmp"),
        mov_rr(0, 7),
        mov_rgs(5, 344),
        mov_rgs(4, 352),
        mov_rgs(3, 376),
        mov_rgs(14, 384),
        mov_rgs(15, 392),
        mov_rgs(11, 360),
        jmp_r(11),
        label("rt_jit_invoke_tramp"),
        mov_rgs(10, 512),
        mov_ri(0, 0),
        mov_gsr(200, 0),
        cmp_ri(1, 0),
        jcc("ne", ".Lm4b_jit_sb"),
        mov_rr(11, 7),
        jmp(".Lm4b_cclo_unpack"),
        label(".Lm4b_jit_sb"),
        mov_rgs(0, 504),
        cmp_rr(4, 0),
        jcc("be", "rt_sb_stack_err"),
        push(5),
        mov_rr(5, 4),
        push_i(5),
        push(3),
        push(14),
        push(15),
        push_i(7),
        push_i(7),
        sub_ri(4, 192),
        mov_mr(5, -56, 7),
        mov_mr(5, -64, 6),
        mov_mr(5, -72, 2),
        mov_mr(5, -80, 1),
        mov_mr(5, -88, 8),
        mov_mr(5, -96, 9),
        mov_mr(5, -104, 10),
        mov_rgs(11, 320),
        mov_mr(5, -112, 11),
        mov_rgs(11, 344),
        mov_mr(5, -120, 11),
        mov_rgs(11, 352),
        mov_mr(5, -128, 11),
        mov_rgs(11, 360),
        mov_mr(5, -136, 11),
        mov_rgs(11, 376),
        mov_mr(5, -144, 11),
        mov_rgs(11, 384),
        mov_mr(5, -152, 11),
        mov_rgs(11, 392),
        mov_mr(5, -160, 11),
        mov_rgs(11, 208),
        mov_mr(5, -168, 11),
        mov_rgs(11, 224),
        mov_mr(5, -176, 11),
        mov_rgs(11, 496),
        mov_mr(5, -184, 11),
        mov_rgs(11, 504),
        mov_mr(5, -192, 11),
        mov_rgs(11, 65496),
        mov_mr(5, -200, 11),
        mov_rgs(11, 408),
        mov_mr(5, -208, 11),
        mov_rgs(11, 416),
        mov_mr(5, -216, 11),
        mov_rgs(11, 424),
        mov_mr(5, -224, 11),
        mov_rgs(11, 368),
        mov_mr(5, -232, 11),
        call("rt_catch_barrier"),
        mov_gsr(344, 5),
        mov_gsr(352, 4),
        lea_rip(0, "rt_sb_catch"),
        mov_gsr(360, 0),
        mov_gsr(376, 3),
        mov_gsr(384, 14),
        mov_gsr(392, 15),
        mov_rm(0, 5, -88),
        mov_gsr(328, 0),
        mov_rm(0, 5, -96),
        mov_gsr(336, 0),
        mov_rm(0, 5, -104),
        mov_gsr(496, 0),
        mov_rm(0, 5, -80),
        mov_gsr(320, 0),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_stk"),
        mov_gsr(408, 12),
        mov_gsr(368, 13),
        mov_ri(0, 0),
        mov_gsr(416, 0),
        mov_gsr(424, 0),
        mov_rr(0, 12),
        mov_rm(1, 5, -96),
        add_rr(0, 1),
        jcc("b", ".Lm4b_jit_stk"),
        cmp_rr(0, 13),
        jcc("ae", ".Lm4b_jit_stk"),
        mov_rr(13, 0),
        label(".Lm4b_jit_stk"),
        mov_rgs(0, 65472),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_hstk"),
        mov_gsr(504, 0),
        add_ri(0, 16646128),
        mov_rr(4, 0),
        jmp(".Lm4b_jit_invoke"),
        label(".Lm4b_jit_hstk"),
        mov_rr(0, 4),
        mov_ri(1, 1048576),
        cmp_rr(0, 1),
        jcc("ae", ".Lm4b_jit_sub"),
        mov_ri(0, 0),
        jmp(".Lm4b_jit_max"),
        label(".Lm4b_jit_sub"),
        sub_rr(0, 1),
        label(".Lm4b_jit_max"),
        mov_rgs(1, 504),
        cmp_rr(1, 0),
        jcc("ae", ".Lm4b_jit_invoke"),
        mov_gsr(504, 0),
        label(".Lm4b_jit_invoke"),
        mov_rm(11, 5, -56),
        mov_rm(6, 5, -64),
        mov_rm(2, 5, -72),
        call(".Lm4b_cclo_unpack"),
        mov_rgs(4, 352),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jit_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jit_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jit_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jit_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jit_noar"),
        lea_rip(7, "m4b_str_ok_raw"),
        mov_ri(6, 2),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        jmp(".Lm4b_jit_mkvec"),
        label("rt_sb_catch"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_mr(5, -40, 0),
        mov_rm(0, 5, -80),
        cmp_ri(0, 2),
        jcc("ne", ".Lm4b_jcat_rst"),
        mov_rgs(0, 368),
        cmp_ri(0, 0),
        jcc("e", ".Lm4b_jcat_rst"),
        mov_rr(13, 0),
        label(".Lm4b_jcat_rst"),
        mov_rm(8, 5, -112),
        mov_gsr(320, 8),
        mov_rm(8, 5, -120),
        mov_gsr(344, 8),
        mov_rm(8, 5, -128),
        mov_gsr(352, 8),
        mov_rm(8, 5, -136),
        mov_gsr(360, 8),
        mov_rm(8, 5, -144),
        mov_gsr(376, 8),
        mov_rm(8, 5, -152),
        mov_gsr(384, 8),
        mov_rm(8, 5, -160),
        mov_gsr(392, 8),
        mov_rm(8, 5, -168),
        mov_gsr(208, 8),
        mov_rm(8, 5, -176),
        mov_gsr(224, 8),
        mov_rm(8, 5, -184),
        mov_gsr(496, 8),
        mov_rm(8, 5, -192),
        mov_gsr(504, 8),
        mov_rm(8, 5, -232),
        mov_gsr(368, 8),
        mov_ri(8, 0),
        mov_gsr(200, 8),
        mov_rgs(0, 65496),
        mov_rm(1, 5, -200),
        cmp_rr(0, 1),
        jcc("be", ".Lm4b_jcat_noar"),
        mov_rm(7, 5, -200),
        mov_ri(6, 0),
        call("rt_arena_unwind_to_depth"),
        label(".Lm4b_jcat_noar"),
        lea_rip(7, "m4b_str_err_raw"),
        mov_ri(6, 3),
        call("rt_intern_buf"),
        mov_mr(5, -48, 0),
        label(".Lm4b_jit_mkvec"),
        mov_ri(7, 2),
        lea_rm(6, 5, -48),
        call("rt_b_vec"),
        mov_rm(3, 5, -16),
        mov_rm(14, 5, -24),
        mov_rm(15, 5, -32),
        mov_rr(4, 5),
        pop(5),
        ret()
    )
}

/// Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
/// Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
pub fn xa_air_m4b_tramp_shani_ir(acc: Val) -> Val {
    xa_asm(
        acc,
        label("rt_sha256_blocks_shani"),
        cmp_ri(2, 0),
        jcc("le", ".Lm4b_shani_ret"),
        movdqu_xm(4, 7, 0),
        movdqu_xm(5, 7, 16),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqa_xx(1, 5),
        punpckhqdq_xx(1, 4),
        movdqa_xx(2, 5),
        punpcklqdq_xx(2, 4),
        lea_rip(8, "m4b_shani_shuf"),
        movdqu_xm(8, 8, 0),
        lea_rip(8, "m4b_shani_k32"),
        label(".Lm4b_shani_blk_lp"),
        xa_rt_act_emit_shani_64rounds_onto,
        add_ri(6, 64),
        sub_ri(2, 1),
        jcc("ne", ".Lm4b_shani_blk_lp"),
        movdqa_xx(4, 2),
        punpckhqdq_xx(4, 1),
        movdqa_xx(5, 2),
        punpcklqdq_xx(5, 1),
        pshufd_xxi(4, 4, 27),
        pshufd_xxi(5, 5, 27),
        movdqu_mx(7, 0, 4),
        movdqu_mx(7, 16, 5),
        label(".Lm4b_shani_ret"),
        ret()
    )
}

/// Concatenate all seven M4b x86-64 assembly trampoline blocks into a single forward IR list.
pub fn xa_air_m4b_trampoline_ir() -> Val {
    reverse(
        {
            let __th_1 = None;
            let __th_2 = xa_air_m4b_tramp_start_ir(__th_1);
            let __th_3 = xa_air_m4b_tramp_cli_helpers_ir(__th_2);
            let __th_4 = xa_air_m4b_tramp_cli_call_ir(__th_3);
            let __th_5 = xa_air_m4b_tramp_clo_ir(__th_4);
            let __th_6 = xa_air_m4b_tramp_try_unwind_ir(__th_5);
            let __th_7 = xa_air_m4b_tramp_par_sb_ir(__th_6);
            xa_air_m4b_tramp_shani_ir(__th_7)
        }
    )
}

/// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
pub fn xa_air_m4b_compile_init_program(cmod: Val, top_fn: Val, sst: Val) -> Val {
    let initregs = vec![3, 14, 15];
    let ctx0 = make_xa_fnctx("", "", None, None, 0, 0, None, None, None, None, None, initregs, 0, None);
    let qmod0 = xa_cmod_upd(cmod, _code, None, _cold, None);
    let rquos = reverse(xa_cmod_xcmquos(qmod0));
    if (xa_list_len(rquos) >= 16) {
        let pi = xa_init_preintern_quotes(rquos, 0, 0, 0, None, qmod0);
        let maxs = nth(0, pi);
        let totw = nth(1, pi);
        let wquos = nth(2, pi);
        let smod2 = nth(3, pi);
        let nslots0 = (3 + maxs);
        let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
        let objpfx = xa_cmod_xcmobjpfx(smod2);
        let pbuf0 = xa_asm(None, label("xa_init_program"));
        let pbuf1 = xa_rt_pro_with(nslots, 0, pbuf0);
        let pbuf2 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, pbuf1);
        let pbuf3 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, pbuf2);
        let sst1 = xa_stream_add_ir(xa_peephole_for_mod(reverse(pbuf3), smod2), 4194304, sst);
        let sst2 = xa_init_stream_par_quotes(wquos, totw, 0, xa_cmod_o2_p(smod2), smod2, 4194304, sst1);
        let fbuf = xa_asm(None, call("rt_freeze_const_globals"));
        let topcode = if xa_cmod_xcmtops(smod2).is_none() {
            None
        } else {
            xa_asm(None, call(concat("xfn_", top_fn)))
        };
        let tpr = xa_emit_init_topcode(topcode, true, smod2, fbuf);
        let smod2b = tail(tpr);
        let tbuf = xa_rt_epi_onto(head(tpr));
        let sst3 = xa_stream_add_ir(xa_peephole_for_mod(reverse(tbuf), smod2b), 4194304, sst2);
        let smod3 = xa_cmod_upd(smod2b, _code, None);
        cons(smod3, sst3)
    } else {
        let rq = xa_init_quotes_loop(rquos, ctx0, qmod0);
        let ctx2 = head(rq);
        let qmod1 = tail(rq);
        let quocode = reverse(xa_cmod_xcmcode(qmod1));
        let smod2 = xa_cmod_upd(qmod1, _code, None);
        let objpfx = xa_cmod_xcmobjpfx(smod2);
        let nslots0 = (3 + xa_fnctx_xfcmaxslot(ctx2));
        let nslots = (if ((nslots0 & 1) == 0) { al_wrap((nslots0 + 1)) } else { nslots0 });
        let buf = xa_asm(None, label("xa_init_program"));
        let buf_2 = xa_rt_pro_with(nslots, 0, buf);
        let buf_3 = xa_init_syms_buf(reverse(xa_cmod_xcmsymord(smod2)), objpfx, buf_2);
        let buf_4 = xa_init_bigs_buf(reverse(xa_cmod_xcmbigord(smod2)), objpfx, buf_3);
        let buf_5 = xa_rev_prepend(quocode, buf_4);
        let buf_6 = xa_asm(buf_5, call("rt_freeze_const_globals"));
        let topcode = if xa_cmod_xcmtops(smod2).is_none() {
            None
        } else {
            xa_asm(None, call(concat("xfn_", top_fn)))
        };
        let tpr = xa_emit_init_topcode(topcode, true, smod2, buf_6);
        let smod2b = tail(tpr);
        let buf_7 = xa_rt_epi_onto(head(tpr));
        let opt = xa_peephole_for_mod(reverse(buf_7), smod2b);
        let sst2 = xa_stream_add_ir(opt, 4194304, sst);
        let smod3 = xa_cmod_upd(smod2b, _code, None);
        cons(smod3, sst2)
    }
}

/// Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
pub fn xa_air_m4b_bclo_target_fns(refs: Val, tbl: Val, acc: Val) -> Val {
    if refs.is_none() {
        acc
    } else {
        let hit = xa_sb_get(head(refs), tbl);
        if hit.is_none() {
            xa_air_m4b_bclo_target_fns(tail(refs), tbl, acc)
        } else {
            xa_air_m4b_bclo_target_fns(tail(refs), tbl, cons(nth(0, tail(hit)), acc))
        }
    }
}

/// Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
pub fn xa_air_m4b_merge_bclos_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let x = head(xs);
        if (xa_sb_get(x, seen)).is_none() {
            xa_air_m4b_merge_bclos_loop(tail(xs), xa_sb_put(x, true, seen), cons(x, acc))
        } else {
            xa_air_m4b_merge_bclos_loop(tail(xs), seen, acc)
        }
    }
}

/// Merge two builtin-closure reference lists without duplicates.
pub fn xa_air_m4b_merge_bclos(a: Val, b: Val) -> Val {
    xa_air_m4b_merge_bclos_loop(xa_append_fast(a, b), HashMap::new(), None)
}

/// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
pub fn xa_air_m4b_extra_roots_opts(cmod: Val, bclo_refs: Val, bclo_tbl: Val, uses_jit_p: Val) -> Val {
    let r0a = vec![
        "rt_gc_run",
        "rt_intern_buf",
        "rt_err_notfn",
        "rt_err_arity",
        "rt_err_arity_clo",
        "rt_err_type",
        "rt_err_i64_val",
        "rt_err_catch_depth",
        "rt_fatal_str",
        "rt_b_vec",
        "rt_arena_unwind_to",
        "rt_arena_unwind_to_depth",
        "rt_sigaction_ign_pipe",
        "rt_init_main_stk",
        "rt_w1s_init_heap",
        "rt_freeze_const_globals",
        "rt_find_export",
        "rt_b_format_sexp",
        "rt_write_cstr",
        "rt_write_all",
        "rt_b_string_to_number",
        "rt_b_number_to_string",
        "rt_w1s_str_from_cstr",
        "rt_b_cons",
        "rt_b_reverse",
        "rt_b_parse_lisp",
        "rt_cli_args_list",
        "rt_b_car",
        "rt_apply_list",
        "rt_cstr_to_num",
        "rt_w2s_cstr_len",
        "rt_prim_oob",
        "rt_sb_stack_err",
        "rt_alloc",
        "rt_alloc_slow",
        "rt_rem_slot",
        "rt_cli_file_arg",
        "rt_cli_aln_file_arg",
        "rt_cli_aln_manifest",
        "rt_cli_env_telemetry",
        "rt_cli_validate_flags",
        "rt_cli_run_repl",
        "rt_cli_run_comp_daemon",
        "rt_cli_emit_result",
        "rt_print_profile"
    ];
    let r0 = if al_truthy(uses_jit_p) {
        cons("rt_sandbox_worker_main", cons("rt_w2s_jit_cli_exec", cons("rt_w2s_jit_cli_cleanup", r0a)))
    } else {
        r0a
    };
    let r1 = (if xa_cmod_xcmbigord(cmod).is_none() { r0 } else { cons("rt_cstr_to_num", r0) });
    let r2 = if xa_cmod_xcmquos(cmod).is_none() {
        r1
    } else {
        cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", r1))))
    };
    xa_air_m4b_bclo_target_fns(bclo_refs, bclo_tbl, r2)
}

/// Wrapper returning M4b non-JIT runtime tree-shaking roots.
pub fn xa_air_m4b_extra_roots(cmod: Val, bclo_refs: Val, bclo_tbl: Val) -> Val {
    xa_air_m4b_extra_roots_opts(cmod, bclo_refs, bclo_tbl, None)
}

/// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
/// `rt-names` is the name -> t membership map of the kept runtime routines.
pub fn xa_air_m4b_nonjit_stubs_ir(rt_names: Val) -> Val {
    let a0 = None;
    let a1 = if (xa_sb_has_p("rt_sandbox_worker_main", rt_names)).is_none() {
        xa_asm(a0, label("rt_sandbox_worker_main"), mov_ri(7, 1), mov_ri(0, 231), syscall())
    } else {
        a0
    };
    let a2 = if (xa_sb_has_p("rt_w2s_jit_cli_exec", rt_names)).is_none() {
        xa_asm(a1, label("rt_w2s_jit_cli_exec"), mov_ri(7, 1), mov_ri(0, 231), syscall())
    } else {
        a1
    };
    let a3 = if (xa_sb_has_p("rt_w2s_jit_cli_cleanup", rt_names)).is_none() {
        xa_asm(a2, label("rt_w2s_jit_cli_cleanup"), ret())
    } else {
        a2
    };
    reverse(a3)
}

/// Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
pub fn xa_air_m4b_jit_err_i64_stubs(i: Val, acc: Val) -> Val {
    if (i > 15) {
        acc
    } else {
        xa_air_m4b_jit_err_i64_stubs((i + 1), xa_asm(acc, label(concat("rt_err_i64_r", i.to_string())), jmp("rt_err_not_num")))
    }
}

/// Emit legacy-JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b.
pub fn xa_air_m4b_jit_compat_ir() -> Val {
    reverse(
        xa_air_m4b_jit_err_i64_stubs(0, xa_asm(
            None,
            label("rt_bytes_notstr"),
            jmp("rt_err_not_str"),
            label("rt_f64_xmm0_to_int"),
            movq_rx(1, 0),
            shr_ri(1, 52),
            and_ri(1, 2047),
            cmp_ri(1, 2047),
            jcc("e", "rt_err_type"),
            cvttsd2si_rx(7, 0),
            mov_ri(1, 1),
            shl_ri(1, 63),
            cmp_rr(7, 1),
            jcc("ne", "rt_i64_to_val"),
            movq_rx(1, 0),
            mov_ri(2, 50144),
            shl_ri(2, 48),
            cmp_rr(1, 2),
            jcc("ne", "rt_err_type"),
            jmp("rt_i64_to_val")
        ))
    )
}

/// Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
pub fn xa_air_m4b_dedup_refs_loop(xs: Val, seen: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(seen, acc)
    } else {
        let x = head(xs);
        if (stringp(x) && (xa_sb_get(x, seen)).is_none()) {
            xa_air_m4b_dedup_refs_loop(tail(xs), xa_sb_put(x, true, seen), cons(x, acc))
        } else {
            xa_air_m4b_dedup_refs_loop(tail(xs), seen, acc)
        }
    }
}

/// Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
/// -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
pub fn xa_air_m4b_par_fused_chunk_loop(hfuncs: Val, data_kinds: Val, fn_lbl_map: Val, data_map: Val, bclo_tbl: Val, mod_: Val, sst: Val, sdefs: Val, target: Val, jit_p: Val, bclo_seen: Val, bclo_acc: Val, rt_seen: Val, rt_acc: Val, pctx: Val) -> Val {
    if hfuncs.is_none() {
        vec![mod_, sst, sdefs, jit_p, bclo_seen, bclo_acc, rt_acc]
    } else {
        let afn1 = xa_air_opt_h_fn(head(hfuncs));
        let afn2 = xa_air_h2l_fn_with_data(afn1, data_kinds);
        let afn3 = xa_air_opt_l_fn(afn2);
        let afn4 = (if pctx.is_none() { afn3 } else { xa_air_attach_prof_fid_one(afn3, head(pctx), tail(pctx)) });
        let blks = xa_air_fn_blocks(afn3);
        let nb = xa_air_v_nblks(blks);
        let fn_refs = (if al_truthy(jit_p) { None } else { xa_air_rt_shake_scan_blks(blks, 0, nb, None) });
        let br = if al_truthy(jit_p) {
            cons(bclo_seen, bclo_acc)
        } else {
            xa_air_rt_collect_blks_bclos(blks, 0, nb, bclo_tbl, bclo_seen, bclo_acc)
        };
        let nb_seen = head(br);
        let nb_acc = tail(br);
        let jit1 = if al_truthy(jit_p) {
            jit_p
        } else {
            al_or(
                xa_air_rt_jit_fn_name_p(xa_air_fn_name(afn3)),
                || al_or(xa_air_rt_any_jit_ref_p(fn_refs), || xa_air_rt_any_jit_ref_p(nb_acc))
            )
        };
        let rr = if al_truthy(jit1) {
            cons(rt_seen, rt_acc)
        } else {
            xa_air_m4b_dedup_refs_loop(fn_refs, rt_seen, rt_acc)
        };
        let res = xa_be_x64_compile_fn_with_tgt(afn4, fn_lbl_map, data_map, mod_, None, None, target);
        if al_truthy(xa_air_err_p(res)) {
            panic!("{}", tail(res));
        } else {
            let payload = tail(res);
            let ir_list = nth(0, payload);
            let new_mod = nth(1, payload);
            let opt = xa_peephole_o2(ir_list);
            let streamed = xa_par_stream_fn(opt, sst, sdefs);
            let nsst = head(streamed);
            let nsdefs = tail(streamed);
            xa_air_m4b_par_fused_chunk_loop(tail(hfuncs), data_kinds, fn_lbl_map, data_map, bclo_tbl, xa_par_reset_code(new_mod), nsst, nsdefs, target, jit1, nb_seen, nb_acc, head(rr), tail(rr), pctx)
        }
    }
}

/// Whether source-level instrumentation requires preserving M4b calls as written.
pub fn xa_air_m4b_no_inline_p(cmod: Val, prof: Val) -> Val {
    if al_truthy(prof) {
        prof
    } else {
        al_or(xa_cmod_trace_fn(cmod), || xa_cmod_contracts_p(cmod))
    }
}

/// Find private inlinees using the legacy 95-node AST screen, without admitting a self-recursive peel.
pub fn xa_air_m4b_inline_candidates(names: Val, funs: Val, counts: Val, utbl: Val, acc: Val) -> Val {
    if names.is_none() {
        acc
    } else {
        let name = head(names);
        let count = xa_o2_cc_get(name, counts);
        let rec = xa_sb_get_val(name, funs);
        let body = nth(3, rec);
        let uniq = tail(xa_uq_utbl_get(name, utbl));
        let cost = if ((count > 0) &&
                (count <= 3) &&
                (nth(1, rec) <= 6) &&
                pairp(body) &&
                tail(body).is_none() &&
                uniq.is_none()) {
            xa_o2_inline_ast_loop(body, name, funs, 0, 0, 0)
        } else {
            None
        };
        xa_air_m4b_inline_candidates(tail(names), funs, counts, utbl, if (al_truthy(cost) && (nth(1, cost) == 0) && ((count == 1) || (head(cost) <= 35))) {
            map_put(acc, name, count)
        } else {
            acc
        })
    }
}

/// Reuse the legacy call-site cost estimate. Dead-definition removal separately proves there are no references.
pub fn xa_air_m4b_inline_plan(cmod: Val) -> Val {
    let locals = xa_cmod_xcmlocals(cmod);
    let names = xa_cmod_xcmfunord(cmod);
    let exports = xa_build_name_set(xa_cmod_xcmexports(cmod), None);
    let private = xa_air_m4b_inline_private(names, locals, exports, None);
    if private.is_none() {
        HashMap::new()
    } else {
        let funs = xa_cmod_xcmfuns(cmod);
        let counts = xa_o2_cc_defuns(names, funs, xa_o2_cc_scan(xa_cmod_xcmtops(cmod), "", funs, HashMap::new()));
        xa_air_m4b_inline_candidates(private, funs, counts, xa_cmod_utbl(cmod), HashMap::new())
    }
}

/// Collect only private definitions which are not named in an explicit export list.
pub fn xa_air_m4b_inline_private(names: Val, locals: Val, exports: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let name = head(names);
        xa_air_m4b_inline_private(tail(names), locals, exports, if (al_truthy(xa_sb_get_val(name, locals)) && (!(al_truthy(xa_sb_has_p(name, exports))))) {
            cons(name, acc)
        } else {
            acc
        })
    }
}

/// Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
pub fn xa_air_m4b_inline_safe_insts(insts: Val, i: Val, n: Val, vt: Val, kinds: Val) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_at(insts, i);
        let op = xa_air_inst_op(ins);
        if (!((op == "h.catch.enter") ||
                (op == "h.catch.exit") ||
                (op == "h.arena.enter") ||
                (op == "h.arena.exit") ||
                (op == "h.clo.new") ||
                (op == "h.case") ||
                (op == "call.clo") ||
                (op == "h.mv.call") ||
                ((op == "call.rt") &&
                    al_truthy(xa_air_v_fbip_rt_p(xa_air_v_callee_name(xa_air_inst_args(ins))))))) {
            if (!al_truthy(xa_air_v_is_consuming_p(ins))) {
                if (!(al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))) {
                    if (!(al_truthy(xa_air_opt_h_inline_dsts_unique_p(xa_air_inst_dsts(ins), vt)))) {
                        if al_truthy(xa_air_opt_h_inline_data_ok_p(xa_air_inst_args(ins), kinds)) {
                            xa_air_m4b_inline_safe_insts(insts, al_wrap((i + 1)), n, vt, kinds)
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
}

/// Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
pub fn xa_air_m4b_inline_returning_block(blk: Val, sigs: Val, nrets: Val, rets: Val, used: Val, next: Val) -> Val {
    let term = xa_air_blk_term(blk);
    let args = xa_air_term_args(term);
    let op = xa_air_term_op(term);
    let sig = (if (op == "tailcall") { xa_sb_get_val(xa_air_v_callee_name(args), sigs) } else { None });
    let tret = if (al_truthy(sig) && (xa_list_len(sig) > 5) && pairp(nth(5, sig))) {
        tail(nth(5, sig))
    } else {
        "val"
    };
    if (!al_truthy(xa_air_v_tailcall_op_p(op))) {
        cons(blk, next)
    } else if (al_truthy(sig) &&
        xa_air_term_attrs(term).is_none() &&
        (nth(1, sig) == nrets) &&
        (((nrets == 1) && (tret == head(rets))) || ((nrets > 1) && al_truthy(nth(4, sig))))) {
        let fr = xa_air_m4b_inline_results(rets, used, next, None);
        let dsts = head(fr);
        let c = xa_air_mk_inst(
            dsts,
            "call",
            args,
            None,
            xa_air_term_src(term),
            (if (nrets > 1) { vec![vec!["mv-exact", true]] } else { None })
        );
        let insts = xa_air_blk_insts(blk);
        let ni = xa_air_list_to_vec(reverse(cons(c, xa_air_opt_vec_to_rev_list(insts, 0, insts.len(), None))));
        let ret = xa_air_mk_term("ret", xa_air_m4b_inline_result_ops(dsts, None), xa_air_term_src(term), None);
        cons(
            xa_air_mk_blk(
                xa_air_blk_id(blk),
                xa_air_blk_name(blk),
                xa_air_blk_params(blk),
                ni,
                ret,
                xa_air_blk_attrs(blk)
            ),
            tail(fr)
        )
    } else {
        None
    }
}

/// Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
pub fn xa_air_m4b_inline_results(rets: Val, used: Val, next: Val, acc: Val) -> Val {
    if rets.is_none() {
        cons(reverse(acc), next)
    } else {
        let fr = xa_air_opt_fresh_var("inlret", next, used);
        xa_air_m4b_inline_results(tail(rets), used, tail(fr), cons(vec![head(fr), head(rets)], acc))
    }
}

/// Project SSA variables from a fixed-width result list.
pub fn xa_air_m4b_inline_result_ops(dsts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        xa_air_m4b_inline_result_ops(tail(dsts), cons(vec![sym("var"), head(head(dsts))], acc))
    }
}

/// Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
pub fn xa_air_m4b_inline_callee_blocks(blocks: Val, i: Val, n: Val, vt: Val, kinds: Val, sigs: Val, nrets: Val, rets: Val, next: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        let blk = al_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let term = xa_air_blk_term(blk);
        let op = xa_air_term_op(term);
        if ((!(al_truthy(xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")))) &&
            al_truthy(xa_air_opt_h_inline_params_ok_p(xa_air_blk_params(blk), vt)) &&
            al_truthy(xa_air_m4b_inline_safe_insts(ins, 0, ins.len(), vt, kinds)) &&
            al_truthy(if (op == "ret") {
                (xa_air_term_attrs(term).is_none() && (xa_list_len(xa_air_term_args(term)) == nrets))
            } else {
                if (op == "jump") {
                    true
                } else {
                    if (op == "br") {
                        true
                    } else {
                        if (op == "switch") {
                            true
                        } else {
                            (if (op == "trap") { true } else { xa_air_v_tailcall_op_p(op) })
                        }
                    }
                }
            })) {
            let r = xa_air_m4b_inline_returning_block(blk, sigs, nrets, rets, vt, next);
            if al_truthy(r) {
                xa_air_m4b_inline_callee_blocks(blocks, al_wrap((i + 1)), n, vt, kinds, sigs, nrets, rets, tail(r), cons(head(r), acc))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks.
pub fn xa_air_m4b_inline_air_candidates(fns: Val, plan: Val, sigs: Val, kinds: Val, acc: Val) -> Val {
    if fns.is_none() {
        acc
    } else {
        let fn_ = head(fns);
        let name = xa_air_fn_name(fn_);
        let sig = (if plan.contains_key(name) { xa_sb_get_val(name, sigs) } else { None });
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let rets = xa_air_fn_rets(fn_);
        let nrets = (if al_truthy(sig) { nth(1, sig) } else { 0 });
        let new = if (al_truthy(sig) &&
                (nrets > 0) &&
                (xa_list_len(rets) == nrets) &&
                ((nrets == 1) || al_truthy(nth(4, sig))) &&
                (nb <= 16) &&
                (xa_air_fn_caps(fn_) == 0) &&
                (!al_truthy(xa_air_opt_h_inline_fn_forbidden_attr_p(fn_))) &&
                al_truthy(xa_air_opt_h_inline_acyclic_p(blocks, xa_air_fn_blkidx(fn_)))) {
            xa_air_m4b_inline_callee_blocks(blocks, 0, nb, xa_air_fn_valtbl(fn_), kinds, sigs, nrets, rets, 0, None)
        } else {
            None
        };
        xa_air_m4b_inline_air_candidates(tail(fns), plan, sigs, kinds, if al_truthy(new) {
            map_put(acc, name, xa_air_opt_rebuild_fn(fn_, xa_air_list_to_vec(new)))
        } else {
            acc
        })
    }
}

/// Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
pub fn xa_air_m4b_inline_call_candidate(ins: Val, caller: Val, candidates: Val) -> Val {
    let args = xa_air_inst_args(ins);
    let name = (if (xa_air_inst_op(ins) == "call") { xa_air_v_callee_name(args) } else { None });
    let cand = if (al_truthy(name) && (!(name == xa_air_fn_name(caller)))) {
        candidates.get(name)
    } else {
        None
    };
    let attrs = xa_air_inst_attrs(ins);
    let dsts = xa_air_inst_dsts(ins);
    let vt = xa_air_fn_valtbl(caller);
    if (al_truthy(cand) &&
        (attrs.is_none() || (attrs == vec![vec!["mv-exact", true]])) &&
        (!(al_truthy(xa_air_v_has_fact_p(xa_air_inst_facts(ins), "unique")))) &&
        (!(al_truthy(xa_air_opt_h_inline_dsts_unique_p(dsts, vt)))) &&
        al_truthy(xa_air_opt_h_inline_dsts_match_p(dsts, xa_air_fn_rets(cand))) &&
        al_truthy(xa_air_opt_h_inline_args_match_p(tail(args), xa_air_fn_params(cand), vt))) {
        cand
    } else {
        None
    }
}

/// Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
pub fn xa_air_m4b_inline_block(ins: Val, i: Val, n: Val, cur_name: Val, params: Val, attrs: Val, term: Val, caller: Val, candidates: Val, acc: Val, ctx: Val) -> Val {
    if (i >= n) {
        vec![
            cons(xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(acc)), term, attrs), nth(4, ctx)),
            nth(0, ctx),
            nth(1, ctx),
            nth(2, ctx),
            nth(3, ctx),
            nth(5, ctx)
        ]
    } else {
        let site = al_at(ins, i);
        let cand = if (nth(5, ctx) < 3) {
            xa_air_m4b_inline_call_candidate(site, caller, candidates)
        } else {
            None
        };
        if cand.is_none() {
            xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, cur_name, params, attrs, term, caller, candidates, cons(site, acc), ctx)
        } else {
            let blocks = xa_air_fn_blocks(cand);
            let src = xa_air_inst_src(site);
            let abn = xa_air_opt_h_inline_alloc_bnames(blocks, 0, blocks.len(), nth(2, ctx), nth(3, ctx), HashMap::new());
            let bmap = nth(2, abn);
            let post = xa_air_opt_fresh_var("inljoin", nth(1, abn), nth(0, abn));
            let entry = bmap.get(xa_air_blk_name(al_at(blocks, 0)));
            let args = tail(xa_air_inst_args(site));
            let bp = xa_air_opt_h_inline_bind_params(
                xa_air_fn_params(cand),
                args,
                src,
                nth(0, ctx),
                xa_air_fn_valtbl(caller),
                nth(1, ctx),
                HashMap::new(),
                acc,
                0
            );
            let jmp = xa_air_mk_term("jump", vec![vec![sym("blk-ref"), entry, None]], src, None);
            let pre = xa_air_mk_blk(0, cur_name, params, xa_air_list_to_vec(reverse(nth(4, bp))), jmp, attrs);
            let crpo = head(xa_air_opt_blks_rpo(blocks, xa_air_fn_blkidx(cand)));
            let cl = xa_air_opt_h_inline_clone_blks_rpo(
                crpo,
                blocks,
                bmap,
                head(post),
                src,
                nth(0, bp),
                nth(1, bp),
                nth(2, bp),
                nth(3, bp),
                0,
                HashMap::new()
            );
            let out = xa_air_m4b_inline_clones(nth(5, cl), 0, nth(4, cl), cons(pre, nth(4, ctx)));
            let post_params = xa_air_m4b_inline_post_params(xa_air_inst_dsts(site), xa_air_inst_facts(site), None);
            let next = vec![
                nth(0, cl),
                nth(2, cl),
                map_put(nth(0, abn), head(post), true),
                tail(post),
                out,
                al_wrap((nth(5, ctx) + 1))
            ];
            xa_air_m4b_inline_block(ins, al_wrap((i + 1)), n, head(post), post_params, None, term, caller, candidates, None, next)
        }
    }
}

/// Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
pub fn xa_air_m4b_inline_clones(blks: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        acc
    } else {
        xa_air_m4b_inline_clones(blks, al_wrap((i + 1)), n, cons(blks.get(i), acc))
    }
}

/// Bind the original call result names, including all MV slots, on the continuation block.
pub fn xa_air_m4b_inline_post_params(dsts: Val, facts: Val, acc: Val) -> Val {
    if dsts.is_none() {
        reverse(acc)
    } else {
        let d = head(dsts);
        xa_air_m4b_inline_post_params(tail(dsts), facts, cons(vec![xa_air_v_dst_name(d), xa_air_v_dst_type(d), facts], acc))
    }
}

/// Walk only original blocks and preserve the original function when no call was changed.
pub fn xa_air_m4b_inline_blocks(blocks: Val, i: Val, n: Val, caller: Val, candidates: Val, ctx: Val) -> Val {
    if (i >= n) {
        if (nth(5, ctx) == 0) {
            caller
        } else {
            xa_air_opt_rebuild_fn(caller, xa_air_list_to_vec(reverse(nth(4, ctx))))
        }
    } else {
        let blk = al_at(blocks, i);
        let ins = xa_air_blk_insts(blk);
        let r = xa_air_m4b_inline_block(ins, 0, ins.len(), xa_air_blk_name(blk), xa_air_blk_params(blk), xa_air_blk_attrs(blk), xa_air_blk_term(blk), caller, candidates, None, ctx);
        xa_air_m4b_inline_blocks(blocks, al_wrap((i + 1)), n, caller, candidates, vec![nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(0, r), nth(5, r)])
    }
}

/// Rewrite callers with a small per-function expansion budget, retaining original exported definitions.
pub fn xa_air_m4b_inline_air_fns(fns: Val, candidates: Val, acc: Val) -> Val {
    if fns.is_none() {
        reverse(acc)
    } else {
        let fn_ = head(fns);
        let blocks = xa_air_fn_blocks(fn_);
        let nb = blocks.len();
        let nf = xa_air_m4b_inline_blocks(blocks, 0, nb, fn_, candidates, vec![
            xa_air_fn_valtbl(fn_),
            0,
            xa_air_opt_h_inline_seed_bnames(blocks, 0, nb, HashMap::new()),
            0,
            None,
            0
        ]);
        xa_air_m4b_inline_air_fns(tail(fns), candidates, cons(nf, acc))
    }
}

/// Lower the whole module once to make cross-worker call replacement and dead-definition removal agree.
pub fn xa_air_m4b_inline_module(cmod: Val, top_fn: Val, plan: Val) -> Val {
    let sr = xa_air_l_scan_cmod(cmod, top_fn, None);
    let sigs = (if al_truthy(xa_air_err_p(sr)) { panic!("{}", tail(sr)) } else { nth(0, tail(sr)) });
    let defs = nth(1, tail(sr));
    let n = xa_list_len(defs);
    let pure_clo = xa_air_l_cmod_pure_clo_p(cmod, true);
    let hd = if (n >= 64) {
        xa_air_merge_lower_chunks(pmap_vec(
            xa_air_par_lower_chunk,
            xa_air_split_chunks_loop(defs, 0, 8, al_wrap(al_div(n, 8)), al_mod(n, 8), 0, 1000000, sigs, top_fn, pure_clo, None, None, None)
        ), 0, None, None)
    } else {
        {
            let r = xa_air_par_lower_chunk(vec![0, defs, sigs, top_fn, pure_clo]);
            if al_truthy(xa_air_err_p(r)) {
                panic!("{}", tail(r));
            } else {
                tail(r)
            }
        }
    };
    let fns = head(hd);
    let data = tail(hd);
    let kinds = xa_air_opt_h_inline_build_data_kinds(data, HashMap::new());
    let cands = xa_air_m4b_inline_air_candidates(fns, plan, sigs, kinds, HashMap::new());
    if (cands.len() == 0) {
        None
    } else {
        let rw = xa_air_m4b_inline_air_fns(fns, cands, None);
        let live = xa_air_m4b_inline_live_fns(rw, cands, HashMap::new());
        let shaken = xa_air_m4b_inline_shake_fns(rw, cands, live, HashMap::new(), None);
        cons(xa_air_mk_mod("module", data, head(shaken), vec!["target-independent"]), tail(shaken))
    }
}

/// Prove a private definition has no remaining direct call, tail call, or closure reference.
pub fn xa_air_m4b_inline_live_name(op: Val, args: Val, candidates: Val, live: Val) -> Val {
    if (al_truthy(xa_air_v_call_op_p(op)) || (op == "h.clo.new")) {
        let name = xa_air_v_callee_name(args);
        if candidates.contains_key(name) {
            map_put(live, name, true)
        } else {
            live
        }
    } else {
        live
    }
}

/// Accumulate candidate references in one lowered instruction vector.
pub fn xa_air_m4b_inline_live_insts(ins: Val, i: Val, n: Val, candidates: Val, live: Val) -> Val {
    if (i >= n) {
        live
    } else {
        let in_ = al_at(ins, i);
        xa_air_m4b_inline_live_insts(ins, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_name(xa_air_inst_op(in_), xa_air_inst_args(in_), candidates, live))
    }
}

/// Include terminators so a surviving tail call keeps its target and closure metadata.
pub fn xa_air_m4b_inline_live_blocks(blocks: Val, i: Val, n: Val, candidates: Val, live: Val) -> Val {
    if (i >= n) {
        live
    } else {
        let b = al_at(blocks, i);
        let ins = xa_air_blk_insts(b);
        let term = xa_air_blk_term(b);
        let next = xa_air_m4b_inline_live_name(xa_air_term_op(term), xa_air_term_args(term), candidates, live);
        xa_air_m4b_inline_live_blocks(blocks, al_wrap((i + 1)), n, candidates, xa_air_m4b_inline_live_insts(ins, 0, ins.len(), candidates, next))
    }
}

/// Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
pub fn xa_air_m4b_inline_live_fns(fns: Val, candidates: Val, live: Val) -> Val {
    if fns.is_none() {
        live
    } else {
        let blocks = xa_air_fn_blocks(head(fns));
        xa_air_m4b_inline_live_fns(tail(fns), candidates, xa_air_m4b_inline_live_blocks(blocks, 0, blocks.len(), candidates, live))
    }
}

/// Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
pub fn xa_air_m4b_inline_shake_fns(fns: Val, candidates: Val, live: Val, dead: Val, kept: Val) -> Val {
    if fns.is_none() {
        cons(reverse(kept), dead)
    } else {
        let fn_ = head(fns);
        let name = xa_air_fn_name(fn_);
        if (candidates.contains_key(name) &&
            (!live.contains_key(name)) &&
            (!al_truthy(xa_fp_std_hook_p(name))) &&
            (!al_truthy(xa_air_rt_jit_fn_name_p(name)))) {
            xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, map_put(dead, name, true), kept)
        } else {
            xa_air_m4b_inline_shake_fns(tail(fns), candidates, live, dead, cons(fn_, kept))
        }
    }
}

/// Drop closure and backtrace data for the private definitions removed from codegen.
pub fn xa_air_m4b_inline_keep_ord(names: Val, dead: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_air_m4b_inline_keep_ord(tail(names), dead, (if dead.contains_key(head(names)) { acc } else { cons(head(names), acc) }))
    }
}

/// Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
pub fn xa_air_m4b_worker_cmod(mod_: Val, prof: Val) -> Val {
    make_xa_cmod(
        None,
        None,
        xa_cmod_xcmid(mod_),
        (if al_truthy(prof) { xa_cmod_xcmfuns(mod_) } else { None }),
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmsyms(mod_),
        None,
        xa_cmod_xcmstrs(mod_),
        None,
        xa_cmod_xcmbigs(mod_),
        None,
        None,
        None,
        None,
        None,
        None,
        None,
        xa_cmod_xcmprof(mod_),
        xa_cmod_xcmobjpfx(mod_),
        xa_cmod_xcmpure(mod_),
        xa_cmod_o2_p(mod_)
    )
}

/// Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
/// registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
pub fn xa_air_m4b_par_fused_chunk(task: Val) -> Val {
    let k = nth(0, task);
    let base_id = nth(1, task);
    let base_did = nth(2, task);
    let chunk_defs = nth(3, task);
    let cmodp = nth(4, task);
    let fn_sigs = nth(5, task);
    let fn_lbl_map0 = nth(6, task);
    let top_fn = nth(7, task);
    let wopts = nth(8, task);
    let init_jit_p = nth(0, wopts);
    let prof = nth(1, wopts);
    let inline_p = nth(2, wopts);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, true, None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(xa_air_err_p(lr)) {
        panic!("{}", tail(lr));
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_map = xa_air_build_data_map_loop(chunk_data, HashMap::new());
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let hfuncs1 = (if al_truthy(inline_p) { xa_air_opt_h_known_clo_local(hfuncs) } else { hfuncs });
        let objpfx = xa_cat3("_c", k.to_string(), "_");
        let fn_lbl_map = xa_air_reg_lifted_lams_pfx_loop(hfuncs1, fn_lbl_map0, objpfx, 0);
        let m0a = xa_cmod_upd(
            cmodp,
            _code,
            None,
            _cold,
            None,
            _id,
            base_id,
            _lams,
            None,
            _symord,
            None,
            _strord,
            None,
            _bigord,
            None,
            _quos,
            None,
            _data,
            None
        );
        let m0 = xa_cmod_upd(
            m0a,
            _data,
            xa_air_emit_lam_clos_loop(hfuncs1, fn_lbl_map, top_fn, fn_lbl_map0, xa_cmod_xcmdata(m0a))
        );
        let bclo_tbl = (if al_truthy(init_jit_p) { HashMap::new() } else { xa_air_rt_bclo_table() });
        let target = xa_air_ra_target_x64();
        let pctx = (if prof.is_none() { None } else { cons(xa_cmod_xcmfuns(m0), top_fn) });
        let res = xa_air_m4b_par_fused_chunk_loop(hfuncs1, data_kinds, fn_lbl_map, data_map, bclo_tbl, m0, xa_stream_new(0, None), None, target, init_jit_p, HashMap::new(), None, HashMap::new(), None, pctx);
        let mf = nth(0, res);
        let csst = nth(1, res);
        let sdefs = nth(2, res);
        let jit0 = nth(3, res);
        let bseen0 = nth(4, res);
        let bacc0 = nth(5, res);
        let rt_refs = nth(6, res);
        let b1 = if al_truthy(jit0) {
            cons(bseen0, bacc0)
        } else {
            xa_air_rt_scan_sexp_bclos(chunk_data, bclo_tbl, bseen0, bacc0)
        };
        let b2 = if al_truthy(jit0) {
            b1
        } else {
            xa_air_rt_scan_sexp_bclos(xa_cmod_xcmdata(mf), bclo_tbl, head(b1), tail(b1))
        };
        let b3 = if al_truthy(jit0) {
            b2
        } else {
            xa_air_rt_scan_sexp_bclos(xa_cmod_xcmquos(mf), bclo_tbl, head(b2), tail(b2))
        };
        let bclos = (if al_truthy(jit0) { None } else { reverse(tail(b3)) });
        let jit_f = (if al_truthy(jit0) { jit0 } else { xa_air_rt_any_jit_ref_p(bclos) });
        let cpos0 = head(csst);
        let cpad = xa_align16_pad(cpos0);
        let cpos = al_wrap((cpos0 + cpad));
        let cacc = xa_push_nops(cpad, nth(2, csst));
        let packed = xa_par_pack_cacc(cacc, 0, None, None);
        let pchunk = vec![
            cpos,
            nth(0, packed),
            nth(1, packed),
            nth(2, packed),
            sdefs,
            xa_cmod_xcmcold(mf),
            xa_cmod_xcmsymord(mf),
            xa_cmod_xcmstrord(mf),
            xa_cmod_xcmbigord(mf),
            xa_cmod_xcmquos(mf),
            xa_cmod_xcmdata(mf)
        ];
        vec![pchunk, jit_f, bclos, (if al_truthy(jit_f) { None } else { rt_refs })]
    }
}

/// Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs.
pub fn xa_air_m4b_unpack_fused_loop(raw_vec: Val, idx: Val, n: Val, chunks_rev: Val, jit_p: Val, bseen: Val, bacc: Val, rseen: Val, racc: Val, has_quos_p: Val) -> Val {
    if (idx >= n) {
        vec![xa_air_list_to_vec(reverse(chunks_rev)), jit_p, reverse(bacc), racc, has_quos_p]
    } else {
        let it = al_at(raw_vec, idx);
        let pch = nth(0, it);
        let cjit = nth(1, it);
        let cbclos = nth(2, it);
        let crefs = nth(3, it);
        let njit = (if al_truthy(jit_p) { jit_p } else { cjit });
        let nhq = (if al_truthy(has_quos_p) { has_quos_p } else { (!(nth(9, pch)).is_none()) });
        let br = if al_truthy(njit) {
            cons(bseen, bacc)
        } else {
            xa_air_m4b_dedup_refs_loop(cbclos, bseen, bacc)
        };
        let rr = if al_truthy(njit) {
            cons(rseen, racc)
        } else {
            xa_air_m4b_dedup_refs_loop(crefs, rseen, racc)
        };
        xa_air_m4b_unpack_fused_loop(raw_vec, al_wrap((idx + 1)), n, cons(pch, chunks_rev), njit, head(br), tail(br), head(rr), tail(rr), nhq)
    }
}

/// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
/// runtime when the program can JIT, else the routines its references reach plus element 4, the kept-name set.
pub fn xa_air_m4b_select_rt_raw(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, bclo_tbl: Val) -> Val {
    if al_truthy(uses_jit_p) {
        xa_air_rt_full_raw_and_lbl_map()
    } else {
        let er0 = xa_air_m4b_extra_roots_opts(cmod0b, bclo_refs0, bclo_tbl, None);
        let extra_roots = if al_truthy(has_quos_p) {
            cons("rt_b_cons", cons("rt_b_map_from_pairs", cons("rt_b_f64", cons("rt_cstr_to_num", er0))))
        } else {
            er0
        };
        let r1 = xa_air_rt_shaken_raw_from_refs("x86-64", u_refs, extra_roots);
        let nm1 = xa_air_rt_rform_names_map(nth(1, r1), HashMap::new());
        if (al_truthy(xa_sb_has_p("rt_b_xa_jit_sandbox_isolated", nm1)) &&
            (!(al_truthy(xa_sb_has_p("rt_sandbox_worker_main", nm1))))) {
            let r2 = xa_air_rt_shaken_raw_from_refs("x86-64", u_refs, cons("rt_sandbox_worker_main", extra_roots));
            xa_append_fast(r2, vec![xa_air_rt_rform_names_map(nth(1, r2), HashMap::new())])
        } else {
            xa_append_fast(r1, vec![nm1])
        }
    }
}

/// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
/// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
/// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
pub fn xa_air_m4b_stage2_rt_from_refs(u_refs: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, has_quos_p: Val, jit_note_p: Val) -> Val {
    let bclo_tbl = xa_air_rt_bclo_table();
    let raw = xa_air_m4b_select_rt_raw(u_refs, cmod0b, uses_jit_p, bclo_refs0, has_quos_p, bclo_tbl);
    let rt_data = nth(0, raw);
    let rt_rforms = nth(1, raw);
    let rt_fn_lbl_map = nth(3, raw);
    let sst0 = xa_stream_new((if al_truthy(jit_note_p) { xa_elf_air_jit_code_off() } else { 176 }), None);
    let sst1a = xa_stream_add_ir(xa_air_m4b_trampoline_ir(), 4194304, sst0);
    let sst1 = if al_truthy(uses_jit_p) {
        xa_stream_add_ir(xa_air_m4b_jit_compat_ir(), 4194304, sst1a)
    } else {
        {
            let stubs = xa_air_m4b_nonjit_stubs_ir(nth(4, raw));
            if stubs.is_none() {
                sst1a
            } else {
                xa_stream_add_ir(stubs, 4194304, sst1a)
            }
        }
    };
    let rt_dm = xa_be_x64_build_data_map_loop(rt_data, HashMap::new());
    let rpr = xa_air_par_lower_compile_rt(rt_rforms, "x86-64", nth(2, raw), (if al_truthy(uses_jit_p) { None } else { bclo_tbl }), rt_data, rt_fn_lbl_map, rt_dm, cmod0b, sst1);
    let cmod0d = nth(0, rpr);
    let sst2 = nth(1, rpr);
    let bclo_refs = if al_truthy(uses_jit_p) {
        map_keys(bclo_tbl)
    } else {
        xa_air_m4b_merge_bclos(bclo_refs0, xa_air_rt_bclo_refs_from_fn_lists(nth(2, rpr), rt_data, cmod0b, bclo_tbl))
    };
    let jit_syms = if al_truthy(uses_jit_p) {
        {
            let rt_data0 = xa_air_m4b_rt_data_opts(bclo_refs, None);
            let def_lbls = xa_air_m4b_collect_data_lbls(rt_data0, xa_lbl_put("xa_bss_base", true, nth(1, sst2)));
            xa_air_rt_filter_defined_syms(xa_air_rt_jit_syms_from(rt_fn_lbl_map), def_lbls, None)
        }
    } else {
        None
    };
    vec![cmod0d, sst2, bclo_refs, jit_syms]
}

/// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
pub fn xa_air_m4b_par_vhl_chunk(task: Val) -> Val {
    let base_did = nth(0, task);
    let chunk_defs = nth(1, task);
    let fn_sigs = nth(2, task);
    let top_fn = nth(3, task);
    let st0 = xa_air_l_mk_st(fn_sigs, HashMap::new(), None, base_did);
    let st0a = xa_air_l_st_set_opts(st0, true, None, None, top_fn);
    let lr = xa_air_l_lower_defs_loop(chunk_defs, st0a, None);
    if al_truthy(xa_air_err_p(lr)) {
        lr
    } else {
        let hfuncs = head(tail(lr));
        let chunk_data = tail(tail(lr));
        let data_kinds = xa_air_h2l_build_data_kinds(chunk_data, HashMap::new());
        let lfuncs = xa_air_par_vhl_list(hfuncs, data_kinds, None, None);
        xa_air_ok(cons(lfuncs, chunk_data))
    }
}

/// M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
// !caps: (!jit !io !try)
pub fn xa_air_m4b_stage1_user(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    let cmod0 = xa_air_prep_cmod_opts(forms, caps_str, shk, None, pure, o2, None, None, true);
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let sb = xa_cmod_sandbox_p(cmod0);
    let verify_p = (if al_truthy(sb) { sb } else { (!xa_cmod_caps(cmod0).is_none()) });
    let par_p = (sb.is_none() && (verify_p.is_none() && (n_f0 >= 160)));
    let res_pr = if al_truthy(par_p) {
        {
            let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
            if al_truthy(xa_air_err_p(sr)) {
                panic!("{}", tail(sr));
            } else {
                let fn_sigs = nth(0, tail(sr));
                let defs = nth(1, tail(sr));
                let n_defs = xa_list_len(defs);
                let nworkers = 8;
                let qd = al_div(n_defs, nworkers);
                let rd = al_mod(n_defs, nworkers);
                let tasks = xa_air_split_chunks_loop(defs, 0, nworkers, qd, rd, 0, 1000000, fn_sigs, top_fn, None, None, None, None);
                let res_vec = pmap_vec(xa_air_m4b_par_vhl_chunk, tasks);
                let mpr = xa_air_merge_lower_chunks(res_vec, 0, None, None);
                let lfuncs = head(mpr);
                let mod_data = tail(mpr);
                let fn_lbl_map = xa_air_reg_lifted_lams_loop(lfuncs, fn_lbl_map0, 0);
                let cmod0b = xa_air_emit_lam_clos(lfuncs, fn_lbl_map, top_fn, cmod0);
                let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
                let lmod = xa_air_mk_mod("module", mod_data, lfuncs, vec!["target-independent"]);
                vec![fn_lbl_map, cmod0b, data_map, lmod]
            }
        }
    } else {
        {
            let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
            let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
            let hfuncs0 = xa_air_mod_funcs(hmod);
            let mod_data = xa_air_mod_data(hmod);
            let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
            let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
            let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
            let lmod = xa_air_opt_compile_hmod(None, hmod);
            vec![fn_lbl_map, cmod0b, data_map, lmod]
        }
    };
    let fn_lbl_map = nth(0, res_pr);
    let cmod0b = nth(1, res_pr);
    let data_map = nth(2, res_pr);
    let lmod = nth(3, res_pr);
    let uses_jit_p = xa_air_rt_mod_uses_jit_p(lmod);
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
    vec![top_fn, fn_lbl_map, cmod0b, data_map, lmod, uses_jit_p, bclo_refs0]
}

/// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
/// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
pub fn xa_air_m4b_stage2_rt_opts(lmod: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val, jit_note_p: Val) -> Val {
    let u_refs = if (al_truthy(uses_jit_p) || lmod.is_none()) {
        None
    } else {
        xa_air_rt_shake_scan_mod_fns(xa_air_mod_funcs(lmod), None)
    };
    xa_air_m4b_stage2_rt_from_refs(u_refs, cmod0b, uses_jit_p, bclo_refs0, None, jit_note_p)
}

/// M4b Stage 2: select full or shaken AIR runtime, emit trampolines + compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
pub fn xa_air_m4b_stage2_rt(lmod: Val, cmod0b: Val, uses_jit_p: Val, bclo_refs0: Val) -> Val {
    xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, None)
}

/// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
/// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --backend air-m4b --jit-aln` requires.
/// Get the named export's membership without rebuilding the full ordered exports list.
pub fn xa_air_m4b_jit_note_p(uses_jit_p: Val, cmod: Val) -> Val {
    if al_truthy(uses_jit_p) {
        if al_truthy(xa_sb_has_p("xa-jit-compile", xa_cmod_xcmfuns(cmod))) {
            if al_truthy(xa_str_in_list_p("xa-jit-compile", xa_cmod_xcmfunord(cmod))) {
                {
                    let exports = xa_cmod_xcmexports(cmod);
                    if exports.is_none() {
                        (xa_sb_get_val("xa-jit-compile", xa_cmod_xcmlocals(cmod))).is_none()
                    } else {
                        xa_str_in_list_p("xa-jit-compile", exports)
                    }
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

/// M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
pub fn xa_air_m4b_stage3_compile(lfuncs: Val, fn_lbl_map: Val, data_map: Val, cmod0d: Val, top_fn: Val, sst2: Val) -> Val {
    let f_sp = xa_air_split_top_fn(lfuncs, top_fn, xa_cmod_xcmfuns(cmod0d), None, None);
    let fpr = xa_air_par_compile_fns(head(f_sp), None, fn_lbl_map, data_map, cmod0d, None, sst2);
    let cmod1 = xa_cmod_upd(head(fpr), _code, None);
    let sst3 = tail(fpr);
    let tpr = xa_air_compile_top_irs(tail(f_sp), fn_lbl_map, data_map, cmod1, None, None);
    let ipr = xa_air_m4b_compile_init_program(head(tpr), top_fn, sst3);
    let modf = head(ipr);
    let sstf = xa_air_stream_irs(tail(tpr), tail(ipr));
    cons(modf, sstf)
}

/// Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
/// `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_full_prof(forms: Val, caps_str: Val, shk: Val, prof: Val, pure: Val, o2: Val, contracts: Val, trace_fn: Val) -> Val {
    xa_compile_air_m4b_cmod_elf(xa_air_prep_cmod_opts(forms, caps_str, shk, prof, pure, o2, contracts, trace_fn, true), prof)
}

/// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
/// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
/// Select the compiled image only when the inlining delta stays below 1% of the original ELF size.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf(cmod: Val, prof: Val) -> Val {
    let verify_p = al_or(xa_cmod_sandbox_p(cmod), || (!xa_cmod_caps(cmod).is_none()));
    let enabled = if al_truthy(xa_cmod_o2_p(cmod)) {
        ((!al_truthy(verify_p)) && (!(al_truthy(xa_air_m4b_no_inline_p(cmod, prof)))))
    } else {
        None
    };
    let plan = (if al_truthy(enabled) { xa_air_m4b_inline_plan(cmod) } else { HashMap::new() });
    let baseline = xa_compile_air_m4b_cmod_elf_plan(cmod, prof);
    let alt = (if (plan.len() == 0) { None } else { xa_air_m4b_inline_elf(cmod, plan) });
    if (al_truthy(alt) && ((head(alt) * 100) <= (head(baseline) * 101))) {
        alt
    } else {
        baseline
    }
}

/// Compile the rewritten module with the normal M4b runtime and codegen stages.
pub fn xa_air_m4b_inline_elf(cmod: Val, plan: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod), 0);
    let rw = xa_air_m4b_inline_module(cmod, top_fn, plan);
    if rw.is_none() {
        None
    } else {
        let ord = xa_air_m4b_inline_keep_ord(xa_cmod_xcmfunord(cmod), tail(rw), None);
        let next = xa_cmod_upd(cmod, _funord, ord);
        xa_air_m4b_finish_hmod(next, top_fn, None, true, true, head(rw))
    }
}

/// Emit the unchanged M4b pipeline for normal builds and as the size-guard reference.
// !caps: (!jit !try)
pub fn xa_compile_air_m4b_cmod_elf_plan(cmod0: Val, prof: Val) -> Val {
    let top_fn = xa_air_pick_top_fn(xa_cmod_xcmfuns(cmod0), 0);
    let n_f0 = al_wrap((xa_list_len(xa_cmod_xcmfunord(cmod0)) + xa_list_len(xa_cmod_xcmtops(cmod0))));
    let sb = xa_cmod_sandbox_p(cmod0);
    let verify_p = (if al_truthy(sb) { sb } else { (!xa_cmod_caps(cmod0).is_none()) });
    let no_inl = xa_air_m4b_no_inline_p(cmod0, prof);
    let inline_p = (if al_truthy(xa_cmod_o2_p(cmod0)) { (no_inl.is_none() && verify_p.is_none()) } else { None });
    let par_fused_p = (sb.is_none() && (verify_p.is_none() && (n_f0 >= 64)));
    if al_truthy(par_fused_p) {
        let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
        let sr = xa_air_l_scan_cmod(cmod0, top_fn, None);
        if al_truthy(xa_air_err_p(sr)) {
            panic!("{}", tail(sr));
        } else {
            let fn_sigs = nth(0, tail(sr));
            let d_sp = xa_air_split_top_defs(nth(1, tail(sr)), top_fn, None, None);
            let defs = head(d_sp);
            let top_defs = tail(d_sp);
            let funs0 = xa_cmod_xcmfuns(cmod0);
            let pre_jit_p = (
                (!(xa_sb_get("xa-jit-compile", funs0)).is_none()) ||
                (
                    (!(xa_sb_get("xa-jit-compile-sandbox", funs0)).is_none()) ||
                    (
                        (!(xa_sb_get("xa_jit_compile", funs0)).is_none()) ||
                        (!(xa_sb_get("xa_jit_compile_sandbox", funs0)).is_none())
                    )
                )
            );
            let nworkers = (if (n_f0 >= 160) { 8 } else { 4 });
            let cmodp = xa_par_preintern_loop(xa_cmod_xcmtops(cmod0), xa_par_preintern_defuns(xa_cmod_xcmfunord(cmod0), cmod0));
            let cmodw = xa_air_m4b_worker_cmod(cmodp, prof);
            let id0 = xa_cmod_xcmid(cmodp);
            let wopts = vec![pre_jit_p, prof, inline_p];
            let tasks = xa_air_split_fused_chunks_loop(defs, 0, nworkers, 0, 0, id0, cmodw, fn_sigs, fn_lbl_map0, top_fn, wopts, None);
            let raw_vec = pmap_vec(xa_air_m4b_par_fused_chunk, tasks);
            let top_raw = if top_defs.is_none() {
                None
            } else {
                xa_air_m4b_par_fused_chunk(vec![
                    nworkers,
                    (id0 + ((nworkers + 1) * 10000000)),
                    ((nworkers + 1) * 1000000),
                    top_defs,
                    cmodw,
                    fn_sigs,
                    fn_lbl_map0,
                    top_fn,
                    wopts
                ])
            };
            let unp0 = xa_air_m4b_unpack_fused_loop(raw_vec, 0, raw_vec.len(), None, pre_jit_p, HashMap::new(), None, HashMap::new(), None, None);
            let unp = if top_raw.is_none() {
                unp0
            } else {
                {
                    let t_unp = xa_air_m4b_unpack_fused_loop(vec![top_raw], 0, 1, None, nth(1, unp0), HashMap::new(), None, HashMap::new(), None, nth(4, unp0));
                    let tj = nth(1, t_unp);
                    let tb = (if al_truthy(tj) { None } else { xa_air_m4b_merge_bclos(nth(2, t_unp), nth(2, unp0)) });
                    let tr = (if al_truthy(tj) { None } else { xa_append_fast(nth(3, t_unp), nth(3, unp0)) });
                    vec![nth(0, unp0), tj, tb, tr, nth(4, t_unp)]
                }
            };
            let user_res_vec = nth(0, unp);
            let top_cres = (if top_raw.is_none() { None } else { nth(0, top_raw) });
            let jit_chunks = nth(1, unp);
            let chunk_bclos = nth(2, unp);
            let u_refs = nth(3, unp);
            let has_quos_p = nth(4, unp);
            let cmod_bclos = (if al_truthy(jit_chunks) { None } else { xa_air_rt_collect_bclo_refs(None, cmodp) });
            let bclo_refs0 = (if al_truthy(jit_chunks) { None } else { xa_air_m4b_merge_bclos(chunk_bclos, cmod_bclos) });
            let uses_jit_p = (if al_truthy(jit_chunks) { jit_chunks } else { xa_air_rt_any_jit_ref_p(bclo_refs0) });
            let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmodp);
            let cmod_rt0 = xa_cmod_upd(cmodp, _id, (id0 + 100000000));
            let s2 = xa_air_m4b_stage2_rt_from_refs(u_refs, cmod_rt0, uses_jit_p, bclo_refs0, has_quos_p, jit_note_p);
            let cmod0d = nth(0, s2);
            let sst2 = nth(1, s2);
            let bclo_refs = nth(2, s2);
            let jit_syms = nth(3, s2);
            let pos0 = head(sst2);
            let pad0 = xa_align16_pad(pos0);
            let pos0a = al_wrap((pos0 + pad0));
            let acc0a = xa_push_nops(pad0, nth(2, sst2));
            let fpr = xa_par_merge_chunks_opts(user_res_vec, 0, cmod0d, 4194304, pos0a, nth(1, sst2), acc0a, xa_cmod_xcmcold(cmod0d), xa_cmod_xcmsyms(cmod0d), xa_cmod_xcmsymord(cmod0d), xa_cmod_xcmstrs(cmod0d), xa_cmod_xcmstrord(cmod0d), xa_cmod_xcmbigs(cmod0d), xa_cmod_xcmbigord(cmod0d), xa_cmod_xcmquos(cmod0d), xa_cmod_xcmdata(cmod0d), true);
            let cmod1a = xa_cmod_upd(head(fpr), _code, None);
            let cmod1 = (if top_cres.is_none() { cmod1a } else { xa_air_merge_chunk_cmod(top_cres, cmod1a) });
            let sst3 = tail(fpr);
            let ipr = xa_air_m4b_compile_init_program(cmod1, top_fn, sst3);
            let modf = head(ipr);
            let sstf0 = tail(ipr);
            let sstf = (if top_cres.is_none() { sstf0 } else { xa_air_append_chunk_code(top_cres, 4194304, sstf0) });
            let bclo_refs_f = if al_truthy(uses_jit_p) {
                bclo_refs
            } else {
                xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
            };
            let rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms);
            let udata = xa_build_user_data(modf);
            xa_stream_finish_elf_opts(
                sstf,
                rtdata,
                udata,
                0,
                (if al_truthy(jit_note_p) { concat("M4B_X64_", "JIT_V01") } else { None })
            )
        }
    } else {
        let lr = xa_air_l_lower_mod_cmod_opts(cmod0, top_fn, vec!["module", true, None]);
        let hmod = (if al_truthy(xa_air_err_p(lr)) { panic!("{}", tail(lr)) } else { tail(lr) });
        xa_air_m4b_finish_hmod(cmod0, top_fn, prof, inline_p, no_inl, hmod)
    }
}

/// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
pub fn xa_air_m4b_finish_hmod(cmod0: Val, top_fn: Val, prof: Val, inline_p: Val, no_inl: Val, hmod: Val) -> Val {
    let fn_lbl_map0 = xa_air_build_fn_lbl_map(cmod0, top_fn);
    let hfuncs0 = xa_air_mod_funcs(hmod);
    let mod_data = xa_air_mod_data(hmod);
    let fn_lbl_map = xa_air_reg_lifted_lams_loop(hfuncs0, fn_lbl_map0, 0);
    let cmod0b = xa_air_emit_lam_clos(hfuncs0, fn_lbl_map, top_fn, cmod0);
    let data_map = xa_air_build_data_map_loop(mod_data, HashMap::new());
    let hfuncs1 = if al_truthy(inline_p) {
        xa_air_opt_h_inline_m4b_fns(hfuncs0, xa_air_opt_h_inline_build_data_kinds(mod_data, HashMap::new()))
    } else {
        hfuncs0
    };
    let hmod1 = if al_truthy(inline_p) {
        xa_air_mk_mod(xa_air_mod_name(hmod), mod_data, hfuncs1, xa_air_mod_attrs(hmod))
    } else {
        hmod
    };
    let lmod0 = xa_air_opt_compile_hmod_opts(None, hmod1, (if al_truthy(inline_p) { inline_p } else { no_inl }));
    let lmod = if prof.is_none() {
        lmod0
    } else {
        xa_air_mk_mod(
            xa_air_mod_name(lmod0),
            xa_air_mod_data(lmod0),
            xa_air_attach_prof_fids_loop(xa_air_mod_funcs(lmod0), xa_cmod_xcmfuns(cmod0b), top_fn, None),
            xa_air_mod_attrs(lmod0)
        )
    };
    let uses_jit_p = xa_air_rt_mod_uses_jit_p(lmod);
    let jit_note_p = xa_air_m4b_jit_note_p(uses_jit_p, cmod0b);
    let bclo_refs0 = xa_air_rt_collect_bclo_refs(lmod, cmod0b);
    let s2 = xa_air_m4b_stage2_rt_opts(lmod, cmod0b, uses_jit_p, bclo_refs0, jit_note_p);
    let cmod0d = nth(0, s2);
    let sst2 = nth(1, s2);
    let bclo_refs = nth(2, s2);
    let jit_syms = nth(3, s2);
    let ipr = xa_air_m4b_stage3_compile(xa_air_mod_funcs(lmod), fn_lbl_map, data_map, cmod0d, top_fn, sst2);
    let modf = head(ipr);
    let sstf = tail(ipr);
    let bclo_refs_f = if al_truthy(uses_jit_p) {
        bclo_refs
    } else {
        xa_air_m4b_merge_bclos(bclo_refs, xa_air_rt_collect_bclo_refs(None, modf))
    };
    let rtdata = xa_air_m4b_rt_data_opts(bclo_refs_f, jit_syms);
    let udata = xa_build_user_data(modf);
    xa_stream_finish_elf_opts(
        sstf,
        rtdata,
        udata,
        0,
        (if al_truthy(jit_note_p) { concat("M4B_X64_", "JIT_V01") } else { None })
    )
}

/// Default-option M4b build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_full(forms: Val, caps_str: Val, shk: Val, pure: Val, o2: Val) -> Val {
    xa_compile_air_m4b_elf_full_prof(forms, caps_str, shk, None, pure, o2, None, None)
}

/// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf_packed(forms: Val) -> Val {
    xa_compile_air_m4b_elf_full(forms, "all", true, true, None)
}

/// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
pub fn xa_compile_air_m4b_elf(forms: Val) -> Val {
    let packed = xa_compile_air_m4b_elf_packed(forms);
    xa_chunks_to_hex_loop(tail(packed), None)
}

/// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
/// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
pub fn xa_daemon_prefix() -> Val {
    None
}

/// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
/// prefix is unused), so a portable-runtime compiler's daemon never reaches the legacy x86-64 pipeline.
// !caps: (!jit !io !try)
pub fn xa_daemon_compile(forms: Val, _pfx: Val) -> Val {
    xa_compile_air_m4b_elf_packed(forms)
}

