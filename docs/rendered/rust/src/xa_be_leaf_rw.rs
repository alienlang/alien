// [Alien pure view (rust) | 220 fns, 0 structs | 0 effectful]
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

/// Block record of the replay state: `(name params insts term attrs)` with insts a list.
pub fn xa_be_leaf_rb_mk(name: Val, params: Val, insts: Val, term: Val, attrs: Val) -> Val {
    vec![name, params, insts, term, attrs]
}

pub fn xa_be_leaf_rb_name(b: Val) -> Val {
    nth(0, b)
}

pub fn xa_be_leaf_rb_params(b: Val) -> Val {
    nth(1, b)
}

pub fn xa_be_leaf_rb_insts(b: Val) -> Val {
    nth(2, b)
}

pub fn xa_be_leaf_rb_term(b: Val) -> Val {
    nth(3, b)
}

pub fn xa_be_leaf_rb_attrs(b: Val) -> Val {
    nth(3, tail(b))
}

/// Convert an instruction vector or list to a list.
pub fn xa_be_leaf_rw_insts_list(insts: Val, i: Val, n: Val, acc: Val) -> Val {
    if (i >= n) {
        reverse(acc)
    } else {
        xa_be_leaf_rw_insts_list(insts, al_wrap((i + 1)), n, cons(xa_air_v_inst_at(insts, i), acc))
    }
}

/// Collect the blocks of AIR function blocks into `(order . blkmap)`.
pub fn xa_be_leaf_rw_blks_of(blks: Val, b: Val, nb: Val, order: Val, m: Val) -> Val {
    if (b >= nb) {
        cons(reverse(order), m)
    } else {
        let blk = xa_air_v_blk_at(blks, b);
        let nm = xa_air_blk_name(blk);
        let is = xa_air_blk_insts(blk);
        xa_be_leaf_rw_blks_of(blks, al_wrap((b + 1)), nb, cons(nm, order), map_put(m, nm, xa_be_leaf_rb_mk(nm, xa_air_blk_params(blk), xa_be_leaf_rw_insts_list(is, 0, xa_air_v_ninsts(is), None), xa_air_blk_term(blk), xa_air_blk_attrs(blk))))
    }
}

/// Filter module read-only LUT map `ro` to only labels referenced by `h.const (imm-data ...)` in `blks`.
pub fn xa_be_leaf_rw_fn_ro_filter(blks: Val, i: Val, k: Val, ro: Val, acc: Val) -> Val {
    if (i >= xa_air_v_nblks(blks)) {
        acc
    } else {
        let is = xa_air_blk_insts(xa_air_v_blk_at(blks, i));
        if (k >= xa_air_v_ninsts(is)) {
            xa_be_leaf_rw_fn_ro_filter(blks, al_wrap((i + 1)), 0, ro, acc)
        } else {
            let ins = xa_air_v_inst_at(is, k);
            let a0 = (if (xa_be_leaf_rw_op(ins) == "h.const") { xa_be_leaf_rw_arg(ins, 0) } else { None });
            let nm = (if (pairp(a0) && al_eq(head(a0), sym("imm-data"))) { (nth(1, a0)).to_string() } else { None });
            xa_be_leaf_rw_fn_ro_filter(blks, i, al_wrap((k + 1)), ro, (if (al_truthy(&(nm)) && ro.contains_key(nm)) { map_put(acc, nm, ro.get(nm)) } else { acc }))
        }
    }
}

/// Initial replay state `ref := fn-pre` for C parameters cps (FFI descriptors), C return type cret, and optional
/// immutable module BigInt map `bigs` (`sym -> exact-int` outside 61-bit fixnum range). Maintains exact incremental
/// indexes (`defm`, `uc`, `useb`, `pc`, `preds`) across all block mutations so def/use/pred lookups stay O(1).
pub fn xa_be_leaf_rw_of_fn_ex(fn_: Val, cps: Val, cret: Val, bigs0: Val) -> Val {
    let brp = (pairp(bigs0) && al_eq(head(bigs0), sym("bigs-ro")));
    let bigs = (if al_truthy(&(brp)) { nth(1, bigs0) } else { bigs0 });
    let ro0 = (if al_truthy(&(brp)) { nth(2, bigs0) } else { None });
    let crc_ok = (if (al_truthy(&(brp)) && pairp(tail(tail(tail(bigs0))))) { nth(3, bigs0) } else { None });
    let f64s0 = if (al_truthy(&(brp)) && pairp(tail(tail(tail(bigs0)))) && pairp(tail(tail(tail(tail(bigs0)))))) {
        nth(4, bigs0)
    } else {
        None
    };
    let blks = xa_air_fn_blocks(fn_);
    let ro = if (mapp(ro0) && (ro0.len() > 0)) {
        xa_be_leaf_rw_fn_ro_filter(blks, 0, 0, ro0, HashMap::new())
    } else {
        None
    };
    let ro1 = (if (mapp(ro) && (ro.len() > 0)) { ro } else { None });
    let f64s = if (mapp(f64s0) && (f64s0.len() > 0)) {
        xa_be_leaf_rw_fn_ro_filter(blks, 0, 0, f64s0, HashMap::new())
    } else {
        None
    };
    let f64s1 = (if (mapp(f64s) && (f64s.len() > 0)) { f64s } else { None });
    let ob = xa_be_leaf_rw_blks_of(blks, 0, xa_air_v_nblks(blks), None, HashMap::new());
    let r0 = xa_be_leaf_iv_puts(
        HashMap::new(),
        vec![
            "name",
            xa_air_fn_name(fn_),
            "params",
            xa_air_fn_params(fn_),
            "rets",
            xa_air_fn_rets(fn_),
            "eff",
            xa_air_fn_effects(fn_),
            "caps",
            xa_air_fn_caps(fn_),
            "attrs",
            xa_air_fn_attrs(fn_),
            "order",
            head(ob),
            "blk",
            tail(ob),
            "tags",
            xa_be_leaf_rw_init_tags(xa_air_fn_params(fn_), cps, HashMap::new()),
            "rp",
            HashMap::new(),
            "nz",
            HashMap::new(),
            "bigs",
            (if mapp(bigs) { bigs } else { HashMap::new() }),
            "ro",
            ro1,
            "f64s",
            f64s1,
            "crc-ok",
            crc_ok,
            "has-alloca",
            None,
            "ro-err-blks",
            HashMap::new(),
            "defm",
            HashMap::new(),
            "uc",
            HashMap::new(),
            "useb",
            HashMap::new(),
            "pc",
            HashMap::new(),
            "preds",
            HashMap::new(),
            "tch",
            None,
            "tch-stale",
            None,
            "log",
            None,
            "an",
            None,
            "r6-an",
            None,
            "r6-tch",
            None,
            "dirty",
            true,
            "cps",
            cps,
            "cret",
            cret,
            "round",
            0,
            "fresh",
            0
        ]
    );
    xa_be_leaf_rw_idx_init(r0, head(ob))
}

/// Populate incremental def/use/pred indexes across initial block list ns in O(N).
pub fn xa_be_leaf_rw_idx_init(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        ref_
    } else {
        xa_be_leaf_rw_idx_init(xa_be_leaf_rw_idx_blk_delta(ref_, xa_be_leaf_rw_blk(ref_, head(ns)), 1), tail(ns))
    }
}

/// Incremental index helpers: update `uc`/`useb` for one var use, operand lists, instructions, `defm`, and `pc`/`preds`.
pub fn xa_be_leaf_rw_idx_uop(st: Val, bn: Val, nm: Val, d: Val) -> Val {
    let uc = head(st);
    let ub = tail(st);
    let c = al_wrap(((if uc.contains_key(nm) { uc.get(nm) } else { 0 }) + d));
    let uc1 = (if (c > 0) { map_put(uc, nm, c) } else { map_del(uc, nm) });
    let bm = (if ub.contains_key(nm) { ub.get(nm) } else { HashMap::new() });
    let bc = al_wrap(((if bm.contains_key(bn) { bm.get(bn) } else { 0 }) + d));
    let bm1 = (if (bc > 0) { map_put(bm, bn, bc) } else { map_del(bm, bn) });
    let ub1 = (if (bm1.len() > 0) { map_put(ub, nm, bm1) } else { map_del(ub, nm) });
    cons(uc1, ub1)
}

pub fn xa_be_leaf_rw_idx_ops(st: Val, bn: Val, os: Val, d: Val) -> Val {
    if os.is_none() {
        st
    } else if (!pairp(head(os))) {
        xa_be_leaf_rw_idx_ops(st, bn, tail(os), d)
    } else if (al_eq(head(head(os)), sym("var")) && stringp(nth(1, head(os)))) {
        xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_uop(st, bn, nth(1, head(os)), d), bn, tail(os), d)
    } else if al_eq(head(head(os)), sym("blk-ref")) {
        xa_be_leaf_rw_idx_ops(st, bn, xa_append_fast(nth(2, head(os)), tail(os)), d)
    } else if al_eq(head(head(os)), sym("sw-arm")) {
        xa_be_leaf_rw_idx_ops(st, bn, xa_append_fast(tail(tail(head(os))), tail(os)), d)
    } else {
        xa_be_leaf_rw_idx_ops(st, bn, tail(os), d)
    }
}

pub fn xa_be_leaf_rw_idx_insts_u(st: Val, bn: Val, is: Val, d: Val) -> Val {
    if is.is_none() {
        st
    } else {
        xa_be_leaf_rw_idx_insts_u(xa_be_leaf_rw_idx_ops(st, bn, xa_air_inst_args(head(is)), d), bn, tail(is), d)
    }
}

pub fn xa_be_leaf_rw_idx_defs_ps(dm: Val, bn: Val, ps: Val, add_p: Val) -> Val {
    if ps.is_none() {
        dm
    } else {
        let nm = head(head(ps));
        xa_be_leaf_rw_idx_defs_ps((if al_truthy(&(add_p)) { map_put(dm, nm, cons(bn, sym("param"))) } else { map_del(dm, nm) }), bn, tail(ps), add_p)
    }
}

pub fn xa_be_leaf_rw_idx_defs_ds(dm: Val, bn: Val, ins: Val, ds: Val, add_p: Val) -> Val {
    if ds.is_none() {
        dm
    } else {
        let nm = xa_air_v_dst_name(head(ds));
        xa_be_leaf_rw_idx_defs_ds((if al_truthy(&(add_p)) { map_put(dm, nm, cons(bn, ins)) } else { map_del(dm, nm) }), bn, ins, tail(ds), add_p)
    }
}

pub fn xa_be_leaf_rw_idx_defs_is(dm: Val, bn: Val, is: Val, add_p: Val) -> Val {
    if is.is_none() {
        dm
    } else {
        xa_be_leaf_rw_idx_defs_is(xa_be_leaf_rw_idx_defs_ds(dm, bn, head(is), xa_air_inst_dsts(head(is)), add_p), bn, tail(is), add_p)
    }
}

pub fn xa_be_leaf_rw_idx_edges(st: Val, bn: Val, rs: Val, d: Val) -> Val {
    if rs.is_none() {
        st
    } else {
        let pc = head(st);
        let pr = tail(st);
        let tgt = nth(1, head(rs));
        let c = al_wrap(((if pc.contains_key(tgt) { pc.get(tgt) } else { 0 }) + d));
        let pc1 = (if (c > 0) { map_put(pc, tgt, c) } else { map_del(pc, tgt) });
        let pm = (if pr.contains_key(tgt) { pr.get(tgt) } else { HashMap::new() });
        let ec = al_wrap(((if pm.contains_key(bn) { pm.get(bn) } else { 0 }) + d));
        let pm1 = (if (ec > 0) { map_put(pm, bn, ec) } else { map_del(pm, bn) });
        let pr1 = (if (pm1.len() > 0) { map_put(pr, tgt, pm1) } else { map_del(pr, tgt) });
        xa_be_leaf_rw_idx_edges(cons(pc1, pr1), bn, tail(rs), d)
    }
}

pub fn xa_be_leaf_rw_idx_blk_delta(ref_: Val, b: Val, d: Val) -> Val {
    let bn = xa_be_leaf_rb_name(b);
    let add_p = (d > 0);
    let dm1 = xa_be_leaf_rw_idx_defs_is(xa_be_leaf_rw_idx_defs_ps(ref_.get("defm"), bn, xa_be_leaf_rb_params(b), add_p), bn, xa_be_leaf_rb_insts(b), add_p);
    let u0 = cons(ref_.get("uc"), ref_.get("useb"));
    let u1 = xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_insts_u(u0, bn, xa_be_leaf_rb_insts(b), d), bn, xa_air_term_args(xa_be_leaf_rb_term(b)), d);
    let e1 = xa_be_leaf_rw_idx_edges(cons(ref_.get("pc"), ref_.get("preds")), bn, xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), d);
    xa_be_leaf_iv_puts(
        ref_,
        vec!["defm", dm1, "uc", head(u1), "useb", tail(u1), "pc", head(e1), "preds", tail(e1)]
    )
}

/// Initial representation tag of every parameter from its C type (Section 3.4); `raw-u64-mod`, `raw-bool`, and
/// `raw-f64` are only reached through an R11 transaction, so `u64`/`i64`/`int` start tagged and bool/f64 untagged.
pub fn xa_be_leaf_rw_init_tags(fps: Val, cps: Val, m: Val) -> Val {
    if (fps.is_none() || cps.is_none()) {
        m
    } else {
        let fty = xa_be_x64_param_fty(head(cps));
        xa_be_leaf_rw_init_tags(tail(fps), tail(cps), map_put(m, xa_air_v_param_name(head(fps)), (if ((fty == "i64") || (fty == "int")) { "tagged-61-signed" } else { (if (fty == "u64") { "tagged-60-unsigned" } else { (if (fty == "c-ptr") { "tagged-56-ptr" } else { (if (fty == "i32") { "raw-i32" } else { (if (fty == "u32") { "raw-u32" } else { (if (fty == "bool") { "val-bool-pending" } else { (if (fty == "f64") { "f64-pending" } else { "unsupported" }) }) }) }) }) }) })))
    }
}

/// Rebuild an AIR-L function from replay state ref (blocks numbered by position).
pub fn xa_be_leaf_rw_to_fn(ref_: Val) -> Val {
    let bl = xa_be_leaf_rw_mk_blks(ref_, ref_.get("order"), 0, None);
    let bv = xa_air_list_to_vec(bl);
    let f0 = xa_air_mk_fn(
        ref_.get("name"),
        ref_.get("params"),
        ref_.get("rets"),
        ref_.get("eff"),
        ref_.get("caps"),
        bv,
        None,
        None,
        None,
        ref_.get("attrs")
    );
    xa_air_opt_rebuild_fn(f0, bv)
}

pub fn xa_be_leaf_rw_mk_blks(ref_: Val, names: Val, i: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let b = xa_be_leaf_rw_blk(ref_, head(names));
        xa_be_leaf_rw_mk_blks(ref_, tail(names), al_wrap((i + 1)), cons(
            xa_air_mk_blk(
                i,
                xa_be_leaf_rb_name(b),
                xa_be_leaf_rb_params(b),
                xa_air_list_to_vec(xa_be_leaf_rb_insts(b)),
                xa_be_leaf_rb_term(b),
                xa_be_leaf_rb_attrs(b)
            ),
            acc
        ))
    }
}

/// Block record of name nm, or nil.
pub fn xa_be_leaf_rw_blk(ref_: Val, nm: Val) -> Val {
    let m = ref_.get("blk");
    if m.contains_key(nm) {
        m.get(nm)
    } else {
        None
    }
}

/// Replace (or add) block record b, incrementally updating `defm`/`uc`/`useb`/`pc`/`preds` on changed parts only.
pub fn xa_be_leaf_rw_put_blk(ref_: Val, b: Val) -> Val {
    let bn = xa_be_leaf_rb_name(b);
    let old = xa_be_leaf_rw_blk(ref_, bn);
    if old.is_none() {
        map_put(xa_be_leaf_rw_idx_blk_delta(ref_, b, 1), "blk", map_put(ref_.get("blk"), bn, b))
    } else {
        let p_chg = (!(al_eq(xa_be_leaf_rb_params(old), xa_be_leaf_rb_params(b))));
        let i_chg = (!(al_eq(xa_be_leaf_rb_insts(old), xa_be_leaf_rb_insts(b))));
        let t_chg = (!(al_eq(xa_be_leaf_rb_term(old), xa_be_leaf_rb_term(b))));
        let dm0 = ref_.get("defm");
        let dm1 = if al_truthy(&(p_chg)) {
            xa_be_leaf_rw_idx_defs_ps(dm0, bn, xa_be_leaf_rb_params(old), None)
        } else {
            dm0
        };
        let dm2 = if al_truthy(&(i_chg)) {
            xa_be_leaf_rw_idx_defs_is(dm1, bn, xa_be_leaf_rb_insts(old), None)
        } else {
            dm1
        };
        let dm3 = if al_truthy(&(p_chg)) {
            xa_be_leaf_rw_idx_defs_ps(dm2, bn, xa_be_leaf_rb_params(b), true)
        } else {
            dm2
        };
        let dm4 = if al_truthy(&(i_chg)) {
            xa_be_leaf_rw_idx_defs_is(dm3, bn, xa_be_leaf_rb_insts(b), true)
        } else {
            dm3
        };
        let u0 = cons(ref_.get("uc"), ref_.get("useb"));
        let u1 = if al_truthy(&(i_chg)) {
            xa_be_leaf_rw_idx_insts_u(xa_be_leaf_rw_idx_insts_u(u0, bn, xa_be_leaf_rb_insts(old), -1), bn, xa_be_leaf_rb_insts(b), 1)
        } else {
            u0
        };
        let u2 = if al_truthy(&(t_chg)) {
            xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_ops(u1, bn, xa_air_term_args(xa_be_leaf_rb_term(old)), -1), bn, xa_air_term_args(xa_be_leaf_rb_term(b)), 1)
        } else {
            u1
        };
        let e0 = cons(ref_.get("pc"), ref_.get("preds"));
        let e1 = if al_truthy(&(t_chg)) {
            xa_be_leaf_rw_idx_edges(xa_be_leaf_rw_idx_edges(e0, bn, xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(old)), -1), bn, xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), 1)
        } else {
            e0
        };
        xa_be_leaf_iv_puts(
            ref_,
            vec![
                "blk",
                map_put(ref_.get("blk"), bn, b),
                "defm",
                dm4,
                "uc",
                head(u2),
                "useb",
                tail(u2),
                "pc",
                head(e1),
                "preds",
                tail(e1)
            ]
        )
    }
}

/// Remove block record named bn and subtract its defs/uses/edges from incremental indexes (also pruning `ro-err-blks`).
pub fn xa_be_leaf_rw_del_blk(ref_: Val, bn: Val) -> Val {
    let old = xa_be_leaf_rw_blk(ref_, bn);
    if old.is_none() {
        ref_
    } else {
        let r1 = map_put(xa_be_leaf_rw_idx_blk_delta(ref_, old, -1), "blk", map_del(ref_.get("blk"), bn));
        let rb = r1.get("ro-err-blks");
        if (mapp(rb) && rb.contains_key(bn)) {
            map_put(r1, "ro-err-blks", map_del(rb, bn))
        } else {
            r1
        }
    }
}

/// Mark ref dirty (its cached analysis and `touched` map must be recomputed before the next interval/PRE proof).
pub fn xa_be_leaf_rw_dirty(ref_: Val) -> Val {
    xa_be_leaf_iv_puts(
        ref_,
        vec!["dirty", true, "an", None, "r6-an", None, "r6-tch", None, "tch", None, "tch-stale", None]
    )
}

/// Append a deletion/rewrite record to the accounting log.
pub fn xa_be_leaf_rw_log(ref_: Val, e: Val) -> Val {
    map_put(ref_, "log", cons(e, ref_.get("log")))
}

/// The analysis of the current ref (recomputed when dirty), or 'fail. Seeds come from the current tags.
pub fn xa_be_leaf_rw_an(ref_: Val) -> Val {
    if ((!al_truthy(&(ref_.get("dirty")))) && (!ref_.get("an").is_none())) {
        cons(ref_, ref_.get("an"))
    } else {
        let s0 = xa_be_leaf_rw_seeds(ref_, ref_.get("params"), HashMap::new());
        let ro = ref_.get("ro");
        let s1 = (if (mapp(ro) && (ro.len() > 0)) { map_put(s0, sym("xa-leaf-ro"), ro) } else { s0 });
        let an = xa_be_leaf_iv_analyze(xa_be_leaf_rw_to_fn(ref_), s1);
        cons(map_put(map_put(ref_, "an", an), "dirty", None), an)
    }
}

/// Analysis seeds of the function parameters from their current representation tags.
pub fn xa_be_leaf_rw_seeds(ref_: Val, ps: Val, m: Val) -> Val {
    if ps.is_none() {
        m
    } else {
        let pn = xa_air_v_param_name(head(ps));
        let tg = ref_.get("tags").get(pn);
        xa_be_leaf_rw_seeds(ref_, tail(ps), map_put(m, pn, xa_be_leaf_iv_seed(tg)))
    }
}

/// True when operand o is `(var nm)`.
pub fn xa_be_leaf_rw_var_p(o: Val, nm: Val) -> Val {
    (pairp(o) && (al_eq(head(o), sym("var")) && (nth(1, o) == nm)))
}

/// SSA name of `(var x)` operand o, else nil.
pub fn xa_be_leaf_rw_vname(o: Val) -> Val {
    if (pairp(o) && al_eq(head(o), sym("var")) && stringp(nth(1, o))) {
        nth(1, o)
    } else {
        None
    }
}

/// Count reads of nm inside operand list os (block-ref and switch-arm arguments included).
pub fn xa_be_leaf_rw_count_ops(os: Val, nm: Val, n: Val) -> Val {
    if os.is_none() {
        n
    } else if (!pairp(head(os))) {
        xa_be_leaf_rw_count_ops(tail(os), nm, n)
    } else if al_truthy(&(xa_be_leaf_rw_var_p(head(os), nm))) {
        xa_be_leaf_rw_count_ops(tail(os), nm, al_wrap((n + 1)))
    } else if al_eq(head(head(os)), sym("blk-ref")) {
        xa_be_leaf_rw_count_ops(xa_append_fast(nth(2, head(os)), tail(os)), nm, n)
    } else if al_eq(head(head(os)), sym("sw-arm")) {
        xa_be_leaf_rw_count_ops(xa_append_fast(tail(tail(head(os))), tail(os)), nm, n)
    } else {
        xa_be_leaf_rw_count_ops(tail(os), nm, n)
    }
}

/// Number of reads of SSA name nm anywhere in ref (O(1) via incremental `uc` index).
pub fn xa_be_leaf_rw_nuses(ref_: Val, nm: Val) -> Val {
    let uc = ref_.get("uc");
    if uc.contains_key(nm) {
        uc.get(nm)
    } else {
        0
    }
}

/// Use sites of nm: list of `(blkname kind inst)` with kind 'inst or 'term, scanning only blocks in `useb[nm]`.
pub fn xa_be_leaf_rw_sites(ref_: Val, nm: Val) -> Val {
    let ub = ref_.get("useb");
    let bm = (if ub.contains_key(nm) { ub.get(nm) } else { None });
    if bm.is_none() {
        None
    } else {
        xa_be_leaf_rw_sites_blks(ref_, map_keys(bm), nm, None)
    }
}

pub fn xa_be_leaf_rw_sites_blks(ref_: Val, names: Val, nm: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        let b = xa_be_leaf_rw_blk(ref_, head(names));
        let a1 = xa_be_leaf_rw_sites_insts(head(names), xa_be_leaf_rb_insts(b), nm, acc);
        let a2 = if (xa_be_leaf_rw_count_ops(xa_air_term_args(xa_be_leaf_rb_term(b)), nm, 0) > 0) {
            cons(vec![head(names), sym("term"), xa_be_leaf_rb_term(b)], a1)
        } else {
            a1
        };
        xa_be_leaf_rw_sites_blks(ref_, tail(names), nm, a2)
    }
}

pub fn xa_be_leaf_rw_sites_insts(bn: Val, is: Val, nm: Val, acc: Val) -> Val {
    if is.is_none() {
        acc
    } else if (xa_be_leaf_rw_count_ops(xa_air_inst_args(head(is)), nm, 0) > 0) {
        xa_be_leaf_rw_sites_insts(bn, tail(is), nm, cons(vec![bn, sym("inst"), head(is)], acc))
    } else {
        xa_be_leaf_rw_sites_insts(bn, tail(is), nm, acc)
    }
}

/// Defining `(blkname . inst)` of SSA name nm, `(blkname . 'param)` for a block parameter, or nil (O(1) via `defm`).
pub fn xa_be_leaf_rw_def(ref_: Val, nm: Val) -> Val {
    let dm = ref_.get("defm");
    if (al_truthy(&(nm)) && dm.contains_key(nm)) {
        dm.get(nm)
    } else {
        None
    }
}

/// Defining instruction of nm or nil.
pub fn xa_be_leaf_rw_dinst(ref_: Val, nm: Val) -> Val {
    let d = xa_be_leaf_rw_def(ref_, nm);
    if (pairp(d) && (!(al_eq(tail(d), sym("param"))))) {
        tail(d)
    } else {
        None
    }
}

/// Opcode string of instruction ins.
pub fn xa_be_leaf_rw_op(ins: Val) -> Val {
    xa_air_inst_op(ins).to_string()
}

/// First destination name of ins, or nil.
pub fn xa_be_leaf_rw_d0(ins: Val) -> Val {
    let ds = xa_air_inst_dsts(ins);
    if pairp(ds) {
        xa_air_v_dst_name(head(ds))
    } else {
        None
    }
}

/// First destination type string of ins, or "".
pub fn xa_be_leaf_rw_dty(ins: Val) -> Val {
    let ds = xa_air_inst_dsts(ins);
    if pairp(ds) {
        xa_air_v_param_type(head(ds)).to_string()
    } else {
        ""
    }
}

/// Substitute operand o for every read of nm inside operand list os.
pub fn xa_be_leaf_rw_subst_ops(os: Val, nm: Val, o: Val) -> Val {
    xa_be_leaf_rw_subst_ops_acc(os, nm, o, None)
}

pub fn xa_be_leaf_rw_subst_ops_acc(os: Val, nm: Val, o: Val, acc: Val) -> Val {
    if os.is_none() {
        reverse(acc)
    } else if (!pairp(head(os))) {
        xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(head(os), acc))
    } else if al_truthy(&(xa_be_leaf_rw_var_p(head(os), nm))) {
        xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(o, acc))
    } else if al_eq(head(head(os)), sym("blk-ref")) {
        xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(
            vec![sym("blk-ref"), nth(1, head(os)), xa_be_leaf_rw_subst_flat(nth(2, head(os)), nm, o, None)],
            acc
        ))
    } else if al_eq(head(head(os)), sym("sw-arm")) {
        xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(
            cons(sym("sw-arm"), cons(nth(1, head(os)), xa_be_leaf_rw_subst_ops(tail(tail(head(os))), nm, o))),
            acc
        ))
    } else {
        xa_be_leaf_rw_subst_ops_acc(tail(os), nm, o, cons(head(os), acc))
    }
}

/// Substitute o for `(var nm)` in a flat operand list (block-reference arguments).
pub fn xa_be_leaf_rw_subst_flat(os: Val, nm: Val, o: Val, acc: Val) -> Val {
    if os.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_be_leaf_rw_var_p(head(os), nm))) {
        xa_be_leaf_rw_subst_flat(tail(os), nm, o, cons(o, acc))
    } else {
        xa_be_leaf_rw_subst_flat(tail(os), nm, o, cons(head(os), acc))
    }
}

/// Instruction ins with its operands rewritten by `(xa-be-leaf-rw-subst-ops args nm o)` (the identical record when
/// it does not read nm, so instruction identity survives unrelated substitutions).
pub fn xa_be_leaf_rw_subst_inst(ins: Val, nm: Val, o: Val) -> Val {
    if (xa_be_leaf_rw_count_ops(xa_air_inst_args(ins), nm, 0) == 0) {
        ins
    } else {
        xa_be_leaf_rw_subst_inst1(ins, nm, o)
    }
}

pub fn xa_be_leaf_rw_subst_inst1(ins: Val, nm: Val, o: Val) -> Val {
    xa_air_mk_inst(
        xa_air_inst_dsts(ins),
        xa_air_inst_op(ins),
        xa_be_leaf_rw_subst_ops(xa_air_inst_args(ins), nm, o),
        xa_air_inst_facts(ins),
        xa_air_inst_src(ins),
        xa_air_inst_attrs(ins)
    )
}

/// Terminator tm with operands rewritten (identical when it does not read nm).
pub fn xa_be_leaf_rw_subst_term(tm: Val, nm: Val, o: Val) -> Val {
    if (xa_be_leaf_rw_count_ops(xa_air_term_args(tm), nm, 0) == 0) {
        tm
    } else {
        xa_be_leaf_rw_subst_term1(tm, nm, o)
    }
}

pub fn xa_be_leaf_rw_subst_term1(tm: Val, nm: Val, o: Val) -> Val {
    xa_air_mk_term(
        xa_air_term_op(tm),
        xa_be_leaf_rw_subst_ops(xa_air_term_args(tm), nm, o),
        xa_air_term_src(tm),
        xa_air_term_attrs(tm)
    )
}

/// Replace every read of nm in ref by operand o, visiting only blocks in `useb[nm]`.
pub fn xa_be_leaf_rw_subst(ref_: Val, nm: Val, o: Val) -> Val {
    let ub = ref_.get("useb");
    let bm = (if ub.contains_key(nm) { ub.get(nm) } else { None });
    if bm.is_none() {
        ref_
    } else {
        xa_be_leaf_rw_subst_blks(ref_, map_keys(bm), nm, o)
    }
}

pub fn xa_be_leaf_rw_subst_blks(ref_: Val, names: Val, nm: Val, o: Val) -> Val {
    if names.is_none() {
        ref_
    } else {
        let b = xa_be_leaf_rw_blk(ref_, head(names));
        xa_be_leaf_rw_subst_blks(xa_be_leaf_rw_put_blk(ref_, xa_be_leaf_rb_mk(xa_be_leaf_rb_name(b), xa_be_leaf_rb_params(b), xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(b), nm, o, None), xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(b), nm, o), xa_be_leaf_rb_attrs(b))), tail(names), nm, o)
    }
}

pub fn xa_be_leaf_rw_subst_is(is: Val, nm: Val, o: Val, acc: Val) -> Val {
    if is.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_rw_subst_is(tail(is), nm, o, cons(xa_be_leaf_rw_subst_inst(head(is), nm, o), acc))
    }
}

/// Delete the instruction defining nm (logged as `(rule blk dst op)`): O(1) index lookup/delta on `defm`/`uc`/`useb`,
/// plus O(I) instruction-list prefix scan and rebuild via `xa-be-leaf-rw-rm-inst` (up to O(I^2) for I dead defs in one block).
pub fn xa_be_leaf_rw_del_def(ref_: Val, nm: Val, rule: Val) -> Val {
    let d = xa_be_leaf_rw_def(ref_, nm);
    if (d.is_none() || al_eq(tail(d), sym("param"))) {
        ref_
    } else {
        let bn = head(d);
        let ins = tail(d);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let nb = xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_be_leaf_rw_rm_inst(xa_be_leaf_rb_insts(b), ins, None), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b));
        let dm1 = xa_be_leaf_rw_idx_defs_ds(ref_.get("defm"), bn, ins, xa_air_inst_dsts(ins), None);
        let u1 = xa_be_leaf_rw_idx_ops(cons(ref_.get("uc"), ref_.get("useb")), bn, xa_air_inst_args(ins), -1);
        xa_be_leaf_rw_log(xa_be_leaf_iv_puts(
            ref_,
            vec!["blk", map_put(ref_.get("blk"), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
        ), vec![rule, bn, nm, xa_be_leaf_rw_op(ins)])
    }
}

pub fn xa_be_leaf_rw_rm_inst(is: Val, ins: Val, acc: Val) -> Val {
    if is.is_none() {
        reverse(acc)
    } else if al_eq(head(is), ins) {
        xa_append_fast(reverse(acc), tail(is))
    } else {
        xa_be_leaf_rw_rm_inst(tail(is), ins, cons(head(is), acc))
    }
}

/// Replace instruction old (by identity) with new in ref, applying the index delta only when old was found in block bn.
pub fn xa_be_leaf_rw_repl_inst(ref_: Val, bn: Val, old: Val, new: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let nis = if al_truthy(&(b)) {
        xa_be_leaf_rw_repl_is(xa_be_leaf_rb_insts(b), old, new, None)
    } else {
        None
    };
    if nis.is_none() {
        ref_
    } else {
        let nb = xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), nis, xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b));
        let dm1 = xa_be_leaf_rw_idx_defs_ds(xa_be_leaf_rw_idx_defs_ds(ref_.get("defm"), bn, old, xa_air_inst_dsts(old), None), bn, new, xa_air_inst_dsts(new), true);
        let u1 = xa_be_leaf_rw_idx_ops(xa_be_leaf_rw_idx_ops(cons(ref_.get("uc"), ref_.get("useb")), bn, xa_air_inst_args(old), -1), bn, xa_air_inst_args(new), 1);
        xa_be_leaf_iv_puts(
            ref_,
            vec!["blk", map_put(ref_.get("blk"), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
        )
    }
}

pub fn xa_be_leaf_rw_repl_is(is: Val, old: Val, new: Val, acc: Val) -> Val {
    if is.is_none() {
        None
    } else if al_eq(head(is), old) {
        xa_append_fast(reverse(cons(new, acc)), tail(is))
    } else {
        xa_be_leaf_rw_repl_is(tail(is), old, new, cons(head(is), acc))
    }
}

/// Replace instruction old (by identity) with a list of instructions news in block bn of ref.
pub fn xa_be_leaf_rw_repl_inst_many(ref_: Val, bn: Val, old: Val, news: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let nb = xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_be_leaf_rw_repl_is_many(xa_be_leaf_rb_insts(b), old, news, None), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b));
    let dm1 = xa_be_leaf_rw_idx_defs_is(xa_be_leaf_rw_idx_defs_ds(ref_.get("defm"), bn, old, xa_air_inst_dsts(old), None), bn, news, true);
    let u1 = xa_be_leaf_rw_idx_insts_u(xa_be_leaf_rw_idx_ops(cons(ref_.get("uc"), ref_.get("useb")), bn, xa_air_inst_args(old), -1), bn, news, 1);
    xa_be_leaf_iv_puts(
        ref_,
        vec!["blk", map_put(ref_.get("blk"), bn, nb), "defm", dm1, "uc", head(u1), "useb", tail(u1)]
    )
}

pub fn xa_be_leaf_rw_repl_is_many(is: Val, old: Val, news: Val, acc: Val) -> Val {
    if is.is_none() {
        reverse(acc)
    } else if al_eq(head(is), old) {
        xa_rev_prepend(acc, xa_append_fast(news, tail(is)))
    } else {
        xa_be_leaf_rw_repl_is_many(tail(is), old, news, cons(head(is), acc))
    }
}

/// Replace the terminator of block bn.
pub fn xa_be_leaf_rw_set_term(ref_: Val, bn: Val, tm: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    xa_be_leaf_rw_put_blk(ref_, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_be_leaf_rb_insts(b), tm, xa_be_leaf_rb_attrs(b)))
}

/// Every reference `(pblk slot args)` to block nm from terminators of ref, in block order: avoids an `order` scan when
/// nm has 0 or 1 distinct predecessor via `preds[nm]` (scanned predecessor terminators and returned edges still cost
/// work), and scans `order` (O(V)) when nm has >= 2 distinct predecessor blocks to preserve block order.
pub fn xa_be_leaf_rw_refs_to(ref_: Val, nm: Val) -> Val {
    let pr = ref_.get("preds");
    let pm = (if pr.contains_key(nm) { pr.get(nm) } else { None });
    if pm.is_none() {
        None
    } else if (pm.len() == 1) {
        xa_be_leaf_rw_refs_to_blks(ref_, map_keys(pm), nm, None)
    } else {
        xa_be_leaf_rw_refs_to_in(ref_, ref_.get("order"), pm, nm, None)
    }
}

pub fn xa_be_leaf_rw_refs_to_blks(ref_: Val, names: Val, nm: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_rw_refs_to_blks(ref_, tail(names), nm, xa_be_leaf_rw_refs_match(head(names), xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(names)))), nm, acc))
    }
}

pub fn xa_be_leaf_rw_refs_to_in(ref_: Val, names: Val, pm: Val, nm: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else if pm.contains_key(head(names)) {
        xa_be_leaf_rw_refs_to_in(ref_, tail(names), pm, nm, xa_be_leaf_rw_refs_match(head(names), xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(names)))), nm, acc))
    } else {
        xa_be_leaf_rw_refs_to_in(ref_, tail(names), pm, nm, acc)
    }
}

pub fn xa_be_leaf_rw_refs_match(pb: Val, rs: Val, nm: Val, acc: Val) -> Val {
    if rs.is_none() {
        acc
    } else if (nth(1, head(rs)) == nm) {
        xa_be_leaf_rw_refs_match(pb, tail(rs), nm, cons(vec![pb, nth(0, head(rs)), nth(2, head(rs))], acc))
    } else {
        xa_be_leaf_rw_refs_match(pb, tail(rs), nm, acc)
    }
}

/// True when block attrs carry `cold`.
pub fn xa_be_leaf_rw_cold_p(b: Val) -> Val {
    xa_air_v_has_attr_p(xa_be_leaf_rb_attrs(b), "cold")
}

/// Terminator opcode string of block b.
pub fn xa_be_leaf_rw_top(b: Val) -> Val {
    xa_air_term_op(xa_be_leaf_rb_term(b)).to_string()
}

/// True when the cached interval analysis of ref (possibly older than ref) holds a type for name nm: such a name may
/// carry a stale interval there, so `xa-be-leaf-rw-fresh` never reuses it.
pub fn xa_be_leaf_rw_an_knows_p(ref_: Val, nm: Val) -> Val {
    let an = ref_.get("an");
    (
        mapp(an) &&
        (
            mapp(an.get("cfg")) &&
            (mapp(an.get("cfg").get("ty")) && an.get("cfg").get("ty").contains_key(nm))
        )
    )
}

/// Fresh SSA/block name derived from base that is unused in ref; returns `(name . ref)`.
pub fn xa_be_leaf_rw_fresh(ref_: Val, base: Val) -> Val {
    let k = ref_.get("fresh");
    let nm = concat(base, "__lf", k.to_string());
    if (al_truthy(&(xa_be_leaf_rw_blk(ref_, nm))) ||
        al_truthy(&(xa_be_leaf_rw_def(ref_, nm))) ||
        (xa_be_leaf_rw_nuses(ref_, nm) > 0) ||
        al_truthy(&(xa_be_leaf_rw_an_knows_p(ref_, nm)))) {
        xa_be_leaf_rw_fresh(map_put(ref_, "fresh", al_wrap((k + 1))), base)
    } else {
        cons(nm, map_put(ref_, "fresh", al_wrap((k + 1))))
    }
}

/// Retarget slot `slot` of the terminator of block pb to block name tgt (keeping its arguments).
pub fn xa_be_leaf_rw_retarget(ref_: Val, pb: Val, slot: Val, tgt: Val) -> Val {
    let tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, pb));
    let op = xa_air_term_op(tm).to_string();
    let ta = xa_air_term_args(tm);
    xa_be_leaf_rw_set_term(ref_, pb, xa_air_mk_term(
        xa_air_term_op(tm),
        (if (op == "jump") { vec![xa_be_leaf_rw_rename_bref(head(ta), tgt)] } else { (if (op == "br") { vec![
            head(ta),
            (if (slot == 1) { xa_be_leaf_rw_rename_bref(nth(1, ta), tgt) } else { nth(1, ta) }),
            (if (slot == 2) { xa_be_leaf_rw_rename_bref(nth(2, ta), tgt) } else { nth(2, ta) })
        ] } else { cons(head(ta), xa_be_leaf_rw_retarget_sw(tail(ta), 3, slot, tgt)) }) }),
        xa_air_term_src(tm),
        xa_air_term_attrs(tm)
    ))
}

pub fn xa_be_leaf_rw_rename_bref(r: Val, tgt: Val) -> Val {
    vec![sym("blk-ref"), tgt, nth(2, r)]
}

pub fn xa_be_leaf_rw_retarget_sw(os: Val, k: Val, slot: Val, tgt: Val) -> Val {
    xa_be_leaf_rw_retarget_sw_acc(os, k, slot, tgt, None)
}

pub fn xa_be_leaf_rw_retarget_sw_acc(os: Val, k: Val, slot: Val, tgt: Val, acc: Val) -> Val {
    if os.is_none() {
        reverse(acc)
    } else if (pairp(head(os)) && al_eq(head(head(os)), sym("blk-ref"))) {
        xa_be_leaf_rw_retarget_sw_acc(tail(os), al_wrap((k + 1)), slot, tgt, cons((if (k == slot) { xa_be_leaf_rw_rename_bref(head(os), tgt) } else { head(os) }), acc))
    } else if (pairp(head(os)) && al_eq(head(head(os)), sym("sw-arm"))) {
        xa_be_leaf_rw_retarget_sw_acc(tail(os), al_wrap((k + 1)), slot, tgt, cons(
            if (k == slot) {
                vec![sym("sw-arm"), nth(1, head(os)), xa_be_leaf_rw_rename_bref(nth(2, head(os)), tgt)]
            } else {
                head(os)
            },
            acc
        ))
    } else {
        xa_be_leaf_rw_retarget_sw_acc(tail(os), k, slot, tgt, cons(head(os), acc))
    }
}

/// Remove every block not reachable from entry in the current ref structurally (logged as `('prune blk)`).
pub fn xa_be_leaf_rw_prune(ref_: Val) -> Val {
    let seen = xa_be_leaf_rw_reach(ref_, vec![head(ref_.get("order"))], HashMap::new());
    let dead = xa_be_leaf_rw_unseen(ref_.get("order"), seen, None);
    xa_be_leaf_rw_rm_blks(ref_, dead)
}

pub fn xa_be_leaf_rw_reach(ref_: Val, wl: Val, seen: Val) -> Val {
    if wl.is_none() {
        seen
    } else if seen.contains_key(head(wl)) {
        xa_be_leaf_rw_reach(ref_, tail(wl), seen)
    } else {
        xa_be_leaf_rw_reach(ref_, xa_be_leaf_rw_ref_names(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(wl)))), tail(wl)), map_put(seen, head(wl), true))
    }
}

pub fn xa_be_leaf_rw_ref_names(rs: Val, acc: Val) -> Val {
    if rs.is_none() {
        acc
    } else {
        xa_be_leaf_rw_ref_names(tail(rs), cons(nth(1, head(rs)), acc))
    }
}

pub fn xa_be_leaf_rw_unseen(names: Val, seen: Val, acc: Val) -> Val {
    if names.is_none() {
        reverse(acc)
    } else if seen.contains_key(head(names)) {
        xa_be_leaf_rw_unseen(tail(names), seen, acc)
    } else {
        xa_be_leaf_rw_unseen(tail(names), seen, cons(head(names), acc))
    }
}

pub fn xa_be_leaf_rw_rm_blks(ref_: Val, dead: Val) -> Val {
    if dead.is_none() {
        ref_
    } else {
        let dm = xa_be_leaf_rw_set_add(HashMap::new(), dead);
        xa_be_leaf_rw_rm_blks_log(map_put(xa_be_leaf_rw_del_blks(ref_, dead), "order", xa_be_leaf_rw_unseen(ref_.get("order"), dm, None)), dead)
    }
}

pub fn xa_be_leaf_rw_del_blks(ref_: Val, dead: Val) -> Val {
    if dead.is_none() {
        ref_
    } else {
        xa_be_leaf_rw_del_blks(xa_be_leaf_rw_del_blk(ref_, head(dead)), tail(dead))
    }
}

pub fn xa_be_leaf_rw_rm_blks_log(ref_: Val, dead: Val) -> Val {
    if dead.is_none() {
        ref_
    } else {
        xa_be_leaf_rw_rm_blks_log(xa_be_leaf_rw_log(ref_, vec![sym("prune"), head(dead)]), tail(dead))
    }
}

pub fn xa_be_leaf_rw_list_rm(xs: Val, x: Val) -> Val {
    xa_be_leaf_rw_list_rm_acc(xs, x, None)
}

pub fn xa_be_leaf_rw_list_rm_acc(xs: Val, x: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (head(xs) == x) {
        xa_rev_prepend(acc, tail(xs))
    } else {
        xa_be_leaf_rw_list_rm_acc(tail(xs), x, cons(head(xs), acc))
    }
}

/// Positive whitelist PRE_OPS (Section 3.5); every other opcode is NON_PRE.
pub fn xa_be_leaf_rw_pre_op_p(op: Val) -> Val {
    xa_set_has(
        op,
        " h.refine l.val.bits l.fix.word l.add l.sub l.mul l.and l.or l.xor l.not l.neg l.shl l.shr l.sar l.rotr32 l.bswap l.clz l.ctz l.umulh l.mulh l.add.c l.sub.c l.add.ovf l.sub.ovf l.mul.ovf l.eq l.ne l.lt l.le l.gt l.ge l.ult l.ule l.ugt l.uge l.sext l.zext l.trunc l.select l.i64.to.ptr "
    )
}

/// True when instruction ins is in PRE_OPS: `h.const` only for an in-range `imm-i` (signed 61-bit) or `imm-nil`
/// (NEVER `imm-data`, an out-of-range BigInt, or an uncanonicalized `imm-t`).
pub fn xa_be_leaf_rw_pre_inst_p(ins: Val) -> Val {
    let op = xa_be_leaf_rw_op(ins);
    let a = xa_air_inst_args(ins);
    if (op == "h.const") {
        if pairp(a) {
            if pairp(head(a)) {
                al_or(
                    (if al_eq(head(head(a)), sym("imm-i")) { xa_be_leaf_iv_fix_p(nth(1, head(a))) } else { None }),
                    || al_eq(head(head(a)), sym("imm-nil"))
                )
            } else {
                None
            }
        } else {
            None
        }
    } else {
        xa_be_leaf_rw_pre_op_p(op)
    }
}

/// True when ins is a pure immutable module BigInt constant `(h.const (data sym))` with `sym` in `bigs`.
pub fn xa_be_leaf_rw_pre_big_p(ref_: Val, ins: Val) -> Val {
    let bigs = ref_.get("bigs");
    let a = xa_air_inst_args(ins);
    (
        mapp(bigs) &&
        (
            (bigs.len() > 0) &&
            (
                (xa_be_leaf_rw_op(ins) == "h.const") &&
                (
                    pairp(a) &&
                    (
                        pairp(head(a)) &&
                        (al_eq(head(head(a)), sym("imm-data")) && bigs.contains_key((nth(1, head(a))).to_string()))
                    )
                )
            )
        )
    )
}

/// True when ins is a pure immutable `.rodata` LUT constant `(h.const (data sym))` with `sym` in `ro`.
pub fn xa_be_leaf_rw_pre_ro_p(ref_: Val, ins: Val) -> Val {
    let ro = ref_.get("ro");
    if (!ro.is_none()) {
        if (xa_be_leaf_rw_op(ins) == "h.const") {
            {
                let a = xa_air_inst_args(ins);
                (
                    pairp(a) &&
                    (
                        pairp(head(a)) &&
                        (al_eq(head(head(a)), sym("imm-data")) && ro.contains_key((nth(1, head(a))).to_string()))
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

/// True when ins is a strict-PRE replayable private-stack (`l.alloca`) integer memory op with statically constant
/// offset (`l.alloca`, base+disp `l.load`/`l.store`, or constant-index `l.loadx`/`l.storex`), matching MIR's
/// independent `xa-be-leaf-pre-prov-mem-p` (zero caller memory, zero FP ops/flags, zero dynamic index).
pub fn xa_be_leaf_rw_pre_mem_p(ref_: Val, an: Val, bn: Val, ins: Val) -> Val {
    if al_eq(an, sym("fail")) {
        None
    } else {
        let op = xa_be_leaf_rw_op(ins);
        let a0 = xa_be_leaf_rw_arg(ins, 0);
        let ity = if pairp(a0) {
            if al_eq(head(a0), sym("imm-type")) {
                {
                    let ty = (nth(1, a0)).to_string();
                    ((ty == "i8") || ((ty == "i16") || ((ty == "i32") || (ty == "i64"))))
                }
            } else {
                None
            }
        } else {
            None
        };
        if (op == "l.alloca") {
            if al_truthy(&(ref_.get("has-alloca"))) {
                (
                    (xa_be_leaf_rw_dty(ins) == "ptr") &&
                    (
                        pairp(a0) &&
                        (
                            al_eq(head(a0), sym("imm-i")) &&
                            (numberp(nth(1, a0)) && ((!(f64p(nth(1, a0)))) && ((nth(1, a0) >= 1) && (nth(1, a0) <= 2048))))
                        )
                    )
                )
            } else {
                None
            }
        } else if ((op == "l.load") || (op == "l.store")) {
            if al_truthy(&(ref_.get("has-alloca"))) {
                (if al_truthy(&(ity)) { xa_be_leaf_ub_alloca_mem_ok_p(ref_, an, bn, ins) } else { None })
            } else {
                None
            }
        } else if ((op == "l.loadx") || (op == "l.storex")) {
            if al_truthy(&(ref_.get("has-alloca"))) {
                if al_truthy(&(ity)) {
                    if al_truthy(&({
                            let idx = xa_be_leaf_rw_arg(ins, 2);
                            (pairp(idx) && al_eq(head(idx), sym("imm-i")))
                        })) {
                        xa_be_leaf_ub_alloca_mem_ok_p(ref_, an, bn, ins)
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

/// True when ins is a read-only integer load (`i8`/`i16`/`i32`/`i64`, never FP, never stores) from `ptr-raw`,
/// bounds-proven `.rodata`, or bounds-proven `l.alloca`: replayable strictly ahead of per-site `R8e` cold-error
/// bailouts (never ahead of strict `R6`/`R8`/`R9g` bailouts).
pub fn xa_be_leaf_rw_ro_load_p(ref_: Val, an: Val, bn: Val, ins: Val) -> Val {
    let op = xa_be_leaf_rw_op(ins);
    let a0 = xa_be_leaf_rw_arg(ins, 0);
    if ((op == "l.load") || (op == "l.loadx")) {
        if pairp(a0) {
            if al_eq(head(a0), sym("imm-type")) {
                if al_truthy(&({
                        let ty = (nth(1, a0)).to_string();
                        ((ty == "i8") || ((ty == "i16") || ((ty == "i32") || (ty == "i64"))))
                    })) {
                    al_or(
                        xa_be_leaf_ub_ptr_p(ref_, xa_be_leaf_rw_arg(ins, 1)),
                        || al_or(
                            if (!(al_eq(an, sym("fail")))) {
                                if (!ref_.get("ro").is_none()) {
                                    xa_be_leaf_ub_ro_val_p(ref_, an, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1)))
                                } else {
                                    None
                                }
                            } else {
                                None
                            },
                            || if (!(al_eq(an, sym("fail")))) {
                                if al_truthy(&(ref_.get("has-alloca"))) {
                                    xa_be_leaf_ub_alloca_mem_ok_p(ref_, an, bn, ins)
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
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
    }
}

/// True when block b contains a NON_PRE instruction under `ref` (divisions are NON_PRE here; read-only module
/// BigInt and `.rodata` LUT constants are side-effect-free in PRE).
pub fn xa_be_leaf_rw_nonpre_blk_ref_p(ref_: Val, b: Val) -> Val {
    xa_be_leaf_rw_any_nonpre_ref_p(ref_, xa_be_leaf_rb_insts(b))
}

pub fn xa_be_leaf_rw_any_nonpre_ref_p(ref_: Val, is: Val) -> Val {
    if is.is_none() {
        None
    } else if (al_truthy(&(xa_be_leaf_rw_pre_inst_p(head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_big_p(ref_, head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_ro_p(ref_, head(is))))) {
        xa_be_leaf_rw_any_nonpre_ref_p(ref_, tail(is))
    } else {
        true
    }
}

/// True when block bn contains a NON_PRE instruction under analysis an: a 64-bit integer division (`l.sdiv`/`l.srem`/
/// `l.udiv`/`l.urem`) is replayable in PRE ONLY when it already has a re-derived W1/W2 nonzero divisor witness
/// (every idiv is either guarded or has a proven non-INT64_MIN dividend, and the MIR re-verifies every division `#DE`-free);
/// proven private `l.alloca` and immutable `.rodata` LUT accesses are also replayable in PRE.
pub fn xa_be_leaf_rw_nonpre_blk_at_p(ref_: Val, an: Val, bn: Val, b: Val) -> Val {
    xa_be_leaf_rw_any_nonpre_at_p(ref_, an, bn, xa_be_leaf_rb_insts(b))
}

pub fn xa_be_leaf_rw_any_nonpre_at_p(ref_: Val, an: Val, bn: Val, is: Val) -> Val {
    if is.is_none() {
        None
    } else if (al_truthy(&(xa_be_leaf_rw_pre_inst_p(head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_big_p(ref_, head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_ro_p(ref_, head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_mem_p(ref_, an, bn, head(is))))) {
        xa_be_leaf_rw_any_nonpre_at_p(ref_, an, bn, tail(is))
    } else if ((!(al_eq(an, sym("fail")))) && (!((xa_be_leaf_rw_div_wit(ref_, an, bn, head(is))).is_none()))) {
        xa_be_leaf_rw_any_nonpre_at_p(ref_, an, bn, tail(is))
    } else {
        true
    }
}

/// Indexed variant of `nonpre-blk-at-p` (`wr-p = t` also permits read-only integer foreign loads for `R8e`).
pub fn xa_be_leaf_rw_any_nonpre_wm_p(ref_: Val, an: Val, wm: Val, wr_p: Val, bn: Val, is: Val) -> Val {
    if is.is_none() {
        None
    } else if (al_truthy(&(xa_be_leaf_rw_pre_inst_p(head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_big_p(ref_, head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_ro_p(ref_, head(is)))) ||
        al_truthy(&(xa_be_leaf_rw_pre_mem_p(ref_, an, bn, head(is)))) ||
        (al_truthy(&(wr_p)) && al_truthy(&(xa_be_leaf_rw_ro_load_p(ref_, an, bn, head(is)))))) {
        xa_be_leaf_rw_any_nonpre_wm_p(ref_, an, wm, wr_p, bn, tail(is))
    } else if ((!(al_eq(an, sym("fail")))) &&
        (!((xa_be_leaf_rw_div_wit_wm(ref_, an, wm, bn, head(is))).is_none()))) {
        xa_be_leaf_rw_any_nonpre_wm_p(ref_, an, wm, wr_p, bn, tail(is))
    } else {
        true
    }
}

/// True when any instruction of ref is a 64-bit integer division (`l.sdiv`/`l.srem`/`l.udiv`/`l.urem`).
pub fn xa_be_leaf_rw_has_div_p(ref_: Val) -> Val {
    xa_be_leaf_rw_has_div_ns(ref_, ref_.get("order"))
}

pub fn xa_be_leaf_rw_has_div_ns(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if al_truthy(&(xa_be_leaf_rw_has_div_is(xa_be_leaf_rb_insts(xa_be_leaf_rw_blk(ref_, head(ns)))))) {
        true
    } else {
        xa_be_leaf_rw_has_div_ns(ref_, tail(ns))
    }
}

pub fn xa_be_leaf_rw_has_div_is(is: Val) -> Val {
    if is.is_none() {
        None
    } else if al_truthy(&({
        let o = xa_be_leaf_rw_op(head(is));
        ((o == "l.sdiv") || ((o == "l.srem") || ((o == "l.udiv") || (o == "l.urem"))))
    })) {
        true
    } else {
        xa_be_leaf_rw_has_div_is(tail(is))
    }
}

/// Incremental use-count map `ssa-name -> count` across all instructions and terminators of ref (O(1) lookup).
pub fn xa_be_leaf_rw_use_counts(ref_: Val) -> Val {
    ref_.get("uc")
}

/// Incremental incoming CFG reference count map `blk-name -> count` across all terminators of ref (O(1) lookup).
pub fn xa_be_leaf_rw_pred_counts(ref_: Val) -> Val {
    ref_.get("pc")
}

/// Conservative cached `touched-effect` map `(ref1 . tm)` (`wr-p = nil`: strict Theorem-2 PRE; `wr-p = t`: read-only
/// `wr-touched` for `R8e` terminal cold-error outlining, permitting read-only integer foreign loads).
pub fn xa_be_leaf_rw_touched_core(ref_: Val, wr_p: Val) -> Val {
    if ((!al_truthy(&(wr_p))) && (!ref_.get("tch").is_none())) {
        cons(ref_, ref_.get("tch"))
    } else {
        let div_p = xa_be_leaf_rw_has_div_p(ref_);
        let need_an = if al_truthy(&(div_p)) {
            div_p
        } else {
            al_or(ref_.get("has-alloca"), || (!ref_.get("ro").is_none()))
        };
        let ra = (if al_truthy(&(need_an)) { xa_be_leaf_rw_an(ref_) } else { cons(ref_, None) });
        let ref1 = head(ra);
        let an = tail(ra);
        let wm = if (al_truthy(&(div_p)) && (!(al_eq(an, sym("fail"))))) {
            xa_be_leaf_rw_w2_index(ref1, an)
        } else {
            None
        };
        let seed = xa_be_leaf_rw_touched_seed(ref1, an, wm, wr_p, ref1.get("order"), HashMap::new(), None);
        let tm = xa_be_leaf_rw_touched_bfs(ref1, tail(seed), head(seed));
        cons(
            (if al_truthy(&(wr_p)) { ref1 } else { map_put(map_put(ref1, "tch", tm), "tch-stale", None) }),
            tm
        )
    }
}

pub fn xa_be_leaf_rw_touched_res(ref_: Val) -> Val {
    xa_be_leaf_rw_touched_core(ref_, None)
}

pub fn xa_be_leaf_rw_touched(ref_: Val) -> Val {
    tail(xa_be_leaf_rw_touched_core(ref_, None))
}

pub fn xa_be_leaf_rw_touched_seed(ref_: Val, an: Val, wm: Val, wr_p: Val, ns: Val, tm: Val, wl: Val) -> Val {
    if ns.is_none() {
        cons(tm, wl)
    } else {
        let bn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        let np = (if al_truthy(&(wr_p)) { xa_be_leaf_rw_any_nonpre_wm_p(ref_, an, wm, true, bn, xa_be_leaf_rb_insts(b)) } else { (if an.is_none() { xa_be_leaf_rw_nonpre_blk_ref_p(ref_, b) } else { xa_be_leaf_rw_any_nonpre_wm_p(ref_, an, wm, None, bn, xa_be_leaf_rb_insts(b)) }) });
        if al_truthy(&(np)) {
            let st = xa_be_leaf_rw_push_succs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), tm, wl);
            xa_be_leaf_rw_touched_seed(ref_, an, wm, wr_p, tail(ns), head(st), tail(st))
        } else {
            xa_be_leaf_rw_touched_seed(ref_, an, wm, wr_p, tail(ns), tm, wl)
        }
    }
}

pub fn xa_be_leaf_rw_touched_bfs(ref_: Val, wl: Val, tm: Val) -> Val {
    if wl.is_none() {
        tm
    } else {
        let b = xa_be_leaf_rw_blk(ref_, head(wl));
        let st = if al_truthy(&(b)) {
            xa_be_leaf_rw_push_succs(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)), tm, tail(wl))
        } else {
            cons(tm, tail(wl))
        };
        xa_be_leaf_rw_touched_bfs(ref_, tail(st), head(st))
    }
}

pub fn xa_be_leaf_rw_push_succs(rs: Val, tm: Val, wl: Val) -> Val {
    if rs.is_none() {
        cons(tm, wl)
    } else {
        let t0 = nth(1, head(rs));
        if tm.contains_key(t0) {
            xa_be_leaf_rw_push_succs(tail(rs), tm, wl)
        } else {
            xa_be_leaf_rw_push_succs(tail(rs), map_put(tm, t0, true), cons(t0, wl))
        }
    }
}

/// True when a `(trap "leaf_bail")` terminator tm is in its canonical form (kind operand only, no extra operands).
pub fn xa_be_leaf_rw_bail_term_p(tm: Val) -> Val {
    (
        (xa_air_term_op(tm).to_string() == "trap") &&
        (
            (xa_air_v_trap_kind_norm(head(xa_air_term_args(tm))) == "leaf_bail") &&
            tail(xa_air_term_args(tm)).is_none()
        )
    )
}

/// The canonical bailout terminator.
pub fn xa_be_leaf_rw_bail_term() -> Val {
    xa_air_mk_term("trap", vec![vec![sym("imm-str"), "leaf_bail"]], None, None)
}

/// Rename every destination and block parameter of block b with suffix sfx, returning the renamed block.
pub fn xa_be_leaf_rw_rename_blk(b: Val, sfx: Val) -> Val {
    let names = xa_append_fast(
        xa_be_x64_leaf_names(xa_be_leaf_rb_params(b), None),
        xa_be_leaf_rw_blk_dsts(xa_be_leaf_rb_insts(b), None)
    );
    let b1 = xa_be_leaf_rb_mk(concat(xa_be_leaf_rb_name(b), sfx), xa_be_leaf_rw_rename_ps(xa_be_leaf_rb_params(b), sfx), xa_be_leaf_rw_rename_is(xa_be_leaf_rb_insts(b), sfx), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b));
    xa_be_leaf_rw_rename_uses(b1, names, sfx)
}

pub fn xa_be_leaf_rw_blk_dsts(is: Val, acc: Val) -> Val {
    if is.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_rw_blk_dsts(tail(is), xa_rev_prepend(xa_be_x64_leaf_names(xa_air_inst_dsts(head(is)), None), acc))
    }
}

pub fn xa_be_leaf_rw_rename_ps(ps: Val, sfx: Val) -> Val {
    xa_be_leaf_rw_rename_ps_acc(ps, sfx, None)
}

pub fn xa_be_leaf_rw_rename_ps_acc(ps: Val, sfx: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_rw_rename_ps_acc(tail(ps), sfx, cons(cons(concat(head(head(ps)), sfx), tail(head(ps))), acc))
    }
}

pub fn xa_be_leaf_rw_rename_is(is: Val, sfx: Val) -> Val {
    xa_be_leaf_rw_rename_is_acc(is, sfx, None)
}

pub fn xa_be_leaf_rw_rename_is_acc(is: Val, sfx: Val, acc: Val) -> Val {
    if is.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_rw_rename_is_acc(tail(is), sfx, cons(
            xa_air_mk_inst(
                xa_be_leaf_rw_rename_ps(xa_air_inst_dsts(head(is)), sfx),
                xa_air_inst_op(head(is)),
                xa_air_inst_args(head(is)),
                xa_air_inst_facts(head(is)),
                xa_air_inst_src(head(is)),
                xa_air_inst_attrs(head(is))
            ),
            acc
        ))
    }
}

pub fn xa_be_leaf_rw_rename_uses(b: Val, names: Val, sfx: Val) -> Val {
    if names.is_none() {
        b
    } else {
        let o = vec![sym("var"), concat(head(names), sfx)];
        xa_be_leaf_rw_rename_uses(xa_be_leaf_rb_mk(xa_be_leaf_rb_name(b), xa_be_leaf_rb_params(b), xa_be_leaf_rw_subst_is(xa_be_leaf_rb_insts(b), head(names), o, None), xa_be_leaf_rw_subst_term(xa_be_leaf_rb_term(b), head(names), o), xa_be_leaf_rb_attrs(b)), tail(names), sfx)
    }
}

/// True when SSA name nm is never read outside block bn (O(1) via incremental `useb` index: dead when absent from
/// `useb`, or strictly local when `useb[nm]` has exactly one entry, `bn`).
pub fn xa_be_leaf_rw_local_name_p(ub: Val, bn: Val, nm: Val) -> Val {
    let bm = (if ub.contains_key(nm) { ub.get(nm) } else { None });
    (bm.is_none() || ((bm.len() == 1) && bm.contains_key(bn)))
}

pub fn xa_be_leaf_rw_local_names_p(ref_: Val, bn: Val, names: Val) -> Val {
    xa_be_leaf_rw_local_names_ub(ref_.get("useb"), bn, names)
}

pub fn xa_be_leaf_rw_local_names_ub(ub: Val, bn: Val, names: Val) -> Val {
    if names.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_rw_local_name_p(ub, bn, head(names)))) {
        xa_be_leaf_rw_local_names_ub(ub, bn, tail(names))
    } else {
        None
    }
}

/// True when no value defined in block b (parameter or destination) is read outside b (O(D) via O(1) `useb` lookups,
/// zero intermediate list allocation, and early exit on the first escaping def).
pub fn xa_be_leaf_rw_local_defs_p(ref_: Val, b: Val) -> Val {
    let ub = ref_.get("useb");
    let bn = xa_be_leaf_rb_name(b);
    if al_truthy(&(xa_be_leaf_rw_local_ps_p(ub, bn, xa_be_leaf_rb_params(b)))) {
        xa_be_leaf_rw_local_is_p(ub, bn, xa_be_leaf_rb_insts(b))
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_local_ps_p(ub: Val, bn: Val, ps: Val) -> Val {
    if ps.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_rw_local_name_p(ub, bn, xa_air_v_param_name(head(ps))))) {
        xa_be_leaf_rw_local_ps_p(ub, bn, tail(ps))
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_local_ds_p(ub: Val, bn: Val, ds: Val) -> Val {
    if ds.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_rw_local_name_p(ub, bn, xa_air_v_dst_name(head(ds))))) {
        xa_be_leaf_rw_local_ds_p(ub, bn, tail(ds))
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_local_is_p(ub: Val, bn: Val, is: Val) -> Val {
    if is.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_rw_local_ds_p(ub, bn, xa_air_inst_dsts(head(is))))) {
        xa_be_leaf_rw_local_is_p(ub, bn, tail(is))
    } else {
        None
    }
}

/// (R0) Split a shared `("cold")` block bn with multiple incoming references into one private copy per reference,
/// each repeating the original body exactly (SSA names suffixed `__e<k>`), placed at bn's position.
pub fn xa_be_leaf_rw_r0(ref_: Val, bn: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let rs = (if al_truthy(&(b)) { xa_be_leaf_rw_refs_to(ref_, bn) } else { None });
    if (b.is_none() ||
        (!al_truthy(&(xa_be_leaf_rw_cold_p(b)))) ||
        (xa_list_len(rs) < 2) ||
        (bn == head(ref_.get("order"))) ||
        (!(al_truthy(&(xa_be_leaf_rw_local_defs_p(ref_, b)))))) {
        sym("fail")
    } else {
        xa_be_leaf_rw_r0_copies(ref_, b, rs, 0, None)
    }
}

pub fn xa_be_leaf_rw_r0_copies(ref_: Val, b: Val, rs: Val, k: Val, names: Val) -> Val {
    if rs.is_none() {
        let ord = xa_be_leaf_rw_splice(ref_.get("order"), xa_be_leaf_rb_name(b), reverse(names));
        xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(map_put(xa_be_leaf_rw_del_blk(ref_, xa_be_leaf_rb_name(b)), "order", ord), vec![sym("r0"), xa_be_leaf_rb_name(b), reverse(names)]))
    } else {
        let sfx = concat("__e", k.to_string());
        let c = xa_be_leaf_rw_rename_blk(b, sfx);
        if al_truthy(&(xa_be_leaf_rw_blk(ref_, xa_be_leaf_rb_name(c)))) {
            sym("fail")
        } else {
            xa_be_leaf_rw_r0_copies(xa_be_leaf_rw_retarget(xa_be_leaf_rw_put_blk(ref_, c), nth(0, head(rs)), nth(1, head(rs)), xa_be_leaf_rb_name(c)), b, tail(rs), al_wrap((k + 1)), cons(xa_be_leaf_rb_name(c), names))
        }
    }
}

pub fn xa_be_leaf_rw_splice(order: Val, bn: Val, names: Val) -> Val {
    xa_be_leaf_rw_splice_acc(order, bn, names, None)
}

pub fn xa_be_leaf_rw_splice_acc(order: Val, bn: Val, names: Val, acc: Val) -> Val {
    if order.is_none() {
        reverse(acc)
    } else if (head(order) == bn) {
        xa_rev_prepend(acc, xa_append_fast(names, tail(order)))
    } else {
        xa_be_leaf_rw_splice_acc(tail(order), bn, names, cons(head(order), acc))
    }
}

/// (R1) Fold the `br` of block bn to a `jump` on a b1 proved constant in the post-fixpoint of the CURRENT ref (or by a
/// dominating loop-versioning non-overflow sum bound for `p + i > 0`), then prune unreachable blocks via a CFG walk.
/// Keeps cached `an` valid within the current round (dead edges pruned) and clears cached `tch` so subsequent R8 sees
/// newly-untouched blocks immediately.
pub fn xa_be_leaf_rw_r1(ref_: Val, bn: Val) -> Val {
    let ra = xa_be_leaf_rw_an(ref_);
    let ref1 = head(ra);
    let an = tail(ra);
    let b = xa_be_leaf_rw_blk(ref1, bn);
    let bi = (if (al_eq(an, sym("fail")) || b.is_none()) { None } else { xa_be_leaf_iv_bidx(an, bn) });
    let d0 = if (al_truthy(&(bi)) && (xa_be_leaf_rw_top(b) == "br")) {
        xa_be_leaf_iv_decision(an, bi)
    } else {
        None
    };
    let d = if (d0.is_none() &&
            al_truthy(&(bi)) &&
            (xa_be_leaf_rw_top(b) == "br") &&
            al_truthy(&(xa_be_leaf_rw_r1_dom_sum_p(ref1, an, bi, bn, b)))) {
        sym("true")
    } else {
        d0
    };
    if d.is_none() {
        sym("fail")
    } else {
        let ta = xa_air_term_args(xa_be_leaf_rb_term(b));
        let keep = (if al_eq(d, sym("true")) { nth(1, ta) } else { nth(2, ta) });
        let tm = xa_air_mk_term(
            "jump",
            vec![keep],
            xa_air_term_src(xa_be_leaf_rb_term(b)),
            xa_air_term_attrs(xa_be_leaf_rb_term(b))
        );
        xa_be_leaf_iv_puts(
            xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_set_term(ref1, bn, tm), vec![sym("r1"), bn, d])),
            vec!["tch", None, "tch-stale", None]
        )
    }
}

/// (R1b) Constant-BigInt comparison collapse at block hn: checks structural `H -> (F, C)` + `bigs` match FIRST
/// before computing/reading the post-fixpoint `an` to prove `Z(x) == true`.
pub fn xa_be_leaf_rw_r1b(ref_: Val, hn: Val) -> Val {
    let bigs = ref_.get("bigs");
    let m = (if (mapp(bigs) && (bigs.len() > 0)) { xa_be_leaf_rw_r1b_match(ref_, bigs, hn) } else { None });
    if m.is_none() {
        sym("fail")
    } else {
        let ra = xa_be_leaf_rw_an(ref_);
        let ref1 = head(ra);
        let an = tail(ra);
        let xn = nth(3, m);
        if (al_eq(an, sym("fail")) ||
            (!(al_truthy(&(xa_be_leaf_iv_z(xa_be_leaf_rw_av(an, hn, vec![sym("var"), xn]))))))) {
            sym("fail")
        } else {
            let keep = nth(0, m);
            let sw = nth(1, m);
            let sym_2 = nth(2, m);
            let r1 = xa_be_leaf_rw_set_term(ref1, hn, xa_air_mk_term("jump", vec![keep], None, None));
            let r2 = xa_be_leaf_rw_prune(r1);
            let r3 = xa_be_leaf_rw_sweep(r2, sw);
            xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, vec![sym("r1b"), hn, sym_2]))
        }
    }
}

/// True when every instruction in list is is pure.
pub fn xa_be_leaf_rw_all_pure_p(is: Val) -> Val {
    if is.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_rw_pure_p(head(is)))) {
        xa_be_leaf_rw_all_pure_p(tail(is))
    } else {
        None
    }
}

/// Exact boolean result of comparing any 61-bit fixnum `x in [-2^60, 2^60 - 1]` against exact BigInt B outside that range.
pub fn xa_be_leaf_rw_big_cmp_eval(rtsym: Val, bval: Val, swapped: Val) -> Val {
    let bpos = (bval > 1152921504606846975);
    if (rtsym == "rt_b_num_eq") {
        None
    } else if ((rtsym == "rt_b_lt") || (rtsym == "rt_b_le")) {
        if al_truthy(&(swapped)) {
            (!al_truthy(&(bpos)))
        } else {
            bpos
        }
    } else if ((rtsym == "rt_b_gt") || (rtsym == "rt_b_ge")) {
        if al_truthy(&(swapped)) {
            bpos
        } else {
            (!al_truthy(&(bpos)))
        }
    } else {
        None
    }
}

/// Structural match of the R1b constant-BigInt comparison diamond headed by hn: `(keep-bref sweep-names sym xname)` or nil.
pub fn xa_be_leaf_rw_r1b_match(ref_: Val, bigs: Val, hn: Val) -> Val {
    let hb = xa_be_leaf_rw_blk(ref_, hn);
    let ta = if (al_truthy(&(hb)) && (xa_be_leaf_rw_top(hb) == "br")) {
        xa_air_term_args(xa_be_leaf_rb_term(hb))
    } else {
        None
    };
    let c = (if al_truthy(&(ta)) { xa_be_leaf_rw_vname(head(ta)) } else { None });
    let fn_ = (if al_truthy(&(ta)) { nth(1, nth(1, ta)) } else { None });
    let cn = (if al_truthy(&(ta)) { nth(1, nth(2, ta)) } else { None });
    let fb = (if al_truthy(&(fn_)) { xa_be_leaf_rw_blk(ref_, fn_) } else { None });
    let cb = (if al_truthy(&(cn)) { xa_be_leaf_rw_blk(ref_, cn) } else { None });
    if (!(al_truthy(&(c)) &&
        al_truthy(&(fb)) &&
        al_truthy(&(cb)) &&
        (!(fn_ == cn)) &&
        (nth(2, nth(1, ta))).is_none() &&
        (nth(2, nth(2, ta))).is_none() &&
        al_truthy(&(xa_be_leaf_rw_cold_p(cb))) &&
        (xa_list_len(xa_be_leaf_rb_insts(cb)) == 3) &&
        al_truthy(&(xa_be_leaf_rw_single_entry_p(ref_, fn_, hn, 1))) &&
        al_truthy(&(xa_be_leaf_rw_single_entry_p(ref_, cn, hn, 2))) &&
        al_truthy(&(xa_be_leaf_rw_all_pure_p(xa_be_leaf_rb_insts(fb)))) &&
        al_truthy(&(xa_be_leaf_rw_local_defs_p(ref_, fb))) &&
        al_truthy(&(xa_be_leaf_rw_local_defs_p(ref_, cb))))) {
        None
    } else {
        let cis = xa_be_leaf_rb_insts(cb);
        let ctm = xa_be_leaf_rb_term(cb);
        let cta = (if (xa_be_leaf_rw_top(cb) == "br") { xa_air_term_args(ctm) } else { None });
        let i0 = (if al_truthy(&(cta)) { nth(0, cis) } else { None });
        let i1 = (if al_truthy(&(i0)) { nth(1, cis) } else { None });
        let i2 = (if al_truthy(&(i0)) { nth(2, cis) } else { None });
        let rts = (if al_truthy(&(i0)) { xa_be_leaf_rw_rt_sym(i0) } else { "" });
        let c_ok = if al_truthy(&(i0)) {
            if ((rts == "rt_b_lt") ||
                    (rts == "rt_b_le") ||
                    (rts == "rt_b_gt") ||
                    (rts == "rt_b_ge") ||
                    (rts == "rt_b_num_eq")) {
                if (xa_list_len(xa_air_inst_args(i0)) == 3) {
                    if (xa_be_leaf_rw_op(i1) == "l.val.bits") {
                        if al_truthy(&(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i1, 0), xa_be_leaf_rw_d0(i0)))) {
                            if (xa_be_leaf_rw_op(i2) == "l.ne") {
                                if al_truthy(&(al_or(
                                        if al_truthy(&(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, 0), xa_be_leaf_rw_d0(i1)))) {
                                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, 1), 7)
                                        } else {
                                            None
                                        },
                                        || if al_truthy(&(xa_be_leaf_rw_var_p(xa_be_leaf_rw_arg(i2, 1), xa_be_leaf_rw_d0(i1)))) {
                                            xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(i2, 0), 7)
                                        } else {
                                            None
                                        }
                                    ))) {
                                    xa_be_leaf_rw_var_p(head(cta), xa_be_leaf_rw_d0(i2))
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
        let a1 = (if al_truthy(&(c_ok)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, 1)) } else { None });
        let a2 = (if al_truthy(&(c_ok)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i0, 2)) } else { None });
        let k1 = (if al_truthy(&(a1)) { xa_be_leaf_rw_r1b_big_sym(ref_, bigs, a1) } else { None });
        let k2 = (if al_truthy(&(a2)) { xa_be_leaf_rw_r1b_big_sym(ref_, bigs, a2) } else { None });
        let sw = (if al_truthy(&(k1)) { k2.is_none() } else { None });
        let kn = (if (al_truthy(&(k2)) && k1.is_none()) { a2 } else { (if al_truthy(&(sw)) { a1 } else { None }) });
        let sym_2 = (if (al_truthy(&(k2)) && k1.is_none()) { k2 } else { (if al_truthy(&(sw)) { k1 } else { None }) });
        let xn = (if (al_truthy(&(k2)) && k1.is_none()) { a1 } else { (if al_truthy(&(sw)) { a2 } else { None }) });
        let swp = if (al_truthy(&(kn)) && al_truthy(&(xn)) && (xa_be_leaf_rw_ty(ref_, xn) == "val")) {
            xa_be_leaf_rw_r1b_tag_chain(ref_, c, kn)
        } else {
            None
        };
        if swp.is_none() {
            None
        } else {
            vec![
                if al_truthy(&(xa_be_leaf_rw_big_cmp_eval(rts, bigs.get(sym_2), sw))) {
                    nth(1, cta)
                } else {
                    nth(2, cta)
                },
                xa_append_fast(swp, vec![kn]),
                sym_2,
                xn
            ]
        }
    }
}

/// Immutable module BigInt symbol of `(h.const (data sym))` value vn when `bigs[sym]` is outside 61-bit fixnum range.
pub fn xa_be_leaf_rw_r1b_big_sym(ref_: Val, bigs: Val, vn: Val) -> Val {
    let hi = xa_be_leaf_rw_dop(ref_, vn, "h.const");
    let a0 = if (al_truthy(&(hi)) && (xa_be_leaf_rw_dty(hi) == "val")) {
        xa_be_leaf_rw_arg(hi, 0)
    } else {
        None
    };
    let sym_2 = (if (pairp(a0) && al_eq(head(a0), sym("imm-data"))) { (nth(1, a0)).to_string() } else { None });
    let bv = (if (al_truthy(&(sym_2)) && bigs.contains_key(sym_2)) { bigs.get(sym_2) } else { None });
    if (numberp(bv) && (!f64p(bv)) && (!al_truthy(&(xa_be_leaf_iv_fix_p(bv))))) {
        sym_2
    } else {
        None
    }
}

/// Verify `c = (l.eq (l.and (l.or _ wk | wk) 7) 0)` where `wk = (l.val.bits kn)`: returns dead chain names or nil.
pub fn xa_be_leaf_rw_r1b_tag_chain(ref_: Val, c: Val, kn: Val) -> Val {
    let ci = xa_be_leaf_rw_dop(ref_, c, "l.eq");
    let tv = (if ci.is_none() { None } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 0), 0))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) } else { None }) }) });
    let ti = xa_be_leaf_rw_dop(ref_, tv, "l.and");
    let mv = (if ti.is_none() { None } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0)) } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 0), 7))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 1)) } else { None }) }) });
    let oi = xa_be_leaf_rw_dop(ref_, mv, "l.or");
    let wk = (if (al_truthy(&(mv)) && al_truthy(&(xa_be_leaf_rw_word_of_p(ref_, mv, kn)))) { mv } else { (if (al_truthy(&(oi)) &&
        al_truthy(&(xa_be_leaf_rw_word_of_p(ref_, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)), kn)))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)) } else { (if (al_truthy(&(oi)) &&
        al_truthy(&(xa_be_leaf_rw_word_of_p(ref_, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)), kn)))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)) } else { None }) }) });
    if al_truthy(&(wk)) {
        vec![c, tv, mv, wk]
    } else {
        None
    }
}

/// (R1bt) Constant-BigInt tag-6 non-fixnum branch fold at block hn: any `(br c T F)` where `c` is
/// `(l.eq (l.and (l.or _ wk | wk) 7) 0)` and `wk = (l.val.bits kn)` for an immutable out-of-fixnum module BigInt
/// constant `kn` (`bigs[sym]`) is unconditionally false (tag 6 sets bits 1..2), so `hn` folds to `(jump F)`.
pub fn xa_be_leaf_rw_r1bt(ref_: Val, hn: Val) -> Val {
    let bigs = ref_.get("bigs");
    let hb = (if (mapp(bigs) && (bigs.len() > 0)) { xa_be_leaf_rw_blk(ref_, hn) } else { None });
    let ta = if (al_truthy(&(hb)) && (xa_be_leaf_rw_top(hb) == "br")) {
        xa_air_term_args(xa_be_leaf_rb_term(hb))
    } else {
        None
    };
    let c = (if al_truthy(&(ta)) { xa_be_leaf_rw_vname(head(ta)) } else { None });
    let m = (if al_truthy(&(c)) { xa_be_leaf_rw_r1bt_match(ref_, bigs, c) } else { None });
    if m.is_none() {
        sym("fail")
    } else {
        let r1 = xa_be_leaf_rw_set_term(ref_, hn, xa_air_mk_term("jump", vec![nth(2, ta)], None, None));
        let r2 = xa_be_leaf_rw_prune(r1);
        let r3 = xa_be_leaf_rw_sweep(r2, tail(m));
        xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, vec![sym("r1bt"), hn, head(m)]))
    }
}

pub fn xa_be_leaf_rw_r1bt_match(ref_: Val, bigs: Val, c: Val) -> Val {
    let ci = xa_be_leaf_rw_dop(ref_, c, "l.eq");
    let tv = (if ci.is_none() { None } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 1), 0))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ci, 0), 0))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) } else { None }) }) });
    let ti = xa_be_leaf_rw_dop(ref_, tv, "l.and");
    let mv = (if ti.is_none() { None } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 1), 7))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 0)) } else { (if al_truthy(&(xa_be_leaf_rw_imm_p(xa_be_leaf_rw_arg(ti, 0), 7))) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ti, 1)) } else { None }) }) });
    let oi = xa_be_leaf_rw_dop(ref_, mv, "l.or");
    let hit = (if mv.is_none() { None } else { (if al_truthy(&(xa_be_leaf_rw_r1bt_word(ref_, bigs, mv))) { cons(mv, xa_be_leaf_rw_r1bt_word(ref_, bigs, mv)) } else { (if (al_truthy(&(oi)) &&
        al_truthy(&(xa_be_leaf_rw_r1bt_word(ref_, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)))))) { cons(
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)),
        xa_be_leaf_rw_r1bt_word(ref_, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 0)))
    ) } else { (if (al_truthy(&(oi)) &&
        al_truthy(&(xa_be_leaf_rw_r1bt_word(ref_, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)))))) { cons(
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)),
        xa_be_leaf_rw_r1bt_word(ref_, bigs, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(oi, 1)))
    ) } else { None }) }) }) });
    if al_truthy(&(hit)) {
        cons(tail(tail(hit)), vec![c, tv, mv, head(hit), head(tail(hit))])
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_r1bt_word(ref_: Val, bigs: Val, w: Val) -> Val {
    let wi = xa_be_leaf_rw_dop(ref_, w, "l.val.bits");
    let kn = (if al_truthy(&(wi)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(wi, 0)) } else { None });
    let sym_2 = (if al_truthy(&(kn)) { xa_be_leaf_rw_r1b_big_sym(ref_, bigs, kn) } else { None });
    if al_truthy(&(sym_2)) {
        cons(kn, sym_2)
    } else {
        None
    }
}

/// (R2) Invariant I1 sandbox fold at the `br` of block bn: ONLY `(l.tc.load i64 sandbox) == 2 -> false` and
/// `!= 2 -> true` (never `== 0`, `== 3`, or a bare value use), deleting the compare and, when its only use was that
/// compare, the then-dead `l.tc.load`.
pub fn xa_be_leaf_rw_r2(ref_: Val, bn: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let ta = if (al_truthy(&(b)) && (xa_be_leaf_rw_top(b) == "br")) {
        xa_air_term_args(xa_be_leaf_rb_term(b))
    } else {
        None
    };
    let cn = (if al_truthy(&(ta)) { xa_be_leaf_rw_vname(head(ta)) } else { None });
    let ci = (if al_truthy(&(cn)) { xa_be_leaf_rw_dinst(ref_, cn) } else { None });
    let cop = (if al_truthy(&(ci)) { xa_be_leaf_rw_op(ci) } else { "" });
    let tn = (if al_truthy(&(ci)) { xa_be_leaf_rw_sb_operand(ref_, ci) } else { None });
    if (tn.is_none() ||
        (!((cop == "l.eq") || (cop == "l.ne"))) ||
        (!(xa_be_leaf_rw_nuses(ref_, cn) == 1))) {
        sym("fail")
    } else {
        let keep = (if (cop == "l.eq") { nth(2, ta) } else { nth(1, ta) });
        let r1 = xa_be_leaf_rw_set_term(ref_, bn, xa_air_mk_term("jump", vec![keep], xa_air_term_src(xa_be_leaf_rb_term(b)), None));
        let r2 = xa_be_leaf_rw_del_def(r1, cn, sym("r2"));
        let r3 = (if (xa_be_leaf_rw_nuses(r2, tn) == 0) { xa_be_leaf_rw_del_def(r2, tn, sym("r2")) } else { r2 });
        xa_be_leaf_rw_dirty(xa_be_leaf_rw_prune(xa_be_leaf_rw_log(r3, vec![sym("r2"), bn])))
    }
}

/// (R2z) Invariant I1 sandbox fold on a zext'd compare `z = (l.zext i64 (l.eq|l.ne (l.tc.load i64 sandbox) 2))`
/// (emitted by `-O2` loop versioning): `== 2 -> 0`, `!= 2 -> 1`, deleting z, the compare, and the then-dead `l.tc.load`.
pub fn xa_be_leaf_rw_r2z(ref_: Val, zn: Val) -> Val {
    let zi = xa_be_leaf_rw_dop(ref_, zn, "l.zext");
    let zas = (if al_truthy(&(zi)) { xa_air_inst_args(zi) } else { None });
    let cn = if (al_truthy(&(zi)) &&
            (xa_be_leaf_rw_dty(zi) == "i64") &&
            (xa_list_len(zas) == 2) &&
            pairp(head(zas)) &&
            al_eq(head(head(zas)), sym("imm-type")) &&
            ((nth(1, head(zas))).to_string() == "i64")) {
        xa_be_leaf_rw_vname(nth(1, zas))
    } else {
        None
    };
    let ci = (if al_truthy(&(cn)) { xa_be_leaf_rw_dinst(ref_, cn) } else { None });
    let cop = (if al_truthy(&(ci)) { xa_be_leaf_rw_op(ci) } else { "" });
    let tn = (if al_truthy(&(ci)) { xa_be_leaf_rw_sb_operand(ref_, ci) } else { None });
    if (tn.is_none() ||
        (!((cop == "l.eq") || (cop == "l.ne"))) ||
        (!(xa_be_leaf_rw_nuses(ref_, cn) == 1))) {
        sym("fail")
    } else {
        let imm = vec![sym("imm-i"), (if (cop == "l.eq") { 0 } else { 1 })];
        let r1 = xa_be_leaf_rw_del_def(xa_be_leaf_rw_subst(ref_, zn, imm), zn, sym("r2"));
        let r2 = xa_be_leaf_rw_del_def(r1, cn, sym("r2"));
        let r3 = (if (xa_be_leaf_rw_nuses(r2, tn) == 0) { xa_be_leaf_rw_del_def(r2, tn, sym("r2")) } else { r2 });
        xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, vec![sym("r2z"), zn]))
    }
}

/// Name of the `(l.tc.load (type i64) (sym sandbox))` operand of compare ci against the immediate 2, else nil.
pub fn xa_be_leaf_rw_sb_operand(ref_: Val, ci: Val) -> Val {
    let as_ = xa_air_inst_args(ci);
    let a = (if pairp(as_) { head(as_) } else { None });
    let b = (if (pairp(as_) && pairp(tail(as_))) { nth(1, as_) } else { None });
    let vn = (if (al_truthy(&(xa_be_leaf_rw_vname(a))) && (b == vec![sym("imm-i"), 2])) { xa_be_leaf_rw_vname(a) } else { (if (al_truthy(&(xa_be_leaf_rw_vname(b))) && (a == vec![sym("imm-i"), 2])) { xa_be_leaf_rw_vname(b) } else { None }) });
    let ti = (if al_truthy(&(vn)) { xa_be_leaf_rw_dinst(ref_, vn) } else { None });
    if (al_truthy(&(ti)) &&
        (xa_be_leaf_rw_op(ti) == "l.tc.load") &&
        al_truthy(&(xa_be_leaf_rw_sb_load_p(ti)))) {
        vn
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_sb_load_p(ti: Val) -> Val {
    let as_ = xa_air_inst_args(ti);
    (
        (xa_be_leaf_rw_dty(ti) == "i64") &&
        (
            (xa_list_len(as_) == 2) &&
            (
                pairp(head(as_)) &&
                (
                    al_eq(head(head(as_)), sym("imm-type")) &&
                    (
                        ((nth(1, head(as_))).to_string() == "i64") &&
                        (
                            pairp(nth(1, as_)) &&
                            (al_eq(head(nth(1, as_)), sym("imm-sym")) && ((nth(1, nth(1, as_))).to_string() == "sandbox"))
                        )
                    )
                )
            )
        )
    )
}

/// Positive purity whitelist (Sol R1 A2): the ONLY opcodes R10 and the transaction sweeps may delete once dead, and the
/// only ones the Section 3.4 (b) effect trace omits. An opcode is pure only when it is listed here AND the AIR operation
/// table (`xa-air-op-info`) gives it a zero effect mask, so an opcode whose AIR semantics allocate, read, write, trap,
/// divide or synchronize (`l.xadd`, `l.cas`, `l.alloc.fill`, `l.sys`, `l.fence`, ...) and every unknown or future opcode
/// is effectful. FP ops (status flags), `l.cvt.*` and `l.bitcast` stay effectful by design although their mask is 0.
pub fn xa_be_leaf_rw_pure_op_p(op: Val) -> Val {
    if al_truthy(&(if (op == "h.const") {
            true
        } else {
            if (op == "l.tag") {
                true
            } else {
                (if (op == "l.popcnt") { true } else { xa_be_leaf_rw_pre_op_p(op) })
            }
        })) {
        {
            let oi = xa_air_op_info(op);
            (pairp(oi) && (nth(4, oi) == 0))
        }
    } else {
        None
    }
}

/// Conservative effect classifier of the independent replay effect accounting (Section 3.4 (b)): every opcode outside
/// the purity whitelist is traced (allocation, memory, TC, calls, divisions, FP, atomics, syscalls, unknown ops).
pub fn xa_be_leaf_rw_effect_op_p(op: Val) -> Val {
    (!al_truthy(&(xa_be_leaf_rw_pure_op_p(op))))
}

/// True when ins is a pure instruction R10 may delete once dead (never an effect-traced op or a trap).
pub fn xa_be_leaf_rw_pure_p(ins: Val) -> Val {
    xa_be_leaf_rw_pure_op_p(xa_be_leaf_rw_op(ins))
}

/// (R10) Delete the pure instruction defining nm when none of its destinations has a remaining use (O(1) `defm`/`uc`
/// lookup plus O(I) instruction-list prefix rebuild via `del-def`). Preserves live values, CFG edges, and dominance
/// (`an` stays valid); cached `tch` stays a conservative over-approximation (deleting a dead pure non-PRE `h.const` can
/// leave a stale positive bit that only declines a subsequent R8 until round reset/invalidation, never falsely allows one).
pub fn xa_be_leaf_rw_r10(ref_: Val, nm: Val) -> Val {
    let ins = xa_be_leaf_rw_dinst(ref_, nm);
    if (ins.is_none() ||
        (!al_truthy(&(xa_be_leaf_rw_pure_p(ins)))) ||
        (!(al_truthy(&(xa_be_leaf_rw_all_dead_p(ref_, xa_be_x64_leaf_names(xa_air_inst_dsts(ins), None))))))) {
        sym("fail")
    } else {
        xa_be_leaf_rw_del_def(ref_, nm, sym("r10"))
    }
}

pub fn xa_be_leaf_rw_all_dead_p(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        true
    } else if (xa_be_leaf_rw_nuses(ref_, head(ns)) == 0) {
        xa_be_leaf_rw_all_dead_p(ref_, tail(ns))
    } else {
        None
    }
}

/// (R10p) Prune unused parameter j of non-entry block bn together with the matching argument of EVERY incoming CFG
/// reference, touching only predecessor blocks in `preds[bn]` (work scales with target parameter width plus the total
/// inspected predecessor terminator and operand size, including multi-arm switches, not the whole CFG). Preserves
/// live values, CFG edges, dominance, and conservative `an`/`tch`.
/// (R10s) Substitute and remove all block parameters of non-entry block `bn` when it has exactly one incoming edge
/// `(pbn slot args)` with `pbn != bn` (so `pbn` strictly dominates `bn` and every `args[j]` dominates all uses of `ps[j]`).
pub fn xa_be_leaf_rw_r10s(ref_: Val, bn: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let ps = (if al_truthy(&(b)) { xa_be_leaf_rb_params(b) } else { None });
    let rs = if (al_truthy(&(ps)) && (!(bn == head(ref_.get("order"))))) {
        xa_be_leaf_rw_refs_to(ref_, bn)
    } else {
        None
    };
    if (!(pairp(rs) &&
        tail(rs).is_none() &&
        (!(nth(0, head(rs)) == bn)) &&
        (xa_list_len(nth(2, head(rs))) == xa_list_len(ps)))) {
        sym("fail")
    } else {
        let pbn = nth(0, head(rs));
        let as_ = nth(2, head(rs));
        let r1 = xa_be_leaf_rw_r10s_subst(ref_, ps, as_);
        let r2 = if al_eq(r1, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_rw_r10s_drop(r1, pbn, bn, al_wrap((xa_list_len(ps) - 1)))
        };
        if al_eq(r2, sym("fail")) {
            sym("fail")
        } else {
            xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r2, vec![sym("r10s"), bn]))
        }
    }
}

/// Substitute each parameter of ps by its argument in as, checking and threading return provenance (`rp`) step by step
/// as `xa-be-leaf-rw-r10m-subst` does: 'fail when a parameter's `rp` differs from its `var` argument's current one (so
/// a kept unsigned `u64` join of R3 is never merged into its signed word, and one argument feeding two parameters of
/// different `rp` fails at the second) or when a parameter with `rp` receives an immediate; otherwise the parameter's
/// `rp` and `vb` marks carry over to the argument and the parameter's own `rp` entry is dropped.
pub fn xa_be_leaf_rw_r10s_subst(ref_: Val, ps: Val, as_: Val) -> Val {
    if (ps.is_none() || as_.is_none()) {
        ref_
    } else {
        let pn = xa_air_v_param_name(head(ps));
        let an = xa_be_leaf_rw_vname(head(as_));
        let rp = (if mapp(ref_.get("rp")) { ref_.get("rp") } else { HashMap::new() });
        let vb = (if ref_.get("vb").is_none() { HashMap::new() } else { ref_.get("vb") });
        let prp = (if rp.contains_key(pn) { rp.get(pn) } else { None });
        let arp = (if (al_truthy(&(an)) && rp.contains_key(an)) { rp.get(an) } else { None });
        if ((al_truthy(&(prp)) && an.is_none()) ||
            (al_truthy(&(prp)) && al_truthy(&(arp)) && (!(al_eq(prp, arp))))) {
            sym("fail")
        } else {
            let r1 = xa_be_leaf_rw_subst(ref_, pn, head(as_));
            let m1 = if al_truthy(&(prp)) {
                map_del((if arp.is_none() { map_put(rp, an, prp) } else { rp }), pn)
            } else {
                rp
            };
            let r2 = map_put(r1, "rp", m1);
            let r3 = if (al_truthy(&(an)) && vb.contains_key(pn)) {
                map_put(r2, "vb", map_put(vb, an, true))
            } else {
                r2
            };
            xa_be_leaf_rw_r10s_subst(r3, tail(ps), tail(as_))
        }
    }
}

pub fn xa_be_leaf_rw_r10s_drop(ref_: Val, pbn: Val, bn: Val, j: Val) -> Val {
    if (j < 0) {
        ref_
    } else {
        let b = xa_be_leaf_rw_blk(ref_, bn);
        xa_be_leaf_rw_r10s_drop(xa_be_leaf_rw_drop_arg_refs(xa_be_leaf_rw_put_blk(ref_, xa_be_leaf_rb_mk(bn, xa_be_leaf_rw_drop_nth(xa_be_leaf_rb_params(b), j), xa_be_leaf_rb_insts(b), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))), vec![pbn], bn, j), pbn, bn, al_wrap((j - 1)))
    }
}

pub fn xa_be_leaf_rw_r10p(ref_: Val, bn: Val, j: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let ps = (if al_truthy(&(b)) { xa_be_leaf_rb_params(b) } else { None });
    let pn = if (al_truthy(&(ps)) && (j < xa_list_len(ps))) {
        xa_air_v_param_name(nth(j, ps))
    } else {
        None
    };
    if (pn.is_none() || (bn == head(ref_.get("order"))) || (!(xa_be_leaf_rw_nuses(ref_, pn) == 0))) {
        sym("fail")
    } else {
        let pr = ref_.get("preds");
        let pns = (if pr.contains_key(bn) { map_keys(pr.get(bn)) } else { None });
        xa_be_leaf_rw_log(xa_be_leaf_rw_drop_arg_refs(xa_be_leaf_rw_put_blk(ref_, xa_be_leaf_rb_mk(bn, xa_be_leaf_rw_drop_nth(ps, j), xa_be_leaf_rb_insts(b), xa_be_leaf_rb_term(b), xa_be_leaf_rb_attrs(b))), pns, bn, j), vec![sym("r10p"), bn, pn])
    }
}

pub fn xa_be_leaf_rw_drop_nth(xs: Val, j: Val) -> Val {
    xa_be_leaf_rw_drop_nth_acc(xs, j, None)
}

pub fn xa_be_leaf_rw_drop_nth_acc(xs: Val, j: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else if (j == 0) {
        xa_rev_prepend(acc, tail(xs))
    } else {
        xa_be_leaf_rw_drop_nth_acc(tail(xs), al_wrap((j - 1)), cons(head(xs), acc))
    }
}

pub fn xa_be_leaf_rw_drop_arg_refs(ref_: Val, names: Val, bn: Val, j: Val) -> Val {
    if names.is_none() {
        ref_
    } else {
        let tm = xa_be_leaf_rb_term(xa_be_leaf_rw_blk(ref_, head(names)));
        xa_be_leaf_rw_drop_arg_refs(xa_be_leaf_rw_set_term(ref_, head(names), xa_air_mk_term(
            xa_air_term_op(tm),
            xa_be_leaf_rw_drop_arg_ops(xa_air_term_args(tm), bn, j),
            xa_air_term_src(tm),
            xa_air_term_attrs(tm)
        )), tail(names), bn, j)
    }
}

pub fn xa_be_leaf_rw_drop_arg_ops(os: Val, bn: Val, j: Val) -> Val {
    xa_be_leaf_rw_drop_arg_acc(os, bn, j, None)
}

pub fn xa_be_leaf_rw_drop_arg_acc(os: Val, bn: Val, j: Val, acc: Val) -> Val {
    if os.is_none() {
        reverse(acc)
    } else if (pairp(head(os)) && al_eq(head(head(os)), sym("blk-ref")) && (nth(1, head(os)) == bn)) {
        xa_be_leaf_rw_drop_arg_acc(tail(os), bn, j, cons(vec![sym("blk-ref"), bn, xa_be_leaf_rw_drop_nth(nth(2, head(os)), j)], acc))
    } else if (pairp(head(os)) &&
        al_eq(head(head(os)), sym("sw-arm")) &&
        pairp(nth(2, head(os))) &&
        (nth(1, nth(2, head(os))) == bn)) {
        xa_be_leaf_rw_drop_arg_acc(tail(os), bn, j, cons(
            vec![
                sym("sw-arm"),
                nth(1, head(os)),
                vec![sym("blk-ref"), bn, xa_be_leaf_rw_drop_nth(nth(2, nth(2, head(os))), j)]
            ],
            acc
        ))
    } else {
        xa_be_leaf_rw_drop_arg_acc(tail(os), bn, j, cons(head(os), acc))
    }
}

/// (R10m) Merge non-cold single-predecessor jump successor `tgt` into non-cold block `pn` when `pn` ends in
/// `(jump tgt args)` (all block-arg values are `var`s so R6/R9 operand forms stay intact, `tgt != pn`, `tgt != entry`,
/// `tgt` is non-cold and not a `trap` block, and `tgt`'s sole incoming CFG reference is `pn` slot 0). Eliminates
/// trivial straight-line jump chains left behind by folded fixnum/FFI/sandbox guards before the post-unbox block cap.
pub fn xa_be_leaf_rw_r10m(ref_: Val, pn: Val) -> Val {
    let pb = xa_be_leaf_rw_blk(ref_, pn);
    let ta = if (al_truthy(&(pb)) &&
            (!al_truthy(&(xa_be_leaf_rw_cold_p(pb)))) &&
            (xa_be_leaf_rw_top(pb) == "jump")) {
        xa_air_term_args(xa_be_leaf_rb_term(pb))
    } else {
        None
    };
    let bref = if (pairp(ta) && pairp(head(ta)) && al_eq(head(head(ta)), sym("blk-ref"))) {
        head(ta)
    } else {
        None
    };
    let tgt = (if al_truthy(&(bref)) { nth(1, bref) } else { None });
    let jargs = (if al_truthy(&(bref)) { nth(2, bref) } else { None });
    let tb = if (al_truthy(&(tgt)) && (!(tgt == pn)) && (!(tgt == head(ref_.get("order"))))) {
        xa_be_leaf_rw_blk(ref_, tgt)
    } else {
        None
    };
    let rs = (if al_truthy(&(tb)) { xa_be_leaf_rw_refs_to(ref_, tgt) } else { None });
    let tps = (if al_truthy(&(tb)) { xa_be_leaf_rb_params(tb) } else { None });
    let cv = ref_.get("conv");
    if (!(al_truthy(&(tb)) &&
        (!al_truthy(&(xa_be_leaf_rw_cold_p(tb)))) &&
        (!(xa_be_leaf_rw_top(tb) == "trap")) &&
        (!(mapp(cv) && (cv.contains_key(pn) || cv.contains_key(tgt)))) &&
        pairp(rs) &&
        tail(rs).is_none() &&
        (nth(0, head(rs)) == pn) &&
        (nth(1, head(rs)) == 0) &&
        (xa_list_len(tps) == xa_list_len(jargs)) &&
        al_truthy(&(xa_be_leaf_rw_all_vars_p(jargs))) &&
        (!(al_truthy(&(xa_be_leaf_rw_names_any_p(jargs, xa_be_x64_leaf_names(tps, None)))))))) {
        sym("fail")
    } else {
        let r1 = xa_be_leaf_rw_r10m_subst(ref_, tps, jargs);
        if al_eq(r1, sym("fail")) {
            sym("fail")
        } else {
            let pb1 = xa_be_leaf_rw_blk(r1, pn);
            let tb1 = xa_be_leaf_rw_blk(r1, tgt);
            let mb = xa_be_leaf_rb_mk(pn, xa_be_leaf_rb_params(pb1), xa_append_fast(xa_be_leaf_rb_insts(pb1), xa_be_leaf_rb_insts(tb1)), xa_be_leaf_rb_term(tb1), xa_be_leaf_rb_attrs(pb1));
            let r2 = map_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_del_blk(r1, tgt), mb), "order", xa_be_leaf_rw_list_rm(r1.get("order"), tgt));
            let ex = r1.get("r8ncro-excl");
            let r3 = if (mapp(ex) && al_truthy(&(ex.get(tgt)))) {
                map_put(r2, "r8ncro-excl", map_put(map_put(ex, tgt, None), pn, true))
            } else {
                r2
            };
            xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r3, vec![sym("r10m"), pn, tgt]))
        }
    }
}

/// True when every operand in os is a `(var nm)`.
pub fn xa_be_leaf_rw_all_vars_p(os: Val) -> Val {
    if os.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_rw_vname(head(os)))) {
        xa_be_leaf_rw_all_vars_p(tail(os))
    } else {
        None
    }
}

/// Substitute merged block parameters `tps` with their single-edge `var` arguments `jargs`, propagating `vb`/`rp`.
pub fn xa_be_leaf_rw_r10m_subst(ref_: Val, tps: Val, jargs: Val) -> Val {
    if tps.is_none() {
        ref_
    } else {
        let pnm = head(head(tps));
        let anm = xa_be_leaf_rw_vname(head(jargs));
        let rp = ref_.get("rp");
        let vb = (if ref_.get("vb").is_none() { HashMap::new() } else { ref_.get("vb") });
        let prp = (if (al_truthy(&(rp)) && rp.contains_key(pnm)) { rp.get(pnm) } else { None });
        let arp = (if (al_truthy(&(rp)) && rp.contains_key(anm)) { rp.get(anm) } else { None });
        if (al_truthy(&(prp)) && al_truthy(&(arp)) && (!(al_eq(prp, arp)))) {
            sym("fail")
        } else {
            let r1 = xa_be_leaf_rw_subst(ref_, pnm, head(jargs));
            let r2 = if al_truthy(&(prp)) {
                map_put(r1, "rp", map_del(map_put(r1.get("rp"), anm, prp), pnm))
            } else {
                r1
            };
            let r3 = (if vb.contains_key(pnm) { map_put(r2, "vb", map_put(vb, anm, true)) } else { r2 });
            xa_be_leaf_rw_r10m_subst(r3, tail(tps), tail(jargs))
        }
    }
}

/// R8 footprint (Theorem 2 dead cold-boxing, Sol R1 A3, Sol R2-M1; Sections 3.4-3.5), checked over the WHOLE block:
/// only PRE_OPS instructions and dead boxing (a fresh `l.alloc`, an `l.store` whose DESTINATION operand is such a box and
/// whose type, offset and value operands name no box, an `l.tag` of a box) precede the single slow `call.rt`, which MUST
/// be the block's LAST instruction, immediately before its `ret` / `jump` / `br` / `trap` terminator: no instruction,
/// not even a pure one, follows the call. A block without a call must end in `trap`. Every box and tagged box stays
/// private: read only by instructions of the block (its stores as their destination, its tag, the terminal call), never
/// by a terminator or another block. Returns t or nil.
pub fn xa_be_leaf_rw_r8_body_ok_p(ref_: Val, b: Val) -> Val {
    let r = xa_be_leaf_rw_r8_scan(xa_be_leaf_rb_insts(b), None, None, None, None);
    if (!(al_eq(r, sym("fail")))) {
        if al_truthy(&(if al_truthy(&(nth(0, r))) {
                xa_be_x64_leaf_in_p(xa_be_leaf_rw_top(b), vec!["ret", "jump", "br", "trap"])
            } else {
                (xa_be_leaf_rw_top(b) == "trap")
            })) {
            if al_truthy(&(xa_be_leaf_rw_r8_private_p(ref_, xa_be_leaf_rb_name(b), xa_append_fast(nth(1, r), nth(2, r))))) {
                xa_be_leaf_rw_local_names_p(ref_, xa_be_leaf_rb_name(b), nth(3, r))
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

/// Scan state `(call-p boxes tags consts)` after instructions is, or 'fail (a second call, or any instruction after the call).
pub fn xa_be_leaf_rw_r8_scan(is: Val, call_p: Val, boxes: Val, tags: Val, consts: Val) -> Val {
    if is.is_none() {
        vec![call_p, boxes, tags, consts]
    } else {
        let i = head(is);
        let op = xa_be_leaf_rw_op(i);
        let as_ = xa_air_inst_args(i);
        let bt = xa_append_fast(boxes, tags);
        if al_truthy(&(call_p)) {
            sym("fail")
        } else if (op == "call.rt") {
            xa_be_leaf_rw_r8_scan(tail(is), true, boxes, tags, consts)
        } else if al_truthy(&(xa_be_leaf_rw_pre_inst_p(i))) {
            if al_truthy(&(xa_be_leaf_rw_names_any_p(as_, bt))) {
                sym("fail")
            } else {
                xa_be_leaf_rw_r8_scan(tail(is), None, boxes, tags, consts)
            }
        } else if ((op == "h.const") && al_truthy(&(xa_be_leaf_rw_d0(i)))) {
            xa_be_leaf_rw_r8_scan(tail(is), None, boxes, tags, cons(xa_be_leaf_rw_d0(i), consts))
        } else if ((op == "l.alloc") &&
            (!(al_truthy(&(xa_be_leaf_rw_names_any_p(as_, bt))))) &&
            al_truthy(&(xa_be_leaf_rw_d0(i)))) {
            xa_be_leaf_rw_r8_scan(tail(is), None, cons(xa_be_leaf_rw_d0(i), boxes), tags, consts)
        } else if ((op == "l.store") &&
            (xa_list_len(as_) == 4) &&
            al_truthy(&(xa_be_leaf_rw_vname(nth(1, as_)))) &&
            al_truthy(&(member(xa_be_leaf_rw_vname(nth(1, as_)), boxes))) &&
            (!(al_truthy(&(xa_be_leaf_rw_names_any_p(vec![nth(0, as_), nth(2, as_), nth(3, as_)], bt)))))) {
            xa_be_leaf_rw_r8_scan(tail(is), None, boxes, tags, consts)
        } else if ((op == "l.tag") &&
            (xa_list_len(as_) == 2) &&
            al_truthy(&(xa_be_leaf_rw_vname(head(as_)))) &&
            al_truthy(&(member(xa_be_leaf_rw_vname(head(as_)), boxes))) &&
            (!(al_truthy(&(xa_be_leaf_rw_names_any_p(tail(as_), bt))))) &&
            al_truthy(&(xa_be_leaf_rw_d0(i)))) {
            xa_be_leaf_rw_r8_scan(tail(is), None, boxes, cons(xa_be_leaf_rw_d0(i), tags), consts)
        } else {
            sym("fail")
        }
    }
}

/// True when some operand of os reads a name of ns.
pub fn xa_be_leaf_rw_names_any_p(os: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if (xa_be_leaf_rw_count_ops(os, head(ns), 0) > 0) {
        true
    } else {
        xa_be_leaf_rw_names_any_p(os, tail(ns))
    }
}

/// True when every read of every name of ns is an instruction of block bn (no terminator, no other block).
pub fn xa_be_leaf_rw_r8_private_p(ref_: Val, bn: Val, ns: Val) -> Val {
    if ns.is_none() {
        true
    } else if al_truthy(&(xa_be_leaf_rw_r8_sites_in_p(xa_be_leaf_rw_sites(ref_, head(ns)), bn))) {
        xa_be_leaf_rw_r8_private_p(ref_, bn, tail(ns))
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_r8_sites_in_p(ss: Val, bn: Val) -> Val {
    if ss.is_none() {
        true
    } else if ((nth(0, head(ss)) == bn) && al_eq(nth(1, head(ss)), sym("inst"))) {
        xa_be_leaf_rw_r8_sites_in_p(tail(ss), bn)
    } else {
        None
    }
}

/// (R8) Rewrite the reachable `("cold")` or trap block bn with `touched-effect[bn] == false` (strictly inside PRE)
/// from its entry to the single terminator `(trap "leaf_bail")`, dropping dead boxing (pruning unreachable blocks via
/// a CFG walk on success). Checks body shape FIRST before computing/reading conservative cached `tch`. Within a round,
/// keeps `an` and over-approximating `tch`, marking `"tch-stale"` when `bn` had outgoing edges so any later `R8` in the
/// same round hitting a positive `tch` entry refreshes `tch` once (reusing cached `an`, zero extra `iv-analyze`).
pub fn xa_be_leaf_rw_r8(ref_: Val, bn: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    if (b.is_none() ||
        al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b)))) ||
        (!(al_truthy(&(xa_be_leaf_rw_cold_p(b))) || (xa_be_leaf_rw_top(b) == "trap"))) ||
        (!(al_truthy(&(xa_be_leaf_rw_r8_body_ok_p(ref_, b)))))) {
        sym("fail")
    } else {
        let rt0 = xa_be_leaf_rw_touched_res(ref_);
        let rt = if (tail(rt0).contains_key(bn) && al_truthy(&(head(rt0).get("tch-stale")))) {
            xa_be_leaf_rw_touched_res(map_put(map_put(head(rt0), "tch", None), "tch-stale", None))
        } else {
            rt0
        };
        let ref1 = head(rt);
        let tch = tail(rt);
        if tch.contains_key(bn) {
            sym("fail")
        } else {
            let had_out = pairp(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)));
            let r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), vec![sym("r8"), bn]));
            if al_truthy(&(had_out)) {
                map_put(r2, "tch-stale", true)
            } else {
                r2
            }
        }
    }
}

/// True when ref has at least one reachable block ending in `ret`.
pub fn xa_be_leaf_rw_has_ret_p(ref_: Val) -> Val {
    xa_be_leaf_rw_has_ret_ns(ref_, ref_.get("order"))
}

pub fn xa_be_leaf_rw_has_ret_ns(ref_: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else if (xa_be_leaf_rw_top(xa_be_leaf_rw_blk(ref_, head(ns))) == "ret") {
        true
    } else {
        xa_be_leaf_rw_has_ret_ns(ref_, tail(ns))
    }
}

/// True when block b contains at least one instruction not admitted by `xa-be-leaf-ub-inst-ok-an-p` or ends in a non-bail trap.
pub fn xa_be_leaf_rw_has_irred_p(ref_: Val, b: Val) -> Val {
    if ((xa_be_leaf_rw_top(b) == "trap") &&
            (!al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b)))))) {
        true
    } else {
        if (al_truthy(&(ref_.get("has-alloca"))) || (!ref_.get("ro").is_none())) {
            {
                let ra = xa_be_leaf_rw_an(ref_);
                xa_be_leaf_rw_any_irred_is(head(ra), tail(ra), xa_be_leaf_rb_name(b), xa_be_leaf_rb_insts(b))
            }
        } else {
            xa_be_leaf_rw_any_irred_is(ref_, sym("fail"), xa_be_leaf_rb_name(b), xa_be_leaf_rb_insts(b))
        }
    }
}

pub fn xa_be_leaf_rw_any_irred_is(ref_: Val, an: Val, bn: Val, is: Val) -> Val {
    if is.is_none() {
        None
    } else if al_truthy(&({
        let i = head(is);
        let a0 = (if (xa_be_leaf_rw_op(i) == "h.const") { xa_be_leaf_rw_arg(i, 0) } else { None });
        (
            (!(al_truthy(&(xa_be_leaf_ub_inst_ok_an_p(ref_, an, bn, i))))) &&
            (!(pairp(a0) && (al_eq(head(a0), sym("imm-nil")) || al_eq(head(a0), sym("imm-t")))))
        )
    })) {
        true
    } else {
        xa_be_leaf_rw_any_irred_is(ref_, an, bn, tail(is))
    }
}

/// (R8nc) Late Theorem-2 bailout of a non-entry (possibly non-cold) block bn strictly inside PRE (`touched-effect[bn] == false`):
/// replaces the whole block from its entry by `(trap "leaf_bail")` (zero instructions of bn execute before bailout), prunes
/// unreachable blocks, and requires at least one `ret` block to remain reachable so no degenerate all-bailout leaf is ever emitted.
pub fn xa_be_leaf_rw_r8nc(ref_: Val, bn: Val) -> Val {
    let ord = ref_.get("order");
    let b = (if (pairp(ord) && (!(bn == head(ord)))) { xa_be_leaf_rw_blk(ref_, bn) } else { None });
    if (b.is_none() || al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(b))))) {
        sym("fail")
    } else {
        let rt0 = xa_be_leaf_rw_touched_res(ref_);
        let rt = if (tail(rt0).contains_key(bn) && al_truthy(&(head(rt0).get("tch-stale")))) {
            xa_be_leaf_rw_touched_res(map_put(map_put(head(rt0), "tch", None), "tch-stale", None))
        } else {
            rt0
        };
        let ref1 = head(rt);
        let tch = tail(rt);
        if tch.contains_key(bn) {
            sym("fail")
        } else {
            let had_out = pairp(xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(b)));
            let r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), vec![sym("r8"), bn]));
            if (!al_truthy(&(xa_be_leaf_rw_has_ret_p(r2)))) {
                sym("fail")
            } else if al_truthy(&(had_out)) {
                map_put(r2, "tch-stale", true)
            } else {
                r2
            }
        }
    }
}

/// (R8edge) PRE-edge bailout on `br` terminator arm `slot` (1 or 2) of block `bn`: requires `touched[bn] == false` AND
/// `nonpre-blk[bn] == false` (zero memory/call/FP/unwitnessed-div effects on any path through the end of `bn`), redirects
/// arm `slot` to a fresh cold `(trap "leaf_bail")` block `<bn>_eb<slot>`, prunes dead blocks, and keeps >= 1 reachable `ret`.
pub fn xa_be_leaf_rw_r8edge(ref_: Val, bn: Val, slot: Val) -> Val {
    let b = xa_be_leaf_rw_blk(ref_, bn);
    let tm = (if al_truthy(&(b)) { xa_be_leaf_rb_term(b) } else { None });
    let ta = (if (al_truthy(&(b)) && (xa_be_leaf_rw_top(b) == "br")) { xa_air_term_args(tm) } else { None });
    let ok0 = (if al_truthy(&(b)) { (((slot == 1) || (slot == 2)) && (xa_list_len(ta) == 3)) } else { None });
    let tgt = (if al_truthy(&(ok0)) { nth(1, nth(slot, ta)) } else { None });
    let tb = (if al_truthy(&(tgt)) { xa_be_leaf_rw_blk(ref_, tgt) } else { None });
    let bail_bn = (if al_truthy(&(ok0)) { concat(bn, (if (slot == 1) { "_eb1" } else { "_eb2" })) } else { None });
    if ((!al_truthy(&(ok0))) ||
        tb.is_none() ||
        al_truthy(&(xa_be_leaf_rw_bail_term_p(xa_be_leaf_rb_term(tb)))) ||
        (!((xa_be_leaf_rw_blk(ref_, bail_bn)).is_none()))) {
        sym("fail")
    } else {
        let rt0 = xa_be_leaf_rw_touched_res(ref_);
        let rt = if (tail(rt0).contains_key(bn) && al_truthy(&(head(rt0).get("tch-stale")))) {
            xa_be_leaf_rw_touched_res(map_put(map_put(head(rt0), "tch", None), "tch-stale", None))
        } else {
            rt0
        };
        let ref1 = head(rt);
        let tch = tail(rt);
        let ra = (if tch.contains_key(bn) { None } else { xa_be_leaf_rw_an(ref1) });
        let ref2 = (if al_truthy(&(ra)) { head(ra) } else { ref1 });
        let an = (if al_truthy(&(ra)) { tail(ra) } else { sym("fail") });
        if (tch.contains_key(bn) ||
            al_eq(an, sym("fail")) ||
            al_truthy(&(xa_be_leaf_rw_nonpre_blk_at_p(ref2, an, bn, b)))) {
            sym("fail")
        } else {
            let bref = vec![sym("blk-ref"), bail_bn, None];
            let nta = if (slot == 1) {
                vec![nth(0, ta), bref, nth(2, ta)]
            } else {
                vec![nth(0, ta), nth(1, ta), bref]
            };
            let ntm = xa_air_mk_term("br", nta, xa_air_term_src(tm), xa_air_term_attrs(tm));
            let bblk = xa_be_leaf_rb_mk(bail_bn, None, None, xa_be_leaf_rw_bail_term(), vec!["cold"]);
            let r1 = map_put(xa_be_leaf_rw_put_blk(xa_be_leaf_rw_set_term(ref2, bn, ntm), bblk), "order", xa_append_fast(ref2.get("order"), vec![bail_bn]));
            let r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(r1, vec![sym("r8edge"), bail_bn]));
            if (!al_truthy(&(xa_be_leaf_rw_has_ret_p(r2)))) {
                sym("fail")
            } else {
                map_put(r2, "tch-stale", true)
            }
        }
    }
}

/// List of predecessor block names of `nm` from `ref`'s incremental `preds` index.
// local
fn xa_be_leaf_rw_preds(ref_: Val, nm: Val) -> Val {
    let pr = ref_.get("preds");
    if pr.contains_key(nm) {
        map_keys(pr.get(nm))
    } else {
        None
    }
}

/// Follow invariant/single-pred non-entry block-parameter copies on SSA var `v` up to `fuel` hops to canonicalize aliases.
// local
fn xa_be_leaf_rw_root_val(ref_: Val, v: Val, fuel: Val) -> Val {
    if ((fuel <= 0) || (!stringp(v))) {
        v
    } else {
        let dm = ref_.get("defm");
        let de = (if dm.contains_key(v) { dm.get(v) } else { None });
        let e0 = head(ref_.get("order"));
        let bn = if (pairp(de) && al_eq(tail(de), sym("param")) && (!(head(de) == e0))) {
            head(de)
        } else {
            None
        };
        let b = (if al_truthy(&(bn)) { xa_be_leaf_rw_blk(ref_, bn) } else { None });
        let ps = (if al_truthy(&(b)) { xa_be_leaf_rb_params(b) } else { None });
        let idx = (if al_truthy(&(ps)) { xa_be_leaf_rw_param_pos(ps, v, 0) } else { -1 });
        let prs = (if (idx >= 0) { xa_be_leaf_rw_preds(ref_, bn) } else { None });
        let nv = (if pairp(prs) { xa_be_leaf_rw_inv_param_src(ref_, bn, idx, v, prs, None) } else { None });
        if (al_truthy(&(nv)) && (!(nv == v))) {
            xa_be_leaf_rw_root_val(ref_, nv, al_wrap((fuel - 1)))
        } else {
            v
        }
    }
}

/// Sole non-self incoming SSA var at param `idx` of block `bn` across all predecessors `prs`, else nil.
// local
fn xa_be_leaf_rw_inv_param_src(ref_: Val, bn: Val, idx: Val, v: Val, prs: Val, cur: Val) -> Val {
    if prs.is_none() {
        cur
    } else {
        let pb = xa_be_leaf_rw_blk(ref_, head(prs));
        let refs = (if al_truthy(&(pb)) { xa_be_leaf_iv_term_refs(xa_be_leaf_rb_term(pb)) } else { None });
        let mref = (if al_truthy(&(refs)) { xa_be_leaf_rw_sole_bref(refs, bn, None) } else { None });
        let arg = if (al_truthy(&(mref)) && pairp(nth(2, mref)) && (idx < xa_list_len(nth(2, mref)))) {
            nth(idx, nth(2, mref))
        } else {
            None
        };
        let av = (if al_truthy(&(arg)) { xa_be_leaf_rw_vname(arg) } else { None });
        if av.is_none() {
            None
        } else if (av == v) {
            xa_be_leaf_rw_inv_param_src(ref_, bn, idx, v, tail(prs), cur)
        } else if (cur.is_none() || (cur == av)) {
            xa_be_leaf_rw_inv_param_src(ref_, bn, idx, v, tail(prs), av)
        } else {
            None
        }
    }
}

/// Index of parameter `v` in block parameter list `ps`, or -1.
// local
fn xa_be_leaf_rw_param_pos(ps: Val, v: Val, i: i64) -> Val {
    if ps.is_none() {
        -1
    } else if (xa_air_v_param_name(head(ps)) == v) {
        i
    } else {
        xa_be_leaf_rw_param_pos(tail(ps), v, al_wrap((i + 1)))
    }
}

/// Sole `blk-ref` in `refs` targeting `bn`, or nil when zero or multiple refs target `bn`.
// local
fn xa_be_leaf_rw_sole_bref(refs: Val, bn: Val, found: Val) -> Val {
    if refs.is_none() {
        found
    } else if (nth(1, head(refs)) == bn) {
        if al_truthy(&(found)) {
            None
        } else {
            xa_be_leaf_rw_sole_bref(tail(refs), bn, head(refs))
        }
    } else {
        xa_be_leaf_rw_sole_bref(tail(refs), bn, found)
    }
}

/// Canonical identity of a tagged fixnum word: `(l.val.bits v)` or `(l.shl v 3)` canonicalizes through root copies.
// local
fn xa_be_leaf_rw_word_id(ref_: Val, wn: Val) -> Val {
    let rw = xa_be_leaf_rw_root_val(ref_, wn, 8);
    let iv = xa_be_leaf_rw_dop(ref_, rw, "l.val.bits");
    let is = (if al_truthy(&(iv)) { None } else { xa_be_leaf_rw_dop(ref_, rw, "l.shl") });
    if (al_truthy(&(iv)) && al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(iv, 0))))) {
        cons(sym("vb"), xa_be_leaf_rw_root_val(ref_, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(iv, 0)), 8))
    } else if (al_truthy(&(is)) &&
        (xa_be_leaf_rw_arg(is, 1) == vec![sym("imm-i"), 3]) &&
        al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(is, 0))))) {
        cons(sym("shl3"), xa_be_leaf_rw_root_val(ref_, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(is, 0)), 8))
    } else {
        cons(sym("raw"), rw)
    }
}

/// True when `tgt` is a non-entry block whose every non-backedge predecessor is `dn` via `br` arm `slot` only.
// local
fn xa_be_leaf_rw_dom_arm_p(ref_: Val, an: Val, idom: Val, tgt: Val, dn: Val, slot: Val) -> Val {
    let ti = xa_be_leaf_iv_bidx(an, tgt);
    let db = xa_be_leaf_rw_blk(ref_, dn);
    let ta = if (al_truthy(&(db)) && (xa_be_leaf_rw_top(db) == "br")) {
        xa_air_term_args(xa_be_leaf_rb_term(db))
    } else {
        None
    };
    let o_slot = (if (slot == 1) { 2 } else { 1 });
    if al_truthy(&(ti)) {
        if (ti > 0) {
            if (!(tgt == head(ref_.get("order")))) {
                if al_truthy(&(ta)) {
                    if (nth(1, nth(slot, ta)) == tgt) {
                        if (!(nth(1, nth(o_slot, ta)) == tgt)) {
                            xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, xa_be_leaf_rw_preds(ref_, tgt))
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

/// Verify every predecessor in `prs` is either `dn` or dominated by `ti` (a loop backedge).
// local
fn xa_be_leaf_rw_dom_arm_preds_p(an: Val, idom: Val, ti: Val, dn: Val, prs: Val) -> Val {
    if prs.is_none() {
        true
    } else if (head(prs) == dn) {
        xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, tail(prs))
    } else {
        let pi = xa_be_leaf_iv_bidx(an, head(prs));
        if al_truthy(&(pi)) {
            if al_truthy(&(xa_be_leaf_iv_dom_p(idom, ti, pi))) {
                xa_be_leaf_rw_dom_arm_preds_p(an, idom, ti, dn, tail(prs))
            } else {
                None
            }
        } else {
            None
        }
    }
}

/// Return untagged var `u` when `wn = (l.shl u 3)` and `0 <= u <= 2^60 - 1` at `bn` (no shift wraparound), else nil.
// local
fn xa_be_leaf_rw_untag_of(ref_: Val, an: Val, bn: Val, wn: Val) -> Val {
    let i = xa_be_leaf_rw_dop(ref_, wn, "l.shl");
    let u = if (al_truthy(&(i)) && (xa_be_leaf_rw_arg(i, 1) == vec![sym("imm-i"), 3])) {
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(i, 0))
    } else {
        None
    };
    let uav = (if al_truthy(&(u)) { xa_be_leaf_rw_av(an, bn, vec![sym("var"), u]) } else { None });
    if (al_truthy(&(u)) &&
        vecp(uav) &&
        (xa_be_leaf_iv_lo(uav) >= 0) &&
        (xa_be_leaf_iv_hi(uav) <= 1152921504606846975)) {
        u
    } else {
        None
    }
}

/// Collect `(req-true . req-false)` `b1` sets implied by `b1` var `cn` being true (walking `l.ne ... 0`, `l.and`, `l.zext`, `l.eq ... 0`, `l.or`).
// local
fn xa_be_leaf_rw_req_b1(ref_: Val, wl: Val, rt: Val, rf: Val, fuel: Val) -> Val {
    if (wl.is_none() || (fuel <= 0)) {
        cons(rt, rf)
    } else {
        let it = head(wl);
        let mode = head(it);
        let nm = tail(it);
        let ins = xa_be_leaf_rw_dinst(ref_, nm);
        let op = (if al_truthy(&(ins)) { xa_be_leaf_rw_op(ins) } else { "" });
        if (al_eq(mode, sym("t1")) && rt.contains_key(nm)) {
            xa_be_leaf_rw_req_b1(ref_, tail(wl), rt, rf, fuel)
        } else if (al_eq(mode, sym("f1")) && rf.contains_key(nm)) {
            xa_be_leaf_rw_req_b1(ref_, tail(wl), rt, rf, fuel)
        } else if al_eq(mode, sym("t1")) {
            let rt1 = map_put(rt, nm, true);
            if ((op == "l.ne") &&
                (xa_be_leaf_rw_arg(ins, 1) == vec![sym("imm-i"), 0]) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt1, rf, al_wrap((fuel - 1)))
            } else if ((op == "l.eq") &&
                (xa_be_leaf_rw_arg(ins, 1) == vec![sym("imm-i"), 0]) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt1, rf, al_wrap((fuel - 1)))
            } else {
                xa_be_leaf_rw_req_b1(ref_, tail(wl), rt1, rf, al_wrap((fuel - 1)))
            }
        } else if al_eq(mode, sym("f1")) {
            xa_be_leaf_rw_req_b1(ref_, tail(wl), rt, map_put(rf, nm, true), al_wrap((fuel - 1)))
        } else if al_eq(mode, sym("nz")) {
            if ((op == "l.and") &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0)))) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(
                    cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))),
                    cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl))
                ), rt, rf, al_wrap((fuel - 1)))
            } else if ((op == "l.and") &&
                (xa_be_leaf_rw_arg(ins, 0) == vec![sym("imm-i"), 1]) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            } else if ((op == "l.and") &&
                (xa_be_leaf_rw_arg(ins, 1) == vec![sym("imm-i"), 1]) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("nz"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            } else if ((op == "l.zext") && al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("t1"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            } else {
                xa_be_leaf_rw_req_b1(ref_, tail(wl), rt, rf, al_wrap((fuel - 1)))
            }
        } else if al_eq(mode, sym("zr")) {
            if ((op == "l.or") &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0)))) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(
                    cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))),
                    cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl))
                ), rt, rf, al_wrap((fuel - 1)))
            } else if ((op == "l.or") &&
                (xa_be_leaf_rw_arg(ins, 0) == vec![sym("imm-i"), 0]) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            } else if ((op == "l.or") &&
                (xa_be_leaf_rw_arg(ins, 1) == vec![sym("imm-i"), 0]) &&
                al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("zr"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 0))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            } else if ((op == "l.zext") && al_truthy(&(xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))))) {
                xa_be_leaf_rw_req_b1(ref_, cons(cons(sym("f1"), xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ins, 1))), tail(wl)), rt, rf, al_wrap((fuel - 1)))
            } else {
                xa_be_leaf_rw_req_b1(ref_, tail(wl), rt, rf, al_wrap((fuel - 1)))
            }
        } else {
            xa_be_leaf_rw_req_b1(ref_, tail(wl), rt, rf, al_wrap((fuel - 1)))
        }
    }
}

/// True when `rt`/`rf` (proven true/false `b1` vars) prove `ovf(pw' + (nw' - 8)) == 0 && (pw' + (nw' - 8)) > 0`.
// local
fn xa_be_leaf_rw_req_has_sum_p(ref_: Val, rt_ks: Val, rf: Val, pid: Val, nid: Val) -> Val {
    if rt_ks.is_none() {
        None
    } else {
        let ci = xa_be_leaf_rw_dop(ref_, head(rt_ks), "l.gt");
        let rv = if (al_truthy(&(ci)) && (xa_be_leaf_rw_arg(ci, 1) == vec![sym("imm-i"), 0])) {
            xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
        } else {
            None
        };
        let ai = (if al_truthy(&(rv)) { xa_be_leaf_rw_dop(ref_, rv, "l.add.ovf") } else { None });
        let ds = (if al_truthy(&(ai)) { xa_air_inst_dsts(ai) } else { None });
        let o1 = if (al_truthy(&(ds)) && pairp(tail(ds)) && (xa_air_v_dst_name(head(ds)) == rv)) {
            xa_air_v_dst_name(nth(1, ds))
        } else {
            None
        };
        let a0 = (if al_truthy(&(o1)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 0)) } else { None });
        let a1 = (if al_truthy(&(o1)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ai, 1)) } else { None });
        let ok = if al_truthy(&(o1)) {
            if rf.contains_key(o1) {
                if al_truthy(&(a0)) {
                    if al_truthy(&(a1)) {
                        al_or(
                            if (xa_be_leaf_rw_word_id(ref_, a0) == pid) {
                                xa_be_leaf_rw_sub8_of_p(ref_, a1, nid)
                            } else {
                                None
                            },
                            || if (xa_be_leaf_rw_word_id(ref_, a1) == pid) {
                                xa_be_leaf_rw_sub8_of_p(ref_, a0, nid)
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
            } else {
                None
            }
        } else {
            None
        };
        if al_truthy(&(ok)) {
            true
        } else {
            xa_be_leaf_rw_req_has_sum_p(ref_, tail(rt_ks), rf, pid, nid)
        }
    }
}

/// True when `xn` is `(l.sub nw' (imm-i 8))` whose `nw'` matches word-id `nid`.
// local
fn xa_be_leaf_rw_sub8_of_p(ref_: Val, xn: Val, nid: Val) -> Val {
    let si = xa_be_leaf_rw_dop(ref_, xn, "l.sub");
    if al_truthy(&(si)) {
        if (xa_be_leaf_rw_arg(si, 1) == vec![sym("imm-i"), 8]) {
            {
                let n0 = xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0));
                (if al_truthy(&(n0)) { (xa_be_leaf_rw_word_id(ref_, n0) == nid) } else { None })
            }
        } else {
            None
        }
    } else {
        None
    }
}

/// Walk dominator chain from `cur` to find a strictly dominating `single-entry` true-arm `br` proving `ovf(pid + nid - 8) == 0 && > 0`.
// local
fn xa_be_leaf_rw_dom_ovf_ok_p(ref_: Val, an: Val, idom: Val, blks: Val, bi: Val, cur: Val, pid: Val, nid: Val, fuel: Val) -> Val {
    if ((fuel <= 0) || (!idom.contains_key(cur))) {
        None
    } else {
        let d = idom.get(cur);
        let dn = xa_air_blk_name(xa_air_v_blk_at(blks, d));
        let db = (if al_truthy(&(dn)) { xa_be_leaf_rw_blk(ref_, dn) } else { None });
        let ta = if (al_truthy(&(db)) && (xa_be_leaf_rw_top(db) == "br")) {
            xa_air_term_args(xa_be_leaf_rb_term(db))
        } else {
            None
        };
        let cn = (if al_truthy(&(ta)) { xa_be_leaf_rw_vname(head(ta)) } else { None });
        let t1 = (if al_truthy(&(ta)) { nth(1, nth(1, ta)) } else { None });
        let hit = if al_truthy(&(cn)) {
            if al_truthy(&(t1)) {
                if al_truthy(&(xa_be_leaf_rw_dom_arm_p(ref_, an, idom, t1, dn, 1))) {
                    if al_truthy(&({
                            let t1i = xa_be_leaf_iv_bidx(an, t1);
                            (if al_truthy(&(t1i)) { xa_be_leaf_iv_dom_p(idom, t1i, bi) } else { None })
                        })) {
                        {
                            let rq = xa_be_leaf_rw_req_b1(ref_, vec![cons(sym("t1"), cn)], HashMap::new(), HashMap::new(), 64);
                            xa_be_leaf_rw_req_has_sum_p(ref_, map_keys(head(rq)), tail(rq), pid, nid)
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
        if al_truthy(&(hit)) {
            true
        } else if (d == cur) {
            None
        } else {
            xa_be_leaf_rw_dom_ovf_ok_p(ref_, an, idom, blks, bi, d, pid, nid, al_wrap((fuel - 1)))
        }
    }
}

/// Return `word-id` of upper bound `nw` if `nw` has `Z(nw) = true` (multiple of 8) at `dn`, else nil.
// local
fn xa_be_leaf_rw_tag0_nid(ref_: Val, an: Val, dn: Val, nw: Val) -> Val {
    let nav = (if al_truthy(&(nw)) { xa_be_leaf_rw_av(an, dn, vec![sym("var"), nw]) } else { None });
    if (vecp(nav) && al_truthy(&(xa_be_leaf_iv_z(nav)))) {
        xa_be_leaf_rw_word_id(ref_, nw)
    } else {
        None
    }
}

/// Walk `idom` from `cur` to find a dominating strict upper bound `iw < nw` (or `iu < nw >> 3`) with `Z(nw) = true`.
// local
fn xa_be_leaf_rw_dom_lt_nid(ref_: Val, an: Val, idom: Val, blks: Val, bi: Val, cur: Val, iw: Val, iu: Val, fuel: Val) -> Val {
    if ((fuel <= 0) || (!idom.contains_key(cur))) {
        None
    } else {
        let d = idom.get(cur);
        let dn = xa_air_blk_name(xa_air_v_blk_at(blks, d));
        let db = (if al_truthy(&(dn)) { xa_be_leaf_rw_blk(ref_, dn) } else { None });
        let ta = if (al_truthy(&(db)) && (xa_be_leaf_rw_top(db) == "br")) {
            xa_air_term_args(xa_be_leaf_rb_term(db))
        } else {
            None
        };
        let cn = (if al_truthy(&(ta)) { xa_be_leaf_rw_vname(head(ta)) } else { None });
        let ci = (if al_truthy(&(cn)) { xa_be_leaf_rw_dinst(ref_, cn) } else { None });
        let cop = (if al_truthy(&(ci)) { xa_be_leaf_rw_op(ci) } else { "" });
        let t1 = (if al_truthy(&(ta)) { nth(1, nth(1, ta)) } else { None });
        let t2 = (if al_truthy(&(ta)) { nth(1, nth(2, ta)) } else { None });
        let t1i = (if al_truthy(&(t1)) { xa_be_leaf_iv_bidx(an, t1) } else { None });
        let t2i = (if al_truthy(&(t2)) { xa_be_leaf_iv_bidx(an, t2) } else { None });
        let in_t = if al_truthy(&(t1i)) {
            if al_truthy(&(xa_be_leaf_rw_dom_arm_p(ref_, an, idom, t1, dn, 1))) {
                xa_be_leaf_iv_dom_p(idom, t1i, bi)
            } else {
                None
            }
        } else {
            None
        };
        let in_f = if al_truthy(&(t2i)) {
            if al_truthy(&(xa_be_leaf_rw_dom_arm_p(ref_, an, idom, t2, dn, 2))) {
                xa_be_leaf_iv_dom_p(idom, t2i, bi)
            } else {
                None
            }
        } else {
            None
        };
        let a0 = (if al_truthy(&(ci)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) } else { None });
        let a1 = (if al_truthy(&(ci)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) } else { None });
        let ub = (if (al_truthy(&(a0)) &&
            al_truthy(&(a1)) &&
            ((al_truthy(&(in_t)) && (cop == "l.lt")) || (al_truthy(&(in_f)) && (cop == "l.ge")))) { (if (a0 == iw) { xa_be_leaf_rw_tag0_nid(ref_, an, dn, a1) } else { (if (al_truthy(&(iu)) && (a0 == iu)) { {
            let si = xa_be_leaf_rw_dop(ref_, xa_be_leaf_rw_root_val(ref_, a1, 8), "l.sar");
            if (al_truthy(&(si)) && (xa_be_leaf_rw_arg(si, 1) == vec![sym("imm-i"), 3])) {
                xa_be_leaf_rw_tag0_nid(ref_, an, dn, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)))
            } else {
                None
            }
        } } else { None }) }) } else { (if (al_truthy(&(a0)) &&
            al_truthy(&(a1)) &&
            ((al_truthy(&(in_t)) && (cop == "l.gt")) || (al_truthy(&(in_f)) && (cop == "l.le")))) { (if (a1 == iw) { xa_be_leaf_rw_tag0_nid(ref_, an, dn, a0) } else { (if (al_truthy(&(iu)) && (a1 == iu)) { {
            let si = xa_be_leaf_rw_dop(ref_, xa_be_leaf_rw_root_val(ref_, a0, 8), "l.sar");
            if (al_truthy(&(si)) && (xa_be_leaf_rw_arg(si, 1) == vec![sym("imm-i"), 3])) {
                xa_be_leaf_rw_tag0_nid(ref_, an, dn, xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)))
            } else {
                None
            }
        } } else { None }) }) } else { None }) });
        if (!ub.is_none()) {
            ub
        } else if (d == cur) {
            None
        } else {
            xa_be_leaf_rw_dom_lt_nid(ref_, an, idom, blks, bi, d, iw, iu, al_wrap((fuel - 1)))
        }
    }
}

/// Prove `br (l.gt (l.add pw iw) 0)` statically true when `0 < pw`, `0 <= iw < nw` (all tag0), and a dominating dispatch proved `pw + nw - 8` non-overflowing > 0.
// local
fn xa_be_leaf_rw_r1_dom_sum_p(ref_: Val, an: Val, bi: Val, bn: Val, b: Val) -> Val {
    let ta = xa_air_term_args(xa_be_leaf_rb_term(b));
    let cn = xa_be_leaf_rw_vname(head(ta));
    let ci = (if al_truthy(&(cn)) { xa_be_leaf_rw_dop(ref_, cn, "l.gt") } else { None });
    let sv = if (al_truthy(&(ci)) && (xa_be_leaf_rw_arg(ci, 1) == vec![sym("imm-i"), 0])) {
        xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0))
    } else {
        None
    };
    let si = (if al_truthy(&(sv)) { xa_be_leaf_rw_dop(ref_, sv, "l.add") } else { None });
    let x0 = (if al_truthy(&(si)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 0)) } else { None });
    let x1 = (if al_truthy(&(si)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(si, 1)) } else { None });
    if (!(al_truthy(&(x0)) && al_truthy(&(x1)))) {
        None
    } else {
        let av0 = xa_be_leaf_rw_av(an, bn, vec![sym("var"), x0]);
        let av1 = xa_be_leaf_rw_av(an, bn, vec![sym("var"), x1]);
        let ok0 = if vecp(av0) {
            if al_truthy(&(xa_be_leaf_iv_z(av0))) {
                (if vecp(av1) { xa_be_leaf_iv_z(av1) } else { None })
            } else {
                None
            }
        } else {
            None
        };
        let idom = an.get("idom");
        let blks = an.get("cfg").get("blks");
        if al_truthy(&(ok0)) {
            al_or(
                if (xa_be_leaf_iv_lo(av0) > 0) {
                    if (xa_be_leaf_iv_lo(av1) >= 0) {
                        {
                            let nid = xa_be_leaf_rw_dom_lt_nid(ref_, an, idom, blks, bi, bi, x1, xa_be_leaf_rw_untag_of(ref_, an, bn, x1), 64);
                            if al_truthy(&(nid)) {
                                xa_be_leaf_rw_dom_ovf_ok_p(ref_, an, idom, blks, bi, bi, xa_be_leaf_rw_word_id(ref_, x0), nid, 64)
                            } else {
                                None
                            }
                        }
                    } else {
                        None
                    }
                } else {
                    None
                },
                || if (xa_be_leaf_iv_lo(av1) > 0) {
                    if (xa_be_leaf_iv_lo(av0) >= 0) {
                        {
                            let nid = xa_be_leaf_rw_dom_lt_nid(ref_, an, idom, blks, bi, bi, x0, xa_be_leaf_rw_untag_of(ref_, an, bn, x0), 64);
                            if al_truthy(&(nid)) {
                                xa_be_leaf_rw_dom_ovf_ok_p(ref_, an, idom, blks, bi, bi, xa_be_leaf_rw_word_id(ref_, x1), nid, 64)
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
            )
        } else {
            None
        }
    }
}

/// Normalized trap kind of terminator `tm` (string), or `nil` when `tm` is not a trap or has no valid kind.
pub fn xa_be_leaf_rw_trap_kind(tm: Val) -> Val {
    if (xa_air_term_op(tm).to_string() == "trap") {
        let as_ = xa_air_term_args(tm);
        if pairp(as_) {
            xa_air_v_trap_kind_norm(head(as_))
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `tm` is a non-bail, non-`div0` AIR `trap` terminator eligible for `R8e` read-only cold-error outlining
/// (`"div0"` stays strictly under `R8` so division-after-read witnesses remain fail-closed).
pub fn xa_be_leaf_rw_r8e_trap_p(tm: Val) -> Val {
    let k = xa_be_leaf_rw_trap_kind(tm);
    (stringp(k) && ((!(k == "leaf_bail")) && (!(k == "div0"))))
}

/// True when block b is a terminal cold error/panic/trap block (zero outgoing CFG edges back to normal execution):
/// rejects `"leaf_bail"` and `"div0"` up front; when `b`'s final instruction is `call.rt`, unconditionally requires
/// the callee to be in the cold non-div0 error allowlist (regardless of whether `b` ends in `trap` or `ret`);
/// otherwise requires a non-bail, non-`div0` `(trap ...)` terminator (e.g. `(error "msg")` or bare `(trap bounds)`).
pub fn xa_be_leaf_rw_r8e_blk_ok_p(ref_: Val, b: Val) -> Val {
    let tm = xa_be_leaf_rb_term(b);
    let top = xa_be_leaf_rw_top(b);
    let tk = xa_be_leaf_rw_trap_kind(tm);
    let is = xa_be_leaf_rb_insts(b);
    let last_i = (if pairp(is) { xa_be_leaf_last(is) } else { None });
    let call_p = (if al_truthy(&(last_i)) { (xa_be_leaf_rw_op(last_i) == "call.rt") } else { None });
    let rs = (if al_truthy(&(call_p)) { xa_be_leaf_rw_rt_sym(last_i) } else { "" });
    if (!al_truthy(&(xa_be_leaf_rw_bail_term_p(tm)))) {
        if (!(tk == "div0")) {
            if al_truthy(&(xa_be_leaf_rw_local_defs_p(ref_, b))) {
                if al_truthy(&(xa_be_leaf_rw_r8_body_ok_p(ref_, b))) {
                    if al_truthy(&(call_p)) {
                        if ((top == "trap") || (top == "ret")) {
                            xa_set_has(
                                rs,
                                " rt_error rt_err_user rt_err_type rt_err_not_num rt_err_not_str rt_err_i64_msg rt_prim_oob rt_prim_oob_val rt_ffi_trap_msg rt_ffi_err_int_ovf rt_ffi_sb_cap_val rt_ffi_sb_cap_i64 rt_w1d_err_not_num_val rt_w1d_err_vsz_val rt_w1d_err_not_i32v_val rt_w1d_err_not_i64v_val rt_w1d_err_not_u8v_val rt_w1d_err_not_f64v_val rt_w1d_err_i32_rng_val "
                            )
                        } else {
                            None
                        }
                    } else {
                        xa_be_leaf_rw_r8e_trap_p(tm)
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

/// (R8e) Read-only terminal cold-error outlining: rewrites a non-entry terminal error/trap block `bn` with
/// `wr-touched[bn] == false` (zero foreign stores, zero `l.memcpy`, zero FP ops, zero `l.popcnt`, zero unwitnessed
/// divisions, and zero calls on any path from entry; only pure ALU, constant-offset private stack scratch, and
/// read-only integer loads may precede it) to `(trap "leaf_bail")`, recording `bn` in `"ro-err-blks"` for per-exit
/// AIR and dual-label MIR verification. Never touches `R6` return checks or value-returning fallbacks.
pub fn xa_be_leaf_rw_r8e(ref_: Val, bn: Val) -> Val {
    let ord = ref_.get("order");
    let b = (if (pairp(ord) && (!(bn == head(ord)))) { xa_be_leaf_rw_blk(ref_, bn) } else { None });
    if (b.is_none() || (!(al_truthy(&(xa_be_leaf_rw_r8e_blk_ok_p(ref_, b)))))) {
        sym("fail")
    } else {
        let rt = xa_be_leaf_rw_touched_core(ref_, true);
        let ref1 = head(rt);
        let wt = tail(rt);
        if wt.contains_key(bn) {
            sym("fail")
        } else {
            let r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), vec![sym("r8"), bn]));
            if (!al_truthy(&(xa_be_leaf_rw_has_ret_p(r2)))) {
                sym("fail")
            } else {
                xa_be_leaf_rw_dirty(map_put(r2, "ro-err-blks", map_put(r2.get("ro-err-blks"), bn, true)))
            }
        }
    }
}

/// True when runtime symbol `rs` is a scalar FFI read/write/ptr-add fallback (must be proved by R1/R3/R3w or
/// remain strict `R8` under Theorem 2 Test #5, never outlined by `R8ncro`).
pub fn xa_be_leaf_rw_scalar_ffi_fb_p(rs: Val) -> Val {
    if (rs.len() > 11) {
        if al_truthy(&(string_eq_at(rs, 0, "rt_ffi_"))) {
            xa_set_has(
                rs,
                " rt_ffi_read_u8 rt_ffi_read_u16 rt_ffi_read_i32 rt_ffi_read_u32 rt_ffi_read_u32_be rt_ffi_read_i64 rt_ffi_read_i64_fx rt_ffi_read_u64 rt_ffi_read_u64_be rt_ffi_read_f32 rt_ffi_read_f64 rt_ffi_read_f32_u rt_ffi_read_f64_u rt_ffi_write_u8 rt_ffi_write_u16 rt_ffi_write_i32 rt_ffi_write_u32_be rt_ffi_write_i64 rt_ffi_write_u64_be rt_ffi_write_f32 rt_ffi_write_f64 rt_ffi_write_f32_u rt_ffi_write_f64_u rt_ffi_ptr_add "
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// True when decoded runtime callee name `rs` is `rt_div_zero` or a scalar FFI fallback.
pub fn xa_be_leaf_rw_excl_rt_p(rs: Val) -> Val {
    if stringp(rs) {
        (if (rs == "rt_div_zero") { true } else { xa_be_leaf_rw_scalar_ffi_fb_p(rs) })
    } else {
        None
    }
}

/// True when instruction list `is` contains a scalar FFI fallback call or `rt_div_zero` (any `xa-air-v-callee-name` encoding).
pub fn xa_be_leaf_rw_has_excl_call_p(is: Val) -> Val {
    if is.is_none() {
        None
    } else if ((xa_be_leaf_rw_op(head(is)) == "call.rt") &&
        al_truthy(&(xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_inst_args(head(is))))))) {
        true
    } else {
        xa_be_leaf_rw_has_excl_call_p(tail(is))
    }
}

/// True when terminator `tm` is an `R8ncro`-excluded `"div0"` trap or `tailcall.rt` targeting `rt_div_zero`/scalar FFI.
pub fn xa_be_leaf_rw_excl_term_p(tm: Val) -> Val {
    if (xa_be_leaf_rw_trap_kind(tm) == "div0") {
        true
    } else {
        if (xa_air_term_op(tm).to_string() == "tailcall.rt") {
            xa_be_leaf_rw_excl_rt_p(xa_air_v_callee_name(xa_air_term_args(tm)))
        } else {
            None
        }
    }
}

/// True when block `b` carries an `R8ncro`-excluded `div0` trap, `rt_div_zero`, or scalar FFI fallback call/tailcall.
pub fn xa_be_leaf_rw_r8ncro_excl_blk_p(b: Val) -> Val {
    if al_truthy(&(b)) {
        al_or(
            xa_be_leaf_rw_excl_term_p(xa_be_leaf_rb_term(b)),
            || xa_be_leaf_rw_has_excl_call_p(xa_be_leaf_rb_insts(b))
        )
    } else {
        None
    }
}

/// Collect into `acc` (`bn -> t`) every block in `order` carrying an `R8ncro`-excluded `div0`/scalar-FFI site.
pub fn xa_be_leaf_rw_excl_blks(ref_: Val, order: Val, acc: Val) -> Val {
    if order.is_none() {
        acc
    } else {
        let bn = head(order);
        let b = xa_be_leaf_rw_blk(ref_, bn);
        xa_be_leaf_rw_excl_blks(ref_, tail(order), (if al_truthy(&(xa_be_leaf_rw_r8ncro_excl_blk_p(b))) { map_put(acc, bn, true) } else { acc }))
    }
}

/// Propagate `"r8ncro-excl"` across a block split (`bn` -> prefix `bn` + continuation `cn` in `R9g`/`R5aloop`/`R17`).
pub fn xa_be_leaf_rw_excl_split(ref_: Val, bn: Val, cn: Val) -> Val {
    let ex = ref_.get("r8ncro-excl");
    if (!(mapp(ex) && al_truthy(&(ex.get(bn))))) {
        ref_
    } else {
        let bk = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(ref_, bn));
        let ck = xa_be_leaf_rw_r8ncro_excl_blk_p(xa_be_leaf_rw_blk(ref_, cn));
        map_put(ref_, "r8ncro-excl", map_put(map_put(ex, bn, (if al_truthy(&(bk)) { true } else { None })), cn, (if (al_truthy(&(ck)) || (!al_truthy(&(bk)))) { true } else { None })))
    }
}

/// True when any active block name in `ex` (`bn -> t`) has been deleted from `ref`.
pub fn xa_be_leaf_rw_excl_missing_p(ref_: Val, ex: Val) -> Val {
    if (!mapp(ex)) {
        None
    } else {
        xa_be_leaf_rw_excl_missing_ks(ref_, ex, map_keys(ex))
    }
}

pub fn xa_be_leaf_rw_excl_missing_ks(ref_: Val, ex: Val, ks: Val) -> Val {
    if ks.is_none() {
        None
    } else if (al_truthy(&(ex.get(head(ks)))) && (xa_be_leaf_rw_blk(ref_, head(ks))).is_none()) {
        true
    } else {
        xa_be_leaf_rw_excl_missing_ks(ref_, ex, tail(ks))
    }
}

/// (R8ncro) Read-only general cold-arm bailout: rewrites a non-entry block `bn` with `wr-touched[bn] == false`
/// (only pure ALU, constant-offset private stack scratch, and read-only GPR integer loads may precede `bn`; zero
/// foreign stores, `l.memcpy`, FP ops, `l.popcnt`, unwitnessed divisions, or calls) to `(trap "leaf_bail")` and
/// records `bn` in `"ro-err-blks"` for per-exit AIR and dual-label MIR 3-state lattice verification. Unconditionally
/// refuses any block (or pruned dominated subgraph) containing `"div0"`, `rt_div_zero`, or a scalar FFI fallback,
/// and unions all live excluded block names into `"r8ncro-excl"` so downstream replay/shared-prefix steps reject
/// any transitive pruning of excluded blocks across resumed rounds.
pub fn xa_be_leaf_rw_r8nc_ro(ref_: Val, bn: Val) -> Val {
    let ord = ref_.get("order");
    let b = (if (pairp(ord) && (!(bn == head(ord)))) { xa_be_leaf_rw_blk(ref_, bn) } else { None });
    let tm = (if al_truthy(&(b)) { xa_be_leaf_rb_term(b) } else { None });
    if (b.is_none() ||
        al_truthy(&(xa_be_leaf_rw_bail_term_p(tm))) ||
        al_truthy(&(xa_be_leaf_rw_r8ncro_excl_blk_p(b)))) {
        sym("fail")
    } else {
        let rt = xa_be_leaf_rw_touched_core(ref_, true);
        let ref1 = head(rt);
        let wt = tail(rt);
        if wt.contains_key(bn) {
            sym("fail")
        } else {
            let ex0 = ref1.get("r8ncro-excl");
            let ex1 = xa_be_leaf_rw_excl_blks(ref1, ref1.get("order"), (if mapp(ex0) { ex0 } else { HashMap::new() }));
            let r2 = xa_be_leaf_rw_prune(xa_be_leaf_rw_log(xa_be_leaf_rw_put_blk(ref1, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), None, xa_be_leaf_rw_bail_term(), xa_be_leaf_rb_attrs(b))), vec![sym("r8"), bn]));
            if ((!al_truthy(&(xa_be_leaf_rw_has_ret_p(r2)))) ||
                al_truthy(&(xa_be_leaf_rw_excl_missing_p(r2, ex1)))) {
                sym("fail")
            } else {
                xa_be_leaf_rw_dirty(map_put(map_put(r2, "ro-err-blks", map_put(r2.get("ro-err-blks"), bn, true)), "r8ncro-excl", ex1))
            }
        }
    }
}

/// Exact Castagnoli (0x82F63B78 = 2197175160) 256-entry CRC32C table as an immutable `.rodata` `'i32v` entry.
pub fn xa_be_leaf_crc32c_loop(i: Val, c: Val, k: Val, acc: Val) -> Val {
    if (k > 0) {
        xa_be_leaf_crc32c_loop(i, ((c >> 1) ^ (if ((c & 1) == 1) { 2197175160 } else { 0 })), al_wrap((k - 1)), acc)
    } else if (i >= 256) {
        vec![sym("i32v"), 256, reverse(acc)]
    } else {
        xa_be_leaf_crc32c_loop(al_wrap((i + 1)), al_wrap((i + 1)), 8, cons(c, acc))
    }
}

/// Instruction-list effect trace for R17 replay logging.
pub fn xa_be_leaf_rw_r17_is_effs(is: Val, acc: Val) -> Val {
    if is.is_none() {
        reverse(acc)
    } else if al_truthy(&(xa_be_leaf_rw_effect_op_p(xa_be_leaf_rw_op(head(is))))) {
        xa_be_leaf_rw_r17_is_effs(tail(is), cons(cons(xa_be_leaf_rw_op(head(is)), xa_be_leaf_rw_d0(head(is))), acc))
    } else {
        xa_be_leaf_rw_r17_is_effs(tail(is), acc)
    }
}

/// AV of `o` at `bn`, meeting with the refined AV of `w` when `o = (l.fix.word w)` with `Z(w)` (same 64-bit word).
pub fn xa_be_leaf_rw_r17_av(ref_: Val, an: Val, bn: Val, o: Val) -> Val {
    let a0 = xa_be_leaf_rw_av(an, bn, o);
    let fi = xa_be_leaf_rw_dop(ref_, xa_be_leaf_rw_vname(o), "l.fix.word");
    let wo = (if al_truthy(&(fi)) { xa_be_leaf_rw_arg(fi, 0) } else { None });
    let a1 = (if al_truthy(&(wo)) { xa_be_leaf_rw_av(an, bn, wo) } else { None });
    if (vecp(a0) && vecp(a1) && al_truthy(&(xa_be_leaf_iv_z(a1)))) {
        xa_be_leaf_iv_meet(a0, a1)
    } else {
        a0
    }
}

/// Shared bounds & AIR-builder helpers for R17 expansions (each expansion uses one fresh prefix `p` from `fresh`).
pub fn xa_be_leaf_rw_r17_avs(ref_: Val, an: Val, bn: Val, xs: Val, acc: Val) -> Val {
    if xs.is_none() {
        reverse(acc)
    } else {
        xa_be_leaf_rw_r17_avs(ref_, an, bn, tail(xs), cons(xa_be_leaf_rw_r17_av(ref_, an, bn, head(xs)), acc))
    }
}

pub fn xa_be_leaf_rw_r17_fix_in_p(av: Val, lo: Val, hi: Val) -> Val {
    if vecp(av) {
        if al_truthy(&(xa_be_leaf_iv_z(av))) {
            ((xa_be_leaf_iv_lo(av) >= lo) && (xa_be_leaf_iv_hi(av) <= hi))
        } else {
            None
        }
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_r17_span_ok_p(ap: Val, ao: Val, anv: Val) -> Val {
    if al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(ap, 8, (xa_be_leaf_iv_smax() - 2147483656)))) {
        if al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(ao, 0, 2147483648))) {
            if al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(anv, 0, 2147483648))) {
                (((xa_be_leaf_iv_hi(ap) + xa_be_leaf_iv_hi(ao)) + xa_be_leaf_iv_hi(anv)) <= (xa_be_leaf_iv_smax() - 8))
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

/// Compact R17 template interpreter: `(d op . args)` defaults dst type to `"i64"` (use `b1`/`val`/`ptr`/`i8`/`i32`
/// shorthand opcodes `vb`/`fw`/`i2p`/`ld8`/`ld32`/`ld64`/`st8`/`st64`/`st64m`/`z64`/`t8`/`hc`/`crt`/`+`/`-`/`*`/`&`/`|`/`^`/`~`/`<<`/`>>`/`>>s`/`==`/`!=`/`<`/`<=`/`>`/`>=`/`u<`/`u<=`/`u>`/`u>=`/`ctz`/`neg`)
/// so all 14 R17 templates fit in ~3.5 KiB total in `.data` with 0 B static cons `.bss`.
pub fn xa_be_leaf_rw_r17_eas(p: Val, env: Val, as_: Val, acc: Val) -> Val {
    if as_.is_none() {
        reverse(acc)
    } else {
        let a = head(as_);
        xa_be_leaf_rw_r17_eas(p, env, tail(as_), cons(
            (if numberp(a) { vec![sym("imm-i"), a] } else { (if stringp(a) { vec![sym("var"), concat(p, a)] } else { (if al_eq(a, true) { vec![sym("imm-t")] } else { (if al_eq(a, None) { vec![sym("imm-nil")] } else { (if symbolp(a) { {
                let __xar_case_k = a;
                if __xar_case_k == sym("kp1") {
                    vec![sym("imm-i"), -7046029288634856825]
                } else if __xar_case_k == sym("kp2") {
                    vec![sym("imm-i"), -4417276706812531889]
                } else if __xar_case_k == sym("kp3") {
                    vec![sym("imm-i"), 1609587929392839161]
                } else if __xar_case_k == sym("kp4") {
                    vec![sym("imm-i"), -8796714831421723037]
                } else if __xar_case_k == sym("kp5") {
                    vec![sym("imm-i"), 2870177450012600261]
                } else if __xar_case_k == sym("km01") {
                    vec![sym("imm-i"), 72340172838076673]
                } else if __xar_case_k == sym("km80") {
                    vec![sym("imm-i"), -9187201950435737472]
                } else {
                    if env.contains_key(a) {
                        env.get(a)
                    } else {
                        vec![sym("var"), concat(p, a.to_string())]
                    }
                }
            } } else { (if al_eq(head(a), sym("ty")) { vec![sym("imm-type"), (nth(1, a)).to_string()] } else { (if al_eq(head(a), sym("sym")) { vec![sym("imm-sym"), (nth(1, a)).to_string()] } else { vec![sym("imm-data"), (nth(1, a)).to_string()] }) }) }) }) }) }) }),
            acc
        ))
    }
}

/// Decode compact R17 op alias `s` to AIR-L opcode string (zero static cons pairs in `.data`).
pub fn xa_be_leaf_rw_r17_op(s: Val) -> Val {
    let __xar_case_k = s;
    if __xar_case_k == sym("vb") {
        "l.val.bits"
    } else if __xar_case_k == sym("fw") {
        "l.fix.word"
    } else if __xar_case_k == sym("i2p") {
        "l.i64.to.ptr"
    } else if __xar_case_k == sym("hc") {
        "h.const"
    } else if __xar_case_k == sym("crt") || __xar_case_k == sym("crti") {
        "call.rt"
    } else if __xar_case_k == sym("+") {
        "l.add"
    } else if __xar_case_k == sym("-") {
        "l.sub"
    } else if __xar_case_k == sym("*") {
        "l.mul"
    } else if __xar_case_k == sym("&") {
        "l.and"
    } else if __xar_case_k == sym("bor") {
        "l.or"
    } else if __xar_case_k == sym("^") {
        "l.xor"
    } else if __xar_case_k == sym("~") {
        "l.not"
    } else if __xar_case_k == sym("neg") {
        "l.neg"
    } else if __xar_case_k == sym("<<") {
        "l.shl"
    } else if __xar_case_k == sym(">>") {
        "l.shr"
    } else if __xar_case_k == sym(">>s") {
        "l.sar"
    } else if __xar_case_k == sym("ctz") {
        "l.ctz"
    } else if __xar_case_k == sym("z64") {
        "l.zext"
    } else if __xar_case_k == sym("t8") {
        "l.trunc"
    } else if __xar_case_k == sym("==") {
        "l.eq"
    } else if __xar_case_k == sym("!=") {
        "l.ne"
    } else if __xar_case_k == sym("<") {
        "l.lt"
    } else if __xar_case_k == sym("<=") {
        "l.le"
    } else if __xar_case_k == sym(">") {
        "l.gt"
    } else if __xar_case_k == sym(">=") {
        "l.ge"
    } else if __xar_case_k == sym("u<") {
        "l.ult"
    } else if __xar_case_k == sym("u<=") {
        "l.ule"
    } else if __xar_case_k == sym("u>") {
        "l.ugt"
    } else if __xar_case_k == sym("u>=") {
        "l.uge"
    } else if __xar_case_k == sym("ld8") || __xar_case_k == sym("ld32") || __xar_case_k == sym("ld64") {
        "l.loadx"
    } else if __xar_case_k == sym("st8") || __xar_case_k == sym("st64") {
        "l.storex"
    } else if __xar_case_k == sym("st64m") {
        "l.store"
    } else {
        None
    }
}

pub fn xa_be_leaf_rw_r17_eis(p: Val, env: Val, ss: Val, acc: Val) -> Val {
    if ss.is_none() {
        reverse(acc)
    } else {
        let s = head(ss);
        let d = nth(0, s);
        let so = nth(1, s);
        if al_eq(so, sym("rol")) {
            let dn = concat(p, d.to_string());
            let xv = head(xa_be_leaf_rw_r17_eas(p, env, vec![nth(2, s)], None));
            let k = nth(3, s);
            let i0 = xa_be_leaf_rw_mk(concat(dn, "a"), "i64", "l.shl", vec![xv, vec![sym("imm-i"), k]]);
            let i1 = xa_be_leaf_rw_mk(concat(dn, "b"), "i64", "l.shr", vec![xv, vec![sym("imm-i"), al_wrap((64 - k))]]);
            let i2 = xa_be_leaf_rw_mk(
                dn,
                "i64",
                "l.or",
                vec![vec![sym("var"), concat(dn, "a")], vec![sym("var"), concat(dn, "b")]]
            );
            xa_be_leaf_rw_r17_eis(p, env, tail(ss), cons(i2, cons(i1, cons(i0, acc))))
        } else {
            let mop = xa_be_leaf_rw_r17_op(so);
            let op = (if al_truthy(&(mop)) { mop } else { (nth(2, s)).to_string() });
            let ty = if mop.is_none() {
                so.to_string()
            } else {
                {
                    let __xar_case_k = so;
                    if __xar_case_k == sym("fw") || __xar_case_k == sym("hc") || __xar_case_k == sym("crt") {
                        "val"
                    } else if __xar_case_k == sym("i2p") {
                        "ptr"
                    } else if __xar_case_k == sym("t8") || __xar_case_k == sym("ld8") {
                        "i8"
                    } else if __xar_case_k == sym("ld32") {
                        "i32"
                    } else if __xar_case_k == sym("==") || __xar_case_k == sym("!=") || __xar_case_k == sym("<") || __xar_case_k == sym("<=") || __xar_case_k == sym(">") || __xar_case_k == sym(">=") || __xar_case_k == sym("u<") || __xar_case_k == sym("u<=") || __xar_case_k == sym("u>") || __xar_case_k == sym("u>=") {
                        "b1"
                    } else {
                        "i64"
                    }
                }
            };
            let eas0 = xa_be_leaf_rw_r17_eas(p, env, (if al_truthy(&(mop)) { tail(tail(s)) } else { tail(tail(tail(s))) }), None);
            let eas = (if (al_truthy(&({
                    let __xar_case_k = so;
                    if __xar_case_k == sym("ld8") || __xar_case_k == sym("ld32") || __xar_case_k == sym("ld64") {
                        true
                    } else {
                        None
                    }
                })) &&
                (xa_list_len(eas0) == 2)) { xa_append_fast(eas0, vec![vec![sym("imm-i"), 1], vec![sym("imm-i"), 0]]) } else { (if (al_truthy(&({
                    let __xar_case_k = so;
                    if __xar_case_k == sym("st8") || __xar_case_k == sym("st64") {
                        true
                    } else {
                        None
                    }
                })) &&
                (xa_list_len(eas0) == 3)) { vec![nth(0, eas0), nth(1, eas0), vec![sym("imm-i"), 1], vec![sym("imm-i"), 0], nth(2, eas0)] } else { eas0 }) });
            let as_ = {
                let __xar_case_k = so;
                if __xar_case_k == sym("z64") || __xar_case_k == sym("ld64") || __xar_case_k == sym("st64") || __xar_case_k == sym("st64m") {
                    cons(vec![sym("imm-type"), "i64"], eas)
                } else if __xar_case_k == sym("ld32") {
                    cons(vec![sym("imm-type"), "i32"], eas)
                } else if __xar_case_k == sym("t8") || __xar_case_k == sym("ld8") || __xar_case_k == sym("st8") {
                    cons(vec![sym("imm-type"), "i8"], eas)
                } else {
                    eas
                }
            };
            xa_be_leaf_rw_r17_eis(p, env, tail(ss), cons(
                (if d.is_none() { xa_air_mk_inst(None, op, as_, None, None, None) } else { (if (op == "l.i64.to.ptr") { xa_air_mk_inst(
                    vec![vec![concat(p, d.to_string()), "ptr"]],
                    op,
                    as_,
                    None,
                    None,
                    vec![vec!["cap", "ffi"]]
                ) } else { xa_be_leaf_rw_mk(concat(p, d.to_string()), ty, op, as_) }) }),
                acc
            ))
        }
    }
}

pub fn xa_be_leaf_rw_r17_etm(p: Val, env: Val, tm: Val) -> Val {
    if al_eq(head(tm), sym("j")) {
        xa_air_mk_term(
            "jump",
            vec![
                vec![
                    sym("blk-ref"),
                    concat(p, (nth(1, tm)).to_string()),
                    xa_be_leaf_rw_r17_eas(p, env, nth(2, tm), None)
                ]
            ],
            None,
            None
        )
    } else {
        xa_air_mk_term(
            "br",
            vec![
                vec![sym("var"), concat(p, (nth(1, tm)).to_string())],
                vec![
                    sym("blk-ref"),
                    concat(p, (nth(2, tm)).to_string()),
                    xa_be_leaf_rw_r17_eas(p, env, nth(3, tm), None)
                ],
                vec![
                    sym("blk-ref"),
                    concat(p, (nth(4, tm)).to_string()),
                    xa_be_leaf_rw_r17_eas(p, env, nth(5, tm), None)
                ]
            ],
            None,
            None
        )
    }
}

/// Instantiate R17 template block parameter list `ps` under fresh prefix `p` (defaulting untyped params to `i64`).
pub fn xa_be_leaf_rw_r17_eps(p: Val, ps: Val, acc: Val) -> Val {
    if ps.is_none() {
        reverse(acc)
    } else {
        let e = head(ps);
        xa_be_leaf_rw_r17_eps(p, tail(ps), cons(
            if pairp(e) {
                vec![concat(p, head(e).to_string()), (nth(1, e)).to_string(), None]
            } else {
                vec![concat(p, e.to_string()), "i64", None]
            },
            acc
        ))
    }
}

pub fn xa_be_leaf_rw_r17_ebs(p: Val, env: Val, bs: Val, acc: Val) -> Val {
    if bs.is_none() {
        reverse(acc)
    } else {
        let b = head(bs);
        let at = (if pairp(tail(tail(tail(tail(b))))) { nth(4, b) } else { None });
        xa_be_leaf_rw_r17_ebs(p, env, tail(bs), cons(
            xa_be_leaf_rb_mk(concat(p, (nth(0, b)).to_string()), xa_be_leaf_rw_r17_eps(p, nth(1, b), None), xa_be_leaf_rw_r17_eis(p, env, nth(2, b), None), xa_be_leaf_rw_r17_etm(p, env, nth(3, b)), at),
            acc
        ))
    }
}

/// Splice expanded blocks `(pre-extra pre-term new-blks jn jty bail-or-nil)` into block `bn` at `(pre . post)` for `dn`.
pub fn xa_be_leaf_rw_r17_commit(ref_: Val, bn: Val, b: Val, pre: Val, post: Val, dn: Val, pre_is: Val, pre_tm: Val, new_blks: Val, jn: Val, jty: Val, bail: Val) -> Val {
    let r1 = xa_be_leaf_rw_put_blk(ref_, xa_be_leaf_rb_mk(bn, xa_be_leaf_rb_params(b), xa_append_fast(pre, pre_is), pre_tm, xa_be_leaf_rb_attrs(b)));
    let pb = xa_be_leaf_rw_r17_put_bs(r1, new_blks, None, None);
    let r3 = xa_be_leaf_rw_put_blk(nth(0, pb), xa_be_leaf_rb_mk(jn, vec![vec![dn, jty, None]], post, xa_be_leaf_rb_term(b), None));
    let r4 = xa_be_leaf_rw_excl_split(map_put(r3, "order", xa_be_leaf_rw_splice(r3.get("order"), bn, xa_append_fast(cons(bn, nth(1, pb)), vec![jn]))), bn, jn);
    xa_be_leaf_rw_dirty(xa_be_leaf_rw_log(r4, vec![sym("r17"), bn, jn, dn, xa_be_leaf_rw_r17_is_effs(pre_is, None), nth(2, pb), bail]))
}

pub fn xa_be_leaf_rw_r17_put_bs(ref_: Val, bs: Val, nms: Val, effs: Val) -> Val {
    if bs.is_none() {
        vec![ref_, reverse(nms), reverse(effs)]
    } else {
        let b = head(bs);
        xa_be_leaf_rw_r17_put_bs(xa_be_leaf_rw_put_blk(ref_, b), tail(bs), cons(xa_be_leaf_rb_name(b), nms), cons(cons(xa_be_leaf_rb_name(b), xa_be_leaf_rw_r17_is_effs(xa_be_leaf_rb_insts(b), None)), effs))
    }
}

/// Parse a flat-string R17 template `(pre-tpl tm-tpl blks-tpl)` on demand (zero static cons/GC-root bloat in `.data`/`.bss`).
pub fn xa_be_leaf_rw_r17_p(s: Val, bp: Val) -> Val {
    let xs = xa_std_parse_lisp(s);
    vec![nth(0, xs), nth(1, xs), nth(2, xs), bp]
}

/// Single-engine R17 template expansion: `(pre-tpl tm-tpl blks-tpl bail-p)` -> 1 shared `fresh`/`eis`/`ebs`/`commit`.
pub fn xa_be_leaf_rw_r17_spec(ref_: Val, an: Val, bn: Val, rs: Val, args: Val, avs: Val, pre: Val) -> Val {
    let z0 = xa_be_leaf_iv_const(0);
    let na = xa_list_len(args);
    let pse = "((pw vb a1)(pb >> pw 3)(pp i2p pb)(sw vb a2)(sv >>s sw 3)(ew vb a3)(ev >>s ew 3)";
    if ((rs == "rt_ffi_crc32c") &&
        (na == 3) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(1, avs))))) {
        let bp = if (xa_be_leaf_iv_hi(nth(1, avs)) > 2048) {
            if (!xa_be_leaf_rw_touched(ref_).contains_key(bn)) {
                xa_be_leaf_rw_r9g_pre_ok_p(ref_, an, bn, pre)
            } else {
                None
            }
        } else {
            None
        };
        xa_be_leaf_rw_r17_p(concat("((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(tb hc (dt __leaf_crc32c_t0))", if al_truthy(&(bp)) {
            "(g u<= nv 32))(b g h (0 4294967295) _bl nil)"
        } else {
            ")(j h (0 4294967295))"
        }, "((h (i c)((lc < i nv))(b lc b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(xr ^ c bz)(ix & xr 255)(t3 ld32 tb ix 4 11)(tz z64 t3)(cs >> c 8)(c1 ^ cs tz)(i1 + i 1))(j h (i1 c1)))(d nil((fx ^ c 4294967295)(fa & fx 4294967295)(fs << fa 3)(f fw fs))(j _j (f))))"), bp)
    } else if ((rs == "rt_ffi_find_byte") &&
        (na == 5) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax()))) &&
        al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(nth(3, avs), 0, 2040))) &&
        al_truthy(&(xa_be_leaf_rw_r17_le_dom_p(ref_, an, bn, nth(2, args), nth(3, args))))) {
        xa_be_leaf_rw_r17_p(concat(pse, "(bw vb a4)(bv >>s bw 3)(rp * bv km01)(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(x ^ w rp)(x1 - x km01)(nx ~ x)(m0 & x1 nx)(m & m0 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(ce == bz bv))(b ce h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((m1 hc -1))(j _j (m1))))"), None)
    } else if ((rs == "rt_ffi_memeq") &&
        (na == 6) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), nth(1, avs), nth(4, avs)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(2, avs), nth(3, avs), nth(4, avs))))) {
        xa_be_leaf_rw_r17_p("((w1 vb a1)(b1 >> w1 3)(o1 vb a2)(v1 >>s o1 3)(q1 + b1 v1)(p1 i2p q1)(w2 vb a3)(b2 >> w2 3)(o2 vb a4)(v2 >>s o2 3)(q2 + b2 v2)(p2 i2p q2)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((u1 ld64 p1 i)(u2 ld64 p2 i)(ce == u1 u2))(b ce sn nil nq nil))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil eq nil))(tb nil((x1 ld8 p1 ti)(z1 z64 x1)(x2 ld8 p2 ti)(z2 z64 x2)(cb == z1 z2))(b cb tn nil nq nil))(tn nil((t1 + ti 1))(j th (t1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))", None)
    } else if ((rs == "rt_ffi_memset") &&
        (na == 4) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, 2040)))) {
        xa_be_leaf_rw_r17_p("((dw vb a1)(db >> dw 3)(dp i2p db)(bw vb a2)(bv >>s bw 3)(b8 t8 bv)(rp * bv km01)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((nil st64 dp i rp)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (a3)))(tb nil((nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))", None)
    } else if (((rs == "rt_ffi_memcpy") &&
            (na == 4) &&
            al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs)))) &&
            al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(1, avs), z0, nth(2, avs))))) ||
        ((rs == "rt_ffi_copy_at") &&
            (na == 6) &&
            al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), nth(1, avs), nth(4, avs)))) &&
            al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(2, avs), nth(3, avs), nth(4, avs)))))) {
        let cat_p = (na == 6);
        xa_be_leaf_rw_r17_p(concat(if al_truthy(&(cat_p)) {
            "((dw vb a1)(db >> dw 3)(do vb a2)(dv >>s do 3)(da + db dv)(dp i2p da)(sw vb a3)(sb >> sw 3)(so vb a4)(sv >>s so 3)(sa + sb sv)(sp i2p sa)(nw vb a5)(nv >>s nw 3)(l8 - nv 8))"
        } else {
            "((dw vb a1)(db >> dw 3)(dp i2p db)(sw vb a2)(sb >> sw 3)(sp i2p sb)(nw vb a3)(nv >>s nw 3)(l8 - nv 8))"
        }, "(j sh (0))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 sp i)(nil st64 dp i w)(i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti nv))(b c2 tb nil _j (", (if al_truthy(&(cat_p)) { "a5" } else { "a3" }), ")))(tb nil((b8 ld8 sp ti)(nil st8 dp ti b8)(t1 + ti 1))(j th (t1))))"), None)
    } else {
        xa_be_leaf_rw_r17_spec_b(ref_, an, bn, rs, args, avs, pse)
    }
}

/// Generate one XXH64 stripe round (`m-p = nil`) or lane-merge round (`m-p = t`) template string for lane `j`.
pub fn xa_be_leaf_rw_r17_xxh_s(m_p: Val, j: Val, a: Val) -> Val {
    let k = j.to_string();
    if al_truthy(&(m_p)) {
        concat("(t", k, " * v", k, " kp2)(u", k, "c rol t", k, " 31)(u", k, " * u", k, "c kp1)(x", k, " ^ ", a, " u", k, ")(y", k, " * x", k, " kp1)(z", k, " + y", k, " kp4)")
    } else {
        concat("(w", k, " ld64 pp si 1 ", a.to_string(), ")(m", k, " * w", k, " kp2)(q", k, " + v", k, " m", k, ")(r", k, " rol q", k, " 31)(n", k, " * r", k, " kp1)")
    }
}

/// Exact upstream XXH64 R17 template (`rt_ffi_xxh64`, 4-lane stripe + 8/4/1 tail + avalanche).
pub fn xa_be_leaf_rw_r17_xxh64(raw_seed_p: Val) -> Val {
    xa_be_leaf_rw_r17_p(concat(if al_truthy(&(raw_seed_p)) {
        "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3))(j kj (a3))("
    } else {
        "((pw vb a1)(pb >> pw 3)(pp i2p pb)(nw vb a2)(nv >>s nw 3)(kw vb a3)(kt & kw 7)(kf == kt 0))(b kf kfx nil kcl nil)((kfx nil((k0 >>s kw 3))(j kj (k0)))(kcl nil((k1 crti (sym rt_w1d_val_to_low_u64) a3))(j kj (k1))(\"cold\"))"
    }, "(kj (kv)((g32 >= nv 32))(b g32 s0 nil sm nil))(s0 nil((v1a + kv kp1)(v10 + v1a kp2)(v20 + kv kp2)(v40 - kv kp1)(l32 - nv 32))(j sl (0 v10 v20 kv v40)))(sl (si v1 v2 v3 v4)((sc <= si l32))(b sc sb nil sd nil))(sb nil(", xa_be_leaf_rw_r17_xxh_s(None, 1, 0), xa_be_leaf_rw_r17_xxh_s(None, 2, 8), xa_be_leaf_rw_r17_xxh_s(None, 3, 16), xa_be_leaf_rw_r17_xxh_s(None, 4, 24), "(si2 + si 32))(j sl (si2 n1 n2 n3 n4)))(sd nil((c1 rol v1 1)(c2 rol v2 7)(c3 rol v3 12)(c4 rol v4 18)(h0a + c1 c2)(h0b + c3 c4)(h00 + h0a h0b)", xa_be_leaf_rw_r17_xxh_s(true, 1, "h00"), xa_be_leaf_rw_r17_xxh_s(true, 2, "z1"), xa_be_leaf_rw_r17_xxh_s(true, 3, "z2"), xa_be_leaf_rw_r17_xxh_s(true, 4, "z3"), ")(j ta (si z4)))(sm nil((hs + kv kp5))(j ta (0 hs)))(ta (ti h0)((h1 + h0 nv)(l8 - nv 8))(j t8h (ti h1)))(t8h (i8 h8)((c8 <= i8 l8))(b c8 t8b nil t4 nil))(t8b nil((w8 ld64 pp i8)(p8 * w8 kp2)(q8 rol p8 31)(k8 * q8 kp1)(x8 ^ h8 k8)(d8 rol x8 27)(e8 * d8 kp1)(h8n + e8 kp4)(i8n + i8 8))(j t8h (i8n h8n)))(t4 nil((l4 - nv 4)(c40 <= i8 l4))(b c40 t4b nil t1h (i8 h8)))(t4b nil((w40 ld32 pp i8)(w4z z64 w40)(k4 * w4z kp1)(x40 ^ h8 k4)(d4 rol x40 23)(e4 * d4 kp2)(h4n + e4 kp3)(i4n + i8 4))(j t1h (i4n h4n)))(t1h (i1 h1a)((c10 < i1 nv))(b c10 t1b nil av nil))(t1b nil((b10 ld8 pp i1)(b1z z64 b10)(k10 * b1z kp5)(x10 ^ h1a k10)(d1 rol x10 11)(h1n * d1 kp1)(i1n + i1 1))(j t1h (i1n h1n)))(av nil((av1 >> h1a 33)(av2 ^ h1a av1)(av3 * av2 kp2)(av4 >> av3 29)(av5 ^ av3 av4)(av6 * av5 kp3)(av7 >> av6 32)(hf ^ av6 av7)(rv crt (sym rt_w1d_u64_to_val) hf))(j _j (rv))))"), None)
}

/// R17 template builder for LEB128/ZigZag read (`zz-p = nil/t`) and write (`zz-p = nil/t`).
pub fn xa_be_leaf_rw_r17_read_leb(zz_p: Val, pse: Val) -> Val {
    xa_be_leaf_rw_r17_p(concat(pse, "(ow vb a4)(ob >> ow 3)(fw vb a5)(fv >>s fw 3)(oa + ob fv)(op i2p oa)(ce >= sv ev))(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((b0 ld8 pp sv)(z0 z64 b0)(c0 < z0 128)(p1 + sv 1))(b c0 st (z0 p1) lp0 nil))(lp0 nil((q0 & z0 127))(j lh (p1 q0 7)))(lh (p ac sh)((cs < sh 63))(b cs lb nil b9c nil))(lb nil((cp >= p ev))(b cp er nil lb2 nil))(lb2 nil((bi ld8 pp p)(bz z64 bi)(p2 + p 1)(bm & bz 127)(bs << bm sh)(q2 bor ac bs)(hi & bz 128)(cd == hi 0)(sh2 + sh 7))(b cd st (q2 p2) lh (p2 q2 sh2)))(b9c nil((cp9 >= p ev))(b cp9 er nil b9 nil))(b9 nil((b98 ld8 pp p)(b9z z64 b98)(ov9 u> b9z 1)(b9s << b9z 63)(q9 bor ac b9s)(p9 + p 1))(b ov9 er nil st (q9 p9)))", if al_truthy(&(zz_p)) {
        "(st (rv0 rp)((zs >> rv0 1)(za & rv0 1)(zn neg za)(zv ^ zs zn)(nil st64m op 0 zv)(rs << rp 3)(rw fw rs))(j _j (rw))))"
    } else {
        "(st (rv0 rp)((nil st64m op 0 rv0)(rs << rp 3)(rw fw rs))(j _j (rw))))"
    }), None)
}

/// Build R17 LEB128/ZigZag write template string (`zz-p` = zigzag, `raw-u-p` = untagged `raw-u64-mod` input).
pub fn xa_be_leaf_rw_r17_write_leb(zz_p: Val, raw_u_p: Val, pse: Val) -> Val {
    xa_be_leaf_rw_r17_p(concat(pse, (if al_truthy(&(zz_p)) { "(vw vb a4)(vs >>s vw 3)(vl << vs 1)(vr >>s vs 63)(u0 ^ vl vr)(ce >= sv ev))" } else { (if al_truthy(&(raw_u_p)) { "(u0 + a4 0)(ce >= sv ev))" } else { "(vw vb a4)(u0 >> vw 3)(ce >= sv ev))" }) }), "(b ce er nil f0 nil)((er nil((m1 hc -1))(j _j (m1)))(f0 nil((c1 u< u0 128))(b c1 f1 nil ch (u0 1)))(f1 nil((b0 t8 u0)(nil st8 pp sv b0)(p1 + sv 1)(s1 << p1 3)(w1 fw s1))(j _j (w1)))(ch (tt nd)((ct u>= tt 128))(b ct cb nil ck nil))(cb nil((t2 >> tt 7)(n2 + nd 1))(j ch (t2 n2)))(ck nil((pe + sv nd)(ov > pe ev))(b ov er nil wh (sv u0)))(wh (wp wv)((cw2 u>= wv 128))(b cw2 wb nil wd nil))(wb nil((wm & wv 127)(wo bor wm 128)(w8 t8 wo)(nil st8 pp wp w8)(wp2 + wp 1)(wv2 >> wv 7))(j wh (wp2 wv2)))(wd nil((wf8 t8 wv)(nil st8 pp wp wf8)(wpf + wp 1)(ws << wpf 3)(ww fw ws))(j _j (ww))))"), None)
}

/// Second half of R17 specs (XXH64, JSON WS/special SWAR, `.rodata` span_eq, LEB128/ZigZag read/write).
pub fn xa_be_leaf_rw_r17_spec_b(ref_: Val, an: Val, bn: Val, rs: Val, args: Val, avs: Val, pse: Val) -> Val {
    let z0 = xa_be_leaf_iv_const(0);
    let na = xa_list_len(args);
    if ((rs == "rt_ffi_xxh64") &&
        (na == 4) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(1, avs))))) {
        let sn = xa_be_leaf_rw_vname(nth(3, args));
        let stg = (if al_truthy(&(sn)) { ref_.get("tags").get(sn) } else { None });
        let raw_p = if al_truthy(&(sn)) {
            ((xa_be_leaf_rw_ty(ref_, sn) == "i64") && (stg == "raw-u64-mod"))
        } else {
            None
        };
        let ok = if al_truthy(&(raw_p)) {
            raw_p
        } else {
            al_or(
                (if vecp(nth(2, avs)) { xa_be_leaf_iv_z(nth(2, avs)) } else { None }),
                || ((stg == "tagged-60-unsigned") || (stg == "tagged-61-signed"))
            )
        };
        if al_truthy(&(ok)) {
            xa_be_leaf_rw_r17_xxh64(raw_p)
        } else {
            None
        }
    } else if ((rs == "rt_ffi_skip_json_ws") &&
        (na == 4) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax()))) &&
        al_truthy(&(xa_be_leaf_rw_r17_le_dom_p(ref_, an, bn, nth(2, args), nth(3, args))))) {
        xa_be_leaf_rw_r17_p(concat(pse, ")(j h (sv))((h (i)((c < i ev))(b c b nil d nil))(b nil((b8 ld8 pp i)(bz z64 b8)(cg > bz 32))(b cg d nil b2 nil))(b2 nil((sh >> 4294977024 bz)(m & sh 1)(cw != m 0)(i1 + i 1))(b cw h (i1) d nil))(d nil((fs << i 3)(f fw fs))(j _j (f))))"), None)
    } else if ((rs == "rt_ffi_find_json_special") &&
        (na == 4) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax()))) &&
        al_truthy(&(xa_be_leaf_rw_r17_le_dom_p(ref_, an, bn, nth(2, args), nth(3, args))))) {
        xa_be_leaf_rw_r17_p(concat(pse, "(l8 - ev 8))(j sh (sv))((sh (i)((c1 <= i l8))(b c1 sb nil th (i)))(sb nil((w ld64 pp i)(q ^ w 2459565876494606882)(b ^ w 6655295901103053916)(w0 - w 2314885530818453536)(lo bor w w0)(q1 - q km01)(nq ~ q)(mq & q1 nq)(b1 - b km01)(nb ~ b)(mb & b1 nb)(m0 bor mq mb)(m1 bor lo m0)(m & m1 km80)(cm != m 0))(b cm ht nil sn nil))(ht nil((tz ctz m)(by >> tz 3)(fi + i by)(fs << fi 3)(f fw fs))(j _j (f)))(sn nil((i8 + i 8))(j sh (i8)))(th (ti)((c2 < ti ev))(b c2 tb nil ms nil))(tb nil((b8 ld8 pp ti)(bz z64 b8)(bd - bz 32)(s1 u> bd 95))(b s1 h2 nil tb2 nil))(tb2 nil((s3 == bz 34))(b s3 h2 nil tb3 nil))(tb3 nil((s4 == bz 92))(b s4 h2 nil tn nil))(h2 nil((ts << ti 3)(tw fw ts))(j _j (tw)))(tn nil((t1 + ti 1))(j th (t1)))(ms nil((es << ev 3)(ew2 fw es))(j _j (ew2))))"), None)
    } else if ((rs == "rt_ffi_span_eq") && (na == 4)) {
        let ro = ref_.get("ro");
        let hi = if mapp(ro) {
            xa_be_leaf_rw_dop(ref_, xa_be_leaf_rw_vname(nth(3, args)), "h.const")
        } else {
            None
        };
        let a0 = if (al_truthy(&(hi)) && (xa_be_leaf_rw_dty(hi) == "val")) {
            xa_be_leaf_rw_arg(hi, 0)
        } else {
            None
        };
        let re = if (pairp(a0) && al_eq(head(a0), sym("imm-data")) && ro.contains_key((nth(1, a0)).to_string())) {
            ro.get((nth(1, a0)).to_string())
        } else {
            None
        };
        let sl = (if (al_truthy(&(re)) && al_eq(head(re), sym("str"))) { nth(1, re) } else { None });
        if (al_truthy(&(sl)) &&
            al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), nth(1, avs), xa_be_leaf_iv_const((sl * 8)))))) {
            xa_be_leaf_rw_r17_p(concat("((pw vb a1)(pb >> pw 3)(ow vb a2)(ov >>s ow 3)(pa + pb ov)(pp i2p pa))(j h (0))((h (i)((c < i ", sl.to_string(), "))(b c b nil eq nil))(b nil((x1 ld8 pp i)(z1 z64 x1)(x2 ld8 a3 i 1 14)(z2 z64 x2)(ce == z1 z2))(b ce n nil nq nil))(n nil((i1 + i 1))(j h (i1)))(eq nil((vt hc t))(j _j (vt)))(nq nil((vn hc nil))(j _j (vn))))"), None)
        } else {
            None
        }
    } else if (((rs == "rt_ffi_read_leb128_to") || (rs == "rt_ffi_read_zigzag_to")) &&
        (na == 6) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax()))) &&
        al_truthy(&(xa_be_leaf_rw_r17_le_dom_p(ref_, an, bn, nth(2, args), nth(3, args)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(3, avs), nth(4, avs), xa_be_leaf_iv_const(64))))) {
        xa_be_leaf_rw_r17_read_leb((rs == "rt_ffi_read_zigzag_to"), pse)
    } else if (((rs == "rt_ffi_write_leb128") || (rs == "rt_ffi_write_zigzag")) &&
        (na == 5) &&
        al_truthy(&(xa_be_leaf_rw_r17_span_ok_p(nth(0, avs), z0, nth(2, avs)))) &&
        al_truthy(&(xa_be_leaf_rw_r17_fix_in_p(nth(1, avs), 0, xa_be_leaf_iv_smax()))) &&
        al_truthy(&(xa_be_leaf_rw_r17_le_dom_p(ref_, an, bn, nth(2, args), nth(3, args))))) {
        let zz_p = (rs == "rt_ffi_write_zigzag");
        let vn = xa_be_leaf_rw_vname(nth(4, args));
        let raw_p = if (!al_truthy(&(zz_p))) {
            if al_truthy(&(vn)) {
                ((xa_be_leaf_rw_ty(ref_, vn) == "i64") && (ref_.get("tags").get(vn) == "raw-u64-mod"))
            } else {
                None
            }
        } else {
            None
        };
        let vok = (if al_truthy(&(zz_p)) { (if vecp(nth(3, avs)) { xa_be_leaf_iv_z(nth(3, avs)) } else { None }) } else { (if al_truthy(&(raw_p)) { true } else { xa_be_leaf_rw_r17_fix_in_p(nth(3, avs), 0, xa_be_leaf_iv_smax()) }) });
        if al_truthy(&(vok)) {
            xa_be_leaf_rw_r17_write_leb(zz_p, raw_p, pse)
        } else {
            None
        }
    } else {
        None
    }
}

/// True when `so <= eo` is proven at block `bn` by intervals or a strictly dominating single-entry compare edge.
pub fn xa_be_leaf_rw_r17_le_dom_p(ref_: Val, an: Val, bn: Val, so: Val, eo: Val) -> Val {
    if (xa_be_leaf_iv_hi(xa_be_leaf_rw_av(an, bn, so)) <= xa_be_leaf_iv_lo(xa_be_leaf_rw_av(an, bn, eo))) {
        true
    } else {
        {
            let bi = xa_be_leaf_iv_bidx(an, bn);
            let cfg = an.get("cfg");
            let sk = if (pairp(so) && al_eq(head(so), sym("var"))) {
                xa_be_leaf_iv_ckey(an.get("cfg"), nth(1, so))
            } else {
                None
            };
            let ek = if (pairp(eo) && al_eq(head(eo), sym("var"))) {
                xa_be_leaf_iv_ckey(an.get("cfg"), nth(1, eo))
            } else {
                None
            };
            if al_truthy(&(bi)) {
                if al_truthy(&(sk)) {
                    if al_truthy(&(ek)) {
                        xa_be_leaf_rw_r17_le_walk(ref_, cfg, an.get("idom"), bi, sk, ek, ref_.get("order"))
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
}

pub fn xa_be_leaf_rw_r17_le_walk(ref_: Val, cfg: Val, idom: Val, bi: Val, sk: Val, ek: Val, ns: Val) -> Val {
    if ns.is_none() {
        None
    } else {
        let pn = head(ns);
        let b = xa_be_leaf_rw_blk(ref_, pn);
        let ta = if (al_truthy(&(b)) && (xa_be_leaf_rw_top(b) == "br")) {
            xa_air_term_args(xa_be_leaf_rb_term(b))
        } else {
            None
        };
        let ci = (if al_truthy(&(ta)) { xa_be_leaf_rw_dinst(ref_, xa_be_leaf_rw_vname(head(ta))) } else { None });
        let op = (if al_truthy(&(ci)) { xa_be_leaf_rw_op(ci) } else { "" });
        let a0 = (if al_truthy(&(ci)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 0)) } else { None });
        let a1 = (if al_truthy(&(ci)) { xa_be_leaf_rw_vname(xa_be_leaf_rw_arg(ci, 1)) } else { None });
        let k0 = (if al_truthy(&(a0)) { xa_be_leaf_iv_ckey(cfg, a0) } else { None });
        let k1 = (if al_truthy(&(a1)) { xa_be_leaf_iv_ckey(cfg, a1) } else { None });
        let lt_p = ((op == "l.lt") || (op == "l.le"));
        let gt_p = ((op == "l.gt") || (op == "l.ge"));
        let slot = (if ((k0 == sk) && (k1 == ek)) { (if al_truthy(&(lt_p)) { 1 } else { (if al_truthy(&(gt_p)) { 2 } else { 0 }) }) } else { (if ((k0 == ek) && (k1 == sk)) { (if al_truthy(&(gt_p)) { 1 } else { (if al_truthy(&(lt_p)) { 2 } else { 0 }) }) } else { 0 }) });
        let tn = (if (slot > 0) { nth(1, nth(slot, ta)) } else { None });
        let tbi = (if al_truthy(&(tn)) { cfg.get("bidx").get(tn) } else { None });
        if (al_truthy(&(tbi)) &&
            al_truthy(&(xa_be_leaf_rw_single_entry_p(ref_, tn, pn, slot))) &&
            al_truthy(&(xa_be_leaf_iv_dom_p(idom, tbi, bi)))) {
            true
        } else {
            xa_be_leaf_rw_r17_le_walk(ref_, cfg, idom, bi, sk, ek, tail(ns))
        }
    }
}

/// True when runtime symbol `rs` is one of the 14 pure borrowed-slice FFI routines expanded by R17.
pub fn xa_be_leaf_rw_r17_sym_p(rs: Val) -> Val {
    if stringp(rs) {
        if (rs.len() >= 12) {
            if al_truthy(&(string_eq_at(rs, 0, "rt_ffi_"))) {
                xa_set_has(
                    rs,
                    " rt_ffi_crc32c rt_ffi_find_byte rt_ffi_memeq rt_ffi_memset rt_ffi_memcpy rt_ffi_copy_at rt_ffi_xxh64 rt_ffi_skip_json_ws rt_ffi_find_json_special rt_ffi_span_eq rt_ffi_read_leb128_to rt_ffi_read_zigzag_to rt_ffi_write_leb128 rt_ffi_write_zigzag "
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

/// (R17) Checked borrowed-slice FFI call expansion for `dn = (call.rt (sym rt_ffi_*) ...)`.
pub fn xa_be_leaf_rw_r17(ref_: Val, dn: Val) -> Val {
    let d = xa_be_leaf_rw_def(ref_, dn);
    let bn = (if (al_truthy(&(d)) && (!(al_eq(tail(d), sym("param"))))) { head(d) } else { None });
    let ci = (if al_truthy(&(bn)) { tail(d) } else { None });
    let rs = (if al_truthy(&(ci)) { xa_be_leaf_rw_rt_sym(ci) } else { "" });
    let args = (if al_truthy(&(ci)) { xa_air_inst_args(ci) } else { None });
    let cap_ok = xa_air_cap_allowed_p(
        xa_air_cap_bit("ffi"),
        {
            let c = ref_.get("caps");
            if c.is_none() {
                0
            } else {
                c
            }
        }
    );
    if (!(al_truthy(&(cap_ok)) &&
        al_truthy(&(xa_be_leaf_rw_r17_sym_p(rs))) &&
        ((!(rs == "rt_ffi_crc32c")) || al_truthy(&(ref_.get("crc-ok")))))) {
        sym("fail")
    } else {
        let ra = xa_be_leaf_rw_an(ref_);
        let ref1 = head(ra);
        let an = tail(ra);
        let b = xa_be_leaf_rw_blk(ref1, bn);
        let sp = if (al_truthy(&(b)) && (!(al_eq(an, sym("fail"))))) {
            xa_be_leaf_rw_r9g_split(xa_be_leaf_rb_insts(b), ci, None)
        } else {
            None
        };
        let spec = if al_truthy(&(sp)) {
            xa_be_leaf_rw_r17_spec(ref1, an, bn, rs, args, xa_be_leaf_rw_r17_avs(ref1, an, bn, tail(args), None), head(sp))
        } else {
            None
        };
        if spec.is_none() {
            sym("fail")
        } else {
            let fr = xa_be_leaf_rw_fresh(ref1, concat(dn, "_r"));
            let p = head(fr);
            let r0 = if (rs == "rt_ffi_crc32c") {
                {
                    let ro0 = tail(fr).get("ro");
                    map_put(tail(fr), "ro", map_put((if mapp(ro0) { ro0 } else { HashMap::new() }), "__leaf_crc32c_t0", vec![sym("i32v"), 256, None]))
                }
            } else {
                tail(fr)
            };
            let env = xa_be_leaf_rw_r17_env(vec![sym("a1"), sym("a2"), sym("a3"), sym("a4"), sym("a5")], tail(args), HashMap::new());
            let pre_is = xa_be_leaf_rw_r17_eis(p, env, nth(0, spec), None);
            let pre_tm = xa_be_leaf_rw_r17_etm(p, env, nth(1, spec));
            let bs0 = xa_be_leaf_rw_r17_ebs(p, env, nth(2, spec), None);
            let bp = nth(3, spec);
            let blks = if al_truthy(&(bp)) {
                cons(xa_be_leaf_rb_mk(concat(p, "_bl"), None, None, xa_be_leaf_rw_bail_term(), vec!["cold"]), bs0)
            } else {
                bs0
            };
            xa_be_leaf_rw_r17_commit(r0, bn, b, head(sp), tail(tail(sp)), dn, pre_is, pre_tm, blks, concat(p, "_j"), "val", (if al_truthy(&(bp)) { concat(p, "_bl") } else { None }))
        }
    }
}

pub fn xa_be_leaf_rw_r17_env(ks: Val, xs: Val, m: Val) -> Val {
    if (ks.is_none() || xs.is_none()) {
        m
    } else {
        xa_be_leaf_rw_r17_env(tail(ks), tail(xs), map_put(m, head(ks), head(xs)))
    }
}

