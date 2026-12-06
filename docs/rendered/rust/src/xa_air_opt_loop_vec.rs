// [Alien pure view (rust) | 53 fns, 0 structs | 0 effectful]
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
impl<T: AlienTruthy + ?Sized> AlienTruthy for &T { fn is_alien_truthy(&self) -> bool { (**self).is_alien_truthy() } }
macro_rules! alien_truthy_always { ($($t:ty),+) => { $(impl AlienTruthy for $t { fn is_alien_truthy(&self) -> bool { true } })+ }; }
alien_truthy_always!(i8, i16, i32, i64, i128, isize, u8, u16, u32, u64, u128, usize, f32, f64, char, str, String);
fn al_truthy<T: AlienTruthy + ?Sized>(x: &T) -> bool { x.is_alien_truthy() }
fn al_or<T: AlienTruthy>(a: T, b: impl FnOnce() -> T) -> T { if a.is_alien_truthy() { a } else { b() } } // first non-nil operand
fn al_wrap(x: i64) -> i64 { (x << 3) >> 3 } // fixnum ops wrap at 61 bits

/// True when indexed memory op scale `isc` and index `idx` access unit-strided lane `u` of stride `sc`:
/// either untagged IV `u` with scale `sc`, or (for 8-byte lanes on a tagged IV) raw tagged bits `X` with scale 1.
pub fn xa_air_opt_lv_idx_ok_p(idx: Val, isc: Val, sc: i64, iv: Val, fx: Val) -> Val {
    al_or(
        (if (isc == sc) { xa_air_opt_loop_u_p(idx, iv[1], iv[2], fx) } else { None }),
        || if (sc == 8) {
            if al_truthy(&(iv[2])) {
                (if (isc == 1) { xa_air_opt_loop_x_p(idx, iv[1], true, fx) } else { None })
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// True when `op` is a `l.loadx` reading a contiguous unit-indexed element of type `ety`, scale `sc`, offset `off`
/// from an invariant vector/string with kind `kind`, using the loop's IV. Returns the base operand or nil.
pub fn xa_air_opt_lv_loadx_base(ins: Val, ety: Val, sc: i64, off: i64, kind: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
    let args = xa_air_inst_args(ins);
    if ((op == "l.loadx") &&
        (xa_list_len(args) == 5) &&
        pairp(nth(0, args)) &&
        al_eq(head(nth(0, args)), sym("imm-type")) &&
        ((nth(1, nth(0, args))).to_string() == ety) &&
        (xa_air_opt_loop_imm(nth(4, args)) == off) &&
        al_truthy(&(xa_air_opt_lv_idx_ok_p(nth(2, args), xa_air_opt_loop_imm(nth(3, args)), sc, iv, fx))) &&
        al_truthy(&(xa_air_opt_licm_var_p(nth(1, args)))) &&
        al_truthy(&(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(nth(1, nth(1, args)), fx[2]), kind))) &&
        al_truthy(&(xa_air_opt_loop_inv_p(nth(1, args), lp, fx)))) {
        nth(1, args)
    } else {
        None
    }
}

/// True when operand `a` is `(l.loadx ...)` matching `xa-air-opt-lv-loadx-base`; returns base operand or nil.
pub fn xa_air_opt_lv_loadx_op(a: Val, ety: Val, sc: i64, off: i64, kind: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let ins = (if al_truthy(&(xa_air_opt_licm_var_p(a))) { xa_air_opt_loop_def(nth(1, a), fx) } else { None });
    if ins.is_none() {
        None
    } else {
        xa_air_opt_lv_loadx_base(ins, ety, sc, off, kind, lp, iv, fx)
    }
}

/// True when `a` is an `i64` zero-extension of a contiguous `i8` load from `kind` at offset `off`: returns (base . nil)
/// for untagged `(l.zext i64 b)` or (base . t) for tagged `(l.shl (l.zext i64 b) 3)`, else nil.
pub fn xa_air_opt_lv_byte_op(a: Val, kind: Val, off: i64, lp: Val, iv: Val, fx: Val) -> Val {
    let op = xa_air_opt_loop_def_op(a, fx);
    let args = xa_air_opt_loop_def_args(a, fx);
    if ((op == "l.zext") && (xa_list_len(args) == 2)) {
        let b = xa_air_opt_lv_loadx_op(nth(1, args), "i8", 1, off, kind, lp, iv, fx);
        if b.is_none() {
            None
        } else {
            cons(b, None)
        }
    } else if ((op == "l.shl") && (xa_list_len(args) == 2) && (xa_air_opt_loop_imm(nth(1, args)) == 3)) {
        let z = nth(0, args);
        let za = if (xa_air_opt_loop_def_op(z, fx) == "l.zext") {
            xa_air_opt_loop_def_args(z, fx)
        } else {
            None
        };
        let b = if (pairp(za) && (xa_list_len(za) == 2)) {
            xa_air_opt_lv_loadx_op(nth(1, za), "i8", 1, off, kind, lp, iv, fx)
        } else {
            None
        };
        if b.is_none() {
            None
        } else {
            cons(b, true)
        }
    } else {
        None
    }
}

/// Checks that every header parameter of `lp` other than `pidx` and the allowed varying indices `ok-idxs` is loop
/// invariant (passed back unchanged by the latch).
pub fn xa_air_opt_lv_other_inv_p(hps: Val, k: i64, pidx: Val, ok_idxs: Val, lp: Val, fx: Val) -> Val {
    if hps.is_none() {
        true
    } else if ((k == pidx) ||
        al_truthy(&(xa_air_opt_lv_mem_i64_p(k, ok_idxs))) ||
        (nth(k, lp[6]) == vec![sym("var"), nth(0, head(hps))])) {
        xa_air_opt_lv_other_inv_p(tail(hps), al_wrap((k + 1)), pidx, ok_idxs, lp, fx)
    } else {
        None
    }
}

/// True when integer `x` appears in list `xs`.
pub fn xa_air_opt_lv_mem_i64_p(x: i64, xs: Val) -> Val {
    if xs.is_none() {
        None
    } else if (x == head(xs)) {
        true
    } else {
        xa_air_opt_lv_mem_i64_p(x, tail(xs))
    }
}

/// Replaces element at index `idx` of list `xs` with `val`.
pub fn xa_air_opt_lv_set_nth(xs: Val, idx: i64, val: Val, k: i64, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_air_opt_lv_set_nth(tail(xs), idx, val, al_wrap((k + 1)), cons((if (k == idx) { val } else { head(xs) }), acc))
    }
}

/// True when `op` is a pure integer/unsigned comparison producing `b1`.
pub fn xa_air_opt_lv_cmp_op_p(op: Val) -> Val {
    (
        (op == "l.eq") ||
        (
            (op == "l.ne") ||
            (
                (op == "l.lt") ||
                (
                    (op == "l.le") ||
                    (
                        (op == "l.gt") ||
                        (
                            (op == "l.ge") ||
                            ((op == "l.ult") || ((op == "l.ule") || ((op == "l.ugt") || (op == "l.uge"))))
                        )
                    )
                )
            )
        )
    )
}

/// True when a block contains no calls, allocs, stores, or region/sync ops (pure reads/ALU/comparisons only).
pub fn xa_air_opt_lv_pure_blk_p(blk: Val) -> Val {
    xa_air_opt_lv_pure_insts_p(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len())
}

/// Tail-recursive instruction scan for xa-air-opt-lv-pure-blk-p.
pub fn xa_air_opt_lv_pure_insts_p(insts: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        true
    } else {
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)));
        if (al_eq(xa_air_opt_licm_op_class(op), sym("pure")) ||
            al_truthy(&(xa_air_opt_lv_cmp_op_p(op))) ||
            (op == "l.load") ||
            (op == "l.loadx") ||
            (op == "l.mul.ovf")) {
            xa_air_opt_lv_pure_insts_p(insts, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// True when every non-cold block in `bids` is pure (no calls, allocs, stores, or region/sync ops).
pub fn xa_air_opt_lv_noncold_pure_p(bids: Val, blocks: Val) -> Val {
    if bids.is_none() {
        true
    } else {
        let blk = al_vec_ref(blocks, head(bids));
        if (al_truthy(&(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), "cold"))) ||
            al_truthy(&(xa_air_opt_lv_pure_blk_p(blk)))) {
            xa_air_opt_lv_noncold_pure_p(tail(bids), blocks)
        } else {
            None
        }
    }
}

/// Counts `l.loadx` and `l.storex` instructions in `blk`: returns `(nloads . nstores)`.
pub fn xa_air_opt_lv_mem_counts(insts: Val, i: i64, n: i64, nl: i64, ns: i64) -> Val {
    if (i >= n) {
        cons(nl, ns)
    } else {
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(al_vec_ref(insts, i)));
        xa_air_opt_lv_mem_counts(insts, al_wrap((i + 1)), n, (if (op == "l.loadx") { al_wrap((nl + 1)) } else { nl }), (if (op == "l.storex") { al_wrap((ns + 1)) } else { ns }))
    }
}

/// Builds the common vector loop header block `vhdr`: params copied from `H` (plus `extra-ps`), tests `X <= lim_v`,
/// branches to `vbody` or `exit-ref`. Returns `(vhdr-blk vhdr-name h-vars extra-vars xv taken)`.
pub fn xa_air_opt_lv_mk_vhdr(lp: Val, iv: Val, fx: Val, lim_v: Val, extra_ps: Val, vbody_name: Val, exit_ref_fn: Val, taken: Val) -> Val {
    let hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
    let vn = xa_air_opt_loop_fresh_blk(lp[5], "_vec", 0, fx[1], taken);
    let r = xa_air_opt_loop_name_vals(hps, fx, HashMap::new(), map_put(taken, vn, true));
    let vps = xa_air_opt_loop_ren_params(hps, head(r), None);
    let hvars = xa_air_opt_loop_param_vars(vps, None);
    let evars = xa_air_opt_loop_param_vars(extra_ps, None);
    let ms0 = xa_air_opt_loop_ms(tail(r));
    let ivop = nth(iv[0], hvars);
    let xv = if al_truthy(&(iv[2])) {
        xa_air_opt_loop_emit(ms0, "lv_vx", "i64", "l.val.bits", vec![ivop], fx)
    } else {
        cons(ivop, ms0)
    };
    let cv = xa_air_opt_loop_emit(tail(xv), "lv_vc", "b1", "l.le", vec![head(xv), lim_v], fx);
    let eref = if stringp(exit_ref_fn) {
        vec![sym("blk-ref"), exit_ref_fn, append(hvars, evars)]
    } else {
        vec![sym("blk-ref"), lp[5], hvars]
    };
    let term = xa_air_mk_term("br", vec![head(cv), vec![sym("blk-ref"), vbody_name, None], eref], None, None);
    let blk = xa_air_mk_blk(
        -1,
        vn,
        append(vps, extra_ps),
        xa_air_list_to_vec(reverse(tail(cv)[0])),
        term,
        vec!["loop-header"]
    );
    vec![blk, vn, hvars, evars, head(xv), tail(cv)[1]]
}

/// Emits the common vector preheader range checks (`b0 >= 0`, `lim_v = L - W*step`, `lim_v < L`, `b0 <= lim_v`,
/// `L + step > L`, and `u_hi = untag(L - 1)`): returns `#(conds lim_v ml uhi ms)` or nil.
pub fn xa_air_opt_lv_pre_range(lp: Val, iv: Val, fx: Val, dk: Val, w: i64) -> Val {
    let am = dk[2];
    let pval = iv[2];
    let step = iv[5];
    let wstep = al_wrap((w * step));
    let b0 = xa_air_opt_loop_b0(iv, dk, xa_air_opt_loop_ms(dk[3]), fx);
    let ml = xa_air_opt_loop_mat(iv[4], lp, fx, am, tail(b0), 0);
    if ml.is_none() {
        None
    } else {
        let c1 = xa_air_opt_loop_emit(tail(ml), "lv_nn", "b1", "l.ge", vec![head(b0), vec![sym("imm-i"), 0]], fx);
        let limv = xa_air_opt_loop_emit(
            tail(c1),
            "lv_vl",
            "i64",
            "l.sub",
            vec![head(ml), vec![sym("imm-i"), wstep]],
            fx
        );
        let c2 = xa_air_opt_loop_emit(tail(limv), "lv_vw", "b1", "l.lt", vec![head(limv), head(ml)], fx);
        let c3 = xa_air_opt_loop_emit(tail(c2), "lv_vt", "b1", "l.le", vec![head(b0), head(limv)], fx);
        let lc = xa_air_opt_loop_emit(
            tail(c3),
            "lv_lc",
            "i64",
            "l.add",
            vec![head(ml), vec![sym("imm-i"), step]],
            fx
        );
        let c4 = xa_air_opt_loop_emit(tail(lc), "lv_nw", "b1", "l.gt", vec![head(lc), head(ml)], fx);
        let lm1 = xa_air_opt_loop_emit(tail(c4), "lv_m1", "i64", "l.sub", vec![head(ml), vec![sym("imm-i"), 1]], fx);
        let uhi = if al_truthy(&(pval)) {
            xa_air_opt_loop_emit(tail(lm1), "lv_uh", "i64", "l.sar", vec![head(lm1), vec![sym("imm-i"), 3]], fx)
        } else {
            lm1
        };
        vec![vec![head(c1), head(c2), head(c3), head(c4)], head(limv), head(ml), head(uhi), tail(uhi)]
    }
}

/// Emits a bounds check `uhi < len(v)` for vector/string `v` (length offset `loff`: 3 for pvec, 6 for string):
/// returns `(cond . state)`.
pub fn xa_air_opt_lv_chk_len(v: Val, loff: i64, uhi: Val, ms: Val, fx: Val) -> Val {
    let ln = xa_air_opt_loop_emit(
        ms,
        "lv_ln",
        "i64",
        "l.load",
        vec![vec![sym("imm-type"), "i64"], v, vec![sym("imm-i"), loff]],
        fx
    );
    xa_air_opt_loop_emit(tail(ln), "lv_bl", "b1", "l.lt", vec![uhi, head(ln)], fx)
}

/// Emits the vector IV advance `i_v + w*step` (re-tagged if `pval`): returns `(iv-next . state)`.
pub fn xa_air_opt_lv_step_iv(xv: Val, iv: Val, w: i64, ms: Val, fx: Val) -> Val {
    let xn = xa_air_opt_loop_emit(
        ms,
        "lv_vn",
        "i64",
        "l.add",
        vec![xv, vec![sym("imm-i"), al_wrap((w * iv[5]))]],
        fx
    );
    if al_truthy(&(iv[2])) {
        xa_air_opt_loop_emit(tail(xn), "lv_vf", "val", "l.fix.word", vec![head(xn)], fx)
    } else {
        xn
    }
}

/// Matches an accumulator increment block `iblk`: computes `acc + step` (8 for tagged `val`, 1 for `i64`) and jumps
/// to `jname` with that single result. Returns `acc-val-p` (t or nil) or 'no.
pub fn xa_air_opt_lv_beq_inc_p(iblk: Val, jname: Val, acc_nm: Val, acc_val: Val, fx: Val) -> Val {
    let term = xa_air_blk_term(iblk);
    let args = (if term.is_none() { None } else { xa_air_term_args(term) });
    if (!(al_truthy(&(xa_air_opt_lv_pure_blk_p(iblk))) &&
        (!term.is_none()) &&
        (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "jump") &&
        (xa_list_len(args) == 1) &&
        (nth(1, head(args)) == jname) &&
        (xa_list_len(nth(2, head(args))) == 1))) {
        None
    } else {
        let v = head(nth(2, head(args)));
        let st = xa_air_opt_loop_plain_step(v, acc_nm, acc_val, fx);
        (st == (if al_truthy(&(acc_val)) { 8 } else { 1 }))
    }
}

/// Recognizes a 16-wide byte-equal-count loop: returns `#(src tgt tagged-cmp off loff acc-idx acc-val)` or nil.
pub fn xa_air_opt_lv_match_beq(lp: Val, iv: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let blkidx = fx[1];
    let bids = lp[2];
    let tbid = blkidx.get(nth(1, iv[6]));
    let tblk = (if numberp(tbid) { al_vec_ref(blocks, tbid) } else { None });
    let tterm = (if tblk.is_none() { None } else { xa_air_blk_term(tblk) });
    let targs = (if tterm.is_none() { None } else { xa_air_term_args(tterm) });
    if (!((xa_list_len(bids) == 4) &&
        (!tblk.is_none()) &&
        al_truthy(&(xa_air_opt_lv_pure_blk_p(tblk))) &&
        (xa_air_opt_lv_mem_counts(xa_air_blk_insts(tblk), 0, xa_air_blk_insts(tblk).len(), 0, 0) == cons(1, 0)) &&
        (!tterm.is_none()) &&
        (xa_air_opt_licm_opstr(xa_air_term_op(tterm)) == "br") &&
        (xa_list_len(targs) == 3) &&
        (xa_air_opt_loop_def_op(nth(0, targs), fx) == "l.eq"))) {
        None
    } else {
        let eqa = xa_air_opt_loop_def_args(nth(0, targs), fx);
        let b0 = xa_air_opt_lv_byte_op(nth(0, eqa), "u8-vec", 11, lp, iv, fx);
        let b1 = (if b0.is_none() { xa_air_opt_lv_byte_op(nth(0, eqa), "string", 14, lp, iv, fx) } else { None });
        let b2 = if (b0.is_none() && b1.is_none()) {
            xa_air_opt_lv_byte_op(nth(1, eqa), "u8-vec", 11, lp, iv, fx)
        } else {
            None
        };
        let b3 = if (b0.is_none() && b1.is_none() && b2.is_none()) {
            xa_air_opt_lv_byte_op(nth(1, eqa), "string", 14, lp, iv, fx)
        } else {
            None
        };
        let bt = (if (!b0.is_none()) { b0 } else { (if (!b1.is_none()) { b1 } else { (if (!b2.is_none()) { b2 } else { b3 }) }) });
        let str_p = ((!b1.is_none()) || (!b3.is_none()));
        let tgt = (if ((!b0.is_none()) || (!b1.is_none())) { nth(1, eqa) } else { nth(0, eqa) });
        let inm = nth(1, nth(1, targs));
        let jnm = nth(1, nth(2, targs));
        let jargs = nth(2, nth(2, targs));
        let ibid = blkidx.get(inm);
        let jbid = blkidx.get(jnm);
        let jblk = (if numberp(jbid) { al_vec_ref(blocks, jbid) } else { None });
        let jps = (if jblk.is_none() { None } else { xa_air_blk_params(jblk) });
        let hps = xa_air_blk_params(al_vec_ref(blocks, lp[0]));
        if (!((!bt.is_none()) &&
            al_truthy(&(xa_air_opt_loop_inv_i64_p(tgt, lp, fx))) &&
            numberp(ibid) &&
            numberp(jbid) &&
            (jbid == lp[3]) &&
            (xa_list_len(jps) == 1) &&
            (xa_air_blk_insts(jblk).len() == 0) &&
            (xa_list_len(jargs) == 1) &&
            al_truthy(&(xa_air_opt_licm_var_p(head(jargs)))))) {
            None
        } else {
            let anm = nth(1, head(jargs));
            let aidx = xa_air_opt_loop_param_idx(hps, anm, 0);
            let aty = (if (aidx >= 0) { nth(1, nth(aidx, hps)) } else { None });
            let aval = (aty == "val");
            if ((aidx >= 0) &&
                (!(aidx == iv[0])) &&
                ((aty == "i64") ||
                    (al_truthy(&(aval)) && al_truthy(&(xa_air_opt_loop_fix_param_p(anm, lp, fx))))) &&
                (nth(aidx, lp[6]) == vec![sym("var"), nth(0, head(jps))]) &&
                al_truthy(&(xa_air_opt_lv_other_inv_p(hps, 0, iv[0], vec![aidx], lp, fx))) &&
                al_truthy(&(xa_air_opt_lv_beq_inc_p(al_vec_ref(blocks, ibid), jnm, anm, aval, fx)))) {
                vec![
                    head(bt),
                    tgt,
                    tail(bt),
                    (if al_truthy(&(str_p)) { 14 } else { 11 }),
                    (if al_truthy(&(str_p)) { 6 } else { 3 }),
                    aidx,
                    aval
                ]
            } else {
                None
            }
        }
    }
}

/// Emits the 16-wide `v16i8` byte-equal-count loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
pub fn xa_air_opt_lv_emit_beq(fn_: Val, fx: Val, lp: Val, iv: Val, spec: Val) -> Val {
    let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
    let am = dk[2];
    let pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, 16);
    let msrc = (if pr.is_none() { None } else { xa_air_opt_loop_mat(spec[0], lp, fx, am, pr[4], 0) });
    let mtgt = (if msrc.is_none() { None } else { xa_air_opt_loop_mat(spec[1], lp, fx, am, tail(msrc), 0) });
    if mtgt.is_none() {
        None
    } else {
        let tlow = if al_truthy(&(spec[2])) {
            xa_air_opt_loop_emit(
                tail(mtgt),
                "lv_tl",
                "i64",
                "l.and",
                vec![head(mtgt), vec![sym("imm-i"), 7]],
                fx
            )
        } else {
            cons(None, tail(mtgt))
        };
        let ctag = if al_truthy(&(spec[2])) {
            xa_air_opt_loop_emit(tail(tlow), "lv_tf", "b1", "l.eq", vec![head(tlow), vec![sym("imm-i"), 0]], fx)
        } else {
            cons(None, tail(tlow))
        };
        let tgu = if al_truthy(&(spec[2])) {
            xa_air_opt_loop_emit(
                tail(ctag),
                "lv_tu",
                "i64",
                "l.sar",
                vec![head(mtgt), vec![sym("imm-i"), 3]],
                fx
            )
        } else {
            mtgt
        };
        let ct = xa_air_opt_loop_emit(
            tail(tgu),
            "lv_tb",
            "b1",
            "l.ult",
            vec![head(tgu), vec![sym("imm-i"), 256]],
            fx
        );
        let cl = xa_air_opt_lv_chk_len(head(msrc), spec[4], pr[3], tail(ct), fx);
        let vt = xa_air_opt_loop_emit(
            tail(cl),
            "lv_vt",
            vec![sym("vec"), "i8", 16],
            "v.broadcast",
            vec![vec![sym("imm-type"), vec![sym("vec"), "i8", 16]], head(tgu)],
            fx
        );
        let cs0 = cons(head(ct), cons(head(cl), pr[0]));
        let cs = (if al_truthy(&(spec[2])) { cons(head(ctag), cs0) } else { cs0 });
        let all = xa_air_opt_loop_all(cs, tail(vt), fx);
        let vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tail(all)[1]);
        let vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, pr[1], None, vb_nm, None, map_put(tail(all)[1], vb_nm, true));
        let vbody = xa_air_opt_lv_beq_body(vb_nm, nth(1, vh), nth(2, vh), nth(4, vh), head(msrc), head(vt), iv, spec, fx, nth(5, vh));
        let dps = xa_air_opt_loop_param_vars(dk[1], None);
        let dterm = xa_air_mk_term(
            "br",
            vec![head(all), vec![sym("blk-ref"), nth(1, vh), dps], vec![sym("blk-ref"), lp[5], dps]],
            None,
            None
        );
        let dblk = xa_air_opt_loop_disp_blk(dk, tail(all), dterm);
        cons(
            xa_air_opt_loop_assemble(fn_, fx, lp, HashMap::new(), vec![dblk, nth(0, vh), vbody], dk[0]),
            nth(1, vh)
        )
    }
}

/// Builds the 16-wide `v16i8` loop body block for byte-equal-count.
pub fn xa_air_opt_lv_beq_body(vb_nm: Val, vh_nm: Val, hvars: Val, xv: Val, msrc: Val, vt: Val, iv: Val, spec: Val, fx: Val, taken: Val) -> Val {
    let ms0 = xa_air_opt_loop_ms(taken);
    let u = if al_truthy(&(iv[2])) {
        xa_air_opt_loop_emit(ms0, "lv_vu", "i64", "l.sar", vec![xv, vec![sym("imm-i"), 3]], fx)
    } else {
        cons(xv, ms0)
    };
    let off = xa_air_opt_loop_emit(
        tail(u),
        "lv_vo",
        "i64",
        "l.add",
        vec![head(u), vec![sym("imm-i"), spec[3]]],
        fx
    );
    let ld = xa_air_opt_loop_emit(
        tail(off),
        "lv_vl",
        vec![sym("vec"), "i8", 16],
        "v.load",
        vec![vec![sym("imm-type"), vec![sym("vec"), "i8", 16]], msrc, head(off)],
        fx
    );
    let eq = xa_air_opt_loop_emit(
        tail(ld),
        "lv_ve",
        vec![sym("vec"), "i8", 16],
        "v.cmpeq",
        vec![head(ld), vt],
        fx
    );
    let mk = xa_air_opt_loop_emit(
        tail(eq),
        "lv_vm",
        "i64",
        "v.movemask",
        vec![vec![sym("imm-type"), vec![sym("vec"), "i8", 16]], head(eq)],
        fx
    );
    let pc = xa_air_opt_loop_emit(tail(mk), "lv_vp", "i64", "l.popcnt", vec![head(mk)], fx);
    let aidx = spec[5];
    let av = nth(aidx, hvars);
    let an = if al_truthy(&(spec[6])) {
        {
            let p8 = xa_air_opt_loop_emit(tail(pc), "lv_p8", "i64", "l.shl", vec![head(pc), vec![sym("imm-i"), 3]], fx);
            let ab = xa_air_opt_loop_emit(tail(p8), "lv_ab", "i64", "l.val.bits", vec![av], fx);
            let as_ = xa_air_opt_loop_emit(tail(ab), "lv_as", "i64", "l.add", vec![head(ab), head(p8)], fx);
            xa_air_opt_loop_emit(tail(as_), "lv_af", "val", "l.fix.word", vec![head(as_)], fx)
        }
    } else {
        xa_air_opt_loop_emit(tail(pc), "lv_as", "i64", "l.add", vec![av, head(pc)], fx)
    };
    let in_ = xa_air_opt_lv_step_iv(xv, iv, 16, tail(an), fx);
    let args1 = xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None);
    let args2 = xa_air_opt_lv_set_nth(args1, aidx, head(an), 0, None);
    xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump(vec![sym("blk-ref"), vh_nm, args2]),
        None
    )
}

/// Maps scalar `i64` reduction op to its SIMD vector op, or nil.
pub fn xa_air_opt_lv_red_vop(op: Val) -> Val {
    if (op == "l.add") {
        "v.add"
    } else if (op == "l.xor") {
        "v.xor"
    } else if (op == "l.and") {
        "v.and"
    } else if (op == "l.or") {
        "v.or"
    } else {
        None
    }
}

/// Matches `acc OP elem` (or `elem OP acc`) for a direct reduction where `elem` is either `ld` (`i64`) or
/// `(l.shl ld 3)` (tagged `val`): returns `(rop src acc-idx acc-val)` or nil.
pub fn xa_air_opt_lv_match_red_direct(lp: Val, iv: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let bids = lp[2];
    let tbid = fx[1].get(nth(1, iv[6]));
    let tblk = (if numberp(tbid) { al_vec_ref(blocks, tbid) } else { None });
    let hps = xa_air_blk_params(al_vec_ref(blocks, lp[0]));
    if (!((xa_list_len(bids) == 2) &&
        numberp(tbid) &&
        (tbid == lp[3]) &&
        al_truthy(&(xa_air_opt_lv_pure_blk_p(tblk))) &&
        (xa_air_opt_lv_mem_counts(xa_air_blk_insts(tblk), 0, xa_air_blk_insts(tblk).len(), 0, 0) == cons(1, 0)))) {
        None
    } else {
        xa_air_opt_lv_find_red_param(hps, 0, lp, iv, fx, None)
    }
}

/// Finds the unique non-IV varying header parameter that reduces an `i64-vec` load via `add`/`xor`/`and`/`or`.
pub fn xa_air_opt_lv_find_red_param(hps: Val, k: i64, lp: Val, iv: Val, fx: Val, chk61_src: Val) -> Val {
    if hps.is_none() {
        None
    } else {
        let p = head(hps);
        let pn = nth(0, p);
        let pty = nth(1, p);
        let la = nth(k, lp[6]);
        if ((k == iv[0]) || (la == vec![sym("var"), pn])) {
            xa_air_opt_lv_find_red_param(tail(hps), al_wrap((k + 1)), lp, iv, fx, chk61_src)
        } else {
            let aval = (pty == "val");
            let w = (if (al_truthy(&(aval)) && (xa_air_opt_loop_def_op(la, fx) == "l.fix.word")) { head(xa_air_opt_loop_def_args(la, fx)) } else { (if (pty == "i64") { la } else { None }) });
            let rop = (if w.is_none() { None } else { xa_air_opt_loop_def_op(w, fx) });
            let wa = (if rop.is_none() { None } else { xa_air_opt_loop_def_args(w, fx) });
            let hps0 = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
            if (!((!xa_air_opt_lv_red_vop(rop).is_none()) &&
                (xa_list_len(wa) == 2) &&
                ((!al_truthy(&(aval))) || al_truthy(&(xa_air_opt_loop_fix_param_p(pn, lp, fx)))) &&
                al_truthy(&(xa_air_opt_lv_other_inv_p(hps0, 0, iv[0], vec![k], lp, fx))))) {
                None
            } else {
                let a0 = nth(0, wa);
                let a1 = nth(1, wa);
                let o0 = xa_air_opt_loop_x_p(a0, pn, aval, fx);
                let o1 = xa_air_opt_loop_x_p(a1, pn, aval, fx);
                let eop = (if al_truthy(&(o0)) { a1 } else { (if al_truthy(&(o1)) { a0 } else { None }) });
                if eop.is_none() {
                    None
                } else if (!chk61_src.is_none()) {
                    if (al_truthy(&(aval)) && (eop == nth(1, chk61_src))) {
                        vec![nth(0, chk61_src), rop, k, aval, true]
                    } else {
                        None
                    }
                } else {
                    let el = if al_truthy(&(aval)) {
                        if ((xa_air_opt_loop_def_op(eop, fx) == "l.shl") &&
                                (nth(1, xa_air_opt_loop_def_args(eop, fx)) == vec![sym("imm-i"), 3])) {
                            nth(0, xa_air_opt_loop_def_args(eop, fx))
                        } else {
                            None
                        }
                    } else {
                        eop
                    };
                    let src = if el.is_none() {
                        None
                    } else {
                        xa_air_opt_lv_loadx_op(el, "i64", 8, 11, "i64-vec", lp, iv, fx)
                    };
                    if src.is_none() {
                        None
                    } else {
                        vec![src, rop, k, aval, None]
                    }
                }
            }
        }
    }
}

/// True when `cond-op` is `(l.eq (l.and rvar 7) 0)` (fixnum low-tag check).
pub fn xa_air_opt_lv_fix_tag_cond_p(cond_op: Val, rvar: Val, fx: Val) -> Val {
    if (!(xa_air_opt_loop_def_op(cond_op, fx) == "l.eq")) {
        None
    } else {
        let ea = xa_air_opt_loop_def_args(cond_op, fx);
        let m = (if (nth(1, ea) == vec![sym("imm-i"), 0]) { nth(0, ea) } else { (if (nth(0, ea) == vec![sym("imm-i"), 0]) { nth(1, ea) } else { None }) });
        let ma = if ((!m.is_none()) && (xa_air_opt_loop_def_op(m, fx) == "l.and")) {
            xa_air_opt_loop_def_args(m, fx)
        } else {
            None
        };
        (
            (!ma.is_none()) &&
            (
                ((nth(0, ma) == rvar) && (nth(1, ma) == vec![sym("imm-i"), 7])) ||
                ((nth(1, ma) == rvar) && (nth(0, ma) == vec![sym("imm-i"), 7]))
            )
        )
    }
}

/// Parses the 61-bit fixnum range branch `targs` of an `i64-vec-ref` load block: either the `l.mul.ovf ld 8` form
/// (`(br ov cold ok)`) or the `l.eq (l.sar (l.shl ld 3) 3) ld` form (`(br ok ok cold)`). Returns `(src sh-op okb slb)`
/// or nil.
pub fn xa_air_opt_lv_chk61_branch(targs: Val, lp: Val, iv: Val, fx: Val) -> Val {
    let blkidx = fx[1];
    let c = nth(0, targs);
    let cop = xa_air_opt_loop_def_op(c, fx);
    if (cop == "l.mul.ovf") {
        let cins = xa_air_opt_loop_def(nth(1, c), fx);
        let ca = (if cins.is_none() { None } else { xa_air_inst_args(cins) });
        let ds = (if cins.is_none() { None } else { xa_air_inst_dsts(cins) });
        let ld_op = if ((xa_list_len(ca) == 2) &&
                (xa_list_len(ds) == 2) &&
                (nth(0, nth(1, ds)) == nth(1, c)) &&
                (xa_air_opt_loop_imm(nth(1, ca)) == 8)) {
            nth(0, ca)
        } else {
            None
        };
        let src = if ld_op.is_none() {
            None
        } else {
            xa_air_opt_lv_loadx_op(ld_op, "i64", 8, 11, "i64-vec", lp, iv, fx)
        };
        if src.is_none() {
            None
        } else {
            vec![
                src,
                vec![sym("var"), nth(0, nth(0, ds))],
                blkidx.get(nth(1, nth(2, targs))),
                blkidx.get(nth(1, nth(1, targs)))
            ]
        }
    } else if (cop == "l.eq") {
        let eqa = xa_air_opt_loop_def_args(c, fx);
        let sar_op = nth(0, eqa);
        let ld_op = nth(1, eqa);
        let sh_op = if ((xa_air_opt_loop_def_op(sar_op, fx) == "l.sar") &&
                (nth(1, xa_air_opt_loop_def_args(sar_op, fx)) == vec![sym("imm-i"), 3])) {
            nth(0, xa_air_opt_loop_def_args(sar_op, fx))
        } else {
            None
        };
        let src = if ((!sh_op.is_none()) &&
                (xa_air_opt_loop_def_op(sh_op, fx) == "l.shl") &&
                (nth(1, xa_air_opt_loop_def_args(sh_op, fx)) == vec![sym("imm-i"), 3]) &&
                (nth(0, xa_air_opt_loop_def_args(sh_op, fx)) == ld_op)) {
            xa_air_opt_lv_loadx_op(ld_op, "i64", 8, 11, "i64-vec", lp, iv, fx)
        } else {
            None
        };
        if src.is_none() {
            None
        } else {
            vec![src, sh_op, blkidx.get(nth(1, nth(1, targs))), blkidx.get(nth(1, nth(2, targs)))]
        }
    } else {
        None
    }
}

/// Recognizes a user-level `i64-vec-ref` reduction with the 61-bit fixnum check (`lb_3`/`lb_0`/`lb_1`/`lb_4`/`lb_5`):
/// returns `#(src rop acc-idx t t)` or nil.
pub fn xa_air_opt_lv_match_red_chk61(lp: Val, iv: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let blkidx = fx[1];
    let tbid = blkidx.get(nth(1, iv[6]));
    let tblk = (if numberp(tbid) { al_vec_ref(blocks, tbid) } else { None });
    let tterm = (if tblk.is_none() { None } else { xa_air_blk_term(tblk) });
    let targs = (if tterm.is_none() { None } else { xa_air_term_args(tterm) });
    let br61 = if ((xa_list_len(lp[2]) == 6) &&
            (!tblk.is_none()) &&
            al_truthy(&(xa_air_opt_lv_noncold_pure_p(lp[2], blocks))) &&
            (xa_air_opt_lv_mem_counts(xa_air_blk_insts(tblk), 0, xa_air_blk_insts(tblk).len(), 0, 0) == cons(1, 0)) &&
            (!tterm.is_none()) &&
            (xa_air_opt_licm_opstr(xa_air_term_op(tterm)) == "br")) {
        xa_air_opt_lv_chk61_branch(targs, lp, iv, fx)
    } else {
        None
    };
    if br61.is_none() {
        None
    } else {
        let src = nth(0, br61);
        let sh_op = nth(1, br61);
        let okb = nth(2, br61);
        let slb = nth(3, br61);
        let lbid = lp[3];
        let lblk = al_vec_ref(blocks, lbid);
        if (!((!src.is_none()) &&
            numberp(okb) &&
            numberp(slb) &&
            al_truthy(&(xa_air_opt_licm_tag_p(xa_air_blk_attrs(al_vec_ref(blocks, slb)), "cold"))))) {
            None
        } else {
            let okt = xa_air_blk_term(al_vec_ref(blocks, okb));
            let ok_ref = if ((!okt.is_none()) &&
                    (xa_air_opt_licm_opstr(xa_air_term_op(okt)) == "jump") &&
                    (xa_list_len(xa_air_term_args(okt)) == 1)) {
                head(xa_air_term_args(okt))
            } else {
                None
            };
            let ok_arg = if ((!ok_ref.is_none()) && (xa_list_len(nth(2, ok_ref)) == 1)) {
                head(nth(2, ok_ref))
            } else {
                None
            };
            let ok_box_p = (
                (!ok_arg.is_none()) &&
                (
                    (xa_air_opt_loop_def_op(ok_arg, fx) == "l.fix.word") &&
                    (xa_air_opt_loop_def_args(ok_arg, fx) == vec![sh_op])
                )
            );
            let jbid = (if al_truthy(&(ok_box_p)) { blkidx.get(nth(1, ok_ref)) } else { None });
            let jblk = (if numberp(jbid) { al_vec_ref(blocks, jbid) } else { None });
            let jps = (if jblk.is_none() { None } else { xa_air_blk_params(jblk) });
            let jterm = (if jblk.is_none() { None } else { xa_air_blk_term(jblk) });
            let jargs = (if jterm.is_none() { None } else { xa_air_term_args(jterm) });
            if (!((!jblk.is_none()) &&
                (xa_list_len(jps) == 1) &&
                (!jterm.is_none()) &&
                (xa_air_opt_licm_opstr(xa_air_term_op(jterm)) == "br") &&
                (nth(1, nth(1, jargs)) == xa_air_blk_name(lblk)) &&
                al_truthy(&(xa_air_opt_lv_trap_blk_p(blkidx.get(nth(1, nth(2, jargs))), blocks))))) {
                None
            } else {
                let rvar = xa_air_opt_lv_find_val_bits(xa_air_blk_insts(jblk), 0, xa_air_blk_insts(jblk).len(), nth(0, head(jps)));
                if (rvar.is_none() || (!(al_truthy(&(xa_air_opt_lv_fix_tag_cond_p(nth(0, jargs), rvar, fx)))))) {
                    None
                } else {
                    xa_air_opt_lv_find_red_param(xa_air_blk_params(al_vec_ref(blocks, lp[0])), 0, lp, iv, fx, vec![src, rvar])
                }
            }
        }
    }
}

/// True when block id `bid` is a cold trap block (single `trap` terminator, no instructions).
pub fn xa_air_opt_lv_trap_blk_p(bid: Val, blocks: Val) -> Val {
    if (!numberp(bid)) {
        None
    } else {
        let blk = al_vec_ref(blocks, bid);
        let term = xa_air_blk_term(blk);
        (
            (xa_air_blk_insts(blk).len() == 0) &&
            ((!term.is_none()) && (xa_air_opt_licm_opstr(xa_air_term_op(term)) == "trap"))
        )
    }
}

/// Finds `(l.val.bits vn)` in `insts[i..n)` and returns its `(var dst)` operand, or nil.
pub fn xa_air_opt_lv_find_val_bits(insts: Val, i: i64, n: i64, vn: Val) -> Val {
    if (i >= n) {
        None
    } else {
        let ins = al_vec_ref(insts, i);
        if ((xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.val.bits") &&
            (head(xa_air_inst_args(ins)) == vec![sym("var"), vn])) {
            vec![sym("var"), nth(0, head(xa_air_inst_dsts(ins)))]
        } else {
            xa_air_opt_lv_find_val_bits(insts, al_wrap((i + 1)), n, vn)
        }
    }
}

/// Emits the 2-wide `v2i64` integer reduction loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
pub fn xa_air_opt_lv_emit_i64_red(fn_: Val, fx: Val, lp: Val, iv: Val, spec: Val) -> Val {
    let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
    let am = dk[2];
    let pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, 2);
    let msrc = (if pr.is_none() { None } else { xa_air_opt_loop_mat(spec[0], lp, fx, am, pr[4], 0) });
    if msrc.is_none() {
        None
    } else {
        let cl = xa_air_opt_lv_chk_len(head(msrc), 3, pr[3], tail(msrc), fx);
        let rop = spec[1];
        let chk61 = spec[4];
        let idv = (if (rop == "l.and") { -1 } else { 0 });
        let vid = xa_air_opt_loop_emit(
            tail(cl),
            "lv_vi",
            vec![sym("vec"), "i64", 2],
            "v.broadcast",
            vec![vec![sym("imm-type"), vec![sym("vec"), "i64", 2]], vec![sym("imm-i"), idv]],
            fx
        );
        let vb = if al_truthy(&(chk61)) {
            xa_air_opt_loop_emit(
                tail(vid),
                "lv_vb",
                vec![sym("vec"), "i64", 2],
                "v.broadcast",
                vec![vec![sym("imm-type"), vec![sym("vec"), "i64", 2]], vec![sym("imm-i"), 1152921504606846976]],
                fx
            )
        } else {
            cons(None, tail(vid))
        };
        let vz = if al_truthy(&(chk61)) {
            xa_air_opt_loop_emit(
                tail(vb),
                "lv_vz",
                vec![sym("vec"), "i64", 2],
                "v.broadcast",
                vec![vec![sym("imm-type"), vec![sym("vec"), "i64", 2]], vec![sym("imm-i"), 0]],
                fx
            )
        } else {
            cons(None, tail(vb))
        };
        let all = xa_air_opt_loop_all(cons(head(cl), pr[0]), tail(vz), fx);
        let tk0 = tail(all)[1];
        let vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tk0);
        let ve_nm = xa_air_opt_loop_fresh_blk(lp[5], "_ve", 0, fx[1], map_put(tk0, vb_nm, true));
        let va_nm = xa_air_opt_licm_fresh("lv_va", "_", 0, fx[2], map_put(map_put(tk0, vb_nm, true), ve_nm, true));
        let vo_nm = if al_truthy(&(chk61)) {
            xa_air_opt_licm_fresh(
                "lv_vo",
                "_",
                0,
                fx[2],
                map_put(map_put(map_put(tk0, vb_nm, true), ve_nm, true), va_nm, true)
            )
        } else {
            None
        };
        let eps = if al_truthy(&(chk61)) {
            vec![vec![va_nm, vec![sym("vec"), "i64", 2]], vec![vo_nm, vec![sym("vec"), "i64", 2]]]
        } else {
            vec![vec![va_nm, vec![sym("vec"), "i64", 2]]]
        };
        let tk1 = if al_truthy(&(chk61)) {
            map_put(map_put(map_put(map_put(tk0, vb_nm, true), ve_nm, true), va_nm, true), vo_nm, true)
        } else {
            map_put(map_put(map_put(tk0, vb_nm, true), ve_nm, true), va_nm, true)
        };
        let vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, pr[1], eps, vb_nm, ve_nm, tk1);
        let vbody = xa_air_opt_lv_i64_red_body(vb_nm, nth(1, vh), nth(2, vh), nth(3, vh), nth(4, vh), head(msrc), head(vb), iv, spec, fx, nth(5, vh));
        let dps = xa_air_opt_loop_param_vars(dk[1], None);
        let vexit = xa_air_opt_lv_i64_red_exit(ve_nm, lp, nth(2, vh), nth(3, vh), dps, iv, spec, fx, tail(vbody));
        let init_e = (if al_truthy(&(chk61)) { vec![head(vid), head(vz)] } else { vec![head(vid)] });
        let dterm = xa_air_mk_term(
            "br",
            vec![
                head(all),
                vec![sym("blk-ref"), nth(1, vh), append(dps, init_e)],
                vec![sym("blk-ref"), lp[5], dps]
            ],
            None,
            None
        );
        let dblk = xa_air_opt_loop_disp_blk(dk, tail(all), dterm);
        cons(
            xa_air_opt_loop_assemble(
                fn_,
                fx,
                lp,
                HashMap::new(),
                vec![dblk, nth(0, vh), head(vbody), vexit],
                dk[0]
            ),
            nth(1, vh)
        )
    }
}

/// Builds the 2-wide `v2i64` loop body block for `i64-vec` reduction: returns `(blk . taken)`.
pub fn xa_air_opt_lv_i64_red_body(vb_nm: Val, vh_nm: Val, hvars: Val, evars: Val, xv: Val, msrc: Val, vbias: Val, iv: Val, spec: Val, fx: Val, taken: Val) -> Val {
    let ms0 = xa_air_opt_loop_ms(taken);
    let boff = if al_truthy(&(iv[2])) {
        xa_air_opt_loop_emit(ms0, "lv_of", "i64", "l.add", vec![xv, vec![sym("imm-i"), 11]], fx)
    } else {
        {
            let sh = xa_air_opt_loop_emit(ms0, "lv_sh", "i64", "l.shl", vec![xv, vec![sym("imm-i"), 3]], fx);
            xa_air_opt_loop_emit(tail(sh), "lv_of", "i64", "l.add", vec![head(sh), vec![sym("imm-i"), 11]], fx)
        }
    };
    let ld = xa_air_opt_loop_emit(
        tail(boff),
        "lv_ld",
        vec![sym("vec"), "i64", 2],
        "v.load",
        vec![vec![sym("imm-type"), vec![sym("vec"), "i64", 2]], msrc, head(boff)],
        fx
    );
    let vop = xa_air_opt_lv_red_vop(spec[1]);
    let va2 = xa_air_opt_loop_emit(
        tail(ld),
        "lv_va",
        vec![sym("vec"), "i64", 2],
        vop,
        vec![nth(0, evars), head(ld)],
        fx
    );
    let vo2 = if al_truthy(&(spec[4])) {
        {
            let bt = xa_air_opt_loop_emit(
                tail(va2),
                "lv_bt",
                vec![sym("vec"), "i64", 2],
                "v.add",
                vec![head(ld), vbias],
                fx
            );
            xa_air_opt_loop_emit(
                tail(bt),
                "lv_vo",
                vec![sym("vec"), "i64", 2],
                "v.or",
                vec![nth(1, evars), head(bt)],
                fx
            )
        }
    } else {
        cons(None, tail(va2))
    };
    let in_ = xa_air_opt_lv_step_iv(xv, iv, 2, tail(vo2), fx);
    let args1 = xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None);
    let eargs = (if al_truthy(&(spec[4])) { vec![head(va2), head(vo2)] } else { vec![head(va2)] });
    let blk = xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump(vec![sym("blk-ref"), vh_nm, append(args1, eargs)]),
        None
    );
    cons(blk, tail(in_)[1])
}

/// Builds the `v2i64` horizontal reduction + optional 61-bit trap-check exit block jumping to scalar `H`.
pub fn xa_air_opt_lv_i64_red_exit(ve_nm: Val, lp: Val, hvars: Val, evars: Val, dps: Val, iv: Val, spec: Val, fx: Val, taken: Val) -> Val {
    let hps = xa_air_blk_params(al_vec_ref(fx[0], lp[0]));
    let r = xa_air_opt_loop_name_vals(hps, fx, HashMap::new(), taken);
    let eps0 = xa_air_opt_loop_ren_params(hps, head(r), None);
    let hvs = xa_air_opt_loop_param_vars(eps0, None);
    let va_n = xa_air_opt_licm_fresh("lv_ea", "_", 0, fx[2], tail(r));
    let tk1 = map_put(tail(r), va_n, true);
    let vo_n = (if al_truthy(&(spec[4])) { xa_air_opt_licm_fresh("lv_eo", "_", 0, fx[2], tk1) } else { None });
    let tk2 = (if al_truthy(&(spec[4])) { map_put(tk1, vo_n, true) } else { tk1 });
    let epx = if al_truthy(&(spec[4])) {
        vec![vec![va_n, vec![sym("vec"), "i64", 2]], vec![vo_n, vec![sym("vec"), "i64", 2]]]
    } else {
        vec![vec![va_n, vec![sym("vec"), "i64", 2]]]
    };
    let ms0 = xa_air_opt_loop_ms(tk2);
    let rop = spec[1];
    let e0 = xa_air_opt_loop_emit(
        ms0,
        "lv_e0",
        "i64",
        "v.extract",
        vec![vec![sym("imm-type"), "i64"], vec![sym("var"), va_n], vec![sym("imm-i"), 0]],
        fx
    );
    let e1 = xa_air_opt_loop_emit(
        tail(e0),
        "lv_e1",
        "i64",
        "v.extract",
        vec![vec![sym("imm-type"), "i64"], vec![sym("var"), va_n], vec![sym("imm-i"), 1]],
        fx
    );
    let rd = xa_air_opt_loop_emit(tail(e1), "lv_rd", "i64", rop, vec![head(e0), head(e1)], fx);
    let aidx = spec[2];
    let av = nth(aidx, hvs);
    let comb = if al_truthy(&(spec[3])) {
        {
            let r8 = xa_air_opt_loop_emit(tail(rd), "lv_r8", "i64", "l.shl", vec![head(rd), vec![sym("imm-i"), 3]], fx);
            let ab = xa_air_opt_loop_emit(tail(r8), "lv_ab", "i64", "l.val.bits", vec![av], fx);
            let ac = xa_air_opt_loop_emit(tail(ab), "lv_ac", "i64", rop, vec![head(ab), head(r8)], fx);
            xa_air_opt_loop_emit(tail(ac), "lv_af", "val", "l.fix.word", vec![head(ac)], fx)
        }
    } else {
        xa_air_opt_loop_emit(tail(rd), "lv_ac", "i64", rop, vec![av, head(rd)], fx)
    };
    let rem_args = xa_air_opt_lv_set_nth(hvs, aidx, head(comb), 0, None);
    if (!al_truthy(&(spec[4]))) {
        xa_air_mk_blk(
            -1,
            ve_nm,
            append(eps0, epx),
            xa_air_list_to_vec(reverse(tail(comb)[0])),
            xa_air_opt_loop_jump(vec![sym("blk-ref"), lp[5], rem_args]),
            None
        )
    } else {
        let o0 = xa_air_opt_loop_emit(
            tail(comb),
            "lv_o0",
            "i64",
            "v.extract",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), vo_n], vec![sym("imm-i"), 0]],
            fx
        );
        let o1 = xa_air_opt_loop_emit(
            tail(o0),
            "lv_o1",
            "i64",
            "v.extract",
            vec![vec![sym("imm-type"), "i64"], vec![sym("var"), vo_n], vec![sym("imm-i"), 1]],
            fx
        );
        let oo = xa_air_opt_loop_emit(tail(o1), "lv_oo", "i64", "l.or", vec![head(o0), head(o1)], fx);
        let om = xa_air_opt_loop_emit(
            tail(oo),
            "lv_om",
            "i64",
            "l.and",
            vec![head(oo), vec![sym("imm-i"), -2305843009213693952]],
            fx
        );
        let ok = xa_air_opt_loop_emit(tail(om), "lv_ok", "b1", "l.eq", vec![head(om), vec![sym("imm-i"), 0]], fx);
        xa_air_mk_blk(
            -1,
            ve_nm,
            append(eps0, epx),
            xa_air_list_to_vec(reverse(tail(ok)[0])),
            xa_air_mk_term(
                "br",
                vec![head(ok), vec![sym("blk-ref"), lp[5], rem_args], vec![sym("blk-ref"), lp[5], dps]],
                None,
                None
            ),
            None
        )
    }
}

/// Maps scalar elementwise op to SIMD op for element type `ety`, or nil.
pub fn xa_air_opt_lv_map_vop(op: Val, ety: Val) -> Val {
    if (ety == "f64") {
        if (op == "l.fadd") {
            "v.add"
        } else if (op == "l.fsub") {
            "v.sub"
        } else if (op == "l.fmul") {
            "v.mul"
        } else {
            None
        }
    } else if (ety == "i64") {
        if (op == "l.add") {
            "v.add"
        } else if (op == "l.sub") {
            "v.sub"
        } else if (op == "l.xor") {
            "v.xor"
        } else if (op == "l.and") {
            "v.and"
        } else if (op == "l.or") {
            "v.or"
        } else {
            None
        }
    } else if (ety == "i8") {
        if (op == "l.xor") {
            "v.xor"
        } else if (op == "l.and") {
            "v.and"
        } else if (op == "l.or") {
            "v.or"
        } else {
            None
        }
    } else {
        None
    }
}

/// Matches one leaf of an elementwise map expression: `('vec base-op)` for a contiguous load or `('sc inv-op)` for a
/// loop-invariant scalar of type `ety`, else nil. For `i8`, requires leaf tagging to match `tag-p`.
pub fn xa_air_opt_lv_map_leaf(a: Val, ety: Val, kind: Val, sc: i64, tag_p: Val, lp: Val, iv: Val, fx: Val) -> Val {
    if (ety == "i8") {
        let bo = xa_air_opt_lv_byte_op(a, kind, 11, lp, iv, fx);
        if ((!bo.is_none()) && (tail(bo) == tag_p)) {
            vec![sym("vec"), head(bo)]
        } else {
            None
        }
    } else {
        let b = xa_air_opt_lv_loadx_op(a, ety, sc, 11, kind, lp, iv, fx);
        if (!b.is_none()) {
            vec![sym("vec"), b]
        } else if (((!al_truthy(&(xa_air_opt_licm_var_p(a)))) ||
                (xa_air_opt_licm_type_of(nth(1, a), fx[2]) == ety)) &&
            al_truthy(&(xa_air_opt_loop_inv_p(a, lp, fx)))) {
            vec![sym("sc"), a]
        } else {
            None
        }
    }
}

/// Matches an elementwise map expression tree (depth <= 2, e.g. `a[i] op b[i]` or `alpha * a[i] + b[i]`): returns
/// `('bin vop lhs rhs)` or `('axpy a-vec b-vec alpha-sc mul-swap add-swap)`, or nil.
pub fn xa_air_opt_lv_map_expr(val: Val, ety: Val, kind: Val, sc: i64, lp: Val, iv: Val, fx: Val) -> Val {
    let tr_p = ((ety == "i8") && (xa_air_opt_loop_def_op(val, fx) == "l.trunc"));
    let ta = (if al_truthy(&(tr_p)) { nth(1, xa_air_opt_loop_def_args(val, fx)) } else { val });
    let tag_p = if al_truthy(&(tr_p)) {
        (
            (xa_air_opt_loop_def_op(ta, fx) == "l.sar") &&
            (nth(1, xa_air_opt_loop_def_args(ta, fx)) == vec![sym("imm-i"), 3])
        )
    } else {
        None
    };
    let v0 = (if al_truthy(&(tag_p)) { nth(0, xa_air_opt_loop_def_args(ta, fx)) } else { ta });
    let op = xa_air_opt_loop_def_op(v0, fx);
    let vop = xa_air_opt_lv_map_vop(op, ety);
    let args = xa_air_opt_loop_def_args(v0, fx);
    if (vop.is_none() || (!(xa_list_len(args) == 2))) {
        None
    } else {
        let l0 = xa_air_opt_lv_map_leaf(nth(0, args), ety, kind, sc, tag_p, lp, iv, fx);
        let l1 = xa_air_opt_lv_map_leaf(nth(1, args), ety, kind, sc, tag_p, lp, iv, fx);
        if ((!l0.is_none()) &&
            (!l1.is_none()) &&
            (al_eq(head(l0), sym("vec")) || al_eq(head(l1), sym("vec")))) {
            vec![sym("bin"), vop, l0, l1]
        } else if ((ety == "f64") && (op == "l.fadd") && (!l1.is_none()) && al_eq(head(l1), sym("vec"))) {
            xa_air_opt_lv_match_axpy(nth(0, args), nth(1, l1), None, lp, iv, fx)
        } else if ((ety == "f64") && (op == "l.fadd") && (!l0.is_none()) && al_eq(head(l0), sym("vec"))) {
            xa_air_opt_lv_match_axpy(nth(1, args), nth(1, l0), true, lp, iv, fx)
        } else {
            None
        }
    }
}

/// Matches `fmul(alpha, a[i])` or `fmul(a[i], alpha)` inside `fadd(..., b[i])`, preserving scalar operand order for
/// IEEE-754 NaN payload parity: returns `('axpy a b alpha mul-swap add-swap)` or nil.
pub fn xa_air_opt_lv_match_axpy(mul_op: Val, b_vec: Val, add_swap: Val, lp: Val, iv: Val, fx: Val) -> Val {
    if (!(xa_air_opt_loop_def_op(mul_op, fx) == "l.fmul")) {
        None
    } else {
        let ma = xa_air_opt_loop_def_args(mul_op, fx);
        let m0 = xa_air_opt_lv_map_leaf(nth(0, ma), "f64", "f64-vec", 8, None, lp, iv, fx);
        let m1 = xa_air_opt_lv_map_leaf(nth(1, ma), "f64", "f64-vec", 8, None, lp, iv, fx);
        if ((!m0.is_none()) &&
            (!m1.is_none()) &&
            al_eq(head(m0), sym("vec")) &&
            al_eq(head(m1), sym("sc"))) {
            vec![sym("axpy"), nth(1, m0), b_vec, nth(1, m1), None, add_swap]
        } else if ((!m0.is_none()) &&
            (!m1.is_none()) &&
            al_eq(head(m1), sym("vec")) &&
            al_eq(head(m0), sym("sc"))) {
            vec![sym("axpy"), nth(1, m1), b_vec, nth(1, m0), true, add_swap]
        } else {
            None
        }
    }
}

/// Finds the unique `l.storex` instruction inside blocks `bids`: returns `(blk-id . inst)` or nil if != 1 storex.
pub fn xa_air_opt_lv_find_storex(bids: Val, blocks: Val, found: Val) -> Val {
    if bids.is_none() {
        found
    } else {
        let blk = al_vec_ref(blocks, head(bids));
        let r = xa_air_opt_lv_find_storex_insts(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len(), head(bids), found);
        if al_eq(r, sym("many")) {
            None
        } else {
            xa_air_opt_lv_find_storex(tail(bids), blocks, r)
        }
    }
}

/// Scans insts[i..n) for `l.storex`, returning 'many if more than one is found.
pub fn xa_air_opt_lv_find_storex_insts(insts: Val, i: i64, n: i64, bid: Val, found: Val) -> Val {
    if (i >= n) {
        found
    } else {
        let ins = al_vec_ref(insts, i);
        if (xa_air_opt_licm_opstr(xa_air_inst_op(ins)) == "l.storex") {
            if found.is_none() {
                xa_air_opt_lv_find_storex_insts(insts, al_wrap((i + 1)), n, bid, cons(bid, ins))
            } else {
                sym("many")
            }
        } else {
            xa_air_opt_lv_find_storex_insts(insts, al_wrap((i + 1)), n, bid, found)
        }
    }
}

/// Recognizes an elementwise map loop (`f64-vec`, `u8-vec`, or direct `i64-vec`, either 1-block pure store or
/// `pwf`-guarded FBIP loop): returns `#(ety kind sc lanes dst-op dst-idx pwf-idx expr)` or nil.
pub fn xa_air_opt_lv_match_map(lp: Val, iv: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let bids = lp[2];
    let st = xa_air_opt_lv_find_storex(bids, blocks, None);
    if st.is_none() {
        None
    } else {
        let sins = tail(st);
        let sargs = xa_air_inst_args(sins);
        let ety = if ((xa_list_len(sargs) == 6) &&
                pairp(nth(0, sargs)) &&
                al_eq(head(nth(0, sargs)), sym("imm-type"))) {
            (nth(1, nth(0, sargs))).to_string()
        } else {
            None
        };
        let sc = (if (ety == "f64") { 8 } else { (if (ety == "i64") { 8 } else { (if (ety == "i8") { 1 } else { 0 }) }) });
        let kind = (if (ety == "f64") { "f64-vec" } else { (if (ety == "i64") { "i64-vec" } else { (if (ety == "i8") { "u8-vec" } else { None }) }) });
        let lanes = (if (ety == "i8") { 16 } else { 2 });
        let dstop = (if (sc > 0) { nth(1, sargs) } else { None });
        let hps = xa_air_blk_params(al_vec_ref(blocks, lp[0]));
        if (!((sc > 0) &&
            (xa_air_opt_loop_imm(nth(4, sargs)) == 11) &&
            al_truthy(&(xa_air_opt_lv_idx_ok_p(nth(2, sargs), xa_air_opt_loop_imm(nth(3, sargs)), sc, iv, fx))) &&
            al_truthy(&(xa_air_opt_licm_var_p(dstop))) &&
            al_truthy(&(xa_air_opt_loop_kind_p(xa_air_opt_licm_facts_of(nth(1, dstop), fx[2]), kind))))) {
            None
        } else {
            let didx = xa_air_opt_loop_param_idx(hps, nth(1, dstop), 0);
            let pwf_idx = xa_air_opt_lv_find_pwf_idx(hps, 0, xa_air_blk_attrs(al_vec_ref(blocks, lp[0])));
            let ok_idxs = (if ((didx >= 0) && (pwf_idx >= 0)) { vec![didx, pwf_idx] } else { (if (didx >= 0) { vec![didx] } else { None }) });
            let dst_ok = al_or(
                if al_truthy(&(xa_air_opt_loop_inv_p(dstop, lp, fx))) {
                    (if (xa_list_len(bids) == 2) { xa_air_opt_lv_body_safe_map_p(bids, blocks) } else { None })
                } else {
                    None
                },
                || (if (didx >= 0) { xa_air_opt_lv_pwf_store_ok_p(head(st), nth(1, dstop), lp, fx) } else { None })
            );
            let expr = if (al_truthy(&(dst_ok)) &&
                    al_truthy(&(xa_air_opt_lv_other_inv_p(hps, 0, iv[0], ok_idxs, lp, fx)))) {
                xa_air_opt_lv_map_expr(nth(5, sargs), ety, kind, sc, lp, iv, fx)
            } else {
                None
            };
            if expr.is_none() {
                None
            } else {
                vec![ety, kind, sc, lanes, dstop, didx, pwf_idx, expr]
            }
        }
    }
}

/// Index of the `pwf` header parameter named by `(pwfc-<name>)` attribute, or -1.
pub fn xa_air_opt_lv_find_pwf_idx(hps: Val, k: i64, attrs: Val) -> Val {
    if hps.is_none() {
        -1
    } else if al_truthy(&(xa_air_opt_licm_tag_p(attrs, concat("pwfc-", nth(0, head(hps)))))) {
        k
    } else {
        xa_air_opt_lv_find_pwf_idx(tail(hps), al_wrap((k + 1)), attrs)
    }
}

/// Verifies that a `pwf`-guarded store block `sbid` jumps to the latch passing `(dst, 1)`, and that the non-cold
/// body has no calls other than `rt_w1d_vec_writable`.
pub fn xa_air_opt_lv_pwf_store_ok_p(sbid: Val, dnm: Val, lp: Val, fx: Val) -> Val {
    let blocks = fx[0];
    let sblk = al_vec_ref(blocks, sbid);
    let sterm = xa_air_blk_term(sblk);
    let sargs = (if sterm.is_none() { None } else { xa_air_term_args(sterm) });
    let lbid = lp[3];
    let lblk = al_vec_ref(blocks, lbid);
    if (!sterm.is_none()) {
        if (xa_air_opt_licm_opstr(xa_air_term_op(sterm)) == "jump") {
            if (xa_list_len(sargs) == 1) {
                if (nth(1, head(sargs)) == xa_air_blk_name(lblk)) {
                    if ((nth(2, head(sargs)) == vec![vec![sym("var"), dnm]]) ||
                            (nth(2, head(sargs)) == vec![vec![sym("var"), dnm], vec![sym("imm-i"), 1]])) {
                        xa_air_opt_lv_body_safe_map_p(lp[2], blocks)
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

/// True when every non-cold block in `bids` has no calls other than `rt_w1d_vec_writable` and no allocations.
pub fn xa_air_opt_lv_body_safe_map_p(bids: Val, blocks: Val) -> Val {
    if bids.is_none() {
        true
    } else {
        let blk = al_vec_ref(blocks, head(bids));
        if (al_truthy(&(xa_air_opt_licm_tag_p(xa_air_blk_attrs(blk), "cold"))) ||
            al_truthy(&(xa_air_opt_lv_safe_map_insts_p(xa_air_blk_insts(blk), 0, xa_air_blk_insts(blk).len())))) {
            xa_air_opt_lv_body_safe_map_p(tail(bids), blocks)
        } else {
            None
        }
    }
}

/// Tail-recursive instruction check for xa-air-opt-lv-body-safe-map-p.
pub fn xa_air_opt_lv_safe_map_insts_p(insts: Val, i: i64, n: i64) -> Val {
    if (i >= n) {
        true
    } else {
        let ins = al_vec_ref(insts, i);
        let op = xa_air_opt_licm_opstr(xa_air_inst_op(ins));
        if (al_eq(xa_air_opt_licm_op_class(op), sym("pure")) ||
            al_truthy(&(xa_air_opt_lv_cmp_op_p(op))) ||
            (op == "l.load") ||
            (op == "l.loadx") ||
            (op == "l.storex") ||
            (op == "l.tc.load") ||
            ((op == "call.rt") && (xa_air_v_callee_name(xa_air_inst_args(ins)) == "rt_w1d_vec_writable"))) {
            xa_air_opt_lv_safe_map_insts_p(insts, al_wrap((i + 1)), n)
        } else {
            None
        }
    }
}

/// Collects all source vector operands referenced by a map expression `expr`.
pub fn xa_air_opt_lv_expr_vecs(expr: Val) -> Val {
    if al_eq(head(expr), sym("axpy")) {
        vec![nth(1, expr), nth(2, expr)]
    } else {
        let l0 = nth(2, expr);
        let l1 = nth(3, expr);
        append(
            (if al_eq(head(l0), sym("vec")) { vec![nth(1, l0)] } else { None }),
            (if al_eq(head(l1), sym("vec")) { vec![nth(1, l1)] } else { None })
        )
    }
}

/// Materializes all source vectors and emits bounds + pointer-disjointness (`dst != src`) checks: returns
/// `(list mat-vecs conds state)` or nil.
pub fn xa_air_opt_lv_mat_srcs(srcs: Val, dst_bits: Val, uhi: Val, lp: Val, fx: Val, am: Val, ms: Val, mvs: Val, conds: Val) -> Val {
    if srcs.is_none() {
        vec![reverse(mvs), conds, ms]
    } else {
        let r = xa_air_opt_loop_mat(head(srcs), lp, fx, am, ms, 0);
        if r.is_none() {
            None
        } else {
            let cl = xa_air_opt_lv_chk_len(head(r), 3, uhi, tail(r), fx);
            let sb = xa_air_opt_loop_emit(tail(cl), "lv_sb", "i64", "l.val.bits", vec![head(r)], fx);
            let cd = xa_air_opt_loop_emit(tail(sb), "lv_dj", "b1", "l.ne", vec![dst_bits, head(sb)], fx);
            xa_air_opt_lv_mat_srcs(tail(srcs), dst_bits, uhi, lp, fx, am, tail(cd), cons(head(r), mvs), cons(head(cl), cons(head(cd), conds)))
        }
    }
}

/// Emits FBIP writability checks (`sandbox != 2` and `rt_w1d_vec_writable`) when `didx >= 0`: returns `(conds . state)`.
pub fn xa_air_opt_lv_map_wr_chks(didx: i64, mdst: Val, ms: Val, fx: Val, conds: Val) -> Val {
    if (didx < 0) {
        cons(conds, ms)
    } else {
        let sb = xa_air_opt_loop_emit(
            ms,
            "lv_sb",
            "i64",
            "l.tc.load",
            vec![vec![sym("imm-type"), "i64"], vec![sym("imm-sym"), "sandbox"]],
            fx
        );
        let csb = xa_air_opt_loop_emit(tail(sb), "lv_ns", "b1", "l.ne", vec![head(sb), vec![sym("imm-i"), 2]], fx);
        let db0 = xa_air_opt_loop_emit(tail(csb), "lv_d0", "i64", "l.val.bits", vec![mdst], fx);
        let dp = xa_air_opt_loop_emit(tail(db0), "lv_dp", "i64", "l.sub", vec![head(db0), vec![sym("imm-i"), 5]], fx);
        let wr = xa_air_opt_loop_emit(
            tail(dp),
            "lv_wr",
            "i64",
            "call.rt",
            vec![vec![sym("imm-sym"), "rt_w1d_vec_writable"], head(dp)],
            fx
        );
        let cwr = xa_air_opt_loop_emit(tail(wr), "lv_cw", "b1", "l.ne", vec![head(wr), vec![sym("imm-i"), 0]], fx);
        cons(cons(head(csb), cons(head(cwr), conds)), tail(cwr))
    }
}

/// Emits the 128-bit SIMD elementwise map loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
pub fn xa_air_opt_lv_emit_map(fn_: Val, fx: Val, lp: Val, iv: Val, spec: Val) -> Val {
    let dk = xa_air_opt_loop_disp(lp, fx, HashMap::new());
    let am = dk[2];
    let lanes = spec[3];
    let pr = xa_air_opt_lv_pre_range(lp, iv, fx, dk, lanes);
    let didx = spec[5];
    let mdst = (if pr.is_none() { None } else { (if (didx >= 0) { cons(am.get(nth(1, spec[4])), pr[4]) } else { xa_air_opt_loop_mat(spec[4], lp, fx, am, pr[4], 0) }) });
    if mdst.is_none() {
        None
    } else {
        let wc = xa_air_opt_lv_map_wr_chks(didx, head(mdst), tail(mdst), fx, pr[0]);
        let cdl = xa_air_opt_lv_chk_len(head(mdst), 3, pr[3], tail(wc), fx);
        let db = xa_air_opt_loop_emit(tail(cdl), "lv_db", "i64", "l.val.bits", vec![head(mdst)], fx);
        let sr = xa_air_opt_lv_mat_srcs(xa_air_opt_lv_expr_vecs(spec[7]), head(db), pr[3], lp, fx, am, tail(db), None, cons(head(cdl), head(wc)));
        if sr.is_none() {
            None
        } else {
            xa_air_opt_lv_emit_map_build(fn_, fx, lp, iv, spec, dk, pr, head(mdst), nth(0, sr), nth(1, sr), nth(2, sr))
        }
    }
}

/// Second half of xa-air-opt-lv-emit-map: broadcasts any scalar operand, builds `vhdr`, `vbody`, and dispatch `dblk`.
pub fn xa_air_opt_lv_emit_map_build(fn_: Val, fx: Val, lp: Val, iv: Val, spec: Val, dk: Val, pr: Val, mdst: Val, msrcs: Val, conds: Val, ms: Val) -> Val {
    let ety = spec[0];
    let lanes = spec[3];
    let vty = vec![sym("vec"), ety, lanes];
    let expr = spec[7];
    let sc_op = (if al_eq(head(expr), sym("axpy")) { nth(3, expr) } else { (if al_eq(head(nth(2, expr)), sym("sc")) { nth(1, nth(2, expr)) } else { (if al_eq(head(nth(3, expr)), sym("sc")) { nth(1, nth(3, expr)) } else { None }) }) });
    let msc = if sc_op.is_none() {
        cons(None, ms)
    } else {
        xa_air_opt_loop_mat(sc_op, lp, fx, dk[2], ms, 0)
    };
    if msc.is_none() {
        None
    } else {
        let vsc = if sc_op.is_none() {
            cons(None, tail(msc))
        } else {
            xa_air_opt_loop_emit(
                tail(msc),
                "lv_vs",
                vty,
                "v.broadcast",
                vec![vec![sym("imm-type"), vty], head(msc)],
                fx
            )
        };
        let all = xa_air_opt_loop_all(conds, tail(vsc), fx);
        let tk0 = tail(all)[1];
        let vb_nm = xa_air_opt_loop_fresh_blk(lp[5], "_vb", 0, fx[1], tk0);
        let vh = xa_air_opt_lv_mk_vhdr(lp, iv, fx, pr[1], None, vb_nm, None, map_put(tk0, vb_nm, true));
        let vbody = xa_air_opt_lv_map_body(vb_nm, nth(1, vh), nth(2, vh), nth(4, vh), mdst, msrcs, head(vsc), iv, spec, vty, fx, nth(5, vh));
        let dps = xa_air_opt_loop_param_vars(dk[1], None);
        let pwf_idx = spec[6];
        let vh_args = if (pwf_idx >= 0) {
            xa_air_opt_lv_set_nth(dps, pwf_idx, vec![sym("imm-i"), 1], 0, None)
        } else {
            dps
        };
        let dterm = xa_air_mk_term(
            "br",
            vec![head(all), vec![sym("blk-ref"), nth(1, vh), vh_args], vec![sym("blk-ref"), lp[5], dps]],
            None,
            None
        );
        let dblk = xa_air_opt_loop_disp_blk(dk, tail(all), dterm);
        cons(
            xa_air_opt_loop_assemble(fn_, fx, lp, HashMap::new(), vec![dblk, nth(0, vh), vbody], dk[0]),
            nth(1, vh)
        )
    }
}

/// Builds the 128-bit SIMD elementwise map body block.
pub fn xa_air_opt_lv_map_body(vb_nm: Val, vh_nm: Val, hvars: Val, xv: Val, mdst: Val, msrcs: Val, vsc: Val, iv: Val, spec: Val, vty: Val, fx: Val, taken: Val) -> Val {
    let ms0 = xa_air_opt_loop_ms(taken);
    let sc = spec[2];
    let lanes = spec[3];
    let off = (if (sc == 8) { if al_truthy(&(iv[2])) {
        xa_air_opt_loop_emit(ms0, "lv_of", "i64", "l.add", vec![xv, vec![sym("imm-i"), 11]], fx)
    } else {
        {
            let sh = xa_air_opt_loop_emit(ms0, "lv_sh", "i64", "l.shl", vec![xv, vec![sym("imm-i"), 3]], fx);
            xa_air_opt_loop_emit(tail(sh), "lv_of", "i64", "l.add", vec![head(sh), vec![sym("imm-i"), 11]], fx)
        }
    } } else { {
        let u = if al_truthy(&(iv[2])) {
            xa_air_opt_loop_emit(ms0, "lv_vu", "i64", "l.sar", vec![xv, vec![sym("imm-i"), 3]], fx)
        } else {
            cons(xv, ms0)
        };
        xa_air_opt_loop_emit(tail(u), "lv_of", "i64", "l.add", vec![head(u), vec![sym("imm-i"), 11]], fx)
    } });
    let expr = spec[7];
    let res = if al_eq(head(expr), sym("axpy")) {
        {
            let la = xa_air_opt_loop_emit(
                tail(off),
                "lv_la",
                vty,
                "v.load",
                vec![vec![sym("imm-type"), vty], nth(0, msrcs), head(off)],
                fx
            );
            let lb = xa_air_opt_loop_emit(
                tail(la),
                "lv_lb",
                vty,
                "v.load",
                vec![vec![sym("imm-type"), vty], nth(1, msrcs), head(off)],
                fx
            );
            let margs = (if al_truthy(&(nth(4, expr))) { vec![vsc, head(la)] } else { vec![head(la), vsc] });
            let mp = xa_air_opt_loop_emit(tail(lb), "lv_mp", vty, "v.mul", margs, fx);
            let aargs = (if al_truthy(&(nth(5, expr))) { vec![head(lb), head(mp)] } else { vec![head(mp), head(lb)] });
            xa_air_opt_loop_emit(tail(mp), "lv_ad", vty, "v.add", aargs, fx)
        }
    } else {
        {
            let l0 = nth(2, expr);
            let l1 = nth(3, expr);
            let o0 = if al_eq(head(l0), sym("vec")) {
                xa_air_opt_loop_emit(
                    tail(off),
                    "lv_la",
                    vty,
                    "v.load",
                    vec![vec![sym("imm-type"), vty], nth(0, msrcs), head(off)],
                    fx
                )
            } else {
                cons(vsc, tail(off))
            };
            let s1 = (if al_eq(head(l0), sym("vec")) { nth(1, msrcs) } else { nth(0, msrcs) });
            let o1 = if al_eq(head(l1), sym("vec")) {
                xa_air_opt_loop_emit(
                    tail(o0),
                    "lv_lb",
                    vty,
                    "v.load",
                    vec![vec![sym("imm-type"), vty], s1, head(off)],
                    fx
                )
            } else {
                cons(vsc, tail(o0))
            };
            xa_air_opt_loop_emit(tail(o1), "lv_vr", vty, nth(1, expr), vec![head(o0), head(o1)], fx)
        }
    };
    let st_ins = xa_air_mk_inst(
        None,
        "v.store",
        vec![vec![sym("imm-type"), vty], mdst, head(off), head(res)],
        None,
        None,
        None
    );
    let ms1 = vec![cons(st_ins, tail(res)[0]), tail(res)[1], tail(res)[2]];
    let in_ = xa_air_opt_lv_step_iv(xv, iv, lanes, ms1, fx);
    let args1 = xa_air_opt_lv_set_nth(hvars, iv[0], head(in_), 0, None);
    xa_air_mk_blk(
        -1,
        vb_nm,
        None,
        xa_air_list_to_vec(reverse(tail(in_)[0])),
        xa_air_opt_loop_jump(vec![sym("blk-ref"), vh_nm, args1]),
        None
    )
}

/// True when every non-header successor of body blocks `bids` is either in `body` or a terminal `trap` block.
pub fn xa_air_opt_lv_closed_or_trap_p(bids: Val, h: Val, body: Val, blocks: Val, blkidx: Val) -> Val {
    if bids.is_none() {
        true
    } else if (head(bids) == h) {
        xa_air_opt_lv_closed_or_trap_p(tail(bids), h, body, blocks, blkidx)
    } else if al_truthy(&(xa_air_opt_lv_refs_in_or_trap_p(xa_air_opt_loop_blk_refs(al_vec_ref(blocks, head(bids))), body, blocks, blkidx))) {
        xa_air_opt_lv_closed_or_trap_p(tail(bids), h, body, blocks, blkidx)
    } else {
        None
    }
}

/// True when every block reference targets either a body block or a terminal `trap` block.
pub fn xa_air_opt_lv_refs_in_or_trap_p(refs: Val, body: Val, blocks: Val, blkidx: Val) -> Val {
    if refs.is_none() {
        true
    } else {
        let tid = blkidx.get(nth(1, head(refs)));
        if (numberp(tid) &&
            (body.contains_key(tid) || al_truthy(&(xa_air_opt_lv_trap_blk_p(tid, blocks))))) {
            xa_air_opt_lv_refs_in_or_trap_p(tail(refs), body, blocks, blkidx)
        } else {
            None
        }
    }
}

/// Attempts 128-bit SIMD auto-vectorization on one canonical unit-stride loop `lp`: returns `(new-fn . vhdr-name)` or nil.
pub fn xa_air_opt_lv_try_loop(fn_: Val, fx: Val, lp: Val, iv: Val) -> Val {
    let step = (if al_truthy(&(iv[2])) { 8 } else { 1 });
    let hblk = al_vec_ref(fx[0], lp[0]);
    let closed = xa_air_opt_loop_closed_p(lp[2], lp[0], lp[1], fx[0], fx[1]);
    let no_map = xa_air_opt_licm_tag_p(xa_air_fn_attrs(fn_), "acr-preempt");
    if (!(al_eq(iv[8], sym("add")) && (iv[5] == step) && al_truthy(&(xa_air_opt_lv_pure_blk_p(hblk))))) {
        None
    } else {
        let s1 = (if al_truthy(&(closed)) { xa_air_opt_lv_match_beq(lp, iv, fx) } else { None });
        if (!s1.is_none()) {
            xa_air_opt_lv_emit_beq(fn_, fx, lp, iv, s1)
        } else {
            let s2 = (if al_truthy(&(closed)) { xa_air_opt_lv_match_red_direct(lp, iv, fx) } else { None });
            if (!s2.is_none()) {
                xa_air_opt_lv_emit_i64_red(fn_, fx, lp, iv, s2)
            } else {
                let s3 = if (al_truthy(&(closed)) ||
                        al_truthy(&(xa_air_opt_lv_closed_or_trap_p(lp[2], lp[0], lp[1], fx[0], fx[1])))) {
                    xa_air_opt_lv_match_red_chk61(lp, iv, fx)
                } else {
                    None
                };
                if (!s3.is_none()) {
                    xa_air_opt_lv_emit_i64_red(fn_, fx, lp, iv, s3)
                } else {
                    let s4 = if (al_truthy(&(closed)) && (!al_truthy(&(no_map)))) {
                        xa_air_opt_lv_match_map(lp, iv, fx)
                    } else {
                        None
                    };
                    if (!s4.is_none()) {
                        xa_air_opt_lv_emit_map(fn_, fx, lp, iv, s4)
                    } else {
                        None
                    }
                }
            }
        }
    }
}

/// Tries vectorization on the headers `hdrs` (inner loops first): returns `(fn done real-p)` or nil.
pub fn xa_air_opt_lv_try_hdrs(hdrs: Val, fn_: Val, fx: Val, done: Val) -> Val {
    if hdrs.is_none() {
        None
    } else {
        let h = head(hdrs);
        let hn = xa_air_blk_name(al_vec_ref(fx[0], h));
        let key = concat("vec:", hn);
        let lp = (if done.contains_key(key) { None } else { xa_air_opt_loop_rec(h, fx) });
        let iv = (if lp.is_none() { None } else { xa_air_opt_loop_iv(lp, fx) });
        if done.contains_key(key) {
            xa_air_opt_lv_try_hdrs(tail(hdrs), fn_, fx, done)
        } else if iv.is_none() {
            xa_air_opt_lv_try_hdrs(tail(hdrs), fn_, fx, map_put(done, key, true))
        } else if al_eq(lp[4], sym("entry")) {
            vec![xa_air_opt_loop_canon_entry(fn_, fx), done, None]
        } else {
            let r = xa_air_opt_lv_try_loop(fn_, fx, lp, iv);
            if (r.is_none() || (!al_truthy(&(xa_air_opt_loop_fn_ok_p(head(r)))))) {
                xa_air_opt_lv_try_hdrs(tail(hdrs), fn_, fx, map_put(done, key, true))
            } else {
                let vh = tail(r);
                let d1 = map_put(map_put(map_put(map_put(done, key, true), concat("vec:", vh), true), concat("lsr:", vh), true), concat("unroll:", vh), true);
                vec![head(r), d1, true]
            }
        }
    }
}

/// Runs the 128-bit SIMD auto-vectorization phase until no candidate loop remains or budget `left` is spent:
/// returns `(fn done count)`.
pub fn xa_air_opt_loop_vec_phase(fn_: Val, done: Val, cnt: i64, left: i64) -> Val {
    let fx = if ((left <= 0) || (xa_air_fn_blocks(fn_).len() > 600)) {
        None
    } else {
        xa_air_opt_loop_fcx(fn_)
    };
    if fx.is_none() {
        vec![fn_, done, cnt]
    } else {
        let r = xa_air_opt_lv_try_hdrs(xa_air_opt_licm_headers(fx[4], fx[6], None), fn_, fx, done);
        if r.is_none() {
            vec![fn_, done, cnt]
        } else {
            xa_air_opt_loop_vec_phase(nth(0, r), nth(1, r), (if al_truthy(&(nth(2, r))) { al_wrap((cnt + 1)) } else { cnt }), al_wrap((left - 1)))
        }
    }
}

