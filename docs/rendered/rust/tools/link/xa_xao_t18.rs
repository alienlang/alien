// [Alien pure view (rust) | 28 fns, 0 structs | 1 effectful]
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

