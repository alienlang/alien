// [Alien pure view (rust) | 192 fns, 0 structs | 0 effectful]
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

/// Build a field-tracked raw C-ABI struct/array region at byte offsets 0, 8, 16, ... (untagged pointer, po = 0).
/// Undeclared offsets read as secret fail-closed (`ms = t, cs = t`). Returns `(values c ptr-av)`.
pub fn xct_entry_c_struct(c: XaiCfgMap, fs: Vec<Val>, id: String) -> Val {
    let (c2, m) = xct_entry_c_fields(c, fs, id, 0, 0, HashMap::new());
    (xct_fld_init(map_put(xct_rg_put(c2, id, true, true, None, "obj"), "sspec", true), id, m), xct_with_po(xct_mk(None, 0, 0, None, None, map_put(HashMap::new(), id, true), None), 0))
}

/// Populate field-map slots at 8-byte offsets `off` for raw C struct fields `fs`: `(values c slots)`.
// local
fn xct_entry_c_fields(c: XaiCfgMap, fs: Vec<Val>, id: String, off: i64, k: i64, m: XctAmap) -> Val {
    if fs.is_none() {
        (c, m)
    } else {
        let (c2, v) = xct_entry_c_field(c, head(fs), concat(id, ".", k.to_string()));
        xct_entry_c_fields(c2, tail(fs), id, al_wrap((off + 8)), al_wrap((k + 1)), map_put(m, off, v))
    }
}

/// Abstract value of one raw C-struct field spec (`p` public i64, `x` secret i64, `b` borrowed secret raw buffer,
/// `B` borrowed public raw buffer, integer `N` exact public constant, or nested `c[...]`): `(values c av)`.
// local
fn xct_entry_c_field(c: XaiCfgMap, f: Val, id: String) -> Val {
    if pairp(f) {
        xct_entry_c_struct(c, nth(1, f), id)
    } else if numberp(f) {
        (c, xct_const(f))
    } else if (f == "p") {
        (c, xct_pub())
    } else if (f == "x") {
        (c, xct_sec())
    } else if (f == "b") {
        xct_entry_av(c, "rawbuf-s", id, true)
    } else if (f == "B") {
        xct_entry_av(c, "rawbuf-p", id, None)
    } else {
        (c, xct_top())
    }
}

/// True when an override map entry is an explicit borrowed-span declaration `('span kind cap)` or `('fspan kind sz)`.
pub fn xct_span_entry_p(v: Val) -> bool {
    (pairp(v) && (al_eq(head(v), sym("span")) || al_eq(head(v), sym("fspan"))))
}

/// Parse `<p|P>=<cap-idx>` or `<p|P>@<min-bytes>` at offset `i` of spec string `s` for pointer index `acc`:
/// returns `(cons ('span kind cap) next)`, `(cons ('fspan kind sz) next)`, or `'bad`.
pub fn xct_parse_span_cap(s: String, i: i64, acc: i64) -> Val {
    let k = xct_suffix_kind(al_at(s, i));
    let sep = al_at(s, al_wrap((i + 1)));
    let e = xct_digits_end(s, al_wrap((i + 2)));
    let nd = al_wrap((e - al_wrap((i + 2))));
    if ((!stringp(k)) || (nd <= 0) || (!((e == s.len()) || (al_at(s, e) == 44)))) {
        sym("bad")
    } else if (sep == 61) {
        if (nd > 6) {
            sym("bad")
        } else {
            let cap = xct_digits_val(s, al_wrap((i + 2)), e, 0);
            if (cap == acc) {
                sym("bad")
            } else {
                cons(vec![sym("span"), k, cap], e)
            }
        }
    } else if (sep == 64) {
        if (nd > 10) {
            sym("bad")
        } else {
            let sz = xct_digits_val(s, al_wrap((i + 2)), e, 0);
            if ((sz > 0) && (sz <= 1073741824)) {
                cons(vec![sym("fspan"), k, sz], e)
            } else {
                sym("bad")
            }
        }
    } else {
        sym("bad")
    }
}

/// Validate explicit borrowed-span preconditions in `ovr`: each `('span kind cap)` target must be unique and not in `idxs`/`ovr`,
/// and each `('fspan kind sz)` byte capacity must be in `1..1073741824`.
pub fn xct_span_ovr_ok_p(idxs: Vec<Val>, ovr: XctAmap) -> bool {
    head(xav_list_fold(
        (|st: (bool, XctAmap), k: i64| -> (bool, XctAmap) {
            if (!al_truthy(&(head(st)))) {
                st
            } else {
                let v = ovr.get(k);
                if (pairp(v) && al_eq(head(v), sym("span"))) {
                    let cap = nth(2, v);
                    if ((cap == k) ||
                        tail(st).contains_key(cap) ||
                        ovr.contains_key(cap) ||
                        al_truthy(&(xav_list_any_p(
                            (|j: i64| -> bool {
                                (j == cap)
                            }),
                            idxs
                        )))) {
                        cons(None, tail(st))
                    } else {
                        cons(true, map_put(tail(st), cap, true))
                    }
                } else if (pairp(v) && al_eq(head(v), sym("fspan"))) {
                    if (al_truthy(&(fixnump(nth(2, v)))) && (nth(2, v) > 0) && (nth(2, v) <= 1073741824)) {
                        st
                    } else {
                        cons(None, tail(st))
                    }
                } else {
                    st
                }
            }
        }),
        cons(true, HashMap::new()),
        map_keys(ovr)
    ))
}

/// Build O(1) lookup set of secret parameter indices from `idxs`.
// local
fn xct_idx_set(idxs: Vec<Val>) -> XctAmap {
    xav_list_fold(
        (|m: XctAmap, j: i64| -> XctAmap {
            map_put(m, j, true)
        }),
        HashMap::new(),
        idxs
    )
}

/// Validate every explicit `('span kind cap)` and `('fspan kind sz)` declaration against parameter `kinds`, `idxs`, and `ovr`.
/// Returns an explicit spec error string on any out-of-range, duplicate, secret, or non-boxed/non-fixnum binding, or nil.
pub fn xct_span_bind_err(name: String, kinds: XaiStrList, idxs: Vec<Val>, ovr: XctAmap) -> Option<String> {
    let kv = (if pairp(kinds) { apply(vec, kinds) } else { vec![] });
    let n = kv.len();
    let iset = xct_idx_set(idxs);
    head(xav_list_fold(
        (|st: (Option<String>, XctAmap), i: i64| -> (Option<String>, XctAmap) {
            if (!head(st).is_none()) {
                st
            } else {
                let oi = ovr.get(i);
                if (pairp(oi) && al_eq(head(oi), sym("fspan"))) {
                    let sz = nth(2, oi);
                    let ki = (if ((i >= 0) && (i < n)) { al_at(kv, i) } else { "" });
                    let err = (if ((i < 0) || (i >= n)) { concat(name, ": invalid borrowed-span pointer index ", i.to_string(), " out of range (arity ", n.to_string(), ")") } else { (if ((!al_truthy(&(fixnump(sz)))) || (sz <= 0) || (sz > 1073741824)) { concat(name, ": invalid fixed context capacity ", sz.to_string(), " on parameter ", i.to_string()) } else { (if (!((ki == "fix") || (ki == "val"))) { concat(name, ": invalid borrowed-span pointer parameter ", i.to_string(), " (expected boxed fix/val, got ", ki, ")") } else { None }) }) });
                    if err.is_none() {
                        st
                    } else {
                        cons(err, tail(st))
                    }
                } else if (pairp(oi) && al_eq(head(oi), sym("span"))) {
                    let cap = nth(2, oi);
                    let ki = (if ((i >= 0) && (i < n)) { al_at(kv, i) } else { "" });
                    let kc = (if ((cap >= 0) && (cap < n)) { al_at(kv, cap) } else { "" });
                    let err = (if ((i < 0) || (i >= n)) { concat(name, ": invalid borrowed-span pointer index ", i.to_string(), " out of range (arity ", n.to_string(), ")") } else { (if ((cap < 0) || (cap >= n)) { concat(name, ": invalid borrowed-span capacity index ", cap.to_string(), " out of range (arity ", n.to_string(), ")") } else { (if (cap == i) { concat(name, ": invalid borrowed-span self-capacity on parameter ", i.to_string()) } else { (if tail(st).contains_key(cap) { concat(name, ": duplicate borrowed-span capacity parameter ", cap.to_string()) } else { (if (ovr.contains_key(cap) || iset.contains_key(cap)) { concat(name, ": invalid borrowed-span capacity parameter ", cap.to_string(), " is secret or overridden") } else { (if (!((ki == "fix") || (ki == "val"))) { concat(name, ": invalid borrowed-span pointer parameter ", i.to_string(), " (expected boxed fix/val, got ", ki, ")") } else { (if (!(kc == "fix")) { concat(name, ": invalid borrowed-span capacity parameter ", cap.to_string(), " (expected boxed fixnum, got ", kc, ")") } else { None }) }) }) }) }) }) });
                    if err.is_none() {
                        cons(None, map_put(tail(st), cap, true))
                    } else {
                        cons(err, tail(st))
                    }
                } else {
                    st
                }
            }
        }),
        cons(None, HashMap::new()),
        map_keys(ovr)
    ))
}

/// Shared bitwise-and core: preserves pointer region attribution only when `keep-ptr` holds (exact `-8` untagging);
/// every other pointer-derived mask marks the result unattributed (`"unk"` in `rs`, `po = nil`).
pub fn xct_and_raw(a: Val, b: Val, keep_ptr: bool) -> Val {
    let hz = al_or(xct_hz(a), || xct_hz(b));
    let nfx = al_or(
        (if al_truthy(&(xct_nn(a))) { xct_fx(a) } else { None }),
        || (if al_truthy(&(xct_nn(b))) { xct_fx(b) } else { None })
    );
    let rs0 = xct_rs_union(xct_mem_rs(a), xct_mem_rs(b));
    let rs = (if (rs0.is_none() || al_truthy(&(keep_ptr))) { rs0 } else { xct_rs_add_unk(rs0) });
    let r = xct_mk(
        al_or(xct_s(a), || xct_s(b)),
        (xct_kz(a) | xct_kz(b)),
        (xct_ko(a) & xct_ko(b)),
        hz,
        if al_truthy(&(hz)) {
            hz
        } else {
            (if al_truthy(&(nfx)) { nfx } else { (if al_truthy(&(xct_fx(a))) { xct_fx(b) } else { None }) })
        },
        rs,
        None
    );
    let r1 = (if (al_truthy(&(xct_nn(a))) || al_truthy(&(xct_nn(b)))) { xct_with_nn(r) } else { r });
    let ua = if (al_truthy(&(xct_nn(a))) && al_truthy(&(xct_scalar_p(a))) && al_truthy(&(xct_scalar_p(b)))) {
        xct_uub(a)
    } else {
        None
    };
    let ub = if (al_truthy(&(xct_nn(b))) && al_truthy(&(xct_scalar_p(a))) && al_truthy(&(xct_scalar_p(b)))) {
        xct_uub(b)
    } else {
        None
    };
    let u = (if (numberp(ua) && numberp(ub)) { (if (ua < ub) { ua } else { ub }) } else { (if numberp(ua) { ua } else { (if numberp(ub) { ub } else { None }) }) });
    if (numberp(u) && (!al_truthy(&(xct_known_p(r1))))) {
        map_put(r1, 12, u)
    } else {
        r1
    }
}

/// Data-dependent scalar result whose pointer provenance is invalidated (`"unk"` added to any non-empty region set).
pub fn xct_data_unattr(avs: Vec<Val>) -> Val {
    let r = xct_data(avs);
    let rs = xct_rs(r);
    if rs.is_none() {
        r
    } else {
        xct_with_rs(r, xct_rs_add_unk(rs), None)
    }
}

/// Global address pointer for MIR `lea`/`adr-lbl`: string literals (`xstr_*`) start at byte offset 0 so `+ 2` yields `po = 2`.
pub fn xcb_gptr_av(lbl: Val) -> Val {
    let p = xct_ptr_av(concat("g:", lbl.to_string()), "obj");
    if (stringp(lbl) && al_truthy(&(xav_str_starts_with_p(lbl, "xstr_")))) {
        xct_with_po(p, 0)
    } else {
        p
    }
}

/// True when an `h.const` form is an explicit string literal or a `(data ...)` reference carrying `(facts (kind string))`.
pub fn xct_hconst_str_p(x: Val, cls: Val) -> bool {
    if (pairp(x) && (xav_air_id(head(x)) == "str")) {
        true
    } else {
        if pairp(x) {
            if (xav_air_id(head(x)) == "data") {
                if pairp(cls) {
                    xav_list_any_p(
                        (|cl| -> bool {
                            if pairp(cl) {
                                (if (xav_air_id(head(cl)) == "facts") { xct_facts_kind_p(tail(cl), "string") } else { None })
                            } else {
                                None
                            }
                        }),
                        cls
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

/// Build `(vec ptr-ok cap->pid fspan-ok)` maps from explicit `('span kind cap)` and `('fspan kind sz)` preconditions.
// local
fn xct_span_bind_maps(kinds: XaiStrList, iset: XctAmap, ovr: XctAmap) -> Val {
    let kv = (if pairp(kinds) { apply(vec, kinds) } else { vec![] });
    let n = kv.len();
    al_map_fold((|st, i: i64, oi| {
        if (pairp(oi) && al_eq(head(oi), sym("span"))) {
            let cap = nth(2, oi);
            let ki = (if ((i >= 0) && (i < n)) { al_at(kv, i) } else { "" });
            let kc = (if ((cap >= 0) && (cap < n)) { al_at(kv, cap) } else { "" });
            let ok = (
                ((ki == "fix") || (ki == "val")) &&
                ((kc == "fix") && ((!ovr.contains_key(cap)) && (!iset.contains_key(cap))))
            );
            if al_truthy(&(ok)) {
                vec![
                    map_put(al_at(st, 0), i, true),
                    map_put(al_at(st, 1), cap, concat("arg", i.to_string())),
                    al_at(st, 2)
                ]
            } else {
                st
            }
        } else if (pairp(oi) && al_eq(head(oi), sym("fspan"))) {
            let sz = nth(2, oi);
            let ki = (if ((i >= 0) && (i < n)) { al_at(kv, i) } else { "" });
            if (((ki == "fix") || (ki == "val")) &&
                al_truthy(&(fixnump(sz))) &&
                (sz > 0) &&
                (sz <= 1073741824)) {
                vec![al_at(st, 0), al_at(st, 1), map_put(al_at(st, 2), i, sz)]
            } else {
                st
            }
        } else {
            st
        }
    }), vec![HashMap::new(), HashMap::new(), HashMap::new()], ovr)
}

/// Extract concrete AIR parameter fact kind ("fix", or K from `(kind K)`), or "" when absent.
// local
fn xct_param_fact_kind(fs: Val) -> String {
    if (!pairp(fs)) {
        ""
    } else if al_truthy(&(xct_facts_has_p(fs, "fix"))) {
        "fix"
    } else {
        xav_list_fold(
            (|acc: String, f| -> String {
                if ((acc.len() == 0) && pairp(f) && (xav_air_id(head(f)) == "kind") && pairp(tail(f))) {
                    let k = xav_air_id(nth(1, f));
                    if stringp(k) {
                        k
                    } else {
                        ""
                    }
                } else {
                    acc
                }
            }),
            "",
            fs
        )
    }
}

/// Extract integer immediate `K` from AIR operand `(i K)`, or -1 when absent.
// local
fn xct_imm_i_val(op: Val) -> i64 {
    if (pairp(op) &&
        (xav_air_id(head(op)) == "i") &&
        pairp(tail(op)) &&
        al_truthy(&(fixnump(nth(1, op))))) {
        nth(1, op)
    } else {
        -1
    }
}

/// Extract `(var-name . imm-K)` from binary `(op a (i K))` or `(op (i K) a)` operand list, or nil.
// local
fn xct_bin_var_imm(args: Val) -> Val {
    if (!(pairp(args) && pairp(tail(args)) && tail(tail(args)).is_none())) {
        None
    } else {
        let a = nth(0, args);
        let b = nth(1, args);
        if (symbolp(a) && (xct_imm_i_val(b) >= 0)) {
            cons(a.to_string(), xct_imm_i_val(b))
        } else if (symbolp(b) && (xct_imm_i_val(a) >= 0)) {
            cons(b.to_string(), xct_imm_i_val(a))
        } else {
            None
        }
    }
}

/// Match an entry-dominator tag/header trap condition `cond-nm` against SSA `defs` and param aliases `pals`:
/// returns `(list param-name tag-or--1 hdr-or--1)` or nil.
// local
fn xct_match_guard_cond(cond_nm: String, want_op: String, defs: XctAmap, pals: XctAmap) -> Val {
    let ci = defs.get(cond_nm);
    if (!(pairp(ci) && (nth(1, ci) == want_op))) {
        None
    } else {
        let vi = xct_bin_var_imm(nth(2, ci));
        if vi.is_none() {
            None
        } else {
            let ai = defs.get(head(vi));
            let k = tail(vi);
            if (!(pairp(ai) && (nth(1, ai) == "l.and"))) {
                None
            } else {
                let mi = xct_bin_var_imm(nth(2, ai));
                if mi.is_none() {
                    None
                } else if ((tail(mi) == 7) && (k >= 0) && (k <= 7)) {
                    let bi = defs.get(head(mi));
                    if (pairp(bi) && (nth(1, bi) == "l.val.bits") && pairp(nth(2, bi)) && symbolp(head(nth(2, bi)))) {
                        let pn = pals.get((head(nth(2, bi))).to_string());
                        if stringp(pn) {
                            vec![pn, k, -1]
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else if ((tail(mi) == 248) && (k >= 0) && (k <= 255)) {
                    let li = defs.get(head(mi));
                    if (pairp(li) &&
                        (nth(1, li) == "l.load") &&
                        (xav_list_len(nth(2, li)) >= 3) &&
                        symbolp(nth(1, nth(2, li))) &&
                        (nth(2, nth(2, li)) == vec![sym("i"), -5])) {
                        let pn = pals.get((nth(1, nth(2, li))).to_string());
                        if stringp(pn) {
                            vec![pn, 5, k]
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
}

/// True when block `bname` in `bmap` terminates unconditionally in `(trap ...)` or `(unreachable)` (noreturn error block).
// local
fn xct_guard_trap_blk_p(bmap: XaiCfgMap, bname: String) -> bool {
    let b = bmap.get(bname);
    (
        (!b.is_none()) &&
        (
            pairp(al_at(b, 3)) &&
            ((nth(1, al_at(b, 3)) == "trap") || (nth(1, al_at(b, 3)) == "unreachable"))
        )
    )
}

/// Block target name of a `br`/`jump` arm operand (`blk` or `(blk args...)`).
// local
fn xct_guard_arm_name(x: Val) -> String {
    let s = xav_air_id((if pairp(x) { head(x) } else { x }));
    if stringp(s) {
        s
    } else {
        ""
    }
}

/// Block argument list carried by a `br`/`jump` arm operand (`(blk args...)` -> `args`, bare `blk` -> `nil`).
// local
fn xct_guard_arm_args(x: Val) -> Vec<Val> {
    if pairp(x) {
        tail(x)
    } else {
        None
    }
}

/// Bind parallel target block arguments `jargs` onto block `tnm` parameters in `pals` (clearing overwritten non-aliases).
// local
fn xct_guard_edge_pals(bmap: XaiCfgMap, tnm: String, jargs: Vec<Val>, pals: XctAmap) -> XctAmap {
    let tb = bmap.get(tnm);
    if ((!tb.is_none()) && (xav_list_len(al_at(tb, 1)) == xav_list_len(jargs))) {
        xct_guard_bind_jargs(al_at(tb, 1), jargs, pals, pals)
    } else {
        pals
    }
}

/// Walk straight-line entry-dominator trap guards in parsed AIR-L function `pf` (O(|blocks|) bounded by `vis`, no arbitrary cap).
// local
fn xct_entry_guards_walk(bmap: XaiCfgMap, bnm: String, defs: XctAmap, pals: XctAmap, vis: XctAmap, eg: XctAmap) -> XctAmap {
    let b = (if vis.contains_key(bnm) { None } else { bmap.get(bnm) });
    if b.is_none() {
        eg
    } else {
        let vis1 = map_put(vis, bnm, true);
        let dp = xav_list_fold(
            (|st, ins| {
                let ds = nth(0, ins);
                let op = nth(1, ins);
                let as_ = nth(2, ins);
                let dn = (if (pairp(ds) && pairp(head(ds))) { head(head(ds)) } else { None });
                let d1 = (if stringp(dn) { map_put(head(st), dn, ins) } else { head(st) });
                let p1 = if (stringp(dn) &&
                        pairp(as_) &&
                        symbolp(head(as_)) &&
                        ((op == "h.refine") || (op == "l.copy") || (op == "h.copy") || (op == "l.mov"))) {
                    {
                        let pn = tail(st).get(head(as_).to_string());
                        if stringp(pn) {
                            map_put(tail(st), dn, pn)
                        } else {
                            tail(st)
                        }
                    }
                } else {
                    tail(st)
                };
                cons(d1, p1)
            }),
            cons(defs, pals),
            al_at(b, 2)
        );
        let d1 = head(dp);
        let p1 = tail(dp);
        let tm = al_at(b, 3);
        let top = nth(1, tm);
        let tas = nth(2, tm);
        if ((top == "jump") && pairp(tas)) {
            let tnm = xct_guard_arm_name(head(tas));
            let jargs = (if pairp(head(tas)) { tail(head(tas)) } else { tail(tas) });
            xct_entry_guards_walk(bmap, tnm, d1, xct_guard_edge_pals(bmap, tnm, jargs, p1), vis1, eg)
        } else if ((top == "br") && (xav_list_len(tas) >= 3) && symbolp(nth(0, tas))) {
            let cn = (nth(0, tas)).to_string();
            let t_arm = nth(1, tas);
            let f_arm = nth(2, tas);
            let t_nm = xct_guard_arm_name(t_arm);
            let f_nm = xct_guard_arm_name(f_arm);
            let t_tr = xct_guard_trap_blk_p(bmap, t_nm);
            let f_tr = xct_guard_trap_blk_p(bmap, f_nm);
            if (al_truthy(&(f_tr)) && (!al_truthy(&(t_tr)))) {
                let g = xct_match_guard_cond(cn, "l.eq", d1, p1);
                xct_entry_guards_walk(bmap, t_nm, d1, xct_guard_edge_pals(bmap, t_nm, xct_guard_arm_args(t_arm), p1), vis1, xct_guard_rec(eg, g))
            } else if (al_truthy(&(t_tr)) && (!al_truthy(&(f_tr)))) {
                let g = xct_match_guard_cond(cn, "l.ne", d1, p1);
                xct_entry_guards_walk(bmap, f_nm, d1, xct_guard_edge_pals(bmap, f_nm, xct_guard_arm_args(f_arm), p1), vis1, xct_guard_rec(eg, g))
            } else {
                eg
            }
        } else {
            eg
        }
    }
}

/// Parallel bind of edge arguments `jargs` onto target block parameter aliases in `acc`, reading original aliases from `p0`.
pub fn xct_guard_bind_jargs(bps: Vec<Val>, jargs: Vec<Val>, p0: XctAmap, acc: XctAmap) -> XctAmap {
    if (bps.is_none() || jargs.is_none()) {
        acc
    } else {
        let bp = head(bps);
        let a = head(jargs);
        let anm = (if symbolp(a) { a.to_string() } else { None });
        xct_guard_bind_jargs(tail(bps), tail(jargs), p0, if (stringp(anm) && p0.contains_key(anm)) {
            map_put(acc, bp, p0.get(anm))
        } else {
            map_del(acc, bp)
        })
    }
}

/// Record matched guard `(param-name tag hdr)` into `eg` map `param-name -> (tag . hdr)`.
// local
fn xct_guard_rec(eg: XctAmap, g: Val) -> XctAmap {
    if g.is_none() {
        eg
    } else {
        let pn = nth(0, g);
        let tg = nth(1, g);
        let hd = nth(2, g);
        let old = al_map_get_or(eg, pn, cons(-1, -1));
        map_put(eg, pn, cons((if (tg >= 0) { tg } else { head(old) }), (if (hd >= 0) { hd } else { tail(old) })))
    }
}

/// Extract parameter identifier from either a typed formal `(name ty ...)` or bare symbol `name`.
// local
fn xct_formal_name(fp: Val) -> Option<String> {
    let nm = (if pairp(fp) { xav_air_id(head(fp)) } else { xav_air_id(fp) });
    if stringp(nm) {
        nm
    } else {
        None
    }
}

/// Pass 1 of entry parameter seeding: map every function formal `fn-p[i] -> fn-p[i]` (handling bare-symbol formals).
// local
fn xct_guard_seed_fps(fps: Vec<Val>, acc: XctAmap) -> XctAmap {
    if fps.is_none() {
        acc
    } else {
        let fnm = xct_formal_name(head(fps));
        xct_guard_seed_fps(tail(fps), (if stringp(fnm) { map_put(acc, fnm, fnm) } else { acc }))
    }
}

/// Pass 2 of entry parameter seeding: overlay positional entry-block aliases `blk-p[i] -> fn-p[i]` without swapped-name clobber.
// local
fn xct_guard_seed_eps(fps: Vec<Val>, eps: Vec<Val>, acc: XctAmap) -> XctAmap {
    if (fps.is_none() || eps.is_none()) {
        acc
    } else {
        let fnm = xct_formal_name(head(fps));
        let ep = head(eps);
        let enm = (if stringp(ep) { ep } else { xct_formal_name(ep) });
        xct_guard_seed_eps(tail(fps), tail(eps), (if (stringp(fnm) && stringp(enm)) { map_put(acc, enm, fnm) } else { acc }))
    }
}

/// Collect straight-line entry-dominator type guards (`param-name -> (tag . hdr)`) of AIR-L function form `f`.
pub fn xct_entry_guards(f: Val) -> XctAmap {
    let pf = xct_parse_func(f);
    if (stringp(pf) || (al_at(pf, 2)).is_none()) {
        HashMap::new()
    } else {
        let eb = head(al_at(pf, 2));
        let fps = nth(2, f);
        let pals = xct_guard_seed_eps(fps, al_at(eb, 1), xct_guard_seed_fps(fps, HashMap::new()));
        xct_entry_guards_walk(al_at(pf, 3), al_at(eb, 0), HashMap::new(), pals, HashMap::new(), HashMap::new())
    }
}

/// Human-readable label of an override spec entry `oi`.
// local
fn xct_spec_label(oi: Val) -> String {
    if (oi == "str") {
        "s (str)"
    } else if (oi == "i64vec") {
        "v (i64-vec)"
    } else if (oi == "i64fix") {
        "n (i64-vec fixnum)"
    } else if (oi == "fix") {
        "x (fixnum)"
    } else if (oi == "rawbuf-s") {
        "p (rawbuf)"
    } else if (oi == "rawbuf-p") {
        "P (rawbuf)"
    } else if (pairp(oi) && al_eq(head(oi), sym("span"))) {
        concat((if (nth(1, oi) == "rawbuf-s") { "p=" } else { "P=" }), (nth(2, oi)).to_string())
    } else if (pairp(oi) && al_eq(head(oi), sym("fspan"))) {
        concat((if (nth(1, oi) == "rawbuf-s") { "p@" } else { "P@" }), (nth(2, oi)).to_string())
    } else if (pairp(oi) && al_eq(head(oi), sym("c"))) {
        "c[...] (C struct)"
    } else if (pairp(oi) && al_eq(head(oi), true)) {
        "r[...] (raw struct)"
    } else if pairp(oi) {
        "[...] (boxed struct)"
    } else {
        oi.to_string()
    }
}

/// Validate one override entry `oi` on parameter `#i` (`pnm`, AIR type `pty`, fact `fkind`, entry guard `(gtag . ghdr)`).
// local
fn xct_spec_one_err(name: String, i: i64, pnm: String, pty: String, fkind: String, gtag: i64, ghdr: i64, oi: Val) -> Option<String> {
    let pfx = concat(name, ": incompatible --ct-check spec '", xct_spec_label(oi), "' on parameter #", i.to_string(), " (", pnm, "): ");
    let raw_ptr_p = ((pty == "ptr") || (pty == "i64"));
    let val_p = (pty == "val");
    let tvec_fact_p = ((fkind == "i64-vec") || ((fkind == "i32-vec") || (fkind == "u8-vec")));
    let tvec_hdr_p = ((ghdr == 136) || ((ghdr == 184) || (ghdr == 248)));
    if (oi == "str") {
        if (!al_truthy(&(val_p))) {
            concat(pfx, "unboxed ", pty, " parameter cannot hold a tagged string")
        } else if ((fkind.len() > 0) && (!(fkind == "string"))) {
            concat(pfx, "AIR parameter fact is ", fkind, ", not string")
        } else if ((gtag >= 0) && (!(gtag == 2))) {
            concat(pfx, "entry guard requires tag ", gtag.to_string(), ", not string (tag 2)")
        } else {
            None
        }
    } else if ((oi == "i64vec") || (oi == "i64fix")) {
        if (!al_truthy(&(val_p))) {
            concat(pfx, "unboxed ", pty, " parameter cannot hold a tagged typed vector")
        } else if ((fkind.len() > 0) && (!al_truthy(&(tvec_fact_p)))) {
            concat(pfx, "AIR parameter fact is ", fkind, ", not i64-vec/i32-vec/u8-vec")
        } else if ((gtag >= 0) && (!(gtag == 5))) {
            concat(pfx, "entry guard requires tag ", gtag.to_string(), ", not typed vector (tag 5)")
        } else if ((ghdr >= 0) && (!al_truthy(&(tvec_hdr_p)))) {
            concat(pfx, "entry guard requires header ", ghdr.to_string(), ", not i64-vec/i32-vec/u8-vec")
        } else {
            None
        }
    } else if (oi == "fix") {
        if (!al_truthy(&(val_p))) {
            concat(pfx, "unboxed ", pty, " parameter cannot use tagged fixnum suffix x (omit suffix for raw scalar)")
        } else if ((fkind.len() > 0) && (!(fkind == "fix"))) {
            concat(pfx, "AIR parameter fact is ", fkind, ", not fix")
        } else if ((gtag >= 0) && (!(gtag == 0))) {
            concat(pfx, "entry guard requires tag ", gtag.to_string(), ", not fixnum (tag 0)")
        } else {
            None
        }
    } else if ((oi == "rawbuf-s") ||
        (oi == "rawbuf-p") ||
        (pairp(oi) &&
            (al_eq(head(oi), sym("c")) || al_eq(head(oi), sym("span")) || al_eq(head(oi), sym("fspan"))))) {
        if ((!al_truthy(&(val_p))) && (!al_truthy(&(raw_ptr_p)))) {
            concat(pfx, "unboxed ", pty, " parameter cannot hold a raw buffer/C-struct pointer")
        } else if (al_truthy(&(val_p)) && (fkind.len() > 0) && (!(fkind == "fix"))) {
            concat(pfx, "AIR parameter fact is ", fkind, ", not fix")
        } else if (al_truthy(&(val_p)) && (gtag >= 0) && (!(gtag == 0))) {
            concat(pfx, "entry guard requires tag ", gtag.to_string(), ", not fixnum (tag 0)")
        } else {
            None
        }
    } else if (pairp(oi) && al_eq(head(oi), true)) {
        if (!al_truthy(&(val_p))) {
            concat(pfx, "unboxed ", pty, " parameter cannot hold a raw Alien struct")
        } else if ((fkind.len() > 0) && (!((fkind == "raw-i64-struct") || (fkind == "vec")))) {
            concat(pfx, "AIR parameter fact is ", fkind, ", not raw-i64-struct/vec")
        } else if ((gtag >= 0) && (!(gtag == 5))) {
            concat(pfx, "entry guard requires tag ", gtag.to_string(), ", not raw struct (tag 5)")
        } else if ((ghdr >= 0) && (!(ghdr == 152))) {
            concat(pfx, "entry guard requires header ", ghdr.to_string(), ", not raw-i64-struct (152)")
        } else {
            None
        }
    } else if pairp(oi) {
        if (!al_truthy(&(val_p))) {
            concat(pfx, "unboxed ", pty, " parameter cannot hold a boxed Alien struct")
        } else if ((fkind.len() > 0) && (!(fkind == "vec"))) {
            concat(pfx, "AIR parameter fact is ", fkind, ", not vec (boxed struct)")
        } else if ((gtag >= 0) && (!(gtag == 5))) {
            concat(pfx, "entry guard requires tag ", gtag.to_string(), ", not boxed struct (tag 5)")
        } else if ((ghdr >= 0) && (!(ghdr == 104))) {
            concat(pfx, "entry guard requires header ", ghdr.to_string(), ", not boxed struct (104)")
        } else {
            None
        }
    } else {
        None
    }
}

/// Fail-closed validation of all explicit parameter kind overrides `ovr` against AIR-L function form `f`
/// (checking unboxed AIR parameter types, AIR `(fix)`/`(kind K)` facts, and straight-line entry-dominator trap guards).
/// Iterates `ovr` in sorted parameter-index order so diagnostics are independent of HAMT hash layout.
pub fn xct_spec_compat_err(name: String, f: Val, ovr: XctAmap) -> Option<String> {
    if (f.is_none() || (ovr.len() == 0)) {
        None
    } else {
        let ps = nth(2, f);
        let pv = (if pairp(ps) { apply(vec, ps) } else { vec![] });
        let n = pv.len();
        let eg = xct_entry_guards(f);
        xav_list_fold(
            (|err: Option<String>, i: i64| -> Option<String> {
                if (!err.is_none()) {
                    err
                } else if ((i < 0) || (i >= n)) {
                    concat(name, ": secret parameter index ", i.to_string(), " out of range (arity ", n.to_string(), ")")
                } else {
                    let p = al_at(pv, i);
                    let pnm0 = xct_formal_name(p);
                    let pnm = (if stringp(pnm0) { pnm0 } else { concat("#", i.to_string()) });
                    let pty = (if (pairp(p) && pairp(tail(p))) { xav_air_type_str(nth(1, p)) } else { "val" });
                    let fs = (if (pairp(p) && pairp(tail(p)) && pairp(tail(tail(p)))) { nth(2, p) } else { None });
                    let fkind = xct_param_fact_kind(fs);
                    let g = al_map_get_or(eg, pnm, cons(-1, -1));
                    xct_spec_one_err(name, i, pnm, pty, fkind, head(g), tail(g), ovr.get(i))
                }
            }),
            None,
            map_keys(ovr)
        )
    }
}

/// Build entry argument values, stamping `"p:arg<i>"`/`"c:arg<i>"` ONLY for explicit `p=<cap>`/`P=<cap>` preconditions
/// and `"ctx:arg<i>:<sz>"` ONLY for validated boxed `p@<sz>`/`P@<sz>` fixed-capacity context preconditions.
/// Records `"kspec" t` whenever any explicit kind override is active so trap-only non-returning runs fail closed.
pub fn xct_entry_args_zc(c: XaiCfgMap, kinds: XaiStrList, i: i64, idxs: Vec<Val>, ovr: XctAmap, prev_id: Val, acc: Vec<Val>) -> Val {
    let iset = xct_idx_set(idxs);
    let bm = (if prev_id.is_none() { xct_span_bind_maps(kinds, iset, ovr) } else { prev_id });
    let c0 = (if (ovr.len() > 0) { map_put(c, "kspec", true) } else { c });
    xct_entry_args_zc_loop(c0, kinds, i, iset, ovr, al_at(bm, 0), al_at(bm, 1), al_at(bm, 2), acc)
}

/// Tail loop of `xct-entry-args-zc` applying validated explicit `(pok, c2p, fpok)` borrowed-span bindings in O(P).
/// Guards tagged `"fix"` override against unboxed `"raw"` parameters (defense in depth: never stamp `kz=7` on raw scalars).
// local
fn xct_entry_args_zc_loop(c: XaiCfgMap, kinds: XaiStrList, i: i64, iset: XctAmap, ovr: XctAmap, pok: XctAmap, c2p: XctAmap, fpok: XctAmap, acc: Vec<Val>) -> Val {
    if kinds.is_none() {
        (c, reverse(acc))
    } else {
        let ki = head(kinds);
        let oi = ovr.get(i);
        let span_p = (pairp(oi) && al_eq(head(oi), sym("span")));
        let fspan_p = (pairp(oi) && al_eq(head(oi), sym("fspan")));
        let k = (if (al_truthy(&(span_p)) || al_truthy(&(fspan_p))) { nth(1, oi) } else { (if oi.is_none() { ki } else { (if ((oi == "fix") && (ki == "raw")) { "raw" } else { oi }) }) });
        let sec = iset.contains_key(i);
        let (c2, av0) = xct_entry_arg(c, k, i, sec);
        let av = (if (al_truthy(&(span_p)) && pok.contains_key(i)) { map_put(av0, 13, concat("p:arg", i.to_string())) } else { (if (al_truthy(&(fspan_p)) && fpok.contains_key(i)) { map_put(av0, 13, concat("ctx:arg", i.to_string(), ":", fpok.get(i).to_string())) } else { (if c2p.contains_key(i) { map_put(av0, 13, concat("c:", c2p.get(i))) } else { av0 }) }) });
        xct_entry_args_zc_loop(c2, tail(kinds), al_wrap((i + 1)), iset, ovr, pok, c2p, fpok, cons(av, acc))
    }
}

/// Pop one SCC rooted at `u` from Tarjan stack `tstk`, clearing `onstk` (`arr[2*n + x]`) in place, then tail-resuming `xct-tarjan-run`.
// local
// !unique: arr: !i64-vec
fn xct_tarjan_pop(u: i64, i: i64, n: i64, nbrs: Vec<Val>, nmv: Vec<Val>, self_: Vec<i64>, rest: Vec<Val>, arr: Vec<i64>, tmr: i64, tstk: Vec<Val>, rec: XctAmap, comp: Vec<Val>, cnt: i64) -> XctAmap {
    let x = head(tstk);
    let ts1 = tail(tstk);
    let a1: Vec<i64> = i64_vec_set(arr, al_wrap((al_wrap((2 * n)) + x)), 0); // !unique
    let c1 = cons(x, comp);
    let n1 = al_wrap((cnt + 1));
    if (x == u) {
        let rec1 = if ((n1 > 1) || (al_at(self_, u) == 1)) {
            xav_list_fold(
                (|m: XctAmap, id: i64| -> XctAmap {
                    map_put(m, al_at(nmv, id), true)
                }),
                rec,
                c1
            )
        } else {
            rec
        };
        xct_tarjan_run(i, n, nbrs, nmv, self_, rest, a1, tmr, ts1, rec1)
    } else {
        xct_tarjan_pop(u, i, n, nbrs, nmv, self_, rest, a1, tmr, ts1, rec, c1, n1)
    }
}

/// Iterative Tarjan SCC over explicit DFS stack `cstk` using one affine `!i64-vec` (`[0..n)=disc`, `[n..2n)=low`, `[2n..3n)=onstk`), strict O(F + E).
// local
// !unique: arr: !i64-vec
fn xct_tarjan_run(i: i64, n: i64, nbrs: Vec<Val>, nmv: Vec<Val>, self_: Vec<i64>, cstk: Vec<Val>, arr: Vec<i64>, tmr: i64, tstk: Vec<Val>, rec: XctAmap) -> XctAmap {
    if cstk.is_none() {
        if (i >= n) {
            rec
        } else if (al_at(arr, i) >= 0) {
            xct_tarjan_run(al_wrap((i + 1)), n, nbrs, nmv, self_, None, arr, tmr, tstk, rec)
        } else {
            let a1: Vec<i64> = i64_vec_set(arr, i, tmr); // !unique
            let a2: Vec<i64> = i64_vec_set(a1, al_wrap((n + i)), tmr); // !unique
            let a3: Vec<i64> = i64_vec_set(a2, al_wrap((al_wrap((2 * n)) + i)), 1); // !unique
            xct_tarjan_run(al_wrap((i + 1)), n, nbrs, nmv, self_, vec![cons(i, al_at(nbrs, i))], a3, al_wrap((tmr + 1)), cons(i, tstk), rec)
        }
    } else {
        let top = head(cstk);
        let u = head(top);
        let rem = tail(top);
        let rest = tail(cstk);
        if pairp(rem) {
            let w = head(rem);
            let cstk1 = cons(cons(u, tail(rem)), rest);
            let dw = al_at(arr, w);
            if (dw < 0) {
                let a1: Vec<i64> = i64_vec_set(arr, w, tmr); // !unique
                let a2: Vec<i64> = i64_vec_set(a1, al_wrap((n + w)), tmr); // !unique
                let a3: Vec<i64> = i64_vec_set(a2, al_wrap((al_wrap((2 * n)) + w)), 1); // !unique
                xct_tarjan_run(i, n, nbrs, nmv, self_, cons(cons(w, al_at(nbrs, w)), cstk1), a3, al_wrap((tmr + 1)), cons(w, tstk), rec)
            } else if (al_at(arr, al_wrap((al_wrap((2 * n)) + w))) == 1) {
                let lu = al_at(arr, al_wrap((n + u)));
                xct_tarjan_run(i, n, nbrs, nmv, self_, cstk1, (if (dw < lu) { i64_vec_set(arr, al_wrap((n + u)), dw) } else { arr }), tmr, tstk, rec)
            } else {
                xct_tarjan_run(i, n, nbrs, nmv, self_, cstk1, arr, tmr, tstk, rec)
            }
        } else {
            let lu = al_at(arr, al_wrap((n + u)));
            let du = al_at(arr, u);
            let a1: Vec<i64> = if pairp(rest) {
                {
                    let p = head(head(rest));
                    let lp = al_at(arr, al_wrap((n + p)));
                    if (lu < lp) {
                        i64_vec_set(arr, al_wrap((n + p)), lu)
                    } else {
                        arr
                    }
                }
            } else {
                arr
            }; // !unique
            if (lu == du) {
                xct_tarjan_pop(u, i, n, nbrs, nmv, self_, rest, a1, tmr, tstk, rec, None, 0)
            } else {
                xct_tarjan_run(i, n, nbrs, nmv, self_, rest, a1, tmr, tstk, rec)
            }
        }
    }
}

/// Build dense integer adjacency vector and self-loop flags from call graph `adj` (`fn -> callee-set-map`) in O(F + E).
// local
// !unique: nbrs: (!vec any), self_: !i64-vec
fn xct_cg_build_dense(i: i64, n: i64, nmv: Vec<Val>, id_m: XctAmap, adj: XctAmap, nbrs: Vec<Val>, self_: Vec<i64>) -> (Vec<Val>, Vec<i64>) {
    if (i >= n) {
        (nbrs, self_)
    } else {
        let cs = adj.get(al_at(nmv, i));
        let st = if mapp(cs) {
            al_map_fold((|acc, c: String, _v| {
                if id_m.contains_key(c) {
                    let ci = id_m.get(c);
                    if (ci == i) {
                        cons(head(acc), true)
                    } else {
                        cons(cons(ci, head(acc)), tail(acc))
                    }
                } else {
                    acc
                }
            }), cons(None, None), cs)
        } else {
            cons(None, None)
        };
        xct_cg_build_dense(al_wrap((i + 1)), n, nmv, id_m, adj, vec_set(nbrs, i, head(st)), (if al_truthy(&(tail(st))) { i64_vec_set(self_, i, 1) } else { self_ }))
    }
}

/// Return the set of functions in call graph `adj` (`fn -> callee-set-map`) lying on any directed cycle (`u ->+ u`) in O(F + E).
// local
fn xct_cg_rec_fns(adj: XctAmap) -> XctAmap {
    let n = adj.len();
    if (n == 0) {
        HashMap::new()
    } else {
        let st = al_map_fold((|acc, u: String, _cs| {
            let k = al_at(acc, 0);
            vec![al_wrap((k + 1)), map_put(al_at(acc, 1), u, k), cons(u, al_at(acc, 2))]
        }), vec![0, HashMap::new(), None], adj);
        let id_m = al_at(st, 1);
        let nmv = apply(vec, reverse(al_at(st, 2)));
        let (nbrs, self_) = xct_cg_build_dense(0, n, nmv, id_m, adj, vec![None; (n) as usize], vec![0; (n) as usize]);
        xct_tarjan_run(0, n, nbrs, nmv, self_, None, vec![-1; (al_wrap((3 * n))) as usize], 0, None, HashMap::new())
    }
}

/// Precompute all statically recursive AIR-L functions (direct or mutual cycles) in `fns` in O(F + E).
pub fn xct_precompute_rec_fns(fns: XaiCfgMap, rt_mode: bool) -> XctAmap {
    let adj = al_map_fold((|acc: XctAmap, fn_: String, f| -> XctAmap {
        let bs = (if (pairp(f) && (xav_list_len(f) >= 4)) { tail(tail(tail(f))) } else { None });
        map_put(acc, fn_, xct_air_cg_blks(bs, fns, rt_mode, HashMap::new()))
    }), HashMap::new(), fns);
    xct_cg_rec_fns(adj)
}

/// Collect direct module-callee names from AIR-L blocks `bs` into deduplicated set `seen`.
// local
fn xct_air_cg_blks(bs: Val, fns: XaiCfgMap, rt_mode: bool, seen: XctAmap) -> XctAmap {
    if bs.is_none() {
        seen
    } else {
        let b = head(bs);
        if (pairp(b) && (xav_air_id(head(b)) == "block") && (xav_list_len(b) >= 4)) {
            xct_air_cg_blks(tail(bs), fns, rt_mode, xct_air_cg_forms(tail(tail(tail(b))), fns, rt_mode, seen))
        } else {
            xct_air_cg_blks(tail(bs), fns, rt_mode, seen)
        }
    }
}

/// Collect direct module-callee names from one AIR-L block's instructions and terminator into `seen`.
// local
fn xct_air_cg_forms(forms: Val, fns: XaiCfgMap, rt_mode: bool, seen: XctAmap) -> XctAmap {
    if (!pairp(forms)) {
        seen
    } else {
        let fm = head(forms);
        if (pairp(fm) && (xav_air_id(head(fm)) == "attrs")) {
            xct_air_cg_forms(tail(forms), fns, rt_mode, seen)
        } else {
            let (ok, p, _err) = xav_air_parse_inst(fm);
            let op = (if al_truthy(&(ok)) { nth(1, p) } else { "" });
            let args = (if al_truthy(&(ok)) { nth(2, p) } else { None });
            let call_p = if al_truthy(&(ok)) {
                if (op == "call") {
                    true
                } else {
                    if (op == "tailcall") {
                        true
                    } else {
                        if (op == "call.u") {
                            true
                        } else {
                            if (op == "tailcall.u") {
                                true
                            } else {
                                (if al_truthy(&(rt_mode)) { ((op == "call.rt") || (op == "tailcall.rt")) } else { None })
                            }
                        }
                    }
                }
            } else {
                None
            };
            let tgt = (if (al_truthy(&(call_p)) && pairp(args)) { xct_sym_name(head(args)) } else { None });
            let seen2 = (if (stringp(tgt) && fns.contains_key(tgt)) { map_put(seen, tgt, true) } else { seen });
            xct_air_cg_forms(tail(forms), fns, rt_mode, seen2)
        }
    }
}

/// Precompute all statically recursive MIR functions (direct or mutual call/tail-branch cycles) in `mfns` in O(F + E).
pub fn xcb_precompute_rec_fns(mfns: XaiCfgMap, a64_p: bool) -> XctAmap {
    let adj = al_map_fold((|acc: XctAmap, lbl: String, ent| -> XctAmap {
        let insts = (if (pairp(ent) && (xav_list_len(ent) >= 5)) { nth(4, ent) } else { None });
        map_put(acc, lbl, xcb_mir_cg_insts(insts, mfns, a64_p, HashMap::new()))
    }), HashMap::new(), mfns);
    xct_cg_rec_fns(adj)
}

/// Collect direct module-function call and tail-transfer targets from MIR instruction list `insts` into `seen`.
// local
fn xcb_mir_cg_insts(insts: Val, mfns: XaiCfgMap, a64_p: bool, seen: XctAmap) -> XctAmap {
    if (!pairp(insts)) {
        seen
    } else {
        let ins = head(insts);
        let op = (if pairp(ins) { head(ins) } else { None });
        let al = (if pairp(ins) { xav_list_len(ins) } else { 0 });
        let tgt = (if (!pairp(ins)) { None } else { (if al_truthy(&(a64_p)) { (if ((al_eq(op, sym("bl")) || al_eq(op, sym("b"))) && (al >= 2)) { nth(1, ins) } else { (if ((al_eq(op, sym("bcond")) || al_eq(op, sym("cbz")) || al_eq(op, sym("cbnz"))) && (al >= 3)) { nth(2, ins) } else { (if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && (al >= 4)) { nth(3, ins) } else { None }) }) }) } else { (if (numberp(op) && ((op == 9) || (op == 7)) && (al >= 2)) { nth(1, ins) } else { (if (numberp(op) && ((op == 5) || (op == 6)) && (al >= 3)) { nth(2, ins) } else { None }) }) }) });
        let seen2 = (if (stringp(tgt) && mfns.contains_key(tgt)) { map_put(seen, tgt, true) } else { seen });
        xcb_mir_cg_insts(tail(insts), mfns, a64_p, seen2)
    }
}

/// Extract the explicit `(ev ... (air-fn NAME))` tag from MIR entry `fe`, or nil when absent.
pub fn xcb_mir_air_tag(fe: Val) -> Option<String> {
    let ev = (if (pairp(fe) && (xav_list_len(fe) >= 7)) { nth(6, fe) } else { None });
    if (pairp(ev) && al_eq(head(ev), sym("ev"))) {
        xav_t2_find_air_fn_tag(ev)
    } else {
        None
    }
}

/// True when every byte of `s` in `[i, n)` is an ASCII digit `'0'..'9'`.
// local
fn xcb_digits_p(s: String, i: i64, n: i64) -> bool {
    if (i >= n) {
        true
    } else if al_truthy(&({
        let c = al_at(s, i);
        ((c >= 48) && (c <= 57))
    })) {
        xcb_digits_p(s, al_wrap((i + 1)), n)
    } else {
        None
    }
}

/// True when `lbl` has the compiler-generated numbered MIR label form `xfn_<digits>`.
pub fn xcb_gen_mir_lbl_p(lbl: String) -> bool {
    if (lbl.len() > 4) {
        if al_truthy(&(xav_str_starts_with_p(lbl, "xfn_"))) {
            xcb_digits_p(lbl, 4, lbl.len())
        } else {
            None
        }
    } else {
        None
    }
}

/// True when untagged MIR label `lbl` may bind by exact name (`all-in-fns` or non-generated symbol name).
pub fn xcb_exact_lbl_ok_p(lbl: String, all_in_fns: bool) -> bool {
    (if al_truthy(&(all_in_fns)) { all_in_fns } else { (!al_truthy(&(xcb_gen_mir_lbl_p(lbl)))) })
}

/// Resolve AIR-L function matching MIR entry `fe`: `(values f err)`. Rejects unresolved or conflicting explicit
/// `(air-fn NAME)` tags when AIR-L is present, and consults validated `mnames[lbl]` when selecting a raw MIR label.
pub fn xcb_mir_air_fn(fns: XaiCfgMap, mnames: XaiCfgMap, by_air: Val, fe: Val, lbl: String) -> Val {
    let anm = xcb_mir_air_tag(fe);
    if stringp(anm) {
        if (!fns.contains_key(anm)) {
            (None, concat(lbl, ": MIR air-fn tag '", anm, "' names absent AIR-L function"))
        } else if ((!by_air.is_none()) && (!(anm == by_air))) {
            (None, concat(lbl, ": MIR air-fn tag '", anm, "' disagrees with AIR function '", by_air, "'"))
        } else {
            (fns.get(anm), None)
        }
    } else if (!by_air.is_none()) {
        (fns.get(by_air), None)
    } else {
        let mair = mnames.get(lbl);
        if (stringp(mair) && fns.contains_key(mair)) {
            (fns.get(mair), None)
        } else {
            (None, None)
        }
    }
}

/// Priority of MIR label `l` matching AIR name `by-air`: 3 = explicit `air-fn` tag, 2 = exact name matching `mnames`, 1 = positional, 0 = none.
pub fn xcb_mir_bind_prio(mfns: XaiCfgMap, mnames: XaiCfgMap, l: String, by_air: String, all_in_fns: bool) -> i64 {
    let tag = xcb_mir_air_tag(mfns.get(l));
    if stringp(tag) {
        if (tag == by_air) {
            3
        } else {
            0
        }
    } else if (al_truthy(&(xcb_exact_lbl_ok_p(l, all_in_fns))) && (l == by_air) && (mnames.get(l) == by_air)) {
        2
    } else if (mnames.get(l) == by_air) {
        1
    } else {
        0
    }
}

/// Return the byte index of the last `/` in `fn` in `O(L)` time, or `-1` when `fn` contains no `/`.
// local
fn xct_air_last_slash(fn_: String, pos: i64, last: i64) -> i64 {
    let k = string_find(fn_, "/", pos);
    if (k < 0) {
        last
    } else {
        xct_air_last_slash(fn_, al_wrap((k + 1)), k)
    }
}

/// Index the bare leaf name after the last `/` of `fn` into `smap` (`leaf -> list of matching full names`) in `O(L)`.
// local
fn xct_air_idx_one(fn_: String, smap: XctAmap) -> XctAmap {
    let k = xct_air_last_slash(fn_, 0, -1);
    if (k < 0) {
        smap
    } else {
        let leaf = (&fn_[al_wrap((k + 1))..fn_.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
        map_put(smap, leaf, cons(fn_, al_map_get_or(smap, leaf, None)))
    }
}

/// Build O(1) bare-leaf lookup index `leaf -> list of matching full names` across AIR-L function list `names` in `O(sum L)`.
pub fn xct_build_air_idx(names: Vec<Val>) -> XctAmap {
    xav_list_fold(
        (|m: XctAmap, fn_: String| -> XctAmap {
            xct_air_idx_one(fn_, m)
        }),
        HashMap::new(),
        names
    )
}

/// Resolve requested AIR-L function `want` in O(1) for exact and bare-leaf names via `fns` + `aidx`, falling back to
/// `xct-resolve-name-ex` only when `want` itself contains `/` (or `aidx` is nil).
pub fn xct_resolve_name_idx(fns: XaiCfgMap, names: Vec<Val>, aidx: Val, want: String, exact_p: bool) -> Val {
    if fns.contains_key(want) {
        (want, None)
    } else if al_truthy(&(exact_p)) {
        (None, concat("function not found: ", want))
    } else if (mapp(aidx) && (string_find(want, "/", 0) < 0)) {
        let hits = al_map_get_or(aidx, want, None);
        if hits.is_none() {
            (None, concat("function not found: ", want))
        } else if tail(hits).is_none() {
            (head(hits), None)
        } else {
            (None, concat("ambiguous function name ", want, ": ", hits.to_string()))
        }
    } else {
        xct_resolve_name_ex(names, want, None)
    }
}

/// Build O(1) MIR label resolution index `by-air -> (vec prio lbl tied)` once per dump in O(F).
pub fn xcb_build_mir_idx(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: Vec<Val>, all_in_fns: bool) -> XctAmap {
    xav_list_fold(
        (|acc: XctAmap, l: String| -> XctAmap {
            let tag = xcb_mir_air_tag(mfns.get(l));
            let mn = (if stringp(tag) { tag } else { mnames.get(l) });
            let p = (if stringp(tag) { 3 } else { (if (stringp(mn) && al_truthy(&(xcb_exact_lbl_ok_p(l, all_in_fns))) && (l == mn)) { 2 } else { (if stringp(mn) { 1 } else { 0 }) }) });
            if ((p == 0) || (!stringp(mn))) {
                acc
            } else {
                let old = acc.get(mn);
                if (old.is_none() || (p > al_at(old, 0))) {
                    map_put(acc, mn, vec![p, l, None])
                } else if (p == al_at(old, 0)) {
                    map_put(acc, mn, vec![p, al_at(old, 1), true])
                } else {
                    acc
                }
            }
        }),
        HashMap::new(),
        labels
    )
}

/// Resolve the unique highest-priority MIR label matching AIR name `by-air` using precomputed `midx` (O(1)) or fallback scan.
pub fn xcb_resolve_mir_lbl(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: Vec<Val>, midx: Val, by_air: String, all_in_fns: bool) -> Val {
    if mapp(midx) {
        let e = midx.get(by_air);
        if e.is_none() {
            (None, None)
        } else if al_truthy(&(al_at(e, 2))) {
            (None, concat("ambiguous MIR binding for AIR function ", by_air))
        } else {
            (al_at(e, 1), None)
        }
    } else {
        xcb_resolve_mir_lbl_loop(mfns, mnames, labels, by_air, all_in_fns, 0, None, None)
    }
}

/// Pick the unique MIR label for `want`/`by-air` in O(1) via precomputed `midx` (`nil` falls back to scan).
pub fn xcb_pick_mir_lbl(fns: XaiCfgMap, mfns: XaiCfgMap, mnames: XaiCfgMap, labels: Vec<Val>, midx: Val, by_air: Val, want: String, exact_p: bool, all_in_fns: bool) -> Val {
    if (!by_air.is_none()) {
        let (rl, re) = xcb_resolve_mir_lbl(mfns, mnames, labels, midx, by_air, all_in_fns);
        if (!re.is_none()) {
            (None, re)
        } else if (!rl.is_none()) {
            (rl, None)
        } else if ((!al_truthy(&(exact_p))) && mfns.contains_key(want)) {
            let anm = xcb_mir_air_tag(mfns.get(want));
            if stringp(anm) {
                (None, if (!fns.contains_key(anm)) {
                    concat(want, ": MIR air-fn tag '", anm, "' names absent AIR-L function")
                } else {
                    concat(want, ": MIR air-fn tag '", anm, "' disagrees with AIR function '", by_air, "'")
                })
            } else {
                (None, None)
            }
        } else {
            (None, None)
        }
    } else if ((!al_truthy(&(exact_p))) && mfns.contains_key(want)) {
        (want, None)
    } else {
        (None, None)
    }
}

/// Tail loop scanning `labels` for the unique highest-priority MIR binding to `by-air`.
// local
fn xcb_resolve_mir_lbl_loop(mfns: XaiCfgMap, mnames: XaiCfgMap, labels: Vec<Val>, by_air: String, all_in_fns: bool, bp: i64, bl: Val, tied: bool) -> Val {
    if labels.is_none() {
        if al_truthy(&(tied)) {
            (None, concat("ambiguous MIR binding for AIR function ", by_air))
        } else {
            (bl, None)
        }
    } else {
        let l = head(labels);
        let p = xcb_mir_bind_prio(mfns, mnames, l, by_air, all_in_fns);
        if (p > bp) {
            xcb_resolve_mir_lbl_loop(mfns, mnames, tail(labels), by_air, all_in_fns, p, l, None)
        } else if ((p > 0) && (p == bp)) {
            xcb_resolve_mir_lbl_loop(mfns, mnames, tail(labels), by_air, all_in_fns, bp, bl, true)
        } else {
            xcb_resolve_mir_lbl_loop(mfns, mnames, tail(labels), by_air, all_in_fns, bp, bl, tied)
        }
    }
}

/// Tail helper for `xcb-mir-pos-order-ok-p`: checks equal length, no contradicting `(air-fn NAME)` tag, no untagged
/// `fns` label contradicting its positional `lnames` entry, and strictly increasing IDs across untagged `xfn_<digits>` labels.
// local
fn xcb_mir_pos_order_loop(mir: Vec<Val>, lnames: Vec<Val>, fns: XaiCfgMap, prev_id: i64) -> bool {
    if (mir.is_none() && lnames.is_none()) {
        true
    } else if (mir.is_none() || lnames.is_none()) {
        None
    } else {
        let e = head(mir);
        let tag = xcb_mir_air_tag(e);
        let lbl = (if pairp(e) { nth(0, e) } else { None });
        if (stringp(tag) && (!(tag == head(lnames)))) {
            None
        } else if (tag.is_none() && stringp(lbl) && fns.contains_key(lbl) && (!(lbl == head(lnames)))) {
            None
        } else if (tag.is_none() && stringp(lbl) && al_truthy(&(xcb_gen_mir_lbl_p(lbl)))) {
            let id = xcb_digits(
                (&lbl[4..lbl.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                0,
                0
            );
            if (numberp(id) && (id > prev_id)) {
                xcb_mir_pos_order_loop(tail(mir), tail(lnames), fns, id)
            } else {
                None
            }
        } else {
            xcb_mir_pos_order_loop(tail(mir), tail(lnames), fns, prev_id)
        }
    }
}

/// True when `mir` and `lnames` have equal length, no explicit `(air-fn NAME)` tag or untagged `fns` label contradicts
/// its positional `lnames` entry, and untagged generated `xfn_<digits>` labels are strictly increasing.
pub fn xcb_mir_pos_order_ok_p(mir: Vec<Val>, lnames: Vec<Val>, fns: XaiCfgMap) -> bool {
    xcb_mir_pos_order_loop(mir, lnames, fns, -1)
}

/// True when every untagged MIR entry label in `mir` matches a function name in `fns` (pure name-matched dump).
pub fn xcb_mir_all_untagged_in_fns_p(mir: Vec<Val>, fns: XaiCfgMap) -> bool {
    if mir.is_none() {
        true
    } else if al_truthy(&({
        let e = head(mir);
        let lbl = (if pairp(e) { nth(0, e) } else { None });
        ((!stringp(lbl)) || (stringp(xcb_mir_air_tag(e)) || fns.contains_key(lbl)))
    })) {
        xcb_mir_all_untagged_in_fns_p(tail(mir), fns)
    } else {
        None
    }
}

/// True when `mir` contains any untagged compiler-generated numbered label `xfn_<digits>`.
pub fn xcb_mir_has_untagged_gen_p(mir: Vec<Val>) -> bool {
    if mir.is_none() {
        None
    } else if al_truthy(&({
        let e = head(mir);
        let lbl = (if pairp(e) { nth(0, e) } else { None });
        if stringp(lbl) {
            (if xcb_mir_air_tag(e).is_none() { xcb_gen_mir_lbl_p(lbl) } else { None })
        } else {
            None
        }
    })) {
        true
    } else {
        xcb_mir_has_untagged_gen_p(tail(mir))
    }
}

/// Choose the recorded AIR name for MIR entry `fe`: explicit `(air-fn NAME)`, then eligible exact `fns` match
/// (`all-in-fns` with positional order, or non-`xfn_<digits>` label in a purely symbolic untagged dump), else positional `lnames`.
pub fn xcb_mir_put_name(nm: XaiCfgMap, lbl: String, fe: Val, fns: XaiCfgMap, lnames: Vec<Val>, all_in_fns: bool) -> XaiCfgMap {
    let tag = xcb_mir_air_tag(fe);
    if stringp(tag) {
        map_put(nm, lbl, tag)
    } else if (al_truthy(&(all_in_fns)) &&
        fns.contains_key(lbl) &&
        (pairp(lnames) || (!al_truthy(&(xcb_gen_mir_lbl_p(lbl)))))) {
        map_put(nm, lbl, lbl)
    } else if pairp(lnames) {
        map_put(nm, lbl, head(lnames))
    } else {
        nm
    }
}

/// True when function `fn` lies on a static or observed recursive call cycle (direct or mutual).
pub fn xct_fn_rec_p(c: XaiCfgMap, fn_: String) -> bool {
    (al_map_get_or(c, "rec-fns", HashMap::new())).contains_key(fn_)
}

/// True when `l.alloca` region `id` belongs to a recursive function (definite-init and `fld` must fail closed).
pub fn xct_alloca_rec_p(c: XaiCfgMap, id: String) -> bool {
    let ow = (al_map_get_or(c, "alown", HashMap::new())).get(id);
    (if stringp(ow) { xct_fn_rec_p(c, ow) } else { None })
}

/// If `fn` is already in `c["act-stack"]`, mark `fn` and every function in the active cycle sticky in `c["rec-fns"]`.
pub fn xct_rec_mark(c: XaiCfgMap, fn_: String) -> XaiCfgMap {
    let stk = c.get("act-stack");
    if (!(al_truthy(&(xav_list_any_p(
        (|s: String| -> bool {
            (s == fn_)
        }),
        stk
    ))))) {
        c
    } else {
        xct_rec_mark_loop(c, stk, fn_)
    }
}

/// Mark active stack frames down to cycle target `stop` in `c["rec-fns"]`, bumping `sver` on any new entry.
// local
fn xct_rec_mark_loop(c: XaiCfgMap, stk: Vec<Val>, stop: String) -> XaiCfgMap {
    if stk.is_none() {
        c
    } else {
        let s = head(stk);
        let rf = al_map_get_or(c, "rec-fns", HashMap::new());
        let c1 = if rf.contains_key(s) {
            c
        } else {
            map_put(map_put(c, "rec-fns", map_put(rf, s, true)), "sver", al_wrap((al_map_get_or(c, "sver", 0) + 1)))
        };
        if (s == stop) {
            c1
        } else {
            xct_rec_mark_loop(c1, tail(stk), stop)
        }
    }
}

/// Level A transfer for `l.alloca (i N)`: creates a fresh field-tracked stack region with exact requested byte size
/// `alsz[site] = N` whose unwritten bytes read as secret (`ms = t, cs = t`, empty `fld` map, zero definite-init facts).
/// Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
pub fn xct_eval_alloca(c: XaiCfgMap, dst: String, args: Vec<Val>) -> XaiCfgMap {
    let n = (if pairp(args) { xct_imm(head(args)) } else { None });
    let fn_ = c.get("fn");
    let site = concat(fn_, "@al@", dst);
    if (n.is_none() || (n < 1) || (n > 65536)) {
        xct_viol(c, concat(xct_where(c), ": invalid l.alloca size (fail closed)"))
    } else {
        let c0 = xct_rg_put(c, site, true, true, None, "obj");
        let c1 = if al_truthy(&(xct_fn_rec_p(c0, fn_))) {
            xct_fld_kill(c0, site)
        } else {
            xct_fld_init(c0, site, HashMap::new())
        };
        let c2 = map_put(map_put(c1, "alsz", map_put(al_map_get_or(c1, "alsz", HashMap::new()), site, n)), "alown", map_put(al_map_get_or(c1, "alown", HashMap::new()), site, fn_));
        let pfx = concat("di:", site, ":");
        let f1 = xav_list_fold(
            (|acc: XctAmap, k: String| -> XctAmap {
                if al_truthy(&(xav_str_starts_with_p(k, pfx))) {
                    map_del(acc, k)
                } else {
                    acc
                }
            }),
            c2.get("facts"),
            map_keys(c2.get("facts"))
        );
        xct_def(
            map_put(c2, "facts", f1),
            dst,
            xct_with_po(xct_mk(None, 0, 0, None, None, map_put(HashMap::new(), site, true), None), 0)
        )
    }
}

/// True when `kind` is one of the trusted `--ct-leaf`-audited HW leaf summary kinds that may never be shadowed by a stub.
pub fn xct_rt_hw_leaf_kind_p(kind: Val) -> bool {
    (
        stringp(kind) &&
        (
            (kind == "hw-probe") ||
            (
                (kind == "zc-gcm-hw") ||
                (
                    (kind == "zc-cc-hw") ||
                    ((kind == "zc-cc-blk-hw") || ((kind == "zc-cc-xor-hw") || (kind == "zc-shani")))
                )
            )
        )
    )
}

/// Level A `l.alloca` span check for scalar/vector access `[base + disp (+ idx*sc)]` of width `w`: `(values oerr widen-p)`.
pub fn xct_alloca_access_check(c: XaiCfgMap, ids: XaiStrList, base: Val, indexed: bool, idx: Val, sc: Val, disp: Val, raw_orel: Val, w: i64) -> Val {
    let alsz = c.get("alsz");
    if (alsz.is_none() ||
        (!(al_truthy(&(xav_list_any_p(
            (|id: String| -> bool {
                alsz.contains_key(id)
            }),
            ids
        )))))) {
        (None, None)
    } else if ((!al_truthy(&(fixnump(w)))) || (w <= 0) || (w > 65536)) {
        ("invalid access width on l.alloca region (fail closed)", true)
    } else {
        let po = xct_po(base);
        let d = (if numberp(disp) { disp } else { None });
        let exact_off = (if ((!al_truthy(&(indexed))) && numberp(raw_orel)) { raw_orel } else { (if (al_truthy(&(indexed)) &&
            numberp(po) &&
            numberp(d) &&
            numberp(sc) &&
            (sc >= 0) &&
            (sc <= 1024) &&
            (!idx.is_none()) &&
            al_truthy(&(xct_known_p(idx)))) { {
            let k = xct_ko(idx);
            let p1 = xcb_fx_add(po, d);
            if (p1.is_none() || (k < -67108864) || (k > 67108864)) {
                None
            } else {
                xcb_fx_add(p1, al_wrap((k * sc)))
            }
        } } else { None }) });
        let bnd_hi = (if (!exact_off.is_none()) { None } else { (if ((!al_truthy(&(indexed))) &&
            pairp(raw_orel) &&
            numberp(tail(raw_orel)) &&
            (head(raw_orel) >= 0)) { xcb_fx_add(tail(raw_orel), w) } else { (if (al_truthy(&(indexed)) &&
            numberp(xct_po_lb(po)) &&
            numberp(xct_po_ub(po)) &&
            numberp(d) &&
            numberp(sc) &&
            (sc >= 0) &&
            (sc <= 1024) &&
            (!idx.is_none()) &&
            al_truthy(&(xct_nn(idx))) &&
            numberp(xct_max_of(idx)) &&
            (xct_max_of(idx) <= 67108864)) { {
            let lo1 = xcb_fx_add(xct_po_lb(po), d);
            let hi1 = xcb_fx_add(xct_po_ub(po), d);
            let sw = xcb_fx_add(al_wrap((xct_max_of(idx) * sc)), w);
            if ((!lo1.is_none()) && (lo1 >= 0) && (!hi1.is_none()) && (!sw.is_none())) {
                xcb_fx_add(hi1, sw)
            } else {
                None
            }
        } } else { None }) }) });
        xcb_alloca_chk_ids(alsz, ids, exact_off, bnd_hi, w, None, None)
    }
}

/// Exact set equality for `rs`, `ln`, or definite-init maps (`nil`, `'bot`, or `map -> t`) without `map-keys`.
pub fn xct_set_eq_p(a: Val, b: Val) -> bool {
    if al_eq(a, b) {
        true
    } else if (a.is_none() || b.is_none() || al_eq(a, sym("bot")) || al_eq(b, sym("bot"))) {
        None
    } else if (!(a.len() == b.len())) {
        None
    } else {
        al_map_fold((|ok: bool, k, _v| -> bool {
            (if al_truthy(&(ok)) { b.contains_key(k) } else { None })
        }), true, a)
    }
}

/// Exact structural equality of two abstract values (direct O(1)/O(|rs|+|ln|) zero-alloc check).
pub fn xct_same_p(a: Val, b: Val) -> bool {
    if al_eq(a, b) {
        true
    } else if (a.is_none() || b.is_none()) {
        None
    } else {
        if al_eq((!xct_s(a).is_none()), (!xct_s(b).is_none())) {
            if (xct_kz(a) == xct_kz(b)) {
                if (xct_ko(a) == xct_ko(b)) {
                    if al_eq((!xct_hz(a).is_none()), (!xct_hz(b).is_none())) {
                        if al_eq((!xct_fx(a).is_none()), (!xct_fx(b).is_none())) {
                            if al_eq((!xct_nn(a).is_none()), (!xct_nn(b).is_none())) {
                                if al_eq((!xct_sm(a).is_none()), (!xct_sm(b).is_none())) {
                                    if (xct_so(a) == xct_so(b)) {
                                        if (xct_po(a) == xct_po(b)) {
                                            if (xct_lb(a) == xct_lb(b)) {
                                                if (xct_uub(a) == xct_uub(b)) {
                                                    if (xct_zct(a) == xct_zct(b)) {
                                                        if al_truthy(&(xct_set_eq_p(xct_rs(a), xct_rs(b)))) {
                                                            xct_set_eq_p(xct_ln(a), xct_ln(b))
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

/// Push `,xct-ser(v)` for each abstract argument `v` in `avs` into `!strbuf` `sb` in O(N).
// local
// !unique: sb: !strbuf
fn xct_ser_list_push(avs: Vec<Val>, sb: Strbuf) -> String {
    if avs.is_none() {
        strbuf_to_str(sb)
    } else {
        xct_ser_list_push(tail(avs), strbuf_push_str_bang(strbuf_push_byte_bang(sb, 44), xct_ser(head(avs))))
    }
}

/// Serialize an argument list into a context key suffix in O(N) via affine `!strbuf`.
pub fn xct_ser_list(avs: Vec<Val>) -> String {
    if avs.is_none() {
        ""
    } else {
        xct_ser_list_push(avs, strbuf_new(128))
    }
}

/// Exact structural equality of two Level B register/slot maps (zero serialization, zero `map-keys` sort).
pub fn xcb_map_eq_p(a: XctAmap, b: XctAmap) -> bool {
    if al_eq(a, b) {
        true
    } else if (!(a.len() == b.len())) {
        None
    } else {
        al_map_fold((|ok: bool, k, va| -> bool {
            if al_truthy(&(ok)) {
                if b.contains_key(k) {
                    if ((k == "di") || (k == "diz")) {
                        xct_set_eq_p(va, b.get(k))
                    } else {
                        xct_same_p(va, b.get(k))
                    }
                } else {
                    None
                }
            } else {
                None
            }
        }), true, a)
    }
}

/// Exact structural equality of two Level B machine states (matching `xcb-ser` semantics with zero allocation).
pub fn xcb_st_eq_p(a: Val, b: Val) -> bool {
    if al_eq(a, b) {
        true
    } else if (a.is_none() || b.is_none()) {
        None
    } else {
        let fa = al_at(a, 1);
        let fb = al_at(b, 1);
        if (al_at(fa, 0) == al_at(fb, 0)) {
            if (al_at(fa, 1) == al_at(fb, 1)) {
                if al_truthy(&(xcb_map_eq_p(al_at(a, 0), al_at(b, 0)))) {
                    xcb_map_eq_p(al_at(a, 2), al_at(b, 2))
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

/// Exact structural equality of two GPR equality maps (zero serialization, zero `map-keys` sort).
pub fn xcb_eq_map_eq_p(a: XctAmap, b: XctAmap) -> bool {
    if al_eq(a, b) {
        true
    } else if (!(a.len() == b.len())) {
        None
    } else {
        al_map_fold((|ok: bool, k, va| -> bool {
            (if al_truthy(&(ok)) { (b.contains_key(k) && (va == b.get(k))) } else { None })
        }), true, a)
    }
}

/// Prepend region IDs of `v` onto `acc` via `map-fold` (no `map-keys` sort, no `append`).
pub fn xct_add_base_ids(v: Val, acc: Vec<Val>) -> Vec<Val> {
    let rs = xct_rs(v);
    if rs.is_none() {
        cons("unk", acc)
    } else {
        al_map_fold((|a: Vec<Val>, id: String, _v| -> Vec<Val> {
            cons(id, a)
        }), acc, rs)
    }
}

/// Pre-index one parsed dump once across all specs in `xcb-run-dump-opts` (O(M + S) instead of O(S * M)).
/// Returns `#(okd lmod mir derr arch okv verr okf fns lnames errf rec-a okl lerr mlbls mfns mnames labels exact-ok rec-b aidx midx n-lnames n-labels)`.
pub fn xcb_prep_dump(form: Val, level: String, rt_mode: bool) -> Vec<Val> {
    let (okd, lmod, mir, derr, arch) = xcb_split_dump(form);
    let (okv, verr, _nfv) = if (al_truthy(&(okd)) && (!lmod.is_none())) {
    xav_air_verify_mod_ex(lmod, None, rt_mode)
} else {
    (true, "OK", 0)
};
    if ((!al_truthy(&(okd))) || (!al_truthy(&(okv)))) {
        vec![
            okd,
            lmod,
            mir,
            derr,
            arch,
            okv,
            verr,
            None,
            HashMap::new(),
            None,
            None,
            HashMap::new(),
            None,
            None,
            HashMap::new(),
            HashMap::new(),
            HashMap::new(),
            None,
            None,
            HashMap::new(),
            None,
            None,
            0,
            0
        ]
    } else {
        let (okf, fns, lnames, errf) = if lmod.is_none() {
    (None, HashMap::new(), None, None)
} else {
    xct_index_funcs((if pairp(lmod) { tail(lmod) } else { None }), HashMap::new(), None)
};
        let rec_a = if (al_truthy(&(okf)) && (!(level == "b"))) {
            xct_precompute_rec_fns(fns, rt_mode)
        } else {
            HashMap::new()
        };
        let aidx = (if al_truthy(&(okf)) { xct_build_air_idx(lnames) } else { None });
        let n_ln = (if al_truthy(&(okf)) { xav_list_len(lnames) } else { 0 });
        if (mir.is_none() || (level == "a")) {
            vec![
                okd,
                lmod,
                mir,
                derr,
                arch,
                okv,
                verr,
                okf,
                fns,
                lnames,
                errf,
                rec_a,
                true,
                None,
                HashMap::new(),
                HashMap::new(),
                HashMap::new(),
                None,
                None,
                HashMap::new(),
                aidx,
                None,
                n_ln,
                0
            ]
        } else {
            let (okl, lerr, mlbls) = xcb_admit_mir_labels_opts(mir, arch, rt_mode);
            if okl.is_none() {
                vec![
                    okd,
                    lmod,
                    mir,
                    derr,
                    arch,
                    okv,
                    verr,
                    okf,
                    fns,
                    lnames,
                    errf,
                    rec_a,
                    None,
                    lerr,
                    mlbls,
                    HashMap::new(),
                    HashMap::new(),
                    None,
                    None,
                    HashMap::new(),
                    aidx,
                    None,
                    n_ln,
                    0
                ]
            } else {
                let pos_ln = if (al_truthy(&(okf)) && al_truthy(&(xcb_mir_pos_order_ok_p(mir, lnames, fns)))) {
                    lnames
                } else {
                    None
                };
                let exact_ok = if (!pos_ln.is_none()) {
                    xcb_mir_all_untagged_in_fns_p(mir, fns)
                } else {
                    (!al_truthy(&(xcb_mir_has_untagged_gen_p(mir))))
                };
                let (mfns, mnames, labels) = xcb_index_mir(
    mir,
    (if al_truthy(&(okf)) { fns } else { HashMap::new() }),
    pos_ln,
    exact_ok,
    HashMap::new(),
    HashMap::new(),
    None
);
                vec![
                    okd,
                    lmod,
                    mir,
                    derr,
                    arch,
                    okv,
                    verr,
                    okf,
                    fns,
                    lnames,
                    errf,
                    rec_a,
                    true,
                    None,
                    mlbls,
                    mfns,
                    mnames,
                    labels,
                    exact_ok,
                    xcb_precompute_rec_fns(mfns, (arch == "a64")),
                    aidx,
                    xcb_build_mir_idx(mfns, mnames, labels, exact_ok),
                    n_ln,
                    xav_list_len(labels)
                ]
            }
        }
    }
}

/// Intersect two definite-init key maps (nil = unreached bottom; empty map = no definitely initialized slots).
pub fn xct_di_inter(a: Val, b: Val) -> Val {
    if a.is_none() {
        b
    } else if b.is_none() {
        a
    } else if al_eq(a, b) {
        a
    } else if ((a.len() == 0) || (b.len() == 0)) {
        HashMap::new()
    } else {
        al_map_fold((|acc: XctAmap, k: String, _v| -> XctAmap {
            if b.contains_key(k) {
                map_put(acc, k, true)
            } else {
                acc
            }
        }), HashMap::new(), a)
    }
}

/// Union definite-init keys from `src` into `dst` (handles nil/non-map `dst` or `src`).
pub fn xct_di_union(dst: Val, src: Val) -> XctAmap {
    let d = (if mapp(dst) { dst } else { HashMap::new() });
    if (!mapp(src)) {
        d
    } else {
        al_map_fold((|acc: XctAmap, k: String, _v| -> XctAmap {
            map_put(acc, k, true)
        }), d, src)
    }
}

/// Extract only `"di:..."` definite-init facts from Level A `facts` map `fm` (returns empty map if `fm` is nil/non-map).
pub fn xct_di_only(fm: Val) -> XctAmap {
    if (!mapp(fm)) {
        HashMap::new()
    } else {
        al_map_fold((|acc: XctAmap, k: String, _v| -> XctAmap {
            if al_truthy(&(xav_str_starts_with_p(k, "di:"))) {
                map_put(acc, k, true)
            } else {
                acc
            }
        }), HashMap::new(), fm)
    }
}

/// Tighten exclusive unsigned upper bound (slot 12) on `v` from any `"u:<U>:<name>"` fact in `ks` (intersecting, never widening).
pub fn xct_refine_u_facts(ks: XaiStrList, n: String, vn: String, v: Val) -> Val {
    if ks.is_none() {
        v
    } else {
        let k = head(ks);
        if al_truthy(&(xav_str_starts_with_p(k, "u:"))) {
            let c2 = string_find(k, ":", 2);
            if ((c2 > 2) &&
                (((&k[al_wrap((c2 + 1))..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == n) ||
                    ((&k[al_wrap((c2 + 1))..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == vn))) {
                let u = xcb_digits((&k[2..c2] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 0);
                let old = xct_uub(v);
                let nv0 = (if (numberp(u) && (u > 0) && ((!numberp(old)) || (u < old))) { map_put(v, 12, u) } else { v });
                let nu = xct_uub(nv0);
                let nv = (if (numberp(nu) && (nu <= 65536)) { map_put(map_put(xct_with_nn(nv0), 3, true), 4, true) } else { (if (numberp(nu) && (nu <= 2147483649)) { map_put(xct_with_nn(nv0), 4, true) } else { nv0 }) });
                xct_refine_u_facts(tail(ks), n, vn, nv)
            } else {
                xct_refine_u_facts(tail(ks), n, vn, v)
            }
        } else {
            xct_refine_u_facts(tail(ks), n, vn, v)
        }
    }
}

/// True when no terminator in parsed AIR-L function `pf` targets its entry block (entry parameters are immutable).
// local
fn xct_entry_untargeted_p(pf: Val) -> bool {
    let bs = al_at(pf, 2);
    let ename = al_at(head(bs), 0);
    xav_list_all_p(
        (|b| -> bool {
            let tm = al_at(b, 3);
            let op = nth(1, tm);
            let args = nth(2, tm);
            if (op == "jump") {
                (!(xav_air_id(head(args)) == ename))
            } else if (op == "br") {
                let (o1, r1, _e1) = xav_air_parse_blk_ref(nth(1, args));
                let (o2, r2, _e2) = xav_air_parse_blk_ref(nth(2, args));
                if al_truthy(&(o1)) {
                    (if al_truthy(&(o2)) { ((!(head(r1) == ename)) && (!(head(r2) == ename))) } else { None })
                } else {
                    None
                }
            } else if (op == "switch") {
                let (ok, tgts, _vs, _e) = xav_air_term_info(tm);
                if al_truthy(&(ok)) {
                    xav_list_all_p(
                        (|tg| -> bool {
                            (!(head(tg) == ename))
                        }),
                        tgts
                    )
                } else {
                    None
                }
            } else {
                true
            }
        }),
        bs
    )
}

/// Augment `ret == 0` definite-init map `di` with proven entry-parameter upper bounds `"au:<idx>:<U>"` for Level A.
pub fn xct_ret_diz_facts(c: XaiCfgMap, di: XctAmap) -> XctAmap {
    let pf = c.get("pf");
    let fks = (if pf.is_none() { None } else { map_keys(c.get("facts")) });
    if (pf.is_none() ||
        (!(al_truthy(&(xav_list_any_p(
            (|k: String| -> bool {
                xav_str_starts_with_p(k, "u:")
            }),
            fks
        ))))) ||
        (!al_truthy(&(xct_entry_untargeted_p(pf))))) {
        di
    } else {
        xct_ret_diz_au_loop(c, al_at(head(al_at(pf, 2)), 1), 0, fks, di)
    }
}

/// Scan entry parameters `ps` at `ret == 0` recording all proven `"au:<j>:<U>"` bounds into `acc`.
// local
fn xct_ret_diz_au_loop(c: XaiCfgMap, ps: Vec<Val>, j: i64, fks: XaiStrList, acc: XctAmap) -> XctAmap {
    if ps.is_none() {
        acc
    } else {
        let pn = head(ps).to_string();
        let pv = xct_tag0_refine(c, pn, c.get("vals").get(pn));
        if ((!pv.is_none()) &&
            (!al_truthy(&(xct_s(pv)))) &&
            al_truthy(&(xct_scalar_p(pv))) &&
            al_truthy(&(xct_nn(pv)))) {
            let u = xct_uub_of(pv);
            let a1 = if (numberp(u) && (u > 0) && (u <= 2147483649)) {
                map_put(acc, concat("au:", j.to_string(), ":", u.to_string()), true)
            } else {
                acc
            };
            let a2 = xav_list_fold(
                (|m: XctAmap, fk: String| -> XctAmap {
                    if al_truthy(&(xav_str_starts_with_p(fk, "u:"))) {
                        let c2 = string_find(fk, ":", 2);
                        if ((c2 > 2) &&
                            ((&fk[al_wrap((c2 + 1))..fk.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == pn)) {
                            map_put(m, concat("au:", j.to_string(), ":", (&fk[2..c2] /* approximate: byte-string sub, panics off a UTF-8 boundary */)), true)
                        } else {
                            m
                        }
                    } else {
                        m
                    }
                }),
                a1,
                fks
            );
            xct_ret_diz_au_loop(c, tail(ps), al_wrap((j + 1)), fks, a2)
        } else {
            xct_ret_diz_au_loop(c, tail(ps), al_wrap((j + 1)), fks, acc)
        }
    }
}

/// Translate callee `"au:<j>:<U>"` keys in `cdefs["diz:<dst>"]` into caller `"<arg>"` + `"u:<U>:<arg>"` facts.
pub fn xct_resolve_diz_au(c: XaiCfgMap, dst: String, arg_exprs: Vec<Val>) -> XaiCfgMap {
    let dk = concat("diz:", dst);
    let m = (if (dst.len() > 0) { c.get("cdefs").get(dk) } else { None });
    if (!mapp(m)) {
        c
    } else {
        let m2 = xav_list_fold(
            (|acc: XctAmap, k: String| -> XctAmap {
                if (!(al_truthy(&(xav_str_starts_with_p(k, "au:"))))) {
                    map_put(acc, k, true)
                } else {
                    let c2 = string_find(k, ":", 3);
                    let j = if (c2 > 3) {
                        xcb_digits((&k[3..c2] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 0)
                    } else {
                        None
                    };
                    let us = if (c2 > 3) {
                        (&k[al_wrap((c2 + 1))..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */)
                    } else {
                        ""
                    };
                    let u = (if (us.len() > 0) { xcb_digits(us, 0, 0) } else { None });
                    let ae = if (numberp(j) && (j >= 0) && (j < xav_list_len(arg_exprs))) {
                        nth(j, arg_exprs)
                    } else {
                        None
                    };
                    if (numberp(u) &&
                        (u > 0) &&
                        (u <= 2147483649) &&
                        symbolp(ae) &&
                        (!ae.is_none()) &&
                        (!(al_eq(ae, true)))) {
                        let nm = ae.to_string();
                        let vn = xct_vn(c, ae);
                        let a1 = map_put(map_put(acc, nm, true), concat("u:", us, ":", nm), true);
                        if ((!vn.is_none()) && (!(vn == nm))) {
                            map_put(map_put(a1, vn, true), concat("u:", us, ":", vn), true)
                        } else {
                            a1
                        }
                    } else {
                        acc
                    }
                }
            }),
            HashMap::new(),
            map_keys(m)
        );
        map_put(c, "cdefs", map_put(c.get("cdefs"), dk, m2))
    }
}

/// Apply a memoized callee summary `(list r rdi rdz)` back into caller `c` (updating `facts` and `cdefs["diz:<dst>"]`).
pub fn xct_apply_call_sum(c: XaiCfgMap, sum_2: Val, dst: String) -> Val {
    if sum_2.is_none() {
        (c, None)
    } else {
        let r = nth(0, sum_2);
        let rdi = nth(1, sum_2);
        let rdz = nth(2, sum_2);
        let c1 = (if mapp(rdi) { map_put(c, "facts", xct_di_union(c.get("facts"), rdi)) } else { c });
        let c2 = if ((dst.len() > 0) && mapp(rdz) && (rdz.len() > 0)) {
            map_put(c1, "cdefs", map_put(c1.get("cdefs"), concat("diz:", dst), rdz))
        } else {
            c1
        };
        (c2, r)
    }
}

/// Exact value of an aligned word load at objrel through regions ids, requiring definite initialization on non-recursive
/// `alloca` sites via `di-m` (Level B `"di"` map) or `c["facts"]` (Level A `"di:<site>:<off>"`).
pub fn xct_fld_load_di(c: XaiCfgMap, ids: XaiStrList, objrel: Val, w: i64, di_m: Val) -> Val {
    let alsz = c.get("alsz");
    if (al_truthy(&(xct_fld_word_p(objrel, w))) &&
        al_truthy(&(xav_list_all_p(
            (|id: String| -> bool {
                if al_truthy(&(xct_fld_live_p(c, id))) {
                    if c.get("fld").get(id).contains_key(objrel) {
                        if alsz.is_none() {
                            true
                        } else {
                            if (!alsz.contains_key(id)) {
                                true
                            } else {
                                if (!(al_truthy(&(xct_alloca_rec_p(c, id))))) {
                                    if mapp(di_m) {
                                        di_m.contains_key(concat(id, ":", objrel.to_string()))
                                    } else {
                                        {
                                            let fs = c.get("facts");
                                            (mapp(fs) && fs.contains_key(concat("di:", id, ":", objrel.to_string())))
                                        }
                                    }
                                } else {
                                    None
                                }
                            }
                        }
                    } else {
                        None
                    }
                } else {
                    None
                }
            }),
            ids
        )))) {
        xav_list_fold(
            (|acc, id: String| {
                xct_join(acc, c.get("fld").get(id).get(objrel))
            }),
            None,
            ids
        )
    } else {
        None
    }
}

/// Largest ladder boundary `<= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}` for non-negative `n`.
// local
fn xct_po_floor_lad(n: i64) -> i64 {
    if (n >= 4096) {
        4096
    } else if (n >= 2048) {
        2048
    } else if (n >= 1024) {
        1024
    } else if (n >= 512) {
        512
    } else if (n >= 256) {
        256
    } else if (n >= 128) {
        128
    } else if (n >= 64) {
        64
    } else if (n >= 32) {
        32
    } else if (n >= 16) {
        16
    } else if (n >= 8) {
        8
    } else {
        0
    }
}

/// Smallest ladder boundary `>= n` from `{0, 8, 16, 32, 64, 128, 256, 512, 1024, 2048, 4096}`, or `-1` when `n > 4096`.
// local
fn xct_po_ceil_lad(n: i64) -> i64 {
    if (n <= 0) {
        0
    } else if (n <= 8) {
        8
    } else if (n <= 16) {
        16
    } else if (n <= 32) {
        32
    } else if (n <= 64) {
        64
    } else if (n <= 128) {
        128
    } else if (n <= 256) {
        256
    } else if (n <= 512) {
        512
    } else if (n <= 1024) {
        1024
    } else if (n <= 2048) {
        2048
    } else if (n <= 4096) {
        4096
    } else {
        -1
    }
}

/// Join two object positions as a commutative, associative, idempotent semilattice over intervals `[lo, hi]`
/// (`lo < 0` widens to `nil`, non-negative finite intervals with `hi <= 4096` merge to `(lo . hi)`, else `(list lo)`).
pub fn xct_po_join(a: Val, b: Val) -> Val {
    if (a.is_none() || b.is_none()) {
        None
    } else if (a == b) {
        a
    } else {
        let lo = (if (xct_po_lb(a) < xct_po_lb(b)) { xct_po_lb(a) } else { xct_po_lb(b) });
        let ua = xct_po_ub(a);
        let ub = xct_po_ub(b);
        if (lo < 0) {
            None
        } else if (numberp(ua) && numberp(ub)) {
            let hi = (if (ua > ub) { ua } else { ub });
            if (hi <= 4096) {
                cons(lo, hi)
            } else {
                vec![lo]
            }
        } else {
            vec![lo]
        }
    }
}

/// Cousot-Cousot widening of object position `old` -> `nw` along `{0, 8, 16, ..., 4096}`: untouched when an endpoint
/// did not expand, snapping strictly-shrinking `lo` down and strictly-growing `hi` up so loops converge in `<= 12` steps.
pub fn xct_po_widen(old: Val, nw: Val) -> Val {
    if (old.is_none() || nw.is_none() || (old == nw)) {
        nw
    } else {
        let lo0 = xct_po_lb(old);
        let lo1 = xct_po_lb(nw);
        let hi0 = xct_po_ub(old);
        let hi1 = xct_po_ub(nw);
        if (lo1 < 0) {
            None
        } else {
            let lo = (if (lo1 < lo0) { xct_po_floor_lad(lo1) } else { lo1 });
            if (numberp(hi0) && numberp(hi1)) {
                if (hi1 > hi0) {
                    let ch = xct_po_ceil_lad(hi1);
                    if (ch >= 0) {
                        cons(lo, ch)
                    } else {
                        vec![lo]
                    }
                } else if ((!pairp(nw)) && (lo == lo1)) {
                    nw
                } else {
                    cons(lo, hi1)
                }
            } else {
                vec![lo]
            }
        }
    }
}

/// Widen only the object-position slot of joined abstract value `nv` against prior `old` (no-op when `po` is unchanged).
pub fn xct_av_widen_po(old: Val, nv: Val) -> Val {
    if (old.is_none() || nv.is_none()) {
        nv
    } else {
        let p0 = xct_po(old);
        let p1 = xct_po(nv);
        if (p0 == p1) {
            nv
        } else {
            xct_with_po(nv, xct_po_widen(p0, p1))
        }
    }
}

/// Pointwise widen object positions across Level B register/slot map `nm` against prior `om`.
pub fn xcb_widen_po_map(om: XctAmap, nm: XctAmap) -> XctAmap {
    al_map_fold((|acc: XctAmap, k, nv| -> XctAmap {
        if ((k == "di") || (k == "diz") || (!om.contains_key(k))) {
            acc
        } else {
            let ov = om.get(k);
            if (ov.is_none() || nv.is_none() || (xct_po(ov) == xct_po(nv))) {
                acc
            } else {
                map_put(acc, k, xct_av_widen_po(ov, nv))
            }
        }
    }), nm, nm)
}

/// Pointwise widen object positions on a Level B machine state `nst` against prior `old` on repeated loop-header merges.
pub fn xcb_widen_po_st(old: Val, nst: Val) -> Val {
    if (old.is_none() || nst.is_none()) {
        nst
    } else {
        vec![
            xcb_widen_po_map(al_at(old, 0), al_at(nst, 0)),
            al_at(nst, 1),
            xcb_widen_po_map(al_at(old, 2), al_at(nst, 2)),
            al_at(nst, 3)
        ]
    }
}

/// Add two fixnums, returning nil if either operand or the sum leaves [-2^58, 2^58] so object positions stay below 2^63.
pub fn xct_po_sum(a: i64, b: i64) -> Val {
    let lim = 288230376151711744;
    if ((a < al_wrap((0 - lim))) || (a > lim) || (b < al_wrap((0 - lim))) || (b > lim)) {
        None
    } else {
        let s = al_wrap((a + b));
        if ((s < al_wrap((0 - lim))) || (s > lim)) {
            None
        } else {
            s
        }
    }
}

/// Shift an object position by a constant (preserving exact integers and `(lo . hi)` intervals).
pub fn xct_po_add(p: Val, k: i64) -> Val {
    if p.is_none() {
        None
    } else {
        let s = xct_po_sum(xct_po_lb(p), k);
        let u = xct_po_ub(p);
        if s.is_none() {
            None
        } else if (!pairp(p)) {
            s
        } else if numberp(u) {
            let su = xct_po_sum(u, k);
            if su.is_none() {
                vec![s]
            } else {
                cons(s, su)
            }
        } else {
            vec![s]
        }
    }
}

/// Position of a + b (or a - b): pointer plus a known constant shifts it; a pointer with a known upper bound plus a
/// bounded non-negative scalar keeps an exact `(lo . hi)` interval; an exact pointer plus an unbounded nn scalar
/// keeps a lower bound `(lo)` (chaining a second unbounded nn offset fails closed against 2^64 wrap).
pub fn xct_po_addsub(a: Val, b: Val, sub_p: bool) -> Val {
    let pa = xct_po(a);
    let pb = xct_po(b);
    if ((!pa.is_none()) && pb.is_none() && al_truthy(&(xct_known_p(b)))) {
        xct_po_add(pa, (if al_truthy(&(sub_p)) { al_wrap((0 - xct_ko(b))) } else { xct_ko(b) }))
    } else if ((!pa.is_none()) &&
        pb.is_none() &&
        (!al_truthy(&(sub_p))) &&
        al_truthy(&(xct_nn(b))) &&
        xct_rs(b).is_none()) {
        let ua = xct_po_ub(pa);
        let mb = xct_max_of(b);
        let lbb = xct_lb_of(b);
        if (numberp(ua) && numberp(mb) && (mb <= 67108864)) {
            let lo0 = (if (numberp(lbb) && (lbb >= 0)) { xct_po_sum(xct_po_lb(pa), lbb) } else { xct_po_lb(pa) });
            let lo = (if lo0.is_none() { xct_po_lb(pa) } else { lo0 });
            let hi = xct_po_sum(ua, mb);
            if hi.is_none() {
                vec![lo]
            } else {
                cons(lo, hi)
            }
        } else if numberp(pa) {
            vec![pa]
        } else {
            None
        }
    } else if ((!al_truthy(&(sub_p))) && (!pb.is_none()) && pa.is_none() && al_truthy(&(xct_known_p(a)))) {
        xct_po_add(pb, xct_ko(a))
    } else if ((!al_truthy(&(sub_p))) &&
        (!pb.is_none()) &&
        pa.is_none() &&
        al_truthy(&(xct_nn(a))) &&
        xct_rs(a).is_none()) {
        let ub = xct_po_ub(pb);
        let ma = xct_max_of(a);
        let lba = xct_lb_of(a);
        if (numberp(ub) && numberp(ma) && (ma <= 67108864)) {
            let lo0 = (if (numberp(lba) && (lba >= 0)) { xct_po_sum(xct_po_lb(pb), lba) } else { xct_po_lb(pb) });
            let lo = (if lo0.is_none() { xct_po_lb(pb) } else { lo0 });
            let hi = xct_po_sum(ub, ma);
            if hi.is_none() {
                vec![lo]
            } else {
                cons(lo, hi)
            }
        } else if numberp(pb) {
            vec![pb]
        } else {
            None
        }
    } else {
        None
    }
}

/// Push `;k` for each sorted key `k` of `ks` into `!strbuf` `sb` in O(N).
// local
// !unique: sb: !strbuf
fn xct_di_ser_push(ks: Vec<Val>, sb: Strbuf) -> String {
    if ks.is_none() {
        strbuf_to_str(sb)
    } else {
        xct_di_ser_push(tail(ks), strbuf_push_str_bang(strbuf_push_byte_bang(sb, 59), head(ks)))
    }
}

/// Canonical string serialization of a definite-init key map (`nil` = unreached, `'bot` = r0!=0 bottom).
pub fn xct_di_ser(m: Val) -> String {
    if m.is_none() {
        "_"
    } else if al_eq(m, sym("bot")) {
        "!"
    } else if (m.len() == 0) {
        ""
    } else {
        xct_di_ser_push(map_keys(m), strbuf_new(al_wrap((16 * m.len()))))
    }
}

/// Level B helper: read the definite-init map stored under `"di"` in `st`'s register map.
pub fn xcb_di(st: Val) -> XctAmap {
    let m = (al_at(st, 0)).get("di");
    if mapp(m) {
        m
    } else {
        HashMap::new()
    }
}

/// Level B helper: read the conditional `r0 == 0` definite-init map (`nil` when `'bot` = no `r0 == 0` path reaches `st`).
pub fn xcb_diz(st: Val) -> Val {
    let m = (al_at(st, 0)).get("diz");
    if al_eq(m, sym("bot")) {
        None
    } else if mapp(m) {
        m
    } else {
        xcb_di(st)
    }
}

/// Level B helper: return `st` with `"di"` updated to `dm` (also updating `"diz"` unless `'bot`).
pub fn xcb_set_di(st: Val, dm: XctAmap) -> Val {
    let rm = map_put(al_at(st, 0), "di", dm);
    let oz = rm.get("diz");
    let rm2 = (if al_eq(oz, sym("bot")) { rm } else { (if mapp(oz) { map_put(rm, "diz", xct_di_union(oz, dm)) } else { rm }) });
    vec![rm2, al_at(st, 1), al_at(st, 2), al_at(st, 3)]
}

/// Level B helper: join two `"diz"` entries across a CFG merge (`'bot` is bottom; absent defaults to sibling `"di"`).
pub fn xcb_join_diz(a: Val, b: Val) -> Val {
    let xa = if a.contains_key("diz") {
        a.get("diz")
    } else {
        {
            let d = a.get("di");
            if mapp(d) {
                d
            } else {
                HashMap::new()
            }
        }
    };
    let xb = if b.contains_key("diz") {
        b.get("diz")
    } else {
        {
            let d = b.get("di");
            if mapp(d) {
                d
            } else {
                HashMap::new()
            }
        }
    };
    if (al_eq(xa, sym("bot")) && al_eq(xb, sym("bot"))) {
        sym("bot")
    } else if al_eq(xa, sym("bot")) {
        xb
    } else if al_eq(xb, sym("bot")) {
        xa
    } else if (mapp(xa) && mapp(xb)) {
        xct_di_inter(xa, xb)
    } else {
        HashMap::new()
    }
}

/// Level B helper: mark exact aligned word `(id, off)` definitely initialized in `st` when `id` is a non-recursive `l.alloca` region.
pub fn xcb_mark_di(c: XaiCfgMap, st: Val, ids: XaiStrList, objrel: Val, w: i64) -> Val {
    let alsz = c.get("alsz");
    if ((!alsz.is_none()) &&
        (xav_list_len(ids) == 1) &&
        al_truthy(&(xct_fld_word_p(objrel, w))) &&
        alsz.contains_key(head(ids)) &&
        (!(al_truthy(&(xct_alloca_rec_p(c, head(ids))))))) {
        xcb_set_di(st, map_put(xcb_di(st), concat(head(ids), ":", objrel.to_string()), true))
    } else {
        st
    }
}

/// Remove all definite-init keys starting with prefix `pfx` from map `m` (preserving `'bot` / non-maps).
pub fn xcb_di_drop_pfx(m: Val, pfx: String) -> Val {
    if (!mapp(m)) {
        m
    } else {
        xav_list_fold(
            (|acc: XctAmap, k: String| -> XctAmap {
                if al_truthy(&(xav_str_starts_with_p(k, pfx))) {
                    map_del(acc, k)
                } else {
                    acc
                }
            }),
            m,
            map_keys(m)
        )
    }
}

/// Drop all `di` and `diz` entries matching prefix `pfx` (and callee-private `"au:"` bounds) from register map `regs`.
pub fn xcb_regs_drop_di_pfx(regs: XctAmap, pfx: String) -> XctAmap {
    let r1 = if regs.contains_key("di") {
        map_put(regs, "di", xcb_di_drop_pfx(xcb_di_drop_pfx(regs.get("di"), pfx), "au:"))
    } else {
        regs
    };
    let r2 = if r1.contains_key("diz") {
        map_put(r1, "diz", xcb_di_drop_pfx(xcb_di_drop_pfx(r1.get("diz"), pfx), "au:"))
    } else {
        r1
    };
    r2
}

/// True when any register in `st` holding VN `vn` is a public scalar satisfying `(or (not need-nn) (xct-nn v))`.
// local
fn xcb_vn_refinable_p(st: Val, vn: String, need_nn: bool) -> bool {
    xav_list_any_p(
        (|k| -> bool {
            if numberp(k) {
                if ((al_at(st, 3)).get(k) == vn) {
                    {
                        let v = xcb_reg(st, k);
                        if (!al_truthy(&(xct_s(v)))) {
                            if al_truthy(&(xct_scalar_p(v))) {
                                (if (!al_truthy(&(need_nn))) { true } else { xct_nn(v) })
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
        }),
        map_keys(al_at(st, 3))
    )
}

/// Record `"au:<r>:<u>"` in `st1`'s `"di"` map when `xcb-uub-refine` refined an entry-register VN `"e0r<r>"`.
pub fn xcb_record_au_di(st: Val, st1: Val, vn: Val, u: i64, need_nn: bool) -> Val {
    if (stringp(vn) &&
        al_truthy(&(xav_str_starts_with_p(vn, "e0r"))) &&
        (u > 0) &&
        (u <= 2147483649) &&
        al_truthy(&(xcb_vn_refinable_p(st, vn, need_nn)))) {
        let r = xcb_digits((&vn[3..vn.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 0);
        if (numberp(r) && (r >= 0) && (r <= 30)) {
            xcb_set_di(st1, map_put(xcb_di(st1), concat("au:", r.to_string(), ":", u.to_string()), true))
        } else {
            st1
        }
    } else {
        st1
    }
}

/// Scan pure-leaf MIR callee `fe` (zero stores, zero calls, zero external branches); return `(cons ok written-gprs)`.
/// Returns `(cons nil nil)` fail-closed if any instruction may write memory, transfer externally, or is unrecognized.
// local
fn xcb_leaf_written_gprs(insts: Val, a64_p: bool, w: XctAmap) -> Val {
    if (!pairp(insts)) {
        cons(true, w)
    } else {
        let ins = head(insts);
        let op = (if pairp(ins) { head(ins) } else { None });
        if (!pairp(ins)) {
            cons(None, None)
        } else if al_truthy(&(a64_p)) {
            if al_truthy(&({
                let __xar_case_k = op;
                if __xar_case_k == sym("lbl") || __xar_case_k == sym("cmp-i") || __xar_case_k == sym("cmp-r") || __xar_case_k == sym("ccmp-i") || __xar_case_k == sym("tst-bm") || __xar_case_k == sym("tst-r") || __xar_case_k == sym("ret") {
                    true
                } else {
                    None
                }
            })) {
                xcb_leaf_written_gprs(tail(insts), true, w)
            } else if (al_truthy(&({
                    let __xar_case_k = op;
                    if __xar_case_k == sym("bcond") || __xar_case_k == sym("cbz") || __xar_case_k == sym("cbnz") || __xar_case_k == sym("b") {
                        true
                    } else {
                        None
                    }
                })) &&
                numberp(nth((if al_eq(op, sym("b")) { 1 } else { 2 }), ins))) {
                xcb_leaf_written_gprs(tail(insts), true, w)
            } else if ((al_eq(op, sym("tbz")) || al_eq(op, sym("tbnz"))) && numberp(nth(3, ins))) {
                xcb_leaf_written_gprs(tail(insts), true, w)
            } else if (al_truthy(&({
                    let __xar_case_k = op;
                    if __xar_case_k == sym("movz") || __xar_case_k == sym("movn") || __xar_case_k == sym("movk") || __xar_case_k == sym("mov-rr") || __xar_case_k == sym("add-i") || __xar_case_k == sym("add-r") || __xar_case_k == sym("sub-i") || __xar_case_k == sym("sub-r") || __xar_case_k == sym("and-bm") || __xar_case_k == sym("and-bm0") || __xar_case_k == sym("orr-bm") || __xar_case_k == sym("orr-bm0") || __xar_case_k == sym("eor-bm") || __xar_case_k == sym("eor-bm0") || __xar_case_k == sym("and-r") || __xar_case_k == sym("orr-r") || __xar_case_k == sym("eor-r") || __xar_case_k == sym("ubfm") || __xar_case_k == sym("sbfm") || __xar_case_k == sym("csel") {
                        true
                    } else {
                        None
                    }
                })) &&
                numberp(nth(1, ins))) {
                xcb_leaf_written_gprs(tail(insts), true, map_put(w, nth(1, ins), true))
            } else {
                cons(None, None)
            }
        } else if (!numberp(op)) {
            cons(None, None)
        } else if ((op == 0) || (op == 10) || (op == 13) || (op == 21) || (op == 22) || (op == 28)) {
            xcb_leaf_written_gprs(tail(insts), None, w)
        } else if (((op == 5) || (op == 7)) && numberp(nth((if (op == 7) { 1 } else { 2 }), ins))) {
            xcb_leaf_written_gprs(tail(insts), None, w)
        } else if ((op == 76) && numberp(nth(2, ins))) {
            xcb_leaf_written_gprs(tail(insts), None, map_put(w, nth(2, ins), true))
        } else if (((op == 1) ||
                (op == 4) ||
                (op == 11) ||
                (op == 12) ||
                (op == 14) ||
                (op == 23) ||
                (op == 24) ||
                (op == 25) ||
                (op == 26) ||
                (op == 27) ||
                (op == 31) ||
                (op == 32) ||
                (op == 33) ||
                (op == 34) ||
                (op == 35) ||
                (op == 36) ||
                (op == 148) ||
                (op == 163)) &&
            numberp(nth(1, ins))) {
            xcb_leaf_written_gprs(tail(insts), None, map_put(w, nth(1, ins), true))
        } else {
            cons(None, None)
        }
    }
}

/// True when GPR `r` may survive across a pure-leaf call (excludes r0, SP, AArch64 x30 via `gmax`, AArch64 IP0/IP1
/// linker-veneer scratch `x16`/`x17`, and any register written by the callee).
// local
fn xcb_auz_gpr_ok_p(r: i64, spk: i64, gmax: i64, a64_p: bool, wr: XctAmap) -> bool {
    (
        (r > 0) &&
        (
            (r < gmax) &&
            (
                (!(r == spk)) &&
                ((!(al_truthy(&(a64_p)) && ((r == 16) || (r == 17)))) && (!wr.contains_key(r)))
            )
        )
    )
}

/// Propagate post-call VN `cvn` to every unmodified GPR (excluding r0, sp, and AArch64 x16/x17/x30) and active aligned
/// pure-public-scalar stack slot holding pre-call VN `avn`: returns `(values any-bound-p loc-add)`.
// local
fn xcb_call_auz_locs(lks: Vec<Val>, st: Val, wr: XctAmap, loc: XctAmap, spk: i64, sp: Val, gmax: i64, a64_p: bool, avn: String, cvn: String, any_p: bool, ladd: XctAmap) -> Val {
    if lks.is_none() {
        (any_p, ladd)
    } else {
        let lk = head(lks);
        if (numberp(lk) &&
            al_truthy(&(xcb_auz_gpr_ok_p(lk, spk, gmax, a64_p, wr))) &&
            (loc.get(lk) == avn)) {
            let v = xcb_reg(st, lk);
            if ((!al_truthy(&(xct_s(v)))) && al_truthy(&(xct_scalar_p(v)))) {
                xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, true, map_put(ladd, lk, cvn))
            } else {
                xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)
            }
        } else if (stringp(lk) && al_truthy(&(xav_str_starts_with_p(lk, "sv")))) {
            let e = loc.get(lk);
            if (pairp(e) &&
                (tail(e) == avn) &&
                numberp(head(e)) &&
                al_truthy(&(xcb_active_slot_p(sp, head(e))))) {
                let v = xcb_slot(st, sp, head(e));
                if ((!al_truthy(&(xct_s(v)))) && al_truthy(&(xct_scalar_p(v)))) {
                    xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, true, map_put(ladd, lk, cons(head(e), cvn)))
                } else {
                    xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)
                }
            } else {
                xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)
            }
        } else {
            xcb_call_auz_locs(tail(lks), st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, any_p, ladd)
        }
    }
}

/// Loop over `ex-diz` keys recording `"au:<rj>:<u>"` postconditions with one compact `"auv:<idx>:<seq>"` ID per distinct incoming VN.
// local
fn xcb_call_auz_loop(dks: Vec<Val>, st: Val, wr: XctAmap, loc: XctAmap, spk: i64, sp: Val, gmax: i64, a64_p: bool, lks: Vec<Val>, idx: i64, seq: i64, vmap: XctAmap, auz: Vec<Val>, ladd: XctAmap) -> Val {
    if dks.is_none() {
        (auz, ladd)
    } else {
        let k = head(dks);
        if (!(al_truthy(&(xav_str_starts_with_p(k, "au:"))))) {
            xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, auz, ladd)
        } else {
            let c2 = string_find(k, ":", 3);
            let rj = if (c2 > 3) {
                xcb_digits((&k[3..c2] /* approximate: byte-string sub, panics off a UTF-8 boundary */), 0, 0)
            } else {
                None
            };
            let u = if (c2 > 3) {
                xcb_digits(
                    (&k[al_wrap((c2 + 1))..k.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */),
                    0,
                    0
                )
            } else {
                None
            };
            let avn = (if numberp(rj) { xcb_vn(st, rj) } else { None });
            if ((!numberp(rj)) ||
                (al_truthy(&(a64_p)) && ((rj == 16) || (rj == 17))) ||
                u.is_none() ||
                (u <= 0) ||
                (u > 2147483649)) {
                xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, auz, ladd)
            } else if stringp(avn) {
                let ex = vmap.get(avn);
                if stringp(ex) {
                    xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, (if (ex.len() > 0) { cons(cons(ex, u), auz) } else { auz }), ladd)
                } else {
                    let cvn = concat("auv:", idx.to_string(), ":", seq.to_string());
                    let (any_p, ladd2) = xcb_call_auz_locs(lks, st, wr, loc, spk, sp, gmax, a64_p, avn, cvn, None, ladd);
                    xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, al_wrap((seq + 1)), map_put(vmap, avn, (if al_truthy(&(any_p)) { cvn } else { "" })), (if al_truthy(&(any_p)) { cons(cons(cvn, u), auz) } else { auz }), ladd2)
                }
            } else {
                let rv = xcb_reg(st, rj);
                if (al_truthy(&(xcb_auz_gpr_ok_p(rj, spk, gmax, a64_p, wr))) &&
                    (!al_truthy(&(xct_s(rv)))) &&
                    al_truthy(&(xct_scalar_p(rv)))) {
                    let ex = vmap.get(rj);
                    if stringp(ex) {
                        xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, cons(cons(ex, u), auz), ladd)
                    } else {
                        let cvn = concat("auv:", idx.to_string(), ":", seq.to_string());
                        xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, al_wrap((seq + 1)), map_put(vmap, rj, cvn), cons(cons(cvn, u), auz), map_put(ladd, rj, cvn))
                    }
                } else {
                    xcb_call_auz_loop(tail(dks), st, wr, loc, spk, sp, gmax, a64_p, lks, idx, seq, vmap, auz, ladd)
                }
            }
        }
    }
}

/// Collect surviving `(cvn . U)` refinements and preserved post-call `loc` VN bindings after a pure-leaf call.
// local
fn xcb_call_auz_bind(c: XaiCfgMap, st: Val, lbl: String, idx: i64, ex_diz: XctAmap) -> Val {
    let dks = map_keys(ex_diz);
    let has_au = xav_list_any_p(
        (|k: String| -> bool {
            xav_str_starts_with_p(k, "au:")
        }),
        dks
    );
    let a64_p = (c.get("arch") == "a64");
    let fe = (if al_truthy(&(has_au)) { c.get("mfns").get(lbl) } else { None });
    let insts = (if (pairp(fe) && (xav_list_len(fe) >= 5)) { nth(4, fe) } else { None });
    let lw = if (al_truthy(&(has_au)) &&
            (!insts.is_none()) &&
            (!al_truthy(&(c.get("unkwr")))) &&
            (!al_truthy(&(c.get("unkst")))) &&
            (!al_truthy(&(c.get("unkstk"))))) {
        xcb_leaf_written_gprs(insts, a64_p, HashMap::new())
    } else {
        cons(None, None)
    };
    if (!al_truthy(&(head(lw)))) {
        (None, HashMap::new())
    } else {
        let wr = (if al_truthy(&(a64_p)) { map_put(map_put(tail(lw), 16, true), 17, true) } else { tail(lw) });
        let loc = al_at(st, 3);
        let spk = al_map_get_or(c, "spreg", 4);
        let sp = xct_so(xcb_reg(st, spk));
        let gmax = (if al_truthy(&(a64_p)) { 30 } else { 16 });
        let lks = map_keys(loc);
        xcb_call_auz_loop(dks, st, wr, loc, spk, sp, gmax, a64_p, lks, idx, 0, HashMap::new(), None, HashMap::new())
    }
}

/// Build post-call `loc0` for `xcb-user-call`, binding `diz:<rvn>` (without `"au:"`), `auz:<rvn>`, and surviving `"auv:..."` VNs.
pub fn xcb_call_loc0(c: XaiCfgMap, st: Val, lbl: String, tail_p: bool, idx: i64, ex_diz: Val, cpfx: String) -> XctAmap {
    if (al_truthy(&(tail_p)) || (!mapp(ex_diz)) || (ex_diz.len() == 0)) {
        HashMap::new()
    } else {
        let rvn = xcb_fresh(idx);
        let edz0 = xcb_di_drop_pfx(ex_diz, cpfx);
        let edz = xcb_di_drop_pfx(edz0, "au:");
        let (auz, ladd) = xcb_call_auz_bind(c, st, lbl, idx, edz0);
        let m0 = (if ((edz.len() > 0) || pairp(auz)) { map_put(ladd, 0, rvn) } else { HashMap::new() });
        let m1 = (if (edz.len() > 0) { map_put(m0, concat("diz:", rvn), edz) } else { m0 });
        if pairp(auz) {
            map_put(m1, concat("auz:", rvn), auz)
        } else {
            m1
        }
    }
}

/// True when register `x30` currently holds the uncorrupted incoming return address on AArch64.
pub fn xcb_a64_lr_reg_p(st: Val) -> bool {
    let v = (al_at(st, 0)).get("lr-reg");
    if (!v.is_none()) {
        (if al_truthy(&(xct_known_p(v))) { (xct_ko(v) == 1) } else { None })
    } else {
        None
    }
}

/// Record explicit saved-link-register (`x30`) provenance for AArch64 stack slot `entry_sp - 8`.
pub fn xcb_a64_mark_lr_slot(st: Val) -> Val {
    vec![map_put(al_at(st, 0), "lr-slot", xct_const(1)), al_at(st, 1), al_at(st, 2), al_at(st, 3)]
}

/// True when AArch64 stack slot `entry_sp - 8` is active, public, and holds explicit saved-`x30` provenance.
pub fn xcb_a64_lr_saved_p(c: XaiCfgMap, st: Val, sp: Val) -> bool {
    let lv = (al_at(st, 0)).get("lr-slot");
    if (c.get("arch") == "a64") {
        if numberp(sp) {
            if (sp <= -16) {
                if (al_at(st, 2)).contains_key(-8) {
                    if (!(al_truthy(&(xct_s((al_at(st, 2)).get(-8)))))) {
                        if (!lv.is_none()) {
                            (if al_truthy(&(xct_known_p(lv))) { (xct_ko(lv) == 1) } else { None })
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

/// Preserve AArch64 saved-`x30` slot `entry_sp - 8` ONLY when `disjoint-p` proves the call's write spans
/// cannot overlap the saved-LR slot AND explicit `lr-slot` provenance holds.
pub fn xcb_restore_a64_lr(c: XaiCfgMap, st: Val, st2: Val, sp: Val, disjoint_p: bool) -> Val {
    if (al_truthy(&(disjoint_p)) && al_truthy(&(xcb_a64_lr_saved_p(c, st, sp)))) {
        xcb_a64_mark_lr_slot(xcb_set_slot(st2, sp, -8, xct_pub()))
    } else {
        st2
    }
}

/// True when `v` is a public, non-stack pointer attributed exclusively to external borrowed `"rawbuf"` region(s)
/// at exact zero offset (`po == 0`, never a shifted/interval pointer that could escape its borrowed buffer).
pub fn xct_zc_rawbuf_ptr_p(c: XaiCfgMap, v: Val) -> bool {
    let rs = xct_rs(v);
    let alsz = c.get("alsz");
    if (!v.is_none()) {
        if (!al_truthy(&(xct_s(v)))) {
            if xct_so(v).is_none() {
                if (!rs.is_none()) {
                    if (xct_po(v) == 0) {
                        al_map_fold((|ok: bool, id: String, _v| -> bool {
                            if al_truthy(&(ok)) {
                                (
                                    (!(id == "unk")) &&
                                    (
                                        (!(id == "tcb")) &&
                                        ((alsz.is_none() || (!alsz.contains_key(id))) && (al_at(xct_rg_get(c, id), 3) == "rawbuf"))
                                    )
                                )
                            } else {
                                None
                            }
                        }), true, rs)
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

/// True when `(pv, cv)` is an exact unmodified entry borrowed-span pair (`"p:arg<i>"` + fixnum `"c:arg<i>"` on single
/// `"rawbuf"` region `arg<i>` at `po == 0`), proving `rt_ffi_val_to_{u64,i64}` decode a caller-owned disjoint span.
// local
fn xcb_zc_ffi_span_ok_p(c: XaiCfgMap, pv: Val, cv: Val) -> bool {
    let pz = (if pv.is_none() { None } else { xct_zct(pv) });
    let cz = (if cv.is_none() { None } else { xct_zct(cv) });
    let rs = (if pv.is_none() { None } else { xct_rs(pv) });
    if al_truthy(&(xct_zc_rawbuf_ptr_p(c, pv))) {
        if (!cv.is_none()) {
            if (!al_truthy(&(xct_s(cv)))) {
                if xct_so(cv).is_none() {
                    if xct_rs(cv).is_none() {
                        if al_truthy(&(xct_fixnum_p(cv))) {
                            if stringp(pz) {
                                if stringp(cz) {
                                    if al_truthy(&(xav_str_starts_with_p(pz, "p:"))) {
                                        if al_truthy(&(xav_str_starts_with_p(cz, "c:"))) {
                                            {
                                                let id = (&pz[2..pz.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                                (
                                                    ((&cz[2..cz.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */) == id) &&
                                                    ((rs.len() == 1) && rs.contains_key(id))
                                                )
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

/// Fixed byte capacity written by a context `_init` or `_wipe` `rt_ffi_zc_*` wrapper, or 0 (fail closed).
// local
fn xcb_zc_ffi_ctx_need(name: String) -> i64 {
    if ((name == "rt_ffi_zc_aes128_ecb_ctx_init") || (name == "rt_ffi_zc_aes128_ecb_ctx_wipe")) {
        256
    } else if ((name == "rt_ffi_zc_aes256_ecb_ctx_init") || (name == "rt_ffi_zc_aes256_ecb_ctx_wipe")) {
        320
    } else if ((name == "rt_ffi_zc_aes128_gcm_ctx_init") ||
        (name == "rt_ffi_zc_aes128_gcm_ctx_wipe") ||
        (name == "rt_ffi_zc_aes256_gcm_ctx_init") ||
        (name == "rt_ffi_zc_aes256_gcm_ctx_wipe")) {
        2048
    } else {
        0
    }
}

/// True when `pv` is an exact, unmodified boxed entry parameter carrying validated fixed-capacity context provenance
/// `"ctx:arg<i>:<sz>"` on single `"rawbuf"` region `arg<i>` at `po == 0` with attested capacity `sz >= need`.
// local
fn xcb_zc_ffi_ctx_ok_p(c: XaiCfgMap, pv: Val, need: i64) -> bool {
    let pz = (if pv.is_none() { None } else { xct_zct(pv) });
    let rs = (if pv.is_none() { None } else { xct_rs(pv) });
    if (need > 0) {
        if al_truthy(&(xct_zc_rawbuf_ptr_p(c, pv))) {
            if stringp(pz) {
                if al_truthy(&(xav_str_starts_with_p(pz, "ctx:arg"))) {
                    {
                        let k = string_find(pz, ":", 4);
                        if (k > 7) {
                            if (al_wrap((k + 1)) < pz.len()) {
                                {
                                    let id = (&pz[4..k] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                    let e = xct_digits_end(pz, al_wrap((k + 1)));
                                    let nd = al_wrap((e - al_wrap((k + 1))));
                                    (
                                        (e == pz.len()) &&
                                        (
                                            (nd > 0) &&
                                            (
                                                (nd <= 10) &&
                                                (
                                                    (xct_digits_val(pz, al_wrap((k + 1)), e, 0) >= need) &&
                                                    ((rs.len() == 1) && rs.contains_key(id))
                                                )
                                            )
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

/// Exact output destination argument index list for each of the 38 `rt_ffi_zc_*` wrappers (matching `xcb-zc-ffi-disjoint-p`).
// local
fn xcb_zc_ffi_out_idxs(name: String) -> Vec<i64> {
    if (name == "rt_ffi_zc_sha256") {
        vec![2]
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_ctx_init"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_ctx_wipe")))) {
        vec![0]
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_ctx_encrypt_block"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_ctx_hp_mask")))) {
        vec![3]
    } else if ((name == "rt_ffi_zc_hmac_sha256") ||
        (name == "rt_ffi_zc_hmac_sha256_trunc") ||
        (name == "rt_ffi_zc_aes128_ecb_block") ||
        (name == "rt_ffi_zc_aes256_ecb_block") ||
        (name == "rt_ffi_zc_chacha20_hp_mask") ||
        (name == "rt_ffi_zc_hkdf_sha256_extract") ||
        (name == "rt_ffi_zc_hkdf_sha256_expand")) {
        vec![4]
    } else if (name == "rt_ffi_zc_chacha20_block") {
        vec![5]
    } else if (name == "rt_ffi_zc_hkdf_sha256_expand_label") {
        vec![6]
    } else if (name == "rt_ffi_zc_chacha20_xor") {
        vec![7]
    } else if al_truthy(&(xav_str_ends_with_p(name, "_ctx_seal"))) {
        vec![7, 9]
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_ctx_open"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_ctx_open_noclobb")))) {
        vec![9]
    } else if al_truthy(&(xav_str_ends_with_p(name, "_seal"))) {
        vec![8, 10]
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_open"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_open_noclobb")))) {
        vec![10]
    } else {
        None
    }
}

/// True when any declared output destination pointer argument of `rt_ffi_zc_*` helper `name` carries TCB provenance
/// (strictly bounded to `name`'s ABI output slots, never scanning unused argument registers).
pub fn xcb_zc_ffi_out_has_tc_p(name: String, args: Vec<Val>) -> bool {
    let n = xav_list_len(args);
    xav_list_any_p(
        (|idx: i64| -> bool {
            (if (idx < n) { xca_tc_p(xct_arg(args, idx)) } else { None })
        }),
        xcb_zc_ffi_out_idxs(name)
    )
}

/// Value a runtime helper writes through its first argument (an element set, a strbuf push, an in-place vector
/// transform or the in-place `strbuf-to-str` retag), or nil when it writes nothing through it.
pub fn xcb_rt_write_av(name: String, args: Vec<Val>) -> Val {
    let kind = xct_rt_kind(name);
    if (kind == "vset") {
        xct_arg(args, 2)
    } else if (kind == "sbpush") {
        xct_arg(args, 1)
    } else if (al_truthy(&(xav_str_starts_with_p(name, "rt_fbip_"))) &&
        ((kind == "vntt") ||
            (kind == "vpqmul") ||
            (kind == "vecc") ||
            (kind == "sbstr") ||
            (kind == "sbpush-str") ||
            (kind == "sbpush-slice") ||
            (kind == "argon2-fill") ||
            (kind == "sslot-seal-into") ||
            (kind == "sslot-open-into") ||
            (kind == "sslot-ecb-into") ||
            (kind == "sslot-quic-seal") ||
            (kind == "sslot-quic-open"))) {
        xct_sec()
    } else {
        None
    }
}

/// Level B write-effect transfer for `rt_ffi_zc_*`: preserves active stack-slot facts and `tcself` when every output
/// span is proven disjoint; otherwise invalidates all stack slots, AArch64 saved LR, and x86-64 `tcself` (`xcb-unk-store`).
pub fn xcb_rt_zc_ffi_unk_write(c: XaiCfgMap, st: Val, name: String, args: Vec<Val>, where_: String) -> Val {
    let d = xct_mk(true, 0, 0, None, None, xct_unk_rs(), None);
    let has_tc = xcb_zc_ffi_out_has_tc_p(name, args);
    let disj = (if (!al_truthy(&(has_tc))) { xcb_zc_ffi_disjoint_p(c, name, args) } else { None });
    if al_truthy(&(disj)) {
        (xcb_sticky(c, "unkptr", true), xcb_drop_sv(st))
    } else if al_truthy(&(has_tc)) {
        xcb_unk_store(xcb_tc_store_check(c, None, 8, d, where_), st, d)
    } else {
        xcb_unk_store(c, st, d)
    }
}

/// True when every output `(ptr, cap)` span written by `rt_ffi_zc_*` helper `name` is an exact, unmodified boxed
/// entry borrowed-buffer parameter pair (or fixed-capacity context parameter `>= need`), proven disjoint from stack/TCB.
pub fn xcb_zc_ffi_disjoint_p(c: XaiCfgMap, name: String, args: Vec<Val>) -> bool {
    if (name == "rt_ffi_zc_sha256") {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 2), xct_arg(args, 3))
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_ctx_init"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_ctx_wipe")))) {
        xcb_zc_ffi_ctx_ok_p(c, xct_arg(args, 0), xcb_zc_ffi_ctx_need(name))
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_ctx_encrypt_block"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_ctx_hp_mask")))) {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 3), xct_arg(args, 4))
    } else if ((name == "rt_ffi_zc_hmac_sha256") ||
        (name == "rt_ffi_zc_hmac_sha256_trunc") ||
        (name == "rt_ffi_zc_aes128_ecb_block") ||
        (name == "rt_ffi_zc_aes256_ecb_block") ||
        (name == "rt_ffi_zc_chacha20_hp_mask") ||
        (name == "rt_ffi_zc_hkdf_sha256_extract") ||
        (name == "rt_ffi_zc_hkdf_sha256_expand")) {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 4), xct_arg(args, 5))
    } else if (name == "rt_ffi_zc_chacha20_block") {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 5), xct_arg(args, 6))
    } else if (name == "rt_ffi_zc_hkdf_sha256_expand_label") {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 6), xct_arg(args, 7))
    } else if (name == "rt_ffi_zc_chacha20_xor") {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 7), xct_arg(args, 8))
    } else if al_truthy(&(xav_str_ends_with_p(name, "_ctx_seal"))) {
        if al_truthy(&(xcb_zc_ffi_span_ok_p(c, xct_arg(args, 7), xct_arg(args, 8)))) {
            xcb_zc_ffi_span_ok_p(c, xct_arg(args, 9), xct_arg(args, 10))
        } else {
            None
        }
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_ctx_open"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_ctx_open_noclobb")))) {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 9), xct_arg(args, 10))
    } else if al_truthy(&(xav_str_ends_with_p(name, "_seal"))) {
        if al_truthy(&(xcb_zc_ffi_span_ok_p(c, xct_arg(args, 8), xct_arg(args, 9)))) {
            xcb_zc_ffi_span_ok_p(c, xct_arg(args, 10), xct_arg(args, 11))
        } else {
            None
        }
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_open"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_open_noclobb")))) {
        xcb_zc_ffi_span_ok_p(c, xct_arg(args, 10), xct_arg(args, 11))
    } else {
        None
    }
}

/// True when any entry in `mnames` (MIR-label -> AIR-fn-name map) has value `want`.
pub fn xcb_mnames_has_val_p(m: XctAmap, want: String) -> bool {
    if mapp(m) {
        xav_list_any_p(
            (|k: String| -> bool {
                (m.get(k) == want)
            }),
            map_keys(m)
        )
    } else {
        None
    }
}

/// Tighten public scalar `v` with proven non-negative exclusive upper bound `u` (never widening existing `uub`).
// local
fn xcb_tighten_uub(v: Val, u: i64) -> Val {
    if ((!v.is_none()) && (!al_truthy(&(xct_s(v)))) && al_truthy(&(xct_scalar_p(v)))) {
        let old = xct_uub(v);
        let nu = (if (numberp(old) && (old < u)) { old } else { u });
        let v1 = map_put(xct_with_nn(v), 12, nu);
        if (nu <= 2147483649) {
            map_put(v1, 4, true)
        } else {
            v1
        }
    } else {
        v
    }
}

/// Level B helper: apply conditional zero-return `diz:<vn>` definite-init and `auz:<vn>` VN-checked bounds onto `st`.
pub fn xcb_apply_diz(st: Val, sp: Val, vn: Val) -> Val {
    if vn.is_none() {
        st
    } else {
        let diz = (al_at(st, 3)).get(concat("diz:", vn.to_string()));
        let st1 = if (mapp(diz) && (diz.len() > 0)) {
            xcb_set_di(st, xct_di_union(xcb_di(st), diz))
        } else {
            st
        };
        let auz = (al_at(st1, 3)).get(concat("auz:", vn.to_string()));
        if (!pairp(auz)) {
            st1
        } else {
            xav_list_fold(
                (|acc, e| {
                    let cvn = head(e);
                    let u = tail(e);
                    if (stringp(cvn) && numberp(u)) {
                        xcb_vn_map(
                            acc,
                            sp,
                            cvn,
                            (|v| {
                                xcb_tighten_uub(v, u)
                            })
                        )
                    } else {
                        acc
                    }
                }),
                st1,
                auz
            )
        }
    }
}

/// Byte width of a supported AIR-L vector type `(type (v T N))` or `(type (vec T N))` (8, 16, 32, or 64 bytes),
/// or 0 (fail closed) on invalid element type, non-fixnum/out-of-range lane count, or unsupported vector width.
// local
fn xct_vtype_bytes(tform: Val) -> i64 {
    if (pairp(tform) && (xav_air_id(head(tform)) == "type") && pairp(tail(tform))) {
        let vt = head(tail(tform));
        let vk = (if pairp(vt) { xav_air_id(head(vt)) } else { "" });
        if (pairp(vt) &&
            ((vk == "v") || (vk == "vec")) &&
            (xav_list_len(vt) == 3) &&
            al_truthy(&(fixnump(nth(2, vt)))) &&
            (nth(2, vt) > 0) &&
            (nth(2, vt) <= 64)) {
            let el = xav_air_id(nth(1, vt));
            let eb = (if ((el == "i8") || (el == "u8")) { 1 } else { (if ((el == "i16") || (el == "u16")) { 2 } else { (if ((el == "i32") || (el == "u32") || (el == "f32")) { 4 } else { (if ((el == "i64") || (el == "u64") || (el == "f64") || (el == "val") || (el == "ptr")) { 8 } else { 0 }) }) }) });
            let w = (if (eb > 0) { al_wrap((eb * nth(2, vt))) } else { 0 });
            if ((w == 8) || (w == 16) || (w == 32) || (w == 64)) {
                w
            } else {
                0
            }
        } else {
            0
        }
    } else {
        0
    }
}

/// Level A transfer for `v.load ((type V) base off)`: checks base, offset, and `l.alloca` span bounds, reading vector width.
pub fn xct_eval_vload(c: XaiCfgMap, dsts: Vec<Val>, args: Vec<Val>) -> XaiCfgMap {
    if (xav_list_len(args) < 3) {
        xct_viol(c, concat(xct_where(c), ": malformed v.load arity (fail closed)"))
    } else {
        let base = xct_opnd(c, nth(1, args));
        let off = xct_opnd(c, nth(2, args));
        let w = xct_vtype_bytes(nth(0, args));
        if (!(al_truthy(&(xct_all_p(vec![base, off]))))) {
            c
        } else if (w <= 0) {
            xct_viol(c, concat(xct_where(c), ": unrecognized vector type in v.load (fail closed)"))
        } else {
            let c1 = xct_addr_check(c, "v.load", base, xct_const(0), off);
            let ids0 = xct_base_ids(base);
            let disp = xct_disp_of(nth(2, args));
            let dyn_d = disp.is_none();
            let raw = xct_objrel(base, disp, None, None);
            let orel = xct_orel_w(raw, w);
            let (oerr, alw) = xct_alloca_access_check(c1, ids0, base, dyn_d, (if al_truthy(&(dyn_d)) { off } else { None }), 1, (if al_truthy(&(dyn_d)) { 0 } else { disp }), raw, w);
            let c1b = (if oerr.is_none() { c1 } else { xct_viol(c1, concat(xct_where(c1), ": ", oerr)) });
            let rids = (if al_truthy(&(alw)) { cons("unk", xcb_alloca_all_ids(c1b, ids0)) } else { ids0 });
            let (s, _fx) = xct_rg_read_loop(c1b, rids, (if al_truthy(&(alw)) { None } else { orel }), None, true);
            xct_def_dsts(c1b, dsts, xct_mk(s, 0, 0, None, None, None, None))
        }
    }
}

/// Level A transfer for `v.store ((type V) base off val)`: checks base, offset, and `l.alloca` span bounds, joining val taint.
pub fn xct_eval_vstore(c: XaiCfgMap, args: Vec<Val>) -> XaiCfgMap {
    if (xav_list_len(args) < 4) {
        xct_viol(c, concat(xct_where(c), ": malformed v.store arity (fail closed)"))
    } else {
        let base = xct_opnd(c, nth(1, args));
        let off = xct_opnd(c, nth(2, args));
        let val = xct_opnd(c, nth(3, args));
        let w = xct_vtype_bytes(nth(0, args));
        if (!(al_truthy(&(xct_all_p(vec![base, off, val]))))) {
            c
        } else if (w <= 0) {
            xct_viol(c, concat(xct_where(c), ": unrecognized vector type in v.store (fail closed)"))
        } else {
            let c1 = xct_addr_check(c, "v.store", base, xct_const(0), off);
            let ids0 = xct_base_ids(base);
            let disp = xct_disp_of(nth(2, args));
            let dyn_d = disp.is_none();
            let raw = xct_objrel(base, disp, None, None);
            let orel = xct_orel_w(raw, w);
            let (oerr, alw) = xct_alloca_access_check(c1, ids0, base, dyn_d, (if al_truthy(&(dyn_d)) { off } else { None }), 1, (if al_truthy(&(dyn_d)) { 0 } else { disp }), raw, w);
            let c1b = (if oerr.is_none() { c1 } else { xct_viol(c1, concat(xct_where(c1), ": ", oerr)) });
            let wids = (if al_truthy(&(alw)) { cons("unk", xcb_alloca_all_ids(c1b, ids0)) } else { ids0 });
            xct_rg_write_loop(
                c1b,
                wids,
                (if al_truthy(&(alw)) { None } else { orel }),
                xct_store_taint(c1b, val),
                None
            )
        }
    }
}

/// Exact public-only summary for OS capability probes (`getenv`, `getauxval`) in `--ct-rt` mode only:
/// rejects any secret, stack, or unattributed pointer passed to `getenv`, and fails closed on every other symbol.
pub fn xct_rt_ext_probe_apply(c: XaiCfgMap, name: String, args: Vec<Val>, where_: String) -> Val {
    if (!al_truthy(&(c.get("rt-mode")))) {
        (xct_viol(c, concat(where_, ": external C call ", name, " forbidden outside --ct-rt (fail closed)")), xct_top(), None)
    } else if (name == "getenv") {
        let a0 = xct_arg(args, 0);
        let c1 = xct_need_pub(c, a0, "name pointer passed to getenv", where_);
        let c2 = (if (!xct_so(a0).is_none()) { xct_viol(c1, concat(where_, ": stack pointer passed to getenv (fail closed)")) } else { (if (!al_truthy(&(xct_zc_attr_ptr_p(a0)))) { xct_viol(c1, concat(where_, ": unattributed pointer passed to getenv (fail closed)")) } else { (if al_truthy(&(xct_reach_secret_p(c1, a0))) { xct_viol(c1, concat(where_, ": secret string content passed to getenv (fail closed)")) } else { c1 }) }) });
        (c2, xct_ptr_av("const", "obj"), true)
    } else if (name == "getauxval") {
        let a0 = xct_arg(args, 0);
        let c1 = xct_need_pub(c, a0, "type passed to getauxval", where_);
        let c2 = if al_truthy(&(xct_reach_secret_p(c1, a0))) {
            xct_viol(c1, concat(where_, ": secret input passed to getauxval (fail closed)"))
        } else {
            c1
        };
        (c2, xct_pub(), true)
    } else {
        (xct_viol(c, concat(where_, ": unaudited external C call ", name, " (fail closed)")), xct_top(), None)
    }
}

/// Level A transfer for `call.ext.raw ((sym NAME) (i nfixed) args...)` in `--ct-rt` mode.
pub fn xct_eval_ext_raw(c: XaiCfgMap, dsts: Vec<Val>, args: Vec<Val>) -> XaiCfgMap {
    let name = xct_sym_name(head(args));
    let avs = xct_opnds(c, tail(tail(args)));
    let where_ = xct_where(c);
    if (!al_truthy(&(xct_all_p(avs)))) {
        c
    } else if name.is_none() {
        xct_viol(c, concat(where_, ": indirect call.ext.raw (fail closed)"))
    } else {
        let (c2, r, _h) = xct_rt_ext_probe_apply(c, name, avs, where_);
        xct_def_dsts(c2, dsts, r)
    }
}

/// True when `v` is a non-stack pointer whose every region in `rs` is attributed (not nil, not `"unk"`, not `"tcb"`).
// local
fn xct_zc_attr_ptr_p(v: Val) -> bool {
    let rs = (if v.is_none() { None } else { xct_rs(v) });
    if (!v.is_none()) {
        if xct_so(v).is_none() {
            if (!rs.is_none()) {
                xav_list_all_p(
                    (|id: String| -> bool {
                        ((!(id == "unk")) && (!(id == "tcb")))
                    }),
                    map_keys(rs)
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

/// True when `v` is an attributed non-stack pointer whose tracked offset `po` survived address computation with finite
/// non-negative bounds (`0 <= lb(po) <= ub(po)`), rejecting bitwise-mangled, negative, or unbounded pointers.
// local
fn xct_zc_proven_ptr_p(v: Val) -> bool {
    let po = (if v.is_none() { None } else { xct_po(v) });
    let lo = xct_po_lb(po);
    let hi = xct_po_ub(po);
    if al_truthy(&(xct_zc_attr_ptr_p(v))) {
        (numberp(lo) && ((lo >= 0) && numberp(hi)))
    } else {
        None
    }
}

/// Proven non-negative inclusive byte/count upper bound of scalar `v` in `[0, lim]`, or nil when unproved.
// local
fn xct_zc_len_ub(v: Val, lim: i64) -> Val {
    if v.is_none() {
        None
    } else if (al_truthy(&(xct_known_p(v))) && (xct_ko(v) >= 0) && (xct_ko(v) <= lim)) {
        xct_ko(v)
    } else if (al_truthy(&(xct_nn(v))) &&
        al_truthy(&(xct_scalar_p(v))) &&
        numberp(xct_max_of(v)) &&
        (xct_max_of(v) >= 0) &&
        (xct_max_of(v) <= lim)) {
        xct_max_of(v)
    } else {
        None
    }
}

/// True when `pv` has surviving provenance (`xct-zc-proven-ptr-p`) and `nbytes` is a proven non-negative upper bound
/// whose span end `ub(po) + nbytes` does not overflow 61-bit offsets.
// local
fn xct_zc_span_bound_p(pv: Val, nbytes: Val) -> bool {
    if al_truthy(&(xct_zc_proven_ptr_p(pv))) {
        if al_truthy(&(fixnump(nbytes))) {
            ((nbytes >= 0) && (!((xcb_fx_add(xct_po_ub(xct_po(pv)), nbytes)).is_none())))
        } else {
            None
        }
    } else {
        None
    }
}

/// Read exact aligned 8-byte `ctx` slot `off` from `ids`, verifying it exists in `fld` and is public: `(values c av ok)`.
// local
fn xct_zc_ctx_word(c: XaiCfgMap, ids: XaiStrList, off: i64, name: String, where_: String) -> Val {
    let fv = xct_fld_load(c, ids, off, 8);
    if fv.is_none() {
        (xct_viol(
            c,
            concat(where_, ": unverified or missing ctx[", off.to_string(), "] word passed to ", name, " (fail closed)")
        ), xct_top(), None)
    } else if al_truthy(&(xct_s(fv))) {
        (xct_viol(
            c,
            concat(where_, ": secret ctx[", off.to_string(), "] metadata word passed to ", name, " (fail closed)")
        ), fv, None)
    } else {
        (c, fv, true)
    }
}

/// Verify all `offs` in `ctx` are present and public, returning `(values c words-map ok)`.
// local
fn xct_zc_ctx_check(c: XaiCfgMap, ids: XaiStrList, offs: Vec<Val>, name: String, where_: String, wm: XctAmap, ok: bool) -> Val {
    if offs.is_none() {
        (c, wm, ok)
    } else {
        let (c1, v, wok) = xct_zc_ctx_word(c, ids, head(offs), name, where_);
        xct_zc_ctx_check(c1, ids, tail(offs), name, where_, map_put(wm, head(offs), v), (if al_truthy(&(ok)) { wok } else { None }))
    }
}

/// True when `fn` is one of the audited `--ct-rt` HW AEAD open wrappers whose HW leaf already discharged the
/// single `--ct-leaf`-audited MAC verdict branch.
// local
fn xct_zc_hw_open_owner_p(fn_: String) -> bool {
    (
        (fn_ == "rt_zc_aes_gcm_open_k") ||
        (
            (fn_ == "rt_zc_aes128_gcm_open_ctx") ||
            (
                (fn_ == "rt_zc_aes256_gcm_open_ctx") ||
                (
                    (fn_ == "rt_zc_aes_gcm_open_noclobb_k") ||
                    (
                        (fn_ == "rt_zc_aes128_gcm_open_noclobb_ctx") ||
                        (
                            (fn_ == "rt_zc_aes256_gcm_open_noclobb_ctx") ||
                            (
                                (fn_ == "rt_zc_aes_gcm_ctx_open_k") ||
                                (
                                    (fn_ == "rt_zc_aes128_gcm_ctx_open_ctx") ||
                                    (
                                        (fn_ == "rt_zc_aes256_gcm_ctx_open_ctx") ||
                                        (
                                            (fn_ == "rt_zc_aes_gcm_ctx_open_noclobb_k") ||
                                            (
                                                (fn_ == "rt_zc_aes128_gcm_ctx_open_noclobb_ctx") ||
                                                (
                                                    (fn_ == "rt_zc_aes256_gcm_ctx_open_noclobb_ctx") ||
                                                    (
                                                        (fn_ == "rt_zc_cc_aead_hw") ||
                                                        (
                                                            (fn_ == "rt_zc_chacha20_poly1305_open_ctx") ||
                                                            (fn_ == "rt_zc_chacha20_poly1305_open_noclobb_ctx")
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

/// Fail-closed `l.alloca` size check for a buffer pointer `pv` accessed for up to `nbytes` bytes: returns error suffix or nil.
pub fn xct_zc_buf_alloca_err(c: XaiCfgMap, pv: Val, nbytes: Val, role: String, name: String) -> Option<String> {
    let alsz = c.get("alsz");
    if (alsz.is_none() || xct_rs(pv).is_none()) {
        None
    } else {
        let po = xct_po(pv);
        let lo = xct_po_lb(po);
        let hi = xct_po_ub(po);
        xav_list_fold(
            (|acc, id: String| {
                if (!acc.is_none()) {
                    acc
                } else {
                    let sz = alsz.get(id);
                    if (!numberp(sz)) {
                        None
                    } else {
                        let hi_end = if (numberp(hi) && al_truthy(&(fixnump(nbytes))) && (nbytes >= 0)) {
                            xcb_fx_add(hi, nbytes)
                        } else {
                            None
                        };
                        if ((!numberp(lo)) || (lo < 0) || hi_end.is_none() || (hi_end > sz)) {
                            concat(role, " buffer into l.alloca region ", id, " (size ", sz.to_string(), ") not proven in-bounds in ", name, " (fail closed)")
                        } else {
                            None
                        }
                    }
                }
            }),
            None,
            map_keys(xct_rs(pv))
        )
    }
}

/// Enumerate all possible values in `0..7` of public value `cmv`, or nil if not proven strictly within `{0, 2, 3, 6}`.
// local
fn xct_zc_ecb_modes(cmv: Val) -> Val {
    if (al_truthy(&(xct_s(cmv))) ||
        (!al_truthy(&(xct_hz(cmv)))) ||
        (!((xct_kz(cmv) & 65528) == 65528))) {
        None
    } else {
        let kz = xct_kz(cmv);
        let ko = xct_ko(cmv);
        let poss = xav_list_fold(
            (|acc: Vec<Val>, m: i64| -> Vec<Val> {
                if (((m & kz) == 0) && ((m & ko) == ko)) {
                    cons(m, acc)
                } else {
                    acc
                }
            }),
            None,
            vec![7, 6, 5, 4, 3, 2, 1, 0]
        );
        if ((!poss.is_none()) &&
            al_truthy(&(xav_list_all_p(
                (|m: i64| -> bool {
                    ((m == 0) || ((m == 2) || ((m == 3) || (m == 6))))
                }),
                poss
            )))) {
            poss
        } else {
            None
        }
    }
}

/// True when every target region of `pv` has a proven byte bound >= `need` (`l.alloca` with `ub(po)+need <= sz`,
/// or exact unmodified fixed-capacity context parameter `ctx:arg<i>:<sz>` with `sz >= need`).
// local
fn xct_zc_src_span_proven_p(c: XaiCfgMap, pv: Val, need: i64) -> bool {
    if al_truthy(&(xct_zc_span_bound_p(pv, need))) {
        al_or(
            xcb_zc_ffi_ctx_ok_p(c, pv, need),
            || {
                let alsz = c.get("alsz");
                let hi = xct_po_ub(xct_po(pv));
                if (!alsz.is_none()) {
                    if numberp(hi) {
                        {
                            let hend = xcb_fx_add(hi, need);
                            if (!hend.is_none()) {
                                xav_list_all_p(
                                    (|id: String| -> bool {
                                        let sz = alsz.get(id);
                                        (numberp(sz) && (hend <= sz))
                                    }),
                                    map_keys(xct_rs(pv))
                                )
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
            }
        )
    } else {
        None
    }
}

/// Append all `al:...` region ids in `c["alsz"]` except `excl` onto `ids` (keeps pre-call `ctx` `fld` live so
/// fixpoint round 2 preserves the root-cause `l.alloca` violation while widening every other stack buffer).
// local
fn xct_zc_widen_other_allocas(c: XaiCfgMap, ids: XaiStrList, excl: XaiStrList) -> XaiStrList {
    let alsz = c.get("alsz");
    if alsz.is_none() {
        ids
    } else {
        xav_list_fold(
            (|acc: XaiStrList, id: String| -> XaiStrList {
                if (!((member(id, excl)).is_none())) {
                    acc
                } else {
                    cons(id, acc)
                }
            }),
            ids,
            map_keys(alsz)
        )
    }
}

/// Exact CT summary for the `--ct-leaf`-audited AES-128/256-ECB HW leaves (`rt_aead_aes{128,256}_ecb_hw`) in `--ct-rt`.
/// Supports exact or public-joined subsets of `cmode` in `{0 (uncached 16B), 2 (HIT 16B), 3 (init-only), 6 (HIT 5B HP)}`.
pub fn xct_rt_zc_ecb_hw(c: XaiCfgMap, name: String, args: Vec<Val>, where_: String) -> Val {
    let ctx = xct_arg(args, 0);
    let c1 = xct_need_pub(c, ctx, concat("ctx pointer passed to ", name), where_);
    let ctx_ok = (if (xct_po(ctx) == 0) { xct_zc_attr_ptr_p(ctx) } else { None });
    let ctx_ae = (if al_truthy(&(ctx_ok)) { xct_zc_buf_alloca_err(c1, ctx, 40, "ctx", name) } else { None });
    let c2 = (if (!al_truthy(&(ctx_ok))) { xct_viol(c1, concat(where_, ": unattributed or misaligned ctx passed to ", name, " (fail closed)")) } else { (if (!ctx_ae.is_none()) { xct_viol(c1, concat(where_, ": ", ctx_ae)) } else { c1 }) });
    if ((!al_truthy(&(ctx_ok))) || (!ctx_ae.is_none())) {
        (c2, xct_sec())
    } else {
        let (c3, wm, ok) = xct_zc_ctx_check(c2, xct_base_ids(ctx), vec![0, 8, 16, 24, 32], name, where_, HashMap::new(), true);
        if (!al_truthy(&(ok))) {
            (c3, xct_sec())
        } else {
            let kp = wm.get(0);
            let ip = wm.get(8);
            let op = wm.get(16);
            let cep = wm.get(24);
            let cmv = wm.get(32);
            let ms = xct_zc_ecb_modes(cmv);
            let klen = (if (name == "rt_aead_aes256_ecb_hw") { 32 } else { 16 });
            let csz = (if (name == "rt_aead_aes256_ecb_hw") { 304 } else { 240 });
            if ms.is_none() {
                (xct_viol(
                    c3,
                    concat(where_, ": unsupported or non-constant cache_mode passed to ", name, " (fail closed)")
                ), xct_sec())
            } else {
                let has0 = (!((member(0, ms)).is_none()));
                let has2 = (!((member(2, ms)).is_none()));
                let has3 = (!((member(3, ms)).is_none()));
                let has6 = (!((member(6, ms)).is_none()));
                let has_enc = (if al_truthy(&(has0)) { has0 } else { (if al_truthy(&(has2)) { has2 } else { has6 }) });
                let has_c = (if al_truthy(&(has2)) { has2 } else { (if al_truthy(&(has3)) { has3 } else { has6 }) });
                let has_k = (if al_truthy(&(has0)) { has0 } else { has3 });
                let out_n = (if (al_truthy(&(has0)) || al_truthy(&(has2))) { 16 } else { 5 });
                let o_ok = (if (!al_truthy(&(has_enc))) { true } else { xct_zc_span_bound_p(op, out_n) });
                let i_ok = (if (!al_truthy(&(has_enc))) { true } else { xct_zc_span_bound_p(ip, 16) });
                let c_ok = (if (!al_truthy(&(has_c))) { true } else { xct_zc_span_bound_p(cep, csz) });
                let k_ok = (if (!al_truthy(&(has_k))) { true } else { xct_zc_span_bound_p(kp, klen) });
                let o_ae = (if al_truthy(&(has_enc)) { xct_zc_buf_alloca_err(c3, op, out_n, "out", name) } else { None });
                let i_ae = (if al_truthy(&(has_enc)) { xct_zc_buf_alloca_err(c3, ip, 16, "in", name) } else { None });
                let c_ae = (if al_truthy(&(has_c)) { xct_zc_buf_alloca_err(c3, cep, csz, "cache", name) } else { None });
                let k_ae = (if al_truthy(&(has_k)) { xct_zc_buf_alloca_err(c3, kp, klen, "key", name) } else { None });
                let c4a = if al_truthy(&(o_ok)) {
                    c3
                } else {
                    xct_viol(c3, concat(where_, ": unattributed out pointer in ctx passed to ", name, " (fail closed)"))
                };
                let c4b = if al_truthy(&(c_ok)) {
                    c4a
                } else {
                    xct_viol(c4a, concat(where_, ": unattributed cache_ptr in ctx passed to ", name, " (fail closed)"))
                };
                let c4c = if al_truthy(&(k_ok)) {
                    c4b
                } else {
                    xct_viol(
                        c4b,
                        concat(where_, ": unattributed key pointer in ctx passed to ", name, " (fail closed)")
                    )
                };
                let c4d = if al_truthy(&(i_ok)) {
                    c4c
                } else {
                    xct_viol(c4c, concat(where_, ": unattributed in pointer in ctx passed to ", name, " (fail closed)"))
                };
                let c4e = (if o_ae.is_none() { c4d } else { xct_viol(c4d, concat(where_, ": ", o_ae)) });
                let c4f = (if i_ae.is_none() { c4e } else { xct_viol(c4e, concat(where_, ": ", i_ae)) });
                let c4g = (if c_ae.is_none() { c4f } else { xct_viol(c4f, concat(where_, ": ", c_ae)) });
                let c4 = (if k_ae.is_none() { c4g } else { xct_viol(c4g, concat(where_, ": ", k_ae)) });
                let k_span = if al_truthy(&(k_ok)) {
                    (if k_ae.is_none() { xct_zc_src_span_proven_p(c4, kp, klen) } else { None })
                } else {
                    None
                };
                let k_ids = if (al_truthy(&(k_ok)) && k_ae.is_none()) {
                    xct_base_ids(kp)
                } else {
                    cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(kp)))
                };
                let ctx_ids = xct_base_ids(ctx);
                let c_wids = (if (!al_truthy(&(c_ok))) { cons("unk", xct_zc_widen_other_allocas(c4, xct_base_ids(cep), ctx_ids)) } else { (if (!c_ae.is_none()) { xct_zc_widen_other_allocas(c4, xct_base_ids(cep), ctx_ids) } else { xct_base_ids(cep) }) });
                let (ks0, _kfx) = (if al_truthy(&(has3)) { xct_rg_read_loop(c4, k_ids, None, None, true) } else { (None, None) });
                let c5 = if al_truthy(&(has3)) {
                    xct_rg_write_loop(c4, c_wids, None, (if (!al_truthy(&(k_span))) { true } else { ks0 }), None)
                } else {
                    c4
                };
                if (!al_truthy(&(has_enc))) {
                    (c5, xct_const(0))
                } else {
                    let src_ok = if al_truthy(&(i_ok)) {
                        if i_ae.is_none() {
                            if al_truthy(&(if (!(al_truthy(&(has2)) || al_truthy(&(has6)))) {
                                    true
                                } else {
                                    (if al_truthy(&(c_ok)) { c_ae.is_none() } else { None })
                                })) {
                                if (!al_truthy(&(has0))) {
                                    true
                                } else {
                                    (if al_truthy(&(k_ok)) { k_ae.is_none() } else { None })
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
                    let src_span = if al_truthy(&(src_ok)) {
                        if al_truthy(&(xct_zc_src_span_proven_p(c5, ip, 16))) {
                            if al_truthy(&(if (!(al_truthy(&(has2)) || al_truthy(&(has6)))) {
                                    true
                                } else {
                                    xct_zc_src_span_proven_p(c5, cep, csz)
                                })) {
                                (if (!al_truthy(&(has0))) { true } else { xct_zc_src_span_proven_p(c5, kp, klen) })
                            } else {
                                None
                            }
                        } else {
                            None
                        }
                    } else {
                        None
                    };
                    let in_ids0 = append(
                        xct_base_ids(ip),
                        append(
                            (if (al_truthy(&(has2)) || al_truthy(&(has6))) { xct_base_ids(cep) } else { None }),
                            (if al_truthy(&(has0)) { xct_base_ids(kp) } else { None })
                        )
                    );
                    let in_ids = (if al_truthy(&(src_ok)) { in_ids0 } else { cons("unk", xcb_alloca_all_ids(c5, in_ids0)) });
                    let o_wids = (if (!al_truthy(&(o_ok))) { cons("unk", xct_zc_widen_other_allocas(c5, xct_base_ids(op), ctx_ids)) } else { (if (!o_ae.is_none()) { xct_zc_widen_other_allocas(c5, xct_base_ids(op), ctx_ids) } else { xct_base_ids(op) }) });
                    let (cs0, _cfx) = xct_rg_read_loop(c5, in_ids, None, None, true);
                    (xct_rg_write_loop(c5, o_wids, None, (if (!al_truthy(&(src_span))) { true } else { cs0 }), None), xct_const(0))
                }
            }
        }
    }
}

/// Exact CT summary for the `--ct-leaf`-audited GCM HW leaves (`rt_aead_aes{128,256}_gcm{,_fast}_hw`) and
/// ChaCha20-Poly1305 HW leaves (`rt_aead_chacha20_avx{2,512}`) in `--ct-rt` mode only.
/// Supports `cmode = 0` (uncached), `2` (pre-expanded HIT, required + `nlen=12` for `*_fast_hw`), and `3` (init-only).
pub fn xct_rt_zc_aead_hw(c: XaiCfgMap, gcm_p: bool, name: String, args: Vec<Val>, where_: String) -> Val {
    let ctx = xct_arg(args, 0);
    let c1 = xct_need_pub(c, ctx, concat("ctx pointer passed to ", name), where_);
    let ctx_ok = (if (xct_po(ctx) == 0) { xct_zc_attr_ptr_p(ctx) } else { None });
    let ctx_sz = (if al_truthy(&(gcm_p)) { 112 } else { 88 });
    let ctx_ae = (if al_truthy(&(ctx_ok)) { xct_zc_buf_alloca_err(c1, ctx, ctx_sz, "ctx", name) } else { None });
    let c2 = (if (!al_truthy(&(ctx_ok))) { xct_viol(c1, concat(where_, ": unattributed or misaligned ctx passed to ", name, " (fail closed)")) } else { (if (!ctx_ae.is_none()) { xct_viol(c1, concat(where_, ": ", ctx_ae)) } else { c1 }) });
    let offs = if al_truthy(&(gcm_p)) {
        vec![0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80, 88, 96, 104]
    } else {
        vec![0, 8, 16, 24, 32, 40, 48, 56, 64, 72, 80]
    };
    if ((!al_truthy(&(ctx_ok))) || (!ctx_ae.is_none())) {
        (c2, xct_sec())
    } else {
        let (c3, wm, ok) = xct_zc_ctx_check(c2, xct_base_ids(ctx), offs, name, where_, HashMap::new(), true);
        if (!al_truthy(&(ok))) {
            (c3, xct_sec())
        } else {
            let kp = wm.get(0);
            let np = wm.get(8);
            let ap = wm.get(16);
            let alen = wm.get(24);
            let inp = wm.get(32);
            let ilen = wm.get(40);
            let outp = wm.get(48);
            let tagp = wm.get(56);
            let isdec = wm.get(64);
            let cep = (if al_truthy(&(gcm_p)) { wm.get(88) } else { None });
            let cmv = (if al_truthy(&(gcm_p)) { wm.get(96) } else { None });
            let cm = (if (al_truthy(&(gcm_p)) && al_truthy(&(xct_known_p(cmv)))) { xct_ko(cmv) } else { 0 });
            let fast_leaf = ((name == "rt_aead_aes128_gcm_fast_hw") || (name == "rt_aead_aes256_gcm_fast_hw"));
            let klen = if ((name == "rt_aead_aes128_gcm_hw") || (name == "rt_aead_aes128_gcm_fast_hw")) {
                16
            } else {
                32
            };
            let dec_known = if al_truthy(&(xct_known_p(isdec))) {
                if (xct_ko(isdec) == 0) {
                    true
                } else {
                    if (xct_ko(isdec) == 1) {
                        true
                    } else {
                        (if al_truthy(&(gcm_p)) { (xct_ko(isdec) == 2) } else { None })
                    }
                }
            } else {
                None
            };
            let aux_ok = if al_truthy(&(gcm_p)) {
                if al_truthy(&(xct_known_p(wm.get(104)))) {
                    if (xct_ko(wm.get(104)) == 0) {
                        if al_truthy(&(xct_known_p(cmv))) {
                            (if al_truthy(&(fast_leaf)) { if (cm == 2) {
                                if al_truthy(&(xct_zc_attr_ptr_p(cep))) {
                                    (if al_truthy(&(xct_known_p(wm.get(80)))) { (xct_ko(wm.get(80)) == 12) } else { None })
                                } else {
                                    None
                                }
                            } else {
                                None
                            } } else { (if (cm == 0) { (if al_truthy(&(xct_known_p(cep))) { (xct_ko(cep) == 0) } else { None }) } else { (if ((cm == 2) || (cm == 3)) { xct_zc_attr_ptr_p(cep) } else { None }) }) })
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
                (if al_truthy(&(xct_known_p(wm.get(72)))) { (xct_ko(wm.get(72)) == 0) } else { None })
            };
            if (al_truthy(&(gcm_p)) && al_truthy(&(aux_ok)) && (cm == 3)) {
                let c_ok = xct_zc_span_bound_p(cep, 1600);
                let k_ok = xct_zc_span_bound_p(kp, klen);
                let c_ae = xct_zc_buf_alloca_err(c3, cep, 1600, "cache", name);
                let k_ae = xct_zc_buf_alloca_err(c3, kp, klen, "key", name);
                let c4a = if al_truthy(&(c_ok)) {
                    c3
                } else {
                    xct_viol(
                        c3,
                        concat(where_, ": unattributed cache pointer in ctx passed to ", name, " (fail closed)")
                    )
                };
                let c4b = if al_truthy(&(k_ok)) {
                    c4a
                } else {
                    xct_viol(
                        c4a,
                        concat(where_, ": unattributed key pointer in ctx passed to ", name, " (fail closed)")
                    )
                };
                let ck_ae = (if al_truthy(&(c_ae)) { c_ae } else { k_ae });
                let c4 = (if ck_ae.is_none() { c4b } else { xct_viol(c4b, concat(where_, ": ", ck_ae)) });
                let k_ids = if (al_truthy(&(k_ok)) && k_ae.is_none()) {
                    xct_base_ids(kp)
                } else {
                    cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(kp)))
                };
                let c_ids = (if (!al_truthy(&(c_ok))) { cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(cep))) } else { (if (!c_ae.is_none()) { xcb_alloca_all_ids(c4, xct_base_ids(cep)) } else { xct_base_ids(cep) }) });
                let (cs, _cfx) = xct_rg_read_loop(c4, k_ids, None, None, true);
                (xct_rg_write_loop(c4, c_ids, None, cs, None), xct_const(1))
            } else {
                let c4a = if al_truthy(&(dec_known)) {
                    c3
                } else {
                    xct_viol(
                        c3,
                        concat(where_, ": non-constant or out-of-range isdec in ctx passed to ", name, " (fail closed)")
                    )
                };
                let c4 = if al_truthy(&(aux_ok)) {
                    c4a
                } else {
                    xct_viol(
                        c4a,
                        concat(where_, ": non-zero auxiliary ctx slot outside exact ZC fast path in ", name, " (fail closed)")
                    )
                };
                let use_cache = (if al_truthy(&(gcm_p)) { (cm == 2) } else { None });
                let nlen = (if al_truthy(&(gcm_p)) { xct_zc_len_ub(wm.get(80), 1073741824) } else { 12 });
                let an = xct_zc_len_ub(alen, 1073741824);
                let in_n = xct_zc_len_ub(ilen, 1073741824);
                let zero_a = (if al_truthy(&(xct_known_p(alen))) { (xct_ko(alen) == 0) } else { None });
                let zero_in = (if al_truthy(&(xct_known_p(ilen))) { (xct_ko(ilen) == 0) } else { None });
                let dst_ok = if al_truthy(&(xct_zc_span_bound_p(outp, in_n))) {
                    xct_zc_span_bound_p(tagp, 16)
                } else {
                    None
                };
                let src_ok = if al_truthy(&(if al_truthy(&(use_cache)) {
                        xct_zc_span_bound_p(cep, 1600)
                    } else {
                        xct_zc_span_bound_p(kp, klen)
                    })) {
                    if al_truthy(&(xct_zc_span_bound_p(np, nlen))) {
                        if al_truthy(&((if al_truthy(&(zero_a)) { zero_a } else { xct_zc_span_bound_p(ap, an) }))) {
                            (if al_truthy(&(zero_in)) { zero_in } else { xct_zc_span_bound_p(inp, in_n) })
                        } else {
                            None
                        }
                    } else {
                        None
                    }
                } else {
                    None
                };
                let dst_ae = al_or(
                    xct_zc_buf_alloca_err(c4, outp, in_n, "out", name),
                    || xct_zc_buf_alloca_err(c4, tagp, 16, "tag", name)
                );
                let src_ae = al_or(
                    if al_truthy(&(use_cache)) {
                        xct_zc_buf_alloca_err(c4, cep, 1600, "cache", name)
                    } else {
                        xct_zc_buf_alloca_err(c4, kp, klen, "key", name)
                    },
                    || al_or(
                        xct_zc_buf_alloca_err(c4, np, nlen, "nonce", name),
                        || al_or(
                            (if al_truthy(&(zero_a)) { None } else { xct_zc_buf_alloca_err(c4, ap, an, "aad", name) }),
                            || (if al_truthy(&(zero_in)) { None } else { xct_zc_buf_alloca_err(c4, inp, in_n, "in", name) })
                        )
                    )
                );
                let buf_ae = (if al_truthy(&(dst_ae)) { dst_ae } else { src_ae });
                let c5a = if al_truthy(&(dst_ok)) {
                    c4
                } else {
                    xct_viol(
                        c4,
                        concat(where_, ": unattributed out/tag pointer in ctx passed to ", name, " (fail closed)")
                    )
                };
                let c5b = if al_truthy(&(src_ok)) {
                    c5a
                } else {
                    xct_viol(
                        c5a,
                        concat(where_, ": unattributed source pointer in ctx passed to ", name, " (fail closed)")
                    )
                };
                let c5 = (if buf_ae.is_none() { c5b } else { xct_viol(c5b, concat(where_, ": ", buf_ae)) });
                let k_ids = (if al_truthy(&(use_cache)) { xct_base_ids(cep) } else { xct_base_ids(kp) });
                let in_ids0 = append(
                    k_ids,
                    append(
                        xct_base_ids(np),
                        append(
                            (if al_truthy(&(zero_a)) { None } else { xct_base_ids(ap) }),
                            append((if al_truthy(&(zero_in)) { None } else { xct_base_ids(inp) }), xct_base_ids(tagp))
                        )
                    )
                );
                let in_ids = if (al_truthy(&(src_ok)) && src_ae.is_none()) {
                    in_ids0
                } else {
                    cons("unk", xcb_alloca_all_ids(c5, in_ids0))
                };
                let out_ids = (if (!al_truthy(&(dst_ok))) { cons("unk", xcb_alloca_all_ids(c5, xct_base_ids(outp))) } else { (if (!dst_ae.is_none()) { xcb_alloca_all_ids(c5, xct_base_ids(outp)) } else { xct_base_ids(outp) }) });
                let tag_ids = (if (!al_truthy(&(dst_ok))) { cons("unk", xcb_alloca_all_ids(c5, xct_base_ids(tagp))) } else { (if (!dst_ae.is_none()) { xcb_alloca_all_ids(c5, xct_base_ids(tagp)) } else { xct_base_ids(tagp) }) });
                let (cs, _cfx) = xct_rg_read_loop(c5, in_ids, None, None, true);
                let c6 = xct_rg_write_loop(c5, out_ids, None, cs, None);
                let open_only = (if al_truthy(&(dec_known)) { ((xct_ko(isdec) == 1) || (xct_ko(isdec) == 2)) } else { None });
                let c7 = (if al_truthy(&(open_only)) { c6 } else { xct_rg_write_loop(c6, tag_ids, None, cs, None) });
                let fn_ = c.get("fn");
                let pub_open = if al_truthy(&(open_only)) {
                    al_or(
                        xct_declass_p(c, fn_),
                        || (if al_truthy(&(c.get("rt-mode"))) { xct_zc_hw_open_owner_p(fn_) } else { None })
                    )
                } else {
                    None
                };
                let ret = (if (al_truthy(&(dec_known)) && (xct_ko(isdec) == 0)) { xct_const(1) } else { (if al_truthy(&(pub_open)) { xct_mk(None, 65534, 0, true, true, None, None) } else { xct_mk(true, 65534, 0, true, true, None, None) }) });
                (c7, ret)
            }
        }
    }
}

/// Exact CT summary for `--ct-leaf`-audited void leaf `rt_sha256_blocks_shani(st, blk, nblks)` (`--ct-rt` only):
/// requires all 3 args public, `st` attributed and `alloca`-bounded; joins `st` + `blk` taints into `st`.
/// Returns `(xct-sec)` because the void leaf leaves `rax`/`x0` unmodified (preventing laundering and branch pruning).
pub fn xct_rt_zc_shani(c: XaiCfgMap, name: String, args: Vec<Val>, where_: String) -> Val {
    let st = xct_arg(args, 0);
    let blk = xct_arg(args, 1);
    let nblks = xct_arg(args, 2);
    let c1 = xct_need_pub(
        xct_need_pub(
            xct_need_pub(c, st, concat("state pointer passed to ", name), where_),
            blk,
            concat("block pointer passed to ", name),
            where_
        ),
        nblks,
        concat("block count passed to ", name),
        where_
    );
    let st_ok = xct_zc_span_bound_p(st, 32);
    let zero_b = (if al_truthy(&(xct_known_p(nblks))) { (xct_ko(nblks) == 0) } else { None });
    let nb_ub = xct_zc_len_ub(nblks, 16777216);
    let blk_n = (if nb_ub.is_none() { None } else { al_wrap((nb_ub * 64)) });
    let blk_ok = (if al_truthy(&(zero_b)) { zero_b } else { xct_zc_span_bound_p(blk, blk_n) });
    let st_ae = (if al_truthy(&(st_ok)) { xct_zc_buf_alloca_err(c1, st, 32, "state", name) } else { None });
    let blk_ae = (if al_truthy(&(zero_b)) { None } else { xct_zc_buf_alloca_err(c1, blk, blk_n, "block", name) });
    let c2a = if al_truthy(&(st_ok)) {
        c1
    } else {
        xct_viol(c1, concat(where_, ": unattributed state pointer passed to ", name, " (fail closed)"))
    };
    let c2b = if al_truthy(&(blk_ok)) {
        c2a
    } else {
        xct_viol(c2a, concat(where_, ": unattributed block pointer passed to ", name, " (fail closed)"))
    };
    let c2 = (if (!st_ae.is_none()) { xct_viol(c2b, concat(where_, ": ", st_ae)) } else { (if (!blk_ae.is_none()) { xct_viol(c2b, concat(where_, ": ", blk_ae)) } else { c2b }) });
    let rids0 = if al_truthy(&(zero_b)) {
        xct_base_ids(st)
    } else {
        append(xct_base_ids(st), xct_base_ids(blk))
    };
    let rids = if (al_truthy(&(st_ok)) && al_truthy(&(blk_ok)) && st_ae.is_none() && blk_ae.is_none()) {
        rids0
    } else {
        cons("unk", xcb_alloca_all_ids(c2, rids0))
    };
    let wids = if (al_truthy(&(st_ok)) && st_ae.is_none()) {
        xct_base_ids(st)
    } else {
        cons("unk", xcb_alloca_all_ids(c2, xct_base_ids(st)))
    };
    let (cs, _cfx) = xct_rg_read_loop(c2, rids, None, None, true);
    (xct_rg_write_loop(c2, wids, None, cs, None), xct_sec())
}

/// True when every region targeted by `rawbuf` pointer `v` has proven public header metadata (`ms == nil`).
// local
fn xct_zc_rawbuf_hdr_pub_p(c: XaiCfgMap, v: Val) -> bool {
    if al_truthy(&(xct_zc_rawbuf_ptr_p(c, v))) {
        xav_list_all_p(
            (|id: String| -> bool {
                (al_at(xct_rg_get(c, id), 0)).is_none()
            }),
            map_keys(xct_rs(v))
        )
    } else {
        None
    }
}

/// True when `name` is one of the 4 audited context-init FFI wrappers that write public header metadata [0..24)
/// and secret key material [32..) into validated `0P@<sz>` arg #0.
// local
fn xct_zc_ffi_ctx_init_p(name: String) -> bool {
    (
        (name == "rt_ffi_zc_aes128_ecb_ctx_init") ||
        (
            (name == "rt_ffi_zc_aes256_ecb_ctx_init") ||
            ((name == "rt_ffi_zc_aes128_gcm_ctx_init") || (name == "rt_ffi_zc_aes256_gcm_ctx_init"))
        )
    )
}

/// Single `"rawbuf"` region id of arg #0 whose public header bit `ms == nil` survives `rt_ffi_zc_*` `name`, or nil.
/// Sound against cross-parameter aliasing (`a = b + 32`): ONLY arg #0 itself is preserved, and ONLY when either
/// (a) `name` is an audited `*_ctx_init` with `disj` (writes public header `[0..24)` directly into validated `0P@<sz>` arg #0),
/// or (b) `name` is a read-only context consumer whose runtime kernel enforces `overlaps(out, ctx) == 0` and no declared
/// output targets arg #0's region; every other `"rawbuf"` region fails closed (`ms = t`).
// local
fn xct_zc_ffi_keep_ctx_id(c: XaiCfgMap, name: String, args: Vec<Val>, disj: bool) -> Option<String> {
    if ((!pairp(args)) ||
        (!((al_truthy(&(disj)) && al_truthy(&(xct_zc_ffi_ctx_init_p(name)))) ||
            al_truthy(&(xct_zc_ffi_ctx_read_p(name)))))) {
        None
    } else {
        let a0 = xct_arg(args, 0);
        if (!(al_truthy(&(xct_zc_rawbuf_hdr_pub_p(c, a0))))) {
            None
        } else {
            let ks = map_keys(xct_rs(a0));
            if (!(pairp(ks) && tail(ks).is_none())) {
                None
            } else {
                let cid = head(ks);
                if al_truthy(&(xct_zc_ffi_ctx_init_p(name))) {
                    cid
                } else {
                    let n = xav_list_len(args);
                    if al_truthy(&(xav_list_any_p(
                        (|idx: i64| -> bool {
                            if (idx < n) {
                                {
                                    let ors = xct_rs(xct_arg(args, idx));
                                    ((!ors.is_none()) && ors.contains_key(cid))
                                }
                            } else {
                                None
                            }
                        }),
                        xcb_zc_ffi_out_idxs(name)
                    ))) {
                        None
                    } else {
                        cid
                    }
                }
            }
        }
    }
}

/// Record a raw-pointer secret write from `rt_ffi_zc_*`: kills `fld`, taints all regions in `store`, and ALWAYS
/// invalidates unrecorded mutable globals (`"unkglb"`, `"unkdhdr"`); spares `"tcb"`/`"unkst"` only when `disj` holds,
/// and preserves public header bit `ms == nil` (still tainting `cs = t`) ONLY for `keep-ctx` (arg #0 itself).
// local
fn xct_zc_ffi_taint_mem(c: XaiCfgMap, disj: bool, keep_ctx: Option<String>) -> XaiCfgMap {
    let c1 = xav_list_fold(
        (|acc: XaiCfgMap, id: String| -> XaiCfgMap {
            xct_fld_kill(acc, id)
        }),
        c,
        map_keys(c.get("fld"))
    );
    let c2 = xav_list_fold(
        (|acc: XaiCfgMap, id: String| -> XaiCfgMap {
            let r = xct_rg_get(acc, id);
            let raw_p = (al_at(r, 3) == "rawbuf");
            if (al_truthy(&(disj)) && (id == "tcb")) {
                acc
            } else if (stringp(keep_ctx) && (id == keep_ctx) && al_truthy(&(raw_p)) && (al_at(r, 0)).is_none()) {
                xct_rg_put(xct_mark_dhdr(acc, id), id, None, true, None, "rawbuf")
            } else {
                xct_rg_put(
                    xct_mark_dhdr(acc, id),
                    id,
                    true,
                    true,
                    None,
                    (if al_truthy(&(raw_p)) { "rawbuf" } else { "obj" })
                )
            }
        }),
        c1,
        map_keys(c1.get("store"))
    );
    let c2a = if al_truthy(&(c2.get("unkdhdr"))) {
        c2
    } else {
        map_put(map_put(c2, "unkdhdr", true), "sver", al_wrap((al_map_get_or(c2, "sver", 0) + 1)))
    };
    let c2b = if al_truthy(&(c2a.get("unkglb"))) {
        c2a
    } else {
        map_put(map_put(c2a, "unkglb", true), "sver", al_wrap((al_map_get_or(c2a, "sver", 0) + 1)))
    };
    if al_truthy(&(disj)) {
        c2b
    } else {
        let c3 = xct_rg_put(c2b, "tcb", true, true, None, "obj");
        if al_truthy(&(c3.get("unkst"))) {
            c3
        } else {
            map_put(map_put(c3, "unkst", true), "sver", al_wrap((al_map_get_or(c3, "sver", 0) + 1)))
        }
    }
}

/// True when `v` is a proven base pointer to an Alien string (`po == 2`, attributed non-stack, non-`l.alloca`,
/// and every target region has proven `"str"` layout).
// local
fn xct_cc_str_base_p(c: XaiCfgMap, v: Val) -> bool {
    let alsz = c.get("alsz");
    if al_truthy(&(xct_zc_attr_ptr_p(v))) {
        if (xct_po(v) == 2) {
            xav_list_all_p(
                (|id: String| -> bool {
                    ((alsz.is_none() || (!alsz.contains_key(id))) && (al_at(xct_rg_get(c, id), 3) == "str"))
                }),
                map_keys(xct_rs(v))
            )
        } else {
            None
        }
    } else {
        None
    }
}

/// Validate one string arg of `rt_b_bytes_chacha20_*`: secret-reaching regions require proven `"str"` layout and
/// `po == 2`; the public fallback requires surviving unmodified param/literal provenance (`"val0"`) or exact `po == 2`
/// over string/literal regions (`"str"` / `"g:xstr_*"`), rejecting bit-mangled, offset, or unattributed pointers.
// local
fn xct_cc_str_arg(c: XaiCfgMap, v: Val, role: String, name: String, where_: String) -> Val {
    let c1 = xct_need_pub(c, v, concat(role, " pointer passed to ", name), where_);
    let alsz = c1.get("alsz");
    let attr_ok = if al_truthy(&(xct_zc_attr_ptr_p(v))) {
        if alsz.is_none() {
            true
        } else {
            xav_list_all_p(
                (|id: String| -> bool {
                    (!alsz.contains_key(id))
                }),
                map_keys(xct_rs(v))
            )
        }
    } else {
        None
    };
    let pub_prov_ok = if al_truthy(&(attr_ok)) {
        if (xct_zct(v) == "val0") {
            true
        } else {
            if (xct_po(v) == 2) {
                xav_list_all_p(
                    (|id: String| -> bool {
                        if (al_at(xct_rg_get(c1, id), 3) == "str") {
                            true
                        } else {
                            xav_str_starts_with_p(id, "g:xstr_")
                        }
                    }),
                    map_keys(xct_rs(v))
                )
            } else {
                None
            }
        }
    } else {
        None
    };
    if (!al_truthy(&(attr_ok))) {
        (xct_viol(
            c1,
            concat(where_, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)")
        ), true)
    } else if al_truthy(&(xct_cc_str_base_p(c1, v))) {
        let ids = xct_base_ids(v);
        let (ms, _mfx) = xct_rg_read_meta(c1, ids);
        let (cs, _cfx) = xct_rg_read_loop(c1, ids, 16, None, true);
        (if al_truthy(&(ms)) {
            xct_viol(c1, concat(where_, ": secret string length passed to ", name))
        } else {
            c1
        }, cs)
    } else if (!al_truthy(&(pub_prov_ok))) {
        (xct_viol(
            c1,
            concat(where_, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)")
        ), true)
    } else {
        let (any_s, _afx) = xct_rg_read_loop(c1, xct_base_ids(v), None, None, true);
        if al_truthy(&(any_s)) {
            (xct_viol(
                c1,
                concat(where_, ": unattributed or non-base ", role, " string pointer passed to ", name, " (fail closed)")
            ), true)
        } else {
            (c1, None)
        }
    }
}

/// CT summary for `bytes-chacha20-block(key, counter, nonce)` and `bytes-chacha20-xor(key, counter, nonce, data)`:
/// requires public proven string bases (`po == 2`), public lengths and counter; joins content taints into fresh `str`.
pub fn xct_rt_cc_stream(c: XaiCfgMap, xor_p: bool, name: String, args: Vec<Val>, site: String, where_: String) -> Val {
    let a0 = xct_arg(args, 0);
    let a1 = xct_arg(args, 1);
    let a2 = xct_arg(args, 2);
    let a3 = (if al_truthy(&(xor_p)) { xct_arg(args, 3) } else { None });
    let c1 = xct_need_pub(c, a1, concat("counter passed to ", name), where_);
    let ln = (if al_truthy(&(xor_p)) { xct_ln(a3) } else { map_put(HashMap::new(), 64, true) });
    let (c2, s0) = xct_cc_str_arg(c1, a0, "key", name, where_);
    let (c3, s2) = xct_cc_str_arg(c2, a2, "nonce", name, where_);
    let (c4, s3) = (if al_truthy(&(xor_p)) { xct_cc_str_arg(c3, a3, "data", name, where_) } else { (c3, None) });
    (xct_rg_put(
        c4,
        site,
        None,
        (if al_truthy(&(s0)) { s0 } else { (if al_truthy(&(s2)) { s2 } else { s3 }) }),
        None,
        "str"
    ), xct_with_ln(xct_ptr_av(site, "str"), ln))
}

/// Exact `--ct-rt` CT summary for `rt_aead_chacha20_{block,xor}_hw(ctx)` (40B/56B): verifies public attributed `ctx`,
/// `outp`, `kp`, `np`, `inp`, `l.alloca` span bounds (`ilen` upper bound for XOR), secret `block_hw` `ctr`, and ret 1.
pub fn xct_rt_zc_cc_hw(c: XaiCfgMap, xor_p: bool, name: String, args: Vec<Val>, where_: String) -> Val {
    let ctx = xct_arg(args, 0);
    let c1 = xct_need_pub(c, ctx, concat("ctx pointer passed to ", name), where_);
    let ctx_ok = (if (xct_po(ctx) == 0) { xct_zc_attr_ptr_p(ctx) } else { None });
    let ctx_sz = (if al_truthy(&(xor_p)) { 56 } else { 40 });
    let ctx_ae = (if al_truthy(&(ctx_ok)) { xct_zc_buf_alloca_err(c1, ctx, ctx_sz, "ctx", name) } else { None });
    let c2 = (if (!al_truthy(&(ctx_ok))) { xct_viol(c1, concat(where_, ": unattributed or misaligned ctx passed to ", name, " (fail closed)")) } else { (if (!ctx_ae.is_none()) { xct_viol(c1, concat(where_, ": ", ctx_ae)) } else { c1 }) });
    let pub_offs = (if al_truthy(&(xor_p)) { vec![0, 8, 16, 24, 32, 40, 48] } else { vec![0, 8, 24, 32] });
    if ((!al_truthy(&(ctx_ok))) || (!ctx_ae.is_none())) {
        (c2, xct_sec())
    } else {
        let (c3, wm, ok) = xct_zc_ctx_check(c2, xct_base_ids(ctx), pub_offs, name, where_, HashMap::new(), true);
        let ctrv = (if al_truthy(&(xor_p)) { wm.get(16) } else { xct_fld_load(c3, xct_base_ids(ctx), 16, 8) });
        let ctr_miss = ctrv.is_none();
        let c3b = if al_truthy(&(ctr_miss)) {
            xct_viol(
                c3,
                concat(where_, ": unverified or missing ctx[16] word passed to ", name, " (fail closed)")
            )
        } else {
            c3
        };
        if ((!al_truthy(&(ok))) || al_truthy(&(ctr_miss))) {
            (c3b, xct_sec())
        } else {
            let kp = wm.get(0);
            let np = wm.get(8);
            let outp = wm.get((if al_truthy(&(xor_p)) { 40 } else { 24 }));
            let ilen = (if al_truthy(&(xor_p)) { wm.get(32) } else { xct_const(64) });
            let inp = (if al_truthy(&(xor_p)) { wm.get(24) } else { None });
            let zero_in = if al_truthy(&(xor_p)) {
                (if al_truthy(&(xct_known_p(ilen))) { (xct_ko(ilen) == 0) } else { None })
            } else {
                None
            };
            let in_n = xct_zc_len_ub(ilen, 1073741824);
            let dst_ok = xct_zc_span_bound_p(outp, in_n);
            let src_ok = if al_truthy(&(xct_zc_span_bound_p(kp, 32))) {
                if al_truthy(&(xct_zc_span_bound_p(np, 12))) {
                    if (!al_truthy(&(xor_p))) {
                        true
                    } else {
                        (if al_truthy(&(zero_in)) { zero_in } else { xct_zc_span_bound_p(inp, in_n) })
                    }
                } else {
                    None
                }
            } else {
                None
            };
            let dst_ae = xct_zc_buf_alloca_err(c3b, outp, in_n, "out", name);
            let src_ae = al_or(
                xct_zc_buf_alloca_err(c3b, kp, 32, "key", name),
                || al_or(
                    xct_zc_buf_alloca_err(c3b, np, 12, "nonce", name),
                    || if (al_truthy(&(xor_p)) && (!al_truthy(&(zero_in)))) {
                        xct_zc_buf_alloca_err(c3b, inp, in_n, "in", name)
                    } else {
                        None
                    }
                )
            );
            let buf_ae = (if al_truthy(&(dst_ae)) { dst_ae } else { src_ae });
            let c4a = if al_truthy(&(dst_ok)) {
                c3b
            } else {
                xct_viol(
                    c3b,
                    concat(where_, ": unattributed out pointer in ctx passed to ", name, " (fail closed)")
                )
            };
            let c4b = if al_truthy(&(src_ok)) {
                c4a
            } else {
                xct_viol(
                    c4a,
                    concat(where_, ": unattributed source pointer in ctx passed to ", name, " (fail closed)")
                )
            };
            let c4 = (if buf_ae.is_none() { c4b } else { xct_viol(c4b, concat(where_, ": ", buf_ae)) });
            let in_ids0 = append(
                xct_base_ids(kp),
                if (al_truthy(&(xor_p)) && (!al_truthy(&(zero_in)))) {
                    append(xct_base_ids(np), xct_base_ids(inp))
                } else {
                    xct_base_ids(np)
                }
            );
            let in_ids = if (al_truthy(&(src_ok)) && src_ae.is_none()) {
                in_ids0
            } else {
                cons("unk", xcb_alloca_all_ids(c4, in_ids0))
            };
            let out_ids = (if (!al_truthy(&(dst_ok))) { cons("unk", xcb_alloca_all_ids(c4, xct_base_ids(outp))) } else { (if (!dst_ae.is_none()) { xcb_alloca_all_ids(c4, xct_base_ids(outp)) } else { xct_base_ids(outp) }) });
            let (cs, _cfx) = xct_rg_read_loop(c4, in_ids, None, None, true);
            let ts = (if al_truthy(&(cs)) { cs } else { xct_s(ctrv) });
            (xct_rg_write_loop(c4, out_ids, None, ts, None), xct_const(1))
        }
    }
}

/// Exact argument count of any `rt_ffi_zc_*` boxed `!ffi` wrapper (1..12).
// local
fn xct_zc_ffi_arity(name: String) -> i64 {
    if al_truthy(&(xav_str_ends_with_p(name, "_wipe"))) {
        1
    } else if al_truthy(&(xav_str_ends_with_p(name, "_init"))) {
        3
    } else if (name == "rt_ffi_zc_sha256") {
        4
    } else if (name == "rt_ffi_zc_chacha20_hp_mask") {
        6
    } else if (name == "rt_ffi_zc_chacha20_block") {
        7
    } else if (name == "rt_ffi_zc_chacha20_xor") {
        9
    } else if (al_truthy(&(xav_str_ends_with_p(name, "_ctx_encrypt_block"))) ||
        al_truthy(&(xav_str_ends_with_p(name, "_ctx_hp_mask")))) {
        5
    } else if ((name == "rt_ffi_zc_hmac_sha256") ||
        (name == "rt_ffi_zc_hmac_sha256_trunc") ||
        (name == "rt_ffi_zc_aes128_ecb_block") ||
        (name == "rt_ffi_zc_aes256_ecb_block") ||
        (name == "rt_ffi_zc_hkdf_sha256_extract") ||
        (name == "rt_ffi_zc_hkdf_sha256_expand")) {
        6
    } else if (name == "rt_ffi_zc_hkdf_sha256_expand_label") {
        8
    } else if ((name == "rt_ffi_zc_aes128_gcm_ctx_seal") ||
        (name == "rt_ffi_zc_aes128_gcm_ctx_open") ||
        (name == "rt_ffi_zc_aes128_gcm_ctx_open_noclobb") ||
        (name == "rt_ffi_zc_aes256_gcm_ctx_seal") ||
        (name == "rt_ffi_zc_aes256_gcm_ctx_open") ||
        (name == "rt_ffi_zc_aes256_gcm_ctx_open_noclobb")) {
        11
    } else {
        12
    }
}

/// True when `kind` is one of the ZC/HW/HKDF/SecretSlot-ECB runtime helper kinds dispatched by `xct-rt-apply-zc`.
pub fn xct_rt_zc_kind_p(kind: String) -> bool {
    (
        (kind == "hw-probe") ||
        (
            (kind == "zc-ecb-hw") ||
            (
                (kind == "zc-gcm-hw") ||
                (
                    (kind == "zc-cc-hw") ||
                    (
                        (kind == "zc-cc-blk-hw") ||
                        (
                            (kind == "zc-cc-xor-hw") ||
                            (
                                (kind == "zc-shani") ||
                                (
                                    (kind == "zc-ffi") ||
                                    (
                                        (kind == "hkdf") ||
                                        (
                                            (kind == "wl-crypto") ||
                                            ((kind == "sslot-ecb") || ((kind == "sslot-ecb-word") || (kind == "sslot-ecb-into")))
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

/// Dispatch ZC/HW/HKDF/SecretSlot-ECB/wireless-crypto runtime helper kinds from `xct-rt-apply`: `(values c result handled-p)`.
pub fn xct_rt_apply_zc(c: XaiCfgMap, kind: String, name: String, args: Vec<Val>, site: String, where_: String) -> Val {
    if (kind == "hw-probe") {
        if (!al_truthy(&(c.get("rt-mode")))) {
            (xct_viol(
                c,
                concat(where_, ": privileged HW probe ", name, " forbidden outside --ct-rt (fail closed)")
            ), xct_top(), None)
        } else {
            (xct_need_pub(c, xct_arg(args, 0), concat("argument passed to ", name), where_), xct_pub(), true)
        }
    } else if (kind == "zc-ecb-hw") {
        if (!al_truthy(&(c.get("rt-mode")))) {
            (xct_viol(
                c,
                concat(where_, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        } else {
            let (c2, r) = xct_rt_zc_ecb_hw(c, name, args, where_);
            (c2, r, true)
        }
    } else if ((kind == "zc-gcm-hw") || (kind == "zc-cc-hw")) {
        if (!al_truthy(&(c.get("rt-mode")))) {
            (xct_viol(
                c,
                concat(where_, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        } else {
            let (c2, r) = xct_rt_zc_aead_hw(c, (kind == "zc-gcm-hw"), name, args, where_);
            (c2, r, true)
        }
    } else if ((kind == "zc-cc-blk-hw") || (kind == "zc-cc-xor-hw")) {
        if (!al_truthy(&(c.get("rt-mode")))) {
            (xct_viol(
                c,
                concat(where_, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        } else {
            let (c2, r) = xct_rt_zc_cc_hw(c, (kind == "zc-cc-xor-hw"), name, args, where_);
            (c2, r, true)
        }
    } else if (kind == "zc-shani") {
        if (!al_truthy(&(c.get("rt-mode")))) {
            (xct_viol(
                c,
                concat(where_, ": privileged HW crypto leaf ", name, " forbidden outside --ct-rt (fail closed)")
            ), xct_sec(), None)
        } else {
            let (c2, r) = xct_rt_zc_shani(c, name, args, where_);
            (c2, r, true)
        }
    } else if (kind == "zc-ffi") {
        let (c2, r) = xct_rt_zc_ffi(c, name, args, where_);
        (c2, r, true)
    } else if (kind == "hkdf") {
        let (c2, r) = xct_rt_hkdf(c, name, args, site, where_);
        (c2, r, true)
    } else if (kind == "wl-crypto") {
        let (c2, r) = xct_rt_wl_crypto(c, name, args, site, where_);
        (c2, r, true)
    } else if (kind == "sslot-ecb") {
        let (c2, r) = xct_rt_sslot_ecb(c, name, args, site, where_);
        (c2, r, true)
    } else if (kind == "sslot-ecb-word") {
        let (c2, r) = xct_rt_sslot_ecb_word(c, name, args, where_);
        (c2, r, true)
    } else {
        let (c2, r) = xct_rt_sslot_ecb_into(c, name, args, site, where_);
        (c2, r, true)
    }
}

/// Validate exact AIR-L operand count before Level A dispatches native HKDF, wireless crypto, SecretSlot-ECB, or `rt_ffi_zc_*`.
pub fn xct_rt_air_arity_err(name: String, got: i64) -> Option<String> {
    let want = (if (name == "rt_b_bytes_hmac_sha384_init") { 1 } else { (if (name == "rt_b_bytes_hmac_sha384_mac") { 2 } else { (if ((name == "rt_b_bytes_aes128_ccm_star_seal") || (name == "rt_b_bytes_aes128_ccm_star_open")) { 5 } else { (if (name == "rt_b_bytes_hkdf_sha256_expand") { 3 } else { (if (name == "rt_b_bytes_hkdf_sha256_expand_label") { 4 } else { (if ((name == "rt_b_secret_slot_aes128_ecb") || (name == "rt_b_secret_slot_aes256_ecb")) { 2 } else { (if ((name == "rt_b_secret_slot_aes128_ecb_into") ||
        (name == "rt_fbip_secret_slot_aes128_ecb_into") ||
        (name == "rt_b_secret_slot_aes256_ecb_into") ||
        (name == "rt_fbip_secret_slot_aes256_ecb_into")) { 4 } else { (if (name == "rt_b_secret_slot_aes128_hp_mask5") { 3 } else { (if al_truthy(&(xav_rt_ffi_zc_public_p(name))) { xct_zc_ffi_arity(name) } else { -1 }) }) }) }) }) }) }) }) });
    if ((want >= 0) && (!(got == want))) {
        concat("arity mismatch for ", name, " (expected ", want.to_string(), ", got ", got.to_string(), ", fail closed)")
    } else {
        None
    }
}

/// CT summary for pure native `bytes-hmac-sha384-{init,mac}` (1/2 args) & `bytes-aes128-ccm-star-{seal,open}` (5 args).
/// Requires all string pointers, string lengths, and tag-len public; joins content taints into the fresh output string.
pub fn xct_rt_wl_crypto(c: XaiCfgMap, name: String, args: Vec<Val>, site: String, where_: String) -> Val {
    if (name == "rt_b_bytes_hmac_sha384_init") {
        let a0 = xct_arg(args, 0);
        let c1 = xct_need_pub(c, a0, concat("key pointer passed to ", name), where_);
        let (ms, _mfx) = xct_rg_read_meta(c1, xct_base_ids(a0));
        let (cs, _cfx) = xct_rg_read_loop(c1, xct_base_ids(a0), 16, None, true);
        (xct_rg_put(
            if al_truthy(&(ms)) {
                xct_viol(c1, concat(where_, ": secret key length passed to ", name))
            } else {
                c1
            },
            site,
            None,
            cs,
            None,
            "str"
        ), xct_with_ln(xct_ptr_av(site, "str"), map_put(HashMap::new(), 128, true)))
    } else if (name == "rt_b_bytes_hmac_sha384_mac") {
        let a0 = xct_arg(args, 0);
        let a1 = xct_arg(args, 1);
        let c1 = xct_need_pub(
            xct_need_pub(c, a0, concat("midstate pointer passed to ", name), where_),
            a1,
            concat("message pointer passed to ", name),
            where_
        );
        let (ms0, _mf0) = xct_rg_read_meta(c1, xct_base_ids(a0));
        let (ms1, _mf1) = xct_rg_read_meta(c1, xct_base_ids(a1));
        let (cs0, _cf0) = xct_rg_read_loop(c1, xct_base_ids(a0), 16, None, true);
        let (cs1, _cf1) = xct_rg_read_loop(c1, xct_base_ids(a1), 16, None, true);
        let c2 = if al_truthy(&(ms0)) {
            xct_viol(c1, concat(where_, ": secret midstate length passed to ", name))
        } else {
            c1
        };
        let c3 = if al_truthy(&(ms1)) {
            xct_viol(c2, concat(where_, ": secret message length passed to ", name))
        } else {
            c2
        };
        (xct_rg_put(c3, site, None, (if al_truthy(&(cs0)) { cs0 } else { cs1 }), None, "str"), xct_with_ln(xct_ptr_av(site, "str"), map_put(HashMap::new(), 48, true)))
    } else {
        let opn = (name == "rt_b_bytes_aes128_ccm_star_open");
        let a0 = xct_arg(args, 0);
        let a1 = xct_arg(args, 1);
        let a2 = xct_arg(args, 2);
        let a3 = xct_arg(args, 3);
        let a4 = xct_arg(args, 4);
        let c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(
                    xct_need_pub(
                        xct_need_pub(c, a0, concat("key pointer passed to ", name), where_),
                        a1,
                        concat("nonce pointer passed to ", name),
                        where_
                    ),
                    a2,
                    concat("aad pointer passed to ", name),
                    where_
                ),
                a3,
                concat((if al_truthy(&(opn)) { "ciphertext" } else { "plaintext" }), " pointer passed to ", name),
                where_
            ),
            a4,
            concat("tag-len passed to ", name),
            where_
        );
        let i0 = xct_base_ids(a0);
        let i1 = xct_base_ids(a1);
        let i2 = xct_base_ids(a2);
        let i3 = xct_base_ids(a3);
        let tknown = if al_truthy(&(xct_known_p(a4))) {
            (((xct_ko(a4) & 7) == 0) && (((xct_ko(a4) >> 3) >= 0) && ((xct_ko(a4) >> 3) <= 16)))
        } else {
            None
        };
        let tv = (if al_truthy(&(tknown)) { (xct_ko(a4) >> 3) } else { 0 });
        let ln = if ((!al_truthy(&(opn))) && al_truthy(&(tknown)) && (!xct_ln(a3).is_none())) {
            al_map_fold((|m, n: i64, _v| {
                map_put(m, al_wrap((n + tv)), true)
            }), HashMap::new(), xct_ln(a3))
        } else {
            None
        };
        let (ms0, _mf0) = xct_rg_read_meta(c1, i0);
        let (ms1, _mf1) = xct_rg_read_meta(c1, i1);
        let (ms2, _mf2) = xct_rg_read_meta(c1, i2);
        let (ms3, _mf3) = xct_rg_read_meta(c1, i3);
        let (cs0, _cf0) = xct_rg_read_loop(c1, i0, 16, None, true);
        let (cs1, _cf1) = xct_rg_read_loop(c1, i1, 16, None, true);
        let (cs2, _cf2) = xct_rg_read_loop(c1, i2, 16, None, true);
        let (cs3, _cf3) = xct_rg_read_loop(c1, i3, 16, None, true);
        let ms = if al_truthy(&(ms0)) {
            ms0
        } else {
            (if al_truthy(&(ms1)) { ms1 } else { (if al_truthy(&(ms2)) { ms2 } else { ms3 }) })
        };
        let cs = if al_truthy(&(cs0)) {
            cs0
        } else {
            (if al_truthy(&(cs1)) { cs1 } else { (if al_truthy(&(cs2)) { cs2 } else { cs3 }) })
        };
        let c2 = xct_rg_put(
            if al_truthy(&(ms)) {
                xct_viol(c1, concat(where_, ": secret string length passed to ", name))
            } else {
                c1
            },
            site,
            None,
            cs,
            None,
            "str"
        );
        let ret = (if (!al_truthy(&(opn))) { xct_with_ln(xct_ptr_av(site, "str"), ln) } else { (if (al_truthy(&(tknown)) && (tv == 0)) { xct_with_ln(xct_ptr_av(site, "str"), xct_ln(a3)) } else { xct_join(xct_ptr_av(site, "str"), map_put(xct_const(7), 0, cs)) }) });
        (c2, ret)
    }
}

/// Exact CT summary for all 38 boxed `!ffi` zero-copy crypto builtins (`rt_ffi_zc_*`): requires all boxed arguments
/// public, public context headers on context-consuming calls, and taints memory (`"tcb"` spared only when disjoint).
pub fn xct_rt_zc_ffi(c: XaiCfgMap, name: String, args: Vec<Val>, where_: String) -> Val {
    let n = xct_zc_ffi_arity(name);
    let enough_p = (xav_list_len(args) >= n);
    let c1 = if (!al_truthy(&(enough_p))) {
        xct_viol(c, concat(where_, ": missing arguments to ", name, " (fail closed)"))
    } else {
        xct_rt_zc_ffi_chk(c, args, 0, n, name, where_)
    };
    let has_tc = xcb_zc_ffi_out_has_tc_p(name, args);
    let disj = if al_truthy(&(enough_p)) {
        (if (!al_truthy(&(has_tc))) { xcb_zc_ffi_disjoint_p(c1, name, args) } else { None })
    } else {
        None
    };
    let keep_ctx = (if al_truthy(&(enough_p)) { xct_zc_ffi_keep_ctx_id(c1, name, args, disj) } else { None });
    let c2 = xct_zc_ffi_taint_mem(c1, disj, keep_ctx);
    let open_p = al_or(xav_str_ends_with_p(name, "_open"), || xav_str_ends_with_p(name, "_open_noclobb"));
    let sec_ret = (if al_truthy(&(open_p)) { (!(al_truthy(&(xct_declass_p(c, c.get("fn")))))) } else { None });
    (c2, xct_fixnum_av(sec_ret))
}

/// CT summary for pure native `bytes-hkdf-sha256-expand` (3 args) & `bytes-hkdf-sha256-expand-label` (4 args).
pub fn xct_rt_hkdf(c: XaiCfgMap, name: String, args: Vec<Val>, site: String, where_: String) -> Val {
    let lbl_p = (name == "rt_b_bytes_hkdf_sha256_expand_label");
    let want = (if al_truthy(&(lbl_p)) { 4 } else { 3 });
    if (xav_list_len(args) < want) {
        (xct_viol(c, concat(where_, ": missing arguments to ", name, " (fail closed)")), xct_top())
    } else {
        let a0 = xct_arg(args, 0);
        let a1 = xct_arg(args, 1);
        let a2 = xct_arg(args, 2);
        let a3 = (if al_truthy(&(lbl_p)) { xct_arg(args, 3) } else { None });
        let c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(c, a0, concat("secret pointer passed to ", name), where_),
                a1,
                concat("info/label pointer passed to ", name),
                where_
            ),
            a2,
            concat((if al_truthy(&(lbl_p)) { "context pointer" } else { "output length" }), " passed to ", name),
            where_
        );
        let c2 = if al_truthy(&(lbl_p)) {
            xct_need_pub(c1, a3, concat("output length passed to ", name), where_)
        } else {
            c1
        };
        let ids0 = append(xct_base_ids(a0), xct_base_ids(a1));
        let ids = (if al_truthy(&(lbl_p)) { append(ids0, xct_base_ids(a2)) } else { ids0 });
        let ol = (if al_truthy(&(lbl_p)) { a3 } else { a2 });
        let ln = if (al_truthy(&(xct_known_p(ol))) &&
                ((xct_ko(ol) & 7) == 0) &&
                ((xct_ko(ol) >> 3) >= 0) &&
                ((xct_ko(ol) >> 3) <= 8160)) {
            map_put(HashMap::new(), (xct_ko(ol) >> 3), true)
        } else {
            None
        };
        let (ms, _mfx) = xct_rg_read_meta(c2, ids);
        let (cs, _cfx) = xct_rg_read_loop(c2, ids, 16, None, true);
        (xct_rg_put(
            if al_truthy(&(ms)) {
                xct_viol(c2, concat(where_, ": secret string length passed to ", name))
            } else {
                c2
            },
            site,
            None,
            cs,
            None,
            "str"
        ), xct_with_ln(xct_ptr_av(site, "str"), ln))
    }
}

/// CT summary for `secret-slot-aes{128,256}-ecb` (2 args: handle, blk16 -> 16B secret str).
pub fn xct_rt_sslot_ecb(c: XaiCfgMap, name: String, args: Vec<Val>, site: String, where_: String) -> Val {
    if (xav_list_len(args) < 2) {
        (xct_viol(c, concat(where_, ": missing arguments to ", name, " (fail closed)")), xct_top())
    } else {
        let a0 = xct_arg(args, 0);
        let a1 = xct_arg(args, 1);
        let c1 = xct_need_pub(
            xct_need_pub(c, a0, concat("handle passed to ", name), where_),
            a1,
            concat("block pointer passed to ", name),
            where_
        );
        let (ms, _mfx) = xct_rg_read_meta(c1, xct_base_ids(a1));
        let c2 = if al_truthy(&(ms)) {
            xct_viol(c1, concat(where_, ": secret block length passed to ", name))
        } else {
            c1
        };
        (xct_rg_put(c2, site, None, true, None, "str"), xct_with_ln(xct_ptr_av(site, "str"), map_put(HashMap::new(), 16, true)))
    }
}

/// CT summary for `secret-slot-aes{128,256}-ecb-into` (4 args: dst, handle, src, out-len -> u8-vec).
/// Preserves the packed-vector `"i64vec"` layout (public length metadata, secret bytes) and destination aliases on FBIP.
pub fn xct_rt_sslot_ecb_into(c: XaiCfgMap, name: String, args: Vec<Val>, site: String, where_: String) -> Val {
    if (xav_list_len(args) < 4) {
        (xct_viol(c, concat(where_, ": missing arguments to ", name, " (fail closed)")), xct_top())
    } else {
        let a0 = xct_arg(args, 0);
        let a1 = xct_arg(args, 1);
        let a2 = xct_arg(args, 2);
        let a3 = xct_arg(args, 3);
        let c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(
                    xct_need_pub(c, a0, concat("dst pointer passed to ", name), where_),
                    a1,
                    concat("handle passed to ", name),
                    where_
                ),
                a2,
                concat("src pointer passed to ", name),
                where_
            ),
            a3,
            concat("out-len passed to ", name),
            where_
        );
        let dids = xct_base_ids(a0);
        let ids = append(dids, xct_base_ids(a2));
        let fb = xav_str_starts_with_p(name, "rt_fbip_");
        let c2 = if al_truthy(&(xct_rg_meta_sec_p(c1, ids, None))) {
            xct_viol(c1, concat(where_, ": secret length passed to ", name))
        } else {
            c1
        };
        let c3 = (if al_truthy(&(fb)) { xct_rg_write_loop(c2, dids, 16, true, None) } else { c2 });
        let c4 = xct_rg_put(c3, site, None, true, None, "i64vec");
        let rs = if al_truthy(&(fb)) {
            xct_rs_union(map_put(HashMap::new(), site, true), xct_mem_rs(a0))
        } else {
            map_put(HashMap::new(), site, true)
        };
        (c4, xct_with_ln(xct_with_rs(xct_ptr_av(site, "i64vec"), rs, None), xct_ln(a0)))
    }
}

/// CT summary for `secret-slot-aes128-hp-mask5` (3 args: handle, src, off -> guaranteed non-allocating 40-bit fixnum).
/// Fails closed on any other name (e.g. `rt_b_secret_slot_aes128_ecb_u64` which boxes BigInts on secret top 4 bits).
pub fn xct_rt_sslot_ecb_word(c: XaiCfgMap, name: String, args: Vec<Val>, where_: String) -> Val {
    if (!(name == "rt_b_secret_slot_aes128_hp_mask5")) {
        (xct_viol(
            c,
            concat(where_, ": ", name, " is not constant-time (secret-dependent boxing, fail closed)")
        ), xct_top())
    } else if (xav_list_len(args) < 3) {
        (xct_viol(c, concat(where_, ": missing arguments to ", name, " (fail closed)")), xct_top())
    } else {
        let a0 = xct_arg(args, 0);
        let a1 = xct_arg(args, 1);
        let a2 = xct_arg(args, 2);
        let c1 = xct_need_pub(
            xct_need_pub(
                xct_need_pub(c, a0, concat("handle passed to ", name), where_),
                a1,
                concat("src pointer passed to ", name),
                where_
            ),
            a2,
            concat("offset passed to ", name),
            where_
        );
        let c2 = if al_truthy(&(xct_rg_meta_sec_p(c1, xct_base_ids(a1), None))) {
            xct_viol(c1, concat(where_, ": secret length passed to ", name))
        } else {
            c1
        };
        (c2, xct_fixnum_av(true))
    }
}

/// True when `rt_ffi_zc_*` wrapper `name` reads and branches on context header words `[0..24]` of argument #0 (`ctx`).
// local
fn xct_zc_ffi_ctx_read_p(name: String) -> bool {
    al_or(
        xav_str_ends_with_p(name, "_ctx_encrypt_block"),
        || al_or(
            xav_str_ends_with_p(name, "_ctx_hp_mask"),
            || al_or(
                xav_str_ends_with_p(name, "_ctx_seal"),
                || al_or(xav_str_ends_with_p(name, "_ctx_open"), || xav_str_ends_with_p(name, "_ctx_open_noclobb"))
            )
        )
    )
}

/// True when argument index `i` of an `n`-arg `rt_ffi_zc_*` wrapper is a borrowed raw-buffer pointer position.
// local
fn xct_zc_ffi_ptr_pos_p(n: i64, i: i64) -> bool {
    if ((n == 7) || (n == 9)) {
        ((i == 0) || ((i >= 3) && ((i & 1) == 1)))
    } else if ((n & 1) == 1) {
        ((i == 0) || ((i & 1) == 1))
    } else {
        ((i & 1) == 0)
    }
}

/// Check that boxed arguments `i..n-1` of `rt_ffi_zc_*` are public values carrying no raw stack/TCB pointers,
/// no secret context header at arg #0 on context-consuming calls, and no secret heap targets outside rawbuf args.
// local
fn xct_rt_zc_ffi_chk(c: XaiCfgMap, args: Vec<Val>, i: i64, n: i64, name: String, where_: String) -> XaiCfgMap {
    if (i >= n) {
        c
    } else {
        let v = xct_arg(args, i);
        let c1 = xct_need_pub(c, v, concat("argument #", i.to_string(), " passed to ", name), where_);
        let ctx_rd = (if (i == 0) { xct_zc_ffi_ctx_read_p(name) } else { None });
        let c2 = (if (!xct_so(v).is_none()) { xct_viol(
            c1,
            concat(where_, ": raw stack pointer argument #", i.to_string(), " passed to ", name, " (fail closed)")
        ) } else { (if al_truthy(&(xca_tc_p(v))) { xct_viol(
            c1,
            concat(where_, ": TCB pointer argument #", i.to_string(), " passed to ", name, " (fail closed)")
        ) } else { (if (al_truthy(&(ctx_rd)) &&
            al_truthy(&(xct_reach_secret_p(c1, v))) &&
            (!(al_truthy(&(xct_zc_rawbuf_hdr_pub_p(c1, v)))))) { xct_viol(
            c1,
            concat(where_, ": secret context header argument #0 passed to ", name, " (fail closed)")
        ) } else { (if (al_truthy(&(xct_reach_secret_p(c1, v))) &&
            (!(al_truthy(&(xct_zc_ffi_ptr_pos_p(n, i))) && al_truthy(&(xct_zc_rawbuf_ptr_p(c1, v)))))) { xct_viol(
            c1,
            concat(where_, ": argument #", i.to_string(), " reaching secret heap data passed to ", name, " (fail closed)")
        ) } else { c1 }) }) }) });
        xct_rt_zc_ffi_chk(c2, args, al_wrap((i + 1)), n, name, where_)
    }
}

/// Number of extra arguments spilled to TCB `[512 + 8*k]` for a runtime helper on `arch` ("x64": >6, "a64": >8).
pub fn xcb_rt_extra_arg_n(name: String, arch: String) -> i64 {
    let kind = xct_rt_kind(name);
    let nreg = xcb_nreg(arch);
    if (kind == "sslot-quic-seal") {
        if (nreg < 8) {
            al_wrap((8 - nreg))
        } else {
            0
        }
    } else if ((kind == "argon2-fill") ||
        (kind == "sslot-seal-into") ||
        (kind == "sslot-open-into") ||
        (kind == "sslot-quic-open")) {
        if (nreg < 7) {
            al_wrap((7 - nreg))
        } else {
            0
        }
    } else if (kind == "zc-ffi") {
        let na = xct_zc_ffi_arity(name);
        if (na > nreg) {
            al_wrap((na - nreg))
        } else {
            0
        }
    } else {
        0
    }
}

/// Accumulate `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`) in reverse, then append onto `base`.
// local
fn xcb_rt_load_extra_rev(c: XaiCfgMap, st: Val, i: i64, k: i64, where_: String, rev: Vec<Val>) -> Val {
    if (i >= k) {
        (c, reverse(rev))
    } else {
        let (c1, v) = xcb_tc_path_load(c, st, al_wrap((512 + al_wrap((8 * i)))), where_);
        xcb_rt_load_extra_rev(c1, st, al_wrap((i + 1)), k, where_, cons(v, rev))
    }
}

/// Load `k` extra arguments from TCB `[512 + 8*i]` (`i = 0..k-1`), appending them onto `acc` in O(k): `(values c args)`.
pub fn xcb_rt_load_extra(c: XaiCfgMap, st: Val, i: i64, k: i64, where_: String, acc: Vec<Val>) -> Val {
    let (c1, ex) = xcb_rt_load_extra_rev(c, st, i, k, where_, None);
    (c1, xav_append_fast(acc, ex))
}

/// Scan AIR-L function form `f` for all `(l.alloca (i N))` sizes (16-byte aligned), in block/instruction order.
// local
fn xcb_scan_alloca_blks(bs: Val, acc: Val) -> Vec<Val> {
    if bs.is_none() {
        reverse(acc)
    } else {
        let b = head(bs);
        if (pairp(b) && (xav_air_id(head(b)) == "block") && (xav_list_len(b) >= 4)) {
            xcb_scan_alloca_blks(tail(bs), xcb_scan_alloca_insts(tail(tail(tail(b))), acc))
        } else {
            xcb_scan_alloca_blks(tail(bs), acc)
        }
    }
}

/// Scan one block's forms for `l.alloca (i N)` instructions, consing `(exact-size . aligned16-stride)` onto `acc`.
// local
fn xcb_scan_alloca_insts(forms: Val, acc: Val) -> Vec<Val> {
    if (!pairp(forms)) {
        acc
    } else {
        let (ok, p, _err) = xav_air_parse_inst(head(forms));
        if (al_truthy(&(ok)) && (nth(1, p) == "l.alloca") && pairp(nth(2, p))) {
            let n = xct_imm(head(nth(2, p)));
            if ((!n.is_none()) && (n > 0)) {
                xcb_scan_alloca_insts(tail(forms), cons(cons(n, (al_wrap((n + 15)) & -16)), acc))
            } else {
                xcb_scan_alloca_insts(tail(forms), acc)
            }
        } else {
            xcb_scan_alloca_insts(tail(forms), acc)
        }
    }
}

/// True when any instruction in AIR-L blocks `bs` is a `call`/`call.u`/`tailcall`/`tailcall.u` targeting a
/// `raw-f64-v2` Tier-2 layout (checked via emitted `(attr abi ...)`, call-site `(attrs ...)`, and callee attrs).
// local
fn xcb_has_tier2_call_blks(bs: Val, afns: XctAmap) -> bool {
    if bs.is_none() {
        None
    } else if (pairp(head(bs)) &&
        (xav_air_id(head(head(bs))) == "block") &&
        (xav_list_len(head(bs)) >= 4) &&
        al_truthy(&({
            let b0 = tail(tail(tail(head(bs))));
            let body = if (pairp(b0) && pairp(head(b0)) && (xav_air_id(head(head(b0))) == "attrs")) {
                tail(b0)
            } else {
                b0
            };
            xcb_has_tier2_call_insts(body, afns)
        }))) {
        true
    } else {
        xcb_has_tier2_call_blks(tail(bs), afns)
    }
}

/// Scan one AIR-L block's instructions for any call/tailcall carrying a `raw-f64-v2` Tier-2 ABI call layout.
// local
fn xcb_has_tier2_call_insts(forms: Val, afns: XctAmap) -> bool {
    if (!pairp(forms)) {
        None
    } else {
        let (ok, p, _err) = xav_air_parse_inst(head(forms));
        let op = (if al_truthy(&(ok)) { nth(1, p) } else { "" });
        let is_c = if al_truthy(&(ok)) {
            ((op == "call") || ((op == "call.u") || ((op == "tailcall") || (op == "tailcall.u"))))
        } else {
            None
        };
        let t2 = if al_truthy(&(is_c)) {
            al_or(
                xav_list_any_p(
                    (|cl| -> bool {
                        if pairp(cl) {
                            al_or(
                                if (xav_air_id(head(cl)) == "attr") {
                                    if (xav_list_len(cl) >= 3) {
                                        if (xav_air_id(nth(1, cl)) == "abi") {
                                            xav_t2_conv_has_p(nth(2, cl), "raw-f64-v2")
                                        } else {
                                            None
                                        }
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                },
                                || if (xav_air_id(head(cl)) == "attrs") {
                                    xav_t2_conv_has_p(tail(cl), "raw-f64-v2")
                                } else {
                                    None
                                }
                            )
                        } else {
                            None
                        }
                    }),
                    nth(3, p)
                ),
                || {
                    let nm = (if pairp(nth(2, p)) { xct_sym_name(head(nth(2, p))) } else { None });
                    let cf = (if nm.is_none() { None } else { afns.get(nm) });
                    if pairp(cf) {
                        xav_list_any_p(
                            (|it| -> bool {
                                if pairp(it) {
                                    if (xav_air_id(head(it)) == "attrs") {
                                        xav_t2_conv_has_p(tail(it), "raw-f64-v2")
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            }),
                            cf
                        )
                    } else {
                        None
                    }
                }
            )
        } else {
            None
        };
        if al_truthy(&(t2)) {
            true
        } else {
            xcb_has_tier2_call_insts(tail(forms), afns)
        }
    }
}

/// Index of the first prologue instruction after the admitted entry label (allowing an optional leading entry
/// alignment directive at index 0 matching `xcb-admit-mir-loop`, plus optional alignment directives after the label).
// local
fn xcb_prol_start(iv: Val, a64_p: bool) -> i64 {
    let n = iv.len();
    let i0 = (if (n > 0) { al_at(iv, 0) } else { None });
    let has_al = if pairp(i0) {
        if (n > 1) {
            if al_truthy(&(a64_p)) {
                al_eq(head(i0), sym("align32"))
            } else {
                (numberp(head(i0)) && ((head(i0) == 191) || (head(i0) == 267)))
            }
        } else {
            None
        }
    } else {
        None
    };
    let eidx = (if al_truthy(&(has_al)) { 1 } else { 0 });
    let eins = (if (eidx < n) { al_at(iv, eidx) } else { None });
    let eok = if pairp(eins) {
        if (xav_list_len(eins) == 2) {
            if al_truthy(&(a64_p)) {
                al_eq(head(eins), sym("lbl"))
            } else {
                (numberp(head(eins)) && (head(eins) == 0))
            }
        } else {
            None
        }
    } else {
        None
    };
    if (!al_truthy(&(eok))) {
        -1
    } else {
        xcb_prol_skip_align(iv, al_wrap((eidx + 1)), al_wrap((eidx + 6)), n, a64_p)
    }
}

/// Skip up to 5 optional alignment directives immediately following the admitted entry label (`lim = start + 5`).
// local
fn xcb_prol_skip_align(iv: Val, i: i64, lim: i64, n: i64, a64_p: bool) -> i64 {
    if ((i >= n) || (i >= lim)) {
        i
    } else {
        let ins = al_at(iv, i);
        if (pairp(ins) &&
            al_truthy(&(if al_truthy(&(a64_p)) {
                (
                    al_eq(head(ins), sym("align32")) ||
                    (al_eq(head(ins), sym("align16")) || al_eq(head(ins), sym("align")))
                )
            } else {
                (numberp(head(ins)) && ((head(ins) == 51) || ((head(ins) == 191) || (head(ins) == 267))))
            }))) {
            xcb_prol_skip_align(iv, al_wrap((i + 1)), lim, n, a64_p)
        } else {
            i
        }
    }
}

/// Verify the MIR function prologue's exact frame-record push (`stp-pre 29 30 31 -2` / `push rbp`) and stack
/// reservation below `fp` relative to the admitted entry label, returning exact byte size or -1 (fail closed).
// local
fn xcb_prol_frame_sz(iv: Val, a64_p: bool) -> i64 {
    let n = iv.len();
    let p = xcb_prol_start(iv, a64_p);
    if ((p < 0) || (al_wrap((n - p)) < 2)) {
        -1
    } else if al_truthy(&(a64_p)) {
        let s1 = al_at(iv, p);
        let s2 = al_at(iv, al_wrap((p + 1)));
        if (pairp(s1) &&
            (xav_list_len(s1) == 5) &&
            al_eq(head(s1), sym("stp-pre")) &&
            (nth(1, s1) == 29) &&
            (nth(2, s1) == 30) &&
            (nth(3, s1) == 31) &&
            (nth(4, s1) == -2) &&
            pairp(s2) &&
            (xav_list_len(s2) == 3) &&
            al_eq(head(s2), sym("mov-rr")) &&
            (nth(1, s2) == 29) &&
            (nth(2, s2) == 31)) {
            xcb_prol_a64_loop(iv, al_wrap((p + 2)), al_wrap((p + 8)), n, 0)
        } else {
            -1
        }
    } else {
        let s1 = al_at(iv, p);
        let s2 = al_at(iv, al_wrap((p + 1)));
        if (pairp(s1) &&
            (xav_list_len(s1) == 2) &&
            (nth(0, s1) == 18) &&
            (nth(1, s1) == 5) &&
            pairp(s2) &&
            (xav_list_len(s2) == 3) &&
            (nth(0, s2) == 1) &&
            (nth(1, s2) == 5) &&
            (nth(2, s2) == 4)) {
            xcb_prol_x64_loop(iv, al_wrap((p + 2)), al_wrap((p + 8)), n, 0)
        } else {
            -1
        }
    }
}

/// Accumulate x86-64 prologue `push imm` (`op 20`) / `sub rsp, k` (`op 12`) reservation after `mov rbp, rsp`.
// local
fn xcb_prol_x64_loop(iv: Val, i: i64, lim: i64, n: i64, acc: i64) -> i64 {
    if ((i >= n) || (i > lim)) {
        acc
    } else {
        let ins = al_at(iv, i);
        if (pairp(ins) && (nth(0, ins) == 20) && (xav_list_len(ins) == 2)) {
            xcb_prol_x64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + 8)))
        } else if (pairp(ins) &&
            (nth(0, ins) == 12) &&
            (xav_list_len(ins) == 3) &&
            (nth(1, ins) == 4) &&
            numberp(nth(2, ins)) &&
            (nth(2, ins) >= 0)) {
            xcb_prol_x64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + nth(2, ins))))
        } else {
            acc
        }
    }
}

/// Accumulate AArch64 prologue `sub-i`/`sub-i12 sp, sp, k` reservation after `mov x29, sp`.
// local
fn xcb_prol_a64_loop(iv: Val, i: i64, lim: i64, n: i64, acc: i64) -> i64 {
    if ((i >= n) || (i > lim)) {
        acc
    } else {
        let ins = al_at(iv, i);
        if (pairp(ins) &&
            al_eq(head(ins), sym("sub-i")) &&
            (xav_list_len(ins) == 4) &&
            (nth(1, ins) == 31) &&
            (nth(2, ins) == 31) &&
            numberp(nth(3, ins)) &&
            (nth(3, ins) >= 0)) {
            xcb_prol_a64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + nth(3, ins))))
        } else if (pairp(ins) &&
            al_eq(head(ins), sym("sub-i12")) &&
            (xav_list_len(ins) == 4) &&
            (nth(1, ins) == 31) &&
            (nth(2, ins) == 31) &&
            numberp(nth(3, ins)) &&
            (nth(3, ins) >= 0)) {
            xcb_prol_a64_loop(iv, al_wrap((i + 1)), lim, n, al_wrap((acc + al_wrap((nth(3, ins) * 4096)))))
        } else {
            acc
        }
    }
}

/// Build per-function `l.alloca` map `entry_sp_off -> exact_req_size` and `altop` boundary for `--ct-rt` MIR function `lbl`:
/// verifies the MIR prologue's actual stack reservation equals `tot`, advances slots by exact 16B stride while storing
/// exact requested `n` in `almap`, and returns `(values almap altop alerr)` failing closed on prologue/Tier-2 mismatch.
pub fn xcb_build_alloca_map(c: XaiCfgMap, lbl: String, tot: i64, iv: Val) -> Val {
    if (!al_truthy(&(c.get("rt-mode")))) {
        (None, None, None)
    } else {
        let fname = c.get("mnames").get(lbl);
        let afns = c.get("afns");
        let afn = (if stringp(fname) { afns.get(fname) } else { None });
        let sizes = if (pairp(afn) && (xav_list_len(afn) >= 4)) {
            xcb_scan_alloca_blks(tail(tail(tail(afn))), None)
        } else {
            None
        };
        if sizes.is_none() {
            (None, None, None)
        } else {
            let a64_p = (c.get("arch") == "a64");
            let prol = xcb_prol_frame_sz(iv, a64_p);
            if ((tot <= 0) || (!(prol == tot))) {
                (None, None, concat("[B] ", fname, ": MIR prologue reservation (", prol.to_string(), ") mismatches frame metadata (", tot.to_string(), ") for l.alloca partition (fail closed)"))
            } else if al_truthy(&(xcb_has_tier2_call_blks(tail(tail(tail(afn))), afns))) {
                (None, None, concat("[B] ", fname, ": Tier-2 raw-f64-v2 call combined with l.alloca in --ct-rt is unsupported (fail closed)"))
            } else {
                let fp_off = (if al_truthy(&(a64_p)) { -16 } else { -8 });
                let base = al_wrap((fp_off - tot));
                let (am, atop) = xcb_build_alloca_loop(sizes, base, fp_off, HashMap::new());
                if am.is_none() {
                    (None, None, concat("[B] ", fname, ": l.alloca total size exceeds MIR frame below fp (fail closed)"))
                } else {
                    (am, atop, None)
                }
            }
        }
    }
}

/// Accumulate `(lo -> exact_req_size)` entries advancing `cur` by 16-byte aligned stride; fails closed (`nil`) if > `fp-off`.
// local
fn xcb_build_alloca_loop(sizes: Vec<Val>, cur: i64, fp_off: i64, m: XctAmap) -> Val {
    if sizes.is_none() {
        if (cur <= fp_off) {
            (m, cur)
        } else {
            (None, None)
        }
    } else {
        let p = head(sizes);
        let req = head(p);
        let stride = tail(p);
        xcb_build_alloca_loop(tail(sizes), al_wrap((cur + stride)), fp_off, map_put(m, cur, req))
    }
}

/// Check whether computing `so + disp` into a non-SP register in `--ct-rt` mode materializes an exact `l.alloca`
/// buffer base from `c["almap"]`: returns `(values c av)` when matched, else `(values c nil)`.
/// Recursive functions fail closed on `fld`/`di` so concurrent live activations never share definite-init identity.
pub fn xcb_try_alloca_mat(c: XaiCfgMap, base: Val, disp: i64) -> Val {
    let almap = c.get("almap");
    let so = xct_so(base);
    if (almap.is_none() || so.is_none()) {
        (c, None)
    } else {
        let eff = xcb_fx_add(so, disp);
        let sz = (if eff.is_none() { None } else { almap.get(eff) });
        if sz.is_none() {
            (c, None)
        } else {
            let fn_ = c.get("fn");
            let id = concat("al:", fn_, "@", eff.to_string());
            let c0 = xct_rg_put(c, id, true, true, None, "obj");
            let c1 = if al_truthy(&(xct_fn_rec_p(c0, fn_))) {
                xct_fld_kill(c0, id)
            } else {
                xct_fld_init(c0, id, HashMap::new())
            };
            let c2 = map_put(map_put(c1, "alsz", map_put(al_map_get_or(c1, "alsz", HashMap::new()), id, sz)), "alown", map_put(al_map_get_or(c1, "alown", HashMap::new()), id, fn_));
            (c2, xct_with_po(xct_mk(None, 0, 0, None, None, map_put(HashMap::new(), id, true), None), 0))
        }
    }
}

/// Sound bounds check on an access `[ab + disp (+ ix*sc)]` of width `w` when `ids` includes any `al:...` region.
/// Evaluates raw `raw-orel` (before `xct-orel-w`) and indexed offsets: returns `(values oerr widen-p)` where `oerr`
/// flags a provably out-of-bounds constant access and `widen-p` flags an unproved dynamic/indexed access that must
/// conservatively widen across all `al:...` regions and active stack slots.
pub fn xcb_alloca_access_check(c: XaiCfgMap, ids: XaiStrList, ab: Val, ix: i64, ixv: Val, sc: i64, disp: i64, raw_orel: Val, w: i64) -> Val {
    let alsz = c.get("alsz");
    if (alsz.is_none() ||
        (!(al_truthy(&(xav_list_any_p(
            (|id: String| -> bool {
                alsz.contains_key(id)
            }),
            ids
        )))))) {
        (None, None)
    } else if ((!al_truthy(&(fixnump(w)))) || (w <= 0) || (w > 65536)) {
        ("invalid access width on l.alloca region (fail closed)", true)
    } else {
        let po = xct_po(ab);
        let exact_off = (if ((ix < 0) && numberp(raw_orel)) { raw_orel } else { (if ((ix >= 0) &&
            numberp(po) &&
            (sc >= 0) &&
            (sc <= 1024) &&
            (!ixv.is_none()) &&
            al_truthy(&(xct_known_p(ixv)))) { {
            let k = xct_ko(ixv);
            let p1 = xcb_fx_add(po, disp);
            if (p1.is_none() || (k < -67108864) || (k > 67108864)) {
                None
            } else {
                xcb_fx_add(p1, al_wrap((k * sc)))
            }
        } } else { None }) });
        let bnd_hi = (if (!exact_off.is_none()) { None } else { (if ((ix < 0) && pairp(raw_orel) && numberp(tail(raw_orel)) && (head(raw_orel) >= 0)) { xcb_fx_add(tail(raw_orel), w) } else { (if ((ix >= 0) &&
            numberp(xct_po_lb(po)) &&
            numberp(xct_po_ub(po)) &&
            (sc >= 0) &&
            (sc <= 1024) &&
            (!ixv.is_none()) &&
            al_truthy(&(xct_nn(ixv))) &&
            numberp(xct_max_of(ixv)) &&
            (xct_max_of(ixv) <= 67108864)) { {
            let lo1 = xcb_fx_add(xct_po_lb(po), disp);
            let hi1 = xcb_fx_add(xct_po_ub(po), disp);
            let sw = xcb_fx_add(al_wrap((xct_max_of(ixv) * sc)), w);
            if ((!lo1.is_none()) && (lo1 >= 0) && (!hi1.is_none()) && (!sw.is_none())) {
                xcb_fx_add(hi1, sw)
            } else {
                None
            }
        } } else { None }) }) });
        xcb_alloca_chk_ids(alsz, ids, exact_off, bnd_hi, w, None, None)
    }
}

/// Fold helper for `xcb-alloca-access-check` over `ids`: `(values oerr widen-p)`.
// local
fn xcb_alloca_chk_ids(alsz: Val, ids: XaiStrList, exact_off: Val, bnd_hi: Val, w: i64, oerr: Val, widen: bool) -> Val {
    if ids.is_none() {
        (oerr, widen)
    } else {
        let id = head(ids);
        let sz = alsz.get(id);
        if (!numberp(sz)) {
            xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, widen)
        } else if numberp(exact_off) {
            let eend = xcb_fx_add(exact_off, w);
            if ((exact_off < 0) || eend.is_none() || (eend > sz)) {
                (concat("out-of-bounds access [", exact_off.to_string(), "..", (if eend.is_none() { exact_off } else { eend }).to_string(), ") on l.alloca region ", id, " (size ", sz.to_string(), ") (fail closed)"), true)
            } else {
                xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, widen)
            }
        } else if (numberp(bnd_hi) && (bnd_hi <= sz)) {
            xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, widen)
        } else {
            xcb_alloca_chk_ids(alsz, tail(ids), exact_off, bnd_hi, w, oerr, true)
        }
    }
}

/// Return all `al:...` region ids in `c["alsz"]` appended onto `ids` (for conservative dynamic-offset widening).
pub fn xcb_alloca_all_ids(c: XaiCfgMap, ids: XaiStrList) -> XaiStrList {
    let alsz = c.get("alsz");
    if alsz.is_none() {
        ids
    } else {
        append(map_keys(alsz), ids)
    }
}

/// True when any tracked active stack slot in `st` holds a secret value (used when widening an unproved dynamic `al:` load).
pub fn xcb_any_stack_sec_p(st: Val) -> bool {
    xav_list_any_p(
        (|a: i64| -> bool {
            xct_s((al_at(st, 2)).get(a))
        }),
        map_keys(al_at(st, 2))
    )
}

/// Fail-closed disjointness check on a direct stack access `[off, off + w)` in a function with `l.alloca` buffers.
pub fn xcb_alloca_spill_err(c: XaiCfgMap, off: i64, w: i64) -> Option<String> {
    let altop = c.get("altop");
    if (numberp(altop) && (off < altop)) {
        concat("direct stack spill [", off.to_string(), "..", (al_wrap((off + w))).to_string(), ") overlaps l.alloca area below ", altop.to_string(), " (fail closed)")
    } else {
        None
    }
}

/// Level B x86-64 MIR transfer for opcodes 54 (`rep movsb`), 55 (`rep movsq`), and 73 (`lock xchg [b+disp], r`).
pub fn xcb_step_zc_ops(c: XaiCfgMap, st: Val, ins: Val, idx: i64) -> Val {
    let op = nth(0, ins);
    let al = xav_list_len(ins);
    if ((op == 54) || (op == 55)) {
        if (!(al == 1)) {
            (xct_viol(c, concat(xcb_where(c, idx), ": malformed rep movs arity (fail closed)")), st, 3, None)
        } else {
            let dv = xcb_reg(st, 7);
            let sv = xcb_reg(st, 6);
            let cv = xcb_reg(st, 1);
            let step = (if (op == 55) { 8 } else { 1 });
            let nbytes = (if (al_truthy(&(xct_known_p(cv))) && (xct_ko(cv) >= 0) && (xct_ko(cv) <= 67108864)) { al_wrap((xct_ko(cv) * step)) } else { (if (al_truthy(&(xct_nn(cv))) && numberp(xct_max_of(cv)) && (xct_max_of(cv) <= 67108864)) { al_wrap((xct_max_of(cv) * step)) } else { None }) });
            let where_ = xcb_where(c, idx);
            let c1 = xct_need_pub(
                xct_need_pub(
                    xct_need_pub(c, dv, "destination pointer in rep movs", where_),
                    sv,
                    "source pointer in rep movs",
                    where_
                ),
                cv,
                "count in rep movs",
                where_
            );
            let tc_hit = al_or(xca_tc_p(dv), || xca_tc_p(sv));
            let d_ae = xct_zc_buf_alloca_err(c1, dv, nbytes, "destination", "rep movs");
            let s_ae = xct_zc_buf_alloca_err(c1, sv, nbytes, "source", "rep movs");
            let c2 = (if al_truthy(&(tc_hit)) { xct_viol(c1, concat(where_, ": rep movs through TCB pointer (fail closed)")) } else { (if (!xct_so(dv).is_none()) { xct_viol(c1, concat(where_, ": rep movs into unpartitioned stack frame (fail closed)")) } else { (if (!xct_so(sv).is_none()) { xct_viol(c1, concat(where_, ": rep movs from unpartitioned stack frame (fail closed)")) } else { (if (!d_ae.is_none()) { xct_viol(c1, concat(where_, ": ", d_ae)) } else { (if (!s_ae.is_none()) { xct_viol(c1, concat(where_, ": ", s_ae)) } else { c1 }) }) }) }) });
            let (rs0, _rfx) = xct_rg_read_loop(
    c2,
    (if s_ae.is_none() { xct_base_ids(sv) } else { xcb_alloca_all_ids(c2, xct_base_ids(sv)) }),
    None,
    None,
    true
);
            let rs = if al_truthy(&(rs0)) {
                rs0
            } else {
                (if (!s_ae.is_none()) { xcb_any_stack_sec_p(st) } else { None })
            };
            let dids0 = xct_base_ids(dv);
            let unk_d = if al_truthy(&(tc_hit)) {
                tc_hit
            } else {
                if (!d_ae.is_none()) {
                    true
                } else {
                    xav_list_any_p(
                        (|id: String| -> bool {
                            (id == "unk")
                        }),
                        dids0
                    )
                }
            };
            let dids = (if (!d_ae.is_none()) { cons("unk", xcb_alloca_all_ids(c2, dids0)) } else { (if al_truthy(&(tc_hit)) { cons("unk", dids0) } else { dids0 }) });
            let c3 = xct_rg_write_loop(c2, dids, None, rs, None);
            let ndv = xct_mk(xct_s(dv), 0, 0, None, None, xct_mem_rs(dv), None);
            let nsv = xct_mk(xct_s(sv), 0, 0, None, None, xct_mem_rs(sv), None);
            let st1 = xcb_set(xcb_set(xcb_set(st, 1, xct_const(0)), 7, ndv), 6, nsv);
            if al_truthy(&(unk_d)) {
                let (c4, st4) = xcb_unk_store(c3, st1, xct_mk(rs, 0, 0, None, None, xct_unk_rs(), None));
                (c4, st4, 0, None)
            } else {
                (c3, st1, 0, None)
            }
        }
    } else if (op == 73) {
        if (!((al == 4) &&
            al_truthy(&(xav_reg_ok_p(nth(1, ins)))) &&
            al_truthy(&(xav_i32_ok_p(nth(2, ins)))) &&
            al_truthy(&(xav_reg_ok_p(nth(3, ins)))))) {
            (xct_viol(c, concat(xcb_where(c, idx), ": invalid operand in lock xchg (fail closed)")), st, 3, None)
        } else {
            let b = nth(1, ins);
            let disp = nth(2, ins);
            let r = nth(3, ins);
            let (c1, old) = xcb_load(c, st, b, -1, disp, 8, None, idx);
            let (c2, st2) = xcb_store(c1, st, b, -1, disp, 8, xcb_reg(st, r), idx);
            (c2, xcb_set_vn(st2, r, old, xcb_fresh(idx)), 0, None)
        }
    } else {
        (xct_viol(c, concat(xcb_where(c, idx), ": unmodeled MIR opcode ", op.to_string(), " (fail closed)")), st, 3, None)
    }
}

/// Level B external C probe call (`getenv`, `getauxval`) in `--ct-rt` mode only (x86-64 / AArch64): `(values c st-or-nil)`.
pub fn xcb_rt_ext_call(c: XaiCfgMap, st: Val, name: String, idx: i64, a64_p: bool) -> Val {
    let where_ = xcb_where(c, idx);
    let args = (if al_truthy(&(a64_p)) { xca_arg_avs(st) } else { xcb_arg_avs(st) });
    let (c2, r, handled) = xct_rt_ext_probe_apply(c, name, args, where_);
    if (!al_truthy(&(handled))) {
        (c2, None)
    } else if al_truthy(&(a64_p)) {
        (c2, xcb_drop_sv(
            xcb_kill_below_sp(
                xcb_drop_tc_words(xcb_set_flags(xcb_set(xcb_set(xca_clobber(st, 0), 0, r), 30, xct_pub()), true, None)),
                xca_sp(st)
            )
        ))
    } else {
        let st2 = xcb_clobber(xcb_clobber(xcb_drop_tc_words(st), 4039, 0, 0), 65535, 16, 0);
        (c2, xcb_drop_sv(xcb_kill_below_sp(xcb_set_flags(xcb_set(st2, 0, r), true, None), xcb_sp(st2))))
    }
}

