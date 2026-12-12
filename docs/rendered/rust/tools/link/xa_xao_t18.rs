// [Alien pure view (rust) | 71 fns, 0 structs | 1 effectful]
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

/// True when a binary object payload is a Wave-T18 `XAO8` object (magic plus the 100-byte header).
pub fn xal_t18c_xao8_p(raw: String) -> bool {
    (if (raw.len() >= 100) { string_eq_at(raw, 0, "XAO8") } else { None })
}

/// XAO8 wire section names in header order: the 20 XAO7 sections, then the borrow-mask sections.
pub fn xal_t18c_xao8_sec_names() -> Vec<String> {
    vec![
        "obj_id",
        "init_sym",
        "text",
        "gdata",
        "mdata",
        "cdata",
        "text_defs",
        "gdata_defs",
        "mdata_defs",
        "cdata_defs",
        "text_rel32",
        "cdata_rel64",
        "rel_syms",
        "exports",
        "xclo_defs",
        "uexp",
        "uchk",
        "cexp",
        "cchk",
        "btbl",
        "bexp",
        "bchk"
    ]
}

/// Packed `UNIQ_BORROW` map of a decoded object (slot 25), empty for an XAO7 object or an older vector.
pub fn xal_t18c_obj_bexp(obj: Vec<Val>) -> String {
    if (obj.len() > 25) {
        al_at(obj, 25)
    } else {
        ""
    }
}

/// Packed `UNIQ_BORROW_CHECKED` map of a decoded object (slot 26), empty for an XAO7 object or an older vector.
pub fn xal_t18c_obj_bchk(obj: Vec<Val>) -> String {
    if (obj.len() > 26) {
        al_at(obj, 26)
    } else {
        ""
    }
}

/// True when `[pos, end)` is a well-framed `[u32 slen, name, u64 mask]*` borrow table whose every mask fits 60 bits.
pub fn xal_t18c_bor_bin_ok_p(bin: String, pos: i64, end: i64) -> bool {
    if (pos >= end) {
        (pos == end)
    } else if (al_wrap((pos + 4)) > end) {
        None
    } else {
        let slen = bytes_u32_at(bin, pos);
        if ((slen > 268435456) || (slen > al_wrap((end - al_wrap((pos + 4)))))) {
            None
        } else {
            let vpos = al_wrap((al_wrap((pos + 4)) + slen));
            let npos = al_wrap((vpos + 8));
            if (npos <= end) {
                if (bytes_u32_at(bin, al_wrap((vpos + 4))) < 268435456) {
                    xal_t18c_bor_bin_ok_p(bin, npos, end)
                } else {
                    None
                }
            } else {
                None
            }
        }
    }
}

/// Validates both XAO8 borrow sections given the section start offsets `pv` of the decoder.
pub fn xal_t18c_bor_secs_ok(raw: String, pv: Vec<Val>) -> bool {
    if al_truthy(&(xal_t18c_bor_bin_ok_p(raw, al_at(pv, 20), al_at(pv, 21)))) {
        xal_t18c_bor_bin_ok_p(raw, al_at(pv, 21), al_at(pv, 22))
    } else {
        None
    }
}

/// Packed exported borrow masks of a cached signature summary (slot 11), empty for an older summary.
pub fn xal_t18c_sum_bor(sum_2: Vec<Val>) -> String {
    if (sum_2.len() > 11) {
        al_at(sum_2, 11)
    } else {
        ""
    }
}

/// Reserved capability-map key carrying function `nm`'s borrow mask on the extern channel (no symbol starts with a
/// space, so the key never collides with a capability entry).
pub fn xal_t18c_bor_key(nm: String) -> String {
    concat(" ?b ", nm)
}

/// Folds one unit's packed borrow masks into the capability map under the reserved borrow keys.
pub fn xal_t18c_merge_bor_loop(bin: String, pos: i64, n: i64, cmap: XalIntmap) -> XalIntmap {
    if (pos >= n) {
        cmap
    } else {
        let (nm, p1) = xal_read_str_at(bin, pos);
        xal_t18c_merge_bor_loop(bin, al_wrap((p1 + 8)), n, map_put(cmap, xal_t18c_bor_key(nm), xal_read_u64_at(bin, p1)))
    }
}

/// Folds a unit's packed borrow masks into the extern channel's capability map.
pub fn xal_t18c_merge_bor(bin: String, cmap: XalIntmap) -> XalIntmap {
    if (bin.len() == 0) {
        cmap
    } else {
        xal_t18c_merge_bor_loop(bin, 0, bin.len(), cmap)
    }
}

/// Drops a stale borrow mask when a later unit redefines `nm` (mirrors the umap / cmap deletion).
pub fn xal_t18c_del_bor(cmap: XalIntmap, nm: String) -> XalIntmap {
    let k = xal_t18c_bor_key(nm);
    if cmap.contains_key(k) {
        map_del(cmap, k)
    } else {
        cmap
    }
}

/// Borrow mask the extern channel publishes for `sym`, or 0.
pub fn xal_t18c_bor_of(cmap: XalIntmap, sym_2: String) -> i64 {
    let b = al_map_get_or(cmap, xal_t18c_bor_key(sym_2), 0);
    if (b > 0) {
        b
    } else {
        0
    }
}

/// True for an exact borrow head token (`&vec`, `&strbuf` ...), never `&rest` or another `&` marker.
pub fn xal_t18c_bor_tok_p(tok: String) -> bool {
    (
        (tok == "&vec") ||
        (
            (tok == "&map") ||
            (
                (tok == "&record") ||
                (
                    (tok == "&strbuf") ||
                    (
                        (tok == "&i64-vec") ||
                        ((tok == "&f64-vec") || ((tok == "&f32-vec") || ((tok == "&i32-vec") || (tok == "&u8-vec"))))
                    )
                )
            )
        )
    )
}

/// Signature-scanner step for the current parameter list: sets bit `pc - 1` of the definition's borrow mask (scanner
/// state slot 14) for a bare borrow type `(x &strbuf)` (relative depth 3, second token) or a borrow application head
/// `(x (&vec T))` (relative depth 4), mirroring the `!` detection; returns the new slot-14 mask.
pub fn xal_t18c_scan_bor_bit(mst: Vec<Val>, rdepth: i64, pc: i64, is_sym: bool, tok: String) -> i64 {
    let bm0 = al_at(mst, 14);
    let k = al_wrap((pc - 1));
    let ptok = al_at(mst, 8);
    let hit = if al_truthy(&(is_sym)) {
        if (k >= 0) {
            if (k < 60) {
                if al_truthy(&(xal_t18c_bor_tok_p(tok))) {
                    (((rdepth == 3) && (ptok == 1)) || ((rdepth == 4) && (ptok == 2)))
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
    if (al_truthy(&(hit)) && ((bm0 & al_wrap((1 << (k & 63)))) == 0)) {
        (bm0 | al_wrap((1 << (k & 63))))
    } else {
        bm0
    }
}

/// Adds the borrow masks of a closing `(module ...)` block's exported definitions (qualified `<mod>/<name>`) to the
/// unit's exported borrow map; `mdefs` holds `(vec kind name arity umask cmask bmask)` entries.
pub fn xal_t18c_mod_bor(cur_mod: String, mexp: XalStrset, mdefs: Vec<Val>, bmap: XalIntmap) -> XalIntmap {
    if mdefs.is_none() {
        bmap
    } else {
        let ent = head(mdefs);
        let raw = al_at(ent, 1);
        let bm = (if (ent.len() > 5) { al_at(ent, 5) } else { 0 });
        let is_exp = (mexp.contains_key(raw) || (mexp.contains_key("*") || mexp.contains_key(":all")));
        xal_t18c_mod_bor(cur_mod, mexp, tail(mdefs), if ((al_at(ent, 0) == 1) && al_truthy(&(is_exp)) && (bm > 0)) {
            map_put(bmap, concat(cur_mod, "/", raw), bm)
        } else {
            bmap
        })
    }
}

/// Two definers of one COMDAT symbol must publish the same borrow mask for its function `fn`.
pub fn xal_t18c_comdat_bor_agree_p(fn_: String, a: Vec<Val>, b: Vec<Val>) -> bool {
    (xal_unpack_u64_map(xal_t18c_obj_bexp(a)).get(fn_) == xal_unpack_u64_map(xal_t18c_obj_bexp(b)).get(fn_))
}

/// Union of every object's exported borrow masks (name -> mask; COMDAT definers agree by `xal-check-dup-syms`).
pub fn xal_t18c_all_bexp(iobjs: Vec<XalIdxobjpair>, mp: XalIntmap) -> XalIntmap {
    if iobjs.is_none() {
        mp
    } else {
        let be = xal_t18c_obj_bexp(tail(head(iobjs)));
        xal_t18c_all_bexp(tail(iobjs), (if (be.len() == 0) { mp } else { xal_unpack_u64_map_loop(be, 0, be.len(), mp) }))
    }
}

/// Checks one caller's checked borrow masks for the functions it calls directly (`refs`): every bit must be published by
/// the callee, else the caller lent a `!T` value to a parameter that may now consume or retain it. A checked name the
/// caller never calls (a constrained generic its own Pass B instantiated, an interface stub it only imported) owns no
/// cross-unit call to protect, exactly as `xal-check-obj-uniq-rels` only checks relocated callees.
pub fn xal_t18c_chk_bchk(ks: Vec<String>, bchk: XalIntmap, all_bexp: XalIntmap, refs: XalIntmap) -> Val {
    if ks.is_none() {
        None
    } else {
        let fn_ = head(ks);
        let want = bchk.get(fn_);
        let have = al_map_get_or(all_bexp, fn_, 0);
        if ((want > 0) && refs.contains_key(fn_) && (!((want & have) == want))) {
            concat("Link error: cross-unit &borrow contract mismatch for ", fn_)
        } else {
            xal_t18c_chk_bchk(tail(ks), bchk, all_bexp, refs)
        }
    }
}

/// Set of function names an object's external relocations call (`xfn:` / `xa_fn_` symbols, with and without a `$u`
/// unchecked-entry suffix), read from its packed rel-syms table.
pub fn xal_t18c_rel_fns(rbin: String, pos: i64, n: i64, acc: XalIntmap) -> XalIntmap {
    if (pos >= n) {
        acc
    } else {
        let (sym_2, npos) = xal_read_str_at(rbin, pos);
        let pr = xal_parse_rel_sym(sym_2);
        xal_t18c_rel_fns(rbin, npos, n, if (al_truthy(&(pr)) && al_eq(al_at(pr, 0), sym("fn"))) {
            {
                let a1 = map_put(acc, al_at(pr, 1), 1);
                if al_truthy(&(al_at(pr, 2))) {
                    map_put(a1, al_at(pr, 2), 1)
                } else {
                    a1
                }
            }
        } else {
            acc
        })
    }
}

/// Verifies every object's `UNIQ_BORROW_CHECKED` map against the published borrow masks.
pub fn xal_t18c_verify_bor_loop(iobjs: Vec<XalIdxobjpair>, all_bexp: XalIntmap) -> Val {
    if iobjs.is_none() {
        None
    } else {
        let obj = tail(head(iobjs));
        let bchk = xal_unpack_u64_map(xal_t18c_obj_bchk(obj));
        let err = if (bchk.len() == 0) {
            None
        } else {
            xal_t18c_chk_bchk(map_keys(bchk), bchk, all_bexp, xal_t18c_rel_fns(al_at(obj, 13), 0, (al_at(obj, 13)).len(), HashMap::new()))
        };
        if al_truthy(&(err)) {
            err
        } else {
            xal_t18c_verify_bor_loop(tail(iobjs), all_bexp)
        }
    }
}

/// Link-time borrow contract check, run next to `xal-verify-uniq-links`: iterates every caller's checked borrow map
/// unconditionally (also when no unit publishes any borrow mask). Returns an error string or nil.
pub fn xal_verify_borrow_links(iobjs: Vec<XalIdxobjpair>) -> Val {
    xal_t18c_verify_bor_loop(iobjs, xal_t18c_all_bexp(iobjs, HashMap::new()))
}

/// XAO1 text of a one-function self-test object `id` defining `fn` (and calling `callee` when non-empty), with extra
/// metadata `meta` lines before END.
pub fn xal_t18c_st_obj(id: String, fn_: String, callee: String, meta: String) -> String {
    bytes_concat(
        vec![
            "XAO1 ",
            id,
            "\nINIT NONE\n",
            if (callee.len() == 0) {
                "TEXT_LEN 1\nTEXT_HEX c3\n"
            } else {
                "TEXT_LEN 5\nTEXT_HEX e800000000\n"
            },
            "TEXT_DEF xfn:",
            fn_,
            " 0\n",
            (if (callee.len() == 0) { "" } else { concat("TEXT_REL32 1 xfn:", callee, "\n") }),
            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \n",
            meta,
            "END\n"
        ]
    )
}

/// Parses and re-encodes a self-test object through the binary wire format: (vec obj wire-bytes) or an error string.
pub fn xal_t18c_st_wire(text: String) -> Val {
    let (o, e) = xal_parse_xao1(text);
    if al_truthy(&(e)) {
        concat("Self-test failed: t18c XAO1 parse: ", e)
    } else {
        let w = xal_encode_xao2(o);
        let (o2, e2) = xal_decode_xao2(w);
        if al_truthy(&(e2)) {
            concat("Self-test failed: t18c XAO decode: ", e2)
        } else {
            vec![o2, w]
        }
    }
}

/// Wave-T18 borrow-mask linker checks over objects: XAO8 only with borrows, XAO7 decoding with empty borrow slots,
/// XAO1 round trip, the unconditional checked-map verification and the COMDAT borrow comparison. nil or an error.
pub fn xal_st_t18c_obj_checks() -> Val {
    let rc = xal_t18c_st_wire(xal_t18c_st_obj("o_b1_", "rd", "", "UNIQ_BORROW rd 1\n"));
    let rn = xal_t18c_st_wire(xal_t18c_st_obj("o_b2_", "rd", "", ""));
    let rk = xal_t18c_st_wire(xal_t18c_st_obj("o_b3_", "main", "rd", "UNIQ_BORROW_CHECKED rd 1\n"));
    let rd1 = xal_t18c_st_wire(xal_t18c_st_obj("o_d1_", "__xat_f", "", "UNIQ_BORROW __xat_f 1\nCAP_EXPORT __xat_gid:__xat_f 7\n"));
    let rd2 = xal_t18c_st_wire(xal_t18c_st_obj("o_d2_", "__xat_f", "", "CAP_EXPORT __xat_gid:__xat_f 7\n"));
    if stringp(rc) {
        rc
    } else if stringp(rn) {
        rn
    } else if stringp(rk) {
        rk
    } else if stringp(rd1) {
        rd1
    } else if stringp(rd2) {
        rd2
    } else if (!(al_truthy(&(string_eq_at(al_at(rc, 1), 0, "XAO8"))))) {
        "Self-test failed: t18c borrowing object not encoded as XAO8"
    } else if (!(al_truthy(&(string_eq_at(al_at(rn, 1), 0, "XAO7"))))) {
        "Self-test failed: t18c borrow-free object not encoded as XAO7"
    } else if (!((xal_t18c_obj_bexp(al_at(rn, 0)) == "") && (xal_t18c_obj_bchk(al_at(rn, 0)) == ""))) {
        "Self-test failed: t18c XAO7 object did not decode with empty borrow slots"
    } else if (!((xal_unpack_u64_map(xal_t18c_obj_bexp(al_at(rc, 0)))).get("rd") == 1)) {
        "Self-test failed: t18c XAO8 bexp slot lost"
    } else if (string_find(xal_serialize_xao1(al_at(rk, 0)), "UNIQ_BORROW_CHECKED rd 1\n", 0) < 0) {
        "Self-test failed: t18c UNIQ_BORROW_CHECKED missing from XAO1 serialization"
    } else if al_truthy(&(xal_verify_borrow_links(xal_idx_list(vec![al_at(rc, 0), al_at(rk, 0)], 0, None)))) {
        "Self-test failed: t18c valid borrow link rejected"
    } else if (!(xal_verify_borrow_links(xal_idx_list(vec![al_at(rn, 0), al_at(rk, 0)], 0, None)) == "Link error: cross-unit &borrow contract mismatch for rd")) {
        "Self-test failed: t18c stale callee borrow mask not rejected (no unit exports any mask)"
    } else if (xal_check_dup_syms(xal_idx_list(vec![al_at(rd1, 0), al_at(rd2, 0)], 0, None))).is_none() {
        "Self-test failed: t18c COMDAT duplicates with different borrow masks were folded"
    } else if al_truthy(&(xal_check_dup_syms(xal_idx_list(vec![al_at(rd1, 0), al_at(rd1, 0)], 0, None)))) {
        "Self-test failed: t18c identical COMDAT borrow masks rejected"
    } else {
        None
    }
}

/// Source with a 61-parameter function whose only borrow is parameter 60 (never published).
pub fn xal_t18c_st_p60_src(i: i64, acc: String) -> String {
    if (i >= 60) {
        concat("(def wide (", acc, " (z &strbuf)) -> i64 0)\n")
    } else {
        xal_t18c_st_p60_src(al_wrap((i + 1)), concat(acc, " (p", i.to_string(), " i64)"))
    }
}

/// Wave-T18 signature-scan and extern-channel checks: the scanner publishes borrow masks (summary slot 11, also in a
/// module), never one for a parameter at index 60, the warm XSG8 cache keeps slot 11, and the extern value carries
/// `(arity umask cmask . bmask)`.
pub fn xal_st_t18c_sig_checks() -> Val {
    let h = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef";
    let src = "(def rd ((a i64) (v (&vec i64)) (s &strbuf) (w !vec)) -> i64 (len v))\n(def plain ((xs &rest)) 0)\n";
    let sum_2 = xal_scan_summary(src, src.len(), 1, h);
    let bm = xal_unpack_u64_map(xal_t18c_sum_bor(sum_2));
    let um = xal_unpack_u64_map(al_at(sum_2, 8));
    let msrc = "(module mb (export rd) (def rd ((v (&map str i64))) -> i64 0) (def hid ((v &u8-vec)) -> i64 0))\n";
    let mbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(msrc, msrc.len(), 1, h)));
    let wsrc = xal_t18c_st_p60_src(0, "");
    let wbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(wsrc, wsrc.len(), 1, h)));
    let blob = xal_enc_sig_entries(
        vec!["u.aln"],
        map_put(HashMap::new(), "u.aln", sum_2),
        vec![bytes_u32(1), "XSG8"]
    );
    let warm = (xal_dec_sig_entries(blob, 8, blob.len(), 1, HashMap::new())).get("u.aln");
    let cm = xal_t18c_merge_bor(xal_t18c_sum_bor(sum_2), HashMap::new());
    let ev = xal_ext_sig_val("rd", 4, um, cm);
    if (!(bm.get("rd") == 6)) {
        concat("Self-test failed: t18c scanner borrow mask for rd: ", bm.get("rd").to_string())
    } else if bm.contains_key("plain") {
        "Self-test failed: t18c scanner took &rest for a borrow"
    } else if (!(um.get("rd") == 8)) {
        "Self-test failed: t18c scanner unique mask changed by borrows"
    } else if (!((mbm.get("mb/rd") == 1) && (!mbm.contains_key("mb/hid")))) {
        "Self-test failed: t18c module borrow masks"
    } else if wbm.contains_key("wide") {
        "Self-test failed: t18c borrow at parameter index 60 was published"
    } else if (!(xal_t18c_sum_bor(warm) == xal_t18c_sum_bor(sum_2))) {
        "Self-test failed: t18c warm sig cache lost bor-bin"
    } else if (!(ev == cons(4, cons(8, cons(0, 6))))) {
        concat("Self-test failed: t18c extern value ", ev.to_string())
    } else if (!(xal_format_externs(vec![cons("rd", ev)]) == "((\"rd\" 4 8 0 . 6))\n")) {
        concat("Self-test failed: t18c extern format ", xal_format_externs(vec![cons("rd", ev)]))
    } else {
        None
    }
}

/// Every Wave-T18 borrow-mask linker self-test.
pub fn xal_st_t18c_borrow_checks() -> Val {
    al_or(xal_st_t18c_obj_checks(), || xal_st_t18c_sig_checks())
}

/// Real two-unit XIF1 / XAO builds with borrows (x86-64): a `&` helper exported from one unit is lent a `!vec` and a
/// `!strbuf` from another, which updates both in place afterwards; a constrained generic with a `&` parameter, which
/// the caller instantiates itself, links; a borrow escape and a sibling update of a lent variable are rejected.
// !caps: (!io !fs !exec !actors !try)
pub fn xal_st_t18c_xif(comp: String) -> Val {
    al_or(
        xal_st_xif_build(
            comp,
            "cross-unit &borrow lend",
            vec![
                "(def rd ((v (&vec i64))) -> i64 (len v)) (def rd2 ((a i64) (s &strbuf)) -> i64 (fx+ a (strbuf-len s)))",
                "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd v)) ((w (!vec i64)) (vec-set v 0 40))\n                  ((s !strbuf) (strbuf-push-str! (strbuf-new 4) \"ab\")) (m (rd2 1 s))\n                  ((s2 !strbuf) (strbuf-push-str! s \"c\")))\n             (fx+ (fx+ n (at w 0)) (fx+ m (strbuf-len s2)))))"
            ],
            "49",
            None
        ),
        || al_or(
            xal_st_xif_build(
                comp,
                "cross-unit &borrow sibling update",
                vec![
                    "(def rd2 ((v (&vec i64)) (w (vec i64))) -> i64 (fx+ (len v) (len w)))",
                    "(def main () -> i64 (let (((v (!vec i64)) (vec 1 2))) (rd2 v (vec-set v 0 9))))"
                ],
                "cannot consume borrowed unique variable v in sibling argument",
                true
            ),
            || al_or(
                xal_st_xif_build(
                    comp,
                    "cross-unit &borrow constrained generic",
                    vec![
                        "(trait (Tag a) (tag ((x a)) -> i64)) (impl (Tag i64) (def tag ((x i64)) -> i64 x))\n             (def (rd (a Tag)) ((x a) (v (&vec i64))) -> i64 (+ (tag x) (len v)))\n             (def u1-call () -> i64\n               (let* (((v (!vec i64)) (vec 1 2)) (n (rd 5 v)) ((v2 (!vec i64)) (vec-set v 0 10))) (+ n (at v2 0))))",
                        "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd 7 v)) ((v2 (!vec i64)) (vec-set v 0 20)))\n             (+ (u1-call) (+ n (at v2 0)))))"
                    ],
                    "47",
                    None
                ),
                || xal_st_xif_build(
                    comp,
                    "cross-unit &borrow escape",
                    vec!["(def keep ((v (&vec i64))) -> (vec i64) v)", "(def main () -> i64 (len (keep (vec 1))))"],
                    "Borrow error: borrowed parameter v of keep cannot be returned",
                    true
                )
            )
        )
    )
}

/// True for the exact XIF1 feature markers accepted by the Wave-T21 linker: t15, t18, and t21.
pub fn xal_t18_feat_marker_p(m: String) -> bool {
    (
        (m == "(__xa_xif_feat \"t15\")") ||
        ((m == "(__xa_xif_feat \"t18\")") || (m == "(__xa_xif_feat \"t21\")"))
    )
}

/// Whitelist of valid capability base names, mirroring `xa-cap-name-valid-p` in src/xa_comp_mac_struct.aln.
pub fn xal_t18_cap_base_p(low: String) -> bool {
    (
        (low == "io") ||
        (
            (low == "fs-ro") ||
            (
                (low == "fs-rw") ||
                (
                    (low == "fs") ||
                    (
                        (low == "net") ||
                        (
                            (low == "exec") ||
                            (
                                (low == "actors") ||
                                ((low == "jit") || ((low == "try") || ((low == "dyn") || (low == "ffi"))))
                            )
                        )
                    )
                )
            )
        )
    )
}

/// FBIP-capable container base names, mirroring `xa-type-fbip-base-p` in src/xa_comp_mac.aln.
pub fn xal_t18_fbip_base_p(low: String) -> bool {
    (
        (low == "strbuf") ||
        (
            (low == "vec") ||
            (
                (low == "map") ||
                (
                    (low == "i64-vec") ||
                    ((low == "f64-vec") || ((low == "f32-vec") || ((low == "i32-vec") || (low == "u8-vec"))))
                )
            )
        )
    )
}

/// True for a lowercase `"!cap"` capability string (excluding `!pure` and effect variables).
pub fn xal_t18_cap_str_p(x: Val) -> bool {
    if stringp(x) {
        if (x.len() >= 2) {
            if (al_at(x, 0) == 33) {
                if (x == string_downcase(x)) {
                    xal_t18_cap_base_p((&x[1..x.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */))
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

/// True for a valid lowercase `"!e"` effect variable string (not pure, unique, a capability, or an FBIP base).
pub fn xal_t18_eff_var_str_p(x: Val) -> bool {
    if stringp(x) {
        if (x.len() >= 2) {
            if (al_at(x, 0) == 33) {
                if (x == string_downcase(x)) {
                    if (string_find(x, "/", 0) < 0) {
                        if (string_find(x, " ", 0) < 0) {
                            {
                                let low = (&x[1..x.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */);
                                (
                                    (!(low == "pure")) &&
                                    (
                                        (!(low == "unique")) &&
                                        ((!al_truthy(&(xal_t18_cap_base_p(low)))) && (!al_truthy(&(xal_t18_fbip_base_p(low)))))
                                    )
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
}

/// True for a proper list of valid effect variable strings.
pub fn xal_t18_eff_vars_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t18_eff_var_str_p(head(xs)))) {
        xal_t18_eff_vars_p(tail(xs))
    } else {
        None
    }
}

/// True for one valid effect-parameter variance string (`"co"`, `"contra"`, or `"inv"`).
pub fn xal_t18_variance_p(x: Val) -> bool {
    (stringp(x) && ((x == "co") || ((x == "contra") || (x == "inv"))))
}

/// True for a proper list of valid variance strings.
pub fn xal_t18_variances_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t18_variance_p(head(xs)))) {
        xal_t18_variances_p(tail(xs))
    } else {
        None
    }
}

/// Byte-order strict less-than comparison helper on two strings starting at index `i`.
pub fn xal_t18_str_lt_at(a: String, b: String, i: i64, na: i64, nb: i64) -> bool {
    if ((i >= na) && (i >= nb)) {
        None
    } else if (i >= na) {
        true
    } else if (i >= nb) {
        None
    } else if (al_at(a, i) < al_at(b, i)) {
        true
    } else if (al_at(a, i) > al_at(b, i)) {
        None
    } else {
        xal_t18_str_lt_at(a, b, al_wrap((i + 1)), na, nb)
    }
}

/// Strict byte-value ordering on strings for checking normal-form sorted, deduplicated effect lists.
pub fn xal_t18_str_lt_p(a: String, b: String) -> bool {
    xal_t18_str_lt_at(a, b, 0, a.len(), b.len())
}

/// True for the `:eff` keyword symbol heading a Wave-T18 trait2 or impl2 effect slot.
pub fn xal_t18_eff_kw_p(x: Val) -> bool {
    (symbolp(x) && ((!x.is_none()) && (string_downcase(x.to_string()) == ":eff")))
}

/// Validates index 8 of `__xa_trait_meta2`: `(:eff ("!e" ...) ("co"|"contra"|"inv" ...))` with equal non-empty lengths.
pub fn xal_t18_trait_eff_p(slot: Val) -> bool {
    if pairp(slot) {
        if al_truthy(&(xal_xif_proper_list_p(slot))) {
            if (xal_list_len(slot) == 3) {
                if al_truthy(&(xal_t18_eff_kw_p(nth(0, slot)))) {
                    if pairp(nth(1, slot)) {
                        if al_truthy(&(xal_t18_eff_vars_p(nth(1, slot)))) {
                            if al_truthy(&(xal_t15_distinct_p(nth(1, slot), HashMap::new()))) {
                                if al_truthy(&(xal_t18_variances_p(nth(2, slot)))) {
                                    (xal_list_len(nth(1, slot)) == xal_list_len(nth(2, slot)))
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

/// True when one method effect entry is `"!pure"`, a valid capability string, or a declared trait effect parameter.
pub fn xal_t18_method_eff_ok_p(e: Val, eparams: XalStrlist) -> bool {
    if stringp(e) {
        if (e == "!pure") {
            true
        } else {
            al_or(xal_t18_cap_str_p(e), || xal_t15_member_p(e, eparams))
        }
    } else {
        None
    }
}

/// Validates a `__xa_trait_meta2` method's effect list against the trait's declared effect parameters.
pub fn xal_t18_method_effs_p(es: Val, eparams: XalStrlist) -> bool {
    if es.is_none() {
        true
    } else if (!pairp(es)) {
        None
    } else if al_truthy(&(xal_t18_method_eff_ok_p(head(es), eparams))) {
        xal_t18_method_effs_p(tail(es), eparams)
    } else {
        None
    }
}

/// Validates one slot-4 variable entry of `__xa_impl_meta2`, rejecting `"!e"` effect params and `":where"` keywords.
pub fn xal_t18_ivar_entry_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if (al_truthy(&(xal_t15_str_p(head(xs)))) &&
        (!(al_at(head(xs), 0) == 33)) &&
        (!(al_at(head(xs), 0) == 58))) {
        xal_t18_ivar_entry_p(tail(xs))
    } else {
        None
    }
}

/// Validates a normal-form effect list in `impl_meta2` index 6: strictly ascending valid capability or listed param strings, no `"!pure"`.
pub fn xal_t18_eff_norm_list_p(xs: Val, eparams: XalStrlist, prev: Option<String>) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else {
        let s = head(xs);
        if stringp(s) {
            if al_truthy(&(al_or(xal_t18_cap_str_p(s), || xal_t15_member_p(s, eparams)))) {
                if al_truthy(&((if prev.is_none() { true } else { xal_t18_str_lt_p(prev, s) }))) {
                    xal_t18_eff_norm_list_p(tail(xs), eparams, s)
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

/// Validates one effect argument `E` in `impl_meta2` index 6: either a normal-form list or a bare listed `"!e"` string.
pub fn xal_t18_eff_arg_p(e: Val, eparams: XalStrlist) -> bool {
    if stringp(e) {
        xal_t15_member_p(e, eparams)
    } else if e.is_none() {
        true
    } else if (pairp(e) && al_truthy(&(xal_xif_proper_list_p(e)))) {
        xal_t18_eff_norm_list_p(e, eparams, None)
    } else {
        None
    }
}

/// Validates a proper list of effect arguments in `impl_meta2` index 6.
pub fn xal_t18_eff_args_p(es: Val, eparams: XalStrlist) -> bool {
    if es.is_none() {
        true
    } else if (!pairp(es)) {
        None
    } else if al_truthy(&(xal_t18_eff_arg_p(head(es), eparams))) {
        xal_t18_eff_args_p(tail(es), eparams)
    } else {
        None
    }
}

/// Records any listed effect parameters appearing in a validated effect argument `e` into `det`.
pub fn xal_t18_collect_det(e: Val, eparams: XalStrlist, det: XalStrset) -> XalStrset {
    if e.is_none() {
        det
    } else if stringp(e) {
        if al_truthy(&(xal_t15_member_p(e, eparams))) {
            map_put(det, e, true)
        } else {
            det
        }
    } else if pairp(e) {
        let d1 = if (stringp(head(e)) && al_truthy(&(xal_t15_member_p(head(e), eparams)))) {
            map_put(det, head(e), true)
        } else {
            det
        };
        xal_t18_collect_det(tail(e), eparams, d1)
    } else {
        det
    }
}

/// Validates the effect-argument tail of one `:where` constraint in `impl_meta2` index 6 and tracks determined params.
pub fn xal_t18_cons_effs_p(es: Val, eparams: XalStrlist, det: XalStrset) -> Val {
    if es.is_none() {
        cons(true, det)
    } else if (!pairp(es)) {
        None
    } else if al_truthy(&(xal_t18_eff_arg_p(head(es), eparams))) {
        xal_t18_cons_effs_p(tail(es), eparams, xal_t18_collect_det(head(es), eparams, det))
    } else {
        None
    }
}

/// Validates the type-argument prefix and effect-argument tail of one `:where` constraint in `impl_meta2` index 6.
pub fn xal_t18_cons_args_p(args: Val, ivars: XalStrlist, eparams: XalStrlist, ntys: i64, det: XalStrset) -> Val {
    if args.is_none() {
        if (ntys > 0) {
            cons(true, det)
        } else {
            None
        }
    } else if (!pairp(args)) {
        None
    } else if (stringp(head(args)) && (head(args).len() > 0) && (!(al_at(head(args), 0) == 33))) {
        if ((head(args) == string_downcase(head(args))) &&
            (al_truthy(&(xal_t15_member_p(head(args), ivars))) || (al_at(head(args), 0) == 40))) {
            xal_t18_cons_args_p(tail(args), ivars, eparams, al_wrap((ntys + 1)), det)
        } else {
            None
        }
    } else if (ntys > 0) {
        xal_t18_cons_effs_p(args, eparams, det)
    } else {
        None
    }
}

/// Validates all `:where` constraints in `impl_meta2` index 6, returning `(cons t det-set)` or nil.
pub fn xal_t18_cons_list_p(cs: Val, ivars: XalStrlist, eparams: XalStrlist, det: XalStrset) -> Val {
    if cs.is_none() {
        cons(true, det)
    } else if (!pairp(cs)) {
        None
    } else {
        let c = head(cs);
        if (pairp(c) &&
            al_truthy(&(xal_xif_proper_list_p(c))) &&
            al_truthy(&(xal_t15_name_p(head(c)))) &&
            pairp(tail(c))) {
            let r = xal_t18_cons_args_p(tail(c), ivars, eparams, 0, det);
            if r.is_none() {
                None
            } else {
                xal_t18_cons_list_p(tail(cs), ivars, eparams, tail(r))
            }
        } else {
            None
        }
    }
}

/// Checks the determination rule: every listed effect parameter appears in `det`.
pub fn xal_t18_all_det_p(eparams: XalStrlist, det: XalStrset) -> bool {
    if eparams.is_none() {
        true
    } else if det.contains_key(head(eparams)) {
        xal_t18_all_det_p(tail(eparams), det)
    } else {
        None
    }
}

/// Validates index 6 of `__xa_impl_meta2`: `(:eff ("!e" ...) (E1 ...) (("<trait>" "<tyarg>" ... E ...) ...))`.
pub fn xal_t18_impl_eff_p(slot: Val, ivars: XalStrlist) -> bool {
    if pairp(slot) {
        if al_truthy(&(xal_xif_proper_list_p(slot))) {
            if (xal_list_len(slot) == 4) {
                if al_truthy(&(xal_t18_eff_kw_p(nth(0, slot)))) {
                    if al_truthy(&(xal_t18_eff_vars_p(nth(1, slot)))) {
                        if al_truthy(&(xal_t15_distinct_p(nth(1, slot), HashMap::new()))) {
                            if (pairp(nth(1, slot)) || pairp(nth(2, slot))) {
                                if al_truthy(&(xal_t18_eff_args_p(nth(2, slot), nth(1, slot)))) {
                                    {
                                        let r = xal_t18_cons_list_p(nth(3, slot), ivars, nth(1, slot), HashMap::new());
                                        (if (!r.is_none()) { xal_t18_all_det_p(nth(1, slot), tail(r)) } else { None })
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

/// True when a parsed XIF1 metadata text is a 9-element `__xa_trait_meta2` or 7-element `__xa_impl_meta2`.
pub fn xal_t18_meta_needs_marker_p(m: String) -> bool {
    let h = xal_t15_meta_head(m);
    if (!((h == "__xa_trait_meta2") || (h == "__xa_impl_meta2"))) {
        None
    } else {
        let r = try_parse_lisp(m);
        if (!(al_eq(al_at(r, 0), sym("ok")) && pairp(al_at(r, 1)) && pairp(head(al_at(r, 1))))) {
            None
        } else {
            let n = xal_list_len(head(al_at(r, 1)));
            (((h == "__xa_trait_meta2") && (n == 9)) || ((h == "__xa_impl_meta2") && (n == 7)))
        }
    }
}

/// Scans one interface's metadata list to verify whether any record requires the `t18` feature marker.
pub fn xal_t18_metas_need_marker_p(ms: XalStrlist) -> bool {
    if ms.is_none() {
        None
    } else if al_truthy(&(xal_t18_meta_needs_marker_p(head(ms)))) {
        true
    } else {
        xal_t18_metas_need_marker_p(tail(ms))
    }
}

/// Interface-level gate: 9-element `trait2` and 7-element `impl2` records are accepted only with `(__xa_xif_feat "t18")`.
pub fn xal_t18_iface_meta_ok_p(metas: XalStrlist) -> bool {
    if al_truthy(&(xal_t15_member_p("(__xa_xif_feat \"t18\")", metas))) {
        true
    } else {
        (!al_truthy(&(xal_t18_metas_need_marker_p(metas))))
    }
}

/// True for a `!`-prefixed effect symbol allowed inside a list effect argument (valid cap or effect var, not `!pure`).
pub fn xal_t18_eff_list_sym_p(x: Val) -> bool {
    if symbolp(x) {
        if (!x.is_none()) {
            {
                let raw = x.to_string();
                if (raw.len() >= 2) {
                    if (al_at(raw, 0) == 33) {
                        if (string_find(raw, "/", 0) < 0) {
                            {
                                let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                                ((!(low == "pure")) && ((!(low == "unique")) && (!al_truthy(&(xal_t18_fbip_base_p(low))))))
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
            None
        }
    } else {
        None
    }
}

/// True for a non-empty proper list of effect symbols such as `(!io !fs)` in a stub constraint header.
pub fn xal_t18_hdr_eff_list_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t18_eff_list_sym_p(head(xs)))) {
        xal_t18_hdr_eff_list_p(tail(xs))
    } else {
        None
    }
}

/// Validates arguments of a parenthesized generic header entry, allowing list effect args like `(!io !fs)`.
pub fn xal_t18_hdr_entry_args_p(xs: Val) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if ((symbolp(head(xs)) && (!head(xs).is_none())) ||
        (pairp(head(xs)) &&
            al_truthy(&(xal_xif_proper_list_p(head(xs)))) &&
            al_truthy(&(xal_t18_hdr_eff_list_p(head(xs)))))) {
        xal_t18_hdr_entry_args_p(tail(xs))
    } else {
        None
    }
}

/// True for the `dyn` type head symbol in an XIF1 signature stub.
pub fn xal_t18_dyn_head_p(h: Val) -> bool {
    (symbolp(h) && ((!h.is_none()) && (string_downcase(h.to_string()) == "dyn")))
}

/// True for a plain trait or associated-type name symbol (non-nil, not `t`, no leading `:`, `!`, or space).
pub fn xal_t18_trait_sym_p(x: Val) -> bool {
    if symbolp(x) {
        if (!x.is_none()) {
            if (!(al_eq(x, true))) {
                {
                    let s = x.to_string();
                    (
                        (s.len() > 0) &&
                        ((!(al_at(s, 0) == 58)) && ((!(al_at(s, 0) == 33)) && (!(al_at(s, 0) == 32))))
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
}

/// True for one effect symbol inside `(dyn ...)`, rejecting `!dyn`, `!unique`, FBIP bases, and `!pure` in lists.
pub fn xal_t18_dyn_eff_sym_p(x: Val, allow_pure: bool) -> bool {
    if symbolp(x) {
        if (!x.is_none()) {
            {
                let raw = x.to_string();
                if (raw.len() >= 2) {
                    if (al_at(raw, 0) == 33) {
                        if (string_find(raw, "/", 0) < 0) {
                            {
                                let low = string_downcase((&raw[1..raw.len()] /* approximate: byte-string sub, panics off a UTF-8 boundary */));
                                if (low == "pure") {
                                    allow_pure
                                } else if ((low == "dyn") || (low == "unique") || al_truthy(&(xal_t18_fbip_base_p(low)))) {
                                    None
                                } else {
                                    true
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
        } else {
            None
        }
    } else {
        None
    }
}

/// True for a non-empty proper list of distinct valid `dyn` effect symbols (e.g. `(!fs)` or `(!fs !io)`).
pub fn xal_t18_dyn_eff_list_p(xs: Val, seen: XalStrset) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t18_dyn_eff_sym_p(head(xs), None))) {
        let k = string_downcase(head(xs).to_string());
        if seen.contains_key(k) {
            None
        } else {
            xal_t18_dyn_eff_list_p(tail(xs), map_put(seen, k, true))
        }
    } else {
        None
    }
}

/// True for one effect argument in a `(dyn (<trait> <E> ...))` type: `!pure`, `!cap`/`!e`, or `(!c ...)`.
pub fn xal_t18_dyn_eff_arg_p(x: Val) -> bool {
    al_or(
        xal_t18_dyn_eff_sym_p(x, true),
        || if pairp(x) {
            if al_truthy(&(xal_xif_proper_list_p(x))) {
                xal_t18_dyn_eff_list_p(x, HashMap::new())
            } else {
                None
            }
        } else {
            None
        }
    )
}

/// True for an associated-type binding `(= (<Assoc>) T)` inside a `(dyn ...)` spec.
pub fn xal_t18_dyn_assoc_p(x: Val) -> bool {
    if pairp(x) {
        if al_truthy(&(xal_xif_proper_list_p(x))) {
            if (xal_list_len(x) == 3) {
                if symbolp(nth(0, x)) {
                    if (!((nth(0, x)).is_none())) {
                        if ((nth(0, x)).to_string() == "=") {
                            if pairp(nth(1, x)) {
                                if al_truthy(&(xal_xif_proper_list_p(nth(1, x)))) {
                                    if (xal_list_len(nth(1, x)) == 1) {
                                        if al_truthy(&(xal_t18_trait_sym_p(head(nth(1, x))))) {
                                            (!((nth(2, x)).is_none()))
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

/// Validates the tail `<E> ... (= (<A>) T) ...` of a `(dyn (<trait> ...))` type with no duplicate associated types.
pub fn xal_t18_dyn_items_p(xs: Val, in_assocs: bool, seen: XalStrset) -> bool {
    if xs.is_none() {
        true
    } else if (!pairp(xs)) {
        None
    } else if al_truthy(&(xal_t18_dyn_assoc_p(head(xs)))) {
        let k = string_downcase((head(nth(1, head(xs)))).to_string());
        if seen.contains_key(k) {
            None
        } else {
            xal_t18_dyn_items_p(tail(xs), true, map_put(seen, k, true))
        }
    } else if ((!al_truthy(&(in_assocs))) && al_truthy(&(xal_t18_dyn_eff_arg_p(head(xs))))) {
        xal_t18_dyn_items_p(tail(xs), None, seen)
    } else {
        None
    }
}

/// Validates a `(dyn <trait>)` or `(dyn (<trait> <E> ... (= (<A>) T) ...))` type in an XIF1 signature stub.
pub fn xal_t18_dyn_type_p(x: Val) -> bool {
    if pairp(x) {
        if al_truthy(&(xal_xif_proper_list_p(x))) {
            if (xal_list_len(x) == 2) {
                if al_truthy(&(xal_t18_dyn_head_p(head(x)))) {
                    {
                        let spec = nth(1, x);
                        al_or(
                            xal_t18_trait_sym_p(spec),
                            || if pairp(spec) {
                                if al_truthy(&(xal_xif_proper_list_p(spec))) {
                                    if al_truthy(&(xal_t18_trait_sym_p(head(spec)))) {
                                        xal_t18_dyn_items_p(tail(spec), None, HashMap::new())
                                    } else {
                                        None
                                    }
                                } else {
                                    None
                                }
                            } else {
                                None
                            }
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
}

/// Pushes every associated-type RHS inside a validated `(dyn ...)` form onto `rem` for nested type checking.
pub fn xal_t18_dyn_push_items(xs: Val, rem: Val) -> Val {
    if (!pairp(xs)) {
        rem
    } else if al_truthy(&(xal_t18_dyn_assoc_p(head(xs)))) {
        xal_t18_dyn_push_items(tail(xs), cons(nth(2, head(xs)), rem))
    } else {
        xal_t18_dyn_push_items(tail(xs), rem)
    }
}

/// Collects nested type expressions from a validated `(dyn ...)` type onto `rem`.
pub fn xal_t18_dyn_push_types(x: Val, rem: Val) -> Val {
    let spec = nth(1, x);
    if pairp(spec) {
        xal_t18_dyn_push_items(tail(spec), rem)
    } else {
        rem
    }
}

/// Positive and negative checks for Wave-T18 Pillar B feature markers, 9-element trait2, and 7-element impl2 records.
pub fn xal_t18_st_meta() -> Option<String> {
    let tr8c = "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s) (\"m\" str)) i64 (\"!io\") nil)) nil nil nil)";
    let tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))";
    let im6 = "(__xa_impl_meta2 \"store\" (\"mem\") ((\"store-get\" \"__xat_impl_store_mem_storez2dget\")) nil nil)";
    let im7c = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))";
    let im7p = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))";
    let im7b = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") (\"!e\") ((\"store\" \"s\" \"!e\"))))";
    let im7m = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\" \"!io\")) ((\"store\" \"s\" (\"!e\")))))";
    let tgen = "(__xa_tgen_meta \"lookup\" t (defun (lookup a !e :where (store a !e)) ((st a) (k str)) -> str !e (let ((v (store-get st k))) (if v v \"\"))) nil (\"store-get\"))";
    let bad = vec![
        "(__xa_xif_feat \"t99\")",
        "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s)) i64 (\"!x\") nil)) nil nil nil)",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"bogus\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\" \"!e\") (\"co\" \"inv\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!x\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!io\") (\"co\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!vec\") (\"co\")))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff () ()))",
        "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s)) str (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\" \"inv\")))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) nil))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"show\" \"s\"))))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\"!e\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\") (\":where\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!io\" \"!fs\")) nil))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!fs\" \"!fs\")) nil))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!pure\")) nil))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil ((\"!x\")) nil))",
        "(__xa_impl_meta2 \"store\" ((cached s)) () ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"z\" (\"!e\")))))",
        "(__xa_impl_meta2 \"store\" (\"disk\") () nil nil (:eff nil nil nil))"
    ];
    if (!(al_truthy(&(xal_xif_valid_meta_p("(__xa_xif_feat \"t15\")"))) &&
        al_truthy(&(xal_xif_valid_meta_p("(__xa_xif_feat \"t18\")"))) &&
        (xal_xif_meta_dup_key("(__xa_xif_feat \"t18\")")).is_none())) {
        "Self-test failed: Wave-T18 feature marker validation or dup key"
    } else if (!(al_truthy(&(xal_xif_valid_meta_p(tr8c))) &&
        al_truthy(&(xal_xif_valid_meta_p(tr9))) &&
        al_truthy(&(xal_xif_valid_meta_p(im6))) &&
        al_truthy(&(xal_xif_valid_meta_p(im7c))) &&
        al_truthy(&(xal_xif_valid_meta_p(im7p))) &&
        al_truthy(&(xal_xif_valid_meta_p(im7b))) &&
        al_truthy(&(xal_xif_valid_meta_p(im7m))) &&
        al_truthy(&(xal_xif_valid_meta_p(tgen))))) {
        "Self-test failed: Wave-T18 rejected a well-formed trait2/impl2/tgen record"
    } else if al_truthy(&(xal_st_any_valid_meta_p(bad))) {
        "Self-test failed: Wave-T18 accepted a malformed meta2 or feature record"
    } else if (!(xal_xif_trait_methods_of(vec![tr9], None) == vec![cons("store-get", "store")])) {
        "Self-test failed: 9-element trait2 members were not collected"
    } else {
        None
    }
}

/// Interface-level marker gating, overlap invariance over index 6, `:where` list effect args, and `(dyn ...)` stubs.
pub fn xal_t18_st_iface() -> Option<String> {
    let tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))";
    let im6 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil)";
    let im7 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))";
    let xif_ok = bytes_concat(
        vec![
            "XIF1\nM (__xa_xif_feat \"t15\")\nM (__xa_xif_feat \"t18\")\nM ",
            tr9,
            "\nM ",
            im7,
            "\nS lookup 2 (def (lookup a !e) ((st a) (k str)) -> str !e nil)\n"
        ]
    );
    let xif_no_t18_tr = bytes_concat(vec!["XIF1\nM (__xa_xif_feat \"t15\")\nM ", tr9, "\n"]);
    let xif_no_t18_im = bytes_concat(vec!["XIF1\nM (__xa_xif_feat \"t15\")\nM ", im7, "\n"]);
    let imap = map_put(map_put(HashMap::new(), 0, vec![None, vec![im6]]), 1, vec![None, vec![im7]]);
    let paths = vec!["u1.xao", "u2.xao"];
    if al_truthy(&(xal_err_of(xal_xif_parse(xif_ok)))) {
        "Self-test failed: XIF1 rejected a valid Wave-T18 interface with t18 marker"
    } else if (!(al_truthy(&(xal_err_of(xal_xif_parse(xif_no_t18_tr)))) &&
        al_truthy(&(xal_err_of(xal_xif_parse(xif_no_t18_im)))))) {
        "Self-test failed: XIF1 accepted a 9-element trait2 or 7-element impl2 without the t18 marker"
    } else if (!(al_truthy(&(xal_st_has_p(xal_t15_overlap_check(0, 2, imap, paths, None), "overlapping impls of trait store"))))) {
        "Self-test failed: overlap pass failed to detect overlap between 6-element and 7-element impl2"
    } else if (!(al_truthy(&(xal_xif_valid_stub_p(
            "lookup",
            "(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e nil)"
        ))) &&
        al_truthy(&(xal_xif_valid_stub_p(
            "lookup",
            "(def (lookup a :where (Store a (!io !fs))) ((st a) (k str)) -> str (!io !fs) nil)"
        ))) &&
        al_truthy(&(xal_xif_hdr_tparam_p(head(al_at(try_parse_lisp("(Store a (!io !fs))"), 1))))))) {
        "Self-test failed: XIF1 rejected :where effect args in generic stub header"
    } else if (!(al_truthy(&(xal_xif_valid_stub_p(
            "total",
            "(def total ((xs (list (dyn (source (!fs))))) (k str)) -> i64 !fs nil)"
        ))) &&
        al_truthy(&(xal_xif_valid_stub_p("mk", "(def mk () -> (dyn (source !pure)) nil)"))) &&
        al_truthy(&(xal_xif_valid_stub_p(
            "it",
            "(def (it !e) ((x (dyn (m/iter !e (= (item) (record (:k i64))))))) -> i64 !e nil)"
        ))) &&
        al_truthy(&(xal_xif_valid_stub_p("bare", "(def bare ((x (dyn show))) -> str nil)"))) &&
        al_truthy(&(xal_xif_valid_stub_p("param-dyn", "(def param-dyn ((dyn i64)) -> i64 nil)"))))) {
        "Self-test failed: XIF1 rejected a valid (dyn ...) type in a signature stub"
    } else if (al_truthy(&(xal_xif_valid_stub_p("bad1", "(def bad1 ((x (dyn))) -> i64 nil)"))) ||
        al_truthy(&(xal_xif_valid_stub_p("bad2", "(def bad2 ((x (dyn (source !dyn)))) -> i64 nil)"))) ||
        al_truthy(&(xal_xif_valid_stub_p("bad3", "(def bad3 ((x (dyn (source (!pure))))) -> i64 nil)"))) ||
        al_truthy(&(xal_xif_valid_stub_p("bad4", "(def bad4 ((x (dyn (source (= (item) i64) !fs)))) -> i64 nil)"))) ||
        al_truthy(&(xal_xif_valid_stub_p(
            "bad5",
            "(def bad5 ((x (dyn (source (= (item) i64) (= (item) str))))) -> i64 nil)"
        ))) ||
        al_truthy(&(xal_xif_valid_stub_p("bad6", "(def bad6 ((x (dyn (source (= (item) (record (:k))))))) -> i64 nil)")))) {
        "Self-test failed: XIF1 accepted a malformed (dyn ...) type in a signature stub"
    } else {
        None
    }
}

/// Runs all Wave-T18 Pillar B linker self-tests, returning the first failure message or nil.
pub fn xal_run_self_test_t18() -> Option<String> {
    al_or(xal_t18_st_meta(), || xal_t18_st_iface())
}

