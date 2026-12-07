# [Alien pure view (python) | 28 fns, 0 structs | 1 effectful]
from __future__ import annotations
# Alien semantics helpers used below
class _AlSym:  # an Alien symbol: interned by name, so == / is / case compare symbols by name (never equal to a string)
    __slots__ = ("name",)
    def __init__(self, name): self.name = name
    def __repr__(self): return self.name
_al_syms = {}
def sym(s): return _al_syms.setdefault(s, _AlSym(s))
def al_truthy(x): return x is not None and x is not False  # only nil is false (0, "", [] are true)
def al_bool(x): return True if x else None  # Alien predicates return True or None (nil)
def al_num_eq(a, b): return type(a) is type(b) and type(a) in (int, float) and a == b  # =: strict numeric equality (bool != int, int != float)
def al_or(a, b): return a if al_truthy(a) else b()  # Alien `or`: first non-nil operand
def al_eq(a, b):  # eq: identity (integers by value; bool != int, int != float); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    return True if (type(a) is int and type(b) is int and a == b) else None
def al_equal(a, b):  # equal: structural (bool != int, int != float, type-exact dict keys); returns True or None
    if a is b: return True
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if a == b else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_map_get_or(m, k, d):  # preserves nil values when key is present
    if not isinstance(m, dict): raise TypeError("map-get-or: expected map")
    return m[k] if k in m else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# True when a binary object payload is a Wave-T18 `XAO8` object (magic plus the 100-byte header).
def xal_t18c_xao8_p(raw: str) -> bool:
    return (string_eq_at(raw, 0, "XAO8") if (al_len(raw) >= 100) else None)

# XAO8 wire section names in header order: the 20 XAO7 sections, then the borrow-mask sections.
def xal_t18c_xao8_sec_names() -> list[str]:
    return [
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

# Packed `UNIQ_BORROW` map of a decoded object (slot 25), empty for an XAO7 object or an older vector.
def xal_t18c_obj_bexp(obj: list[Any]) -> str:
    if (al_len(obj) > 25):
        return al_at(obj, 25)
    else:
        return ""

# Packed `UNIQ_BORROW_CHECKED` map of a decoded object (slot 26), empty for an XAO7 object or an older vector.
def xal_t18c_obj_bchk(obj: list[Any]) -> str:
    if (al_len(obj) > 26):
        return al_at(obj, 26)
    else:
        return ""

# True when `[pos, end)` is a well-framed `[u32 slen, name, u64 mask]*` borrow table whose every mask fits 60 bits.
def xal_t18c_bor_bin_ok_p(bin: str, pos: int, end: int) -> bool:
    if (pos >= end):
        return al_bool(al_num_eq(pos, end))
    elif (al_wrap((pos + 4)) > end):
        return None
    else:
        slen = bytes_u32_at(bin, pos)
        if ((slen > 268435456) or (slen > al_wrap((end - al_wrap((pos + 4)))))):
            return None
        else:
            vpos = al_wrap((al_wrap((pos + 4)) + slen))
            npos = al_wrap((vpos + 8))
            return (
                (
                    xal_t18c_bor_bin_ok_p(bin, npos, end)
                    if (bytes_u32_at(bin, al_wrap((vpos + 4))) < 268435456)
                    else None
                )
                if (npos <= end)
                else None
            )

# Validates both XAO8 borrow sections given the section start offsets `pv` of the decoder.
def xal_t18c_bor_secs_ok(raw: str, pv: list[Any]) -> bool:
    return (
        xal_t18c_bor_bin_ok_p(raw, al_at(pv, 21), al_at(pv, 22))
        if al_truthy(xal_t18c_bor_bin_ok_p(raw, al_at(pv, 20), al_at(pv, 21)))
        else None
    )

# Packed exported borrow masks of a cached signature summary (slot 11), empty for an older summary.
def xal_t18c_sum_bor(sum_2: list[Any]) -> str:
    if (al_len(sum_2) > 11):
        return al_at(sum_2, 11)
    else:
        return ""

# Reserved capability-map key carrying function `nm`'s borrow mask on the extern channel (no symbol starts with a
# space, so the key never collides with a capability entry).
def xal_t18c_bor_key(nm: str) -> str:
    return (" ?b " + nm)

# Folds one unit's packed borrow masks into the capability map under the reserved borrow keys.
def xal_t18c_merge_bor_loop(bin: str, pos: int, n: int, cmap: XalIntmap) -> XalIntmap:
    if (pos >= n):
        return cmap
    else:
        nm, p1 = xal_read_str_at(bin, pos)
        return xal_t18c_merge_bor_loop(bin, al_wrap((p1 + 8)), n, map_put(cmap, xal_t18c_bor_key(nm), xal_read_u64_at(bin, p1)))

# Folds a unit's packed borrow masks into the extern channel's capability map.
def xal_t18c_merge_bor(bin: str, cmap: XalIntmap) -> XalIntmap:
    if al_num_eq(al_len(bin), 0):
        return cmap
    else:
        return xal_t18c_merge_bor_loop(bin, 0, al_len(bin), cmap)

# Drops a stale borrow mask when a later unit redefines `nm` (mirrors the umap / cmap deletion).
def xal_t18c_del_bor(cmap: XalIntmap, nm: str) -> XalIntmap:
    k = xal_t18c_bor_key(nm)
    if (k in cmap):
        return map_del(cmap, k)
    else:
        return cmap

# Borrow mask the extern channel publishes for `sym`, or 0.
def xal_t18c_bor_of(cmap: XalIntmap, sym_2: str) -> int:
    b = al_map_get_or(cmap, xal_t18c_bor_key(sym_2), 0)
    if (b > 0):
        return b
    else:
        return 0

# True for an exact borrow head token (`&vec`, `&strbuf` ...), never `&rest` or another `&` marker.
def xal_t18c_bor_tok_p(tok: str) -> bool:
    return (
        al_equal(tok, "&vec") or
        (
            al_equal(tok, "&map") or
            (
                al_equal(tok, "&record") or
                (
                    al_equal(tok, "&strbuf") or
                    (
                        al_equal(tok, "&i64-vec") or
                        (
                            al_equal(tok, "&f64-vec") or
                            (al_equal(tok, "&f32-vec") or (al_equal(tok, "&i32-vec") or al_equal(tok, "&u8-vec")))
                        )
                    )
                )
            )
        )
    )

# Signature-scanner step for the current parameter list: sets bit `pc - 1` of the definition's borrow mask (scanner
# state slot 14) for a bare borrow type `(x &strbuf)` (relative depth 3, second token) or a borrow application head
# `(x (&vec T))` (relative depth 4), mirroring the `!` detection; returns the new slot-14 mask.
def xal_t18c_scan_bor_bit(mst: list[Any], rdepth: int, pc: int, is_sym: bool, tok: str) -> int:
    bm0 = al_at(mst, 14)
    k = al_wrap((pc - 1))
    ptok = al_at(mst, 8)
    hit = (
        (
            (
                (
                    (
                        (al_bool(al_num_eq(rdepth, 3)) and al_bool(al_num_eq(ptok, 1))) or
                        (al_bool(al_num_eq(rdepth, 4)) and al_bool(al_num_eq(ptok, 2)))
                    )
                    if al_truthy(xal_t18c_bor_tok_p(tok))
                    else None
                )
                if (k < 60)
                else None
            )
            if (k >= 0)
            else None
        )
        if al_truthy(is_sym)
        else None
    )
    if (al_truthy(hit) and al_num_eq((bm0 & al_wrap((1 << (k & 63)))), 0)):
        return (bm0 | al_wrap((1 << (k & 63))))
    else:
        return bm0

# Adds the borrow masks of a closing `(module ...)` block's exported definitions (qualified `<mod>/<name>`) to the
# unit's exported borrow map; `mdefs` holds `(vec kind name arity umask cmask bmask)` entries.
def xal_t18c_mod_bor(cur_mod: str, mexp: XalStrset, mdefs: list[Any], bmap: XalIntmap) -> XalIntmap:
    if (mdefs is None):
        return bmap
    else:
        ent = head(mdefs)
        raw = al_at(ent, 1)
        bm = (al_at(ent, 5) if (al_len(ent) > 5) else 0)
        is_exp = (al_bool((raw in mexp)) or (al_bool(("*" in mexp)) or al_bool((":all" in mexp))))
        return xal_t18c_mod_bor(cur_mod, mexp, tail(mdefs), (
            map_put(bmap, (cur_mod + "/" + raw), bm)
            if (al_num_eq(al_at(ent, 0), 1) and al_truthy(is_exp) and (bm > 0))
            else bmap
        ))

# Two definers of one COMDAT symbol must publish the same borrow mask for its function `fn`.
def xal_t18c_comdat_bor_agree_p(fn: str, a: list[Any], b: list[Any]) -> bool:
    return al_equal(xal_unpack_u64_map(xal_t18c_obj_bexp(a)).get(fn), xal_unpack_u64_map(xal_t18c_obj_bexp(b)).get(fn))

# Union of every object's exported borrow masks (name -> mask; COMDAT definers agree by `xal-check-dup-syms`).
def xal_t18c_all_bexp(iobjs: list[XalIdxobjpair], mp: XalIntmap) -> XalIntmap:
    if (iobjs is None):
        return mp
    else:
        be = xal_t18c_obj_bexp(tail(head(iobjs)))
        return xal_t18c_all_bexp(tail(iobjs), (mp if al_num_eq(al_len(be), 0) else xal_unpack_u64_map_loop(be, 0, al_len(be), mp)))

# Checks one caller's checked borrow masks for the functions it calls directly (`refs`): every bit must be published by
# the callee, else the caller lent a `!T` value to a parameter that may now consume or retain it. A checked name the
# caller never calls (a constrained generic its own Pass B instantiated, an interface stub it only imported) owns no
# cross-unit call to protect, exactly as `xal-check-obj-uniq-rels` only checks relocated callees.
def xal_t18c_chk_bchk(ks: list[str], bchk: XalIntmap, all_bexp: XalIntmap, refs: XalIntmap) -> Any:
    if (ks is None):
        return None
    else:
        fn = head(ks)
        want = bchk.get(fn)
        have = al_map_get_or(all_bexp, fn, 0)
        if ((want > 0) and (fn in refs) and (not al_num_eq((want & have), want))):
            return ("Link error: cross-unit &borrow contract mismatch for " + fn)
        else:
            return xal_t18c_chk_bchk(tail(ks), bchk, all_bexp, refs)

# Set of function names an object's external relocations call (`xfn:` / `xa_fn_` symbols, with and without a `$u`
# unchecked-entry suffix), read from its packed rel-syms table.
def xal_t18c_rel_fns(rbin: str, pos: int, n: int, acc: XalIntmap) -> XalIntmap:
    if (pos >= n):
        return acc
    else:
        sym_2, npos = xal_read_str_at(rbin, pos)
        pr = xal_parse_rel_sym(sym_2)
        return xal_t18c_rel_fns(rbin, npos, n, (
            (
                lambda a1:
                    (map_put(a1, al_at(pr, 2), 1) if al_truthy(al_at(pr, 2)) else a1)
            )(map_put(acc, al_at(pr, 1), 1))
            if (al_truthy(pr) and al_eq(al_at(pr, 0), sym("fn")))
            else acc
        ))

# Verifies every object's `UNIQ_BORROW_CHECKED` map against the published borrow masks.
def xal_t18c_verify_bor_loop(iobjs: list[XalIdxobjpair], all_bexp: XalIntmap) -> Any:
    if (iobjs is None):
        return None
    else:
        obj = tail(head(iobjs))
        bchk = xal_unpack_u64_map(xal_t18c_obj_bchk(obj))
        err = (
            None
            if al_num_eq(al_len(bchk), 0)
            else xal_t18c_chk_bchk(map_keys(bchk), bchk, all_bexp, xal_t18c_rel_fns(al_at(obj, 13), 0, al_len(al_at(obj, 13)), {}))
        )
        if al_truthy(err):
            return err
        else:
            return xal_t18c_verify_bor_loop(tail(iobjs), all_bexp)

# Link-time borrow contract check, run next to `xal-verify-uniq-links`: iterates every caller's checked borrow map
# unconditionally (also when no unit publishes any borrow mask). Returns an error string or nil.
def xal_verify_borrow_links(iobjs: list[XalIdxobjpair]) -> Any:
    return xal_t18c_verify_bor_loop(iobjs, xal_t18c_all_bexp(iobjs, {}))

# XAO1 text of a one-function self-test object `id` defining `fn` (and calling `callee` when non-empty), with extra
# metadata `meta` lines before END.
def xal_t18c_st_obj(id: str, fn: str, callee: str, meta: str) -> str:
    return bytes_concat(
        [
            "XAO1 ",
            id,
            "\nINIT NONE\n",
            (
                "TEXT_LEN 1\nTEXT_HEX c3\n"
                if al_num_eq(al_len(callee), 0)
                else "TEXT_LEN 5\nTEXT_HEX e800000000\n"
            ),
            "TEXT_DEF xfn:",
            fn,
            " 0\n",
            ("" if al_num_eq(al_len(callee), 0) else ("TEXT_REL32 1 xfn:" + callee + "\n")),
            "GDATA_LEN 0\nGDATA_HEX \nCDATA_LEN 0\nCDATA_HEX \n",
            meta,
            "END\n"
        ]
    )

# Parses and re-encodes a self-test object through the binary wire format: (vec obj wire-bytes) or an error string.
def xal_t18c_st_wire(text: str) -> Any:
    o, e = xal_parse_xao1(text)
    if al_truthy(e):
        return ("Self-test failed: t18c XAO1 parse: " + e)
    else:
        w = xal_encode_xao2(o)
        o2, e2 = xal_decode_xao2(w)
        if al_truthy(e2):
            return ("Self-test failed: t18c XAO decode: " + e2)
        else:
            return [o2, w]

# Wave-T18 borrow-mask linker checks over objects: XAO8 only with borrows, XAO7 decoding with empty borrow slots,
# XAO1 round trip, the unconditional checked-map verification and the COMDAT borrow comparison. nil or an error.
def xal_st_t18c_obj_checks() -> Any:
    rc = xal_t18c_st_wire(xal_t18c_st_obj("o_b1_", "rd", "", "UNIQ_BORROW rd 1\n"))
    rn = xal_t18c_st_wire(xal_t18c_st_obj("o_b2_", "rd", "", ""))
    rk = xal_t18c_st_wire(xal_t18c_st_obj("o_b3_", "main", "rd", "UNIQ_BORROW_CHECKED rd 1\n"))
    rd1 = xal_t18c_st_wire(xal_t18c_st_obj("o_d1_", "__xat_f", "", "UNIQ_BORROW __xat_f 1\nCAP_EXPORT __xat_gid:__xat_f 7\n"))
    rd2 = xal_t18c_st_wire(xal_t18c_st_obj("o_d2_", "__xat_f", "", "CAP_EXPORT __xat_gid:__xat_f 7\n"))
    if stringp(rc):
        return rc
    elif stringp(rn):
        return rn
    elif stringp(rk):
        return rk
    elif stringp(rd1):
        return rd1
    elif stringp(rd2):
        return rd2
    elif (not al_truthy(string_eq_at(al_at(rc, 1), 0, "XAO8"))):
        return "Self-test failed: t18c borrowing object not encoded as XAO8"
    elif (not al_truthy(string_eq_at(al_at(rn, 1), 0, "XAO7"))):
        return "Self-test failed: t18c borrow-free object not encoded as XAO7"
    elif (not (al_equal(xal_t18c_obj_bexp(al_at(rn, 0)), "") and
        al_equal(xal_t18c_obj_bchk(al_at(rn, 0)), ""))):
        return "Self-test failed: t18c XAO7 object did not decode with empty borrow slots"
    elif (not al_equal((xal_unpack_u64_map(xal_t18c_obj_bexp(al_at(rc, 0)))).get("rd"), 1)):
        return "Self-test failed: t18c XAO8 bexp slot lost"
    elif (string_find(xal_serialize_xao1(al_at(rk, 0)), "UNIQ_BORROW_CHECKED rd 1\n", 0) < 0):
        return "Self-test failed: t18c UNIQ_BORROW_CHECKED missing from XAO1 serialization"
    elif al_truthy(xal_verify_borrow_links(xal_idx_list([al_at(rc, 0), al_at(rk, 0)], 0, None))):
        return "Self-test failed: t18c valid borrow link rejected"
    elif (not al_equal(xal_verify_borrow_links(xal_idx_list([al_at(rn, 0), al_at(rk, 0)], 0, None)), "Link error: cross-unit &borrow contract mismatch for rd")):
        return "Self-test failed: t18c stale callee borrow mask not rejected (no unit exports any mask)"
    elif (xal_check_dup_syms(xal_idx_list([al_at(rd1, 0), al_at(rd2, 0)], 0, None)) is None):
        return "Self-test failed: t18c COMDAT duplicates with different borrow masks were folded"
    elif al_truthy(xal_check_dup_syms(xal_idx_list([al_at(rd1, 0), al_at(rd1, 0)], 0, None))):
        return "Self-test failed: t18c identical COMDAT borrow masks rejected"
    else:
        return None

# Source with a 61-parameter function whose only borrow is parameter 60 (never published).
def xal_t18c_st_p60_src(i: int, acc: str) -> str:
    if (i >= 60):
        return ("(def wide (" + acc + " (z &strbuf)) -> i64 0)\n")
    else:
        return xal_t18c_st_p60_src(al_wrap((i + 1)), (acc + " (p" + str(i) + " i64)"))

# Wave-T18 signature-scan and extern-channel checks: the scanner publishes borrow masks (summary slot 11, also in a
# module), never one for a parameter at index 60, the warm XSG8 cache keeps slot 11, and the extern value carries
# `(arity umask cmask . bmask)`.
def xal_st_t18c_sig_checks() -> Any:
    h = "0123456789abcdef0123456789abcdef0123456789abcdef0123456789abcdef"
    src = "(def rd ((a i64) (v (&vec i64)) (s &strbuf) (w !vec)) -> i64 (len v))\n(def plain ((xs &rest)) 0)\n"
    sum_2 = xal_scan_summary(src, al_len(src), 1, h)
    bm = xal_unpack_u64_map(xal_t18c_sum_bor(sum_2))
    um = xal_unpack_u64_map(al_at(sum_2, 8))
    msrc = "(module mb (export rd) (def rd ((v (&map str i64))) -> i64 0) (def hid ((v &u8-vec)) -> i64 0))\n"
    mbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(msrc, al_len(msrc), 1, h)))
    wsrc = xal_t18c_st_p60_src(0, "")
    wbm = xal_unpack_u64_map(xal_t18c_sum_bor(xal_scan_summary(wsrc, al_len(wsrc), 1, h)))
    blob = xal_enc_sig_entries(["u.aln"], map_put({}, "u.aln", sum_2), [bytes_u32(1), "XSG8"])
    warm = (xal_dec_sig_entries(blob, 8, al_len(blob), 1, {})).get("u.aln")
    cm = xal_t18c_merge_bor(xal_t18c_sum_bor(sum_2), {})
    ev = xal_ext_sig_val("rd", 4, um, cm)
    if (not al_equal(bm.get("rd"), 6)):
        return ("Self-test failed: t18c scanner borrow mask for rd: " + str(bm.get("rd")))
    elif ("plain" in bm):
        return "Self-test failed: t18c scanner took &rest for a borrow"
    elif (not al_equal(um.get("rd"), 8)):
        return "Self-test failed: t18c scanner unique mask changed by borrows"
    elif (not (al_equal(mbm.get("mb/rd"), 1) and (not ("mb/hid" in mbm)))):
        return "Self-test failed: t18c module borrow masks"
    elif ("wide" in wbm):
        return "Self-test failed: t18c borrow at parameter index 60 was published"
    elif (not al_equal(xal_t18c_sum_bor(warm), xal_t18c_sum_bor(sum_2))):
        return "Self-test failed: t18c warm sig cache lost bor-bin"
    elif (not al_equal(ev, cons(4, cons(8, cons(0, 6))))):
        return ("Self-test failed: t18c extern value " + str(ev))
    elif (not al_equal(xal_format_externs([cons("rd", ev)]), "((\"rd\" 4 8 0 . 6))\n")):
        return ("Self-test failed: t18c extern format " + xal_format_externs([cons("rd", ev)]))
    else:
        return None

# Every Wave-T18 borrow-mask linker self-test.
def xal_st_t18c_borrow_checks() -> Any:
    return al_or(xal_st_t18c_obj_checks(), lambda: xal_st_t18c_sig_checks())

# Real two-unit XIF1 / XAO builds with borrows (x86-64): a `&` helper exported from one unit is lent a `!vec` and a
# `!strbuf` from another, which updates both in place afterwards; a constrained generic with a `&` parameter, which
# the caller instantiates itself, links; a borrow escape and a sibling update of a lent variable are rejected.
# !caps: (!io !fs !exec !actors !try)
def xal_st_t18c_xif(comp: str):
    return al_or(
        xal_st_xif_build(
            comp,
            "cross-unit &borrow lend",
            [
                "(def rd ((v (&vec i64))) -> i64 (len v)) (def rd2 ((a i64) (s &strbuf)) -> i64 (fx+ a (strbuf-len s)))",
                "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd v)) ((w (!vec i64)) (vec-set v 0 40))\n                  ((s !strbuf) (strbuf-push-str! (strbuf-new 4) \"ab\")) (m (rd2 1 s))\n                  ((s2 !strbuf) (strbuf-push-str! s \"c\")))\n             (fx+ (fx+ n (at w 0)) (fx+ m (strbuf-len s2)))))"
            ],
            "49",
            None
        ),
        lambda: al_or(
            xal_st_xif_build(
                comp,
                "cross-unit &borrow sibling update",
                [
                    "(def rd2 ((v (&vec i64)) (w (vec i64))) -> i64 (fx+ (len v) (len w)))",
                    "(def main () -> i64 (let (((v (!vec i64)) (vec 1 2))) (rd2 v (vec-set v 0 9))))"
                ],
                "cannot consume borrowed unique variable v in sibling argument",
                True
            ),
            lambda: al_or(
                xal_st_xif_build(
                    comp,
                    "cross-unit &borrow constrained generic",
                    [
                        "(trait (Tag a) (tag ((x a)) -> i64)) (impl (Tag i64) (def tag ((x i64)) -> i64 x))\n             (def (rd (a Tag)) ((x a) (v (&vec i64))) -> i64 (+ (tag x) (len v)))\n             (def u1-call () -> i64\n               (let* (((v (!vec i64)) (vec 1 2)) (n (rd 5 v)) ((v2 (!vec i64)) (vec-set v 0 10))) (+ n (at v2 0))))",
                        "(def main () -> i64\n           (let* (((v (!vec i64)) (vec 1 2 3)) (n (rd 7 v)) ((v2 (!vec i64)) (vec-set v 0 20)))\n             (+ (u1-call) (+ n (at v2 0)))))"
                    ],
                    "47",
                    None
                ),
                lambda: xal_st_xif_build(
                    comp,
                    "cross-unit &borrow escape",
                    ["(def keep ((v (&vec i64))) -> (vec i64) v)", "(def main () -> i64 (len (keep (vec 1))))"],
                    "Borrow error: borrowed parameter v of keep cannot be returned",
                    True
                )
            )
        )
    )

