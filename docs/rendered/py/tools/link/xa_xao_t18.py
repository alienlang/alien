# [Alien pure view (python) | 71 fns, 0 structs | 1 effectful]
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
def al_equal(a, b):  # equal: structural (bool != int, int != float, NaN != NaN, type-exact dict keys); returns True or None
    if (a is None or a is False) and (b is None or b is False): return True
    if type(a) is not type(b): return None
    if type(a) is float: return True if a == b else None
    if isinstance(a, (list, tuple)): return True if len(a) == len(b) and all(al_equal(x, y) is True for x, y in zip(a, b)) else None
    if isinstance(a, dict):
        if len(a) != len(b): return None
        bm = {(type(bk), bk): (bk, bv) for bk, bv in b.items()}
        for k, v in a.items():
            hit = bm.get((type(k), k))
            if hit is None or al_equal(k, hit[0]) is not True or al_equal(v, hit[1]) is not True: return None
        return True
    if hasattr(a, "__dataclass_fields__"): return True if all(al_equal(getattr(a, f), getattr(b, f)) is True for f in a.__dataclass_fields__) else None
    return True if (a is b or a == b) else None
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: nil -> 0, strings are byte strings (UTF-8 length), vectors/lists by element count
    return 0 if v is None else (len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v))
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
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

# True for the exact XIF1 feature markers accepted by the Wave-T21 linker: t15, t18, and t21.
def xal_t18_feat_marker_p(m: str) -> bool:
    return (
        al_equal(m, "(__xa_xif_feat \"t15\")") or
        (al_equal(m, "(__xa_xif_feat \"t18\")") or al_equal(m, "(__xa_xif_feat \"t21\")"))
    )

# Whitelist of valid capability base names, mirroring `xa-cap-name-valid-p` in src/xa_comp_mac_struct.aln.
def xal_t18_cap_base_p(low: str) -> bool:
    return (
        al_equal(low, "io") or
        (
            al_equal(low, "fs-ro") or
            (
                al_equal(low, "fs-rw") or
                (
                    al_equal(low, "fs") or
                    (
                        al_equal(low, "net") or
                        (
                            al_equal(low, "exec") or
                            (
                                al_equal(low, "actors") or
                                (
                                    al_equal(low, "jit") or
                                    (al_equal(low, "try") or (al_equal(low, "dyn") or al_equal(low, "ffi")))
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# FBIP-capable container base names, mirroring `xa-type-fbip-base-p` in src/xa_comp_mac.aln.
def xal_t18_fbip_base_p(low: str) -> bool:
    return (
        al_equal(low, "strbuf") or
        (
            al_equal(low, "vec") or
            (
                al_equal(low, "map") or
                (
                    al_equal(low, "i64-vec") or
                    (
                        al_equal(low, "f64-vec") or
                        (al_equal(low, "f32-vec") or (al_equal(low, "i32-vec") or al_equal(low, "u8-vec")))
                    )
                )
            )
        )
    )

# True for a lowercase `"!cap"` capability string (excluding `!pure` and effect variables).
def xal_t18_cap_str_p(x) -> bool:
    return (
        (
            (
                (xal_t18_cap_base_p(al_sub(x, 1, al_len(x))) if al_equal(x, string_downcase(x)) else None)
                if al_num_eq(al_at(x, 0), 33)
                else None
            )
            if (al_len(x) >= 2)
            else None
        )
        if stringp(x)
        else None
    )

# True for a valid lowercase `"!e"` effect variable string (not pure, unique, a capability, or an FBIP base).
def xal_t18_eff_var_str_p(x) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                lambda low:
                                    (
                                        al_bool((not al_equal(low, "pure"))) and
                                        (
                                            al_bool((not al_equal(low, "unique"))) and
                                            (
                                                al_bool((not al_truthy(xal_t18_cap_base_p(low)))) and
                                                al_bool((not al_truthy(xal_t18_fbip_base_p(low))))
                                            )
                                        )
                                    )
                            )(al_sub(x, 1, al_len(x)))
                            if (string_find(x, " ", 0) < 0)
                            else None
                        )
                        if (string_find(x, "/", 0) < 0)
                        else None
                    )
                    if al_equal(x, string_downcase(x))
                    else None
                )
                if al_num_eq(al_at(x, 0), 33)
                else None
            )
            if (al_len(x) >= 2)
            else None
        )
        if stringp(x)
        else None
    )

# True for a proper list of valid effect variable strings.
def xal_t18_eff_vars_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy(xal_t18_eff_var_str_p(head(xs))):
        return xal_t18_eff_vars_p(tail(xs))
    else:
        return None

# True for one valid effect-parameter variance string (`"co"`, `"contra"`, or `"inv"`).
def xal_t18_variance_p(x) -> bool:
    return (stringp(x) and (al_equal(x, "co") or (al_equal(x, "contra") or al_equal(x, "inv"))))

# True for a proper list of valid variance strings.
def xal_t18_variances_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy(xal_t18_variance_p(head(xs))):
        return xal_t18_variances_p(tail(xs))
    else:
        return None

# Byte-order strict less-than comparison helper on two strings starting at index `i`.
def xal_t18_str_lt_at(a: str, b: str, i: int, na: int, nb: int) -> bool:
    if ((i >= na) and (i >= nb)):
        return None
    elif (i >= na):
        return True
    elif (i >= nb):
        return None
    elif (al_at(a, i) < al_at(b, i)):
        return True
    elif (al_at(a, i) > al_at(b, i)):
        return None
    else:
        return xal_t18_str_lt_at(a, b, al_wrap((i + 1)), na, nb)

# Strict byte-value ordering on strings for checking normal-form sorted, deduplicated effect lists.
def xal_t18_str_lt_p(a: str, b: str) -> bool:
    return xal_t18_str_lt_at(a, b, 0, al_len(a), al_len(b))

# True for the `:eff` keyword symbol heading a Wave-T18 trait2 or impl2 effect slot.
def xal_t18_eff_kw_p(x) -> bool:
    return (symbolp(x) and (al_bool((not (x is None))) and al_equal(string_downcase(str(x)), ":eff")))

# Validates index 8 of `__xa_trait_meta2`: `(:eff ("!e" ...) ("co"|"contra"|"inv" ...))` with equal non-empty lengths.
def xal_t18_trait_eff_p(slot) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool(al_num_eq(xal_list_len(nth(1, slot)), xal_list_len(nth(2, slot))))
                                    if al_truthy(xal_t18_variances_p(nth(2, slot)))
                                    else None
                                )
                                if al_truthy(xal_t15_distinct_p(nth(1, slot), {}))
                                else None
                            )
                            if al_truthy(xal_t18_eff_vars_p(nth(1, slot)))
                            else None
                        )
                        if pairp(nth(1, slot))
                        else None
                    )
                    if al_truthy(xal_t18_eff_kw_p(nth(0, slot)))
                    else None
                )
                if al_num_eq(xal_list_len(slot), 3)
                else None
            )
            if al_truthy(xal_xif_proper_list_p(slot))
            else None
        )
        if pairp(slot)
        else None
    )

# True when one method effect entry is `"!pure"`, a valid capability string, or a declared trait effect parameter.
def xal_t18_method_eff_ok_p(e, eparams: XalStrlist) -> bool:
    return (
        (
            True
            if al_equal(e, "!pure")
            else al_or(xal_t18_cap_str_p(e), lambda: xal_t15_member_p(e, eparams))
        )
        if stringp(e)
        else None
    )

# Validates a `__xa_trait_meta2` method's effect list against the trait's declared effect parameters.
def xal_t18_method_effs_p(es, eparams: XalStrlist) -> bool:
    if (es is None):
        return True
    elif (not pairp(es)):
        return None
    elif al_truthy(xal_t18_method_eff_ok_p(head(es), eparams)):
        return xal_t18_method_effs_p(tail(es), eparams)
    else:
        return None

# Validates one slot-4 variable entry of `__xa_impl_meta2`, rejecting `"!e"` effect params and `":where"` keywords.
def xal_t18_ivar_entry_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif (al_truthy(xal_t15_str_p(head(xs))) and
        (not al_num_eq(al_at(head(xs), 0), 33)) and
        (not al_num_eq(al_at(head(xs), 0), 58))):
        return xal_t18_ivar_entry_p(tail(xs))
    else:
        return None

# Validates a normal-form effect list in `impl_meta2` index 6: strictly ascending valid capability or listed param strings, no `"!pure"`.
def xal_t18_eff_norm_list_p(xs, eparams: XalStrlist, prev: str | None) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    else:
        s = head(xs)
        return (
            (
                (
                    xal_t18_eff_norm_list_p(tail(xs), eparams, s)
                    if al_truthy((True if (prev is None) else xal_t18_str_lt_p(prev, s)))
                    else None
                )
                if al_truthy(al_or(xal_t18_cap_str_p(s), lambda: xal_t15_member_p(s, eparams)))
                else None
            )
            if stringp(s)
            else None
        )

# Validates one effect argument `E` in `impl_meta2` index 6: either a normal-form list or a bare listed `"!e"` string.
def xal_t18_eff_arg_p(e, eparams: XalStrlist) -> bool:
    if stringp(e):
        return xal_t15_member_p(e, eparams)
    elif (e is None):
        return True
    elif (pairp(e) and al_truthy(xal_xif_proper_list_p(e))):
        return xal_t18_eff_norm_list_p(e, eparams, None)
    else:
        return None

# Validates a proper list of effect arguments in `impl_meta2` index 6.
def xal_t18_eff_args_p(es, eparams: XalStrlist) -> bool:
    if (es is None):
        return True
    elif (not pairp(es)):
        return None
    elif al_truthy(xal_t18_eff_arg_p(head(es), eparams)):
        return xal_t18_eff_args_p(tail(es), eparams)
    else:
        return None

# Records any listed effect parameters appearing in a validated effect argument `e` into `det`.
def xal_t18_collect_det(e, eparams: XalStrlist, det: XalStrset) -> XalStrset:
    if (e is None):
        return det
    elif stringp(e):
        if al_truthy(xal_t15_member_p(e, eparams)):
            return map_put(det, e, True)
        else:
            return det
    elif pairp(e):
        d1 = (
            map_put(det, head(e), True)
            if (stringp(head(e)) and al_truthy(xal_t15_member_p(head(e), eparams)))
            else det
        )
        return xal_t18_collect_det(tail(e), eparams, d1)
    else:
        return det

# Validates the effect-argument tail of one `:where` constraint in `impl_meta2` index 6 and tracks determined params.
def xal_t18_cons_effs_p(es, eparams: XalStrlist, det: XalStrset):
    if (es is None):
        return cons(True, det)
    elif (not pairp(es)):
        return None
    elif al_truthy(xal_t18_eff_arg_p(head(es), eparams)):
        return xal_t18_cons_effs_p(tail(es), eparams, xal_t18_collect_det(head(es), eparams, det))
    else:
        return None

# Validates the type-argument prefix and effect-argument tail of one `:where` constraint in `impl_meta2` index 6.
def xal_t18_cons_args_p(args, ivars: XalStrlist, eparams: XalStrlist, ntys: int, det: XalStrset):
    if (args is None):
        if (ntys > 0):
            return cons(True, det)
        else:
            return None
    elif (not pairp(args)):
        return None
    elif (stringp(head(args)) and (al_len(head(args)) > 0) and (not al_num_eq(al_at(head(args), 0), 33))):
        if (al_equal(head(args), string_downcase(head(args))) and
            (al_truthy(xal_t15_member_p(head(args), ivars)) or al_num_eq(al_at(head(args), 0), 40))):
            return xal_t18_cons_args_p(tail(args), ivars, eparams, al_wrap((ntys + 1)), det)
        else:
            return None
    elif (ntys > 0):
        return xal_t18_cons_effs_p(args, eparams, det)
    else:
        return None

# Validates all `:where` constraints in `impl_meta2` index 6, returning `(cons t det-set)` or nil.
def xal_t18_cons_list_p(cs, ivars: XalStrlist, eparams: XalStrlist, det: XalStrset):
    if (cs is None):
        return cons(True, det)
    elif (not pairp(cs)):
        return None
    else:
        c = head(cs)
        if (pairp(c) and
            al_truthy(xal_xif_proper_list_p(c)) and
            al_truthy(xal_t15_name_p(head(c))) and
            pairp(tail(c))):
            r = xal_t18_cons_args_p(tail(c), ivars, eparams, 0, det)
            if (r is None):
                return None
            else:
                return xal_t18_cons_list_p(tail(cs), ivars, eparams, tail(r))
        else:
            return None

# Checks the determination rule: every listed effect parameter appears in `det`.
def xal_t18_all_det_p(eparams: XalStrlist, det: XalStrset) -> bool:
    if (eparams is None):
        return True
    elif (head(eparams) in det):
        return xal_t18_all_det_p(tail(eparams), det)
    else:
        return None

# Validates index 6 of `__xa_impl_meta2`: `(:eff ("!e" ...) (E1 ...) (("<trait>" "<tyarg>" ... E ...) ...))`.
def xal_t18_impl_eff_p(slot, ivars: XalStrlist) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        lambda r:
                                            (xal_t18_all_det_p(nth(1, slot), tail(r)) if (not (r is None)) else None)
                                    )(xal_t18_cons_list_p(nth(3, slot), ivars, nth(1, slot), {}))
                                    if al_truthy(xal_t18_eff_args_p(nth(2, slot), nth(1, slot)))
                                    else None
                                )
                                if (pairp(nth(1, slot)) or pairp(nth(2, slot)))
                                else None
                            )
                            if al_truthy(xal_t15_distinct_p(nth(1, slot), {}))
                            else None
                        )
                        if al_truthy(xal_t18_eff_vars_p(nth(1, slot)))
                        else None
                    )
                    if al_truthy(xal_t18_eff_kw_p(nth(0, slot)))
                    else None
                )
                if al_num_eq(xal_list_len(slot), 4)
                else None
            )
            if al_truthy(xal_xif_proper_list_p(slot))
            else None
        )
        if pairp(slot)
        else None
    )

# True when a parsed XIF1 metadata text is a 9-element `__xa_trait_meta2` or 7-element `__xa_impl_meta2`.
def xal_t18_meta_needs_marker_p(m: str) -> bool:
    h = xal_t15_meta_head(m)
    if (not (al_equal(h, "__xa_trait_meta2") or al_equal(h, "__xa_impl_meta2"))):
        return None
    else:
        r = try_parse_lisp(m)
        if (not (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and pairp(head(al_at(r, 1))))):
            return None
        else:
            n = xal_list_len(head(al_at(r, 1)))
            return (
                (al_equal(h, "__xa_trait_meta2") and al_bool(al_num_eq(n, 9))) or
                (al_equal(h, "__xa_impl_meta2") and al_bool(al_num_eq(n, 7)))
            )

# Scans one interface's metadata list to verify whether any record requires the `t18` feature marker.
def xal_t18_metas_need_marker_p(ms: XalStrlist) -> bool:
    if (ms is None):
        return None
    elif al_truthy(xal_t18_meta_needs_marker_p(head(ms))):
        return True
    else:
        return xal_t18_metas_need_marker_p(tail(ms))

# Interface-level gate: 9-element `trait2` and 7-element `impl2` records are accepted only with `(__xa_xif_feat "t18")`.
def xal_t18_iface_meta_ok_p(metas: XalStrlist) -> bool:
    if al_truthy(xal_t15_member_p("(__xa_xif_feat \"t18\")", metas)):
        return True
    else:
        return al_bool((not al_truthy(xal_t18_metas_need_marker_p(metas))))

# True for a `!`-prefixed effect symbol allowed inside a list effect argument (valid cap or effect var, not `!pure`).
def xal_t18_eff_list_sym_p(x) -> bool:
    return (
        (
            (
                lambda raw:
                    (
                        (
                            (
                                (
                                    lambda low:
                                        (
                                            al_bool((not al_equal(low, "pure"))) and
                                            (al_bool((not al_equal(low, "unique"))) and al_bool((not al_truthy(xal_t18_fbip_base_p(low)))))
                                        )
                                )(string_downcase(al_sub(raw, 1, al_len(raw))))
                                if (string_find(raw, "/", 0) < 0)
                                else None
                            )
                            if al_num_eq(al_at(raw, 0), 33)
                            else None
                        )
                        if (al_len(raw) >= 2)
                        else None
                    )
            )(str(x))
            if (not (x is None))
            else None
        )
        if symbolp(x)
        else None
    )

# True for a non-empty proper list of effect symbols such as `(!io !fs)` in a stub constraint header.
def xal_t18_hdr_eff_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy(xal_t18_eff_list_sym_p(head(xs))):
        return xal_t18_hdr_eff_list_p(tail(xs))
    else:
        return None

# Validates arguments of a parenthesized generic header entry, allowing list effect args like `(!io !fs)`.
def xal_t18_hdr_entry_args_p(xs) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif ((symbolp(head(xs)) and (not (head(xs) is None))) or
        (pairp(head(xs)) and
            al_truthy(xal_xif_proper_list_p(head(xs))) and
            al_truthy(xal_t18_hdr_eff_list_p(head(xs))))):
        return xal_t18_hdr_entry_args_p(tail(xs))
    else:
        return None

# True for the `dyn` type head symbol in an XIF1 signature stub.
def xal_t18_dyn_head_p(h) -> bool:
    return (symbolp(h) and (al_bool((not (h is None))) and al_equal(string_downcase(str(h)), "dyn")))

# True for a plain trait or associated-type name symbol (non-nil, not `t`, no leading `:`, `!`, or space).
def xal_t18_trait_sym_p(x) -> bool:
    return (
        (
            (
                (
                    lambda s:
                        (
                            al_bool((al_len(s) > 0)) and
                            (
                                al_bool((not al_num_eq(al_at(s, 0), 58))) and
                                (al_bool((not al_num_eq(al_at(s, 0), 33))) and al_bool((not al_num_eq(al_at(s, 0), 32))))
                            )
                        )
                )(str(x))
                if (not al_eq(x, True))
                else None
            )
            if (not (x is None))
            else None
        )
        if symbolp(x)
        else None
    )

# True for one effect symbol inside `(dyn ...)`, rejecting `!dyn`, `!unique`, FBIP bases, and `!pure` in lists.
def xal_t18_dyn_eff_sym_p(x, allow_pure: bool) -> bool:
    return (
        (
            (
                lambda raw:
                    (
                        (
                            (
                                (
                                    lambda low:
                                        (allow_pure if al_equal(low, "pure") else (None if (al_equal(low, "dyn") or al_equal(low, "unique") or al_truthy(xal_t18_fbip_base_p(low))) else True))
                                )(string_downcase(al_sub(raw, 1, al_len(raw))))
                                if (string_find(raw, "/", 0) < 0)
                                else None
                            )
                            if al_num_eq(al_at(raw, 0), 33)
                            else None
                        )
                        if (al_len(raw) >= 2)
                        else None
                    )
            )(str(x))
            if (not (x is None))
            else None
        )
        if symbolp(x)
        else None
    )

# True for a non-empty proper list of distinct valid `dyn` effect symbols (e.g. `(!fs)` or `(!fs !io)`).
def xal_t18_dyn_eff_list_p(xs, seen: XalStrset) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy(xal_t18_dyn_eff_sym_p(head(xs), None)):
        k = string_downcase(str(head(xs)))
        if (k in seen):
            return None
        else:
            return xal_t18_dyn_eff_list_p(tail(xs), map_put(seen, k, True))
    else:
        return None

# True for one effect argument in a `(dyn (<trait> <E> ...))` type: `!pure`, `!cap`/`!e`, or `(!c ...)`.
def xal_t18_dyn_eff_arg_p(x) -> bool:
    return al_or(
        xal_t18_dyn_eff_sym_p(x, True),
        lambda: (
            (xal_t18_dyn_eff_list_p(x, {}) if al_truthy(xal_xif_proper_list_p(x)) else None)
            if pairp(x)
            else None
        )
    )

# True for an associated-type binding `(= (<Assoc>) T)` inside a `(dyn ...)` spec.
def xal_t18_dyn_assoc_p(x) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (
                                            al_bool((not (nth(2, x) is None)))
                                            if al_truthy(xal_t18_trait_sym_p(head(nth(1, x))))
                                            else None
                                        )
                                        if al_num_eq(xal_list_len(nth(1, x)), 1)
                                        else None
                                    )
                                    if al_truthy(xal_xif_proper_list_p(nth(1, x)))
                                    else None
                                )
                                if pairp(nth(1, x))
                                else None
                            )
                            if al_equal(str(nth(0, x)), "=")
                            else None
                        )
                        if (not (nth(0, x) is None))
                        else None
                    )
                    if symbolp(nth(0, x))
                    else None
                )
                if al_num_eq(xal_list_len(x), 3)
                else None
            )
            if al_truthy(xal_xif_proper_list_p(x))
            else None
        )
        if pairp(x)
        else None
    )

# Validates the tail `<E> ... (= (<A>) T) ...` of a `(dyn (<trait> ...))` type with no duplicate associated types.
def xal_t18_dyn_items_p(xs, in_assocs: bool, seen: XalStrset) -> bool:
    if (xs is None):
        return True
    elif (not pairp(xs)):
        return None
    elif al_truthy(xal_t18_dyn_assoc_p(head(xs))):
        k = string_downcase(str(head(nth(1, head(xs)))))
        if (k in seen):
            return None
        else:
            return xal_t18_dyn_items_p(tail(xs), True, map_put(seen, k, True))
    elif ((not al_truthy(in_assocs)) and al_truthy(xal_t18_dyn_eff_arg_p(head(xs)))):
        return xal_t18_dyn_items_p(tail(xs), None, seen)
    else:
        return None

# Validates a `(dyn <trait>)` or `(dyn (<trait> <E> ... (= (<A>) T) ...))` type in an XIF1 signature stub.
def xal_t18_dyn_type_p(x) -> bool:
    return (
        (
            (
                (
                    (
                        lambda spec:
                            al_or(
                                xal_t18_trait_sym_p(spec),
                                lambda: (
                                    (
                                        (
                                            xal_t18_dyn_items_p(tail(spec), None, {})
                                            if al_truthy(xal_t18_trait_sym_p(head(spec)))
                                            else None
                                        )
                                        if al_truthy(xal_xif_proper_list_p(spec))
                                        else None
                                    )
                                    if pairp(spec)
                                    else None
                                )
                            )
                    )(nth(1, x))
                    if al_truthy(xal_t18_dyn_head_p(head(x)))
                    else None
                )
                if al_num_eq(xal_list_len(x), 2)
                else None
            )
            if al_truthy(xal_xif_proper_list_p(x))
            else None
        )
        if pairp(x)
        else None
    )

# Pushes every associated-type RHS inside a validated `(dyn ...)` form onto `rem` for nested type checking.
def xal_t18_dyn_push_items(xs, rem):
    if (not pairp(xs)):
        return rem
    elif al_truthy(xal_t18_dyn_assoc_p(head(xs))):
        return xal_t18_dyn_push_items(tail(xs), cons(nth(2, head(xs)), rem))
    else:
        return xal_t18_dyn_push_items(tail(xs), rem)

# Collects nested type expressions from a validated `(dyn ...)` type onto `rem`.
def xal_t18_dyn_push_types(x, rem):
    spec = nth(1, x)
    if pairp(spec):
        return xal_t18_dyn_push_items(tail(spec), rem)
    else:
        return rem

# Positive and negative checks for Wave-T18 Pillar B feature markers, 9-element trait2, and 7-element impl2 records.
def xal_t18_st_meta() -> str | None:
    tr8c = "(__xa_trait_meta2 \"logger\" \"Logger\" (\"s\") ((\"log-msg\" ((\"x\" s) (\"m\" str)) i64 (\"!io\") nil)) nil nil nil)"
    tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))"
    im6 = "(__xa_impl_meta2 \"store\" (\"mem\") ((\"store-get\" \"__xat_impl_store_mem_storez2dget\")) nil nil)"
    im7c = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))"
    im7p = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\")) ((\"store\" \"s\" (\"!e\")))))"
    im7b = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") (\"!e\") ((\"store\" \"s\" \"!e\"))))"
    im7m = "(__xa_impl_meta2 \"store\" ((cached s)) ((\"store-get\" \"__xat_bimpl_store_cached_store-get\")) ((\"s\")) () (:eff (\"!e\") ((\"!e\" \"!io\")) ((\"store\" \"s\" (\"!e\")))))"
    tgen = "(__xa_tgen_meta \"lookup\" t (defun (lookup a !e :where (store a !e)) ((st a) (k str)) -> str !e (let ((v (store-get st k))) (if v v \"\"))) nil (\"store-get\"))"
    bad = [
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
    ]
    if (not (al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t15\")")) and
        al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t18\")")) and
        (xal_xif_meta_dup_key("(__xa_xif_feat \"t18\")") is None))):
        return "Self-test failed: Wave-T18 feature marker validation or dup key"
    elif (not (al_truthy(xal_xif_valid_meta_p(tr8c)) and
        al_truthy(xal_xif_valid_meta_p(tr9)) and
        al_truthy(xal_xif_valid_meta_p(im6)) and
        al_truthy(xal_xif_valid_meta_p(im7c)) and
        al_truthy(xal_xif_valid_meta_p(im7p)) and
        al_truthy(xal_xif_valid_meta_p(im7b)) and
        al_truthy(xal_xif_valid_meta_p(im7m)) and
        al_truthy(xal_xif_valid_meta_p(tgen)))):
        return "Self-test failed: Wave-T18 rejected a well-formed trait2/impl2/tgen record"
    elif al_truthy(xal_st_any_valid_meta_p(bad)):
        return "Self-test failed: Wave-T18 accepted a malformed meta2 or feature record"
    elif (not al_equal(xal_xif_trait_methods_of([tr9], None), [cons("store-get", "store")])):
        return "Self-test failed: 9-element trait2 members were not collected"
    else:
        return None

# Interface-level marker gating, overlap invariance over index 6, `:where` list effect args, and `(dyn ...)` stubs.
def xal_t18_st_iface() -> str | None:
    tr9 = "(__xa_trait_meta2 \"store\" \"store\" (\"s\") ((\"store-get\" ((\"x\" s) (\"k\" str)) (? str) (\"!e\") nil)) nil nil nil (:eff (\"!e\") (\"co\")))"
    im6 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil)"
    im7 = "(__xa_impl_meta2 \"store\" (\"disk\") ((\"store-get\" \"__xat_impl_store_disk_storez2dget\")) nil nil (:eff nil ((\"!fs\")) nil))"
    xif_ok = bytes_concat(
        [
            "XIF1\nM (__xa_xif_feat \"t15\")\nM (__xa_xif_feat \"t18\")\nM ",
            tr9,
            "\nM ",
            im7,
            "\nS lookup 2 (def (lookup a !e) ((st a) (k str)) -> str !e nil)\n"
        ]
    )
    xif_no_t18_tr = bytes_concat(["XIF1\nM (__xa_xif_feat \"t15\")\nM ", tr9, "\n"])
    xif_no_t18_im = bytes_concat(["XIF1\nM (__xa_xif_feat \"t15\")\nM ", im7, "\n"])
    imap = map_put(map_put({}, 0, [None, [im6]]), 1, [None, [im7]])
    paths = ["u1.xao", "u2.xao"]
    if al_truthy(xal_err_of(xal_xif_parse(xif_ok))):
        return "Self-test failed: XIF1 rejected a valid Wave-T18 interface with t18 marker"
    elif (not (al_truthy(xal_err_of(xal_xif_parse(xif_no_t18_tr))) and
        al_truthy(xal_err_of(xal_xif_parse(xif_no_t18_im))))):
        return "Self-test failed: XIF1 accepted a 9-element trait2 or 7-element impl2 without the t18 marker"
    elif (not al_truthy(xal_st_has_p(xal_t15_overlap_check(0, 2, imap, paths, None), "overlapping impls of trait store"))):
        return "Self-test failed: overlap pass failed to detect overlap between 6-element and 7-element impl2"
    elif (not (al_truthy(xal_xif_valid_stub_p(
            "lookup",
            "(def (lookup a !e :where (Store a !e)) ((st a) (k str)) -> str !e nil)"
        )) and
        al_truthy(xal_xif_valid_stub_p(
            "lookup",
            "(def (lookup a :where (Store a (!io !fs))) ((st a) (k str)) -> str (!io !fs) nil)"
        )) and
        al_truthy(xal_xif_hdr_tparam_p(head(al_at(try_parse_lisp("(Store a (!io !fs))"), 1)))))):
        return "Self-test failed: XIF1 rejected :where effect args in generic stub header"
    elif (not (al_truthy(xal_xif_valid_stub_p(
            "total",
            "(def total ((xs (list (dyn (source (!fs))))) (k str)) -> i64 !fs nil)"
        )) and
        al_truthy(xal_xif_valid_stub_p("mk", "(def mk () -> (dyn (source !pure)) nil)")) and
        al_truthy(xal_xif_valid_stub_p(
            "it",
            "(def (it !e) ((x (dyn (m/iter !e (= (item) (record (:k i64))))))) -> i64 !e nil)"
        )) and
        al_truthy(xal_xif_valid_stub_p("bare", "(def bare ((x (dyn show))) -> str nil)")) and
        al_truthy(xal_xif_valid_stub_p("param-dyn", "(def param-dyn ((dyn i64)) -> i64 nil)")))):
        return "Self-test failed: XIF1 rejected a valid (dyn ...) type in a signature stub"
    elif (al_truthy(xal_xif_valid_stub_p("bad1", "(def bad1 ((x (dyn))) -> i64 nil)")) or
        al_truthy(xal_xif_valid_stub_p("bad2", "(def bad2 ((x (dyn (source !dyn)))) -> i64 nil)")) or
        al_truthy(xal_xif_valid_stub_p("bad3", "(def bad3 ((x (dyn (source (!pure))))) -> i64 nil)")) or
        al_truthy(xal_xif_valid_stub_p("bad4", "(def bad4 ((x (dyn (source (= (item) i64) !fs)))) -> i64 nil)")) or
        al_truthy(xal_xif_valid_stub_p(
            "bad5",
            "(def bad5 ((x (dyn (source (= (item) i64) (= (item) str))))) -> i64 nil)"
        )) or
        al_truthy(xal_xif_valid_stub_p("bad6", "(def bad6 ((x (dyn (source (= (item) (record (:k))))))) -> i64 nil)"))):
        return "Self-test failed: XIF1 accepted a malformed (dyn ...) type in a signature stub"
    else:
        return None

# Runs all Wave-T18 Pillar B linker self-tests, returning the first failure message or nil.
def xal_run_self_test_t18() -> str | None:
    return al_or(xal_t18_st_meta(), lambda: xal_t18_st_iface())

