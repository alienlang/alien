// [Alien pure view (rust) | 188 fns, 0 structs | 0 effectful]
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
fn al_vec_ref<T: Clone>(v: impl AsRef<[T]>, i: i64) -> T { let s = v.as_ref(); let k = if i < 0 { (s.len() as i64) + i } else { i }; s[k as usize].clone() }
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// Private bailout label of export c-sym (a dot label: never a symbol).
pub fn xa_be_leaf_bail_lbl(c_sym: Val) -> Val {
    concat(".Lleaf_bail_", c_sym)
}

/// Bailout descriptor: strict label string alone when `ro-err-p` is nil, or `(strict . ro-bail)` for per-site `R8e`.
pub fn xa_be_leaf_bail_pair(c_sym: Val, ro_err_p: Val) -> Val {
    let b = xa_be_leaf_bail_lbl(c_sym);
    if al_truthy(&(ro_err_p)) {
        cons(b, concat(".Lleaf_bail_ro_", c_sym))
    } else {
        b
    }
}

pub fn xa_be_leaf_bail_any_p(l: Val, bail: Val) -> Val {
    if (!l.is_none()) {
        (if pairp(bail) { ((l == head(bail)) || (l == tail(bail))) } else { (l == bail) })
    } else {
        None
    }
}

/// Rewrite verified per-site `ro-bail` branches to `bail` so both kinds share one compact teardown stub in the object.
pub fn xa_be_leaf_merge_ro_bail(xs: Val, isa: Val, bail: Val, ro_bail: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { None });
        let ins1 = (if (!pairp(ins)) { ins } else { (if (isa == "x86-64") { (if (((op == 7) || (op == 8)) && (nth(1, ins) == ro_bail)) { vec![op, bail] } else { (if (((op == 5) || (op == 6)) && (nth(2, ins) == ro_bail)) { vec![op, nth(1, ins), bail] } else { ins }) }) } else { (if (al_eq(op, sym("b")) && (nth(1, ins) == ro_bail)) { vec![sym("b"), bail] } else { (if (al_truthy(&(xa_be_x64_leaf_in_p(op, vec![sym("bcond"), sym("cbz"), sym("cbnz")]))) &&
            (nth(2, ins) == ro_bail)) { vec![op, nth(1, ins), bail] } else { (if (al_truthy(&(xa_be_x64_leaf_in_p(op, vec![sym("tbz"), sym("tbnz")]))) &&
            (nth(3, ins) == ro_bail)) { vec![op, nth(1, ins), nth(2, ins), bail] } else { ins }) }) }) }) });
        xa_be_leaf_merge_ro_bail(tail(xs), isa, bail, ro_bail, cons(ins1, acc))
    }
}

/// Local non-dot fast-body symbol of export c-sym.
pub fn xa_be_leaf_fast_lbl(c_sym: Val) -> Val {
    concat("xa_lf_fast_", c_sym)
}

/// Local non-dot general-trampoline symbol of export c-sym.
pub fn xa_be_leaf_slow_lbl(c_sym: Val) -> Val {
    concat("xa_lf_slow_", c_sym)
}

/// The data map handed to the backend by the clone compilers only: a symbol key no user data label can spell, so the
/// `no-tc` attribute alone (privileged runtime routines carry it too) never enables `leaf_bail` lowering.
pub fn xa_be_leaf_ctx_data_map(c_sym: Val, plan: Val) -> Val {
    map_put(HashMap::new(), sym("xa-leaf-clone-ctx"), vec![sym("leaf-ctx"), c_sym, xa_be_leaf_bail_lbl(c_sym), plan])
}

/// lfn with the codegen-only `leaf-nojt` function attribute, added at the clone compile after the translation validator
/// and the `("no-tc" "noguard")` attribute check: the backends lower its switches of at most xa-be-leaf-nojt-max-arms
/// arms as compare chains instead of a jump table (whose table is cmod data the clone compile declines, and whose
/// indirect branch the clone MIR checks reject), so a small dense `case` still compiles to a register-only clone.
/// The attribute is added only while the jump-table switches of lfn total at most that many arms and none of them lies
/// on a CFG cycle, so the converted switches add at most one maximal switch's worth of chained compares per call (switches
/// that were compare chains already are unchanged); larger, more numerous or
/// looping switches keep their jump tables (and so the general path), where the chains would cost more than the entry
/// saves. a64-p picks the AArch64 jump-table rule. The clone stays subject to every independent MIR check.
/// CSE redundant pure ops (notably repeated `(l.shr q 3)` + `(l.i64.to.ptr)` across adjacent FFI loads after R3
/// collapse) on a verified leaf clone before x86-64/AArch64 instruction selection.
pub fn xa_be_leaf_cse_fn(lfn: Val) -> Val {
    if (!(al_truthy(&(xa_be_leaf_fn_has_op_p(lfn, vec!["l.shr", "l.sar", "l.i64.to.ptr"]))))) {
        lfn
    } else {
        let gr = xa_air_opt_gvn_opt_aux(
            xa_air_fn_blocks(lfn),
            xa_air_fn_blkidx(lfn),
            None,
            None,
            xa_air_fn_valtbl(lfn),
            None,
            None
        );
        if al_truthy(&(nth(1, gr))) {
            xa_air_opt_l_cfg_dce(xa_air_opt_rebuild_fn(lfn, nth(0, gr)))
        } else {
            lfn
        }
    }
}

/// Tag `lfn` with `leaf-nojt` when its jump-table switches fit `xa-be-leaf-nojt-max-arms`.
pub fn xa_be_leaf_nojt_fn(lfn: Val, a64_p: Val) -> Val {
    if (xa_be_leaf_nojt_arms(xa_air_fn_blocks(lfn), 0, xa_air_fn_valtbl(lfn), a64_p, 0) > xa_be_leaf_nojt_max_arms()) {
        lfn
    } else {
        xa_air_mk_fn(
            xa_air_fn_name(lfn),
            xa_air_fn_params(lfn),
            xa_air_fn_rets(lfn),
            xa_air_fn_effects(lfn),
            xa_air_fn_caps(lfn),
            xa_air_fn_blocks(lfn),
            xa_air_fn_valtbl(lfn),
            xa_air_fn_valord(lfn),
            xa_air_fn_blkidx(lfn),
            cons("leaf-nojt", xa_air_fn_attrs(lfn))
        )
    }
}

/// Total arms of the jump-table switches in blocks i.. of bs (acc running), under the x86-64 or AArch64 rule; a
/// jump-table switch on a CFG cycle counts as over budget. Stops at the first excess, so at most 4 cycle walks run
/// (every jump-table switch has at least 4 arms).
pub fn xa_be_leaf_nojt_arms(bs: Val, i: Val, valtbl: Val, a64_p: Val, acc: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        acc
    } else {
        let blk = xa_air_v_blk_at(bs, i);
        let tm = xa_air_blk_term(blk);
        let ji = if ((!tm.is_none()) && (xa_air_term_op(tm).to_string() == "switch")) {
            if al_truthy(&(a64_p)) {
                xa_be_a64_switch_jtbl_info(xa_air_term_args(tm), valtbl)
            } else {
                xa_be_x64_switch_jtbl_info(xa_air_term_args(tm), valtbl)
            }
        } else {
            None
        };
        let nacc = (if ji.is_none() { acc } else { al_wrap((acc + xa_list_len(nth(4, ji)))) });
        if (nacc > xa_be_leaf_nojt_max_arms()) {
            nacc
        } else if ((!ji.is_none()) &&
            al_truthy(&(xa_be_leaf_nojt_reach_p(bs, xa_be_leaf_nojt_bmap(bs, 0, HashMap::new()), xa_be_leaf_nojt_succs(tm), HashMap::new(), xa_air_blk_name(blk))))) {
            al_wrap((xa_be_leaf_nojt_max_arms() + 1))
        } else {
            xa_be_leaf_nojt_arms(bs, al_wrap((i + 1)), valtbl, a64_p, nacc)
        }
    }
}

/// Map block name -> index for blocks i.. of bs.
pub fn xa_be_leaf_nojt_bmap(bs: Val, i: Val, m: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        m
    } else {
        xa_be_leaf_nojt_bmap(bs, al_wrap((i + 1)), map_put(m, xa_air_blk_name(xa_air_v_blk_at(bs, i)), i))
    }
}

/// Successor block names of terminator tm (every jump, br and switch target; none for ret, trap or a missing term).
pub fn xa_be_leaf_nojt_succs(tm: Val) -> Val {
    if tm.is_none() {
        None
    } else {
        xa_air_ipa_fwd_names(xa_be_leaf_iv_term_refs(tm), None)
    }
}

/// True when block target is reachable from the worklist of block names (seen: names already expanded). An unknown
/// name counts as reaching target, so a malformed CFG keeps the jump tables.
pub fn xa_be_leaf_nojt_reach_p(bs: Val, bmap: Val, work: Val, seen: Val, target: Val) -> Val {
    if work.is_none() {
        None
    } else if (head(work) == target) {
        true
    } else if seen.contains_key(head(work)) {
        xa_be_leaf_nojt_reach_p(bs, bmap, tail(work), seen, target)
    } else if (!bmap.contains_key(head(work))) {
        true
    } else {
        xa_be_leaf_nojt_reach_p(bs, bmap, xa_append_fast(
            xa_be_leaf_nojt_succs(xa_air_blk_term(xa_air_v_blk_at(bs, bmap.get(head(work))))),
            tail(work)
        ), map_put(seen, head(work), true), target)
    }
}

/// True when air-fn carries the `leaf-nojt` attribute set by xa-be-leaf-nojt-fn.
pub fn xa_be_leaf_nojt_p(air_fn: Val) -> Val {
    xa_air_v_has_attr_p(xa_air_fn_attrs(air_fn), "leaf-nojt")
}

/// Most arms a `leaf-nojt` switch lowers as a compare chain, and most jump-table arms a clone may convert in total.
pub fn xa_be_leaf_nojt_max_arms() -> Val {
    16
}

/// Jump-table metadata ji (arms in slot 4) as a `leaf-nojt` fn sees it: nil (compare chain) for small switches.
pub fn xa_be_leaf_nojt_jinfo(nojt: Val, ji: Val) -> Val {
    if (al_truthy(&(nojt)) &&
        (!ji.is_none()) &&
        (xa_list_len(nth(4, ji)) <= xa_be_leaf_nojt_max_arms())) {
        None
    } else {
        ji
    }
}

/// The clone context `#(leaf-ctx c-sym bail-lbl plan [ro-bail-lbl ro-err-blks])` carried by data-map, or nil outside a clone compile.
pub fn xa_be_leaf_ctx_of(data_map: Val) -> Val {
    if (mapp(data_map) && data_map.contains_key(sym("xa-leaf-clone-ctx"))) {
        let c = data_map.get(sym("xa-leaf-clone-ctx"));
        if (vecp(c) && ((c.len() == 4) || (c.len() == 6)) && al_eq(c[0], sym("leaf-ctx")) && stringp(c[2])) {
            c
        } else {
            None
        }
    } else {
        None
    }
}

/// Lower `(trap "leaf_bail")` on x86-64: routes verified per-site `R8e` AIR block names to `.Lleaf_bail_ro_<c-sym>`
/// and every other bailout to strict `.Lleaf_bail_<c-sym>`, else errors outside a clone context.
pub fn xa_be_x64_leaf_bail_lower(data_map: Val, bname: Val, st: Val) -> Val {
    let c = xa_be_leaf_ctx_of(data_map);
    if c.is_none() {
        panic!("{}", "x86-64: (trap \"leaf_bail\") lowered outside an explicit internal leaf clone context");
    } else {
        let rb = (if (c.len() >= 6) { c[5] } else { None });
        let tgt = (if (mapp(rb) && stringp(bname) && rb.contains_key(bname)) { c[4] } else { c[2] });
        xa_be_x64_emit(vec![7, tgt], st)
    }
}

/// Lower `(trap "leaf_bail")` on AArch64: routes verified per-site `R8e` AIR block names to `.Lleaf_bail_ro_<c-sym>`
/// and every other bailout to strict `.Lleaf_bail_<c-sym>`, else errors outside a clone context.
pub fn xa_be_a64_leaf_bail_lower(data_map: Val, bname: Val, st: Val) -> Val {
    let c = xa_be_leaf_ctx_of(data_map);
    if c.is_none() {
        panic!("{}", "aarch64: (trap \"leaf_bail\") lowered outside an explicit internal leaf clone context");
    } else {
        let rb = (if (c.len() >= 6) { c[5] } else { None });
        let tgt = (if (mapp(rb) && stringp(bname) && rb.contains_key(bname)) { c[4] } else { c[2] });
        xa_be_a64_emit(vec![sym("b"), tgt], st)
    }
}

/// Per-division identity tags (Section 3.4 (a)-(d); Sol R2-H1). Inside an explicit clone context ONLY, the selector tags
/// the division it just emitted (the newest `div-r`/`idiv-r`, resp. `sdiv`/`udiv`, between the code accumulator of st1
/// and the shared tail of st0) with `(xa-div name aloc bloc)`: the AIR division's SSA destination name, which keys the
/// validator's per-division witness record, and the resolved locations of its dividend and divisor operands
/// (`(gpr . r)`, `(mem . off)`, `(imm . word)`, or `(unk)`). The MIR verifier matches each MIR division to its own record
/// and binds the divisor and dividend registers to those locations; the clone drivers strip every tag before encoding,
/// and outside a clone context st1 is returned unchanged (ordinary codegen is byte-identical).
pub fn xa_be_leaf_tag_div(data_map: Val, ops: Val, d0: Val, aloc: Val, bloc: Val, st0: Val, st1: Val) -> Val {
    if (xa_be_leaf_ctx_of(data_map).is_none() || d0.is_none()) {
        st1
    } else {
        cons(
            xa_be_leaf_tag_seg(head(st1), head(st0), ops, vec![sym("xa-div"), xa_air_v_dst_name(d0), aloc, bloc]),
            tail(st1)
        )
    }
}

/// Copy of the newest-first accumulator segment xs down to the shared tail old, the newest instruction whose opcode is
/// in ops gaining the trailing tag.
pub fn xa_be_leaf_tag_seg(xs: Val, old: Val, ops: Val, tag: Val) -> Val {
    xa_be_leaf_tag_seg_acc(xs, old, ops, tag, None)
}

pub fn xa_be_leaf_tag_seg_acc(xs: Val, old: Val, ops: Val, tag: Val, acc: Val) -> Val {
    if (xs.is_none() || al_eq(xs, old)) {
        xa_rev_prepend(acc, xs)
    } else if (pairp(head(xs)) && al_truthy(&(xa_be_x64_leaf_in_p(head(head(xs)), ops)))) {
        xa_rev_prepend(acc, cons(xa_append_fast(head(xs), vec![tag]), tail(xs)))
    } else {
        xa_be_leaf_tag_seg_acc(tail(xs), old, ops, tag, cons(head(xs), acc))
    }
}

/// Tag location of AIR operand op whose register / slot resolution is xloc (nil for an immediate).
pub fn xa_be_leaf_op_tag_loc(op: Val, xloc: Val) -> Val {
    if (al_eq(xa_air_v_op_tag(op), sym("imm-i")) &&
        numberp(xa_air_v_op_arg1(op)) &&
        (!f64p(xa_air_v_op_arg1(op)))) {
        cons(sym("imm"), tail(xa_be_leaf_iv_word(xa_air_v_op_arg1(op))))
    } else if (pairp(xloc) &&
        al_truthy(&(xa_be_x64_leaf_in_p(head(xloc), vec![sym("gpr"), sym("mem")]))) &&
        numberp(tail(xloc))) {
        cons(head(xloc), tail(xloc))
    } else if (pairp(xloc) &&
        al_eq(head(xloc), sym("mem-sp")) &&
        pairp(tail(xloc)) &&
        numberp(head(tail(xloc)))) {
        cons(sym("mem"), head(tail(xloc)))
    } else {
        vec![sym("unk")]
    }
}

/// x86-64 selector hook: tag the division just emitted for AIR operands op-a (dividend) and op-b (divisor).
pub fn xa_be_x64_leaf_tag_div(data_map: Val, d0: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, st0: Val, st1: Val) -> Val {
    if xa_be_leaf_ctx_of(data_map).is_none() {
        st1
    } else {
        xa_be_leaf_tag_div(data_map, vec![65, 66, 238], d0, xa_be_leaf_op_tag_loc(op_a, if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
        } else {
            None
        }), xa_be_leaf_op_tag_loc(op_b, if al_eq(xa_air_v_op_tag(op_b), sym("var")) {
            xa_be_x64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
        } else {
            None
        }), st0, st1)
    }
}

/// AArch64 selector hook: tag the division just emitted for AIR operands op-a (dividend) and op-b (divisor).
pub fn xa_be_a64_leaf_tag_div(data_map: Val, d0: Val, op_a: Val, op_b: Val, loc_map: Val, vmap: Val, fr: Val, st0: Val, st1: Val) -> Val {
    if xa_be_leaf_ctx_of(data_map).is_none() {
        st1
    } else {
        xa_be_leaf_tag_div(data_map, vec![sym("sdiv"), sym("udiv"), sym("udiv32")], d0, xa_be_leaf_op_tag_loc(op_a, if al_eq(xa_air_v_op_tag(op_a), sym("var")) {
            xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_a), loc_map, vmap, fr)
        } else {
            None
        }), xa_be_leaf_op_tag_loc(op_b, if al_eq(xa_air_v_op_tag(op_b), sym("var")) {
            xa_be_a64_vreg_loc(xa_air_v_op_arg1(op_b), loc_map, vmap, fr)
        } else {
            None
        }), st0, st1)
    }
}

/// True when x is a division identity tag `(xa-div name aloc bloc)`.
pub fn xa_be_leaf_div_tag_p(x: Val) -> Val {
    (
        pairp(x) &&
        (
            al_eq(head(x), sym("xa-div")) &&
            ((xa_list_len(x) == 4) && (stringp(nth(1, x)) && (pairp(nth(2, x)) && pairp(nth(3, x)))))
        )
    )
}

/// Rebuilt AArch64 3-register instruction new keeping the division identity tag of the instruction old it replaces, so a
/// copy-propagation or move fold carries the identity to the MIR verifier (which re-proves the operand binding).
pub fn xa_be_leaf_keep_div_tag(old: Val, new: Val) -> Val {
    if ((xa_list_len(old) == 5) && al_truthy(&(xa_be_leaf_div_tag_p(nth(4, old))))) {
        xa_append_fast(new, vec![nth(4, old)])
    } else {
        new
    }
}

/// MIR list xs with every division identity tag removed (the instruction's last element), for final encoding.
pub fn xa_be_leaf_strip_div_tags(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (pairp(head(xs)) && al_truthy(&(xa_be_leaf_div_tag_p(xa_be_leaf_last(head(xs)))))) {
        xa_be_leaf_strip_div_tags(tail(xs), cons(xa_be_leaf_butlast(head(xs)), acc))
    } else {
        xa_be_leaf_strip_div_tags(tail(xs), cons(head(xs), acc))
    }
}

pub fn xa_be_leaf_last(xs: Val) -> Val {
    if tail(xs).is_none() {
        head(xs)
    } else {
        xa_be_leaf_last(tail(xs))
    }
}

pub fn xa_be_leaf_butlast(xs: Val) -> Val {
    reverse(tail(reverse(xs)))
}

/// Build a descriptor (see the file header).
pub fn xa_be_leaf_mk_desc(isa: Val, abi: Val, framed_p: Val, raw_p: Val, cs: Val, n: Val, saves: Val) -> Val {
    vec![sym("leaf-frame"), isa, abi, framed_p, raw_p, cs, n, saves]
}

/// Descriptor accessors.
pub fn xa_be_leaf_desc_isa(d: Val) -> Val {
    d[1]
}

pub fn xa_be_leaf_desc_abi(d: Val) -> Val {
    d[2]
}

pub fn xa_be_leaf_desc_framed_p(d: Val) -> Val {
    d[3]
}

pub fn xa_be_leaf_desc_raw_p(d: Val) -> Val {
    d[4]
}

pub fn xa_be_leaf_desc_cs(d: Val) -> Val {
    d[5]
}

pub fn xa_be_leaf_desc_n(d: Val) -> Val {
    d[6]
}

pub fn xa_be_leaf_desc_saves(d: Val) -> Val {
    d[7]
}

/// The frameless Tier-1 descriptor (no frame, packed entry).
pub fn xa_be_leaf_frameless_desc(isa: Val, abi: Val) -> Val {
    xa_be_leaf_mk_desc(isa, abi, None, None, None, 0, None)
}

/// Round n up to a multiple of 16.
pub fn xa_be_leaf_align16(n: Val) -> Val {
    (al_wrap((n + 15)) & -16)
}

/// Raw-argument save slots `(kind reg off)` for the argument registers `args` (`(kind . reg)` in ABI order), the
/// first at offset `top - 8` and each next 8 bytes lower.
pub fn xa_be_leaf_save_slots(args: Val, top: Val, acc: Val) -> Val {
    if args.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_save_slots(tail(args), al_wrap((top - 8)), cons(vec![head(head(args)), tail(head(args)), al_wrap((top - 8))], acc))
    }
}

/// Extract the Wave 4A-3 `"leaf-c-abi"` plan `#(leaf-c-abi cls-list tags td)` from data-map, or nil.
pub fn xa_be_leaf_c_abi_plan(data_map: Val) -> Val {
    let c = xa_be_leaf_ctx_of(data_map);
    let p = (if c.is_none() { None } else { c[3] });
    if (vecp(p) && (p.len() == 4) && al_eq(p[0], sym("leaf-c-abi"))) {
        p
    } else {
        None
    }
}

/// True when any entry `(idx class slot sz)` of `cls-list` is passed on the caller stack (`"stack"`).
pub fn xa_be_leaf_cls_has_stack_p(cls_list: Val) -> Val {
    if cls_list.is_none() {
        None
    } else if (nth(1, head(cls_list)) == "stack") {
        true
    } else {
        xa_be_leaf_cls_has_stack_p(tail(cls_list))
    }
}

/// Count `(ngpr . nfpr)` register-passed arguments in `cls-list` (never counts `"stack"` entries).
pub fn xa_be_leaf_cls_reg_counts(cls_list: Val, ng: Val, nf: Val) -> Val {
    if cls_list.is_none() {
        cons(ng, nf)
    } else {
        let cls = nth(1, head(cls_list));
        xa_be_leaf_cls_reg_counts(tail(cls_list), (if (cls == "gpr") { al_wrap((ng + 1)) } else { ng }), (if (cls == "fpr") { al_wrap((nf + 1)) } else { nf }))
    }
}

/// x86-64 descriptor with explicit `force-frame-p` (mandatory for Wave 4A-3 stack-arg leaves): pushes `cs` after
/// `push rbp`, then `sub rsp, n` holding the raw-argument slots right below the pushed registers and the `spill`
/// bytes of private RA spill slots below them, with `(8 + 8k + n) % 16 == 8` so the body runs with `rsp % 16 == 0`.
pub fn xa_be_x64_leaf_mk_desc_ex(abi: Val, cs: Val, raw_p: Val, args: Val, spill: Val, force_frame_p: Val) -> Val {
    let k = xa_list_len(cs);
    let saves = if al_truthy(&(raw_p)) {
        xa_be_leaf_save_slots(args, al_wrap((0 - al_wrap((8 * k)))), None)
    } else {
        None
    };
    let base = al_wrap((spill + al_wrap((8 * xa_list_len(saves)))));
    let pad = (al_wrap((16 - (al_wrap((al_wrap((8 * k)) + base)) & 15))) & 15);
    xa_be_leaf_mk_desc("x86-64", abi, if al_truthy(&(raw_p)) {
        raw_p
    } else {
        (if pairp(cs) { true } else { (if (spill > 0) { true } else { force_frame_p }) })
    }, raw_p, cs, al_wrap((base + pad)), saves)
}

/// AArch64 descriptor with explicit `spill` and `force-frame-p`: `n` (16-aligned) holds the `<cs>` pair slots at
/// `[x29, #-16]`, ..., the raw-argument slots right below them, and the `spill` bytes of private RA spill slots below.
pub fn xa_be_a64_leaf_mk_desc_ex(cs: Val, raw_p: Val, args: Val, spill: Val, force_frame_p: Val) -> Val {
    let cs_bytes = al_wrap((16 * (al_wrap((xa_list_len(cs) + 1)) >> 1)));
    let saves = if al_truthy(&(raw_p)) {
        xa_be_leaf_save_slots(args, al_wrap((0 - cs_bytes)), None)
    } else {
        None
    };
    let n = xa_be_leaf_align16(al_wrap((cs_bytes + al_wrap((al_wrap((8 * xa_list_len(saves))) + spill)))));
    xa_be_leaf_mk_desc("aarch64", "aapcs64", if al_truthy(&(raw_p)) {
        raw_p
    } else {
        (if pairp(cs) { true } else { (if (spill > 0) { true } else { force_frame_p }) })
    }, raw_p, cs, n, saves)
}

/// True when register r appears at most once in xs.
pub fn xa_be_leaf_uniq_p(xs: Val, seen: Val) -> Val {
    if xs.is_none() {
        true
    } else if seen.contains_key(head(xs)) {
        None
    } else {
        xa_be_leaf_uniq_p(tail(xs), map_put(seen, head(xs), true))
    }
}

/// True when every save slot of `saves` is 8-byte aligned, inside `[lo, hi)`, and pairwise disjoint (distinct
/// offsets of 8-byte slots), and names each `(kind . reg)` once.
pub fn xa_be_leaf_saves_ok_p(saves: Val, lo: Val, hi: Val, offs: Val, regs: Val) -> Val {
    if saves.is_none() {
        true
    } else {
        let s = head(saves);
        let off = nth(2, s);
        let key = concat((nth(0, s)).to_string(), ":", (nth(1, s)).to_string());
        if numberp(off) {
            if ((off & 7) == 0) {
                if (off >= lo) {
                    if (al_wrap((off + 8)) <= hi) {
                        if (!offs.contains_key(off)) {
                            if (!regs.contains_key(key)) {
                                if (al_eq(nth(0, s), sym("g")) || al_eq(nth(0, s), sym("f"))) {
                                    xa_be_leaf_saves_ok_p(tail(saves), lo, hi, map_put(offs, off, true), map_put(regs, key, true))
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
    }
}

/// Allowed callee-saved GPRs of a framed leaf: SysV rbx/r12..r15, Win64 also rdi/rsi, AArch64 x19..x27 ONLY.
pub fn xa_be_leaf_cs_allowed(isa: Val, abi: Val) -> Val {
    if (isa == "aarch64") {
        vec![19, 20, 21, 22, 23, 24, 25, 26, 27]
    } else if (abi == "win64") {
        vec![3, 6, 7, 12, 13, 14, 15]
    } else {
        vec![3, 12, 13, 14, 15]
    }
}

/// True when every element of xs is in ys.
pub fn xa_be_leaf_subset_p(xs: Val, ys: Val) -> Val {
    if xs.is_none() {
        true
    } else if al_truthy(&(xa_be_x64_leaf_in_p(head(xs), ys))) {
        xa_be_leaf_subset_p(tail(xs), ys)
    } else {
        None
    }
}

/// Check a descriptor (Section 3.6): allowed unique callee-saved set, `n` within 4096 B (Win64 Tier 2 within
/// 1024 B, its live-qualified cap, swept natively up to N = 1016 B; Section 7.7), ISA alignment (x86-64 `(8k + n) % 16 == 0`; AArch64 `n % 16 == 0`), save slots disjoint and inside the
/// private allocation below the callee-saved area, a frameless descriptor carrying nothing.
pub fn xa_be_leaf_desc_ok_p(d: Val, tier: Val) -> Val {
    let isa = xa_be_leaf_desc_isa(d);
    let abi = xa_be_leaf_desc_abi(d);
    let cs = xa_be_leaf_desc_cs(d);
    let n = xa_be_leaf_desc_n(d);
    let k = xa_list_len(cs);
    let cs_bytes = (if (isa == "aarch64") { al_wrap((16 * (al_wrap((k + 1)) >> 1))) } else { al_wrap((8 * k)) });
    if (!(vecp(d) && al_eq(d[0], sym("leaf-frame")) && numberp(n) && (n >= 0))) {
        None
    } else if (!al_truthy(&(xa_be_leaf_desc_framed_p(d)))) {
        (
            cs.is_none() &&
            ((n == 0) && (xa_be_leaf_desc_saves(d).is_none() && (!al_truthy(&(xa_be_leaf_desc_raw_p(d))))))
        )
    } else {
        if al_truthy(&(xa_be_leaf_subset_p(cs, xa_be_leaf_cs_allowed(isa, abi)))) {
            if al_truthy(&(xa_be_leaf_uniq_p(cs, HashMap::new()))) {
                if (n <= (if ((abi == "win64") && (tier == 2)) { 1024 } else { 4096 })) {
                    if al_truthy(&(if (isa == "aarch64") {
                            ((n & 15) == 0)
                        } else {
                            ((al_wrap((al_wrap((8 * k)) + n)) & 15) == 0)
                        })) {
                        if al_truthy(&((if (isa == "aarch64") { (n >= cs_bytes) } else { true }))) {
                            if al_truthy(&(al_or(xa_be_leaf_desc_raw_p(d), || xa_be_leaf_desc_saves(d).is_none()))) {
                                xa_be_leaf_saves_ok_p(xa_be_leaf_desc_saves(d), (if (isa == "aarch64") { al_wrap((0 - n)) } else { al_wrap((0 - al_wrap((cs_bytes + n)))) }), al_wrap((0 - cs_bytes)), HashMap::new(), HashMap::new())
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
    }
}

/// Raw-argument registers `(kind . reg)` of params on x86-64 in ABI order: SysV GPRs rdi..r9 and xmm0..7; Win64
/// positional slots rcx/rdx/r8/r9 or xmm<pos>.
pub fn xa_be_x64_leaf_arg_regs(params: Val, win64_p: Val, pos: Val, gi: Val, fi: Val, acc: Val) -> Val {
    if params.is_none() {
        reverse(acc)
    } else {
        let f64_p = (xa_be_x64_param_fty(head(params)) == "f64");
        xa_be_x64_leaf_arg_regs(tail(params), win64_p, al_wrap((pos + 1)), (if al_truthy(&(f64_p)) { gi } else { al_wrap((gi + 1)) }), (if al_truthy(&(f64_p)) { al_wrap((fi + 1)) } else { fi }), cons(
            (if (al_truthy(&(f64_p)) && al_truthy(&(win64_p))) { cons(sym("f"), pos) } else { (if al_truthy(&(f64_p)) { cons(sym("f"), fi) } else { (if al_truthy(&(win64_p)) { cons(sym("g"), nth(pos, vec![1, 2, 8, 9])) } else { cons(sym("g"), nth(gi, vec![7, 6, 2, 1, 8, 9])) }) }) }),
            acc
        ))
    }
}

/// Store (`store-p`) or reload every raw-argument slot of saves (base rbp): `mov [rbp+off], r` / `movsd [rbp+off], x`.
pub fn xa_be_x64_leaf_slot_moves(saves: Val, store_p: Val, acc: Val) -> Val {
    if saves.is_none() {
        reverse(acc)
    } else {
        let s = head(saves);
        let g_p = al_eq(nth(0, s), sym("g"));
        let r = nth(1, s);
        let off = nth(2, s);
        xa_be_x64_leaf_slot_moves(tail(saves), store_p, cons(
            (if (al_truthy(&(store_p)) && al_truthy(&(g_p))) { vec![3, 5, off, r] } else { (if al_truthy(&(store_p)) { vec![96, 5, off, r] } else { (if al_truthy(&(g_p)) { vec![2, r, 5, off] } else { vec![95, r, 5, off] }) }) }),
            acc
        ))
    }
}

/// Framed prologue: `push rbp; mov rbp, rsp; push <cs_1..k>; [sub rsp, n]` then the Tier-2 raw-argument saves.
pub fn xa_be_x64_leaf_prologue(d: Val) -> Val {
    xa_append_fast(
        xa_append_fast(
            vec![vec![18, 5], vec![1, 5, 4]],
            xa_be_x64_leaf_push_list(xa_be_leaf_desc_cs(d), None)
        ),
        xa_append_fast(
            (if (xa_be_leaf_desc_n(d) > 0) { vec![vec![12, 4, xa_be_leaf_desc_n(d)]] } else { None }),
            if al_truthy(&(xa_be_leaf_desc_raw_p(d))) {
                xa_be_x64_leaf_slot_moves(xa_be_leaf_desc_saves(d), true, None)
            } else {
                None
            }
        )
    )
}

/// `push r` for each register of cs, in order.
pub fn xa_be_x64_leaf_push_list(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        reverse(acc)
    } else {
        xa_be_x64_leaf_push_list(tail(cs), cons(vec![18, head(cs)], acc))
    }
}

/// Framed epilogue ending in `tail`: `[add rsp, n;] pop <cs_k..1>; pop rbp; tail`, with nothing after the last pop.
pub fn xa_be_x64_leaf_epilogue(d: Val, tail_2: Val) -> Val {
    xa_append_fast(
        (if (xa_be_leaf_desc_n(d) > 0) { vec![vec![11, 4, xa_be_leaf_desc_n(d)]] } else { None }),
        xa_append_fast(xa_be_x64_leaf_pop_rev(xa_be_leaf_desc_cs(d), None), vec![vec![19, 5], tail_2])
    )
}

/// `pop r` for each register of cs, in reverse push order (the last pushed register is popped first).
pub fn xa_be_x64_leaf_pop_rev(cs: Val, acc: Val) -> Val {
    if cs.is_none() {
        acc
    } else {
        xa_be_x64_leaf_pop_rev(tail(cs), cons(vec![19, head(cs)], acc))
    }
}

/// The Tier-2 bailout stub: restore every raw argument, tear the frame down, and `jmp xa_lf_slow_<c-sym>`.
pub fn xa_be_x64_leaf_bail_stub(d: Val, c_sym: Val) -> Val {
    cons(
        vec![0, xa_be_leaf_bail_lbl(c_sym)],
        xa_append_fast(
            xa_be_x64_leaf_slot_moves(xa_be_leaf_desc_saves(d), None, None),
            xa_be_x64_leaf_epilogue(d, vec![7, xa_be_leaf_slow_lbl(c_sym)])
        )
    )
}

/// Replace every `ret` of the swept clone body with the framed epilogue (frameless bodies are returned unchanged).
pub fn xa_be_x64_leaf_frame_rets(body: Val, d: Val, acc: Val) -> Val {
    if body.is_none() {
        reverse(acc)
    } else if (al_truthy(&(xa_be_leaf_desc_framed_p(d))) && (head(body) == vec![21])) {
        xa_be_x64_leaf_frame_rets(tail(body), d, xa_rev_prepend(xa_be_x64_leaf_epilogue(d, vec![21]), acc))
    } else {
        xa_be_x64_leaf_frame_rets(tail(body), d, cons(head(body), acc))
    }
}

/// The complete `xa_lf_fast_<c-sym>` body: label, prologue (framed), the raw-entry packing `pack` (Tier-2 raw
/// convention), the clone with framed returns, and the bailout stub for Tier 2 only.
pub fn xa_be_x64_leaf_fast_body(c_sym: Val, body: Val, d: Val, tier: Val, pack: Val) -> Val {
    cons(
        vec![0, xa_be_leaf_fast_lbl(c_sym)],
        xa_append_fast(
            (if al_truthy(&(xa_be_leaf_desc_framed_p(d))) { xa_be_x64_leaf_prologue(d) } else { None }),
            xa_append_fast(
                pack,
                xa_append_fast(
                    xa_be_x64_leaf_frame_rets(body, d, None),
                    (if (tier == 2) { xa_be_x64_leaf_bail_stub(d, c_sym) } else { None })
                )
            )
        )
    )
}

/// GPR mask a leaf may touch: SysV rax/rcx/rdx/rsi/rdi/r8..r11, Win64 rax/rcx/rdx/r8..r11, plus the allowed
/// callee-saved set when cs-p (a framed leaf saves exactly the ones it uses).
pub fn xa_be_x64_leaf_rmask(win64_p: Val, cs_p: Val) -> Val {
    ((if al_truthy(&(win64_p)) { 3847 } else { 4039 }) | (if al_truthy(&(cs_p)) { (if al_truthy(&(win64_p)) { 61640 } else { 61448 }) } else { 0 }))
}

/// Bit of GPR r when allowed by rmask, else -1.
pub fn xa_be_x64_leaf_rbit(r: Val, rmask: Val) -> Val {
    if (numberp(r) && (r >= 0) && (r <= 15) && (!((rmask & al_wrap((1 << (r & 63)))) == 0))) {
        al_wrap((1 << (r & 63)))
    } else {
        -1
    }
}

/// OR of the bits of the GPR operands of ins at positions ps (all allowed), or -1.
pub fn xa_be_x64_leaf_rbits(ins: Val, ps: Val, rmask: Val, acc: Val) -> Val {
    if ps.is_none() {
        acc
    } else {
        let b = xa_be_x64_leaf_rbit(nth(head(ps), ins), rmask);
        if (b < 0) {
            -1
        } else {
            xa_be_x64_leaf_rbits(ins, tail(ps), rmask, (acc | b))
        }
    }
}

/// True when every XMM operand of ins at positions ps passes `xa-be-x64-leaf-xmm-ok-p` (xmm0..5 only on Win64).
pub fn xa_be_x64_leaf_xmms_ok_p(ins: Val, ps: Val, win64_p: Val) -> Val {
    if ps.is_none() {
        true
    } else {
        if al_truthy(&(xa_be_x64_leaf_xmm_ok_p(nth(head(ps), ins), win64_p))) {
            xa_be_x64_leaf_xmms_ok_p(ins, tail(ps), win64_p)
        } else {
            None
        }
    }
}

/// True when x is an int32 displacement or immediate.
pub fn xa_be_x64_leaf_i32_p(x: Val) -> Val {
    (numberp(x) && ((!f64p(x)) && ((x >= -2147483648) && (x <= 2147483647))))
}

/// Displacement of an indexed SIB form (optional 5th field, default 0).
pub fn xa_be_x64_leaf_idx_disp(ins: Val) -> Val {
    if (xa_list_len(ins) > 4) {
        nth(4, ins)
    } else {
        0
    }
}

/// True when r may be a SIB index (never rsp = 4; r12 = 12 is valid with REX.X = 1 per Intel SDM Vol 2 Table 2-3).
pub fn xa_be_x64_leaf_idx_ok_p(r: Val) -> Val {
    (numberp(r) && (!(r == 4)))
}

/// Audited x86-64 leaf MIR allowlist (Section 3.3): return the mask of GPRs ins names, or -1 to fail closed.
/// Extract optional verified read-only LUT label set from x86-64 mode `mo`, or nil.
pub fn xa_be_x64_leaf_mo_ro(mo: Val) -> Val {
    if (vecp(mo) && (mo.len() > 4) && mapp(mo[4])) {
        mo[4]
    } else {
        None
    }
}

/// Mode predicates for structured leaf memory mode `mm`:
/// `nil` (no non-spill memory), `'ro` (read-only LUT loads only), `('alloca . al-sz)` (stack scratch + optional LUT,
/// no foreign memory), `t` (FFI foreign memory, no LUT/alloca), `'ffi-ro` (FFI foreign memory + read-only LUT),
/// or `('ffi . al-sz)` (FFI foreign memory + stack scratch + optional LUT).
pub fn xa_be_leaf_mm_ffi_p(mm: Val) -> Val {
    (al_eq(mm, true) || (al_eq(mm, sym("ffi-ro")) || (pairp(mm) && al_eq(head(mm), sym("ffi")))))
}

pub fn xa_be_leaf_mm_al_sz(mm: Val) -> Val {
    if pairp(mm) {
        tail(mm)
    } else {
        0
    }
}

pub fn xa_be_leaf_mm_ro_only_p(mm: Val) -> Val {
    al_eq(mm, sym("ro"))
}

/// Register-only integer and scalar SSE2 forms over the allowed GPRs and XMMs; with mem-p the base+disp, indexed SIB
/// and scalar SSE loads/stores of the catalogue (int32 displacements, index never rsp (r12 allowed via
/// REX.X=1), no gs:/fs:, no RIP-relative write); multiply / divide forms (`cqo`, `mul`, `imul`, `div`, `idiv`; never
/// `div r32` 238); branches only to clone labels (keys of lm, the bailout label included).
pub fn xa_be_x64_leaf_mir_regs(ins: Val, lm: Val, rmask: Val, win64_p: Val, mo: Val) -> Val {
    let op = (if pairp(ins) { head(ins) } else { None });
    let mem_p = (if vecp(mo) { mo[0] } else { mo });
    if (!numberp(op)) {
        -1
    } else if al_truthy(&(xa_be_x64_leaf_spill_p(ins, mo))) {
        if ((op == 2) || (op == 3)) {
            xa_be_x64_leaf_rbits(ins, (if (op == 2) { vec![1] } else { vec![3] }), rmask, 0)
        } else if (op == 142) {
            if numberp(nth(3, ins)) {
                0
            } else {
                -1
            }
        } else if al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, (if (op == 95) { vec![1] } else { vec![3] }), win64_p))) {
            0
        } else {
            -1
        }
    } else if al_truthy(&(xa_be_x64_leaf_stk_p(ins, mo, win64_p))) {
        if ((op == 2) || (op == 38) || (op == 135)) {
            xa_be_x64_leaf_rbits(ins, vec![1], rmask, 0)
        } else if al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, vec![1], win64_p))) {
            0
        } else {
            -1
        }
    } else {
        match op {
            0 | 21 | 51 | 191 | 267 | 52 => {
                0
            }
            5 | 6 => {
                if (stringp(nth(1, ins)) && lm.contains_key(nth(2, ins))) {
                    0
                } else {
                    -1
                }
            }
            7 | 8 => {
                if lm.contains_key(nth(1, ins)) {
                    0
                } else {
                    -1
                }
            }
            14 => {
                if (al_truthy(&(xa_be_x64_leaf_i32_p(nth(3, ins)))) &&
                    ((vecp(mo) &&
                            (xa_be_leaf_mm_al_sz(mem_p) > 0) &&
                            (nth(2, ins) == 5) &&
                            numberp(nth(3, ins)) &&
                            (nth(3, ins) < 0) &&
                            ((nth(3, ins) & 7) == 0) &&
                            (nth(3, ins) >= mo[1]) &&
                            (al_wrap((nth(3, ins) + 8)) <= mo[2])) ||
                        (!(nth(2, ins) == 5)))) {
                    xa_be_x64_leaf_rbits(ins, (if (nth(2, ins) == 5) { vec![1] } else { vec![1, 2] }), rmask, 0)
                } else {
                    -1
                }
            }
            15 => {
                let ro = xa_be_x64_leaf_mo_ro(mo);
                if (al_truthy(&(ro)) && ro.contains_key(nth(2, ins))) {
                    xa_be_x64_leaf_rbits(ins, vec![1], rmask, 0)
                } else {
                    -1
                }
            }
            1 | 22 | 23 | 24 | 25 | 26 | 27 | 28 | 29 | 30 | 37 | 56 | 69 | 77 | 78 | 189 | 139 | 163 | 263 => {
                xa_be_x64_leaf_rbits(ins, vec![1, 2], rmask, 0)
            }
            4 | 10 | 11 | 12 | 13 | 31 | 32 | 33 | 34 | 35 | 36 | 61 | 62 | 137 | 183 | 138 | 207 | 141 | 266 => {
                xa_be_x64_leaf_rbits(ins, vec![1], rmask, 0)
            }
            57 | 58 | 67 | 63 | 64 | 65 | 66 => {
                xa_be_x64_leaf_rbits(ins, vec![1], rmask, 7)
            }
            148 => {
                xa_be_x64_leaf_rbits(ins, vec![1, 2, 3], rmask, 0)
            }
            76 => {
                xa_be_x64_leaf_rbits(ins, vec![2, 3], rmask, 0)
            }
            140 => {
                xa_be_x64_leaf_rbits(ins, vec![2], rmask, 0)
            }
            145 => {
                if ((nth(1, ins) == 8) || (nth(1, ins) == 16) || (nth(1, ins) == 32)) {
                    xa_be_x64_leaf_rbits(ins, vec![2, 3], rmask, 0)
                } else {
                    -1
                }
            }
            16 => {
                if (nth(2, ins) == "rt_val_t") {
                    xa_be_x64_leaf_rbits(ins, vec![1], rmask, 0)
                } else {
                    -1
                }
            }
            79 | 92 => {
                if al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, vec![1], win64_p))) {
                    xa_be_x64_leaf_rbits(ins, vec![2], rmask, 0)
                } else {
                    -1
                }
            }
            80 => {
                if al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, vec![2], win64_p))) {
                    xa_be_x64_leaf_rbits(ins, vec![1], rmask, 0)
                } else {
                    -1
                }
            }
            83 | 86 | 87 | 88 | 89 | 90 | 91 | 94 | 152 | 168 | 184 | 185 | 195 | 116 | 117 => {
                if al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, vec![1, 2], win64_p))) {
                    0
                } else {
                    -1
                }
            }
            _ => {
                if al_truthy(&(mem_p)) {
                    xa_be_x64_leaf_mir_mem_regs(ins, op, rmask, win64_p, mem_p)
                } else {
                    -1
                }
            }
        }
    }
}

/// True when ins is a private RA spill or reload in the clone's own frame: `mov r, [rbp+off]` (2), `mov [rbp+off], r`
/// (3), `mov qword [rbp+off], imm32` (142), `movsd x, [rbp+off]` (95) or `movsd [rbp+off], x` (96) with off an 8-aligned
/// negative slot of the RA spill range `[lo, hi)` carried by mode mo `#(mem-p lo hi [stk-desc])`.
pub fn xa_be_x64_leaf_spill_p(ins: Val, mo: Val) -> Val {
    if vecp(mo) {
        if pairp(ins) {
            {
                let op = head(ins);
                let base = (if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![2, 95]))) { nth(2, ins) } else { (if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![3, 96, 142]))) { nth(1, ins) } else { -1 }) });
                let off = (if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![2, 95]))) { nth(3, ins) } else { (if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![3, 96, 142]))) { nth(2, ins) } else { None }) });
                (
                    (base == 5) &&
                    (
                        numberp(off) &&
                        ((off < 0) && (((off & 7) == 0) && ((off >= mo[1]) && (al_wrap((off + 8)) <= mo[2]))))
                    )
                )
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// True when ins is a read-only Wave 4A-3 caller-stack load `[rbp + 16 + slot]` matching an entry of `stk-desc`
/// carried in slot 3 of mode mo (never a store; pair adjacency and exact home/bounds are checked by
/// `xa-be-leaf-prefix-ok-ex-p`).
pub fn xa_be_x64_leaf_stk_p(ins: Val, mo: Val, win64_p: Val) -> Val {
    if vecp(mo) {
        if (mo.len() > 3) {
            if pairp(mo[3]) {
                if pairp(ins) {
                    {
                        let op = head(ins);
                        let base = (if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![2, 38, 95, 135]))) { nth(2, ins) } else { -1 });
                        let disp = (if (base == 5) { nth(3, ins) } else { -1 });
                        let e = (if (numberp(disp) && (disp >= 16)) { xa_be_leaf_stk_entry(mo[3], disp) } else { None });
                        if (!e.is_none()) {
                            if (!(al_eq(nth(3, e), sym("dead")))) {
                                {
                                    let tag = nth(1, e);
                                    let home = nth(3, e);
                                    if (tag == "raw-f64") {
                                        if (pairp(home) && al_eq(head(home), sym("mem"))) {
                                            ((op == 2) && (nth(1, ins) == 11))
                                        } else {
                                            (if (op == 95) { xa_be_x64_leaf_xmm_ok_p(nth(1, ins), win64_p) } else { None })
                                        }
                                    } else if ((tag == "raw-i32") || (tag == "raw-u32")) {
                                        (op == 135)
                                    } else if (tag == "raw-bool") {
                                        (op == 38)
                                    } else {
                                        (op == 2)
                                    }
                                }
                            } else {
                                None
                            }
                        } else {
                            None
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
    } else {
        None
    }
}

/// Non-spill memory half of `xa-be-x64-leaf-mir-regs` (Section 3.3 MIR catalogue; `'ro` rejects all stores).
pub fn xa_be_x64_leaf_mir_mem_regs(ins: Val, op: Val, rmask: Val, win64_p: Val, mem_p: Val) -> Val {
    let ro_only = xa_be_leaf_mm_ro_only_p(mem_p);
    match op {
        2 | 38 | 135 | 143 | 245 | 261 => {
            if al_truthy(&(xa_be_x64_leaf_i32_p(nth(3, ins)))) {
                xa_be_x64_leaf_rbits(ins, vec![1, 2], rmask, 0)
            } else {
                -1
            }
        }
        3 | 39 | 136 | 144 => {
            if ((!al_truthy(&(ro_only))) && al_truthy(&(xa_be_x64_leaf_i32_p(nth(2, ins))))) {
                xa_be_x64_leaf_rbits(ins, vec![1, 3], rmask, 0)
            } else {
                -1
            }
        }
        142 => {
            if ((!al_truthy(&(ro_only))) &&
                al_truthy(&(xa_be_x64_leaf_i32_p(nth(2, ins)))) &&
                al_truthy(&(xa_be_x64_leaf_i32_p(nth(3, ins))))) {
                xa_be_x64_leaf_rbits(ins, vec![1], rmask, 0)
            } else {
                -1
            }
        }
        40 | 42 | 44 | 120 | 187 | 246 | 247 => {
            if (al_truthy(&(xa_be_x64_leaf_idx_ok_p(nth(3, ins)))) &&
                al_truthy(&(xa_be_x64_leaf_i32_p(xa_be_x64_leaf_idx_disp(ins))))) {
                xa_be_x64_leaf_rbits(ins, vec![1, 2, 3], rmask, 0)
            } else {
                -1
            }
        }
        41 | 43 | 45 | 188 | 248 => {
            if ((!al_truthy(&(ro_only))) &&
                al_truthy(&(xa_be_x64_leaf_idx_ok_p(nth(2, ins)))) &&
                al_truthy(&(xa_be_x64_leaf_i32_p(xa_be_x64_leaf_idx_disp(ins))))) {
                xa_be_x64_leaf_rbits(ins, vec![1, 2, 3], rmask, 0)
            } else {
                -1
            }
        }
        95 | 114 => {
            if (al_truthy(&(xa_be_x64_leaf_i32_p(nth(3, ins)))) &&
                al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, vec![1], win64_p)))) {
                xa_be_x64_leaf_rbits(ins, vec![2], rmask, 0)
            } else {
                -1
            }
        }
        96 | 115 => {
            if ((!al_truthy(&(ro_only))) &&
                al_truthy(&(xa_be_x64_leaf_i32_p(nth(2, ins)))) &&
                al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, vec![3], win64_p)))) {
                xa_be_x64_leaf_rbits(ins, vec![1], rmask, 0)
            } else {
                -1
            }
        }
        196 | 197 => {
            if (al_truthy(&(xa_be_x64_leaf_idx_ok_p(nth(3, ins)))) &&
                al_truthy(&(xa_be_x64_leaf_i32_p(nth(4, ins)))) &&
                numberp(nth(5, ins)) &&
                (nth(5, ins) >= 0) &&
                (nth(5, ins) <= 3) &&
                al_truthy(&(xa_be_x64_leaf_xmms_ok_p(ins, vec![1], win64_p)))) {
                xa_be_x64_leaf_rbits(ins, vec![2, 3], rmask, 0)
            } else {
                -1
            }
        }
        _ => {
            -1
        }
    }
}

/// Scan one block up to its first ret/jmp: `(successors . falls-through-p)`, 'fail on a branch outside lm. A branch
/// to the bailout label `bail` is an exit (the stub is appended later, only for Tier 2).
pub fn xa_be_x64_leaf_u_succs(xs: Val, lm: Val, bail: Val, acc: Val) -> Val {
    if xs.is_none() {
        cons(acc, true)
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { None });
        if (op == 21) {
            cons(acc, None)
        } else if ((op == 7) || (op == 8)) {
            if al_truthy(&(xa_be_leaf_bail_any_p(nth(1, ins), bail))) {
                cons(acc, None)
            } else if lm.contains_key(nth(1, ins)) {
                cons(cons(nth(1, ins), acc), None)
            } else {
                sym("fail")
            }
        } else if ((op == 5) || (op == 6)) {
            if al_truthy(&(xa_be_leaf_bail_any_p(nth(2, ins), bail))) {
                xa_be_x64_leaf_u_succs(tail(xs), lm, bail, acc)
            } else if lm.contains_key(nth(2, ins)) {
                xa_be_x64_leaf_u_succs(tail(xs), lm, bail, cons(nth(2, ins), acc))
            } else {
                sym("fail")
            }
        } else {
            xa_be_x64_leaf_u_succs(tail(xs), lm, bail, acc)
        }
    }
}

/// Unreachable-MIR sweep: mark every block reachable from wl (branches and fallthrough; bailout jumps are exits);
/// 'fail when a reachable block falls off the end or branches outside the clone.
pub fn xa_be_x64_leaf_u_reach(wl: Val, bm: Val, nxt: Val, lm: Val, bail: Val, seen: Val) -> Val {
    if wl.is_none() {
        seen
    } else if al_truthy(&(seen.get(head(wl)))) {
        xa_be_x64_leaf_u_reach(tail(wl), bm, nxt, lm, bail, seen)
    } else if (!bm.contains_key(head(wl))) {
        sym("fail")
    } else {
        let sr = xa_be_x64_leaf_u_succs(bm.get(head(wl)), lm, bail, None);
        if al_eq(sr, sym("fail")) {
            sym("fail")
        } else if (al_truthy(&(tail(sr))) && (!nxt.contains_key(head(wl)))) {
            sym("fail")
        } else {
            xa_be_x64_leaf_u_reach(xa_rev_prepend(
                head(sr),
                (if al_truthy(&(tail(sr))) { cons(nxt.get(head(wl)), tail(wl)) } else { tail(wl) })
            ), bm, nxt, lm, bail, map_put(seen, head(wl), true))
        }
    }
}

/// Copy one reachable block up to its first ret/jmp (align16 padding kept after it), renaming branch targets through
/// lm (short branches widened), each instruction checked by `xa-be-x64-leaf-mir-regs`. Returns
/// `(rev-acc . used-mask)` or 'fail.
pub fn xa_be_x64_leaf_u_emit_insts(xs: Val, lm: Val, rmask: Val, win64_p: Val, mem_p: Val, dead: Val, acc: Val, used: Val) -> Val {
    if xs.is_none() {
        cons(acc, used)
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { None });
        if al_truthy(&(dead)) {
            xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, true, if ((ins == vec![51]) || (ins == vec![191]) || (ins == vec![267])) {
                cons(ins, acc)
            } else {
                acc
            }, used)
        } else {
            let m = xa_be_x64_leaf_mir_regs(ins, lm, rmask, win64_p, mem_p);
            if (m < 0) {
                sym("fail")
            } else if (op == 21) {
                xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, true, cons(ins, acc), (used | m))
            } else if ((op == 7) || (op == 8)) {
                xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, true, cons(vec![7, lm.get(nth(1, ins))], acc), used)
            } else if ((op == 5) || (op == 6)) {
                xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, None, cons(vec![5, nth(1, ins), lm.get(nth(2, ins))], acc), used)
            } else {
                xa_be_x64_leaf_u_emit_insts(tail(xs), lm, rmask, win64_p, mem_p, None, cons(ins, acc), (used | m))
            }
        }
    }
}

/// Emit the swept blocks in layout order under their clone labels: `(rev-acc . used-mask)` or 'fail.
pub fn xa_be_x64_leaf_u_emit_blks(blks: Val, seen: Val, lm: Val, rmask: Val, win64_p: Val, mem_p: Val, acc: Val, used: Val) -> Val {
    if blks.is_none() {
        cons(acc, used)
    } else if seen.get(head(head(blks))).is_none() {
        xa_be_x64_leaf_u_emit_blks(tail(blks), seen, lm, rmask, win64_p, mem_p, acc, used)
    } else {
        let r = xa_be_x64_leaf_u_emit_insts(tail(head(blks)), lm, rmask, win64_p, mem_p, None, cons(vec![0, lm.get(head(head(blks)))], acc), used);
        if al_eq(r, sym("fail")) {
            sym("fail")
        } else {
            xa_be_x64_leaf_u_emit_blks(tail(blks), seen, lm, rmask, win64_p, mem_p, head(r), tail(r))
        }
    }
}

/// Number of branches to the bailout label left in the swept stream (Tier 2 iff positive).
pub fn xa_be_leaf_bail_refs(xs: Val, bail: Val, n: Val) -> Val {
    if xs.is_none() {
        n
    } else if (pairp(head(xs)) &&
        ((al_truthy(&(xa_be_x64_leaf_in_p(head(head(xs)), vec![5, 6]))) &&
                al_truthy(&(xa_be_leaf_bail_any_p(nth(2, head(xs)), bail)))) ||
            (al_truthy(&(xa_be_x64_leaf_in_p(head(head(xs)), vec![7, 8]))) &&
                al_truthy(&(xa_be_leaf_bail_any_p(nth(1, head(xs)), bail)))))) {
        xa_be_leaf_bail_refs(tail(xs), bail, al_wrap((n + 1)))
    } else {
        xa_be_leaf_bail_refs(tail(xs), bail, n)
    }
}

/// Callee-saved registers (in cs-order) whose bit is set in used.
pub fn xa_be_leaf_used_cs(order: Val, used: Val, acc: Val) -> Val {
    if order.is_none() {
        reverse(acc)
    } else if (!((used & al_wrap((1 << (head(order) & 63)))) == 0)) {
        xa_be_leaf_used_cs(tail(order), used, cons(head(order), acc))
    } else {
        xa_be_leaf_used_cs(tail(order), used, acc)
    }
}

/// Strip the RA-emitted frame of a spilling clone body: `push rbp; mov rbp, rsp; [push imm;] [sub rsp, S]` at entry and
/// `mov rsp, rbp; pop rbp; ret` at every exit (the canonical leaf template replaces both). Returns `#(body h s)` with
/// the RA spill slots in `[-(h + s), -h)` (h = 8 with the header push), `#(xs 0 0)` for a frameless body, or 'fail.
pub fn xa_be_x64_leaf_ra_unframe(xs: Val) -> Val {
    if (!(pairp(xs) && (head(xs) == vec![18, 5]))) {
        vec![xs, 0, 0]
    } else if (!(pairp(tail(xs)) && (nth(1, xs) == vec![1, 5, 4]))) {
        sym("fail")
    } else {
        let r1 = tail(tail(xs));
        let h = (if (pairp(r1) && pairp(head(r1)) && (head(head(r1)) == 20)) { 8 } else { 0 });
        let r2 = (if (h == 8) { tail(r1) } else { r1 });
        let s = if (pairp(r2) &&
                pairp(head(r2)) &&
                (head(head(r2)) == 12) &&
                (nth(1, head(r2)) == 4) &&
                numberp(nth(2, head(r2)))) {
            nth(2, head(r2))
        } else {
            0
        };
        let r3 = (if (s > 0) { tail(r2) } else { r2 });
        if ((!((s & 7) == 0)) || (s > 3840)) {
            sym("fail")
        } else {
            vec![xa_be_x64_leaf_unframe_exits(r3, None), h, s]
        }
    }
}

/// Replace every `mov rsp, rbp; pop rbp; ret` exit with a plain `ret`.
pub fn xa_be_x64_leaf_unframe_exits(xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if ((head(xs) == vec![1, 4, 5]) &&
        pairp(tail(xs)) &&
        (nth(1, xs) == vec![19, 5]) &&
        pairp(tail(tail(xs))) &&
        (nth(2, xs) == vec![21])) {
        xa_be_x64_leaf_unframe_exits(tail(tail(tail(xs))), cons(vec![21], acc))
    } else {
        xa_be_x64_leaf_unframe_exits(tail(xs), cons(head(xs), acc))
    }
}

/// Remap the private negative RA spill slot offsets of a clone body into the descriptor's private spill area: a slot
/// `off < 0` of the RA frame (header h) moves to `off + h - 8k - 8 * nsaves` below the callee-saved pushes and the
/// raw-argument slots. Positive `[rbp + 16 + slot]` caller-stack argument loads are NEVER modified.
pub fn xa_be_x64_leaf_remap_spills(xs: Val, delta: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { None });
        xa_be_x64_leaf_remap_spills(tail(xs), delta, cons(
            (if (al_truthy(&(xa_be_x64_leaf_in_p(op, vec![2, 14, 95]))) &&
                (nth(2, ins) == 5) &&
                numberp(nth(3, ins)) &&
                (nth(3, ins) < 0)) { vec![op, nth(1, ins), 5, al_wrap((nth(3, ins) + delta))] } else { (if (al_truthy(&(xa_be_x64_leaf_in_p(op, vec![3, 96, 142]))) &&
                (nth(1, ins) == 5) &&
                numberp(nth(2, ins)) &&
                (nth(2, ins) < 0)) { vec![op, 5, al_wrap((nth(2, ins) + delta)), nth(3, ins)] } else { ins }) }),
            acc
        ))
    }
}

/// Minimum negative `[rbp + off]` spill offset used in xs (0 if none).
pub fn xa_be_x64_leaf_min_neg_rbp(xs: Val, mn: Val) -> Val {
    if xs.is_none() {
        mn
    } else {
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { None });
        let off = (if (al_truthy(&(xa_be_x64_leaf_in_p(op, vec![2, 14, 95]))) &&
            (nth(2, ins) == 5) &&
            numberp(nth(3, ins)) &&
            (nth(3, ins) < 0)) { nth(3, ins) } else { (if (al_truthy(&(xa_be_x64_leaf_in_p(op, vec![3, 96, 142]))) &&
            (nth(1, ins) == 5) &&
            numberp(nth(2, ins)) &&
            (nth(2, ins) < 0)) { nth(2, ins) } else { 0 }) });
        xa_be_x64_leaf_min_neg_rbp(tail(xs), (if (off < mn) { off } else { mn }))
    }
}

/// True when x86-64 MIR list xs references private slot `[rbp + off]`.
pub fn xa_be_x64_leaf_uses_rbp_off_p(xs: Val, off: Val) -> Val {
    if xs.is_none() {
        None
    } else if al_truthy(&({
        let ins = head(xs);
        let op = (if pairp(ins) { head(ins) } else { None });
        al_or(
            if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![2, 95]))) {
                ((nth(2, ins) == 5) && (nth(3, ins) == off))
            } else {
                None
            },
            || if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![3, 96, 142]))) {
                ((nth(1, ins) == 5) && (nth(2, ins) == off))
            } else {
                None
            }
        )
    })) {
        true
    } else {
        xa_be_x64_leaf_uses_rbp_off_p(tail(xs), off)
    }
}

/// Verify `stk-desc` matches every `"stack"` entry of canonical classifier `cls-list` paired with `tags` in exact order.
pub fn xa_be_leaf_stk_desc_matches_cls_p(stk_desc: Val, cls_list: Val, tags: Val) -> Val {
    if (cls_list.is_none() || tags.is_none()) {
        stk_desc.is_none()
    } else if (!(nth(1, head(cls_list)) == "stack")) {
        xa_be_leaf_stk_desc_matches_cls_p(stk_desc, tail(cls_list), tail(tags))
    } else if stk_desc.is_none() {
        None
    } else {
        let c = head(cls_list);
        let e = head(stk_desc);
        if pairp(e) {
            if (xa_list_len(e) == 4) {
                if (nth(0, e) == al_wrap((16 + nth(2, c)))) {
                    if (nth(1, e) == head(tags)) {
                        if (nth(2, e) == nth(3, c)) {
                            xa_be_leaf_stk_desc_matches_cls_p(tail(stk_desc), tail(cls_list), tail(tags))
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

/// True when any entry of `stk-desc` already has register home `(gpr . r)`.
pub fn xa_be_leaf_stk_has_gpr_p(stk_desc: Val, r: Val) -> Val {
    if stk_desc.is_none() {
        None
    } else if (nth(3, head(stk_desc)) == cons(sym("gpr"), r)) {
        true
    } else {
        xa_be_leaf_stk_has_gpr_p(tail(stk_desc), r)
    }
}

/// Locate the exact straight-line entry caller-stack load of `disp` for `tg` into scratch register `scratch`:
/// returns the index right after the load (or `raw-i32` pair), or -1 if absent before any branch/label/terminator.
pub fn xa_be_leaf_promo_find_load(code: Val, i: Val, disp: Val, tg: Val, isa: Val, scratch: Val) -> Val {
    if (i >= code.len()) {
        -1
    } else {
        let ins = al_vec_ref(code, i);
        let x64_p = (isa == "x86-64");
        let op = (if pairp(ins) { head(ins) } else { None });
        if (!pairp(ins)) {
            -1
        } else if ((i > 0) && (op == (if al_truthy(&(x64_p)) { 0 } else { sym("lbl") }))) {
            -1
        } else if (al_truthy(&(x64_p)) && (tg == "raw-i32") && (ins == vec![135, scratch, 5, disp])) {
            if ((al_wrap((i + 1)) < code.len()) &&
                (al_vec_ref(code, al_wrap((i + 1))) == vec![145, 32, scratch, scratch])) {
                al_wrap((i + 2))
            } else {
                -1
            }
        } else if (al_truthy(&(x64_p)) && (tg == "raw-u32") && (ins == vec![135, scratch, 5, disp])) {
            al_wrap((i + 1))
        } else if (al_truthy(&(x64_p)) && (tg == "raw-bool") && (ins == vec![38, scratch, 5, disp])) {
            al_wrap((i + 1))
        } else if (al_truthy(&(x64_p)) &&
            (!(tg == "raw-i32")) &&
            (!(tg == "raw-u32")) &&
            (!(tg == "raw-bool")) &&
            (ins == vec![2, scratch, 5, disp])) {
            al_wrap((i + 1))
        } else if ((!al_truthy(&(x64_p))) &&
            (tg == "raw-i32") &&
            (ins == vec![sym("ldrsw-x"), scratch, 29, disp])) {
            al_wrap((i + 1))
        } else if ((!al_truthy(&(x64_p))) && (tg == "raw-u32") && (ins == vec![sym("ldr-w"), scratch, 29, disp])) {
            al_wrap((i + 1))
        } else if ((!al_truthy(&(x64_p))) && (tg == "raw-bool") && (ins == vec![sym("ldr-b"), scratch, 29, disp])) {
            al_wrap((i + 1))
        } else if ((!al_truthy(&(x64_p))) &&
            (!(tg == "raw-i32")) &&
            (!(tg == "raw-u32")) &&
            (!(tg == "raw-bool")) &&
            (ins == vec![sym("ldr-x"), scratch, 29, disp])) {
            al_wrap((i + 1))
        } else if (al_truthy(&(xa_be_leaf_mir_term_p(ins, isa))) ||
            (!((xa_be_leaf_mir_br_lbl(ins, isa)).is_none()))) {
            -1
        } else {
            xa_be_leaf_promo_find_load(code, al_wrap((i + 1)), disp, tg, isa, scratch)
        }
    }
}

/// Skip 0..fuel straight-line in-place scratch tag-conversion ops starting at index j.
pub fn xa_be_leaf_promo_skip_conv(code: Val, j: Val, isa: Val, fuel: Val) -> Val {
    if ((j >= code.len()) || (fuel <= 0)) {
        j
    } else if al_truthy(&(if (isa == "x86-64") {
        xa_be_leaf_x64_r11_conv_p(al_vec_ref(code, j))
    } else {
        xa_be_leaf_a64_x16_conv_p(al_vec_ref(code, j))
    })) {
        xa_be_leaf_promo_skip_conv(code, al_wrap((j + 1)), isa, al_wrap((fuel - 1)))
    } else {
        j
    }
}

/// True when `ins` is a read-only frame-pointer load (`[rbp + disp]` on x86-64, `[x29, #disp]` on AArch64) into a
/// non-frame register. Every other instruction touching `rbp`/`rsp` (x86-64) or `x29`/`x30`/`sp` (AArch64), including
/// ANY private stack store (GPR, FPR, vector, narrow, wide, pair, immediate, indexed, push, RMW, or address-taking
/// `lea`/`add` of `rbp`/`x29`/`sp`), is rejected by `xa-be-leaf-promo-priv-store-p`.
pub fn xa_be_leaf_promo_fp_load_p(ins: Val, isa: Val) -> Val {
    if pairp(ins) {
        {
            let op = head(ins);
            if (isa == "x86-64") {
                if al_truthy(&(xa_be_x64_leaf_in_p(op, vec![2, 38, 95, 135]))) {
                    (
                        (nth(2, ins) == 5) &&
                        (numberp(nth(3, ins)) && ((op == 95) || (!(al_truthy(&(xa_be_leaf_x64_fp_sp_p(nth(1, ins))))))))
                    )
                } else {
                    None
                }
            } else {
                if al_truthy(&(xa_be_x64_leaf_in_p(
                        op,
                        vec![
                            sym("ldr-x"),
                            sym("ldr-w"),
                            sym("ldrsw-x"),
                            sym("ldr-b"),
                            sym("ldr-d"),
                            sym("ldur-x"),
                            sym("ldur-d")
                        ]
                    ))) {
                    if (nth(2, ins) == 29) {
                        if numberp(nth(3, ins)) {
                            al_or(
                                xa_be_x64_leaf_in_p(op, vec![sym("ldr-d"), sym("ldur-d")]),
                                || (!(al_truthy(&(xa_be_leaf_a64_fp_sp_p(nth(1, ins))))))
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
        }
    } else {
        None
    }
}

/// True when `ins` is ANY private stack store or other forbidden frame/stack-pointer access (GPR, FPR, vector,
/// narrow, wide, pair, immediate, indexed, push/pop/call/probe, RMW, or address-taking `lea`/`add` of `rbp`/`rsp`/
/// `x29`/`x30`/`sp`): rejects promotion unconditionally with zero copy-tracking heuristics (Sol-R3-H1 / Opus-R3-L1).
pub fn xa_be_leaf_promo_priv_store_p(ins: Val, isa: Val) -> Val {
    if (!pairp(ins)) {
        true
    } else if al_truthy(&(xa_be_leaf_promo_fp_load_p(ins, isa))) {
        None
    } else if (isa == "x86-64") {
        xa_be_leaf_x64_touches_fp_sp_p(ins)
    } else {
        xa_be_leaf_a64_touches_fp_sp_p(ins)
    }
}

/// Update scratch-liveness across known leaf MIR instruction `ins`: returns `'keep`, `'kill` (writes `scratch`),
/// or `'bad` on any unknown opcode (fail closed). No copy-alias heuristics are needed because ANY reachable private
/// stack store after the promoted load rejects promotion unconditionally.
pub fn xa_be_leaf_promo_step(ins: Val, isa: Val, scratch: Val) -> Val {
    if (!pairp(ins)) {
        sym("bad")
    } else {
        let op = head(ins);
        if (isa == "x86-64") {
            if (!numberp(op)) {
                sym("bad")
            } else {
                match op {
                    0 | 5 | 6 | 7 | 8 | 21 | 51 | 191 | 267 | 10 | 13 | 22 | 28 | 91 | 3 | 39 | 136 | 144 | 142 | 41 | 43 | 45 | 188 | 248 | 96 | 115 | 83 | 86 | 87 | 88 | 89 | 90 | 94 | 95 | 114 | 116 | 117 | 152 | 168 | 184 | 185 | 195 | 196 | 197 | 79 | 92 => {
                        sym("keep")
                    }
                    63 | 64 | 65 | 66 => {
                        if ((scratch == 0) || (scratch == 2)) {
                            sym("kill")
                        } else {
                            sym("keep")
                        }
                    }
                    52 => {
                        if (scratch == 2) {
                            sym("kill")
                        } else {
                            sym("keep")
                        }
                    }
                    76 | 140 | 145 => {
                        if (nth(2, ins) == scratch) {
                            sym("kill")
                        } else {
                            sym("keep")
                        }
                    }
                    1 | 2 | 4 | 11 | 12 | 14 | 15 | 16 | 23 | 24 | 25 | 26 | 27 | 29 | 30 | 31 | 32 | 33 | 34 | 35 | 36 | 37 | 38 | 40 | 42 | 44 | 56 | 57 | 58 | 61 | 62 | 67 | 69 | 77 | 78 | 80 | 120 | 135 | 137 | 138 | 139 | 141 | 143 | 148 | 163 | 183 | 187 | 189 | 207 | 245 | 246 | 247 | 261 | 266 => {
                        if (nth(1, ins) == scratch) {
                            sym("kill")
                        } else {
                            sym("keep")
                        }
                    }
                    _ => {
                        sym("bad")
                    }
                }
            }
        } else if (!symbolp(op)) {
            sym("bad")
        } else {
            let __xar_case_k = op;
            if __xar_case_k == sym("lbl") || __xar_case_k == sym("nop") || __xar_case_k == sym("ret") || __xar_case_k == sym("b") || __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("tbz") || __xar_case_k == sym("tbnz") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmn-i") || __xar_case_k == sym("cmp-i12") || __xar_case_k == sym("cmn-i12") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-bm0") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("cmp-r-asr63") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("cmp-r-lsl") || __xar_case_k == sym("cmp-r-lsr") || __xar_case_k == sym("cmp-r-asr") || __xar_case_k == sym("tst-r-lsl") || __xar_case_k == sym("tst-r-lsr") || __xar_case_k == sym("tst-r-asr") || __xar_case_k == sym("str-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("stp-off") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldur-s") || __xar_case_k == sym("str-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("stur-s") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") || __xar_case_k == sym("fadd-d") || __xar_case_k == sym("fsub-d") || __xar_case_k == sym("fmul-d") || __xar_case_k == sym("fdiv-d") || __xar_case_k == sym("fsqrt-d") || __xar_case_k == sym("frintm-d") || __xar_case_k == sym("frintp-d") || __xar_case_k == sym("frintz-d") || __xar_case_k == sym("fmov-dd") || __xar_case_k == sym("fcvt-ds") || __xar_case_k == sym("fcvt-sd") || __xar_case_k == sym("fmadd-d") || __xar_case_k == sym("fmsub-d") || __xar_case_k == sym("fcmp-d") || __xar_case_k == sym("fcsel-d") || __xar_case_k == sym("fmov-dx") || __xar_case_k == sym("scvtf-dx") || __xar_case_k == sym("v-movi0") || __xar_case_k == sym("fmov-di") {
                sym("keep")
            } else if __xar_case_k == sym("ldp-off") {
                if ((nth(1, ins) == scratch) || (nth(2, ins) == scratch)) {
                    sym("kill")
                } else {
                    sym("keep")
                }
            } else if __xar_case_k == sym("mov-rr") || __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("neg-r") || __xar_case_k == sym("mvn-r") || __xar_case_k == sym("clz") || __xar_case_k == sym("rbit") || __xar_case_k == sym("rev") || __xar_case_k == sym("rev32") || __xar_case_k == sym("add-i") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("add-i12") || __xar_case_k == sym("sub-i12") || __xar_case_k == sym("ror-i32") || __xar_case_k == sym("ror-i64") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("and-r") || __xar_case_k == sym("bic-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("orn-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("mul") || __xar_case_k == sym("smulh") || __xar_case_k == sym("umulh") || __xar_case_k == sym("lslv") || __xar_case_k == sym("lsrv") || __xar_case_k == sym("asrv") || __xar_case_k == sym("rorv") || __xar_case_k == sym("rorv32") || __xar_case_k == sym("sdiv") || __xar_case_k == sym("udiv") || __xar_case_k == sym("madd") || __xar_case_k == sym("msub") || __xar_case_k == sym("add-r-lsl") || __xar_case_k == sym("add-r-lsr") || __xar_case_k == sym("add-r-asr") || __xar_case_k == sym("sub-r-lsl") || __xar_case_k == sym("sub-r-lsr") || __xar_case_k == sym("sub-r-asr") || __xar_case_k == sym("and-r-lsl") || __xar_case_k == sym("and-r-lsr") || __xar_case_k == sym("and-r-asr") || __xar_case_k == sym("orr-r-lsl") || __xar_case_k == sym("orr-r-lsr") || __xar_case_k == sym("orr-r-asr") || __xar_case_k == sym("eor-r-lsl") || __xar_case_k == sym("eor-r-lsr") || __xar_case_k == sym("eor-r-asr") || __xar_case_k == sym("adds-r") || __xar_case_k == sym("subs-r") || __xar_case_k == sym("adds-i") || __xar_case_k == sym("subs-i") || __xar_case_k == sym("adds-i12") || __xar_case_k == sym("subs-i12") || __xar_case_k == sym("csel") || __xar_case_k == sym("csinc") || __xar_case_k == sym("csinv") || __xar_case_k == sym("csneg") || __xar_case_k == sym("cset") || __xar_case_k == sym("adr-ldr-x") || __xar_case_k == sym("adr-lbl-add") || __xar_case_k == sym("fmov-xd") || __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldrsb-rx") {
                if (nth(1, ins) == scratch) {
                    sym("kill")
                } else {
                    sym("keep")
                }
            } else {
                sym("bad")
            }
        }
    }
}

/// Forward CFG walk from `j1` (right after a promoted candidate load + in-place conversions): visits EVERY instruction
/// reachable from `j1` (never stopping on scratch kill), rejects immediately on ANY private stack store (GPR, FPR,
/// vector, narrow, wide, pair, immediate, indexed, push, RMW, or any non-load access to `rbp`/`rsp`/`x29`/`x30`/`sp`)
/// or any unknown opcode / bad branch / fall-off, and requires `scratch` to actually be read before overwrite on at
/// least one path (blocking omitted/dead stores).
pub fn xa_be_leaf_promo_walk(code: Val, wl: Val, isa: Val, scratch: Val, lbls: Val, bail: Val, seen: Val, any_read: Val) -> Val {
    if wl.is_none() {
        any_read
    } else {
        let i = head(head(wl));
        let live = tail(head(wl));
        let rest = tail(wl);
        let bit = (if al_truthy(&(live)) { 2 } else { 1 });
        if ((i < 0) || (i >= code.len())) {
            None
        } else {
            let old = (if seen.contains_key(i) { seen.get(i) } else { 0 });
            if (!((old & bit) == 0)) {
                xa_be_leaf_promo_walk(code, rest, isa, scratch, lbls, bail, seen, any_read)
            } else {
                let seen1 = map_put(seen, i, (old | bit));
                let ins = al_vec_ref(code, i);
                let x64_p = (isa == "x86-64");
                let op = (if pairp(ins) { head(ins) } else { None });
                if (!pairp(ins)) {
                    None
                } else if (op == (if al_truthy(&(x64_p)) { 0 } else { sym("lbl") })) {
                    xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live), rest), isa, scratch, lbls, bail, seen1, any_read)
                } else if al_truthy(&(xa_be_leaf_promo_priv_store_p(ins, isa))) {
                    None
                } else {
                    let rd_hit = if al_truthy(&(live)) {
                        if al_truthy(&(x64_p)) {
                            xa_be_x64_leaf_reads_reg_p(ins, scratch)
                        } else {
                            xa_be_a64_leaf_reads_gpr_p(ins, scratch)
                        }
                    } else {
                        None
                    };
                    let ar1 = (if al_truthy(&(any_read)) { any_read } else { rd_hit });
                    let st = xa_be_leaf_promo_step(ins, isa, scratch);
                    let live1 = (if al_truthy(&(live)) { al_eq(st, sym("keep")) } else { None });
                    let l = xa_be_leaf_mir_br_lbl(ins, isa);
                    let bail_p = xa_be_leaf_bail_any_p(l, bail);
                    if al_eq(st, sym("bad")) {
                        None
                    } else if al_truthy(&(xa_be_leaf_mir_term_p(ins, isa))) {
                        if (l.is_none() || al_truthy(&(bail_p))) {
                            xa_be_leaf_promo_walk(code, rest, isa, scratch, lbls, bail, seen1, ar1)
                        } else if lbls.contains_key(l) {
                            xa_be_leaf_promo_walk(code, cons(cons(lbls.get(l), live1), rest), isa, scratch, lbls, bail, seen1, ar1)
                        } else {
                            None
                        }
                    } else if (!l.is_none()) {
                        if al_truthy(&(bail_p)) {
                            xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live1), rest), isa, scratch, lbls, bail, seen1, ar1)
                        } else if lbls.contains_key(l) {
                            xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live1), cons(cons(lbls.get(l), live1), rest)), isa, scratch, lbls, bail, seen1, ar1)
                        } else {
                            None
                        }
                    } else {
                        xa_be_leaf_promo_walk(code, cons(cons(al_wrap((i + 1)), live1), rest), isa, scratch, lbls, bail, seen1, ar1)
                    }
                }
            }
        }
    }
}

/// True iff a non-`raw-f64` spilled parameter whose RA slot disappeared from `code` is a genuine peephole-forwarded
/// scratch home: its exact caller-stack load into `scratch` sits in the straight-line entry prefix, NO private stack
/// store of any kind is reachable after the promoted load, and `scratch` is actually read before kill.
pub fn xa_be_leaf_promo_forwarded_p(code: Val, disp: Val, tg: Val, isa: Val, scratch: Val, lbls: Val, bail: Val) -> Val {
    let x64_p = (isa == "x86-64");
    let lbl0_p = (
        (code.len() > 0) &&
        (pairp(code[0]) && (head(code[0]) == (if al_truthy(&(x64_p)) { 0 } else { sym("lbl") })))
    );
    let j0 = xa_be_leaf_promo_find_load(code, (if al_truthy(&(lbl0_p)) { 1 } else { 0 }), disp, tg, isa, scratch);
    if (j0 < 0) {
        None
    } else {
        let j1 = xa_be_leaf_promo_skip_conv(code, j0, isa, (if al_truthy(&(x64_p)) { 4 } else { 3 }));
        xa_be_leaf_promo_walk(code, vec![cons(j1, true)], isa, scratch, lbls, bail, HashMap::new(), None)
    }
}

/// Remap any `(mem . ra-off)` spill homes in `stk-desc` by `delta` into final descriptor offsets; when a non-`raw-f64`
/// integer/bool/ptr RA spill slot was genuinely eliminated by peephole forwarding into scratch register `scratch`
/// (at most ONE promoted home per scratch register, ZERO reachable private stack stores after the promoted load, and
/// scratch actually read before kill), promote its exact home to `(gpr . scratch)`. Never promotes `raw-f64`.
pub fn xa_be_leaf_remap_stk_desc_body_ex(stk_desc: Val, delta: Val, body: Val, isa: Val, scratch: Val, bail: Val) -> Val {
    let code = xa_air_list_to_vec(body);
    let lbls = xa_be_leaf_mir_labels(code, 0, (if (isa == "x86-64") { 0 } else { sym("lbl") }), HashMap::new());
    let pused = xa_be_leaf_stk_has_gpr_p(stk_desc, scratch);
    xa_be_leaf_remap_stk_desc_loop(stk_desc, delta, body, code, isa, scratch, lbls, bail, pused, None)
}

pub fn xa_be_leaf_remap_stk_desc_loop(stk_desc: Val, delta: Val, body: Val, code: Val, isa: Val, scratch: Val, lbls: Val, bail: Val, pused: Val, acc: Val) -> Val {
    if stk_desc.is_none() {
        reverse(acc)
    } else {
        let e = head(stk_desc);
        let disp = nth(0, e);
        let tg = nth(1, e);
        let h = nth(3, e);
        let promo = if (!al_truthy(&(pused))) {
            if pairp(h) {
                if al_eq(head(h), sym("mem")) {
                    if (!(tg == "raw-f64")) {
                        if (!(al_truthy(&(if (isa == "x86-64") {
                                xa_be_x64_leaf_uses_rbp_off_p(body, tail(h))
                            } else {
                                xa_be_a64_leaf_uses_fp_off_p(body, tail(h))
                            })))) {
                            xa_be_leaf_promo_forwarded_p(code, disp, tg, isa, scratch, lbls, bail)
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
        let h1 = (if (!(pairp(h) && al_eq(head(h), sym("mem")))) { h } else { (if al_truthy(&(promo)) { cons(sym("gpr"), scratch) } else { cons(sym("mem"), al_wrap((tail(h) + delta))) }) });
        xa_be_leaf_remap_stk_desc_loop(tail(stk_desc), delta, body, code, isa, scratch, lbls, bail, (if al_truthy(&(pused)) { pused } else { promo }), cons(vec![disp, tg, nth(2, e), h1], acc))
    }
}

/// True when provenance tag `v` tracks a restricted pointer (`'ro`, `'al`, or poisoned `'bad-al`).
pub fn xa_be_leaf_prov_tracked_p(v: Val) -> Val {
    (al_eq(v, sym("ro")) || (al_eq(v, sym("bad-al")) || (pairp(v) && al_eq(head(v), sym("al")))))
}

/// True when any tracked negative private spill slot `s < 0` in `pt` overlaps frame range `[lo, hi)`.
pub fn xa_be_leaf_prov_ovlp_spill_p(pt: Val, lo: Val, hi: Val, ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if ((head(ks) < 0) &&
        al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(head(ks))))) &&
        (head(ks) < hi) &&
        ((head(ks) + 8) > lo)) {
        true
    } else {
        xa_be_leaf_prov_ovlp_spill_p(pt, lo, hi, tail(ks))
    }
}

/// Check a base+disp memory access of `sz` bytes through tag `tg` (`'al` carries `(list 'al base-off rem)`).
pub fn xa_be_leaf_prov_mem_ok_p(pt: Val, tg: Val, disp: Val, sz: Val, store_p: Val, ffi_p: Val) -> Val {
    if al_eq(tg, sym("bad-al")) {
        None
    } else if al_eq(tg, sym("ro")) {
        (!al_truthy(&(store_p)))
    } else if (pairp(tg) && al_eq(head(tg), sym("al"))) {
        let d = nth(1, tg);
        let rem = nth(2, tg);
        if numberp(disp) {
            if (disp >= 0) {
                if ((disp + sz) <= rem) {
                    if al_truthy(&(store_p)) {
                        store_p
                    } else {
                        (!(al_truthy(&(xa_be_leaf_prov_ovlp_spill_p(pt, (d + disp), ((d + disp) + sz), map_keys(pt))))))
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
        ffi_p
    }
}

/// Check an indexed memory access `[base + idx*sc + disp]` of `sz` bytes symmetrically across `tb` and `ti`.
pub fn xa_be_leaf_prov_idx_ok_p(pt: Val, tb: Val, ti: Val, disp: Val, sc: Val, sz: Val, store_p: Val, ffi_p: Val) -> Val {
    if (al_eq(tb, sym("bad-al")) || al_eq(ti, sym("bad-al"))) {
        None
    } else if (al_truthy(&(xa_be_leaf_prov_tracked_p(tb))) && al_truthy(&(xa_be_leaf_prov_tracked_p(ti)))) {
        None
    } else if al_eq(tb, sym("ro")) {
        (!al_truthy(&(store_p)))
    } else if al_eq(ti, sym("ro")) {
        ((!al_truthy(&(store_p))) && (sc == 1))
    } else if (pairp(tb) && al_eq(head(tb), sym("al"))) {
        let d = nth(1, tb);
        let rem = nth(2, tb);
        if (pairp(ti) && al_eq(head(ti), sym("k"))) {
            let eo = (disp + (tail(ti) * sc));
            if (eo >= 0) {
                if ((eo + sz) <= rem) {
                    if al_truthy(&(store_p)) {
                        store_p
                    } else {
                        (!(al_truthy(&(xa_be_leaf_prov_ovlp_spill_p(pt, (d + eo), ((d + eo) + sz), map_keys(pt))))))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            if numberp(disp) {
                if (disp >= 0) {
                    if ((disp + sz) <= rem) {
                        if al_truthy(&(store_p)) {
                            store_p
                        } else {
                            (!(al_truthy(&(xa_be_leaf_prov_ovlp_spill_p(pt, d, (d + rem), map_keys(pt))))))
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
    } else if (pairp(ti) && al_eq(head(ti), sym("al"))) {
        let d = nth(1, ti);
        let rem = nth(2, ti);
        if (!(sc == 1)) {
            None
        } else if (pairp(tb) && al_eq(head(tb), sym("k"))) {
            let eo = (disp + tail(tb));
            if (eo >= 0) {
                if ((eo + sz) <= rem) {
                    if al_truthy(&(store_p)) {
                        store_p
                    } else {
                        (!(al_truthy(&(xa_be_leaf_prov_ovlp_spill_p(pt, (d + eo), ((d + eo) + sz), map_keys(pt))))))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        } else {
            if numberp(disp) {
                if (disp >= 0) {
                    if ((disp + sz) <= rem) {
                        if al_truthy(&(store_p)) {
                            store_p
                        } else {
                            (!(al_truthy(&(xa_be_leaf_prov_ovlp_spill_p(pt, d, (d + rem), map_keys(pt))))))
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
    } else {
        ffi_p
    }
}

/// Advance a provenance tag by constant byte offset `imm` (out-of-range `'al` offset poisons to `'bad-al`).
pub fn xa_be_leaf_prov_off(tg: Val, imm: Val) -> Val {
    if al_eq(tg, sym("bad-al")) {
        sym("bad-al")
    } else if al_eq(tg, sym("ro")) {
        sym("ro")
    } else if (pairp(tg) && al_eq(head(tg), sym("al"))) {
        if (numberp(imm) && (!f64p(imm)) && (imm >= 0) && (imm < nth(2, tg))) {
            vec![sym("al"), (nth(1, tg) + imm), (nth(2, tg) - imm)]
        } else {
            sym("bad-al")
        }
    } else {
        None
    }
}

/// Combine two operands under `add`/`lea`/`add-r`/`add-r-lsl` (`t1 + t2 * sc + disp`); adding a non-constant
/// register to `'al` or combining two tracked pointers poisons to `'bad-al`.
pub fn xa_be_leaf_prov_comb(t1: Val, t2: Val, disp: Val, sc: Val) -> Val {
    if (al_eq(t1, sym("bad-al")) || al_eq(t2, sym("bad-al"))) {
        sym("bad-al")
    } else if (al_truthy(&(xa_be_leaf_prov_tracked_p(t1))) && al_truthy(&(xa_be_leaf_prov_tracked_p(t2)))) {
        sym("bad-al")
    } else if al_eq(t1, sym("ro")) {
        sym("ro")
    } else if al_eq(t2, sym("ro")) {
        if (sc == 1) {
            sym("ro")
        } else {
            sym("bad-al")
        }
    } else if (pairp(t1) && al_eq(head(t1), sym("al"))) {
        if (pairp(t2) && al_eq(head(t2), sym("k"))) {
            xa_be_leaf_prov_off(t1, (disp + (tail(t2) * sc)))
        } else {
            sym("bad-al")
        }
    } else if (pairp(t2) && al_eq(head(t2), sym("al"))) {
        if ((sc == 1) && pairp(t1) && al_eq(head(t1), sym("k"))) {
            xa_be_leaf_prov_off(t2, (disp + tail(t1)))
        } else {
            sym("bad-al")
        }
    } else {
        None
    }
}

/// Map update helper deleting key `k` when `v` is nil.
pub fn xa_be_leaf_prov_set(pt: Val, k: Val, v: Val) -> Val {
    if v.is_none() {
        if pt.contains_key(k) {
            map_del(pt, k)
        } else {
            pt
        }
    } else {
        map_put(pt, k, v)
    }
}

/// Poison tracked negative private spill slots overlapping `[lo, hi)` to `'bad-al` (and drop overlapping constants)
/// on any store through an `'al` pointer; disjoint RA spill slots outside `[lo, hi)` keep their exact provenance.
pub fn xa_be_leaf_prov_clr_spills(pt: Val, lo: Val, hi: Val, ks: Val) -> Val {
    if ks.is_none() {
        pt
    } else {
        let k = head(ks);
        xa_be_leaf_prov_clr_spills(if ((k < 0) && (k < hi) && ((k + 8) > lo)) {
            if al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(k)))) {
                map_put(pt, k, sym("bad-al"))
            } else {
                map_del(pt, k)
            }
        } else {
            pt
        }, lo, hi, tail(ks))
    }
}

/// True when `ins` reads any tracked GPR (`'ro`, `'al`, `'bad-al`) present in `pt`.
pub fn xa_be_leaf_prov_reads_tr_p(ins: Val, pt: Val, isa: Val, ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if ((head(ks) >= 0) &&
        al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(head(ks))))) &&
        al_truthy(&(if (isa == "x86-64") {
            xa_be_x64_leaf_reads_reg_p(ins, head(ks))
        } else {
            xa_be_a64_leaf_reads_gpr_p(ins, head(ks))
        }))) {
        true
    } else {
        xa_be_leaf_prov_reads_tr_p(ins, pt, isa, tail(ks))
    }
}

/// GPRs written by an x86-64 MIR instruction (for conservative kill/poison).
pub fn xa_be_leaf_x64_gw(ins: Val) -> Val {
    let op = (if pairp(ins) { head(ins) } else { None });
    if (!numberp(op)) {
        None
    } else {
        match op {
            0 | 5 | 6 | 7 | 8 | 21 | 51 | 191 | 267 | 10 | 13 | 22 | 28 | 91 | 3 | 39 | 136 | 144 | 142 | 41 | 43 | 45 | 188 | 248 | 96 | 115 | 83 | 86 | 87 | 88 | 89 | 90 | 94 | 95 | 114 | 116 | 117 | 152 | 168 | 184 | 185 | 195 | 196 | 197 | 79 | 92 | 263 => {
                None
            }
            63 | 64 | 65 | 66 => {
                vec![0, 2]
            }
            52 => {
                vec![2]
            }
            76 | 140 | 145 => {
                vec![nth(2, ins)]
            }
            _ => {
                vec![nth(1, ins)]
            }
        }
    }
}

/// Apply kill or `'bad-al` poison to every GPR written by `ins` (never washes tracked provenance out to nil).
pub fn xa_be_leaf_prov_kill_ws(pt: Val, ws: Val, pois: Val) -> Val {
    if ws.is_none() {
        pt
    } else {
        xa_be_leaf_prov_kill_ws(if (numberp(head(ws)) && (head(ws) >= 0)) {
            xa_be_leaf_prov_set(pt, head(ws), (if al_truthy(&(pois)) { sym("bad-al") } else { None }))
        } else {
            pt
        }, tail(ws), pois)
    }
}

pub fn xa_be_leaf_prov_kill(pt: Val, ins: Val, isa: Val) -> Val {
    let ws = (if (isa == "x86-64") { xa_be_leaf_x64_gw(ins) } else { xa_be_a64_leaf_gw(ins) });
    if ws.is_none() {
        pt
    } else {
        xa_be_leaf_prov_kill_ws(pt, ws, xa_be_leaf_prov_reads_tr_p(ins, pt, isa, map_keys(pt)))
    }
}

/// Monotone lattice meet over the UNION of keys: any mismatch involving a tracked tag produces `'bad-al`.
pub fn xa_be_leaf_prov_meet_val(va: Val, vb: Val) -> Val {
    if (va == vb) {
        va
    } else if (pairp(va) &&
        al_eq(head(va), sym("al")) &&
        pairp(vb) &&
        al_eq(head(vb), sym("al")) &&
        (nth(1, va) == nth(1, vb))) {
        vec![sym("al"), nth(1, va), (if (nth(2, va) < nth(2, vb)) { nth(2, va) } else { nth(2, vb) })]
    } else if (al_truthy(&(xa_be_leaf_prov_tracked_p(va))) || al_truthy(&(xa_be_leaf_prov_tracked_p(vb)))) {
        sym("bad-al")
    } else {
        None
    }
}

pub fn xa_be_leaf_prov_meet_ks(a: Val, b: Val, ks: Val, acc: Val) -> Val {
    if ks.is_none() {
        acc
    } else {
        let k = head(ks);
        let v = xa_be_leaf_prov_meet_val((if a.contains_key(k) { a.get(k) } else { None }), (if b.contains_key(k) { b.get(k) } else { None }));
        xa_be_leaf_prov_meet_ks(a, b, tail(ks), (if v.is_none() { acc } else { map_put(acc, k, v) }))
    }
}

pub fn xa_be_leaf_prov_meet(a: Val, b: Val) -> Val {
    xa_be_leaf_prov_meet_ks(a, b, map_keys(b), xa_be_leaf_prov_meet_ks(a, b, map_keys(a), HashMap::new()))
}

pub fn xa_be_leaf_prov_eq_p(a: Val, b: Val) -> Val {
    (if (a.len() == b.len()) { xa_be_leaf_prov_eq_ks(a, b, map_keys(a)) } else { None })
}

pub fn xa_be_leaf_prov_eq_ks(a: Val, b: Val, ks: Val) -> Val {
    if ks.is_none() {
        true
    } else if (b.contains_key(head(ks)) && (a.get(head(ks)) == b.get(head(ks)))) {
        xa_be_leaf_prov_eq_ks(a, b, tail(ks))
    } else {
        None
    }
}

/// Exact x86-64 byte width and SIB scale matching `src/xa_ir_asm.aln` (`197` is 4-byte `movss` load).
pub fn xa_be_leaf_x64_mem_sz(op: Val) -> Val {
    match op {
        38 | 39 | 40 | 41 => {
            1
        }
        143 | 144 | 245 | 246 => {
            2
        }
        135 | 136 | 42 | 43 | 120 | 247 | 248 | 114 | 115 | 197 | 261 => {
            4
        }
        2 | 3 | 142 | 44 | 45 | 187 | 188 | 95 | 96 | 196 => {
            8
        }
        _ => {
            0
        }
    }
}

pub fn xa_be_leaf_x64_sib_sc(ins: Val, op: Val) -> Val {
    match op {
        42 | 43 | 120 => {
            4
        }
        44 | 45 => {
            8
        }
        196 | 197 => {
            al_wrap((1 << (nth(5, ins) & 63)))
        }
        _ => {
            1
        }
    }
}

/// Single-instruction provenance transfer for x86-64 MIR.
pub fn xa_be_leaf_prov_step_x64(ins: Val, pt: Val, ffi_p: Val, al_sz: Val, hi: Val) -> Val {
    let op = (if pairp(ins) { head(ins) } else { None });
    if (!numberp(op)) {
        pt
    } else if (op == 21) {
        if al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(0)))) {
            sym("fail")
        } else {
            pt
        }
    } else if (((op == 2) || (op == 95)) && (nth(2, ins) == 5) && numberp(nth(3, ins)) && (nth(3, ins) < 0)) {
        let sv = pt.get(nth(3, ins));
        if (op == 2) {
            xa_be_leaf_prov_set(pt, nth(1, ins), sv)
        } else if al_truthy(&(xa_be_leaf_prov_tracked_p(sv))) {
            sym("fail")
        } else {
            pt
        }
    } else if (((op == 3) || (op == 96) || (op == 142)) &&
        (nth(1, ins) == 5) &&
        numberp(nth(2, ins)) &&
        (nth(2, ins) < 0)) {
        xa_be_leaf_prov_set(pt, nth(2, ins), (if (op == 3) { pt.get(nth(3, ins)) } else { None }))
    } else if (((op == 2) || (op == 38) || (op == 95) || (op == 135)) &&
        (nth(2, ins) == 5) &&
        numberp(nth(3, ins)) &&
        (nth(3, ins) >= 16)) {
        if (op == 95) {
            pt
        } else {
            xa_be_leaf_prov_set(pt, nth(1, ins), None)
        }
    } else if (op == 4) {
        xa_be_leaf_prov_set(pt, nth(1, ins), if (numberp(nth(2, ins)) && (!(f64p(nth(2, ins))))) {
            cons(sym("k"), nth(2, ins))
        } else {
            None
        })
    } else if (((op == 27) || (op == 24) || (op == 163)) && (nth(1, ins) == nth(2, ins))) {
        xa_be_leaf_prov_set(pt, nth(1, ins), cons(sym("k"), 0))
    } else if ((op == 79) || (op == 92)) {
        if al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(nth(2, ins))))) {
            sym("fail")
        } else {
            pt
        }
    } else if (op == 15) {
        xa_be_leaf_prov_set(pt, nth(1, ins), sym("ro"))
    } else if ((op == 14) && (nth(2, ins) == 5)) {
        let d = nth(3, ins);
        let r0 = (if (numberp(d) && (d < 0)) { al_wrap((hi - d)) } else { 0 });
        let rem = (if (al_sz < r0) { al_sz } else { r0 });
        if (rem < 1) {
            sym("fail")
        } else {
            xa_be_leaf_prov_set(pt, nth(1, ins), vec![sym("al"), d, rem])
        }
    } else if (op == 1) {
        xa_be_leaf_prov_set(pt, nth(1, ins), pt.get(nth(2, ins)))
    } else if (op == 11) {
        xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_off(pt.get(nth(1, ins)), nth(2, ins)))
    } else if (op == 14) {
        xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_off(pt.get(nth(2, ins)), nth(3, ins)))
    } else if (op == 23) {
        xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(1, ins)), pt.get(nth(2, ins)), 0, 1))
    } else if (op == 148) {
        xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(2, ins)), pt.get(nth(3, ins)), nth(5, ins), al_wrap((1 << (nth(4, ins) & 63)))))
    } else {
        match op {
            2 | 38 | 135 | 143 | 245 | 261 | 95 | 114 => {
                if al_truthy(&(xa_be_leaf_prov_mem_ok_p(pt, pt.get(nth(2, ins)), nth(3, ins), xa_be_leaf_x64_mem_sz(op), None, ffi_p))) {
                    xa_be_leaf_prov_kill_ws(pt, xa_be_leaf_x64_gw(ins), None)
                } else {
                    sym("fail")
                }
            }
            40 | 42 | 44 | 120 | 187 | 246 | 247 | 196 | 197 => {
                if al_truthy(&(xa_be_leaf_prov_idx_ok_p(pt, pt.get(nth(2, ins)), pt.get(nth(3, ins)), xa_be_x64_leaf_idx_disp(ins), xa_be_leaf_x64_sib_sc(ins, op), xa_be_leaf_x64_mem_sz(op), None, ffi_p))) {
                    xa_be_leaf_prov_kill_ws(pt, xa_be_leaf_x64_gw(ins), None)
                } else {
                    sym("fail")
                }
            }
            3 | 39 | 136 | 144 | 142 | 96 | 115 => {
                let tb = pt.get(nth(1, ins));
                let sz = xa_be_leaf_x64_mem_sz(op);
                let vtr = if ((op == 3) || (op == 39) || (op == 136) || (op == 144)) {
                    xa_be_leaf_prov_tracked_p(pt.get(nth(3, ins)))
                } else {
                    None
                };
                if ((!al_truthy(&(vtr))) &&
                    al_truthy(&(xa_be_leaf_prov_mem_ok_p(pt, tb, nth(2, ins), sz, true, ffi_p)))) {
                    if (pairp(tb) && al_eq(head(tb), sym("al"))) {
                        let lo = (nth(1, tb) + nth(2, ins));
                        xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                    } else {
                        pt
                    }
                } else {
                    sym("fail")
                }
            }
            41 | 43 | 45 | 188 | 248 => {
                let tb = pt.get(nth(1, ins));
                let ti = pt.get(nth(2, ins));
                let sc = xa_be_leaf_x64_sib_sc(ins, op);
                let sz = xa_be_leaf_x64_mem_sz(op);
                if ((!(al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(nth(3, ins))))))) &&
                    al_truthy(&(xa_be_leaf_prov_idx_ok_p(pt, tb, ti, xa_be_x64_leaf_idx_disp(ins), sc, sz, true, ffi_p)))) {
                    let al = (if (pairp(tb) && al_eq(head(tb), sym("al"))) { tb } else { (if (pairp(ti) && al_eq(head(ti), sym("al"))) { ti } else { None }) });
                    let ot = (if al_eq(al, tb) { ti } else { tb });
                    if al_truthy(&(al)) {
                        if (pairp(ot) && al_eq(head(ot), sym("k"))) {
                            let lo = (nth(1, al) + (xa_be_x64_leaf_idx_disp(ins) + (tail(ot) * (if al_eq(al, tb) { sc } else { 1 }))));
                            xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                        } else {
                            xa_be_leaf_prov_clr_spills(pt, -1048576, 0, map_keys(pt))
                        }
                    } else {
                        pt
                    }
                } else {
                    sym("fail")
                }
            }
            _ => {
                xa_be_leaf_prov_kill(pt, ins, "x86-64")
            }
        }
    }
}

/// Single-instruction provenance transfer for AArch64 MIR.
pub fn xa_be_leaf_prov_step_a64(ins: Val, pt: Val, ffi_p: Val, al_sz: Val, hi: Val, ra_s: Val) -> Val {
    let op = (if pairp(ins) { head(ins) } else { None });
    if al_eq(op, sym("ret")) {
        if al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(0)))) {
            sym("fail")
        } else {
            pt
        }
    } else if ((al_eq(op, sym("ldur-x")) || al_eq(op, sym("ldur-d"))) &&
        (nth(2, ins) == 29) &&
        (nth(3, ins) < 0)) {
        let sv = pt.get(nth(3, ins));
        if al_eq(op, sym("ldur-x")) {
            xa_be_leaf_prov_set(pt, nth(1, ins), sv)
        } else if al_truthy(&(xa_be_leaf_prov_tracked_p(sv))) {
            sym("fail")
        } else {
            pt
        }
    } else if ((al_eq(op, sym("stur-x")) || al_eq(op, sym("stur-d"))) &&
        (nth(2, ins) == 29) &&
        (nth(3, ins) < 0)) {
        xa_be_leaf_prov_set(pt, nth(3, ins), (if al_eq(op, sym("stur-x")) { pt.get(nth(1, ins)) } else { None }))
    } else if ((al_eq(op, sym("ldr-x")) || al_eq(op, sym("ldr-d"))) && (nth(2, ins) == 31)) {
        let off = (if ((ra_s > 256) && numberp(nth(3, ins))) { al_wrap((nth(3, ins) - ra_s)) } else { 0 });
        if (off >= 0) {
            sym("fail")
        } else {
            let sv = pt.get(off);
            if al_eq(op, sym("ldr-x")) {
                xa_be_leaf_prov_set(pt, nth(1, ins), sv)
            } else if al_truthy(&(xa_be_leaf_prov_tracked_p(sv))) {
                sym("fail")
            } else {
                pt
            }
        }
    } else if ((al_eq(op, sym("str-x")) || al_eq(op, sym("str-d"))) && (nth(2, ins) == 31)) {
        let off = (if ((ra_s > 256) && numberp(nth(3, ins))) { al_wrap((nth(3, ins) - ra_s)) } else { 0 });
        if (off >= 0) {
            sym("fail")
        } else {
            xa_be_leaf_prov_set(pt, off, (if al_eq(op, sym("str-x")) { pt.get(nth(1, ins)) } else { None }))
        }
    } else if ((al_eq(op, sym("ldr-x")) ||
            al_eq(op, sym("ldr-w")) ||
            al_eq(op, sym("ldrsw-x")) ||
            al_eq(op, sym("ldr-b")) ||
            al_eq(op, sym("ldr-d"))) &&
        (nth(2, ins) == 29) &&
        (nth(3, ins) >= 16)) {
        xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
    } else if al_eq(op, sym("movz")) {
        xa_be_leaf_prov_set(pt, nth(1, ins), (if (numberp(nth(2, ins)) && (nth(3, ins) == 0)) { cons(sym("k"), nth(2, ins)) } else { None }))
    } else if (al_eq(op, sym("fmov-dx")) || al_eq(op, sym("scvtf-dx"))) {
        if al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(nth(2, ins))))) {
            sym("fail")
        } else {
            pt
        }
    } else if al_eq(op, sym("adr-lbl-add")) {
        xa_be_leaf_prov_set(pt, nth(1, ins), sym("ro"))
    } else if (al_eq(op, sym("sub-i")) && (nth(2, ins) == 29)) {
        let d = (if (numberp(nth(3, ins)) && (nth(3, ins) > 0)) { al_wrap((0 - nth(3, ins))) } else { 0 });
        let r0 = (if (d < 0) { al_wrap((hi - d)) } else { 0 });
        let rem = (if (al_sz < r0) { al_sz } else { r0 });
        if (rem < 1) {
            sym("fail")
        } else {
            xa_be_leaf_prov_set(pt, nth(1, ins), vec![sym("al"), d, rem])
        }
    } else if al_eq(op, sym("mov-rr")) {
        xa_be_leaf_prov_set(pt, nth(1, ins), pt.get(nth(2, ins)))
    } else if al_eq(op, sym("add-i")) {
        xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_off(pt.get(nth(2, ins)), nth(3, ins)))
    } else if al_eq(op, sym("add-r")) {
        xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(2, ins)), pt.get(nth(3, ins)), 0, 1))
    } else if al_eq(op, sym("add-r-lsl")) {
        xa_be_leaf_prov_set(pt, nth(1, ins), xa_be_leaf_prov_comb(pt.get(nth(2, ins)), pt.get(nth(3, ins)), 0, al_wrap((1 << (nth(4, ins) & 63)))))
    } else {
        let __xar_case_k = op;
        if __xar_case_k == sym("ldr-x") || __xar_case_k == sym("ldr-w") || __xar_case_k == sym("ldrsw-x") || __xar_case_k == sym("ldr-h") || __xar_case_k == sym("ldrsh-x") || __xar_case_k == sym("ldr-b") || __xar_case_k == sym("ldrsb-x") || __xar_case_k == sym("ldur-x") || __xar_case_k == sym("ldur-w") || __xar_case_k == sym("ldursw-x") || __xar_case_k == sym("ldur-h") || __xar_case_k == sym("ldursh-x") || __xar_case_k == sym("ldur-b") || __xar_case_k == sym("ldursb-x") || __xar_case_k == sym("ldr-d") || __xar_case_k == sym("ldr-s") || __xar_case_k == sym("ldur-d") || __xar_case_k == sym("ldur-s") {
            if al_truthy(&(xa_be_leaf_prov_mem_ok_p(pt, pt.get(nth(2, ins)), nth(3, ins), xa_be_a64_leaf_ldst_size(op), None, ffi_p))) {
                xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
            } else {
                sym("fail")
            }
        } else if __xar_case_k == sym("ldr-rx") || __xar_case_k == sym("ldr-rw") || __xar_case_k == sym("ldr-rh") || __xar_case_k == sym("ldr-rb") || __xar_case_k == sym("ldrsw-rx") || __xar_case_k == sym("ldrsh-rx") || __xar_case_k == sym("ldrsb-rx") || __xar_case_k == sym("ldr-rd") || __xar_case_k == sym("ldr-rs") {
            let sz = xa_be_a64_leaf_ldst_size(op);
            if al_truthy(&(xa_be_leaf_prov_idx_ok_p(pt, pt.get(nth(2, ins)), pt.get(nth(3, ins)), 0, (if (nth(4, ins) == 1) { sz } else { 1 }), sz, None, ffi_p))) {
                xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
            } else {
                sym("fail")
            }
        } else if __xar_case_k == sym("str-x") || __xar_case_k == sym("str-w") || __xar_case_k == sym("str-h") || __xar_case_k == sym("str-b") || __xar_case_k == sym("stur-x") || __xar_case_k == sym("stur-w") || __xar_case_k == sym("stur-h") || __xar_case_k == sym("stur-b") || __xar_case_k == sym("str-d") || __xar_case_k == sym("str-s") || __xar_case_k == sym("stur-d") || __xar_case_k == sym("stur-s") {
            let tb = pt.get(nth(2, ins));
            let sz = xa_be_a64_leaf_ldst_size(op);
            let vtr = if (!(al_eq(op, sym("str-d")) ||
                    al_eq(op, sym("str-s")) ||
                    al_eq(op, sym("stur-d")) ||
                    al_eq(op, sym("stur-s")))) {
                xa_be_leaf_prov_tracked_p(pt.get(nth(1, ins)))
            } else {
                None
            };
            if ((!al_truthy(&(vtr))) &&
                al_truthy(&(xa_be_leaf_prov_mem_ok_p(pt, tb, nth(3, ins), sz, true, ffi_p)))) {
                if (pairp(tb) && al_eq(head(tb), sym("al"))) {
                    let lo = (nth(1, tb) + nth(3, ins));
                    xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                } else {
                    pt
                }
            } else {
                sym("fail")
            }
        } else if __xar_case_k == sym("str-rx") || __xar_case_k == sym("str-rw") || __xar_case_k == sym("str-rh") || __xar_case_k == sym("str-rb") || __xar_case_k == sym("str-rd") || __xar_case_k == sym("str-rs") {
            let tb = pt.get(nth(2, ins));
            let ti = pt.get(nth(3, ins));
            let sz = xa_be_a64_leaf_ldst_size(op);
            let sc = (if (nth(4, ins) == 1) { xa_be_a64_leaf_ldst_size(op) } else { 1 });
            let vtr = if (!(al_eq(op, sym("str-rd")) || al_eq(op, sym("str-rs")))) {
                xa_be_leaf_prov_tracked_p(pt.get(nth(1, ins)))
            } else {
                None
            };
            if ((!al_truthy(&(vtr))) &&
                al_truthy(&(xa_be_leaf_prov_idx_ok_p(pt, tb, ti, 0, sc, sz, true, ffi_p)))) {
                let al = (if (pairp(tb) && al_eq(head(tb), sym("al"))) { tb } else { (if (pairp(ti) && al_eq(head(ti), sym("al"))) { ti } else { None }) });
                let ot = (if al_eq(al, tb) { ti } else { tb });
                if al_truthy(&(al)) {
                    if (pairp(ot) && al_eq(head(ot), sym("k"))) {
                        let lo = (nth(1, al) + (tail(ot) * (if al_eq(al, tb) { sc } else { 1 })));
                        xa_be_leaf_prov_clr_spills(pt, lo, (lo + sz), map_keys(pt))
                    } else {
                        xa_be_leaf_prov_clr_spills(pt, -1048576, 0, map_keys(pt))
                    }
                } else {
                    pt
                }
            } else {
                sym("fail")
            }
        } else if __xar_case_k == sym("ldp-off") || __xar_case_k == sym("stp-off") {
            let tb = pt.get(nth(3, ins));
            let sp = al_eq(op, sym("stp-off"));
            let bo = al_wrap((8 * nth(4, ins)));
            if (((!al_truthy(&(sp))) ||
                    ((!(al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(nth(1, ins))))))) &&
                        (!(al_truthy(&(xa_be_leaf_prov_tracked_p(pt.get(nth(2, ins))))))))) &&
                al_truthy(&(xa_be_leaf_prov_mem_ok_p(pt, tb, bo, 16, sp, ffi_p)))) {
                if al_truthy(&(sp)) {
                    if (pairp(tb) && al_eq(head(tb), sym("al"))) {
                        let lo = (nth(1, tb) + bo);
                        xa_be_leaf_prov_clr_spills(pt, lo, (lo + 16), map_keys(pt))
                    } else {
                        pt
                    }
                } else {
                    xa_be_leaf_prov_kill_ws(pt, xa_be_a64_leaf_gw(ins), None)
                }
            } else {
                sym("fail")
            }
        } else {
            xa_be_leaf_prov_kill(pt, ins, "aarch64")
        }
    }
}

/// Worklist CFG fixpoint walk returning converged provenance map `pc -> pt`, or `'fail` on any provenance violation.
pub fn xa_be_leaf_prov_walk(code: Val, lbls: Val, wl: Val, seen: Val, isa: Val, ffi_p: Val, al_sz: Val, hi: Val, ra_s: Val, bail: Val) -> Val {
    if wl.is_none() {
        seen
    } else {
        let pc = head(head(wl));
        let inc = tail(head(wl));
        let rest = tail(wl);
        let old = seen.get(pc);
        let pt = (if old.is_none() { inc } else { xa_be_leaf_prov_meet(old, inc) });
        if (pc.is_none() || (pc >= code.len())) {
            sym("fail")
        } else if ((!old.is_none()) && al_truthy(&(xa_be_leaf_prov_eq_p(pt, old)))) {
            xa_be_leaf_prov_walk(code, lbls, rest, seen, isa, ffi_p, al_sz, hi, ra_s, bail)
        } else {
            let ins = al_vec_ref(code, pc);
            let nx = if (isa == "x86-64") {
                xa_be_leaf_prov_step_x64(ins, pt, ffi_p, al_sz, hi)
            } else {
                xa_be_leaf_prov_step_a64(ins, pt, ffi_p, al_sz, hi, ra_s)
            };
            let l = xa_be_leaf_mir_br_lbl(ins, isa);
            let bp = ((!l.is_none()) && (!(al_truthy(&(xa_be_leaf_bail_any_p(l, bail))))));
            let term = xa_be_leaf_mir_term_p(ins, isa);
            let tgt = (if al_truthy(&(bp)) { lbls.get(l) } else { None });
            let seen1 = map_put(seen, pc, pt);
            if (al_eq(nx, sym("fail")) || (al_truthy(&(bp)) && tgt.is_none())) {
                sym("fail")
            } else {
                let w1 = (if al_truthy(&(term)) { rest } else { cons(cons(al_wrap((pc + 1)), nx), rest) });
                let w2 = (if al_truthy(&(bp)) { cons(cons(tgt, nx), w1) } else { w1 });
                xa_be_leaf_prov_walk(code, lbls, w2, seen1, isa, ffi_p, al_sz, hi, ra_s, bail)
            }
        }
    }
}

/// Return converged MIR provenance map `pc -> pt` for `'ro`/`'al` modes (nil for `nil`/`t`, `'fail` on violation).
pub fn xa_be_leaf_prov_map(code: Val, isa: Val, mem_mode: Val, hi: Val, ra_s: Val, bail: Val) -> Val {
    if al_eq(mem_mode, sym("bad-al")) {
        sym("fail")
    } else if (mem_mode.is_none() || al_eq(mem_mode, true)) {
        None
    } else {
        let lbls = xa_be_leaf_mir_labels(code, 0, (if (isa == "x86-64") { 0 } else { sym("lbl") }), HashMap::new());
        xa_be_leaf_prov_walk(code, lbls, vec![cons(0, HashMap::new())], HashMap::new(), isa, xa_be_leaf_mm_ffi_p(mem_mode), xa_be_leaf_mm_al_sz(mem_mode), hi, ra_s, bail)
    }
}

/// Entry point for MIR memory-provenance verification (skipped in O(1) when `mem-mode` is `nil` or pure-FFI `t`).
pub fn xa_be_leaf_mir_mem_prov_ok_p(body: Val, isa: Val, mem_mode: Val, hi: Val, ra_s: Val, bail: Val) -> Val {
    (!(al_eq(xa_be_leaf_prov_map(xa_air_list_to_vec(body), isa, mem_mode, hi, ra_s, bail), sym("fail"))))
}

/// Clone and verify a compiled x86-64 unified leaf body with optional RA spill unframing and Wave 4A-3 `stk-desc`
/// (or `#(stk-ro homes ro-lbls)`). Returns `#(body tier cs spill h)` or nil.
pub fn xa_be_x64_leaf_clone_u_ex(u_ir: Val, flbl: Val, c_sym: Val, fixr: Val, win64_p: Val, cs_p: Val, mem_p: Val, spill_p: Val, stk_desc0: Val) -> Val {
    let srp = (vecp(stk_desc0) && ((stk_desc0.len() >= 3) && al_eq(stk_desc0[0], sym("stk-ro"))));
    let stk_desc = (if al_truthy(&(srp)) { stk_desc0[1] } else { stk_desc0 });
    let ro_lbls = (if al_truthy(&(srp)) { stk_desc0[2] } else { None });
    let ro_err_p = if al_truthy(&(srp)) {
        (if (stk_desc0.len() >= 4) { stk_desc0[3] } else { None })
    } else {
        None
    };
    let ir = xa_norm_insts(u_ir);
    let b0 = xa_be_leaf_bail_lbl(c_sym);
    let bail = xa_be_leaf_bail_pair(c_sym, ro_err_p);
    let stk_p = pairp(stk_desc);
    let ro_p = (mapp(ro_lbls) && (ro_lbls.len() > 0));
    let uf = if (pairp(ir) && (head(ir) == vec![0, flbl])) {
        xa_be_x64_leaf_ra_unframe(xa_be_x64_leaf_strip_gs224(xa_be_x64_leaf_strip_dbg(tail(ir), None), None))
    } else {
        sym("fail")
    };
    let body0 = if (al_eq(uf, sym("fail")) || ((!al_truthy(&(spill_p))) && (!al_truthy(&(stk_p))) && (uf[2] > 0))) {
        sym("fail")
    } else {
        uf[0]
    };
    let mo = (if al_eq(uf, sym("fail")) { mem_p } else { (if ((uf[2] > 0) || al_truthy(&(stk_p)) || al_truthy(&(ro_p))) { vec![mem_p, al_wrap((0 - al_wrap((uf[1] + uf[2])))), al_wrap((0 - uf[1])), stk_desc, ro_lbls] } else { mem_p }) });
    let lm0 = if al_eq(body0, sym("fail")) {
        sym("fail")
    } else {
        xa_be_x64_leaf_label_map(
            body0,
            flbl,
            concat(".Llf_", concat(c_sym, "_")),
            HashMap::new(),
            HashMap::new()
        )
    };
    let lm = (if (al_eq(lm0, sym("fail")) ||
        lm0.contains_key(b0) ||
        (al_truthy(&(ro_err_p)) && lm0.contains_key(tail(bail)))) { sym("fail") } else { (if pairp(bail) { map_put(map_put(lm0, head(bail), head(bail)), tail(bail), tail(bail)) } else { map_put(lm0, bail, bail) }) });
    let tails = if al_eq(lm, sym("fail")) {
        None
    } else {
        {
            let t0 = xa_be_x64_leaf_label_tails(body0, HashMap::new());
            let v = vec![vec![21]];
            if pairp(bail) {
                map_put(map_put(t0, head(bail), v), tail(bail), v)
            } else {
                map_put(t0, bail, v)
            }
        }
    };
    let sh = if (al_eq(lm, sym("fail")) || al_truthy(&(xa_be_x64_leaf_refs_p(body0, flbl)))) {
        sym("fail")
    } else {
        xa_be_x64_leaf_strip_head(body0, fixr, None, None, tails)
    };
    let body = (if al_eq(sh, sym("fail")) { sym("fail") } else { tail(sh) });
    let blks = (if al_eq(body, sym("fail")) { None } else { xa_be_x64_leaf_split(body, flbl, None, None) });
    let seen = if al_eq(body, sym("fail")) {
        sym("fail")
    } else {
        xa_be_x64_leaf_u_reach(vec![flbl], xa_be_x64_leaf_blk_map(blks, HashMap::new()), xa_be_x64_leaf_next_map(blks, HashMap::new()), lm, bail, HashMap::new())
    };
    let rmask = xa_be_x64_leaf_rmask(win64_p, cs_p);
    let r = if al_eq(seen, sym("fail")) {
        sym("fail")
    } else {
        xa_be_x64_leaf_u_emit_blks(blks, seen, map_put(lm, flbl, concat(".Lleaf_", c_sym)), rmask, win64_p, mo, None, 0)
    };
    let fwd = (if al_eq(r, sym("fail")) { None } else { reverse(head(r)) });
    let mneg = if (al_truthy(&(stk_p)) && (!(al_eq(r, sym("fail"))))) {
        xa_be_x64_leaf_min_neg_rbp(fwd, 0)
    } else {
        0
    };
    let spill1 = (if (!al_truthy(&(stk_p))) { (if al_eq(uf, sym("fail")) { 0 } else { uf[2] }) } else { (if (mneg < 0) { al_wrap((al_wrap((0 - uf[1])) - mneg)) } else { 0 }) });
    let h1 = (if (!al_truthy(&(stk_p))) { (if al_eq(uf, sym("fail")) { 0 } else { uf[1] }) } else { (if (mneg < 0) { uf[1] } else { 0 }) });
    if ((!(al_eq(r, sym("fail")))) &&
        (al_truthy(&(spill_p)) || (spill1 == 0)) &&
        al_truthy(&(xa_be_x64_leaf_ends_p(head(r)))) &&
        al_truthy(&(xa_be_leaf_mir_mem_prov_ok_p(fwd, "x86-64", mem_p, al_wrap((0 - uf[1])), 0, bail))) &&
        ((!al_truthy(&(head(sh)))) ||
            al_truthy(&(xa_be_x64_leaf_r11_dead_p(
                fwd,
                11,
                {
                    let t0 = xa_be_x64_leaf_label_tails(fwd, HashMap::new());
                    let v = vec![vec![21]];
                    if pairp(bail) {
                        map_put(map_put(t0, head(bail), v), tail(bail), v)
                    } else {
                        map_put(t0, bail, v)
                    }
                },
                HashMap::new()
            ))))) {
        vec![
            fwd,
            (if (xa_be_leaf_bail_refs(fwd, bail, 0) > 0) { 2 } else { 1 }),
            xa_be_leaf_used_cs((if al_truthy(&(win64_p)) { vec![3, 6, 7, 12, 13, 14, 15] } else { vec![3, 12, 13, 14, 15] }), tail(r), None),
            spill1,
            h1
        ]
    } else {
        None
    }
}

/// True when every parameter has an admitted leaf C type (`i64`/`int`/`u64`/`c-ptr`/`i32`/`u32`/`bool`/`f64`).
pub fn xa_be_leaf_c_params_ok_p(params: Val) -> Val {
    if params.is_none() {
        true
    } else if al_truthy(&({
        let fty = xa_be_x64_param_fty(head(params));
        if (fty == "f64") {
            true
        } else {
            (if (fty == "bool") { true } else { xa_be_x64_leaf_int_fty_p(fty) })
        }
    })) {
        xa_be_leaf_c_params_ok_p(tail(params))
    } else {
        None
    }
}

/// Unified x86-64 signature gate (Sections 3.1, 3.8): admits register-only signatures AND framed C-stack
/// signatures up to 16 total parameters via `xa-ffi-classify-args`.
pub fn xa_be_x64_leaf_u_sig_p(params: Val, ret_ty: Val, win64_p: Val) -> Val {
    if ((ret_ty == "i64") ||
            (ret_ty == "int") ||
            (ret_ty == "u64") ||
            (ret_ty == "i32") ||
            (ret_ty == "u32") ||
            (ret_ty == "bool") ||
            (ret_ty == "void") ||
            (ret_ty == "f64")) {
        if al_truthy(&(xa_be_leaf_c_params_ok_p(params))) {
            al_or(xa_be_x64_leaf_sig_ok_td_p(params, "i64", win64_p, 0, 0), || (xa_list_len(params) <= 16))
        } else {
            None
        }
    } else {
        None
    }
}

/// Wave 4A-3 `"leaf-c-abi"` entry parameter split on x86-64 driven by `xa-ffi-classify-args`:
/// returns `(list reg-pairs stk-loads)` where each `stk-loads` item is `(list slot sz tag loc)`.
pub fn xa_be_x64_leaf_cabi_split(params: Val, cls_list: Val, tags: Val, loc_map: Val, vmap: Val, live_m: Val, win64_p: Val, reg_pairs: Val, stk_loads: Val) -> Val {
    if (params.is_none() || cls_list.is_none() || tags.is_none()) {
        vec![reverse(reg_pairs), reverse(stk_loads)]
    } else {
        let p = head(params);
        let e = head(cls_list);
        let tg = head(tags);
        let cls = nth(1, e);
        let slot = nth(2, e);
        let sz = nth(3, e);
        let vid0 = xa_air_ra_vmap_get(vmap, xa_air_v_param_name(p));
        let vid = (if vid0.is_none() { -1 } else { vid0 });
        let live_p = (if (vid >= 0) { xa_be_x64_live_vid_p(live_m, vid) } else { None });
        let loc = (if al_truthy(&(live_p)) { loc_map.get(vid) } else { None });
        if (cls == "gpr") {
            let src = nth(
                slot,
                if al_truthy(&(win64_p)) {
                    vec!["rcx", "rdx", "r8", "r9"]
                } else {
                    vec!["rdi", "rsi", "rdx", "rcx", "r8", "r9"]
                }
            );
            xa_be_x64_leaf_cabi_split(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, win64_p, (if loc.is_none() { reg_pairs } else { cons(cons(loc, src), reg_pairs) }), stk_loads)
        } else if (cls == "fpr") {
            let src = nth(slot, vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5", "xmm6", "xmm7"]);
            xa_be_x64_leaf_cabi_split(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, win64_p, (if loc.is_none() { reg_pairs } else { cons(cons(loc, src), reg_pairs) }), stk_loads)
        } else if (cls == "stack") {
            xa_be_x64_leaf_cabi_split(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, win64_p, reg_pairs, (if loc.is_none() { stk_loads } else { cons(vec![slot, sz, tg, loc], stk_loads) }))
        } else {
            panic!("{}", concat("x64 leaf-c-abi: unexpected arg class: ", cls.to_string()));
        }
    }
}

/// Emit read-only per-tag caller-stack loads `[rbp + 16 + slot]` for Wave 4A-3 `"leaf-c-abi"` (Sections 3.4, 3.5, 3.8).
pub fn xa_be_x64_leaf_cabi_load_stk(stk_loads: Val, fr: Val, st: Val) -> Val {
    if stk_loads.is_none() {
        st
    } else {
        let it = head(stk_loads);
        let slot = nth(0, it);
        let tg = nth(2, it);
        let xloc = xa_be_x64_resolve_loc(nth(3, it), fr);
        let disp = al_wrap((16 + slot));
        let gpr_p = al_eq(head(xloc), sym("gpr"));
        let xmm_p = al_eq(head(xloc), sym("xmm"));
        let r = (if al_truthy(&(gpr_p)) { tail(xloc) } else { 11 });
        let st1 = (if (tg == "raw-f64") { if al_truthy(&(xmm_p)) {
            xa_be_x64_emit(vec![95, tail(xloc), 5, disp], st)
        } else {
            {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![2, 11, 5, disp], __th_1);
                xa_be_x64_store_gpr(xloc, 11, __th_2)
            }
        } } else { (if (tg == "raw-i32") { {
            let s0 = {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![135, 11, 5, disp], __th_1);
                let __th_3 = xa_be_x64_emit(vec![145, 32, r, 11], __th_2);
                xa_be_x64_emit(vec![34, r, 3], __th_3)
            };
            if al_truthy(&(gpr_p)) {
                s0
            } else {
                xa_be_x64_store_gpr(xloc, 11, s0)
            }
        } } else { (if (tg == "raw-u32") { {
            let s0 = {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![135, r, 5, disp], __th_1);
                xa_be_x64_emit(vec![34, r, 3], __th_2)
            };
            if al_truthy(&(gpr_p)) {
                s0
            } else {
                xa_be_x64_store_gpr(xloc, 11, s0)
            }
        } } else { (if (tg == "raw-bool") { {
            let s0 = {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![38, r, 5, disp], __th_1);
                let __th_3 = xa_be_x64_emit(vec![28, r, r], __th_2);
                let __th_4 = xa_be_x64_emit(vec![140, "ne", r], __th_3);
                xa_be_x64_emit(vec![141, r], __th_4)
            };
            if al_truthy(&(gpr_p)) {
                s0
            } else {
                xa_be_x64_store_gpr(xloc, 11, s0)
            }
        } } else { (if ((tg == "raw-u64-mod") || (tg == "raw-ptr56")) { {
            let s0 = xa_be_x64_emit(vec![2, r, 5, disp], st);
            if al_truthy(&(gpr_p)) {
                s0
            } else {
                xa_be_x64_store_gpr(xloc, 11, s0)
            }
        } } else { {
            let s0 = {
                let __th_1 = st;
                let __th_2 = xa_be_x64_emit(vec![2, r, 5, disp], __th_1);
                xa_be_x64_emit(vec![34, r, 3], __th_2)
            };
            if al_truthy(&(gpr_p)) {
                s0
            } else {
                xa_be_x64_store_gpr(xloc, 11, s0)
            }
        } }) }) }) }) });
        xa_be_x64_leaf_cabi_load_stk(tail(stk_loads), fr, st1)
    }
}

/// Emit x86-64 `"leaf-c-abi"` entry parameter copies: register parcopy first, then read-only `[rbp + 16 + slot]` loads.
pub fn xa_be_x64_emit_entry_params_leaf_c_abi(air_fn: Val, ra_res: Val, loc_map: Val, vmap: Val, fr: Val, target: Val, clo_self_vids: Val, plan: Val, st: Val) -> Val {
    let params = xa_air_fn_params(air_fn);
    let live_m = xa_be_x64_fr_live_m(fr);
    let win64_p = xa_tgt_win64_abi_p(plan[3]);
    let sp = xa_be_x64_leaf_cabi_split(params, plan[1], plan[2], loc_map, vmap, live_m, win64_p, None, None);
    let reg_pairs = xa_append_fast(nth(0, sp), xa_be_x64_clo_self_pairs(clo_self_vids, loc_map, live_m, None));
    let movs = (if reg_pairs.is_none() { None } else { xa_be_x64_resolve_parcopy_fr(reg_pairs, fr) });
    if (pairp(movs) && al_eq(head(movs), sym("err"))) {
        panic!("{}", concat("x64 leaf-c-abi parcopy error: ", nth(1, movs)));
    } else {
        let __th_1 = st;
        let __th_2 = xa_be_x64_emit_parcopy_movs(movs, fr, __th_1);
        xa_be_x64_leaf_cabi_load_stk(nth(1, sp), fr, __th_2)
    }
}

/// Build the initial caller-stack descriptor `(disp tag sz home)` from exact RA locations for a `"leaf-c-abi"` clone:
/// `'dead`, `(gpr . id)`, `(fpr . id)`, or `(mem . ra-off)` (never erased to `'reg`).
pub fn xa_be_x64_leaf_param_homes(air_fn: Val, plan: Val, loc_map: Val, vmap: Val, fr: Val) -> Val {
    xa_be_x64_leaf_param_homes_loop(xa_air_fn_params(air_fn), plan[1], plan[2], loc_map, vmap, xa_be_x64_fr_live_m(fr), fr, None)
}

pub fn xa_be_x64_leaf_param_homes_loop(params: Val, cls_list: Val, tags: Val, loc_map: Val, vmap: Val, live_m: Val, fr: Val, acc: Val) -> Val {
    if (params.is_none() || cls_list.is_none() || tags.is_none()) {
        reverse(acc)
    } else {
        let e = head(cls_list);
        let tg = head(tags);
        if (!(nth(1, e) == "stack")) {
            xa_be_x64_leaf_param_homes_loop(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, fr, acc)
        } else {
            let vid0 = xa_air_ra_vmap_get(vmap, xa_air_v_param_name(head(params)));
            let vid = (if vid0.is_none() { -1 } else { vid0 });
            let loc = if ((vid >= 0) && al_truthy(&(xa_be_x64_live_vid_p(live_m, vid)))) {
                loc_map.get(vid)
            } else {
                None
            };
            let xloc = (if loc.is_none() { None } else { xa_be_x64_resolve_loc(loc, fr) });
            let home = (if xloc.is_none() { sym("dead") } else { (if al_eq(head(xloc), sym("mem")) { cons(sym("mem"), tail(xloc)) } else { (if al_eq(head(xloc), sym("gpr")) { cons(sym("gpr"), tail(xloc)) } else { (if al_eq(head(xloc), sym("xmm")) { cons(sym("fpr"), tail(xloc)) } else { sym("bad") }) }) }) });
            xa_be_x64_leaf_param_homes_loop(tail(params), tail(cls_list), tail(tags), loc_map, vmap, live_m, fr, cons(vec![al_wrap((16 + nth(2, e))), tg, nth(3, e), home], acc))
        }
    }
}

/// Raw-argument register list `(kind . reg)` for Tier-2 `arg_save`, driven by `cls-list` (never saves `"stack"` slots).
pub fn xa_be_x64_leaf_arg_regs_cls(cls_list: Val, win64_p: Val, acc: Val) -> Val {
    if cls_list.is_none() {
        reverse(acc)
    } else {
        let e = head(cls_list);
        let cls = nth(1, e);
        let slot = nth(2, e);
        xa_be_x64_leaf_arg_regs_cls(tail(cls_list), win64_p, (if (cls == "gpr") { cons(
            cons(
                sym("g"),
                nth(slot, (if al_truthy(&(win64_p)) { vec![1, 2, 8, 9] } else { vec![7, 6, 2, 1, 8, 9] }))
            ),
            acc
        ) } else { (if (cls == "fpr") { cons(cons(sym("f"), slot), acc) } else { acc }) }))
    }
}

/// Register-passed tagged fixnum GPRs from `cls-list` and `tags` (excludes `"fpr"` and `"stack"` entries).
pub fn xa_be_x64_leaf_fix_regs_cls(cls_list: Val, tags: Val, win64_p: Val, acc: Val) -> Val {
    if (cls_list.is_none() || tags.is_none()) {
        acc
    } else {
        let e = head(cls_list);
        let tg = head(tags);
        let regs = (if al_truthy(&(win64_p)) { vec![1, 2, 8, 9] } else { vec![7, 6, 2, 1, 8, 9] });
        xa_be_x64_leaf_fix_regs_cls(tail(cls_list), tail(tags), win64_p, if ((nth(1, e) == "gpr") &&
                ((tg == "tagged-61-signed") ||
                    (tg == "tagged-60-unsigned") ||
                    (tg == "tagged-56-ptr") ||
                    (tg == "raw-i32") ||
                    (tg == "raw-u32"))) {
            cons(nth(nth(2, e), regs), acc)
        } else {
            acc
        })
    }
}

/// Count `tagged-61-signed` parameters in `tags` (for 2^60 bias amortization).
pub fn xa_be_leaf_cnt_tag61(tags: Val, n: Val) -> Val {
    if tags.is_none() {
        n
    } else if (head(tags) == "tagged-61-signed") {
        xa_be_leaf_cnt_tag61(tail(tags), al_wrap((n + 1)))
    } else {
        xa_be_leaf_cnt_tag61(tail(tags), n)
    }
}

/// Classifier-driven x86-64 `c-sym` entry checks (register GPRs and read-only `[rsp + 8 + slot]` stack args) onto
/// reversed `acc`, branching `jne l-slow` immediately on failure while preserving `r11`, `rsp`, and all arg regs.
pub fn xa_be_x64_leaf_chk_cls(cls_list: Val, tags: Val, win64_p: Val, l_slow: Val, acc: Val) -> Val {
    let use_bias = (xa_be_leaf_cnt_tag61(tags, 0) >= 2);
    let a0 = (if al_truthy(&(use_bias)) { cons(vec![4, 10, 1152921504606846976], acc) } else { acc });
    xa_be_x64_leaf_chk_cls_loop(cls_list, tags, win64_p, l_slow, use_bias, a0)
}

pub fn xa_be_x64_leaf_chk_cls_loop(cls_list: Val, tags: Val, win64_p: Val, l_slow: Val, use_bias: Val, acc: Val) -> Val {
    if (cls_list.is_none() || tags.is_none()) {
        acc
    } else {
        let e = head(cls_list);
        let cls = nth(1, e);
        let slot = nth(2, e);
        let tg = head(tags);
        let regs = (if al_truthy(&(win64_p)) { vec![1, 2, 8, 9] } else { vec![7, 6, 2, 1, 8, 9] });
        let a1 = (if (cls == "gpr") { {
            let reg = nth(slot, regs);
            if (al_truthy(&(use_bias)) && (tg == "tagged-61-signed")) {
                let __th_1 = acc;
                let __th_2 = cons(vec![148, 0, reg, 10, 0, 0], __th_1);
                let __th_3 = cons(vec![35, 0, 61], __th_2);
                cons(vec![5, "ne", l_slow], __th_3)
            } else if (tg == "tagged-61-signed") {
                let __th_1 = acc;
                let __th_2 = cons(vec![1, 0, reg], __th_1);
                let __th_3 = cons(vec![34, 0, 3], __th_2);
                let __th_4 = cons(vec![36, 0, 3], __th_3);
                let __th_5 = cons(vec![27, 0, reg], __th_4);
                cons(vec![5, "ne", l_slow], __th_5)
            } else if ((tg == "tagged-60-unsigned") || (tg == "tagged-56-ptr") || (tg == "raw-ptr56")) {
                let __th_1 = acc;
                let __th_2 = cons(vec![1, 0, reg], __th_1);
                let __th_3 = cons(vec![35, 0, (if (tg == "tagged-60-unsigned") { 60 } else { 56 })], __th_2);
                cons(vec![5, "ne", l_slow], __th_3)
            } else {
                acc
            }
        } } else { (if (cls == "stack") { {
            let disp = al_wrap((8 + slot));
            if (al_truthy(&(use_bias)) && (tg == "tagged-61-signed")) {
                let __th_1 = acc;
                let __th_2 = cons(vec![2, 0, 4, disp], __th_1);
                let __th_3 = cons(vec![148, 0, 0, 10, 0, 0], __th_2);
                let __th_4 = cons(vec![35, 0, 61], __th_3);
                cons(vec![5, "ne", l_slow], __th_4)
            } else if (tg == "tagged-61-signed") {
                let __th_1 = acc;
                let __th_2 = cons(vec![2, 0, 4, disp], __th_1);
                let __th_3 = cons(vec![1, 10, 0], __th_2);
                let __th_4 = cons(vec![34, 10, 3], __th_3);
                let __th_5 = cons(vec![36, 10, 3], __th_4);
                let __th_6 = cons(vec![27, 10, 0], __th_5);
                cons(vec![5, "ne", l_slow], __th_6)
            } else if ((tg == "tagged-60-unsigned") || (tg == "tagged-56-ptr") || (tg == "raw-ptr56")) {
                let __th_1 = acc;
                let __th_2 = cons(vec![2, 0, 4, disp], __th_1);
                let __th_3 = cons(vec![35, 0, (if (tg == "tagged-60-unsigned") { 60 } else { 56 })], __th_2);
                cons(vec![5, "ne", l_slow], __th_3)
            } else {
                acc
            }
        } } else { acc }) });
        xa_be_x64_leaf_chk_cls_loop(tail(cls_list), tail(tags), win64_p, l_slow, use_bias, a1)
    }
}

/// Classifier-driven in-place register tagging for x86-64 `"leaf-c-abi"` (tags `"gpr"` regs in place; `"fpr"` and
/// `"stack"` entries are untouched).
pub fn xa_be_x64_leaf_tag_cls(cls_list: Val, tags: Val, win64_p: Val, acc: Val) -> Val {
    if (cls_list.is_none() || tags.is_none()) {
        acc
    } else {
        let e = head(cls_list);
        let tg = head(tags);
        let regs = (if al_truthy(&(win64_p)) { vec![1, 2, 8, 9] } else { vec![7, 6, 2, 1, 8, 9] });
        let a1 = if (!(nth(1, e) == "gpr")) {
            acc
        } else {
            {
                let reg = nth(nth(2, e), regs);
                if ((tg == "tagged-61-signed") || (tg == "tagged-60-unsigned") || (tg == "tagged-56-ptr")) {
                    cons(vec![34, reg, 3], acc)
                } else if ((tg == "raw-u64-mod") || (tg == "raw-ptr56")) {
                    acc
                } else if (tg == "raw-bool") {
                    let __th_1 = acc;
                    let __th_2 = cons(vec![141, reg], __th_1);
                    let __th_3 = cons(vec![28, reg, reg], __th_2);
                    let __th_4 = cons(vec![140, "ne", reg], __th_3);
                    cons(vec![141, reg], __th_4)
                } else if (tg == "raw-i32") {
                    cons(vec![34, reg, 3], cons(vec![145, 32, reg, reg], acc))
                } else if (tg == "raw-u32") {
                    cons(vec![34, reg, 3], cons(vec![56, reg, reg], acc))
                } else {
                    acc
                }
            }
        };
        xa_be_x64_leaf_tag_cls(tail(cls_list), tail(tags), win64_p, a1)
    }
}

/// Framed-leaf RA target: the volatile set first, then the allowed callee-saved GPRs as allocatable scratch (the leaf
/// template saves exactly the ones the body uses), rbp/rsp pinned; Win64 keeps xmm0..5 only.
pub fn xa_be_x64_leaf_ra_tgt_cs(win64_p: Val) -> Val {
    if al_truthy(&(win64_p)) {
        xa_air_ra_mk_target(
            "x86-64",
            None,
            None,
            vec!["rax", "rcx", "rdx", "r8", "r9", "r10", "rbx", "rsi", "rdi", "r12", "r13", "r14", "r15"],
            vec!["xmm0", "xmm1", "xmm2", "xmm3", "xmm4", "xmm5"],
            None,
            vec!["rbp", "rsp"],
            vec!["r11"],
            8,
            vec!["rcx", "rdx", "r8", "r9"],
            vec!["rax", "rdx", "rcx", "r8"]
        )
    } else {
        xa_air_ra_mk_target(
            "x86-64",
            None,
            None,
            vec!["rax", "rcx", "rdx", "rsi", "rdi", "r8", "r9", "r10", "rbx", "r12", "r13", "r14", "r15"],
            vec![
                "xmm0",
                "xmm1",
                "xmm2",
                "xmm3",
                "xmm4",
                "xmm5",
                "xmm6",
                "xmm7",
                "xmm8",
                "xmm9",
                "xmm10",
                "xmm11",
                "xmm12",
                "xmm13",
                "xmm14"
            ],
            None,
            vec!["rbp", "rsp"],
            vec!["r11", "xmm15"],
            8,
            vec!["rdi", "rsi", "rdx", "rcx", "r8", "r9"],
            vec!["rax", "rdx", "rcx", "r8"]
        )
    }
}

/// Compile lfn under the explicit clone context of c-sym with optional `"leaf-c-abi"` plan and verified `.rodata` map:
/// returns `(cons ir homes)` or nil (when `plan` is `(list 'plan-ro plan0 ro-names ro)`, enriches data-map with `.rodata`).
pub fn xa_be_x64_leaf_u_compile_plan(lfn: Val, flbl: Val, c_sym: Val, ra_tgt: Val, td: Val, plan: Val) -> Val {
    xa_be_x64_leaf_u_compile_plan_ex(lfn, flbl, c_sym, ra_tgt, td, plan, None)
}

/// Extended entry of `xa-be-x64-leaf-u-compile-plan` supporting `no-stk11-p` to suppress caller-stack `r11` spill
/// forwarding when `xa-be-x64-leaf-u-assemble` rejects scratch promotion.
pub fn xa_be_x64_leaf_u_compile_plan_ex(lfn: Val, flbl: Val, c_sym: Val, ra_tgt: Val, td: Val, plan: Val, no_stk11_p: Val) -> Val {
    let rp = (pairp(plan) && al_eq(head(plan), sym("plan-ro")));
    let p0 = (if al_truthy(&(rp)) { nth(1, plan) } else { plan });
    let rns = (if al_truthy(&(rp)) { nth(2, plan) } else { None });
    let ro = (if al_truthy(&(rp)) { nth(3, plan) } else { None });
    let rbl = (if (al_truthy(&(rp)) && (xa_list_len(plan) > 4)) { nth(4, plan) } else { None });
    let fm = map_put(HashMap::new(), xa_air_fn_name(lfn), vec![flbl, ""]);
    let dm0 = if (mapp(rbl) && (rbl.len() > 0)) {
        map_put(HashMap::new(), sym("xa-leaf-clone-ctx"), vec![sym("leaf-ctx"), c_sym, xa_be_leaf_bail_lbl(c_sym), p0, concat(".Lleaf_bail_ro_", c_sym), rbl])
    } else {
        xa_be_leaf_ctx_data_map(c_sym, p0)
    };
    let dm1 = xa_be_leaf_ro_add_dm(dm0, rns, ro);
    let dm = (if al_truthy(&(no_stk11_p)) { map_put(dm1, sym("xa-leaf-no-stk11-fwd"), true) } else { dm1 });
    let cr = xa_be_x64_compile_fn_ra_sv_td_nhr(
        xa_be_leaf_nojt_fn(lfn, None),
        fm,
        dm,
        xa_cmod_new(),
        None,
        true,
        ra_tgt,
        HashMap::new(),
        td,
        None,
        None
    );
    if (al_truthy(&(xa_air_err_p(cr))) || (!((xa_cmod_xcmdata(nth(1, tail(cr)))).is_none()))) {
        None
    } else {
        let meta = nth(2, tail(cr));
        let homes = (if (pairp(meta) && (xa_list_len(meta) > 5)) { nth(5, meta) } else { None });
        if pairp(rns) {
            vec![sym("ir-ro"), nth(0, tail(cr)), homes, xa_be_leaf_ro_sym_set(rns, HashMap::new())]
        } else {
            cons(nth(0, tail(cr)), homes)
        }
    }
}

/// True when some AIR instruction of f has an opcode in ops.
pub fn xa_be_leaf_fn_has_op_p(f: Val, ops: Val) -> Val {
    xa_be_leaf_has_op_blks(xa_air_fn_blocks(f), 0, ops)
}

pub fn xa_be_leaf_has_op_blks(bs: Val, i: Val, ops: Val) -> Val {
    if (i >= xa_air_v_nblks(bs)) {
        None
    } else if al_truthy(&(xa_be_leaf_has_op_insts(xa_air_blk_insts(xa_air_v_blk_at(bs, i)), 0, ops))) {
        true
    } else {
        xa_be_leaf_has_op_blks(bs, al_wrap((i + 1)), ops)
    }
}

pub fn xa_be_leaf_has_op_insts(xs: Val, i: Val, ops: Val) -> Val {
    if (i >= xa_air_v_ninsts(xs)) {
        None
    } else if al_truthy(&(xa_be_x64_leaf_in_p((xa_air_inst_op(xa_air_v_inst_at(xs, i))).to_string(), ops))) {
        true
    } else {
        xa_be_leaf_has_op_insts(xs, al_wrap((i + 1)), ops)
    }
}

/// Foreign-memory admission for the MIR allowlist (Section 3.3): true only when the clone performs foreign memory
/// ops through `l.i64.to.ptr` under the `ffi` capability and carries an address-capable C parameter tag.
/// `xa-be-leaf-mem-mode` combines this with read-only LUTs (`'ro`) and bounded `l.alloca` stack scratch (`'alloca` /
/// `'ffi . al-sz`) without granting foreign-memory or store permission to non-FFI clones.
pub fn xa_be_leaf_mem_ok_p(lfn: Val, tags: Val) -> Val {
    if al_truthy(&(xa_be_leaf_fn_has_op_p(lfn, vec!["l.i64.to.ptr"]))) {
        if al_truthy(&(xa_air_cap_allowed_p(xa_air_cap_bit("ffi"), xa_air_fn_caps(lfn)))) {
            xa_be_leaf_addr_tag_p(tags)
        } else {
            None
        }
    } else {
        None
    }
}

pub fn xa_be_leaf_fn_alloca_bytes(lfn: Val) -> Val {
    xa_be_leaf_al_blks(xa_air_fn_blocks(lfn), 0, 0, 0)
}

pub fn xa_be_leaf_al_blks(bs: Val, i: Val, k: Val, tot: Val) -> Val {
    if (tot > 2048) {
        -1
    } else if (i >= xa_air_v_nblks(bs)) {
        tot
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(bs, i));
        if (k >= xa_air_v_ninsts(is)) {
            xa_be_leaf_al_blks(bs, al_wrap((i + 1)), 0, tot)
        } else {
            let ins = xa_air_v_inst_at(is, k);
            let al_p = (xa_air_inst_op(ins).to_string() == "l.alloca");
            let a0 = (if al_truthy(&(al_p)) { xa_be_leaf_rw_arg(ins, 0) } else { None });
            let n = if (al_truthy(&(al_p)) &&
                    pairp(a0) &&
                    al_eq(head(a0), sym("imm-i")) &&
                    numberp(nth(1, a0)) &&
                    (!(f64p(nth(1, a0)))) &&
                    (nth(1, a0) >= 1) &&
                    (nth(1, a0) <= 2048)) {
                nth(1, a0)
            } else {
                0
            };
            if (al_truthy(&(al_p)) && (n == 0)) {
                -1
            } else {
                xa_be_leaf_al_blks(bs, i, al_wrap((k + 1)), (if (n > 0) { al_wrap((tot + xa_be_x64_align_up(n, 8))) } else { tot }))
            }
        }
    }
}

pub fn xa_be_leaf_mem_mode(lfn: Val, tags: Val, ro_names: Val) -> Val {
    let fmem = xa_be_leaf_mem_ok_p(lfn, tags);
    let al = xa_be_leaf_fn_alloca_bytes(lfn);
    if (al < 0) {
        sym("bad-al")
    } else if (al_truthy(&(fmem)) && (al > 0)) {
        cons(sym("ffi"), al)
    } else if (al_truthy(&(fmem)) && pairp(ro_names)) {
        sym("ffi-ro")
    } else if al_truthy(&(fmem)) {
        true
    } else if (al > 0) {
        cons(sym("alloca"), al)
    } else if pairp(ro_names) {
        sym("ro")
    } else {
        None
    }
}

pub fn xa_be_leaf_addr_tag_p(tags: Val) -> Val {
    if tags.is_none() {
        None
    } else if al_truthy(&({
        let tg = head(tags);
        (
            (tg == "tagged-56-ptr") ||
            (
                (tg == "raw-ptr56") ||
                ((tg == "tagged-61-signed") || ((tg == "tagged-60-unsigned") || (tg == "raw-u64-mod")))
            )
        )
    })) {
        true
    } else {
        xa_be_leaf_addr_tag_p(tail(tags))
    }
}

/// Clone the compiled body and run the independent MIR checks: division reaching-definition / reaching-flag proof FIRST
/// (matching each division by its identity tag to the validator's per-division witness record in wits, proving zero
/// `#DE` on every path), then prefix classification for Tier 2 (verified non-trapping divisions, proven private
/// `l.alloca`/`.rodata` ops, and validated `R8e` read-only integer loads stay replayable in PRE).
/// Returns `#(body tier cs spill h stk-desc div-ok mem-p ro-err-p)` with every division identity tag stripped, or nil.
pub fn xa_be_x64_leaf_u_clone_checked_ex(ir_h: Val, flbl: Val, c_sym: Val, fixr: Val, win64_p: Val, cs_p: Val, mem_p: Val, spill_p: Val, wits: Val) -> Val {
    let r3p = (pairp(ir_h) && al_eq(head(ir_h), sym("ir-ro")));
    let ir = (if al_truthy(&(r3p)) { nth(1, ir_h) } else { (if pairp(ir_h) { head(ir_h) } else { None }) });
    let homes = (if al_truthy(&(r3p)) { nth(2, ir_h) } else { (if pairp(ir_h) { tail(ir_h) } else { None }) });
    let ro_lbls = (if al_truthy(&(r3p)) { nth(3, ir_h) } else { None });
    let ro_err_p = (!xa_be_leaf_wits_ro_err_blks(wits).is_none());
    let sd = if (al_truthy(&(ro_lbls)) || al_truthy(&(ro_err_p))) {
        vec![sym("stk-ro"), homes, ro_lbls, ro_err_p]
    } else {
        homes
    };
    let bail = xa_be_leaf_bail_pair(c_sym, ro_err_p);
    let r = if ir.is_none() {
        None
    } else {
        xa_be_x64_leaf_clone_u_ex(ir, flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, sd)
    };
    let div_ok = (if (!r.is_none()) { xa_be_x64_leaf_div_ok_p(r[0], wits, fixr) } else { None });
    let fhi0 = (if (!r.is_none()) { al_wrap((0 - r[4])) } else { 0 });
    if (al_truthy(&(div_ok)) &&
        (pairp(homes) ||
            (r[1] == 1) ||
            al_truthy(&(xa_be_leaf_prefix_ok_ex3_p(
                xa_air_list_to_vec(r[0]),
                "x86-64",
                bail,
                None,
                -4096,
                fhi0,
                win64_p,
                true,
                mem_p,
                0,
                ro_err_p
            ))))) {
        vec![xa_be_leaf_strip_div_tags(r[0], None), r[1], r[2], r[3], r[4], homes, true, mem_p, ro_err_p]
    } else {
        None
    }
}

/// Unified x86-64 leaf of export d (target label flbl) for target td: `#(leaf-clone fast desc tier tags cls-list)`
/// where fast is the complete `xa_lf_fast_<c-sym>` instruction list, or nil to keep the general trampoline.
/// Wave 4A-3 stack-arg signatures compile strictly framed under `"leaf-c-abi"` (volatile target first, then cs).
/// Win64 Tier 2 is opt-in through `--win64-leaf-tier2` (Section 7.7, qualified live on Windows 11 build 22631); without
/// it a Win64 Tier-2 outcome declines. Its `N <= 1024 B` cap (swept live up to 1016 B) is enforced by
/// `xa-be-leaf-desc-ok-p`. A backend decline of a clone with untagging steps is retried without them; a Win64-default
/// Tier-2 refusal is retried only for an R9g-carrying untag script, as a backstop to the AIR-level strictly-better-tier
/// fallback in `xa-be-leaf-ub-finish-pick`. A clone with a loop-raw R14 step is compared against the base variant's
/// (`xa-be-leaf-pick-loopraw`).
pub fn xa_be_x64_leaf_u_try(d: Val, flbl: Val, idx: Val, td: Val) -> Val {
    let r = xa_be_x64_leaf_u_try_opt(d, flbl, idx, td, true);
    if al_truthy(&(xa_be_leaf_loopraw_retry_p(tail(r)))) {
        xa_be_leaf_pick_loopraw_td(
            head(r),
            xa_be_x64_leaf_u_try_fin(d, flbl, idx, td, xa_be_x64_leaf_u_try_opt_u(d, flbl, idx, td, sym("base"), tail(tail(r)))),
            td
        )
    } else {
        xa_be_x64_leaf_u_try_fin(d, flbl, idx, td, r)
    }
}

/// Finish a driver attempt r of `xa-be-x64-leaf-u-try-opt`: its clone, or the retry without untagging on a decline (a
/// Win64-default Tier-2 refusal only for an R9g-carrying script).
pub fn xa_be_x64_leaf_u_try_fin(d: Val, flbl: Val, idx: Val, td: Val, r: Val) -> Val {
    if al_eq(head(r), sym("t2-refused")) {
        if al_eq(tail(r), sym("r9g")) {
            xa_be_x64_leaf_u_try_plain(head(xa_be_x64_leaf_u_try_opt(d, flbl, idx, td, None)))
        } else {
            None
        }
    } else if (head(r).is_none() && al_truthy(&(tail(r)))) {
        xa_be_x64_leaf_u_try_plain(head(xa_be_x64_leaf_u_try_opt(d, flbl, idx, td, None)))
    } else {
        head(r)
    }
}

/// A no-untag attempt's clone, with the Win64 Tier-2 refusal marker mapped to nil.
pub fn xa_be_x64_leaf_u_try_plain(c: Val) -> Val {
    if al_eq(c, sym("t2-refused")) {
        None
    } else {
        c
    }
}

/// One driver attempt with the untagging passes enabled only when untag-p: `(clone . retry)`, clone nil on a backend
/// decline or 't2-refused when only the Win64 Tier-2 opt-in refused it, retry from
/// `xa-be-leaf-unbox-air-wits-mod-data-opt`. Declines of an untagged clone are retried without the untagging passes;
/// a Win64 Tier-2 refusal only when untagging also added an R9g bailout (otherwise the clone without it is Tier 2 too).
pub fn xa_be_x64_leaf_u_try_opt(d: Val, flbl: Val, idx: Val, td: Val, untag_p: Val) -> Val {
    xa_be_x64_leaf_u_try_opt_u(d, flbl, idx, td, untag_p, None)
}

/// The same attempt on the precomputed driver view pu of the unified pipeline when it is a list.
pub fn xa_be_x64_leaf_u_try_opt_u(d: Val, flbl: Val, idx: Val, td: Val, untag_p: Val, pu: Val) -> Val {
    let params = xa_ffi_exp_params(d);
    let ret_ty = xa_ffi_exp_ret(d).to_string();
    let c_sym = xa_ffi_exp_c_sym(d);
    let td0 = (if td.is_none() { xa_tgt_lookup("x86-64-linux") } else { td });
    let win64_p = xa_tgt_win64_abi_p(td0);
    let hit = (if idx.is_none() { None } else { idx.get(flbl) });
    let ok = if pairp(hit) {
        if al_truthy(&(xa_be_x64_leaf_u_sig_p(params, ret_ty, win64_p))) {
            (string_downcase(xa_air_fn_name(head(hit)).to_string()) == string_downcase(xa_ffi_exp_alien_fn(d).to_string()))
        } else {
            None
        }
    } else {
        None
    };
    let cls_list = (if al_truthy(&(ok)) { xa_ffi_classify_args(params, td0, 0) } else { None });
    let has_stk_p = (if al_truthy(&(ok)) { xa_be_leaf_cls_has_stack_p(cls_list) } else { None });
    let u = (if (!(al_truthy(&(ok)) && ((!al_truthy(&(has_stk_p))) || (xa_list_len(params) <= 16)))) { None } else { (if pairp(pu) { pu } else { xa_be_leaf_unbox_air_wits_mod_data_opt(
        head(hit),
        if al_truthy(&(xa_be_leaf_fn_has_calls_p(head(hit)))) {
            xa_be_leaf_idx_fn_map(idx)
        } else {
            None
        },
        params,
        ret_ty,
        xa_be_leaf_idx_mod_data(idx),
        untag_p
    ) }) });
    cons(
        if u.is_none() {
            None
        } else {
            {
                let lfn = xa_be_leaf_cse_fn(nth(0, u));
                let tags = nth(1, u);
                let wits = nth(2, u);
                let mdata = xa_be_leaf_idx_mod_data(idx);
                let ro = xa_be_leaf_md_ro(mdata);
                let ro_names = xa_be_leaf_fn_ro_lbls(lfn, mdata);
                let ro_err_blks = xa_be_leaf_wits_ro_err_blks(wits);
                let plan0 = (if al_truthy(&(has_stk_p)) { vec![sym("leaf-c-abi"), cls_list, tags, td0] } else { None });
                let plan = if (pairp(ro_names) || mapp(ro_err_blks)) {
                    vec![sym("plan-ro"), plan0, ro_names, ro, ro_err_blks]
                } else {
                    plan0
                };
                let eps = xa_be_leaf_entry_params(params, tags);
                let fixr = if al_truthy(&(has_stk_p)) {
                    xa_be_x64_leaf_fix_regs_cls(cls_list, tags, win64_p, None)
                } else {
                    xa_be_x64_leaf_fix_regs_tags(
                        eps,
                        (if al_truthy(&(win64_p)) { vec![1, 2, 8, 9] } else { vec![7, 6, 2, 1, 8, 9] }),
                        0,
                        None
                    )
                };
                let mem_p = xa_be_leaf_mem_mode(lfn, tags, ro_names);
                let vtgt = if al_truthy(&(win64_p)) {
                    xa_be_x64_leaf_ra_tgt_win64()
                } else {
                    xa_be_x64_leaf_ra_tgt_sysv()
                };
                let stk_cls = (if al_truthy(&(has_stk_p)) { cls_list } else { None });
                let a0 = xa_be_x64_leaf_u_try_stage(lfn, flbl, c_sym, vtgt, td, plan, fixr, win64_p, None, mem_p, None, wits, params, td0, tags, stk_cls);
                let a1 = if a0.is_none() {
                    xa_be_x64_leaf_u_try_stage(lfn, flbl, c_sym, xa_be_x64_leaf_ra_tgt_cs(win64_p), td, plan, fixr, win64_p, true, mem_p, true, wits, params, td0, tags, stk_cls)
                } else {
                    a0
                };
                if a1.is_none() {
                    xa_be_x64_leaf_u_try_stage(lfn, flbl, c_sym, vtgt, td, plan, fixr, win64_p, None, mem_p, true, wits, params, td0, tags, stk_cls)
                } else {
                    a1
                }
            }
        },
        xa_be_leaf_u_retry(u)
    )
}

/// Finish a checked x86-64 leaf clone `r` through Win64 Tier-2 opt-in and exact `xa-be-x64-leaf-u-assemble` acceptance.
// local
fn xa_be_x64_leaf_u_fin_r(r: Val, c_sym: Val, params: Val, td0: Val, tags: Val, stk_cls: Val, win64_p: Val) -> Val {
    if r.is_none() {
        None
    } else if (al_truthy(&(win64_p)) && (r[1] == 2) && (!al_truthy(&(xa_be_leaf_win64_t2_p(td0))))) {
        sym("t2-refused")
    } else {
        xa_be_x64_leaf_u_assemble(c_sym, params, r, td0, tags, stk_cls)
    }
}

/// Run one x86-64 leaf RA stage (`r0`/`r1`/`r2`) through exact `xa-be-x64-leaf-u-assemble` acceptance; on a spilling
/// caller-stack stage whose first attempt fails assembly (e.g. `xa-be-leaf-promo-walk` rejected `r11` promotion),
/// retry that stage with caller-stack `r11` spill forwarding suppressed (`no-stk11-p = t`).
// local
fn xa_be_x64_leaf_u_try_stage(lfn: Val, flbl: Val, c_sym: Val, ra_tgt: Val, td: Val, plan: Val, fixr: Val, win64_p: Val, cs_p: Val, mem_p: Val, spill_p: Val, wits: Val, params: Val, td0: Val, tags: Val, stk_cls: Val) -> Val {
    let r0 = xa_be_x64_leaf_u_clone_checked_ex(xa_be_x64_leaf_u_compile_plan_ex(lfn, flbl, c_sym, ra_tgt, td, plan, None), flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, wits);
    let a0 = xa_be_x64_leaf_u_fin_r(r0, c_sym, params, td0, tags, stk_cls, win64_p);
    if (!a0.is_none()) {
        a0
    } else if ((!stk_cls.is_none()) && al_truthy(&(spill_p))) {
        xa_be_x64_leaf_u_fin_r(xa_be_x64_leaf_u_clone_checked_ex(xa_be_x64_leaf_u_compile_plan_ex(lfn, flbl, c_sym, ra_tgt, td, plan, true), flbl, c_sym, fixr, win64_p, cs_p, mem_p, spill_p, wits), c_sym, params, td0, tags, stk_cls, win64_p)
    } else {
        None
    }
}

/// Win64 Tier-2 bailout leaves are opt-in (Section 7.7): true when the target descriptor's implementation chain carries
/// `"win64-leaf-tier2"`, which the object CLI adds for `--win64-leaf-tier2` (`xa-tgt-with-win64-leaf-tier2`).
pub fn xa_be_leaf_win64_t2_p(td: Val) -> Val {
    (if pairp(td) { xa_tgt_impl_has_p(nth(7, td), "win64-leaf-tier2") } else { None })
}

/// Build the descriptor and the `xa_lf_fast_<c-sym>` body from a checked clone result r, verify the caller-stack
/// prefix exception on the final remapped stream (Section 3.5) and the final-stream structural check;
/// returns `#(leaf-clone fast desc tier tags cls-list)` or nil.
pub fn xa_be_x64_leaf_u_assemble(c_sym: Val, params: Val, r: Val, td: Val, tags: Val, stk_cls: Val) -> Val {
    let win64_p = (if (!td.is_none()) { xa_tgt_win64_abi_p(td) } else { None });
    let abi = (if al_truthy(&(win64_p)) { "win64" } else { "sysv" });
    let tier = r[1];
    let raw_p = (tier == 2);
    let has_stk_p = (!stk_cls.is_none());
    let eps = xa_be_leaf_entry_params(params, tags);
    let args = if al_truthy(&(has_stk_p)) {
        xa_be_x64_leaf_arg_regs_cls(stk_cls, win64_p, None)
    } else {
        xa_be_x64_leaf_arg_regs(params, win64_p, 0, 0, 0, None)
    };
    let desc = xa_be_x64_leaf_mk_desc_ex(abi, r[2], raw_p, args, r[3], has_stk_p);
    let k = xa_list_len(r[2]);
    let ns = xa_list_len(xa_be_leaf_desc_saves(desc));
    let delta = al_wrap((r[4] - al_wrap((8 * al_wrap((k + ns))))));
    let body0 = r[0];
    let body1 = (if (r[3] > 0) { xa_be_x64_leaf_remap_spills(body0, delta, None) } else { body0 });
    let flo = al_wrap((0 - al_wrap((al_wrap((8 * k)) + xa_be_leaf_desc_n(desc)))));
    let fhi = al_wrap((0 - al_wrap((8 * al_wrap((k + ns))))));
    let div_ok = (if (r.len() > 6) { r[6] } else { None });
    let mem_m = (if (r.len() > 7) { r[7] } else { None });
    let ro_err_p = (if (r.len() > 8) { r[8] } else { None });
    let bail = xa_be_leaf_bail_pair(c_sym, ro_err_p);
    let stk_desc = if al_truthy(&(has_stk_p)) {
        xa_be_leaf_remap_stk_desc_body_ex(r[5], delta, body0, "x86-64", 11, (if al_truthy(&(raw_p)) { bail } else { None }))
    } else {
        None
    };
    let stk_ok = if (!al_truthy(&(has_stk_p))) {
        true
    } else {
        if al_truthy(&(xa_be_leaf_desc_framed_p(desc))) {
            if al_truthy(&(xa_be_leaf_stk_desc_matches_cls_p(stk_desc, stk_cls, tags))) {
                xa_be_leaf_prefix_ok_ex3_p(
                    xa_air_list_to_vec(body1),
                    "x86-64",
                    (if al_truthy(&(raw_p)) { bail } else { None }),
                    stk_desc,
                    flo,
                    fhi,
                    win64_p,
                    div_ok,
                    mem_m,
                    0,
                    ro_err_p
                )
            } else {
                None
            }
        } else {
            None
        }
    };
    let body2 = if (al_truthy(&(stk_ok)) && al_truthy(&(ro_err_p))) {
        xa_be_leaf_merge_ro_bail(body1, "x86-64", xa_be_leaf_bail_lbl(c_sym), concat(".Lleaf_bail_ro_", c_sym), None)
    } else {
        body1
    };
    let pack = (if (!al_truthy(&(raw_p))) { None } else { (if al_truthy(&(has_stk_p)) { reverse(xa_be_x64_leaf_tag_cls(stk_cls, tags, win64_p, None)) } else { reverse(xa_be_x64_leaf_tag_args_td(eps, 0, 0, 0, win64_p, None)) }) });
    let fast = xa_be_x64_leaf_fast_body(c_sym, body2, desc, tier, pack);
    if (al_truthy(&(stk_ok)) &&
        al_truthy(&(xa_be_leaf_desc_ok_p(desc, tier))) &&
        al_truthy(&(xa_be_x64_leaf_final_ok_p(fast, desc, tier, c_sym)))) {
        vec![sym("leaf-clone"), fast, desc, tier, tags, stk_cls]
    } else {
        None
    }
}

/// Final-stream structural check of `xa_lf_fast_<c-sym>` (Section 3.6): the exact prologue for a framed body, every
/// `ret` and the bailout `jmp xa_lf_slow_<c-sym>` IMMEDIATELY preceded by the exact epilogue (zero instructions in
/// between), the bailout label defined exactly once iff Tier 2 and named only by in-clone branches, no stack probe
/// (op 182), no branch to an undefined label, and nothing but the frame code touching rsp/rbp (the allowlist already
/// excluded both from the clone body).
pub fn xa_be_x64_leaf_final_ok_p(fast: Val, d: Val, tier: Val, c_sym: Val) -> Val {
    let code = xa_air_list_to_vec(fast);
    let lbls = xa_be_leaf_mir_labels(code, 0, 0, HashMap::new());
    let bail = xa_be_leaf_bail_lbl(c_sym);
    let slow = xa_be_leaf_slow_lbl(c_sym);
    let pro = (if al_truthy(&(xa_be_leaf_desc_framed_p(d))) { xa_be_x64_leaf_prologue(d) } else { None });
    let epi_n = al_wrap((xa_list_len(xa_be_leaf_desc_cs(d)) + (if (xa_be_leaf_desc_n(d) > 0) { 2 } else { 1 })));
    if (code[0] == vec![0, xa_be_leaf_fast_lbl(c_sym)]) {
        if al_truthy(&(xa_be_leaf_mir_cap_ok_p(fast, 0))) {
            if al_truthy(&(xa_be_leaf_prefix_eq_p(code, 1, pro))) {
                if al_truthy(&((if (tier == 2) { lbls.contains_key(bail) } else { (!lbls.contains_key(bail)) }))) {
                    xa_be_x64_leaf_final_scan(code, 0, lbls, d, epi_n, bail, slow)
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

/// Section 6.3 per-export MIR cap (Sol R1 C4): the complete `xa_lf_fast_<c-sym>` body AFTER frame expansion (prologue,
/// Tier-2 raw saves and packing, clone, epilogues, bailout stub) holds at most 2048 MIR instructions, labels excluded
/// (alignment padding counts). Separate from the 2048-byte RA spill bound.
pub fn xa_be_leaf_mir_max() -> Val {
    2048
}

pub fn xa_be_leaf_mir_cap_ok_p(fast: Val, n: Val) -> Val {
    if (n > xa_be_leaf_mir_max()) {
        None
    } else if fast.is_none() {
        true
    } else if (pairp(head(fast)) && ((head(head(fast)) == 0) || al_eq(head(head(fast)), sym("lbl")))) {
        xa_be_leaf_mir_cap_ok_p(tail(fast), n)
    } else {
        xa_be_leaf_mir_cap_ok_p(tail(fast), al_wrap((n + 1)))
    }
}

/// True when the instructions of code from index i begin with the list xs.
pub fn xa_be_leaf_prefix_eq_p(code: Val, i: Val, xs: Val) -> Val {
    if xs.is_none() {
        true
    } else if (i >= code.len()) {
        None
    } else if (al_vec_ref(code, i) == head(xs)) {
        xa_be_leaf_prefix_eq_p(code, al_wrap((i + 1)), tail(xs))
    } else {
        None
    }
}

/// Walk the fast body: branches resolve to defined labels (or the slow symbol from the stub), no op 182, and each
/// `ret` / `jmp slow` of a framed body sits right after the exact epilogue of length epi-n.
pub fn xa_be_x64_leaf_final_scan(code: Val, i: Val, lbls: Val, d: Val, epi_n: Val, bail: Val, slow: Val) -> Val {
    if (i >= code.len()) {
        true
    } else {
        let ins = al_vec_ref(code, i);
        let op = head(ins);
        let l = xa_be_leaf_mir_br_lbl(ins, "x86-64");
        if (!(op == 182)) {
            if (l.is_none() || lbls.contains_key(l) || ((l == slow) && (op == 7))) {
                if al_truthy(&(if (al_truthy(&(xa_be_leaf_desc_framed_p(d))) && ((op == 21) || ((op == 7) && (l == slow)))) {
                        if (i >= epi_n) {
                            if al_truthy(&(xa_be_leaf_prefix_eq_p(code, al_wrap((i - epi_n)), xa_be_x64_leaf_epilogue(d, ins)))) {
                                xa_be_x64_leaf_epi_indep_p(code, al_wrap((i - 1)), xa_be_x64_leaf_code_pushes(code, 3, None), xa_be_x64_leaf_code_alloc(code))
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        (!((op == 7) && (l == slow)))
                    })) {
                    xa_be_x64_leaf_final_scan(code, al_wrap((i + 1)), lbls, d, epi_n, bail, slow)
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

/// Assemble the three-symbol x86-64 leaf of export c-sym (Section 3.6): `c-sym` (frameless guard: the RIP-relative
/// `rt_lib_init_state` load first, then each per-tag entry check ending in its own flag-setting op and `jne
/// xa_lf_slow_<c-sym>`, so an argument that fails its entry check leaves after that check alone (the Section 6.3
/// forced-slow no-regression rule), then `init_state ^ 1`, `rt_lib_err_active`, and the `rt_lib_init_errbuf` byte OR-ed
/// into r11 with the final `jne`; the checks use r11/r10/rax/r9 (r9 only on SysV) and never touch an argument register;
/// Tier 1 then packs the arguments), `xa_lf_fast_<c-sym>` (the clone record's fast body), and `xa_lf_slow_<c-sym>` (the
/// general trampoline), contiguous and in that order.
pub fn xa_be_x64_leaf_emit_tramp3(c_sym: Val, alien_fn: Val, params: Val, ret_ty: Val, on_err: Val, cl: Val, td: Val, tags: Val) -> Val {
    let eps = xa_be_leaf_entry_params(params, tags);
    let win64_p = (if (!td.is_none()) { xa_tgt_win64_abi_p(td) } else { None });
    let tc_r15_p = (if (!td.is_none()) { xa_tgt_tc_r15_p(td) } else { None });
    let l_slow = xa_be_leaf_slow_lbl(c_sym);
    let raw_p = xa_be_leaf_desc_raw_p(cl[2]);
    let stk_cls = (if (cl.len() > 5) { cl[5] } else { None });
    let slow0 = if al_truthy(&(win64_p)) {
        xa_be_x64_emit_export_c_tramp_win64_err(c_sym, alien_fn, params, ret_ty, on_err)
    } else {
        xa_be_x64_emit_export_c_tramp_sysv_v2_opt(c_sym, alien_fn, params, ret_ty, tc_r15_p, on_err, true)
    };
    let g0 = {
        let __th_1 = vec![vec![0, c_sym], vec![51]];
        cons(vec![16, 11, "rt_lib_init_state"], __th_1)
    };
    let ga = if (!stk_cls.is_none()) {
        xa_be_x64_leaf_chk_cls(stk_cls, tags, win64_p, l_slow, g0)
    } else {
        xa_append_fast(
            xa_be_x64_leaf_g_early(xa_be_x64_leaf_chk_args_td(eps, win64_p, None), l_slow, None),
            g0
        )
    };
    let g1 = {
        let __th_1 = ga;
        let __th_2 = cons(vec![33, 11, 1], __th_1);
        let __th_3 = cons(vec![16, 0, "rt_lib_err_active"], __th_2);
        let __th_4 = cons(vec![25, 11, 0], __th_3);
        let __th_5 = cons(vec![16, 10, "rt_lib_init_errbuf"], __th_4);
        let __th_6 = cons(vec![31, 10, 255], __th_5);
        let __th_7 = cons(vec![25, 11, 10], __th_6);
        cons(vec![5, "ne", l_slow], __th_7)
    };
    let g2 = (if al_truthy(&(raw_p)) { g1 } else { (if (!stk_cls.is_none()) { xa_be_x64_leaf_tag_cls(stk_cls, tags, win64_p, g1) } else { xa_be_x64_leaf_tag_args_td(eps, 0, 0, 0, win64_p, g1) }) });
    if (head(slow0) == vec![0, c_sym]) {
        xa_rev_prepend(
            g2,
            cons(vec![51], xa_append_fast(cl[1], cons(vec![51], cons(vec![0, l_slow], tail(slow0)))))
        )
    } else {
        panic!("{}", concat("xa-be-x64-leaf-emit-tramp3: general trampoline must start at its C symbol: ", c_sym));
    }
}

/// The reversed entry-check stream rcode with every check's final `or r11, rax` / `or r11, r9` (each check's result is
/// zero iff its argument passes, and the op before it sets ZF from that result: `shr`, or the `xor` of the 61-bit
/// round trip) replaced by `jne slow`, in the same reversed order.
pub fn xa_be_x64_leaf_g_early(rcode: Val, slow: Val, acc: Val) -> Val {
    if rcode.is_none() {
        reverse(acc)
    } else if ((head(rcode) == vec![25, 11, 0]) || (head(rcode) == vec![25, 11, 9])) {
        xa_be_x64_leaf_g_early(tail(rcode), slow, cons(vec![5, "ne", slow], acc))
    } else {
        xa_be_x64_leaf_g_early(tail(rcode), slow, cons(head(rcode), acc))
    }
}

/// True when fn names a framed leaf fast body (`xa_lf_fast_*`).
pub fn xa_obj_x64_leaf_fast_p(fn_: Val) -> Val {
    if stringp(fn_) {
        (if (fn_.len() > 11) { string_eq_at(fn_, 0, "xa_lf_fast_") } else { None })
    } else {
        None
    }
}

/// True when the reversed unwind op list holds an 8-byte alloc (a `push imm`, op 20, in the prologue).
pub fn xa_obj_x64_unw_has_alloc_p(ops: Val) -> Val {
    if ops.is_none() {
        None
    } else if al_eq(head(head(ops)), sym("alloc")) {
        true
    } else {
        xa_obj_x64_unw_has_alloc_p(tail(ops))
    }
}

/// Close an rbp frame at its first non-push instruction ins (ending at prolog offset rel): for an `xa_lf_fast_*`
/// leaf whose prologue holds no `push imm` and whose first non-push is `sub rsp, N` (N > 0), the record is exactly
/// `PUSH_NONVOL rbp`, `PUSH_NONVOL <cs_1..k>`, `ALLOC N` with the prolog ending after `sub rsp, N`, a fixed
/// RSP-relative frame (FrameRegister = 0) and NO `SET_FPREG` (rsp never moves between prolog and epilogue); every other
/// frame (and a leaf with N = 0) keeps `xa-obj-x64-unw-fp-close`. Returns `(prolog-end . reversed-ops)`.
pub fn xa_obj_x64_leaf_unw_close(fn_: Val, ins: Val, ops: Val, pro: Val, rel: Val, nk: Val) -> Val {
    if (al_truthy(&(xa_obj_x64_leaf_fast_p(fn_))) &&
        (head(ins) == 12) &&
        (nth(1, ins) == 4) &&
        numberp(nth(2, ins)) &&
        (nth(2, ins) > 0) &&
        ((nth(2, ins) & 7) == 0) &&
        (!al_truthy(&(xa_obj_x64_unw_has_alloc_p(ops))))) {
        cons(rel, cons(vec![sym("alloc"), rel, nth(2, ins)], ops))
    } else {
        cons(pro, xa_obj_x64_unw_fp_close(fn_, ops, pro, nk))
    }
}

/// Pushes `(r ...)` of a framed fast body read back from its code (after `push rbp; mov rbp, rsp`, from index i).
pub fn xa_be_x64_leaf_code_pushes(code: Val, i: Val, acc: Val) -> Val {
    if ((i < code.len()) && (head(al_vec_ref(code, i)) == 18)) {
        xa_be_x64_leaf_code_pushes(code, al_wrap((i + 1)), cons(nth(1, al_vec_ref(code, i)), acc))
    } else {
        acc
    }
}

/// The `sub rsp, N` allocation of a framed fast body read back from its code (0 when absent).
pub fn xa_be_x64_leaf_code_alloc(code: Val) -> Val {
    xa_be_x64_leaf_code_alloc_at(code, al_wrap((3 + xa_list_len(xa_be_x64_leaf_code_pushes(code, 3, None)))))
}

pub fn xa_be_x64_leaf_code_alloc_at(code: Val, i: Val) -> Val {
    let ins = (if (i < code.len()) { al_vec_ref(code, i) } else { None });
    if (pairp(ins) && (head(ins) == 12) && (nth(1, ins) == 4)) {
        nth(2, ins)
    } else {
        0
    }
}

/// Independent epilogue check ending at index p (the instruction right before `ret` / `jmp slow`): `pop rbp`, then the
/// pops of rpushes (the pushes in reverse push order, last pushed first, as read from the prologue), then
/// `add rsp, alloc` when the prologue allocated.
pub fn xa_be_x64_leaf_epi_indep_p(code: Val, p: Val, rpushes: Val, alloc: Val) -> Val {
    if (p >= 0) {
        if (al_vec_ref(code, p) == vec![19, 5]) {
            xa_be_x64_leaf_epi_pops_p(code, al_wrap((p - 1)), reverse(rpushes), alloc)
        } else {
            None
        }
    } else {
        None
    }
}

pub fn xa_be_x64_leaf_epi_pops_p(code: Val, p: Val, pushes: Val, alloc: Val) -> Val {
    if pushes.is_none() {
        ((alloc == 0) || ((p >= 0) && (al_vec_ref(code, p) == vec![11, 4, alloc])))
    } else if ((p >= 0) && (al_vec_ref(code, p) == vec![19, head(pushes)])) {
        xa_be_x64_leaf_epi_pops_p(code, al_wrap((p - 1)), tail(pushes), alloc)
    } else {
        None
    }
}

/// Map boxed `!ffi` zero-copy crypto runtime label `rtn` (with exact arity `n`) to its `no-tc` kernel label, or nil.
pub fn xa_be_leaf_zc_rt_target(rtn: Val, n: Val) -> Val {
    if ((!stringp(rtn)) || (rtn.len() < 16) || (!(al_truthy(&(string_eq_at(rtn, 0, "rt_ffi_zc_")))))) {
        None
    } else {
        let stem = (&rtn[10..rtn.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        let c = xa_kv_code(
            stem,
            " sha256:4 hmac_sha256:6 hmac_sha256_trunc:6 aes128_ecb_block:6 aes256_ecb_block:6 chacha20_hp_mask:6 chacha20_block:7 chacha20_xor:9 hkdf_sha256_extract:6 hkdf_sha256_expand:6 hkdf_sha256_expand_label:8 aes128_gcm_seal:< aes128_gcm_open:< aes128_gcm_open_noclobb:< aes256_gcm_seal:< aes256_gcm_open:< aes256_gcm_open_noclobb:< chacha20_poly1305_seal:< chacha20_poly1305_open:< chacha20_poly1305_open_noclobb:< aes128_gcm_ctx_seal:; aes128_gcm_ctx_open:; aes128_gcm_ctx_open_noclobb:; aes256_gcm_ctx_seal:; aes256_gcm_ctx_open:; aes256_gcm_ctx_open_noclobb:; aes128_ecb_ctx_init:3 aes128_ecb_ctx_encrypt_block:5 aes128_ecb_ctx_hp_mask:5 aes128_ecb_ctx_wipe:1 aes256_ecb_ctx_init:3 aes256_ecb_ctx_encrypt_block:5 aes256_ecb_ctx_hp_mask:5 aes256_ecb_ctx_wipe:1 aes128_gcm_ctx_init:3 aes128_gcm_ctx_wipe:1 aes256_gcm_ctx_init:3 aes256_gcm_ctx_wipe:1 "
        );
        if ((c == 0) || (!(al_wrap((c - 48)) == n))) {
            None
        } else if ((n == 11) || (n == 12)) {
            concat("rt_zc_", stem, "_ctx")
        } else if ((n == 1) || (n == 3) || (n == 5)) {
            concat("rt_zc_", stem)
        } else {
            concat("rt_zc_", stem, "_raw")
        }
    }
}

/// True when `params` is a list of alternating `(c-ptr, i64)` pairs.
// local
fn xa_be_leaf_zc_pairs_ok_p(params: Val) -> Val {
    if params.is_none() {
        true
    } else if (pairp(tail(params)) &&
        (xa_be_x64_param_fty(head(params)) == "c-ptr") &&
        (xa_be_x64_param_fty(head(tail(params))) == "i64")) {
        xa_be_leaf_zc_pairs_ok_p(tail(tail(params)))
    } else {
        None
    }
}

/// True when `params` matches the exact zero-copy C-ABI parameter layout for `nparams` (4/6/8/12 pairs, 1/3/5/11 ctx+pairs, or 7/9 counter).
// local
fn xa_be_leaf_zc_params_ok_p(params: Val, nparams: Val) -> Val {
    if ((nparams == 7) || (nparams == 9)) {
        if pairp(params) {
            if pairp(tail(params)) {
                if pairp(tail(tail(params))) {
                    if (xa_be_x64_param_fty(head(params)) == "c-ptr") {
                        if (xa_be_x64_param_fty(head(tail(params))) == "i64") {
                            if (xa_be_x64_param_fty(nth(2, params)) == "i64") {
                                xa_be_leaf_zc_pairs_ok_p(tail(tail(tail(params))))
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
    } else if ((nparams & 1) == 1) {
        if pairp(params) {
            if (xa_be_x64_param_fty(head(params)) == "c-ptr") {
                xa_be_leaf_zc_pairs_ok_p(tail(params))
            } else {
                None
            }
        } else {
            None
        }
    } else {
        xa_be_leaf_zc_pairs_ok_p(params)
    }
}

/// Build name -> block map for AIR-L function blocks `blks` from index `i` to `nb`.
// local
fn xa_be_leaf_zc_blk_map(blks: Val, i: Val, nb: Val, acc: Val) -> Val {
    if (i >= nb) {
        acc
    } else {
        let b = xa_air_v_blk_at(blks, i);
        xa_be_leaf_zc_blk_map(blks, al_wrap((i + 1)), nb, map_put(acc, xa_air_blk_name(b).to_string(), b))
    }
}

/// Extract SSA variable name from AIR operand `o` (resolved through `alias`), or nil.
// local
fn xa_be_leaf_zc_var(o: Val, alias: Val) -> Val {
    if (pairp(o) && al_eq(xa_air_v_op_tag(o), sym("var"))) {
        let nm = xa_air_v_op_arg1(o).to_string();
        let hit = alias.get(nm);
        if hit.is_none() {
            nm
        } else {
            hit
        }
    } else {
        None
    }
}

/// Extract integer immediate, symbol string, zero-arg block-ref name, or single destination name from AIR nodes.
// local
fn xa_be_leaf_zc_immi(o: Val) -> Val {
    if (pairp(o) && al_eq(xa_air_v_op_tag(o), sym("imm-i")) && numberp(xa_air_v_op_arg1(o))) {
        xa_air_v_op_arg1(o)
    } else {
        None
    }
}

// local
fn xa_be_leaf_zc_bref(r: Val) -> Val {
    if (pairp(r) && al_eq(head(r), sym("blk-ref")) && (nth(2, r)).is_none()) {
        (nth(1, r)).to_string()
    } else {
        None
    }
}

// local
fn xa_be_leaf_zc_dst1(ins: Val) -> Val {
    let ds = xa_air_inst_dsts(ins);
    if (pairp(ds) && tail(ds).is_none()) {
        xa_air_v_param_name(head(ds)).to_string()
    } else {
        None
    }
}

/// True when `cargs` match entry parameter names `pnames` in exact order through `alias`.
// local
fn xa_be_leaf_zc_args_ok_p(cargs: Val, pnames: Val, alias: Val) -> Val {
    if (cargs.is_none() && pnames.is_none()) {
        true
    } else if (pairp(cargs) && pairp(pnames) && (xa_be_leaf_zc_var(head(cargs), alias) == head(pnames))) {
        xa_be_leaf_zc_args_ok_p(tail(cargs), tail(pnames), alias)
    } else {
        None
    }
}

/// Consume leading pure alias instructions (`h.refine`/`l.copy`) in `insts` from `i` to `n`; returns `(next-i . alias)`.
// local
fn xa_be_leaf_zc_skip_alias(insts: Val, i: Val, n: Val, alias: Val) -> Val {
    if (i >= n) {
        cons(i, alias)
    } else {
        let ins = xa_air_v_inst_at(insts, i);
        let op = xa_air_inst_op(ins).to_string();
        let args = xa_air_inst_args(ins);
        let d = xa_be_leaf_zc_dst1(ins);
        let sv = if (pairp(args) && ((op == "h.refine") || (op == "l.copy"))) {
            xa_be_leaf_zc_var(head(args), alias)
        } else {
            None
        };
        if ((!d.is_none()) && (!sv.is_none())) {
            xa_be_leaf_zc_skip_alias(insts, al_wrap((i + 1)), n, map_put(alias, d, sv))
        } else {
            cons(i, alias)
        }
    }
}

/// True when `big-nm` is the exact BigInt (`tag == 6`) companion block of an `int` guard diamond targeting `ok-nm`.
// local
fn xa_be_leaf_zc_int_big_ok_p(bmap: Val, big_nm: Val, ok_nm: Val, tg_nm: Val) -> Val {
    let bb = bmap.get(big_nm);
    if (bb.is_none() || (!xa_air_blk_params(bb).is_none())) {
        None
    } else {
        let is = xa_air_blk_insts(bb);
        let tm = xa_air_blk_term(bb);
        let targs = xa_air_term_args(tm);
        if (!((xa_air_v_ninsts(is) == 1) &&
            (xa_air_term_op(tm).to_string() == "br") &&
            (xa_list_len(targs) == 3))) {
            None
        } else {
            let i0 = xa_air_v_inst_at(is, 0);
            let d0 = xa_be_leaf_zc_dst1(i0);
            let a0 = xa_air_inst_args(i0);
            let fb = xa_be_leaf_zc_bref(nth(2, targs));
            let trp = (if fb.is_none() { None } else { bmap.get(fb) });
            (
                (!d0.is_none()) &&
                (
                    (xa_air_inst_op(i0).to_string() == "l.eq") &&
                    (
                        (xa_list_len(a0) == 2) &&
                        (
                            (xa_be_leaf_zc_var(nth(0, a0), HashMap::new()) == tg_nm) &&
                            (
                                (xa_be_leaf_zc_immi(nth(1, a0)) == 6) &&
                                (
                                    (xa_be_leaf_zc_var(nth(0, targs), HashMap::new()) == d0) &&
                                    (
                                        (xa_be_leaf_zc_bref(nth(1, targs)) == ok_nm) &&
                                        (
                                            (!trp.is_none()) &&
                                            (
                                                xa_air_blk_params(trp).is_none() &&
                                                (
                                                    (xa_air_v_ninsts(xa_air_blk_insts(trp)) == 0) &&
                                                    (xa_air_term_op(xa_air_blk_term(trp)).to_string() == "trap")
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
    }
}

/// Check whether block `blk` at `i` is a sound `int` (`tag == 0 || tag == 6`) parameter guard on `pset`; returns `ok-nm` or nil.
// local
fn xa_be_leaf_zc_int_guard_next(bmap: Val, blk: Val, i: Val, n: Val, pset: Val, alias: Val) -> Val {
    let is = xa_air_blk_insts(blk);
    let tm = xa_air_blk_term(blk);
    let targs = xa_air_term_args(tm);
    if (!((al_wrap((n - i)) == 3) &&
        (xa_air_term_op(tm).to_string() == "br") &&
        (xa_list_len(targs) == 3))) {
        None
    } else {
        let i0 = xa_air_v_inst_at(is, i);
        let i1 = xa_air_v_inst_at(is, al_wrap((i + 1)));
        let i2 = xa_air_v_inst_at(is, al_wrap((i + 2)));
        let d0 = xa_be_leaf_zc_dst1(i0);
        let d1 = xa_be_leaf_zc_dst1(i1);
        let d2 = xa_be_leaf_zc_dst1(i2);
        let a0 = xa_air_inst_args(i0);
        let a1 = xa_air_inst_args(i1);
        let a2 = xa_air_inst_args(i2);
        let pv = if ((xa_air_inst_op(i0).to_string() == "l.val.bits") && (xa_list_len(a0) == 1)) {
            xa_be_leaf_zc_var(nth(0, a0), alias)
        } else {
            None
        };
        let ok_nm = xa_be_leaf_zc_bref(nth(1, targs));
        let big_nm = xa_be_leaf_zc_bref(nth(2, targs));
        if ((!pv.is_none()) &&
            (!pset.get(pv).is_none()) &&
            (!d0.is_none()) &&
            (!d1.is_none()) &&
            (!d2.is_none()) &&
            (xa_air_inst_op(i1).to_string() == "l.and") &&
            (xa_list_len(a1) == 2) &&
            (xa_be_leaf_zc_var(nth(0, a1), HashMap::new()) == d0) &&
            (xa_be_leaf_zc_immi(nth(1, a1)) == 7) &&
            (xa_air_inst_op(i2).to_string() == "l.eq") &&
            (xa_list_len(a2) == 2) &&
            (xa_be_leaf_zc_var(nth(0, a2), HashMap::new()) == d1) &&
            (xa_be_leaf_zc_immi(nth(1, a2)) == 0) &&
            (xa_be_leaf_zc_var(nth(0, targs), HashMap::new()) == d2) &&
            (!ok_nm.is_none()) &&
            (!big_nm.is_none()) &&
            al_truthy(&(xa_be_leaf_zc_int_big_ok_p(bmap, big_nm, ok_nm, d1)))) {
            ok_nm
        } else {
            None
        }
    }
}

/// Walk `lfn` blocks from `blk` verifying only sound `int` param guards + exact forwarding `call.rt`/`tailcall.rt`.
// local
fn xa_be_leaf_zc_walk(bmap: Val, blk: Val, pnames: Val, pset: Val, nparams: Val, alias: Val, fuel: Val) -> Val {
    if (blk.is_none() || (fuel <= 0)) {
        None
    } else {
        let is = xa_air_blk_insts(blk);
        let n = xa_air_v_ninsts(is);
        let sk = xa_be_leaf_zc_skip_alias(is, 0, n, alias);
        let i = head(sk);
        let al1 = tail(sk);
        let tm = xa_air_blk_term(blk);
        let top = xa_air_term_op(tm).to_string();
        let targs = xa_air_term_args(tm);
        if ((i == n) && (top == "jmp") && (xa_list_len(targs) == 1)) {
            let nx = xa_be_leaf_zc_bref(nth(0, targs));
            let nb = (if nx.is_none() { None } else { bmap.get(nx) });
            if ((!nb.is_none()) && xa_air_blk_params(nb).is_none()) {
                xa_be_leaf_zc_walk(bmap, nb, pnames, pset, nparams, al1, al_wrap((fuel - 1)))
            } else {
                None
            }
        } else if ((i == n) &&
            (top == "tailcall.rt") &&
            pairp(targs) &&
            pairp(head(targs)) &&
            al_eq(xa_air_v_op_tag(head(targs)), sym("imm-sym"))) {
            let tgt = xa_be_leaf_zc_rt_target(xa_air_v_op_arg1(head(targs)).to_string(), nparams);
            if ((!tgt.is_none()) && al_truthy(&(xa_be_leaf_zc_args_ok_p(tail(targs), pnames, al1)))) {
                cons(tgt, nparams)
            } else {
                None
            }
        } else if (i < n) {
            let ins = xa_air_v_inst_at(is, i);
            if (xa_air_inst_op(ins).to_string() == "call.rt") {
                let ia = xa_air_inst_args(ins);
                let rd = xa_be_leaf_zc_dst1(ins);
                let tgt = if (pairp(ia) && pairp(head(ia)) && al_eq(xa_air_v_op_tag(head(ia)), sym("imm-sym"))) {
                    xa_be_leaf_zc_rt_target(xa_air_v_op_arg1(head(ia)).to_string(), nparams)
                } else {
                    None
                };
                let sk2 = xa_be_leaf_zc_skip_alias(is, al_wrap((i + 1)), n, al1);
                if ((!rd.is_none()) &&
                    (!tgt.is_none()) &&
                    (head(sk2) == n) &&
                    (top == "ret") &&
                    (xa_list_len(targs) == 1) &&
                    (xa_be_leaf_zc_var(nth(0, targs), tail(sk2)) == rd) &&
                    al_truthy(&(xa_be_leaf_zc_args_ok_p(tail(ia), pnames, al1)))) {
                    cons(tgt, nparams)
                } else {
                    None
                }
            } else {
                let nx = xa_be_leaf_zc_int_guard_next(bmap, blk, i, n, pset, al1);
                let nb = (if nx.is_none() { None } else { bmap.get(nx) });
                if ((!nb.is_none()) && xa_air_blk_params(nb).is_none()) {
                    xa_be_leaf_zc_walk(bmap, nb, pnames, pset, nparams, al1, al_wrap((fuel - 1)))
                } else {
                    None
                }
            }
        } else {
            None
        }
    }
}

/// Collect string names of AIR parameter list `ps` into `(pnames . pset)`.
// local
fn xa_be_leaf_zc_pnames(ps: Val, nacc: Val, macc: Val) -> Val {
    if ps.is_none() {
        cons(reverse(nacc), macc)
    } else {
        let nm = xa_air_v_param_name(head(ps)).to_string();
        xa_be_leaf_zc_pnames(tail(ps), cons(nm, nacc), map_put(macc, nm, true))
    }
}

/// Match an `export-c` descriptor `d` whose AIR-L target `flbl` in `idx` is an exact zero-copy crypto forwarder.
pub fn xa_be_leaf_zc_crypto_match(d: Val, flbl: Val, idx: Val) -> Val {
    let hit = (if idx.is_none() { None } else { idx.get(flbl) });
    let params = xa_ffi_exp_params(d);
    let nparams = xa_list_len(params);
    let ret_ty = xa_ffi_exp_ret(d).to_string();
    if (!(pairp(hit) &&
        al_truthy(&(xa_be_x64_leaf_in_p(nparams, vec![1, 3, 4, 5, 6, 7, 8, 9, 11, 12]))) &&
        ((ret_ty == "i64") || (ret_ty == "int")) &&
        al_truthy(&(xa_be_leaf_zc_params_ok_p(params, nparams))) &&
        (string_downcase(xa_air_fn_name(head(hit)).to_string()) == string_downcase(xa_ffi_exp_alien_fn(d).to_string())))) {
        None
    } else {
        let lfn = head(hit);
        let blks = xa_air_fn_blocks(lfn);
        let nb = xa_air_v_nblks(blks);
        let eblk = (if (nb > 0) { xa_air_v_blk_at(blks, 0) } else { None });
        let pm = xa_be_leaf_zc_pnames((if eblk.is_none() { None } else { xa_air_blk_params(eblk) }), None, HashMap::new());
        if (!(xa_list_len(head(pm)) == nparams)) {
            None
        } else {
            xa_be_leaf_zc_walk(xa_be_leaf_zc_blk_map(blks, 0, nb, HashMap::new()), eblk, head(pm), tail(pm), nparams, HashMap::new(), 64)
        }
    }
}

/// Build SysV x86-64 `xa_lf_fast_<c-sym>` MIR: tail jump (<= 6 args) or framed stack packer for 7/8 (64B), 9 (80B), 11/12 (96B).
// local
fn xa_be_x64_leaf_zc_fast_body(c_sym: Val, rt_zc_sym: Val, nparams: Val) -> Val {
    if (nparams <= 6) {
        vec![vec![0, xa_be_leaf_fast_lbl(c_sym)], vec![7, rt_zc_sym]]
    } else {
        let fsz = (if ((nparams == 7) || (nparams == 8)) { 64 } else { (if (nparams == 9) { 80 } else { 96 }) });
        let b0 = al_wrap((0 - fsz));
        let d = xa_be_leaf_mk_desc("x86-64", "sysv", true, None, None, fsz, None);
        let pack_regs = vec![
            vec![3, 5, b0, 7],
            vec![3, 5, al_wrap((b0 + 8)), 6],
            vec![3, 5, al_wrap((b0 + 16)), 2],
            vec![3, 5, al_wrap((b0 + 24)), 1],
            vec![3, 5, al_wrap((b0 + 32)), 8],
            vec![3, 5, al_wrap((b0 + 40)), 9]
        ];
        let pack_stk = (if (nparams == 7) { vec![vec![2, 0, 5, 16], vec![3, 5, -16, 0]] } else { (if (nparams == 8) { vec![vec![2, 0, 5, 16], vec![2, 10, 5, 24], vec![3, 5, -16, 0], vec![3, 5, -8, 10]] } else { (if (nparams == 9) { vec![
            vec![2, 0, 5, 16],
            vec![2, 10, 5, 24],
            vec![3, 5, -32, 0],
            vec![3, 5, -24, 10],
            vec![2, 0, 5, 32],
            vec![3, 5, -16, 0]
        ] } else { (if (nparams == 11) { vec![
            vec![2, 0, 5, 16],
            vec![2, 10, 5, 24],
            vec![3, 5, -48, 0],
            vec![3, 5, -40, 10],
            vec![2, 0, 5, 32],
            vec![2, 10, 5, 40],
            vec![3, 5, -32, 0],
            vec![3, 5, -24, 10],
            vec![2, 0, 5, 48],
            vec![27, 10, 10],
            vec![3, 5, -16, 0],
            vec![3, 5, -8, 10]
        ] } else { vec![
            vec![2, 0, 5, 16],
            vec![2, 10, 5, 24],
            vec![3, 5, -48, 0],
            vec![3, 5, -40, 10],
            vec![2, 0, 5, 32],
            vec![2, 10, 5, 40],
            vec![3, 5, -32, 0],
            vec![3, 5, -24, 10],
            vec![2, 0, 5, 48],
            vec![2, 10, 5, 56],
            vec![3, 5, -16, 0],
            vec![3, 5, -8, 10]
        ] }) }) }) });
        cons(
            vec![0, xa_be_leaf_fast_lbl(c_sym)],
            xa_append_fast(
                xa_be_x64_leaf_prologue(d),
                xa_append_fast(
                    pack_regs,
                    xa_append_fast(
                        pack_stk,
                        xa_append_fast(vec![vec![1, 7, 4], vec![9, rt_zc_sym]], xa_be_x64_leaf_epilogue(d, vec![21]))
                    )
                )
            )
        )
    }
}

/// Emit 3-symbol TC-free x86-64 SysV leaf trampoline (`--lib-tc=gs`/`r15`) for zero-copy crypto export `d`, or nil on Win64/mismatch.
pub fn xa_be_x64_leaf_zc_tramp_try(d: Val, flbl: Val, idx: Val, td: Val) -> Val {
    let td0 = (if td.is_none() { xa_tgt_lookup("x86-64-linux") } else { td });
    let m = if al_truthy(&(xa_tgt_win64_abi_p(td0))) {
        None
    } else {
        xa_be_leaf_zc_crypto_match(d, flbl, idx)
    };
    if m.is_none() {
        None
    } else {
        let c_sym = xa_ffi_exp_c_sym(d);
        let l_slow = xa_be_leaf_slow_lbl(c_sym);
        let slow0 = xa_be_x64_emit_export_c_tramp_sysv_v2_err(
            c_sym,
            flbl,
            xa_ffi_exp_params(d),
            xa_ffi_exp_ret(d).to_string(),
            xa_tgt_tc_r15_p(td0),
            xa_ffi_exp_on_error(d)
        );
        let g1 = vec![
            vec![5, "ne", l_slow],
            vec![25, 11, 10],
            vec![31, 10, 255],
            vec![16, 10, "rt_lib_init_errbuf"],
            vec![25, 11, 0],
            vec![16, 0, "rt_lib_err_active"],
            vec![33, 11, 1],
            vec![16, 11, "rt_lib_init_state"],
            vec![51],
            vec![0, c_sym]
        ];
        let fast = xa_be_x64_leaf_zc_fast_body(c_sym, head(m), tail(m));
        if (head(slow0) == vec![0, c_sym]) {
            xa_rev_prepend(
                g1,
                cons(vec![51], xa_append_fast(fast, cons(vec![51], cons(vec![0, l_slow], tail(slow0)))))
            )
        } else {
            panic!("{}", concat("xa-be-x64-leaf-zc-tramp-try: general trampoline must start at its C symbol: ", c_sym));
        }
    }
}

