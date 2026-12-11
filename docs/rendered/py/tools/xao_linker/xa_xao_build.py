# [Alien pure view (python) | 205 fns, 0 structs | 68 effectful]
# effects: sys-exec=14, spawn=2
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
def al_vec_get_or(v, i, d):  # negative i counts from the end; out of range returns default
    if not isinstance(v, list): raise TypeError("vec-get-or: expected vec")
    if type(i) is not int: raise TypeError("index must be an integer")
    k = i + len(v) if i < 0 else i
    return v[k] if 0 <= k < len(v) else d
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Fold an ASCII uppercase byte to lowercase during fast defmacro prescanning.
def xal_mac_tolower(c: int) -> int:
    if ((c >= 65) and (c <= 90)):
        return al_wrap((c + 32))
    else:
        return c

# Check whether a byte terminates a Lisp symbol token during defmacro prescanning.
def xal_mac_delim_p(c: int) -> bool:
    return (
        al_bool((c <= 32)) or
        (
            al_bool(al_num_eq(c, 40)) or
            (
                al_bool(al_num_eq(c, 41)) or
                (
                    al_bool(al_num_eq(c, 59)) or
                    (
                        al_bool(al_num_eq(c, 34)) or
                        (al_bool(al_num_eq(c, 39)) or (al_bool(al_num_eq(c, 44)) or al_bool(al_num_eq(c, 96))))
                    )
                )
            )
        )
    )

# Skip from ';' to the end of the line during defmacro prescanning using vectorized byte search.
def xal_mac_skip_cmt(s: str, i: int, n: int) -> int:
    nl = bytes_find_byte(s, i, 10)
    if (nl < 0):
        return n
    else:
        return nl

# Skip a double-quoted string literal (respecting backslash escapes) during defmacro prescanning.
def xal_mac_skip_str(s: str, i: int, n: int) -> int:
    if (i >= n):
        return n
    else:
        c = al_at(s, i)
        if al_num_eq(c, 34):
            return al_wrap((i + 1))
        elif (al_num_eq(c, 92) and (al_wrap((i + 1)) < n)):
            return xal_mac_skip_str(s, al_wrap((i + 2)), n)
        else:
            return xal_mac_skip_str(s, al_wrap((i + 1)), n)

# Test whether index i begins a delimiter-terminated case-insensitive 'defmacro' keyword.
def xal_mac_match_at_p(s: str, i: int, n: int) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    (
                                        (True if al_num_eq(al_wrap((i + 8)), n) else xal_mac_delim_p(al_at(s, al_wrap((i + 8)))))
                                        if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 7)))), 111)
                                        else None
                                    )
                                    if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 6)))), 114)
                                    else None
                                )
                                if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 5)))), 99)
                                else None
                            )
                            if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 4)))), 97)
                            else None
                        )
                        if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 3)))), 109)
                        else None
                    )
                    if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 2)))), 102)
                    else None
                )
                if al_num_eq(xal_mac_tolower(al_at(s, al_wrap((i + 1)))), 101)
                else None
            )
            if al_num_eq(xal_mac_tolower(al_at(s, i)), 100)
            else None
        )
        if (al_wrap((i + 8)) <= n)
        else None
    )

# Decode a backslash escape inside a '|...|' escaped symbol during defmacro prescanning.
def xal_mac_bar_unesc(c: int) -> int:
    if al_num_eq(c, 110):
        return 10
    elif al_num_eq(c, 116):
        return 9
    elif al_num_eq(c, 114):
        return 13
    elif al_num_eq(c, 34):
        return 34
    elif al_num_eq(c, 92):
        return 92
    else:
        return c

# Return the expected lowercase ASCII byte at offset pos of 'defmacro'.
def xal_mac_defmacro_byte(pos: int) -> int:
    if al_num_eq(pos, 0):
        return 100
    elif al_num_eq(pos, 1):
        return 101
    elif al_num_eq(pos, 2):
        return 102
    elif al_num_eq(pos, 3):
        return 109
    elif al_num_eq(pos, 4):
        return 97
    elif al_num_eq(pos, 5):
        return 99
    elif al_num_eq(pos, 6):
        return 114
    elif al_num_eq(pos, 7):
        return 111
    else:
        return -1

# Scan a '|...|' escaped symbol token to test whether its unescaped spelling is 'defmacro'.
def xal_mac_scan_bar(s: str, idx: int, n: int, pos: int, ok: bool) -> tuple[bool, int]:
    if (idx >= n):
        return cons(None, n)
    else:
        c = al_at(s, idx)
        if al_num_eq(c, 124):
            return cons((al_bool(al_num_eq(pos, 8)) if al_truthy(ok) else None), al_wrap((idx + 1)))
        elif al_num_eq(c, 92):
            if (al_wrap((idx + 1)) >= n):
                return cons(None, n)
            else:
                uc = xal_mac_bar_unesc(al_at(s, al_wrap((idx + 1))))
                nok = (
                    (al_bool((pos < 8)) and al_bool(al_num_eq(xal_mac_tolower(uc), xal_mac_defmacro_byte(pos))))
                    if al_truthy(ok)
                    else None
                )
                return xal_mac_scan_bar(s, al_wrap((idx + 2)), n, al_wrap((pos + 1)), nok)
        else:
            nok = (
                (al_bool((pos < 8)) and al_bool(al_num_eq(xal_mac_tolower(c), xal_mac_defmacro_byte(pos))))
                if al_truthy(ok)
                else None
            )
            return xal_mac_scan_bar(s, al_wrap((idx + 1)), n, al_wrap((pos + 1)), nok)

# Lexically scan source text (skipping comments and strings) for any plain or '|...|'-escaped defmacro.
def xal_may_have_defmacro_loop(s: str, i: int, n: int, prev_delim: bool) -> bool:
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if al_num_eq(c, 59):
            return xal_may_have_defmacro_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, True)
        elif al_num_eq(c, 34):
            return xal_may_have_defmacro_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, True)
        elif (al_truthy(prev_delim) and al_num_eq(c, 124)):
            res = xal_mac_scan_bar(s, al_wrap((i + 1)), n, 0, True)
            if al_truthy(head(res)):
                return True
            else:
                return xal_may_have_defmacro_loop(s, tail(res), n, True)
        elif al_truthy(xal_mac_delim_p(c)):
            return xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, True)
        elif (al_truthy(prev_delim) and al_truthy(xal_mac_match_at_p(s, i, n))):
            return True
        else:
            return xal_may_have_defmacro_loop(s, al_wrap((i + 1)), n, None)

# Rule out ordinary macro-free units with native byte search before the exact lexical scan.
# A vertical bar keeps the slow path: escapes can spell defmacro without that byte substring.
# local
def xal_may_have_defmacro_p(s: str | None) -> bool:
    return (
        (
            (lambda n: xal_may_have_defmacro_loop(s, xal_skip_shebang(s, n), n, True))(al_len(s))
            if ((bytes_find_byte(s, 0, 124) >= 0) or (string_find(string_downcase(s), "defmacro", 0) >= 0))
            else None
        )
        if al_truthy(s)
        else None
    )

# Check all TOCTOU-verified manifest sources (reusing in-memory src-map when present) to see if any unit contains a defmacro.
# !caps: (!fs-ro !try)
def xal_any_has_defmacro_loop_with(fstats, src_map):
    if (fstats is None):
        return (None, None)
    else:
        fs = head(fstats)
        idx = al_at(fs, 0)
        p = al_at(fs, 1)
        h16 = al_at(fs, 4)
        cached = (src_map.get(idx) if al_truthy(src_map) else None)
        src = (cached if al_truthy(cached) else xal_read_matching_source(p, h16))
        if (src is None):
            return (None, ("Source changed during XAO build: " + p))
        elif al_truthy(xal_may_have_defmacro_p(src)):
            return (True, None)
        else:
            return xal_any_has_defmacro_loop_with(tail(fstats), src_map)

# Check all TOCTOU-verified manifest sources to see if any unit contains a defmacro.
# !caps: (!fs-ro !try)
def xal_any_has_defmacro_loop(fstats):
    return xal_any_has_defmacro_loop_with(fstats, None)

# Read every manifest unit source (reusing in-memory src-map when present, verified against scan-time SHA-256), returning digests and sources in order.
# !caps: (!fs-ro !try)
def xal_package_unit_srcs_loop_with(fstats: XalVeclist, src_map, shas_rev: XalStrlist, srcs_rev: XalStrlist):
    if (fstats is None):
        return (reverse(shas_rev), reverse(srcs_rev), None)
    else:
        fs = head(fstats)
        idx = al_at(fs, 0)
        p = al_at(fs, 1)
        h16 = al_at(fs, 4)
        cached = (src_map.get(idx) if al_truthy(src_map) else None)
        src = (cached if al_truthy(cached) else xal_read_matching_source(p, h16))
        if (src is None):
            return (None, None, ("Source changed during XAO build: " + p))
        else:
            return xal_package_unit_srcs_loop_with(tail(fstats), src_map, cons(h16, shas_rev), cons(src, srcs_rev))

# Read every manifest unit source (verified against its scan-time SHA-256), returning the digests and sources in order.
# !caps: (!fs-ro !try)
def xal_package_unit_srcs_loop(fstats: XalVeclist, shas_rev: XalStrlist, srcs_rev: XalStrlist):
    return xal_package_unit_srcs_loop_with(fstats, None, shas_rev, srcs_rev)

# Extract all lowercase macro names defined inside parsed XAO macro prelude items, returning nil on non-standard items.
def xal_prelude_macro_names_loop(items, acc):
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and symbolp(head(it))):
            tag = string_downcase(str(head(it)))
            if (al_equal(tag, "xao-pre-item") and
                pairp(tail(it)) and
                pairp(tail(tail(it))) and
                (tail(tail(tail(it))) is None)):
                form = nth(2, it)
                if (pairp(form) and
                    symbolp(head(form)) and
                    al_equal(string_downcase(str(head(form))), "defmacro") and
                    pairp(tail(form)) and
                    symbolp(nth(1, form))):
                    return xal_prelude_macro_names_loop(tail(items), map_put(acc, string_downcase(str(nth(1, form))), True))
                else:
                    return xal_prelude_macro_names_loop(tail(items), acc)
            elif (al_equal(tag, "xao-pre-alias") or
                (al_equal(tag, "xao-pre-types") and pairp(tail(it)) and (tail(tail(it)) is None)) or
                (al_equal(tag, "xao-pre-mods") and pairp(tail(it)) and (tail(tail(it)) is None))):
                return xal_prelude_macro_names_loop(tail(items), acc)
            else:
                return None
        else:
            return None

# Parse cached macro prelude text into a lowercase macro-name set, or return nil to force conservative full expansion.
# !caps: !try
def xal_prelude_macro_names(pre_txt):
    pr = xal_dup_parse(pre_txt)
    if al_truthy(head(pr)):
        return xal_prelude_macro_names_loop(tail(pr), {})
    else:
        return None

# Conservatively scan a unit's source for defmacro/module/import/__xam_*/escapes/control bytes or any macro name in pmset.
def xal_unit_needs_mexp_loop(s, i, n, pmset):
    if (i >= n):
        return None
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_unit_needs_mexp_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, pmset)
        elif (c < 32):
            return True
        elif al_num_eq(c, 59):
            return xal_unit_needs_mexp_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, pmset)
        elif al_num_eq(c, 34):
            return xal_unit_needs_mexp_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, pmset)
        elif (al_num_eq(c, 124) or al_num_eq(c, 92)):
            return True
        elif al_truthy(xal_prescan_delim_p(c)):
            return xal_unit_needs_mexp_loop(s, al_wrap((i + 1)), n, pmset)
        else:
            e = xal_prescan_atom_end(s, i, n)
            if ((e < n) and
                (al_num_eq(al_at(s, e), 124) or
                    al_num_eq(al_at(s, e), 92) or
                    ((al_at(s, e) < 32) and
                        (not (al_num_eq(al_at(s, e), 9) or al_num_eq(al_at(s, e), 10) or al_num_eq(al_at(s, e), 13)))))):
                return True
            else:
                tok = string_downcase(al_sub(s, i, e))
                tl = al_len(tok)
                if (al_equal(tok, "defmacro") or al_equal(tok, "module") or al_equal(tok, "import")):
                    return True
                elif ((tl >= 6) and al_truthy(string_eq_at(tok, 0, "__xam_"))):
                    return True
                elif (tok in pmset):
                    return True
                else:
                    return xal_unit_needs_mexp_loop(s, e, n, pmset)

# Return true if a unit may require xa-xao-expand-unit against prelude macro set pmset (nil pmset forces conservative true).
def xal_unit_needs_mexp_p(src, pmset):
    if ((pmset is None) or (src is None)):
        return True
    else:
        n = al_len(src)
        return xal_unit_needs_mexp_loop(src, xal_skip_shebang(src, n), n, pmset)

# Compute the content-addressed cache path ('xme_<sha256>.xme') for one macro-expanded unit using narrow keys.
def xal_xme_path_narrow(cache_dir: str, comp_key: str, idx: int, src_sha: str, types_sha: str, mac_sha: str, mods_sha: str) -> str:
    return xal_path_join(
        cache_dir,
        ("xme_" + xal_sha256_multi_hex([comp_key, "xme6", str(idx), src_sha, types_sha, mac_sha, mods_sha]) + ".xme")
    )

# Index `(mname exps typs nullaries macs)` entries of `(xao-pre-mods (...))` into `lowercase-mname -> formatted-entry`.
def xal_index_pre_mod_entries(ents, acc):
    if (not pairp(ents)):
        return acc
    else:
        e = head(ents)
        return xal_index_pre_mod_entries(tail(ents), (
            map_put(acc, string_downcase(head(e)), format_sexp(e))
            if (pairp(e) and stringp(head(e)))
            else acc
        ))

# Partition parsed macro prelude forms into `(types-sha mod-map all-mods-sha mac-items-sha)` for narrow `.xme` keys.
def xal_split_prelude_parts(items, types_sha, mod_map, all_mods_sha, mac_acc):
    if (not pairp(items)):
        return [types_sha, mod_map, all_mods_sha, xal_sha256_multi_hex(reverse(mac_acc))]
    else:
        it = head(items)
        if (pairp(it) and symbolp(head(it))):
            tag = string_downcase(str(head(it)))
            if (al_equal(tag, "xao-pre-types") and pairp(tail(it)) and (tail(tail(it)) is None)):
                return xal_split_prelude_parts(tail(items), xal_sha256_hex(format_sexp(it)), mod_map, all_mods_sha, mac_acc)
            elif (al_equal(tag, "xao-pre-mods") and pairp(tail(it)) and (tail(tail(it)) is None)):
                return xal_split_prelude_parts(tail(items), types_sha, xal_index_pre_mod_entries(head(tail(it)), mod_map), xal_sha256_hex(format_sexp(it)), mac_acc)
            else:
                return xal_split_prelude_parts(tail(items), types_sha, mod_map, all_mods_sha, cons(format_sexp(it), mac_acc))
        else:
            return xal_split_prelude_parts(tail(items), types_sha, mod_map, all_mods_sha, cons(format_sexp(it), mac_acc))

# Parse `pre-txt` into its narrow-key prelude components; falls back cleanly to hashing full `pre-txt` if unparsable.
# !caps: !try
def xal_split_prelude(pre_txt: str, pre_sha: str) -> list[Any]:
    pr = xal_dup_parse(pre_txt)
    if al_truthy(head(pr)):
        return xal_split_prelude_parts(tail(pr), "", {}, "", None)
    else:
        return [pre_sha, {}, pre_sha, pre_sha]

# Scan a unit's source for `(module ...)`, `(import M ...)`, and `M/...` references to modules in `mod-map`.
# Returns `(values has-mod-imp ref-set conservative-p)`.
def xal_unit_mod_refs_loop(s: str, i: int, n: int, mod_map: dict[str, str], after_lp: bool, want_imp: bool, has_mi: bool, refs: XalStrset):
    if (i >= n):
        return (has_mi, refs, None)
    else:
        c = al_at(s, i)
        if (al_num_eq(c, 32) or al_num_eq(c, 10) or al_num_eq(c, 9) or al_num_eq(c, 13)):
            return xal_unit_mod_refs_loop(s, bytes_skip_ws(s, al_wrap((i + 1))), n, mod_map, after_lp, want_imp, has_mi, refs)
        elif (c < 32):
            return (True, refs, True)
        elif al_num_eq(c, 59):
            return xal_unit_mod_refs_loop(s, xal_mac_skip_cmt(s, al_wrap((i + 1)), n), n, mod_map, after_lp, want_imp, has_mi, refs)
        elif al_num_eq(c, 34):
            return xal_unit_mod_refs_loop(s, xal_mac_skip_str(s, al_wrap((i + 1)), n), n, mod_map, None, None, has_mi, refs)
        elif (al_num_eq(c, 124) or al_num_eq(c, 92)):
            return (True, refs, True)
        elif al_num_eq(c, 40):
            return xal_unit_mod_refs_loop(s, al_wrap((i + 1)), n, mod_map, True, None, has_mi, refs)
        elif al_truthy(xal_prescan_delim_p(c)):
            return xal_unit_mod_refs_loop(s, al_wrap((i + 1)), n, mod_map, None, None, has_mi, refs)
        else:
            e = xal_prescan_atom_end(s, i, n)
            if ((e < n) and
                (al_num_eq(al_at(s, e), 124) or
                    al_num_eq(al_at(s, e), 92) or
                    ((al_at(s, e) < 32) and
                        (not (al_num_eq(al_at(s, e), 9) or al_num_eq(al_at(s, e), 10) or al_num_eq(al_at(s, e), 13)))))):
                return (True, refs, True)
            else:
                tok = string_downcase(al_sub(s, i, e))
                sl = string_find(tok, "/", 0)
                pfx = (al_sub(tok, 0, sl) if (sl > 0) else "")
                refs1 = (map_put(refs, tok, True) if al_truthy(want_imp) else refs)
                refs2 = (map_put(refs1, pfx, True) if ((sl > 0) and (pfx in mod_map)) else refs1)
                is_imp = (al_equal(tok, "import") if al_truthy(after_lp) else None)
                is_mod = (al_equal(tok, "module") if al_truthy(after_lp) else None)
                return xal_unit_mod_refs_loop(s, e, n, mod_map, None, is_imp, (has_mi if al_truthy(has_mi) else (is_imp if al_truthy(is_imp) else is_mod)), refs2)

# Compute narrow `(values unit-types-sha unit-mods-sha)` for one unit against `pre-parts`.
def xal_unit_narrow_pre_shas(src: str, pre_parts: list[Any]):
    types_sha = al_at(pre_parts, 0)
    mod_map = al_at(pre_parts, 1)
    all_mods_sha = al_at(pre_parts, 2)
    n = al_len(src)
    has_mi, refs, cons_p = xal_unit_mod_refs_loop(src, xal_skip_shebang(src, n), n, mod_map, None, None, None, {})
    if (not al_truthy(has_mi)):
        return ("", "")
    elif al_truthy(cons_p):
        return (types_sha, all_mods_sha)
    else:
        ks = xal_sort_str_list(map_keys(refs))
        ms = xal_ref_mod_entries_loop(ks, mod_map, None)
        return (types_sha, ("" if (ms is None) else xal_sha256_multi_hex(ms)))

# Collect deterministic `"mname:entry"` strings for sorted referenced module names `ks`.
def xal_ref_mod_entries_loop(ks: XalStrlist, mod_map: dict[str, str], acc: XalStrlist) -> XalStrlist:
    if (ks is None):
        return reverse(acc)
    else:
        k = head(ks)
        return xal_ref_mod_entries_loop(tail(ks), mod_map, cons((k + ":" + al_map_get_or(mod_map, k, "")), acc))

# Probe HMAC-authenticated .xme expanded units (keyed narrowly on imported module sigs + macro items, skipping provably no-op units) and enqueue parallel 'mexp' jobs for misses.
# !caps: (!fs-ro !try)
def xal_xme_collect_loop(fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, pmset, pre_path: str, pre_sha: str, pre_parts: list[Any], comp_key: str, cache_dir: str, compiler_bin: str, secret: str, queued: XalStrset, jobs_rev: XalVeclist, entries_rev: list[Any]):
    if (fstats is None):
        return (reverse(jobs_rev), reverse(entries_rev))
    else:
        fs = head(fstats)
        idx = al_at(fs, 0)
        p = al_at(fs, 1)
        sz = al_at(fs, 2)
        h16 = al_at(fs, 4)
        src_sha = head(src_shas)
        src = head(srcs)
        if (not al_truthy(xal_unit_needs_mexp_p(src, pmset))):
            return xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, pre_parts, comp_key, cache_dir, compiler_bin, secret, queued, jobs_rev, cons(cons(None, fs), entries_rev))
        else:
            u_types_sha, u_mods_sha = xal_unit_narrow_pre_shas(src, pre_parts)
            xp = xal_xme_path_narrow(cache_dir, comp_key, idx, src_sha, u_types_sha, al_at(pre_parts, 3), u_mods_sha)
            need = (al_bool((not (xp in queued))) and al_bool((not al_truthy(xal_authentic_p(secret, xp)))))
            queued2 = (map_put(queued, xp, True) if al_truthy(need) else queued)
            jobs2 = (
                cons(
                    [
                        sym("mexp"),
                        compiler_bin,
                        p,
                        pre_path,
                        [cache_dir, idx, h16, src_sha, pre_sha, comp_key],
                        xp,
                        sz,
                        secret
                    ],
                    jobs_rev
                )
                if al_truthy(need)
                else jobs_rev
            )
            return xal_xme_collect_loop(tail(fstats), tail(src_shas), tail(srcs), pmset, pre_path, pre_sha, pre_parts, comp_key, cache_dir, compiler_bin, secret, queued2, jobs2, cons(cons(True, xp), entries_rev))

# Authenticate and hash cached .xme expanded units while collecting per-unit wave-defined macro and unqualified
# import owners from each authenticated `.xme` header and passing skipped no-op unit fstats through directly.
# !caps: (!fs-ro !try)
def xal_xme_load_fstats(entries: list[Any], secret: str, idx: int, paths_rev: XalStrlist, fstats_rev: XalVeclist, mowners: dict[str, int], iowners: dict[str, int]):
    if (entries is None):
        return (reverse(paths_rev), reverse(fstats_rev), mowners, iowners, None)
    else:
        ent = head(entries)
        if (head(ent) is None):
            fs = tail(ent)
            return xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(al_at(fs, 1), paths_rev), cons(fs, fstats_rev), mowners, iowners)
        else:
            xp = tail(ent)
            txt = xal_read_authentic(secret, xp)
            if (txt is None):
                return (None, None, {}, {}, ("Cannot read cached macro expansion: " + xp))
            else:
                meta = xal_parse_xme_meta(txt)
                if (meta is None):
                    return (None, None, {}, {}, ("Malformed cached macro expansion metadata: " + xp))
                else:
                    return xal_xme_load_fstats(tail(entries), secret, al_wrap((idx + 1)), cons(xp, paths_rev), cons([idx, xp, al_len(txt), 0, xal_hash16(txt)], fstats_rev), xal_put_owner(head(meta), idx, mowners), xal_put_owner(tail(meta), idx, iowners))

# Compute the per-unit prelude slice cache path (`xpu_<sha256>.xpu`), mixing unit index only when `defmacro` may appear.
def xal_upre_path(cache_dir: str, comp_key: str, idx: int, src_sha: str, may_mac: bool) -> str:
    parts = ([comp_key, "xpu4", str(idx), src_sha] if al_truthy(may_mac) else [comp_key, "xpu4", src_sha])
    return xal_path_join(cache_dir, ("xpu_" + xal_sha256_multi_hex(parts) + ".xpu"))

# Validate and parse one cached `(xao-unit-pre types mods has-exp self-items need-full pub-defs ext-refs)` record.
# !caps: !try
def xal_parse_upre(txt: str):
    r = try_parse_lisp(txt)
    if (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and (tail(al_at(r, 1)) is None)):
        f = head(al_at(r, 1))
        if (pairp(f) and
            al_truthy(xal_xif_proper_list_p(f)) and
            al_num_eq(xal_list_len(f), 8) and
            symbolp(head(f)) and
            al_equal(string_downcase(str(head(f))), "xao-unit-pre")):
            return f
        else:
            return None
    else:
        return None

# Clean up temporary files created by a failed or aborted `'upre` job.
# !caps: !fs
def xal_cleanup_upre_tmps(job: list[Any], ts: str):
    meta = al_at(job, 4)
    cdir = al_at(meta, 0)
    idx = al_at(meta, 1)
    suffix = ("p" + str(idx) + "_" + ts + ".aln")
    sys_unlink(xal_path_join(cdir, (".tmp_upresrc_" + suffix)))
    sys_unlink(xal_path_join(cdir, (".tmp_upreout_" + suffix)))
    return xal_cleanup_atomic_tmps(al_at(job, 5), ("upre" + str(idx)), ts)

# Execute a `'upre` job: verify source, run `xa-xao-unit-prelude-slice`, validate, and HMAC-cache `.xpu`.
# !caps: (!io !fs !exec)
def xal_exec_upre_job_nt(job: list[Any], ts: str):
    comp = al_at(job, 1)
    src_path = al_at(job, 2)
    meta = al_at(job, 4)
    out = al_at(job, 5)
    secret = al_at(job, 7)
    cdir = al_at(meta, 0)
    idx = al_at(meta, 1)
    src_h16 = al_at(meta, 2)
    src_sha = al_at(meta, 3)
    source = xal_read_matching_source_notry(src_path, src_h16)
    suffix = ("p" + str(idx) + "_" + ts + ".aln")
    src_tmp = xal_path_join(cdir, (".tmp_upresrc_" + suffix))
    out_tmp = xal_path_join(cdir, (".tmp_upreout_" + suffix))
    if ((source is None) or (not al_equal(xal_sha256_hex(source), src_sha))):
        return ("Source changed during XAO build: " + src_path)
    else:
        bytes_write_file(source, src_tmp, 420)
        res = sys_exec(
            [
                comp,
                "--call",
                "xa-xao-unit-prelude-slice",
                "--aln-file-arg",
                src_tmp,
                "--arg",
                str(idx),
                "--format-program",
                "--out",
                out_tmp
            ],
            ""
        )
        rc = head(res)
        sys_unlink(src_tmp)
        if (not al_num_eq(rc, 0)):
            sys_unlink(out_tmp)
            if al_truthy(xal_xao6_missing_err_p(head(tail(res)), nth(2, res))):
                return "__xal_upre_unsupported__"
            else:
                return bytes_concat(
                    [
                        "Compiler failed for ",
                        src_path,
                        " (prelude slice, rc=",
                        str(rc),
                        "):\nstdout: ",
                        xal_tail_str(head(tail(res)), 800),
                        "\nstderr: ",
                        xal_tail_str(nth(2, res), 800)
                    ]
                )
        else:
            st = sys_stat(out_tmp)
            if ((st is None) or (head(st) <= 0)):
                sys_unlink(out_tmp)
                return ("Compiler produced empty prelude slice for " + src_path)
            else:
                txt = read_file(out_tmp)
                sys_unlink(out_tmp)
                if (xal_parse_upre(txt) is None):
                    return ("Compiler produced malformed prelude slice for " + src_path)
                elif al_truthy(xal_atomic_write_auth_ts(secret, txt, out, 420, ("upre" + str(idx)), ts)):
                    return None
                else:
                    return ("Failed writing prelude slice for " + src_path)

# Probe cached per-unit `.xpu` slices and queue parallel `'upre` jobs for misses.
# !caps: (!fs-ro !try)
def xal_upre_collect_loop(fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, queued: XalStrset, jobs_rev: XalVeclist, entries_rev: list[Any]):
    if (fstats is None):
        return (reverse(jobs_rev), reverse(entries_rev))
    else:
        fs = head(fstats)
        idx = al_at(fs, 0)
        p = al_at(fs, 1)
        sz = al_at(fs, 2)
        h16 = al_at(fs, 4)
        src_sha = head(src_shas)
        src = head(srcs)
        xp = xal_upre_path(cache_dir, comp_key, idx, src_sha, xal_may_have_defmacro_p(src))
        hit = xal_read_authentic(secret, xp)
        if al_truthy(hit):
            return xal_upre_collect_loop(tail(fstats), tail(src_shas), tail(srcs), comp_key, cache_dir, compiler_bin, secret, queued, jobs_rev, cons(cons(sym("hit"), hit), entries_rev))
        else:
            need = al_bool((not (xp in queued)))
            queued2 = (map_put(queued, xp, True) if al_truthy(need) else queued)
            jobs2 = (
                cons([sym("upre"), compiler_bin, p, None, [cache_dir, idx, h16, src_sha], xp, sz, secret], jobs_rev)
                if al_truthy(need)
                else jobs_rev
            )
            return xal_upre_collect_loop(tail(fstats), tail(src_shas), tail(srcs), comp_key, cache_dir, compiler_bin, secret, queued2, jobs2, cons(cons(sym("miss"), xp), entries_rev))

# Merge `(name arity)` type pairs into `tmap` (last definition wins, matching `xa-xao-prescan-types`).
def xal_upre_merge_types(ts, tmap):
    if (not pairp(ts)):
        return tmap
    else:
        e = head(ts)
        nm = (string_downcase(head(e)) if (pairp(e) and stringp(head(e))) else "")
        return xal_upre_merge_types(tail(ts), (tmap if al_num_eq(al_len(nm), 0) else map_put(tmap, nm, e)))

# Convert a merged type-entry map into a deterministically sorted list of `(name arity)` pairs.
def xal_upre_types_list(ks: XalStrlist, tmap, acc):
    if (ks is None):
        return reverse(acc)
    else:
        return xal_upre_types_list(tail(ks), tmap, cons(tmap.get(head(ks)), acc))

# Insert a list of lowercase symbol names into a set map.
def xal_upre_put_strs(xs, acc):
    if (not pairp(xs)):
        return acc
    else:
        return xal_upre_put_strs(tail(xs), (map_put(acc, string_downcase(head(xs)), True) if stringp(head(xs)) else acc))

# Insert qualified `mname/exp` names for each module's export list into `pub-set`.
def xal_upre_put_mod_pubs(ms, pub_set):
    if (not pairp(ms)):
        return pub_set
    else:
        e = head(ms)
        mnm = (string_downcase(head(e)) if (pairp(e) and stringp(head(e))) else "")
        exps = (head(tail(e)) if (pairp(e) and pairp(tail(e))) else None)
        return xal_upre_put_mod_pubs(tail(ms), (pub_set if al_num_eq(al_len(mnm), 0) else xal_upre_put_mod_exps(mnm, exps, pub_set)))

# Insert `mnm/exp` and `@t:mnm/exp` entries for one module's export list into `pub-set`.
def xal_upre_put_mod_exps(mnm: str, exps, pub_set):
    if (not pairp(exps)):
        return pub_set
    else:
        return xal_upre_put_mod_exps(mnm, tail(exps), (
            (
                lambda q:
                    map_put(map_put(pub_set, q, True), ("@t:" + q), True)
            )((mnm + "/" + string_downcase(head(exps))))
            if stringp(head(exps))
            else pub_set
        ))

# Return true if any external macro reference in `refs` matches a public definition in `pub-set`.
def xal_upre_refs_hit_pub_p(refs: XalStrlist, pub_set) -> bool:
    if (refs is None):
        return None
    elif (head(refs) in pub_set):
        return True
    else:
        return xal_upre_refs_hit_pub_p(tail(refs), pub_set)

# Merge `(mname exps typs nullaries macs)` entries from one unit slice, rejecting duplicate module names.
def xal_upre_merge_mods(ms, seen, acc_rev):
    if (not pairp(ms)):
        return (seen, acc_rev, None)
    else:
        e = head(ms)
        nm = (string_downcase(head(e)) if (pairp(e) and stringp(head(e))) else "")
        if al_num_eq(al_len(nm), 0):
            return xal_upre_merge_mods(tail(ms), seen, acc_rev)
        elif (nm in seen):
            return (seen, acc_rev, ("Module error: duplicate module " + nm))
        else:
            return xal_upre_merge_mods(tail(ms), map_put(seen, nm, True), cons(e, acc_rev))

# Merge self-contained `xao-pre-item`/`xao-pre-alias` items, flagging duplicate exported macro names as `dup-p`.
def xal_upre_merge_items(items, mseen, acc_rev, dup_p):
    if (not pairp(items)):
        return (mseen, acc_rev, dup_p)
    else:
        it = head(items)
        is_mac = (
            (
                (
                    (
                        (
                            (
                                lambda fm:
                                    (
                                        pairp(fm) and
                                        (
                                            symbolp(head(fm)) and
                                            (
                                                al_equal(string_downcase(str(head(fm))), "defmacro") and
                                                (pairp(tail(fm)) and symbolp(nth(1, fm)))
                                            )
                                        )
                                    )
                            )(nth(2, it))
                            if pairp(tail(tail(it)))
                            else None
                        )
                        if pairp(tail(it))
                        else None
                    )
                    if al_equal(string_downcase(str(head(it))), "xao-pre-item")
                    else None
                )
                if symbolp(head(it))
                else None
            )
            if pairp(it)
            else None
        )
        mnm = (string_downcase(str(nth(1, nth(2, it)))) if al_truthy(is_mac) else "")
        if (al_truthy(is_mac) and (mnm in mseen)):
            return xal_upre_merge_items(tail(items), mseen, cons(it, acc_rev), True)
        else:
            return xal_upre_merge_items(tail(items), (map_put(mseen, mnm, True) if al_truthy(is_mac) else mseen), cons(it, acc_rev), dup_p)

# Format a list of S-expressions separated by newlines.
def xal_format_sexp_lines(xs, acc) -> str:
    if (xs is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_format_sexp_lines(tail(xs), cons("\n", cons(format_sexp(head(xs)), acc)))

# Load and merge all cached `.xpu` slices; returns `(values status pre-txt err)` where status is `'priv-only`, `'empty`, `'ok`, or `'full`.
# Falls back to `'full` whenever any unit's exported macro references a symbol publicly defined by any manifest unit.
# !caps: (!fs-ro !try)
def xal_upre_load_merge(entries, secret, tmap, mseen, mods_rev, macseen, items_rev, pub_set, ext_set, has_exp, need_full):
    if (entries is None):
        types_list = (
            None
            if al_num_eq(al_len(tmap), 0)
            else xal_upre_types_list(xal_sort_str_list(map_keys(tmap)), tmap, None)
        )
        hit_pub = xal_upre_refs_hit_pub_p(map_keys(ext_set), pub_set)
        if (al_truthy(need_full) or al_truthy(hit_pub)):
            return (sym("full"), "", None)
        elif (not al_truthy(has_exp)):
            i1 = (None if (mods_rev is None) else [[sym("xao-pre-mods"), reverse(mods_rev)]])
            i2 = (i1 if (types_list is None) else cons([sym("xao-pre-types"), types_list], i1))
            if (i2 is None):
                return (sym("empty"), "", None)
            else:
                return (sym("priv-only"), xal_format_sexp_lines(i2, None), None)
        else:
            i0 = reverse(items_rev)
            i1 = (i0 if (mods_rev is None) else cons([sym("xao-pre-mods"), reverse(mods_rev)], i0))
            i2 = (i1 if (types_list is None) else cons([sym("xao-pre-types"), types_list], i1))
            return (sym("ok"), xal_format_sexp_lines(i2, None), None)
    else:
        ent = head(entries)
        txt = (tail(ent) if al_eq(head(ent), sym("hit")) else xal_read_authentic(secret, tail(ent)))
        if (txt is None):
            return (sym("full"), "", ("Cannot read cached prelude slice: " + ("<hit>" if al_eq(head(ent), sym("hit")) else tail(ent))))
        else:
            f = xal_parse_upre(txt)
            if (f is None):
                return (sym("full"), "", "Malformed cached prelude slice")
            else:
                tmap2 = xal_upre_merge_types(nth(1, f), tmap)
                mseen2, mods2, merr = xal_upre_merge_mods(nth(2, f), mseen, mods_rev)
                if al_truthy(merr):
                    return (sym("full"), "", merr)
                else:
                    macseen2, items2, dup_p = xal_upre_merge_items(nth(4, f), macseen, items_rev, None)
                    pub2 = xal_upre_put_mod_pubs(nth(2, f), xal_upre_put_strs(nth(6, f), pub_set))
                    ext2 = xal_upre_put_strs(nth(7, f), ext_set)
                    return xal_upre_load_merge(tail(entries), secret, tmap2, mseen2, mods2, macseen2, items2, pub2, ext2, (has_exp if al_truthy(has_exp) else al_bool((not (nth(3, f) is None)))), (need_full if al_truthy(need_full) else (True if (not (nth(5, f) is None)) else dup_p)))

# When any manifest file has a defmacro, build or assemble the prelude from cached per-unit slices (falling back to
# whole-manifest extraction only when exported macros reference manifest-defined helpers/overrides or macro generators)
# and expand affected units in parallel (.xme).
# !caps: (!io !fs !exec !actors !try)
def xal_prepare_macro_fstats_with(user_paths, fstats, src_map, comp_key, cache_dir, compiler_bin, secret, nw):
    has_mac, herr = xal_any_has_defmacro_loop_with(fstats, src_map)
    if al_truthy(herr):
        return (None, None, None, "", {}, {}, herr)
    elif (has_mac is None):
        return (user_paths, fstats, src_map, "", {}, {}, None)
    else:
        src_shas, srcs, cerr = xal_package_unit_srcs_loop_with(fstats, src_map, None, None)
        if al_truthy(cerr):
            return (None, None, None, "", {}, {}, cerr)
        else:
            ts = str(sys_time_ns())
            ujobs, uentries = xal_upre_collect_loop(fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, {}, None, None)
            uerr = xal_run_compile_jobs(ujobs, nw)
            if (al_truthy(uerr) and al_equal(uerr, "__xal_upre_unsupported__")):
                eff_p, eff_f, pre_txt, xme_m, xme_i, err = xal_prepare_macro_fstats_full(user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
                return (eff_p, eff_f, (src_map if al_num_eq(al_len(pre_txt), 0) else None), pre_txt, xme_m, xme_i, err)
            elif al_truthy(uerr):
                return (None, None, None, "", {}, {}, uerr)
            else:
                ust, pre_txt, merr = xal_upre_load_merge(uentries, secret, {}, {}, None, {}, None, {}, {}, None, None)
                if al_truthy(merr):
                    return (None, None, None, "", {}, {}, merr)
                elif al_eq(ust, sym("empty")):
                    return (user_paths, fstats, src_map, "", {}, {}, None)
                elif (al_eq(ust, sym("ok")) or al_eq(ust, sym("priv-only"))):
                    eff_p, eff_f, pt, xme_m, xme_i, err = xal_macro_fstats_from_prelude(pre_txt, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
                    return (eff_p, eff_f, None, pt, xme_m, xme_i, err)
                else:
                    eff_p, eff_f, pt, xme_m, xme_i, err = xal_prepare_macro_fstats_full(user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
                    return (eff_p, eff_f, (src_map if al_num_eq(al_len(pt), 0) else None), pt, xme_m, xme_i, err)

# Path of the authenticated memo of the macro prelude extracted from one exact ordered list of unit sources: the
# extraction is a pure function of the compiler and those sources, so a plan miss over unchanged sources (warm objects)
# skips re-parsing every unit in a compiler process.
def xal_prelude_memo_path(cache_dir: str, comp_key: str, src_shas: XalStrlist) -> str:
    return xal_path_join(
        cache_dir,
        ("xmq_" + xal_sha256_multi_hex(cons(comp_key, cons("xmpq1", src_shas))) + ".xmq")
    )

# Package the unit sources (one quoted string per unit, in manifest order) as the macro-prelude extractor's input.
def xal_package_all_src(srcs: XalStrlist, acc: XalStrlist) -> str:
    if (srcs is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_package_all_src(tail(srcs), cons("\n", cons(format_sexp(head(srcs)), acc)))

# Run the compiler's whole-manifest macro-prelude extraction over the packaged unit sources, returning
# (values prelude-text nil) or (values nil error).
# !caps: (!fs !exec !try)
def xal_extract_macro_prelude(srcs: XalStrlist, compiler_bin: str, cache_dir: str, ts: str):
    all_tmp = xal_path_join(cache_dir, (".tmp_mall_" + ts + ".aln"))
    pre_tmp = xal_path_join(cache_dir, (".tmp_mpre_out_" + ts + ".aln"))
    wr = xa_try((lambda : bytes_write_file(xal_package_all_src(srcs, None), all_tmp, 420)))
    if (not al_eq(al_at(wr, 0), sym("ok"))):
        sys_unlink(all_tmp)
        return (None, ("Failed writing macro prelude input: " + al_at(wr, 1)))
    else:
        res = sys_exec(
            [
                compiler_bin,
                "--call",
                "xa-xao-macro-prelude-srcs",
                "--aln-file-arg",
                all_tmp,
                "--format-program",
                "--out",
                pre_tmp
            ],
            ""
        )
        rc = head(res)
        sys_unlink(all_tmp)
        if (not al_num_eq(rc, 0)):
            sys_unlink(pre_tmp)
            return (None, bytes_concat(
                [
                    "Compiler failed extracting manifest macro prelude (rc=",
                    str(rc),
                    "):\nstdout: ",
                    xal_tail_str(head(tail(res)), 800),
                    "\nstderr: ",
                    xal_tail_str(nth(2, res), 800)
                ]
            ))
        else:
            st = sys_stat(pre_tmp)
            if ((st is None) or (head(st) < 0)):
                sys_unlink(pre_tmp)
                return (None, "Compiler produced no macro prelude output")
            else:
                rd = ([sym("ok"), ""] if al_num_eq(head(st), 0) else xa_try((lambda : read_file(pre_tmp))))
                sys_unlink(pre_tmp)
                if (not al_eq(al_at(rd, 0), sym("ok"))):
                    return (None, ("Failed reading macro prelude output: " + al_at(rd, 1)))
                elif (not al_eq(al_at(try_parse_lisp(al_at(rd, 1)), 0), sym("ok"))):
                    return (None, "Compiler produced malformed manifest macro prelude")
                else:
                    return (al_at(rd, 1), None)

# Cache the extracted prelude (.xmp) and expand only the units that use its macros (.xme), in parallel, using narrow per-unit keys.
# !caps: (!io !fs !exec !actors !try)
def xal_macro_fstats_from_prelude(pre_txt: str, user_paths: XalStrlist, fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, nw: int, ts: str):
    if al_num_eq(al_len(pre_txt), 0):
        return (user_paths, fstats, "", {}, {}, None)
    else:
        pre_sha = xal_sha256_multi_hex([comp_key, "xmac2", pre_txt])
        pre_path = xal_path_join(cache_dir, ("xmp_" + pre_sha + ".xmp"))
        existing_pre = xal_read_authentic(secret, pre_path)
        pre_res = (
            [sym("ok"), True]
            if ((not (existing_pre is None)) and al_equal(existing_pre, pre_txt))
            else xa_try((lambda : xal_atomic_write_auth_ts(secret, pre_txt, pre_path, 420, "xmp", ts)))
        )
        if (not al_eq(al_at(pre_res, 0), sym("ok"))):
            xal_cleanup_atomic_tmps(pre_path, "xmp", ts)
            return (None, None, "", {}, {}, ("Failed writing macro prelude cache: " + pre_path + " (" + al_at(pre_res, 1) + ")"))
        elif (not al_truthy(al_at(pre_res, 1))):
            return (None, None, "", {}, {}, ("Failed writing macro prelude cache: " + pre_path))
        else:
            pmset = xal_prelude_macro_names(pre_txt)
            pre_parts = xal_split_prelude(pre_txt, pre_sha)
            jobs, entries = xal_xme_collect_loop(fstats, src_shas, srcs, pmset, pre_path, pre_sha, pre_parts, comp_key, cache_dir, compiler_bin, secret, {}, None, None)
            jerr = xal_run_compile_jobs(jobs, nw)
            if al_truthy(jerr):
                return (None, None, "", {}, {}, jerr)
            else:
                eff_paths, eff_fstats, xme_m, xme_i, lerr = xal_xme_load_fstats(entries, secret, 0, None, None, {}, {})
                if al_truthy(lerr):
                    return (None, None, "", {}, {}, lerr)
                else:
                    return (eff_paths, eff_fstats, pre_txt, xme_m, xme_i, None)

# Fallback whole-manifest prelude extraction (used only when a unit has cross-unit macro helpers/generators).
# !caps: (!io !fs !exec !actors !try)
def xal_prepare_macro_fstats_full(user_paths: XalStrlist, fstats: XalVeclist, src_shas: XalStrlist, srcs: XalStrlist, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, nw: int, ts: str):
    memo_path = xal_prelude_memo_path(cache_dir, comp_key, src_shas)
    memo = xal_read_authentic(secret, memo_path)
    if (not (memo is None)):
        return xal_macro_fstats_from_prelude(memo, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)
    else:
        pre_txt, perr = xal_extract_macro_prelude(srcs, compiler_bin, cache_dir, ts)
        if al_truthy(perr):
            return (None, None, "", {}, {}, perr)
        else:
            mw = xa_try((lambda : xal_atomic_write_auth_ts(secret, pre_txt, memo_path, 420, "xmq", ts)))
            if (al_eq(al_at(mw, 0), sym("ok")) and al_truthy(al_at(mw, 1))):
                None
            else:
                xal_cleanup_atomic_tmps(memo_path, "xmq", ts)
            return xal_macro_fstats_from_prelude(pre_txt, user_paths, fstats, src_shas, srcs, comp_key, cache_dir, compiler_bin, secret, nw, ts)

# When any manifest file has a defmacro, extract (or reuse per-unit slices) shared macro prelude (.xmp) and expand only
# affected units in parallel (.xme).
# !caps: (!io !fs !exec !actors !try)
def xal_prepare_macro_fstats(user_paths: XalStrlist, fstats: XalVeclist, comp_key: str, cache_dir: str, compiler_bin: str, secret: str, nw: int):
    eff_p, eff_f, _sm, pre_txt, xme_m, xme_i, err = xal_prepare_macro_fstats_with(user_paths, fstats, None, comp_key, cache_dir, compiler_bin, secret, nw)
    return (eff_p, eff_f, pre_txt, xme_m, xme_i, err)

# Compute each unit's obj-id, externs + XIF1 slice, and content cache key, keeping authenticated hit .xao2 bytes in raws-map and queuing parallel 'user' compile jobs for misses.
# !caps: (!fs-ro !try)
def xal_plan_user_objs(orig_paths, paths, hashes, sizes, sums, idx, compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, used_ids, x2paths_rev, jobs_rev, uhits, umisses, raws_map):
    if (paths is None):
        return [reverse(x2paths_rev), reverse(jobs_rev), uhits, umisses, raws_map]
    else:
        orig_path = head(orig_paths)
        src_path = head(paths)
        src_h16 = head(hashes)
        src_sz = head(sizes)
        sum_2 = head(sums)
        base_id = ("o" + xal_hash8(orig_path) + "_")
        obj_id = ((base_id + str(idx) + "_") if (base_id in used_ids) else base_id)
        nused = map_put(used_ids, obj_id, True)
        cbin = al_at(sum_2, 5)
        pbin = al_at(sum_2, 10)
        ibin = al_at(sum_2, 6)
        xms = xal_xif_mods_for(idx, cbin, pbin, ibin, ictx)
        xcbin = (cbin if al_num_eq(al_len(al_at(xms, 2)), 0) else (cbin + al_at(xms, 2)))
        exts_raw = (
            xal_collect_externs_bin(xcbin, 0, al_len(xcbin), gmap, umap, cmap, None)
            if al_num_eq(al_len(ibin), 0)
            else (
                lambda self_sigs:
                    (
                        lambda em0:
                            (
                                lambda em1:
                                    xal_map_to_alist(map_keys(em1), em1, None)
                            )(xal_collect_import_externs(ibin, 0, al_len(ibin), mod_sig_map, self_sigs, em0))
                    )(xal_collect_externs_map(xcbin, 0, al_len(xcbin), gmap, umap, cmap, {}))
            )(xal_collect_tbin_set(al_at(sum_2, 4), 0, al_len(al_at(sum_2, 4)), {}))
        )
        selfrec = (al_at(ictx, 0)).get(idx)
        exts = xal_sort_by_car_str(
            xal_xif_drop_self(
                xal_tgen_add_externs(exts_raw, al_at(xms, 3)),
                xal_xif_self_names(al_at(selfrec, 2), {}),
                None
            )
        )
        ext_bytes = (xal_format_externs(exts) + xal_xif_items_with_pins(xal_xif_text_of(xms, xcbin, ictx), xal_xif_pin_for(ictx, idx)))
        key_parts = (
            [compiler_key, "xif5", obj_id, src_h16, ext_bytes]
            if al_num_eq(al_len(global_decls_h16), 0)
            else [compiler_key, "xif5", obj_id, src_h16, ext_bytes, global_decls_h16]
        )
        key16 = xal_hash16_multi(key_parts)
        raw_stem = xal_strip_ext(xal_path_basename(orig_path))
        stem = xal_safe_stem(raw_stem, ("eng" + str(idx)))
        x2path = xal_path_join(cache_dir, (stem + "_" + key16 + ".xao2"))
        raw_hit = xal_read_authentic(secret, x2path)
        if al_truthy(raw_hit):
            return xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), jobs_rev, al_wrap((uhits + 1)), umisses, map_put(raws_map, x2path, raw_hit))
        else:
            tc_mode = (tail(tgt_tag) if pairp(tgt_tag) else "")
            real_tgt = (head(tgt_tag) if pairp(tgt_tag) else tgt_tag)
            job = [
                sym("user"),
                compiler_bin,
                src_path,
                obj_id,
                [stem, ext_bytes, cache_dir, idx, src_h16, orig_path, real_tgt, tc_mode],
                x2path,
                src_sz,
                secret
            ]
            return xal_plan_user_objs(tail(orig_paths), tail(paths), tail(hashes), tail(sizes), tail(sums), al_wrap((idx + 1)), compiler_bin, compiler_key, cache_dir, secret, gmap, umap, cmap, mod_sig_map, global_decls_h16, ictx, tgt_tag, nused, cons(x2path, x2paths_rev), cons(job, jobs_rev), uhits, al_wrap((umisses + 1)), raws_map)

# Plan all manifest user .xao2 objects using merged signatures, module index, global decl hash, and XIF1 context, returning hit raw bytes in raws-map.
# !caps: (!fs-ro !try)
def xal_plan_all_objs(orig_paths, paths, hashes, sizes, sums, cfg, raws_map):
    gmap = al_at(cfg, 3)
    umap = al_at(cfg, 4)
    cmap = al_at(cfg, 5)
    tgt_tag = al_vec_get_or(cfg, 8, None)
    mod_sig_map = xal_build_mod_sig_map(sums, gmap, umap, cmap)
    gdecls = xal_collect_global_decls_h16(sums, None, None)
    r = xal_plan_user_objs(orig_paths, paths, hashes, sizes, sums, 0, al_at(cfg, 0), al_at(cfg, 1), al_at(cfg, 2), al_at(cfg, 6), gmap, umap, cmap, mod_sig_map, gdecls, al_at(cfg, 7), tgt_tag, {}, None, None, 0, 0, raws_map)
    return (al_at(r, 0), al_at(r, 1), al_at(r, 2), al_at(r, 3), al_at(r, 4))

# Convert nanoseconds to rounded tenths of a millisecond for build timing summaries.
def xal_ns_to_ms10(ns: int) -> int:
    return al_wrap((al_wrap((ns + 50000)) // 100000))

# Format tenths of a millisecond as '<whole>.<frac>'.
def xal_fmt_ms10(ms10: int) -> str:
    return (str(al_wrap((ms10 // 10))) + "." + str((ms10 % 10)))

# Clean up an unused preflight staging directory when a build aborts before ELF publication.
# !caps: !exec
def xal_cleanup_stage_info(stage_info):
    if (al_truthy(stage_info) and al_eq(al_at(stage_info, 0), sym("stage"))):
        return xal_rm_empty_stage(al_at(stage_info, 1))
    else:
        return None

# Abort a build: drop the preflight staging dir (if any) and return `(values nil err)`.
# local
# !caps: !exec
def xal_fail_staged(stage_info, err):
    xal_cleanup_stage_info(stage_info)
    return (None, err)

# Shared load+link tail for both plan-hit fast path and full incremental build path
# !caps: (!io !fs !exec !actors !try)
def xal_finish_build_staged(all_x2s, verified_raws, raws_map, meta, t_tot0, scan_ns, comp_ns, stage_info):
    out_elf = al_at(meta, 0)
    manifest_path = al_at(meta, 1)
    compiler_bin = al_at(meta, 2)
    cache_dir = al_at(meta, 3)
    n_user = al_at(meta, 4)
    include_stdlib = al_at(meta, 5)
    hits = al_at(meta, 6)
    misses_tot = al_at(meta, 7)
    uhits = al_at(meta, 8)
    umisses = al_at(meta, 9)
    rt_hit = al_at(meta, 10)
    std_hit = al_at(meta, 11)
    nw = al_at(meta, 12)
    bss_size = al_at(meta, 13)
    t_load0 = sys_time_ns()
    eff_stage = (
        [sym("priv"), al_at(stage_info, 1), str(sys_time_ns())]
        if (al_truthy(stage_info) and al_eq(al_at(stage_info, 0), sym("priv")))
        else stage_info
    )
    loaded, lerr = xal_load_xao2_seq_map(al_at(meta, 14), all_x2s, verified_raws, raws_map, None)
    if al_truthy(lerr):
        return xal_fail_staged(stage_info, lerr)
    else:
        rt_obj = map_put(head(loaded), 2, True)
        all_objs = cons(rt_obj, tail(loaded))
        load_ns = al_wrap((sys_time_ns() - t_load0))
        t_link0 = sys_time_ns()
        lstats, lkerr = xal_link_xao_objects_staged(all_objs, out_elf, bss_size, nw, eff_stage)
        if al_truthy(lkerr):
            return xal_fail_staged(stage_info, lkerr)
        else:
            link_ns = al_wrap((sys_time_ns() - t_link0))
            tot_ns = al_wrap((sys_time_ns() - t_tot0))
            return ([
                out_elf,
                manifest_path,
                compiler_bin,
                cache_dir,
                xal_list_len(all_objs),
                n_user,
                include_stdlib,
                hits,
                misses_tot,
                uhits,
                umisses,
                rt_hit,
                std_hit,
                xal_ns_to_ms10(scan_ns),
                xal_ns_to_ms10(comp_ns),
                xal_ns_to_ms10(load_ns),
                xal_ns_to_ms10(link_ns),
                xal_ns_to_ms10(tot_ns),
                al_at(lstats, 1),
                al_at(lstats, 2),
                al_at(lstats, 3),
                al_at(lstats, 5),
                al_at(lstats, 6),
                al_at(lstats, 7),
                al_at(lstats, 8)
            ], None)

# Main incremental build entry: returns (values stats-vec err-or-nil)
# Reap temp files orphaned by a killed link: ONLY regular, user-owned, non-symlink files named
# `.tmp_*` directly inside the validated cache dir and older than ALIEN_XAO_TMP_AGE_MIN minutes
# (default 60; a non-numeric value falls back to 60). Live links keep their temps younger than that.
def xal_reap_stale_tmps_script() -> str:
    return ("age=${ALIEN_XAO_TMP_AGE_MIN:-60}; case \"$age\" in ''|*[!0-9]*) age=60;; esac; " + "if xp_bsd; then (cd -P -- \"$directory\" && /usr/bin/find . ! -name . -prune -type f -user \"$me\" " + "-name '.tmp_*' -mmin \"+$age\" -exec /bin/rm -f -- {} +) 2>/dev/null || true; else " + "/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" " + "-name '.tmp_*' -mmin \"+$age\" -delete 2>/dev/null || true; fi; ")

# Remove cache files of the pre-SHA-256 formats (exact names this tool used to generate, never produced by
# the current formats): `_sigs_v1..v5.bin`, `_plan_v1.bin`, `<stem>_<16 hex>.xao2` (current objects carry a 64-hex
# key, so the last `_` is followed by 64 hex digits and cannot match), `xif_<16 hex>.xif`, `xme_<16 hex>.xme`.
# Every file this tool ever wrote carries an HMAC sidecar `<file>.mac`, so a name match alone is not enough: an
# old-format file is removed ONLY together with its regular, user-owned, non-symlink sidecar (look-alike user files
# without a sidecar stay), and an old-format sidecar whose data file is gone is removed as an orphan.
# Regular, user-owned, non-symlink files directly inside the validated cache dir only.
def xal_reap_old_format_script() -> str:
    return ("(if xp_bsd; then cd -P -- \"$directory\" || exit 1; set -- -E . ! -name . -prune -type f -user \"$me\"; else " + "set -- \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 -type f -user \"$me\" -regextype posix-extended; fi; " + "/usr/bin/find \"$@\" -regex '.*/(_sigs_v[1-5][.]bin|_plan_v1[.]bin|[^/]+_[0-9a-f]{16}[.]xao2|xif_[0-9a-f]{16}[.]xif|xme_[0-9a-f]{16}[.]xme)([.]mac)?' " + "-exec /bin/sh -c 'for f; do case \"$f\" in " + "*.mac) d=${f%.mac}; if [ ! -e \"$d\" ] && [ ! -L \"$d\" ]; then /bin/rm -f -- \"$f\"; fi;; " + "*) m=\"$f.mac\"; if [ -f \"$m\" ] && [ ! -L \"$m\" ] && [ -O \"$m\" ]; then /bin/rm -f -- \"$f\" \"$m\"; fi;; " + "esac; done' _ {} +) 2>/dev/null || true; ")

# Return true if string `s` contains `rem` consecutive lowercase hex bytes starting at `i`.
def xal_hex_run_p(s, i, rem):
    if (rem <= 0):
        return True
    else:
        b = al_at(s, i)
        if (((b >= 48) and (b <= 57)) or ((b >= 97) and (b <= 102))):
            return xal_hex_run_p(s, al_wrap((i + 1)), al_wrap((rem - 1)))
        else:
            return None

# Return true if `s` has `_<16 lowercase hex>` immediately before `end` (matching legacy 16-hex cache keys, not 64-hex SHA-256 keys).
def xal_legacy_hex16_before_p(s, end):
    return (
        (
            xal_hex_run_p(s, al_wrap((end - 16)), 16)
            if al_num_eq(al_at(s, al_wrap((end - 17))), 95)
            else None
        )
        if (end >= 18)
        else None
    )

# Test whether a filename matches a pre-SHA-256 legacy cache file (_sigs_v1..5, _plan_v1, or _<16 hex>.{xao2,xif,xme}[.mac]).
def xal_may_be_legacy_entry_p(name):
    n = al_len(name)
    if ((n >= 12) and
        al_truthy(string_eq_at(name, 0, "_sigs_v")) and
        (al_at(name, 7) >= 49) and
        (al_at(name, 7) <= 53)):
        return True
    elif ((n >= 12) and al_truthy(string_eq_at(name, 0, "_plan_v1.bin"))):
        return True
    elif ((n >= 23) and al_truthy(string_eq_at(name, al_wrap((n - 5)), ".xao2"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 5)))
    elif ((n >= 27) and al_truthy(string_eq_at(name, al_wrap((n - 9)), ".xao2.mac"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 9)))
    elif ((n >= 22) and al_truthy(string_eq_at(name, al_wrap((n - 4)), ".xif"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    elif ((n >= 26) and al_truthy(string_eq_at(name, al_wrap((n - 8)), ".xif.mac"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    elif ((n >= 22) and al_truthy(string_eq_at(name, al_wrap((n - 4)), ".xme"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 4)))
    elif ((n >= 26) and al_truthy(string_eq_at(name, al_wrap((n - 8)), ".xme.mac"))):
        return xal_legacy_hex16_before_p(name, al_wrap((n - 8)))
    else:
        return None

# Scan sys-readdir entries of a cache directory to decide whether stale-.tmp_ or legacy-format reaping is needed.
def xal_scan_reap_needs_loop(ents, need_tmp, need_old):
    if ((ents is None) or (al_truthy(need_tmp) and al_truthy(need_old))):
        return (need_tmp, need_old)
    else:
        nm = head(ents)
        nt = (
            need_tmp
            if al_truthy(need_tmp)
            else (string_eq_at(nm, 0, ".tmp_") if (al_len(nm) >= 5) else None)
        )
        no = (need_old if al_truthy(need_old) else xal_may_be_legacy_entry_p(nm))
        return xal_scan_reap_needs_loop(tail(ents), nt, no)

# Inspect a directory natively with sys-readdir to skip unnecessary reap find subprocesses on clean caches.
# !caps: (!fs-ro !try)
def xal_cache_reap_needs(dir):
    rd = xa_try((lambda : sys_readdir(dir)))
    if al_eq(al_at(rd, 0), sym("ok")):
        return xal_scan_reap_needs_loop(al_at(rd, 1), None, None)
    else:
        return (True, True)

# POSIX shell snippet verifying every direct child of $directory is a regular, user-owned, non-group/world-writable, nlink==1 file
# using one batched stat call (<=200 entries) with automatic /usr/bin/find fallback for large directories or concurrent races.
def xal_check_cache_entries_script():
    return ("_ce_find() { if xp_bsd; then for _ce in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " + "[ -e \"$_ce\" ] || [ -L \"$_ce\" ] || continue; _cs=$(st '%u %a %h %F' \"$_ce\") || return 1; _ce_check || return 1; done; return 0; fi; " + "bad=$(/usr/bin/find \"$directory\" -ignore_readdir_race -mindepth 1 -maxdepth 1 \\( ! -type f -o ! -uid \"$me\" -o -perm /022 -o -links +1 \\) -print -quit); [ -z \"$bad\" ]; }; " + "_ce_check() ( _nl=$(printf '\\n_'); _nl=${_nl%_}; " + "set -f; IFS=$_nl; for _ln in $_cs; do " + "_eu=${_ln%% *}; _r=${_ln#* }; _ea=${_r%% *}; _r=${_r#* }; _eh=${_r%% *}; _ef=${_r#* }; " + "[ \"$_eu\" = \"$me\" ] && [ $((0$_ea & 022)) -eq 0 ] && [ \"$_eh\" = 1 ] && " + "{ [ \"$_ef\" = 'regular file' ] || [ \"$_ef\" = 'regular empty file' ]; } || exit 1; " + "done; ); " + "set --; _cnt=0; _over=0; for _e in \"$directory\"/* \"$directory\"/.[!.]* \"$directory\"/..?*; do " + "[ -e \"$_e\" ] || [ -L \"$_e\" ] || continue; _cnt=$((_cnt+1)); if [ \"$_cnt\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; if [ \"$_over\" -eq 1 ]; then _ce_find; elif [ $# -gt 0 ]; then " + "if _cs=$(st '%u %a %h %F' \"$@\" 2>/dev/null); then _ce_check; else _ce_find; fi; fi; ")

# Tail-recursively scan a string for disallowed ASCII control bytes (NUL..US or DEL).
def xal_has_bad_ctrl_loop(s, i, n):
    if (i >= n):
        return None
    elif ((al_at(s, i) < 32) or al_num_eq(al_at(s, i), 127)):
        return True
    else:
        return xal_has_bad_ctrl_loop(s, al_wrap((i + 1)), n)

# Return true if a path contains unsafe ASCII control bytes.
def xal_has_bad_ctrl_p(s):
    if (s is None):
        return None
    else:
        return xal_has_bad_ctrl_loop(s, 0, al_len(s))

# Check whether a path is non-empty and begins with '/'.
def xal_abs_path_p(p):
    return (
        al_bool((not (p is None))) and
        (al_bool((al_len(p) > 0)) and al_bool(al_num_eq(al_at(p, 0), 47)))
    )

# Check whether a path segment list contains "." or ".." dot segments.
def xal_has_dot_seg_p(segs):
    if (segs is None):
        return None
    elif (al_equal(head(segs), ".") or al_equal(head(segs), "..")):
        return True
    else:
        return xal_has_dot_seg_p(tail(segs))

# Check via sys-lstat whether a path entry itself is a symbolic link (S_IFLNK); an entry that cannot be probed
# (EACCES, ENOTDIR, ELOOP) counts as one, so prefix walks over user-supplied cache paths fail closed.
# !caps: (!fs-ro !try)
def xal_lstat_symlink_p(p):
    st = xal_lstat_or_err(p)
    return (
        al_eq(st, sym("err")) or
        (al_bool((not (st is None))) and al_bool(al_num_eq((nth(2, st) & 61440), 40960)))
    )

# Check via sys-stat whether a path exists and resolves to a directory.
# !caps: (!fs-ro !try)
def xal_dir_p(p):
    st = xal_stat_quiet(p)
    return (al_bool((not (st is None))) and al_bool((not (nth(3, st) is None))))

# Compare needle bytes against haystack starting at byte offset pos.
def xal_match_at_loop(hay, pos, needle, j, nlen):
    if (j >= nlen):
        return True
    elif al_num_eq(al_at(hay, al_wrap((pos + j))), al_at(needle, j)):
        return xal_match_at_loop(hay, pos, needle, al_wrap((j + 1)), nlen)
    else:
        return None

# Scan NUL-delimited KEY=VAL entries in /proc/self/environ for an exact variable name match.
def xal_proc_env_find_loop(buf, pos, n, name, nlen):
    if (pos >= n):
        return None
    else:
        nul = bytes_find_byte(buf, pos, 0)
        end = (n if (nul < 0) else nul)
        elen = al_wrap((end - pos))
        if ((elen > nlen) and
            al_num_eq(al_at(buf, al_wrap((pos + nlen))), 61) and
            al_truthy(xal_match_at_loop(buf, pos, name, 0, nlen))):
            return cons(True, al_sub(buf, al_wrap((pos + al_wrap((nlen + 1)))), end))
        else:
            return xal_proc_env_find_loop(buf, al_wrap((end + 1)), n, name, nlen)

# Look up an environment variable via /proc/self/environ without forking, falling back to /bin/sh if procfs is absent.
# !caps: (!fs-ro !exec !try)
def xal_getenv(name):
    pr = xa_try((lambda : read_file("/proc/self/environ")))
    if al_eq(al_at(pr, 0), sym("ok")):
        buf = al_at(pr, 1)
        hit = xal_proc_env_find_loop(buf, 0, al_len(buf), name, al_len(name))
        if (hit is None):
            return None
        else:
            return tail(hit)
    else:
        sh_cmd = "case \"$1\" in ''|[!A-Za-z_]*|*[!A-Za-z0-9_]*) exit 2;; esac; eval \"if [ \\\"\\${$1+x}\\\" = x ]; then printf '%s' \\\"\\$$1\\\"; exit 0; else exit 1; fi\""
        ex = sys_exec(["/bin/sh", "-c", sh_cmd, "_", name], "")
        if al_num_eq(nth(0, ex), 0):
            return nth(1, ex)
        else:
            return None

# Read physical current working directory via sys-getcwd under xa-try, returning nil on failure.
# !caps: (!fs-ro !try)
def xal_current_dir():
    r = xa_try((lambda : sys_getcwd()))
    if (al_eq(al_at(r, 0), sym("ok")) and al_truthy(xal_abs_path_p(al_at(r, 1)))):
        return al_at(r, 1)
    else:
        return None

# Iteratively resolve path segments via sys-lstat and sys-readlink up to 40 symlink hops (matching readlink -f);
# a component that cannot be probed resolves to nil like a missing one.
# !caps: (!fs-ro !try)
def xal_realpath_f_loop(cur, segs, hops, want_dir):
    if (hops > 40):
        return None
    elif (segs is None):
        if (al_truthy(want_dir) and
            al_truthy((lambda st: (al_bool((st is None)) or al_bool((nth(3, st) is None))))(xal_lstat_quiet(cur)))):
            return None
        else:
            return cur
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xal_realpath_f_loop(cur, rem, hops, want_dir)
        elif al_equal(seg, ".."):
            cst = xal_lstat_quiet(cur)
            if ((cst is None) or (nth(3, cst) is None)):
                return None
            else:
                return xal_realpath_f_loop(xal_abs_parent(cur), rem, hops, want_dir)
        else:
            next = (("/" + seg) if al_equal(cur, "/") else (cur + "/" + seg))
            st = xal_lstat_quiet(next)
            if ((not (st is None)) and al_num_eq((nth(2, st) & 61440), 40960)):
                tgt = xal_readlink_quiet(next)
                if ((tgt is None) or al_num_eq(al_len(tgt), 0) or al_truthy(xal_has_bad_ctrl_p(tgt))):
                    return None
                else:
                    ttrail = (al_bool((al_len(tgt) > 1)) and al_bool(al_num_eq(al_at(tgt, al_wrap((al_len(tgt) - 1))), 47)))
                    nwant = ((want_dir if al_truthy(want_dir) else ttrail) if (rem is None) else want_dir)
                    tsegs = xal_split_segs(tgt)
                    base = ("/" if al_truthy(xal_abs_path_p(tgt)) else cur)
                    return xal_realpath_f_loop(base, append(tsegs, rem), al_wrap((hops + 1)), nwant)
            elif (rem is None):
                if (al_truthy(want_dir) and ((st is None) or (nth(3, st) is None))):
                    return None
                else:
                    return next
            elif ((not (st is None)) and (not (nth(3, st) is None))):
                return xal_realpath_f_loop(next, rem, hops, want_dir)
            else:
                return None

# Resolve canonical absolute path via native syscalls without forking, or return nil on failure.
# !caps: (!fs-ro !try)
def xal_realpath_f(path):
    if ((path is None) or al_num_eq(al_len(path), 0) or al_truthy(xal_has_bad_ctrl_p(path))):
        return None
    else:
        want_dir = (
            al_bool((al_len(path) > 1)) and
            al_bool(al_num_eq(al_at(path, al_wrap((al_len(path) - 1))), 47))
        )
        abs_p = (
            path
            if al_truthy(xal_abs_path_p(path))
            else (lambda cwd: (None if (cwd is None) else xal_path_join(cwd, path)))(xal_current_dir())
        )
        if (abs_p is None):
            return None
        else:
            return xal_realpath_f_loop("/", xal_split_segs(abs_p), 0, want_dir)

# Return POSIX logical CWD ($PWD when valid existing dir resolving to physical CWD, else physical CWD) or nil.
# !caps: (!fs-ro !exec !try)
def xal_logical_cwd():
    phys = xal_current_dir()
    if (phys is None):
        return None
    else:
        pwd_raw = xal_getenv("PWD")
        if ((not (pwd_raw is None)) and
            al_truthy(xal_abs_path_p(pwd_raw)) and
            (not al_truthy(xal_has_bad_ctrl_p(pwd_raw)))):
            pwd_clean = xal_strip_trail_slashes(pwd_raw)
            if ((not al_truthy(xal_has_dot_seg_p(xal_split_segs(pwd_clean)))) and
                al_truthy(xal_dir_p(pwd_clean)) and
                al_equal(xal_realpath_f(pwd_clean), phys)):
                return pwd_clean
            else:
                return phys
        else:
            return phys

# Only the protected Apple /tmp and /var aliases can be crossed by a writable cache path.
# local
# !caps: !exec
def xal_os_link_p(path: str) -> bool:
    return (
        (al_equal(path, "/tmp") or al_equal(path, "/var")) and
        al_bool(al_num_eq(head(sys_exec(["/bin/sh", "-c", (xal_bsd_host_script() + "os_lnk \"$1\""), "_", path], "")), 0))
    )

# Incrementally walk an absolute path's segments with a normalized prefix stack, lstat-checking every pushed component before any '..' can pop it.
# !caps: (!fs-ro !exec !try)
def xal_walk_abs_symlink_stack(segs, stk):
    if (segs is None):
        return None
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xal_walk_abs_symlink_stack(rem, stk)
        elif al_equal(seg, ".."):
            return xal_walk_abs_symlink_stack(rem, (None if (stk is None) else tail(stk)))
        else:
            next = (("/" + seg) if (stk is None) else (head(stk) + "/" + seg))
            if (not al_truthy(xal_lstat_symlink_p(next))):
                return xal_walk_abs_symlink_stack(rem, cons(next, stk))
            elif al_truthy(xal_os_link_p(next)):
                return xal_walk_abs_symlink_stack(rem, [("/private" + next), "/private"])
            else:
                return next

# Check every incrementally-pushed prefix of an absolute path so ghost/../sym/.. traversal cannot bypass symlink checks.
# !caps: (!fs-ro !exec !try)
def xal_check_abs_symlink_hit(abs_path):
    return xal_walk_abs_symlink_stack(xal_split_segs(abs_path), None)

# Walk every prefix of a writable cache path (expanding logical $PWD for relative paths) and return the first symlink found.
# !caps: (!fs-ro !exec !try)
def xal_path_symlink_hit(path):
    if ((path is None) or al_num_eq(al_len(path), 0)):
        return None
    elif al_truthy(xal_has_bad_ctrl_p(path)):
        return path
    else:
        p = xal_strip_trail_slashes(path)
        if al_truthy(xal_abs_path_p(p)):
            return xal_check_abs_symlink_hit(p)
        else:
            lcwd = xal_logical_cwd()
            if (lcwd is None):
                return path
            else:
                return xal_check_abs_symlink_hit(xal_path_join(lcwd, p))

# Verify symlink-free prefixes, ancestor ownership/permissions, and 0700 private cache directory integrity, then reap stale temps and legacy cache files.
# !caps: (!fs-ro !exec !try)
def xal_prepare_cache_dir(path):
    if ((path is None) or
        al_num_eq(al_len(path), 0) or
        al_truthy(xal_has_bad_ctrl_p(path)) or
        (not (xal_path_symlink_hit(path) is None))):
        return None
    else:
        cpath = xal_strip_trail_slashes(path)
        lst = xal_lstat_or_err(cpath)
        if (al_eq(lst, sym("err")) or (al_truthy(lst) and al_num_eq((nth(2, lst) & 61440), 40960))):
            return None
        else:
            need_tmp, need_old = (xal_cache_reap_needs(cpath) if (al_truthy(lst) and al_truthy(nth(3, lst))) else (None, None))
            check = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + xal_bsd_host_script() + xal_bsd_stat_script() + xal_bsd_realpath_script() + xal_chk_pfx_script() + "chk_pfx \"$1\"; [ ! -L \"$1\" ]; directory=$(_rp_m \"$1\"); chk_pfx \"$directory\"; " + xal_sh_me_script() + xal_check_ancestors_script() + "[ -d \"$directory\" ] || _mkdir \"$directory\"; chk_pfx \"$directory\"; [ ! -L \"$directory\" ]; " + "_ds=$(st '%u %a' \"$directory\"); set -- $_ds; [ \"$1\" = \"$me\" ]; { [ \"$2\" = 700 ] || [ \"$2\" = 2700 ]; }; " + xal_check_cache_entries_script() + (xal_reap_stale_tmps_script() if al_truthy(need_tmp) else "") + (xal_reap_old_format_script() if al_truthy(need_old) else "") + "printf %s \"$directory\"")
            res = sys_exec(["/bin/sh", "-c", check, "_", cpath], "")
            if al_num_eq(head(res), 0):
                return head(tail(res))
            else:
                return None

# Strip trailing '/' bytes from a non-root path.
def xal_strip_trail_slashes_loop(p, hi):
    if ((hi > 1) and al_num_eq(al_at(p, al_wrap((hi - 1))), 47)):
        return xal_strip_trail_slashes_loop(p, al_wrap((hi - 1)))
    else:
        return al_sub(p, 0, hi)

# Return path with redundant trailing '/' characters removed while preserving "/".
def xal_strip_trail_slashes(p):
    n = al_len(p)
    if (n <= 1):
        return p
    else:
        return xal_strip_trail_slashes_loop(p, n)

# Tail-recursively split a POSIX path string on '/' into non-empty segments.
def xal_split_segs_loop(s, i, n, start, acc):
    if (i >= n):
        return reverse((cons(al_sub(s, start, i), acc) if (i > start) else acc))
    elif al_num_eq(al_at(s, i), 47):
        acc2 = (cons(al_sub(s, start, i), acc) if (i > start) else acc)
        return xal_split_segs_loop(s, al_wrap((i + 1)), n, al_wrap((i + 1)), acc2)
    else:
        return xal_split_segs_loop(s, al_wrap((i + 1)), n, start, acc)

# Split a POSIX path on '/' into non-empty components.
def xal_split_segs(s):
    return xal_split_segs_loop(s, 0, al_len(s), 0, None)

# Pop the last segment of an absolute canonical path, clamping at "/".
def xal_abs_parent(cur):
    n = al_len(cur)
    if (n <= 1):
        return "/"
    else:
        idx = xal_rfind_byte(cur, 47, al_wrap((n - 1)))
        if (idx <= 0):
            return "/"
        else:
            return al_sub(cur, 0, idx)

# Walk canonical path segments via sys-lstat and sys-readlink (up to 40 symlink hops), matching realpath -m; a
# component that cannot be probed (EACCES, ENOTDIR, ELOOP) yields nil, so callers take the /bin/sh fallback.
# !caps: (!fs-ro !try)
def xal_realpath_m_loop(cur, segs, hops):
    if (hops > 40):
        return None
    elif (segs is None):
        return cur
    else:
        seg = head(segs)
        rem = tail(segs)
        if (al_equal(seg, "") or al_equal(seg, ".")):
            return xal_realpath_m_loop(cur, rem, hops)
        elif al_equal(seg, ".."):
            return xal_realpath_m_loop(xal_abs_parent(cur), rem, hops)
        else:
            next_p = (("/" + seg) if al_equal(cur, "/") else (cur + "/" + seg))
            st = xal_lstat_or_err(next_p)
            if al_eq(st, sym("err")):
                return None
            elif ((not (st is None)) and al_num_eq((nth(2, st) & 61440), 40960)):
                target = xal_readlink_quiet(next_p)
                if ((target is None) or
                    al_num_eq(al_len(target), 0) or
                    al_truthy(xal_has_nul_p(target, 0, al_len(target)))):
                    return None
                else:
                    base = ("/" if al_num_eq(al_at(target, 0), 47) else cur)
                    return xal_realpath_m_loop(base, append(xal_split_segs(target), rem), al_wrap((hops + 1)))
            else:
                return xal_realpath_m_loop(next_p, rem, hops)

# Canonicalize path using native syscalls without forking (matching realpath -m), returning nil on symlink loop, NUL,
# an unreadable working directory, or a component that cannot be probed.
# !caps: (!fs-ro !try)
def xal_realpath_missing(path):
    if ((path is None) or
        al_num_eq(al_len(path), 0) or
        al_truthy(xal_has_nul_p(path, 0, al_len(path)))):
        return None
    else:
        abs_p = (
            path
            if al_num_eq(al_at(path, 0), 47)
            else (
                lambda cwd:
                    (None if ((cwd is None) or al_num_eq(al_len(cwd), 0)) else (("/" + path) if al_equal(cwd, "/") else (cwd + "/" + path)))
            )(xal_current_dir())
        )
        if (abs_p is None):
            return None
        else:
            return xal_realpath_m_loop("/", xal_split_segs(abs_p), 0)

# Natively compute (values out_r out_p out_d) matching xal-sh-resolve-out-script without forking.
# !caps: (!fs-ro !try)
def xal_resolve_out_native(out):
    if ((out is None) or al_num_eq(al_len(out), 0)):
        return (None, None, None)
    else:
        out_r = xal_realpath_missing(out)
        if (out_r is None):
            return (None, None, None)
        else:
            tpath = xal_strip_trail_slashes(out)
            tn = al_len(tpath)
            sl = xal_rfind_byte(tpath, 47, al_wrap((tn - 1)))
            if al_equal(tpath, "/"):
                return (out_r, "/", "/")
            elif (sl >= 0):
                d = ("/" if al_num_eq(sl, 0) else al_sub(tpath, 0, sl))
                b = al_sub(tpath, al_wrap((sl + 1)), tn)
                out_p = xal_realpath_missing(d)
                if (out_p is None):
                    return (None, None, None)
                else:
                    out_d = (out_p if (al_num_eq(al_len(b), 0) or al_equal(b, ".")) else (xal_realpath_missing((out_p + "/..")) if al_equal(b, "..") else (("/" + b) if al_equal(out_p, "/") else (out_p + "/" + b))))
                    if (out_d is None):
                        return (None, None, None)
                    else:
                        return (out_r, out_p, out_d)
            elif (al_equal(tpath, ".") or al_equal(tpath, "..")):
                out_p = xal_realpath_missing(".")
                if (out_p is None):
                    return (None, None, None)
                else:
                    return (out_r, out_p, out_r)
            else:
                out_p = xal_realpath_missing(".")
                if (out_p is None):
                    return (None, None, None)
                else:
                    return (out_r, out_p, (("/" + tpath) if al_equal(out_p, "/") else (out_p + "/" + tpath)))

# Check whether canonical path a equals or lies inside canonical directory b.
def xal_in_dir_p(a, b):
    la = al_len(a)
    lb = al_len(b)
    if al_equal(a, b):
        return True
    elif al_equal(b, "/"):
        return True
    elif ((la > lb) and al_truthy(string_eq_at(a, 0, b)) and al_num_eq(al_at(a, lb), 47)):
        return True
    else:
        return None

# Return true only if both stat records exist and match on size, mtime, mode, and is-dir (necessary condition for hardlink -ef).
def xal_stat_may_be_ef_p(st1, st2):
    return (
        al_bool((not (st1 is None))) and
        (
            al_bool((not (st2 is None))) and
            (
                al_bool(al_num_eq(head(st1), head(st2))) and
                (
                    al_bool(al_num_eq(head(tail(st1)), head(tail(st2)))) and
                    (al_bool(al_num_eq(nth(2, st1), nth(2, st2))) and al_equal(nth(3, st1), nth(3, st2)))
                )
            )
        )
    )

# Read /proc/self/environ under xa-try, returning the raw NUL-delimited buffer or nil.
# !caps: (!fs-ro !try)
def xal_read_proc_env():
    r = xa_try((lambda : read_file("/proc/self/environ")))
    if al_eq(al_at(r, 0), sym("ok")):
        return al_at(r, 1)
    else:
        return None

# Scan a NUL-delimited /proc/self/environ buffer for 'KEY=' and return its value or nil.
def xal_env_get_loop(buf, pos, n, pfx, plen):
    if (pos >= n):
        return None
    else:
        nul = bytes_find_byte(buf, pos, 0)
        end = (n if (nul < 0) else nul)
        nxt = (n if (nul < 0) else al_wrap((nul + 1)))
        if ((al_wrap((end - pos)) >= plen) and al_truthy(string_eq_at(buf, pos, pfx))):
            return al_sub(buf, al_wrap((pos + plen)), end)
        else:
            return xal_env_get_loop(buf, nxt, n, pfx, plen)

# Look up an environment variable name in a /proc/self/environ buffer, returning nil if absent.
def xal_env_get(env_buf, name):
    if (env_buf is None):
        return None
    else:
        pfx = (name + "=")
        return xal_env_get_loop(env_buf, 0, al_len(env_buf), pfx, al_len(pfx))

# Derive (values key-file-path explicit-p) from /proc/self/environ matching xal-cache-secret-script.
def xal_default_key_from_env(env_buf):
    akf = xal_env_get(env_buf, "ALIEN_XAO_KEY_FILE")
    if (al_truthy(akf) and (al_len(akf) > 0)):
        return (akf, True)
    else:
        xdg = xal_env_get(env_buf, "XDG_CONFIG_HOME")
        if (al_truthy(xdg) and (al_len(xdg) > 0)):
            return ((xdg + "/alien/xao-cache.key"), None)
        else:
            hm = xal_env_get(env_buf, "HOME")
            if (al_truthy(hm) and (al_len(hm) > 0)):
                return ((hm + "/.config/alien/xao-cache.key"), None)
            else:
                return (None, None)

# Strip trailing LF bytes from a key file read natively so it matches POSIX $(cat -- "$kf").
def xal_trim_trail_lf(s, hi):
    if ((hi > 0) and al_num_eq(al_at(s, al_wrap((hi - 1))), 10)):
        return xal_trim_trail_lf(s, al_wrap((hi - 1)))
    else:
        return al_sub(s, 0, hi)

# Return the POSIX shell snippet canonicalizing --out-elf into target realpath (out_r), parent realpath (out_p), and symlink-preserving path (out_d).
def xal_sh_resolve_out_script() -> str:
    return (xal_bsd_host_script() + xal_bsd_realpath_script() + "[ -n \"$out\" ] || exit 2; " + "out_r=$(_rp_m \"$out\") || exit 2; t=$out; while [ \"${t%/}\" != \"$t\" ] && [ \"$t\" != \"/\" ]; do t=${t%/}; done; " + "case \"$t\" in /) out_p=/; out_d=/ ;; */*) d=${t%/*}; d=${d:-/}; b=${t##*/}; out_p=$(_rp_m \"$d\") || exit 2; " + "case \"$b\" in ''|.) out_d=$out_p ;; ..) out_d=$(_rp_m \"$out_p/..\") || exit 2 ;; *) out_d=${out_p%/}/$b ;; esac ;; " + ".|..) out_p=$(_rp_m .) || exit 2; out_d=$out_r ;; *) out_p=$(_rp_m .) || exit 2; out_d=${out_p%/}/$t ;; esac; ")

# Turn a tagged cache-alias probe result (key:/plan:/cache:/stage:) into a clear error message.
def xal_format_cache_alias(raw: str) -> str:
    if ((al_len(raw) >= 4) and al_equal(al_sub(raw, 0, 4), "key:")):
        return ("XAO output aliases the XAO cache key file: " + al_sub(raw, 4, al_len(raw)))
    elif ((al_len(raw) >= 5) and al_equal(al_sub(raw, 0, 5), "plan:")):
        return ("XAO output aliases the XAO cache plan file: " + al_sub(raw, 5, al_len(raw)))
    elif ((al_len(raw) >= 6) and al_equal(al_sub(raw, 0, 6), "cache:")):
        return ("XAO output aliases the XAO cache directory or a file inside it: " + al_sub(raw, 6, al_len(raw)))
    elif ((al_len(raw) >= 6) and al_equal(al_sub(raw, 0, 6), "stage:")):
        return ("XAO output aliases the XAO private staging directory: " + al_sub(raw, 6, al_len(raw)))
    else:
        return ("XAO output aliases an XAO cache path: " + raw)

# Shell fallback for xal-output-cache-alias used only on symlink loops, missing /proc/self/environ, or hardlink stat collisions.
# !caps: !exec
def xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir):
    check = ("out=$1; cdir=$2; kf=$3; pf=$4; sdir=$5; " + xal_sh_resolve_out_script() + "in_dir() { [ \"$1\" = \"$2\" ] && return 0; case \"$2\" in /) return 0;; *) case \"$1\" in \"$2\"/*) return 0;; esac;; esac; return 1; }; " + "same_p() { [ \"$out\" -ef \"$1\" ] && return 0; r=$(_rp_m \"$1\") || exit 2; [ \"$out_r\" = \"$r\" ] || [ \"$out_d\" = \"$r\" ]; }; " + "if [ -z \"$kf\" ]; then " + "if [ -n \"${ALIEN_XAO_KEY_FILE:-}\" ]; then kf=$ALIEN_XAO_KEY_FILE; " + "elif [ -n \"${XDG_CONFIG_HOME:-}\" ]; then kf=$XDG_CONFIG_HOME/alien/xao-cache.key; " + "elif [ -n \"${HOME:-}\" ]; then kf=$HOME/.config/alien/xao-cache.key; fi; fi; " + "if [ -n \"$kf\" ] && same_p \"$kf\"; then printf 'key:%s' \"$kf\" || exit 2; exit 0; fi; " + "if [ -n \"$pf\" ] && same_p \"$pf\"; then printf 'plan:%s' \"$pf\" || exit 2; exit 0; fi; " + "if [ -n \"$cdir\" ]; then cr=$(_rp_m \"$cdir\") || exit 2; " + "if [ \"$out\" -ef \"$cdir\" ] || in_dir \"$out_r\" \"$cr\" || in_dir \"$out_d\" \"$cr\" || in_dir \"$out_p\" \"$cr\"; then printf 'cache:%s' \"$cr\" || exit 2; exit 0; fi; fi; " + "if [ -n \"$sdir\" ]; then sr=$(_rp_m \"$sdir\") || exit 2; " + "if [ \"$out\" -ef \"$sdir\" ] || in_dir \"$out_r\" \"$sr\" || in_dir \"$out_d\" \"$sr\" || in_dir \"$out_p\" \"$sr\"; then printf 'stage:%s' \"$sr\" || exit 2; exit 0; fi; fi; " + "exit 1")
    res = sys_exec(
        [
            "/bin/sh",
            "-c",
            check,
            "_",
            output,
            ("" if (cache_dir is None) else cache_dir),
            ("" if (key_path is None) else key_path),
            ("" if (plan_path is None) else plan_path),
            ("" if (staging_dir is None) else staging_dir)
        ],
        ""
    )
    if al_num_eq(head(res), 0):
        return (xal_format_cache_alias(head(tail(res))), None)
    elif al_num_eq(head(res), 1):
        return (None, None)
    else:
        return (None, "Cannot check XAO output against XAO cache paths")

# Check whether a single target path aliases output natively (returns 'yes, 'no, or 'fallback for hardlink/symlink-loop).
# !caps: (!fs-ro !try)
def xal_native_same_p(out_r, out_d, out_st, target):
    tr = xal_realpath_missing(target)
    if (tr is None):
        return sym("fallback")
    elif (al_equal(out_r, tr) or al_equal(out_d, tr)):
        return sym("yes")
    elif (al_truthy(out_st) and al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(target)))):
        return sym("fallback")
    else:
        return sym("no")

# Check whether a directory target aliases or encloses output natively (returns (values 'yes|'no|'fallback canon-dir)).
# !caps: (!fs-ro !try)
def xal_native_in_dir_p(out_r, out_p, out_d, out_st, dir):
    dr = xal_realpath_missing(dir)
    if (dr is None):
        return (sym("fallback"), None)
    elif (al_truthy(xal_in_dir_p(out_r, dr)) or
        al_truthy(xal_in_dir_p(out_d, dr)) or
        al_truthy(xal_in_dir_p(out_p, dr))):
        return (sym("yes"), dr)
    elif (al_truthy(out_st) and al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(dir)))):
        return (sym("fallback"), dr)
    else:
        return (sym("no"), dr)

# Refuse --out-elf aliasing the cache key file, plan file, cache dir (or any path inside it),
# or the private staging dir: natively with zero forks, falling back to /bin/sh only on symlink loops or hardlink stat collisions.
# !caps: (!fs-ro !exec !try)
def xal_output_cache_alias(output, cache_dir, key_path, plan_path, staging_dir):
    out_r, out_p, out_d = xal_resolve_out_native(output)
    if (out_r is None):
        return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
    else:
        env_buf = (xal_read_proc_env() if ((key_path is None) or al_num_eq(al_len(key_path), 0)) else None)
        kf = (key_path if (al_truthy(key_path) and (al_len(key_path) > 0)) else (None if (env_buf is None) else (lambda dkf, _exp: (dkf if al_truthy(dkf) else ""))(*(xal_default_key_from_env(env_buf)))))
        if (kf is None):
            return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
        else:
            out_st = xal_stat_quiet(output)
            kres = (xal_native_same_p(out_r, out_d, out_st, kf) if (al_len(kf) > 0) else sym("no"))
            if al_eq(kres, sym("yes")):
                return (xal_format_cache_alias(("key:" + kf)), None)
            elif al_eq(kres, sym("fallback")):
                return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
            else:
                pres = (
                    xal_native_same_p(out_r, out_d, out_st, plan_path)
                    if (al_truthy(plan_path) and (al_len(plan_path) > 0))
                    else sym("no")
                )
                if al_eq(pres, sym("yes")):
                    return (xal_format_cache_alias(("plan:" + plan_path)), None)
                elif al_eq(pres, sym("fallback")):
                    return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                else:
                    cres, cr = (
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, cache_dir)
    if (al_truthy(cache_dir) and (al_len(cache_dir) > 0))
    else (sym("no"), None)
)
                    if al_eq(cres, sym("yes")):
                        return (xal_format_cache_alias(("cache:" + cr)), None)
                    elif al_eq(cres, sym("fallback")):
                        return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                    else:
                        sres, sr = (
    xal_native_in_dir_p(out_r, out_p, out_d, out_st, staging_dir)
    if (al_truthy(staging_dir) and (al_len(staging_dir) > 0))
    else (sym("no"), None)
)
                        if al_eq(sres, sym("yes")):
                            return (xal_format_cache_alias(("stage:" + sr)), None)
                        elif al_eq(sres, sym("fallback")):
                            return xal_output_cache_alias_sh(output, cache_dir, key_path, plan_path, staging_dir)
                        else:
                            return (None, None)

# Check in bounded argv batches (falling back to size 1 on E2BIG) whether --out-elf aliases any build input file.
# !caps: !exec
def xal_output_input_alias_loop(output: str, inputs: XalStrlist, batch_size: int):
    if (inputs is None):
        return (None, None)
    else:
        batch, remaining = xal_split_prefix(inputs, batch_size, None)
        check = ("out=$1; shift; " + xal_sh_resolve_out_script() + (
            ("check_batch() { resolved=$(_rp_m \"$@\" && printf .) || return; " + "nl='\n'; alias=; for input do case $resolved in *\"$nl\"*) ;; *) return;; esac; " + "in_r=${resolved%%\"$nl\"*}; resolved=${resolved#*\"$nl\"}; " + "if [ -z \"$alias\" ] && { [ \"$out\" -ef \"$input\" ] || [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; }; then alias=$input; fi; " + "done; [ \"$resolved\" = . ] || return; [ -n \"$alias\" ] || exit 1; printf %s \"$alias\" || exit 2; exit 0; }; " + "check_batch \"$@\"; ")
            if pairp(tail(batch))
            else ""
        ) + "for input do if [ \"$out\" -ef \"$input\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; " + "in_r=$(_rp_m \"$input\") || exit 2; if [ \"$out_r\" = \"$in_r\" ] || [ \"$out_d\" = \"$in_r\" ]; then printf %s \"$input\" || exit 2; exit 0; fi; done; exit 1")
        res = sys_exec(cons("/bin/sh", cons("-c", cons(check, cons("_", cons(output, batch))))), "")
        if al_num_eq(head(res), 0):
            return (head(tail(res)), None)
        elif al_num_eq(head(res), 1):
            return xal_output_input_alias_loop(output, remaining, batch_size)
        elif pairp(tail(batch)):
            return xal_output_input_alias_loop(output, inputs, 1)
        else:
            return (None, "Cannot check XAO output against build inputs")

# Scan input paths natively against resolved output path, collecting only hardlink stat-collision candidates for shell -ef verification.
# !caps: (!fs-ro !try)
def xal_output_input_alias_native_loop(inputs, out_r, out_d, out_st, need_ef):
    if (inputs is None):
        return (None, reverse(need_ef), None)
    else:
        inp = head(inputs)
        in_r = xal_realpath_missing(inp)
        if (in_r is None):
            return (None, inputs, True)
        elif (al_equal(out_r, in_r) or al_equal(out_d, in_r)):
            return (inp, None, None)
        elif (al_truthy(out_st) and al_truthy(xal_stat_may_be_ef_p(out_st, xal_stat_quiet(inp)))):
            return xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, cons(inp, need_ef))
        else:
            return xal_output_input_alias_native_loop(tail(inputs), out_r, out_d, out_st, need_ef)

# Verify --out-elf does not alias the compiler binary, manifest, or any manifest source file (zero forks unless hardlink stat match or symlink loop).
# !caps: (!fs-ro !exec !try)
def xal_output_input_alias(output, inputs):
    out_r, _out_p, out_d = xal_resolve_out_native(output)
    if (out_r is None):
        return xal_output_input_alias_loop(output, inputs, 16)
    else:
        hit, need_ef, full_fb = xal_output_input_alias_native_loop(inputs, out_r, out_d, xal_stat_quiet(output), None)
        if al_truthy(hit):
            return (hit, None)
        elif al_truthy(full_fb):
            return xal_output_input_alias_loop(output, inputs, 16)
        elif (need_ef is None):
            return (None, None)
        else:
            return xal_output_input_alias_loop(output, inputs, 16)

# Normalize target triples (x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios,
# aarch64-apple-ios-sim, x86_64-pc-windows-msvc) or return nil on invalid targets.
def xal_norm_target(tgt: str):
    if (al_equal(tgt, "x86_64-linux") or al_equal(tgt, "x86-64-linux")):
        return "x86_64-linux"
    elif (al_equal(tgt, "aarch64-linux") or
        al_equal(tgt, "arm64-linux") or
        al_equal(tgt, "aarch64") or
        al_equal(tgt, "arm64")):
        return "aarch64-linux"
    elif (al_equal(tgt, "aarch64-apple-darwin") or
        al_equal(tgt, "arm64-darwin") or
        al_equal(tgt, "macos-arm64") or
        al_equal(tgt, "arm64-apple-darwin")):
        return "aarch64-apple-darwin"
    elif (al_equal(tgt, "aarch64-apple-ios") or
        al_equal(tgt, "arm64-ios") or
        al_equal(tgt, "arm64-apple-ios")):
        return "aarch64-apple-ios"
    elif (al_equal(tgt, "aarch64-apple-ios-sim") or
        al_equal(tgt, "arm64-ios-sim") or
        al_equal(tgt, "arm64-apple-ios-sim")):
        return "aarch64-apple-ios-sim"
    elif (al_equal(tgt, "x86_64-pc-windows-msvc") or
        al_equal(tgt, "x86-64-pc-windows-msvc") or
        al_equal(tgt, "x86-64-windows") or
        al_equal(tgt, "x86_64-windows") or
        al_equal(tgt, "win64")):
        return "x86_64-pc-windows-msvc"
    else:
        return None

# Single-shell combined fast-path preflight verifying cache-dir, key-file, cache entries, and out-dir ancestors in ONE /usr/bin/stat call.
# Returns (values status private-dir key-path secret stage-info) where status is 'ok, 'fallback, 'bad-cache, 'bad-key, or 'bad-out.
# !caps: (!fs-ro !exec !try)
def xal_preflight_build(cache_dir, out_elf):
    if ((cache_dir is None) or
        al_num_eq(al_len(cache_dir), 0) or
        al_truthy(xal_has_bad_ctrl_p(cache_dir)) or
        (not (xal_path_symlink_hit(cache_dir) is None))):
        return (sym("bad-cache"), None, None, None, None)
    else:
        env_buf = xal_read_proc_env()
        cdir_clean = xal_strip_trail_slashes(cache_dir)
        cdir_lst = xal_lstat_or_err(cdir_clean)
        if (env_buf is None):
            return (sym("fallback"), None, None, None, None)
        elif (al_eq(cdir_lst, sym("err")) or
            (al_truthy(cdir_lst) and al_num_eq((nth(2, cdir_lst) & 61440), 40960))):
            return (sym("bad-cache"), None, None, None, None)
        else:
            raw_kf, _exp_kf = xal_default_key_from_env(env_buf)
            raw_kd = (
                xal_strip_trail_slashes(xal_path_dirname(raw_kf))
                if (al_truthy(raw_kf) and (al_len(raw_kf) > 1) and al_num_eq(al_at(raw_kf, 0), 47))
                else None
            )
            raw_od = xal_path_dirname(out_elf)
            cdir_r = (
                xal_realpath_missing(cdir_clean)
                if (al_truthy(cdir_lst) and al_truthy(nth(3, cdir_lst)))
                else None
            )
            kd_lst = (xal_lstat_quiet(raw_kd) if al_truthy(raw_kd) else None)
            kd_sym = (al_bool(al_num_eq((nth(2, kd_lst) & 61440), 40960)) if al_truthy(kd_lst) else None)
            kdir_r = (
                xal_realpath_missing(raw_kd)
                if (al_truthy(kd_lst) and al_truthy(nth(3, kd_lst)) and (not al_truthy(kd_sym)))
                else None
            )
            kf_r = (xal_path_join(kdir_r, xal_path_basename(raw_kf)) if al_truthy(kdir_r) else None)
            kf_lst = (xal_lstat_quiet(kf_r) if al_truthy(kf_r) else None)
            od_r = xal_realpath_missing(raw_od)
            od_st = (xal_stat_quiet(od_r) if al_truthy(od_r) else None)
            if al_truthy(kd_sym):
                return (sym("bad-key"), None, None, None, None)
            elif ((cdir_r is None) or
                (kdir_r is None) or
                (kf_r is None) or
                (kf_lst is None) or
                (not al_num_eq((nth(2, kf_lst) & 61440), 32768)) or
                (od_r is None) or
                (od_st is None) or
                (not al_truthy(nth(3, od_st)))):
                return (sym("fallback"), None, None, None, None)
            else:
                need_tmp, need_old = xal_cache_reap_needs(cdir_r)
                script = ("set -eu; umask 077; LC_ALL=C; export LC_ALL; " + "rc=$1; cdir=$2; rkd=$3; kdir=$4; kf=$5; odir=$6; " + xal_bsd_host_script() + xal_chk_pfx_script() + xal_sh_me_script() + xal_pgsafe_defs_script() + "chk_pfx \"$rc\" && { [ \"$rc\" = \"$cdir\" ] || chk_pfx \"$cdir\"; } || exit 11; " + "[ ! -L \"$rc\" ] && [ -d \"$cdir\" ] && [ ! -L \"$cdir\" ] || exit 11; " + "[ ! -L \"$rkd\" ] && [ -d \"$kdir\" ] && [ ! -L \"$kdir\" ] && [ -f \"$kf\" ] && [ ! -L \"$kf\" ] || exit 12; " + "[ -d \"$odir\" ] && [ ! -L \"$odir\" ] || exit 10; " + "set -- \"$cdir\" \"$kdir\" \"$kf\" \"$odir\"; " + "_n_c=0; _p=$cdir; while :; do set -- \"$@\" \"$_p\"; _n_c=$((_n_c+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_k=0; _p=$kdir; while :; do set -- \"$@\" \"$_p\"; _n_k=$((_n_k+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_o=0; _p=$odir; while :; do set -- \"$@\" \"$_p\"; _n_o=$((_n_o+1)); [ \"$_p\" != / ] || break; _p=${_p%/*}; _p=${_p:-/}; done; " + "_n_e=0; _over=0; " + "for _e in \"$cdir\"/* \"$cdir\"/.[!.]* \"$cdir\"/..?*; do " + "case \"${_e##*/}\" in '*'|'.[!.]*'|'..?*') [ -e \"$_e\" ] || [ -L \"$_e\" ] || continue;; esac; " + "_n_e=$((_n_e+1)); if [ \"$_n_e\" -gt 200 ]; then _over=1; break; fi; " + "set -- \"$@\" \"$_e\"; done; " + "if [ \"$_over\" -eq 1 ]; then exit 10; fi; " + "_st=$(/usr/bin/stat -c '%u %a %h %F' -- \"$@\" 2>/dev/null) || exit 10; " + "_nl=$(printf '\\n_'); _nl=${_nl%_}; " + "_k=0; _e1=$((4+_n_c)); _e2=$((_e1+_n_k)); _e3=$((_e2+_n_o)); _ou=; _oa=; " + "chk_anc() { [ \"$_f\" = directory ] || exit $2; " + "[ \"$_u\" = \"$me\" ] || [ \"$_u\" = 0 ] || exit $2; " + "[ $((0$_a & 022)) -eq 0 ] || [ $((0$_a & 01000)) -ne 0 ] || pgsafe \"$1\" \"$_a\" || exit $2; }; " + "set -f; IFS=$_nl; for _ln in $_st; do _k=$((_k+1)); [ $# -gt 0 ] || exit 10; " + "_u=${_ln%% *}; _r=${_ln#* }; _a=${_r%% *}; _r=${_r#* }; _h=${_r%% *}; _f=${_r#* }; " + "if [ \"$_k\" -eq 1 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && { [ \"$_a\" = 700 ] || [ \"$_a\" = 2700 ]; } || exit 11; " + "elif [ \"$_k\" -eq 2 ]; then [ \"$_f\" = directory ] && [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] || exit 12; " + "elif [ \"$_k\" -eq 3 ]; then [ \"$_u\" = \"$me\" ] && [ $((0$_a & 077)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 12; " + "elif [ \"$_k\" -eq 4 ]; then [ \"$_f\" = directory ] || exit 13; _ou=$_u; _oa=$_a; " + "elif [ \"$_k\" -le \"$_e1\" ]; then chk_anc \"$1\" 11; " + "elif [ \"$_k\" -le \"$_e2\" ]; then chk_anc \"$1\" 12; " + "elif [ \"$_k\" -le \"$_e3\" ]; then chk_anc \"$1\" 13; " + "else [ \"$_u\" = \"$me\" ] && [ $((0$_a & 022)) -eq 0 ] && [ \"$_h\" = 1 ] && " + "{ [ \"$_f\" = 'regular file' ] || [ \"$_f\" = 'regular empty file' ]; } || exit 11; fi; " + "shift; done; unset IFS; set +f; " + "[ \"$_k\" -eq $((_e3+_n_e)) ] && [ $# -eq 0 ] || exit 10; " + "directory=$cdir; " + (xal_reap_stale_tmps_script() if al_truthy(need_tmp) else "") + (xal_reap_old_format_script() if al_truthy(need_old) else "") + "if [ \"$_ou\" = \"$me\" ] && [ $((0$_oa & 022)) -eq 0 ]; then " + "printf 'P%s' \"$odir\"; " + "else _sd=$(/usr/bin/mktemp -d -- \"$odir/.alien-xao.XXXXXXXX\") || exit 13; printf 'S%s' \"$_sd\"; fi")
                res = sys_exec(["/bin/sh", "-c", script, "_", cdir_clean, cdir_r, raw_kd, kdir_r, kf_r, od_r], "")
                rc = head(res)
                out = head(tail(res))
                if al_num_eq(rc, 11):
                    return (sym("bad-cache"), None, None, None, None)
                elif al_num_eq(rc, 12):
                    return (sym("bad-key"), None, None, None, None)
                elif al_num_eq(rc, 13):
                    return (sym("bad-out"), None, None, None, None)
                elif ((not al_num_eq(rc, 0)) or (al_len(out) < 2)):
                    return (sym("fallback"), None, None, None, None)
                else:
                    raw_sec = xal_read_input(kf_r)
                    sec = (xal_trim_trail_lf(raw_sec, al_len(raw_sec)) if al_truthy(raw_sec) else None)
                    tag = al_at(out, 0)
                    spath = al_sub(out, 1, al_len(out))
                    sinfo = ([sym("priv"), spath, ""] if al_num_eq(tag, 80) else [sym("stage"), spath])
                    if ((sec is None) or (al_len(sec) < 32)):
                        xal_cleanup_stage_info(sinfo)
                        return (sym("bad-key"), None, None, None, None)
                    else:
                        return (sym("ok"), cdir_r, kf_r, sec, sinfo)

# Diagnose a --cache-dir that exists but cannot be searched, or that sits below a directory that cannot be searched,
# returning a clear error string (nil when the directory is accessible or does not exist yet).
# !caps: (!fs-ro !try)
def xal_cache_dir_access_err(cache_dir: str):
    c = xal_strip_trail_slashes(cache_dir)
    st = xal_lstat_or_err(c)
    if al_eq(st, sym("err")):
        return ("Cannot access XAO cache directory (permission denied or not a directory): " + cache_dir)
    elif (al_truthy(st) and
        al_truthy(nth(3, st)) and
        al_eq(xal_lstat_or_err(xal_path_join(c, ".")), sym("err"))):
        return ("Cannot access XAO cache directory (permission denied): " + cache_dir)
    else:
        return None

# Run the independent filesystem preflight while the coordinator hashes compiler bytes.
# local
# !caps: (!fs-ro !exec !actors !try)
def xal_preflight_worker(parent: Pid, cache_dir: str, out_elf: str):
    res = xa_try(
        (lambda : (
            lambda status, dir, key, secret, stage:
                [status, dir, key, secret, stage]
        )(*(xal_preflight_build(cache_dir, out_elf))))
    )
    return send(parent, [sym("xal-preflight"), self(), res])

# Keep the compiler snapshot local; only the small preflight result crosses an actor boundary.
# Serial/one-worker builds and small compiler files keep the cheaper sequential path.
# local
# !caps: (!fs-ro !exec !actors !try)
def xal_preflight_and_key(cache_dir: str, out_elf: str, target: str, tc_mode: str, bytes: str, workers: int):
    if ((not al_num_eq(workers, 1)) and (al_len(bytes) >= 4194304)):
        worker = spawn(xal_preflight_worker, [self(), cache_dir, out_elf])
        comp_key = xal_compiler_cache_key_tc(target, tc_mode, bytes)
        r = (
            lambda __xar_m:
                (
                    (lambda pid, result: result)(__xar_m[1], __xar_m[2])
                    if ((isinstance(__xar_m, list) and len(__xar_m) == 3 and al_equal(__xar_m[0], sym("xal-preflight")) and True and True) and (lambda pid, result: al_equal(pid, worker))(__xar_m[1], __xar_m[2]))
                    else None
                )
        )(recv())
        if al_eq(al_at(r, 0), sym("ok")):
            p = al_at(r, 1)
            return (al_at(p, 0), al_at(p, 1), al_at(p, 2), al_at(p, 3), al_at(p, 4), comp_key)
        else:
            raise RuntimeError(al_at(r, 1))
    else:
        pstat, pdir, kp, sec, sinfo = xal_preflight_build(cache_dir, out_elf)
        return (pstat, pdir, kp, sec, sinfo, None)

# Encode typechecking, verification, float contraction, `-O2`, `--acr`/`--acr-coop`, and AArch64 LSE into the cache key.
def xal_compiler_build_mode_ex(tc_mode: str, verify_ir: bool, fpc: str, o2: bool, acr_mode: str, a64_lse: str) -> str:
    m0 = xal_compiler_build_mode(tc_mode, verify_ir, fpc)
    m1 = ((m0 + "+O2") if al_truthy(o2) else m0)
    m2 = ((m1 + "+acr") if al_equal(acr_mode, "acr") else ((m1 + "+acr-coop") if al_equal(acr_mode, "acr-coop") else m1))
    return xal_compiler_build_mode_lse(m2, a64_lse)

# Detect the `+O2` optimization suffix in a compiler build mode.
def xal_o2_mode_p(mode: str) -> bool:
    return al_bool((string_find(mode, "+O2", 0) >= 0))

# Recover the ACR runtime mode (`"acr-coop"`, `"acr"`, or `""`) from a compiler build mode.
def xal_acr_mode_of(mode: str) -> str:
    if (string_find(mode, "+acr-coop", 0) >= 0):
        return "acr-coop"
    elif (string_find(mode, "+acr", 0) >= 0):
        return "acr"
    else:
        return ""

# Recover the AArch64 LSE override flag (`"--no-a64-lse"`, `"--a64-lse"`, or `nil`) from a compiler build mode.
# local
def xal_a64_lse_dd_flag(mode: str) -> Any:
    if (string_find(mode, "+no-a64-lse", 0) >= 0):
        return "--no-a64-lse"
    elif (string_find(mode, "+a64-lse", 0) >= 0):
        return "--a64-lse"
    else:
        return None

# Recover the AArch64 dotprod override flag (`"--no-a64-dotprod"`, `"--a64-dotprod"`, or `nil`) from a build mode.
# local
def xal_a64_dp_dd_flag(mode: str) -> Any:
    if (string_find(mode, "+no-a64-dotprod", 0) >= 0):
        return "--no-a64-dotprod"
    elif (string_find(mode, "+a64-dotprod", 0) >= 0):
        return "--a64-dotprod"
    else:
        return None

# Compiler flags after `--` forwarded to user and stdlib compilation jobs (`--verify-ir` first for `xa-cli-verify-ir-p`).
def xal_build_dd_flags_ext(mode: str) -> XalStrlist:
    acr = xal_acr_mode_of(mode)
    lse = xal_a64_lse_dd_flag(mode)
    dp = xal_a64_dp_dd_flag(mode)
    return append(
        (["--verify-ir"] if al_truthy(xal_verify_ir_mode_p(mode)) else None),
        append(
            (["--fp-contract=fast"] if (string_find(mode, "+fp-contract=fast", 0) >= 0) else None),
            append(
                (["-O2"] if al_truthy(xal_o2_mode_p(mode)) else None),
                append(
                    (["--acr"] if al_equal(acr, "acr") else (["--acr-coop"] if al_equal(acr, "acr-coop") else None)),
                    append(([lse] if al_truthy(lse) else None), ([dp] if al_truthy(dp) else None))
                )
            )
        )
    )

# Cache key for `_runtime_acr_<sha>.xao2`: keyed per compiler binary and target so one ACR runtime serves all modes.
def xal_rt_acr_key(target: str, comp_key: str, comp_bytes) -> str:
    if stringp(comp_bytes):
        return xal_hash16_multi([xal_cache_format_ver(), target, "acr-rt1", sha256(comp_bytes)])
    else:
        return comp_key

# Probe before using the post-delimiter flag that older compilers would silently ignore.
# local
# !caps: !exec
def xal_compiler_verify_ir_p(compiler: str) -> bool:
    r = sys_exec([compiler, "--call", "xa-cli-verify-ir-p", "--", "--verify-ir"], "")
    return (al_bool(al_num_eq(head(r), 0)) and al_equal(nth(1, r), "t\n"))

# Build with a compiler mode that encodes typechecking and optional IR verification for the cache.
# !caps: (!io !fs !exec !actors !try)
def xal_build_manifest_target_tc(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target, tc_mode):
    ntgt = xal_norm_target(("x86_64-linux" if ((target is None) or al_equal(target, "")) else target))
    tcm = ("" if ((tc_mode is None) or al_equal(tc_mode, "")) else tc_mode)
    cacc = (
        None
        if ((cache_dir is None) or al_equal(cache_dir, ""))
        else xal_cache_dir_access_err(cache_dir)
    )
    if (ntgt is None):
        return (None, ("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): " + target))
    elif al_truthy(cacc):
        return (None, cacc)
    else:
        bytes = xal_read_input(compiler_bin)
        if (bytes is None):
            return (None, ("Cannot read native compiler: " + compiler_bin))
        else:
            pre_plan = xal_path_join(cache_dir, xal_plan_file_name_for(ntgt))
            calias, cerr = xal_output_cache_alias(out_elf, cache_dir, None, pre_plan, None)
            if al_truthy(cerr):
                return (None, cerr)
            elif al_truthy(calias):
                return (None, calias)
            else:
                upaths, merr = xal_read_manifest(manifest_path)
                ialias, ierr = (
    xal_output_input_alias(out_elf, cons(compiler_bin, cons(manifest_path, upaths)))
    if (not al_truthy(merr))
    else (None, None)
)
                if al_truthy(merr):
                    return (None, merr)
                elif al_truthy(ierr):
                    return (None, ierr)
                elif al_truthy(ialias):
                    return (None, ("XAO output aliases a build input: " + ialias))
                else:
                    pstat, pdir, kp, sec, sinfo, pre_key = xal_preflight_and_key(cache_dir, out_elf, ntgt, tcm, bytes, head(wb_pair))
                    if al_eq(pstat, sym("bad-cache")):
                        return (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                    elif al_eq(pstat, sym("bad-key")):
                        return (None, "Cannot establish the private XAO cache authentication key (set ALIEN_XAO_KEY_FILE to a 0600 user-owned file in a private directory)")
                    elif al_eq(pstat, sym("bad-out")):
                        return (None, "Cannot stage XAO output under an untrusted or inaccessible directory")
                    elif al_eq(pstat, sym("ok")):
                        key = (pre_key if al_truthy(pre_key) else xal_compiler_cache_key_tc(ntgt, tcm, bytes))
                        sdir = (al_at(sinfo, 1) if (al_truthy(sinfo) and al_eq(al_at(sinfo, 0), sym("stage"))) else None)
                        return xal_build_manifest_private(manifest_path, out_elf, [None, key, compiler_bin, sec, ntgt, kp, sdir, bytes, sinfo, upaths, tcm], pdir, wb_pair)
                    else:
                        private_dir = xal_prepare_cache_dir(cache_dir)
                        if (private_dir is None):
                            return (None, "XAO cache must be a private, user-owned directory containing regular cache files")
                        else:
                            secret, key_path, serr = xal_resolve_cache_secret_with_path()
                            if al_truthy(serr):
                                return (None, serr)
                            else:
                                key = (pre_key if al_truthy(pre_key) else xal_compiler_cache_key_tc(ntgt, tcm, bytes))
                                return xal_build_manifest_private(manifest_path, out_elf, [None, key, compiler_bin, secret, ntgt, key_path, None, bytes, None, upaths, tcm], private_dir, wb_pair)

# Top-level incremental manifest builder defaulting to normal typechecking.
# !caps: (!io !fs !exec !actors !try)
def xal_build_manifest_target(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target):
    return xal_build_manifest_target_tc(manifest_path, out_elf, compiler_bin, cache_dir, wb_pair, target, "")

# Dedicated background actor compiling _runtime.xao2 concurrently with macro expansion, signature scanning, and _stdlib.
# !caps: (!io !fs !exec !actors !try)
def xal_rt_compile_worker(parent: Pid, job: list[Any]):
    err = xal_exec_compile_job(job)
    return send(parent, [sym("rt-done"), self(), err])

# Wait for the background _runtime compilation actor (if spawned) and return its error status.
# !caps: !actors
def xal_join_rt_actor(rt_pid):
    if (rt_pid is None):
        return None
    else:
        __xar_msg = recv()  # recv-match
        match __xar_msg:
            case [_xa_m0, pid, err] if (_xa_m0 == sym("rt-done") and al_equal(pid, rt_pid)):
                return err

# Execute the full incremental cache-miss pipeline: macro expansion, XSG8 sig scan, overlapped _stdlib + XIF1 interfaces, and parallel user .xao2 builds.
# !caps: (!io !fs !exec !actors !try)
def xal_incr_pipeline(user_paths, fstats, src_map, rt_x2, rt_hit, rt_raw, rt_seq_job, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_scan0, tc_mode):
    return xal_let_chain(
        xal_pipe_fail(),
        n_user(xal_list_len(user_paths))(
            bind_ok(
                eff_paths(eff_fstats, eff_src_map, pre_txt, xme_mowners, xme_iowners, mac_err),
                xal_prepare_macro_fstats_with(user_paths, fstats, src_map, comp_key, cache_dir, compiler_bin, secret, nw)
            ),
            sig_cache_path(xal_path_join(cache_dir, xal_sig_file_name_for(target))),
            sig_cache0(xal_load_sig_cache(secret, sig_cache_path)),
            (
                lambda hashes, sizes, hit_map, misses:
                    None
            )(*(xal_prep_all_sources(user_paths, eff_fstats, sig_cache0))),
            miss_map(xal_run_scan_misses_with(misses, nw, eff_src_map)),
            changed(xal_first_missing_scan(misses, miss_map)),
            fail_when(changed, ("Source changed during XAO build: " + changed)),
            (
                lambda sums, sig_cache1, has_std_parse:
                    None
            )(*(xal_merge_all_summaries(user_paths, hit_map, miss_map, sig_cache0))),
            _sv((xal_save_sig_cache(secret, sig_cache_path, sig_cache1) if (not (misses is None)) else None)),
            include_stdlib(al_bool((not al_truthy(has_std_parse)))),
            scan_ns(al_wrap((sys_time_ns() - t_scan0))),
            t_comp0(sys_time_ns()),
            std_x2(xal_path_join(cache_dir, ("_stdlib_" + comp_key + ".xao2"))),
            std_raw0((xal_read_authentic(secret, std_x2) if al_truthy(include_stdlib) else None)),
            std_hit((al_bool((not (std_raw0 is None))) if al_truthy(include_stdlib) else True)),
            std_entry(("xa-compile-stdlib-xao-a64" if al_equal(target, "aarch64-linux") else "xa-compile-stdlib-xao-air-x64")),
            bj0(
                (
                    [[sym("base"), compiler_bin, std_entry, "_stdlib", cache_dir, std_x2, 500000, secret, tc_mode]]
                    if (al_truthy(include_stdlib) and (not al_truthy(std_hit)))
                    else None
                )
            ),
            base_jobs((cons(rt_seq_job, bj0) if al_truthy(rt_seq_job) else bj0)),
            (
                lambda xif_jobs, xif_xps:
                    None
            )(*(xal_xif_collect_loop_with(
                    user_paths,
                    eff_paths,
                    hashes,
                    sizes,
                    0,
                    comp_key,
                    cache_dir,
                    compiler_bin,
                    secret,
                    eff_src_map,
                    None,
                    None
                ))),
            fail_if(xal_run_compile_jobs(append(base_jobs, xif_jobs), nw)),
            std_raw(
                (
                    xal_read_authentic(secret, std_x2)
                    if (al_truthy(include_stdlib) and (std_raw0 is None))
                    else std_raw0
                )
            ),
            bind_ok(
                std_obj(serr),
                (
                    (
                        (None, ("Missing or unauthenticated XAO2 cache file: " + std_x2))
                        if (std_raw is None)
                        else xal_decode_xao2_safe(std_raw)
                    )
                    if al_truthy(include_stdlib)
                    else (None, None)
                )
            ),
            gmap0(
                (
                    (lambda eb: xal_seed_stdlib_sigs(eb, 0, al_len(eb), {}))(al_at(std_obj, 14))
                    if al_truthy(include_stdlib)
                    else {}
                )
            ),
            umap0((xal_unpack_u64_map(al_at(std_obj, 16)) if al_truthy(include_stdlib) else {})),
            cmap0((xal_unpack_u64_map(al_at(std_obj, 18)) if al_truthy(include_stdlib) else {})),
            (lambda gmap1, umap, cmap: None)(*(xal_merge_all_sigs(sums, gmap0, umap0, cmap0))),
            bind_ok(imap0(lerr), xal_xif_load_all(xif_xps, secret, 0, {})),
            fail_if(
                al_or(
                    xal_xif_dup_check(0, al_len(xif_xps), imap0, user_paths, {}),
                    lambda: (
                        (
                            lambda n_u:
                                (
                                    lambda mod_exps:
                                        (
                                            lambda mowners:
                                                (
                                                    lambda iowners:
                                                        (
                                                            lambda sowners:
                                                                xal_xif_trait_collide_check_with(imap0, sums, n_u, user_paths, mowners, iowners, sowners)
                                                        )(xal_scope_owner_map(user_paths, mod_exps, 0, {}))
                                                )(xal_merge_owner_map(xme_iowners, xal_import_owner_map(user_paths, mod_exps, 0, {})))
                                        )(xal_merge_owner_map(
                                                xme_mowners,
                                                xal_prelude_macro_owners(pre_txt, n_user, xal_macro_owner_map(user_paths, 0, {}))
                                            ))
                                )(xal_prelude_mod_exports(pre_txt, xal_imap_mod_exports(0, n_u, imap0, {})))
                        )(al_len(xif_xps))
                        if al_truthy(xal_xif_any_trait_p(0, al_len(xif_xps), imap0))
                        else None
                    )
                )
            ),
            bind_ok(
                imap(rerr),
                xal_xif_refine(
                    imap0,
                    xal_xif_context(imap0, n_user, {}),
                    sums,
                    user_paths,
                    eff_paths,
                    hashes,
                    sizes,
                    comp_key,
                    cache_dir,
                    compiler_bin,
                    secret,
                    eff_src_map,
                    nw
                )
            ),
            sovr(xal_stdlib_overrides(sums, gmap0, {})),
            ictx(
                xal_xif_with_pins(
                    xal_xif_context(imap, n_user, xal_sig_stdlib_overrides(0, n_user, imap, gmap0, sovr)),
                    xal_dbase_pins(imap0, n_user)
                )
            ),
            (
                lambda gmap, umap2, cmap1:
                    None
            )(*(xal_sig_override_sigs(map_keys(al_at(ictx, 2)), al_at(ictx, 2), al_at(ictx, 4), sovr, xal_xif_seed_gmap(map_keys(al_at(ictx, 2)), al_at(ictx, 2), gmap1), umap, cmap))),
            cmap2(xal_xif_seed_impl_caps(map_keys(al_at(ictx, 2)), al_at(ictx, 2), cmap1)),
            raws0(
                (
                    lambda m0:
                        (map_put(m0, std_x2, std_raw) if al_truthy(std_raw) else m0)
                )((map_put({}, rt_x2, rt_raw) if al_truthy(rt_raw) else {}))
            ),
            (
                lambda user_x2s, comp_jobs, uhits, umisses, raws_map:
                    None
            )(*(xal_plan_all_objs(user_paths, eff_paths, hashes, sizes, sums, [compiler_bin, comp_key, cache_dir, gmap, umap2, cmap2, secret, ictx, cons(target, tc_mode)], raws0))),
            fail_if(xal_run_compile_jobs(comp_jobs, nw)),
            all_x2s(cons(rt_x2, (cons(std_x2, user_x2s) if al_truthy(include_stdlib) else user_x2s))),
            btot(al_wrap((1 + (1 if al_truthy(include_stdlib) else 0)))),
            bhits(al_wrap(((1 if al_truthy(rt_hit) else 0) + (1 if (al_truthy(include_stdlib) and al_truthy(std_hit)) else 0)))),
            hits(al_wrap((bhits + uhits))),
            misses_tot(al_wrap((al_wrap((btot - bhits)) + umisses))),
            meta(
                [
                    out_elf,
                    manifest_path,
                    compiler_label,
                    cache_dir,
                    n_user,
                    include_stdlib,
                    hits,
                    misses_tot,
                    uhits,
                    umisses,
                    rt_hit,
                    std_hit,
                    nw,
                    bss_size,
                    secret
                ]
            )
        ),
        [all_x2s, meta, scan_ns, t_comp0, None, raws_map]
    )

# Wrap an incremental-pipeline error in its 6-slot result vector `#(nil nil 0 0 err nil)`.
# local
def xal_pipe_fail(err) -> list[Any]:
    return [None, None, 0, 0, err, None]

# Validate target/mode flags (`-O2` works on x86_64-linux and aarch64-linux; `--acr` is x86_64-linux only)
# and probe the exact compiler snapshot before enabling verified jobs.
# !caps: (!io !fs !exec !actors !try)
def xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode):
    if (al_truthy(is_a64) and (not al_equal(xal_acr_mode_of(tc_mode), ""))):
        return xal_fail_staged(stage_info, "--acr / --acr-coop in alien-link is currently supported for x86_64-linux only")
    elif (al_truthy(xal_verify_ir_mode_p(tc_mode)) and
        (not al_truthy(xal_compiler_verify_ir_p(compiler_bin)))):
        return xal_fail_staged(stage_info, "Compiler does not support --verify-ir")
    else:
        return xal_run_miss_build_checked(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)

# Execute the object pipeline with the accepted compiler and save the authenticated plan.
# local
# !caps: (!io !fs !exec !actors !try)
def xal_run_miss_build_checked(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode):
    acr_p = al_bool((not al_equal(xal_acr_mode_of(tc_mode), "")))
    rt_x2 = (
        xal_path_join(cache_dir, ("_runtime_acr_" + xal_rt_acr_key(target, comp_key, comp_bytes) + ".xao2"))
        if al_truthy(acr_p)
        else xal_path_join(cache_dir, ("_runtime_" + comp_key + ".xao2"))
    )
    rt_raw = xal_read_authentic(secret, rt_x2)
    rt_hit = al_bool((not (rt_raw is None)))
    rt_entry = ("xa-compile-rt-xao-a64" if al_equal(target, "aarch64-linux") else ("xa-compile-rt-acr-xao-air-x64" if al_truthy(acr_p) else "xa-compile-rt-xao-air-x64"))
    rt_bmode = (
        (
            lambda m0:
                (
                    lambda m1:
                        (None if al_equal(m1, "") else m1)
                )(((m0 + "+no-a64-dotprod") if (string_find(tc_mode, "+no-a64-dotprod", 0) >= 0) else ((m0 + "+a64-dotprod") if (string_find(tc_mode, "+a64-dotprod", 0) >= 0) else m0)))
        )(("+no-a64-lse" if (string_find(tc_mode, "+no-a64-lse", 0) >= 0) else ("+a64-lse" if (string_find(tc_mode, "+a64-lse", 0) >= 0) else "")))
        if al_truthy(is_a64)
        else None
    )
    rt_job = (
        (
            [
                sym("base"),
                compiler_bin,
                rt_entry,
                ("_runtime_acr" if al_truthy(acr_p) else "_runtime"),
                cache_dir,
                rt_x2,
                200000,
                secret,
                rt_bmode
            ]
            if al_truthy(rt_bmode)
            else [
                sym("base"),
                compiler_bin,
                rt_entry,
                ("_runtime_acr" if al_truthy(acr_p) else "_runtime"),
                cache_dir,
                rt_x2,
                200000,
                secret
            ]
        )
        if (not al_truthy(rt_hit))
        else None
    )
    rt_pid = (spawn(xal_rt_compile_worker, [self(), rt_job]) if (al_truthy(rt_job) and (nw > 1)) else None)
    rt_seq_job = (rt_job if (al_truthy(rt_job) and (nw <= 1)) else None)
    pres = xal_t21a_run_pipe((lambda : xal_incr_pipeline(user_paths, fstats, src_map, rt_x2, rt_hit, rt_raw, rt_seq_job, manifest_path, out_elf, compiler_bin, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_scan0, tc_mode)))
    rt_err = xal_join_rt_actor(rt_pid)
    pipe_err = al_at(pres, 4)
    if al_truthy(pipe_err):
        return xal_fail_staged(stage_info, pipe_err)
    elif al_truthy(rt_err):
        return xal_fail_staged(stage_info, rt_err)
    else:
        all_x2s = al_at(pres, 0)
        meta = al_at(pres, 1)
        scan_ns = al_at(pres, 2)
        comp_ns = al_wrap((sys_time_ns() - al_at(pres, 3)))
        raws_map = al_at(pres, 5)
        _sp = xal_save_plan(secret, plan_path, mkey, al_at(meta, 5), all_x2s)
        return xal_finish_build_staged(all_x2s, None, raws_map, meta, t_tot0, scan_ns, comp_ns, stage_info)

# Ensure a bit-for-bit verified content-addressed compiler snapshot exists in the private 0700 cache-dir (mode 0700).
# !caps: (!io !fs !try)
def xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes):
    snap = xal_path_join(cache_dir, ("_compiler_" + comp_key + ".bin"))
    st = xal_lstat_quiet(snap)
    if (al_truthy(st) and
        al_num_eq((nth(2, st) & 61440), 32768) and
        al_num_eq(head(st), al_len(comp_bytes)) and
        (not al_num_eq((nth(2, st) & 64), 0)) and
        al_truthy((
            lambda existing:
                (al_equal(existing, comp_bytes) if al_truthy(existing) else None)
        )(xal_read_input(snap)))):
        return snap
    else:
        wr = xa_try((lambda : xal_atomic_write(comp_bytes, snap, 448, "comp")))
        if (al_eq(al_at(wr, 0), sym("ok")) and al_truthy(al_at(wr, 1))):
            return snap
        else:
            return None

# Materialize the in-memory compiler bytes into a persistent content-addressed cache snapshot (or staging fallback) on plan miss, then run the build.
# !caps: (!io !fs !exec !actors !try)
def xal_run_miss_with_compiler(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode):
    if (not (compiler_bin is None)):
        return xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
    elif (comp_bytes is None):
        return xal_fail_staged(stage_info, "Cannot write the native compiler snapshot")
    else:
        cached_snap = xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes)
        if al_truthy(cached_snap):
            return xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, cached_snap, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
        else:
            dir, err = xal_output_staging(out_elf)
            if al_truthy(err):
                return xal_fail_staged(stage_info, err)
            else:
                snapshot = xal_path_join(dir, "compiler")
                written = xa_try((lambda : bytes_write_file(comp_bytes, snapshot, 448)))
                if al_eq(al_at(written, 0), sym("ok")):
                    stats, build_err = xal_run_miss_build(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, snapshot, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
                    xal_rm_temp_dir(dir)
                    return (stats, build_err)
                else:
                    xal_rm_temp_dir(dir)
                    xal_cleanup_stage_info(stage_info)
                    return (None, "Cannot write the native compiler snapshot")

# Run an incremental manifest build using a private compiler snapshot (lazy on plan hit), checking aliases, trying the XPL2 plan fast path, and linking.
# !caps: (!io !fs !exec !actors !try)
def xal_build_manifest_private(manifest_path: str, out_elf: str, compiler: list[Any], cache_dir: str, wb_pair: XalIntpair):
    workers = head(wb_pair)
    bss_size = tail(wb_pair)
    t_tot0 = sys_time_ns()
    compiler_bin = al_at(compiler, 0)
    comp_key = al_at(compiler, 1)
    compiler_label = al_at(compiler, 2)
    secret = al_at(compiler, 3)
    raw_target = al_vec_get_or(compiler, 4, "x86_64-linux")
    key_path = al_vec_get_or(compiler, 5, None)
    staging_dir = al_vec_get_or(compiler, 6, None)
    comp_bytes = al_vec_get_or(compiler, 7, None)
    stage_info = al_vec_get_or(compiler, 8, None)
    pre_upaths = al_vec_get_or(compiler, 9, None)
    tc_mode = al_vec_get_or(compiler, 10, "")
    target = xal_norm_target(("x86_64-linux" if ((raw_target is None) or al_equal(raw_target, "")) else raw_target))
    is_a64 = al_equal(target, "aarch64-linux")
    if (target is None):
        return xal_fail_staged(stage_info, ("Invalid target (expected x86_64-linux, aarch64-linux, aarch64-apple-darwin, aarch64-apple-ios, aarch64-apple-ios-sim, or x86_64-pc-windows-msvc): " + raw_target))
    elif ((workers < 0) or (workers > 64)):
        return xal_fail_staged(stage_info, "Invalid workers (must be 0..64)")
    elif ((bss_size < 0) or (bss_size > 268435456)):
        return xal_fail_staged(stage_info, "Invalid bss-size (must be 0..268435456)")
    elif (al_truthy(xal_dbg_mode_p(tc_mode)) and
        (not (al_equal(target, "x86_64-linux") or al_equal(target, "aarch64-linux")))):
        return xal_fail_staged(stage_info, ("-g / --debug-prefix-map is only supported on Linux ELF64 targets (x86_64-linux, aarch64-linux), not " + target))
    elif al_equal(target, "aarch64-apple-darwin"):
        return xal_build_macho_manifest(manifest_path, out_elf, compiler, cache_dir, wb_pair, t_tot0)
    elif (al_equal(target, "aarch64-apple-ios") or
        al_equal(target, "aarch64-apple-ios-sim") or
        al_equal(target, "x86_64-pc-windows-msvc")):
        return xal_build_ext_target_manifest(target, manifest_path, out_elf, compiler, cache_dir, wb_pair, t_tot0)
    elif al_truthy(xal_dbg_mode_p(tc_mode)):
        return xal_build_linux_dbg_manifest(target, manifest_path, out_elf, compiler, cache_dir, wb_pair, t_tot0)
    else:
        return xal_let_chain(
            xal_fail_staged(stage_info),
            (nw((4 if (workers <= 0) else workers)))(
                t_scan0(sys_time_ns()),
                plan_path(xal_path_join(cache_dir, xal_plan_file_name_for(target))),
                bind_ok(calias(cerr), xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir)),
                fail_if(calias),
                (
                    lambda user_paths, merr:
                        None
                )(*(((pre_upaths, None) if al_truthy(pre_upaths) else xal_read_manifest(manifest_path)))),
                (
                    lambda alias, alias_err:
                        None
                )(*((
                        xal_output_input_alias(out_elf, cons(compiler_label, cons(manifest_path, user_paths)))
                        if ((not al_truthy(merr)) and (pre_upaths is None))
                        else (None, None)
                    ))),
                fail_if(merr),
                fail_if(alias_err),
                fail_when(alias, ("XAO output aliases a build input: " + alias)),
                bind_ok(fstats(src_map, ferr), xal_hash_all_sources_with_srcs(user_paths, nw)),
                n_user(xal_list_len(user_paths)),
                mkey(xal_manifest_key(comp_key, fstats)),
                (
                    lambda plan_ok, p_inc_std, p_x2s, p_raws:
                        None
                )(*(xal_try_load_plan_par(secret, plan_path, mkey, cache_dir, nw)))
            ),
            (
                (
                    lambda scan_ns:
                        (
                            lambda n_all:
                                (
                                    lambda meta:
                                        xal_finish_build_staged(p_x2s, p_raws, None, meta, t_tot0, scan_ns, 0, stage_info)
                                )([
                                        out_elf,
                                        manifest_path,
                                        compiler_label,
                                        cache_dir,
                                        n_user,
                                        p_inc_std,
                                        n_all,
                                        0,
                                        n_user,
                                        0,
                                        True,
                                        True,
                                        nw,
                                        bss_size,
                                        secret
                                    ])
                        )(xal_list_len(p_x2s))
                )(al_wrap((sys_time_ns() - t_scan0)))
                if al_truthy(plan_ok)
                else (
                    lambda dup_err:
                        (
                            xal_fail_staged(stage_info, dup_err)
                            if stringp(dup_err)
                            else xal_run_miss_with_compiler(user_paths, fstats, src_map, mkey, plan_path, manifest_path, out_elf, compiler_bin, comp_bytes, comp_key, compiler_label, secret, target, is_a64, cache_dir, nw, bss_size, t_tot0, t_scan0, stage_info, tc_mode)
                        )
                )(xal_manifest_dup_err_with_srcs(user_paths, nw, src_map))
            )
        )

# Module prefix of a qualified name (`m` of `m/f`), or "" for an unqualified name, as `xa-tr-name-mod` reads it.
def xal_tgen_mod_of(nm: str) -> str:
    sl = xal_xif_last_slash(nm, 0, al_len(nm), -1)
    if (sl <= 0):
        return ""
    else:
        return al_sub(nm, 0, sl)

# A published name: non-empty, lowercase, outside the reserved `__xat_` namespace.
def xal_tgen_name_p(nm) -> bool:
    return (
        stringp(nm) and
        (
            al_bool((al_len(nm) > 0)) and
            (al_equal(nm, string_downcase(nm)) and al_bool((string_find(nm, "__xat_", 0) < 0)))
        )
    )

# An integer in `[lo, hi)`.
def xal_tgen_int_in_p(x, lo: int, hi: int) -> bool:
    return (numberp(x) and (al_bool((not f64p(x))) and (al_bool((x >= lo)) and al_bool((x < hi)))))

# One generic header entry: a bare type or effect parameter, or a constrained `(a Trait ...)` list of symbols.
def xal_tgen_tp_p(x) -> bool:
    return (
        True
        if (symbolp(x) and (not (x is None)))
        else (
            (
                (xal_xif_sym_list_p(x) if pairp(tail(x)) else None)
                if al_truthy(xal_xif_proper_list_p(x))
                else None
            )
            if pairp(x)
            else None
        )
    )

# Every entry of a header tail is a valid generic parameter, and at least one (`seen`) carries a trait constraint.
def xal_tgen_tps_p(xs, seen: bool) -> bool:
    if (xs is None):
        return seen
    elif (pairp(xs) and symbolp(head(xs)) and al_equal(string_downcase(str(head(xs))), ":where")):
        return xal_t15_where_p(tail(xs))
    elif (pairp(xs) and al_truthy(xal_tgen_tp_p(head(xs)))):
        return xal_tgen_tps_p(tail(xs), (seen if al_truthy(seen) else pairp(head(xs))))
    else:
        return None

# The template definition: a proper `def`/`def-`/`defun`/`defun-local` form defining exactly `nm` under a
# constrained generic header, with a proper parameter list and a body.
def xal_tgen_def_p(f, nm: str) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    xal_tgen_has_body_p(tail(tail(tail(f))))
                                    if al_truthy(xal_xif_proper_list_p(nth(2, f)))
                                    else None
                                )
                                if al_truthy((
                                    lambda hdr:
                                        (
                                            (
                                                (
                                                    (
                                                        (xal_tgen_tps_p(tail(hdr), None) if al_equal(string_downcase(str(head(hdr))), nm) else None)
                                                        if (not (head(hdr) is None))
                                                        else None
                                                    )
                                                    if symbolp(head(hdr))
                                                    else None
                                                )
                                                if al_truthy(xal_xif_proper_list_p(hdr))
                                                else None
                                            )
                                            if pairp(hdr)
                                            else None
                                        )
                                )(nth(1, f)))
                                else None
                            )
                            if al_truthy((
                                lambda h:
                                    (
                                        al_equal(h, "def") or
                                        (al_equal(h, "def-") or (al_equal(h, "defun") or al_equal(h, "defun-local")))
                                    )
                            )(string_downcase(str(head(f)))))
                            else None
                        )
                        if (not (head(f) is None))
                        else None
                    )
                    if symbolp(head(f))
                    else None
                )
                if (xal_list_len(f) >= 4)
                else None
            )
            if al_truthy(xal_xif_proper_list_p(f))
            else None
        )
        if pairp(f)
        else None
    )

# The link list: `("<fn>" <ar> <umask> <cmask> <pub> <stub>)` entries naming functions of the template's own module
# (a top-level template links only public top-level functions), an arity below 4096, a non-negative fixnum unique
# mask, a capability mask of defined bits (0..9) and a body-less `defun` stub of exactly that name and arity.
def xal_tgen_links_p(ls, mod: str) -> bool:
    if (ls is None):
        return True
    elif (not pairp(ls)):
        return None
    else:
        e = head(ls)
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
                                                (
                                                    (
                                                        (
                                                            (
                                                                xal_tgen_links_p(tail(ls), mod)
                                                                if al_truthy(xal_tgen_stub_p(nth(5, e), nth(0, e), nth(1, e)))
                                                                else None
                                                            )
                                                            if ((not al_equal(mod, "")) or al_eq(nth(4, e), True))
                                                            else None
                                                        )
                                                        if ((nth(4, e) is None) or al_eq(nth(4, e), True))
                                                        else None
                                                    )
                                                    if al_truthy(xal_tgen_int_in_p(nth(3, e), 0, 1024))
                                                    else None
                                                )
                                                if (nth(2, e) <= 1152921504606846975)
                                                else None
                                            )
                                            if (nth(2, e) >= 0)
                                            else None
                                        )
                                        if (not f64p(nth(2, e)))
                                        else None
                                    )
                                    if numberp(nth(2, e))
                                    else None
                                )
                                if al_truthy(xal_tgen_int_in_p(nth(1, e), 0, 4096))
                                else None
                            )
                            if al_equal(xal_tgen_mod_of(nth(0, e)), mod)
                            else None
                        )
                        if al_truthy(xal_tgen_name_p(nth(0, e)))
                        else None
                    )
                    if al_num_eq(xal_list_len(e), 6)
                    else None
                )
                if al_truthy(xal_xif_proper_list_p(e))
                else None
            )
            if pairp(e)
            else None
        )

# The tail of a stub after its parameters: an optional `-> <ret>`, an optional capability spec, then the `nil` body.
def xal_tgen_stub_tail_p(xs) -> bool:
    r1 = (tail(tail(xs)) if (pairp(xs) and al_eq(head(xs), sym("->")) and pairp(tail(xs))) else xs)
    r2 = (
        tail(r1)
        if (pairp(r1) and pairp(tail(r1)) and al_truthy(xal_tgen_cap_spec_p(head(r1))))
        else r1
    )
    return (pairp(r2) and (al_bool((head(r2) is None)) and al_bool((tail(r2) is None))))

# A capability spec: a `!cap` symbol or a non-empty proper list of them.
def xal_tgen_cap_spec_p(x) -> bool:
    return al_or(
        xal_tgen_bang_p(x),
        lambda: (
            (xal_tgen_all_bang_p(x) if al_truthy(xal_xif_proper_list_p(x)) else None)
            if pairp(x)
            else None
        )
    )

# A non-nil symbol spelled with a leading `!`.
def xal_tgen_bang_p(x) -> bool:
    return (
        symbolp(x) and
        (
            al_bool((not (x is None))) and
            (al_bool((al_len(str(x)) > 1)) and al_bool(al_num_eq(al_at(str(x), 0), 33)))
        )
    )

# Every element of a proper list is a `!` symbol.
def xal_tgen_all_bang_p(xs) -> bool:
    if (xs is None):
        return True
    elif al_truthy(xal_tgen_bang_p(head(xs))):
        return xal_tgen_all_bang_p(tail(xs))
    else:
        return None

# A template body follows the parameters, an optional `-> <ret>` and an optional capability spec.
def xal_tgen_has_body_p(xs) -> bool:
    r1 = (tail(tail(xs)) if (pairp(xs) and al_eq(head(xs), sym("->")) and pairp(tail(xs))) else xs)
    r2 = (
        tail(r1)
        if (pairp(r1) and pairp(tail(r1)) and al_truthy(xal_tgen_cap_spec_p(head(r1))))
        else r1
    )
    return pairp(r2)

# A link-list signature stub: `(defun <hdr> (<params>) [-> <ret>] [<caps>] nil)` defining exactly `nm` under a plain
# or unconstrained generic header, with `ar` parameters and no `&rest` tail.
def xal_tgen_stub_p(st, nm: str, ar: int) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                (
                                    al_bool((not al_truthy(xal_tgen_has_rest_p(nth(2, st))))) and
                                    al_bool(al_num_eq(xal_xif_param_count(nth(2, st), 0), ar))
                                )
                                if al_truthy(xal_xif_proper_list_p(nth(2, st)))
                                else None
                            )
                            if al_truthy((
                                lambda hdr:
                                    (
                                        True
                                        if (symbolp(hdr) and (not (hdr is None)) and al_equal(string_downcase(str(hdr)), nm))
                                        else (
                                            (
                                                (
                                                    (
                                                        (xal_xif_sym_list_p(tail(hdr)) if al_equal(string_downcase(str(head(hdr))), nm) else None)
                                                        if (not (head(hdr) is None))
                                                        else None
                                                    )
                                                    if symbolp(head(hdr))
                                                    else None
                                                )
                                                if al_truthy(xal_xif_proper_list_p(hdr))
                                                else None
                                            )
                                            if pairp(hdr)
                                            else None
                                        )
                                    )
                            )(nth(1, st)))
                            else None
                        )
                        if al_truthy(xal_tgen_stub_tail_p(tail(tail(tail(st)))))
                        else None
                    )
                    if (xal_list_len(st) >= 4)
                    else None
                )
                if al_eq(head(st), sym("defun"))
                else None
            )
            if al_truthy(xal_xif_proper_list_p(st))
            else None
        )
        if pairp(st)
        else None
    )

# Whether a parameter list carries an `&rest` marker.
def xal_tgen_has_rest_p(ps) -> bool:
    if (not pairp(ps)):
        return None
    elif (symbolp(head(ps)) and
        (not (head(ps) is None)) and
        al_equal(string_downcase(str(head(ps))), "&rest")):
        return True
    else:
        return xal_tgen_has_rest_p(tail(ps))

# Validate one parsed `__xa_tgen_meta` record, mirroring `xa-tgx-valid-meta-p` in src/xa_comp_traits.aln.
def xal_tgen_valid_p(f) -> bool:
    return (
        (
            (
                (
                    (
                        (
                            (
                                xal_tgen_frees_p(nth(5, f))
                                if al_truthy(xal_tgen_links_p(nth(4, f), xal_tgen_mod_of(nth(1, f))))
                                else None
                            )
                            if al_truthy(xal_tgen_def_p(nth(3, f), nth(1, f)))
                            else None
                        )
                        if ((nth(2, f) is None) or al_eq(nth(2, f), True))
                        else None
                    )
                    if al_truthy(xal_tgen_name_p(nth(1, f)))
                    else None
                )
                if al_num_eq(xal_list_len(f), 6)
                else None
            )
            if al_truthy(xal_xif_proper_list_p(f))
            else None
        )
        if pairp(f)
        else None
    )

# The free-reference list: a proper list of published names.
def xal_tgen_frees_p(xs) -> bool:
    if (xs is None):
        return True
    elif (pairp(xs) and al_truthy(xal_tgen_name_p(head(xs)))):
        return xal_tgen_frees_p(tail(xs))
    else:
        return None

# Parsed `__xa_tgen_meta` records among a list of pulled metadata texts, plus the import shape of the Wave-T18E
# parameterized-impl and default-method records (`xal-xu-tgen-forms`), whose link and free lists work the same way.
def xal_tgen_forms(metas: XalStrlist, acc: list[Any]) -> list[Any]:
    if (metas is None):
        return acc
    else:
        return xal_tgen_forms(tail(metas), (
            (
                lambda r:
                    (
                        cons(head(al_at(r, 1)), acc)
                        if (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)))
                        else acc
                    )
            )(try_parse_lisp(head(metas)))
            if al_truthy(string_eq_at(head(metas), 0, "(__xa_tgen_meta"))
            else xal_xu_tgen_forms(head(metas), acc)
        ))

# Adds every string of a list to a set unless `self` (the caller's own definitions) holds it.
def xal_tgen_add_names(xs, self: XalStrset, acc: XalStrset) -> XalStrset:
    if (not pairp(xs)):
        return acc
    elif (head(xs) in self):
        return xal_tgen_add_names(tail(xs), self, acc)
    else:
        return xal_tgen_add_names(tail(xs), self, map_put(acc, head(xs), True))

# Adds the link-list names of one record to a set unless `self` holds them.
def xal_tgen_add_links(ls, self: XalStrset, acc: XalStrset) -> XalStrset:
    if (not pairp(ls)):
        return acc
    elif (nth(0, head(ls)) in self):
        return xal_tgen_add_links(tail(ls), self, acc)
    else:
        return xal_tgen_add_links(tail(ls), self, map_put(acc, nth(0, head(ls)), True))

# The candidate references the imported templates of a record list add to a caller: each record's free
# references and linked functions, never a name the caller defines itself (a caller definition must not be
# overridden by an extern, and one that collides with a template reference is refused by the caller's compile).
def xal_tgen_tokens(fs: list[Any], self: XalStrset, acc: XalStrset) -> XalStrset:
    if (fs is None):
        return acc
    else:
        return xal_tgen_tokens(tail(fs), self, xal_tgen_add_links(nth(4, head(fs)), self, xal_tgen_add_names(nth(5, head(fs)), self, acc)))

# Extern entry value of one link-list entry, in the `xal-ext-sig-val` shape.
def xal_tgen_ext_val(e) -> Any:
    ar = nth(1, e)
    um = nth(2, e)
    cm = nth(3, e)
    if (cm > 0):
        return cons(ar, cons(um, cm))
    elif (um > 0):
        return cons(ar, um)
    else:
        return ar

# Map of the externs the link lists of a record list declare, `name -> extern value`.
def xal_tgen_link_map(fs: list[Any], acc: dict[str, Any]) -> dict[str, Any]:
    if (fs is None):
        return acc
    else:
        return xal_tgen_link_map(tail(fs), xal_tgen_link_map_one(nth(4, head(fs)), acc))

# Adds one record's link-list entries to an extern map.
def xal_tgen_link_map_one(ls, acc: dict[str, Any]) -> dict[str, Any]:
    if (not pairp(ls)):
        return acc
    else:
        return xal_tgen_link_map_one(tail(ls), map_put(acc, nth(0, head(ls)), xal_tgen_ext_val(head(ls))))

# Pull closure of a unit's imported templates: their symbols are scanned like the unit's own candidate references,
# pulling the sibling units and signatures they name, until no new symbol appears (bounded, since each round only
# grows `toks`). Returns (vec mods sigs toks forms).
def xal_tgen_extend(self: int, ictx: list[Any], mods, sigs, toks: XalStrset, rounds: int, own: XalStrset) -> list[Any]:
    fs = xal_tgen_forms(xal_xif_mods_metas(xal_xif_sort_fx(map_keys(mods)), al_at(ictx, 0), None), None)
    ntoks = xal_tgen_tokens(fs, own, toks)
    if ((fs is None) or al_num_eq(al_len(ntoks), al_len(toks)) or (rounds > 64)):
        return [mods, sigs, ntoks, fs]
    else:
        bin = xal_xif_names_bin(xal_sort_str_list(map_keys(ntoks)), None)
        r = xal_xif_scan_cands(bin, 0, al_len(bin), self, ictx, mods, sigs)
        seed = xal_xif_closure_seed(
            map_keys(al_at(r, 1)),
            al_at(ictx, 2),
            map_keys(al_at(r, 0)),
            al_at(ictx, 0),
            None
        )
        m2 = xal_xif_meta_closure(seed, self, ictx, al_at(r, 0))
        return xal_tgen_extend(self, ictx, m2, al_at(r, 1), ntoks, al_wrap((rounds + 1)), own)

# Adds the names of a packed `[u32 len, name]*` table to a set: applied to a unit's XSG8 pruned references, the
# names it both references and defines itself (public, `def-` and module members alike).
def xal_tgen_bin_names(bin: str, pos: int, n: int, acc) -> XalStrset:
    if (pos >= n):
        return acc
    else:
        nm, np = xal_read_str_at(bin, pos)
        return xal_tgen_bin_names(bin, np, n, map_put(acc, nm, True))

# Adds the extern entries of a template link map that a unit's externs alist does not already carry.
def xal_tgen_add_externs(exts: list[XalStranypair], lm: dict[str, Any]) -> list[XalStranypair]:
    if al_num_eq(al_len(lm), 0):
        return exts
    else:
        have = xal_tgen_ext_names(exts, {})
        return xal_tgen_add_externs_loop(map_keys(lm), lm, have, exts)

# The names of an externs alist.
def xal_tgen_ext_names(exts: list[XalStranypair], acc: XalStrset) -> XalStrset:
    if (exts is None):
        return acc
    else:
        return xal_tgen_ext_names(tail(exts), map_put(acc, head(head(exts)), True))

# Appends every link-map entry whose name `have` lacks.
def xal_tgen_add_externs_loop(ks: XalStrlist, lm: dict[str, Any], have: XalStrset, acc: list[XalStranypair]) -> list[XalStranypair]:
    if (ks is None):
        return acc
    else:
        return xal_tgen_add_externs_loop(tail(ks), lm, have, (acc if (head(ks) in have) else cons(cons(head(ks), lm.get(head(ks))), acc)))

# A COMDAT symbol: the function or closure symbol of a compiler-generated `__xat_` definition (a template instance
# or impl helper). No source definition can spell such a name (compiler and linker reject it), and every unit derives
# it identically from one published template and the manifest's single impl per `(trait, type)`.
def xal_comdat_sym_p(sym_2: str) -> bool:
    return (
        al_bool((string_find(sym_2, "__xat_", 0) >= 0))
        if al_truthy(al_or(string_eq_at(sym_2, 0, "xfn:"), lambda: string_eq_at(sym_2, 0, "xclo:")))
        else None
    )

# Lowercase function name a `xfn:` / `xclo:` symbol carries (the CAP_EXPORT / UNIQ_EXPORT key).
def xal_dup_sym_fn(sym_2: str) -> str:
    return string_downcase(al_sub(sym_2, (4 if al_truthy(string_eq_at(sym_2, 0, "xfn:")) else 5), al_len(sym_2)))

# Two definers of one COMDAT symbol must export the same capability, uniqueness and (Wave-T18) borrow masks for it.
def xal_comdat_agree_p(sym_2: str, a: list[Any], b: list[Any]) -> bool:
    fn = xal_dup_sym_fn(sym_2)
    return (
        (
            al_equal((xal_unpack_u64_map(al_at(a, 18))).get(fn), (xal_unpack_u64_map(al_at(b, 18))).get(fn)) and
            al_equal((xal_unpack_u64_map(al_at(a, 16))).get(fn), (xal_unpack_u64_map(al_at(b, 16))).get(fn))
        )
        if al_truthy(xal_t18c_comdat_bor_agree_p(fn, a, b))
        else None
    )

# Wave-T15 (Section 3.6): two definers of one COMDAT symbol fold only when both record a generated-body identity
# for it and the identities are equal; a missing or differing identity is a link error, never a fold. The compiler
# records the identity as the `__xat_gid:<fn>` entry of the object's CAP_EXPORT table (`xa-trmp-fmt-gen-idents`),
# a name no function can take, so every object format and cache path carries it unchanged.
def xal_comdat_ident_p(sym_2: str, a: list[Any], b: list[Any]) -> bool:
    k = ("__xat_gid:" + xal_dup_sym_fn(sym_2))
    ia = (xal_unpack_u64_map(al_at(a, 18))).get(k)
    ib = (xal_unpack_u64_map(al_at(b, 18))).get(k)
    return (al_bool((not (ia is None))) and (al_bool((not (ib is None))) and al_equal(ia, ib)))

# Checks one packed `[u32 off, u32 slen, sym]*` definition table of user object `idx` against the owners seen so far.
def xal_dup_syms_bin(bin: str, pos: int, n: int, idx: int, obj: list[Any], owners: XalIntmap, objs: XalIdxvecmap) -> list[Any]:
    if (pos >= n):
        return [owners, None]
    else:
        slen = xal_read_u32_at(bin, al_wrap((pos + 4)))
        s0 = al_wrap((pos + 8))
        sym_2 = xal_read_slice_at(bin, s0, slen, "def sym")
        prev = (
            owners.get(sym_2)
            if (al_truthy(string_eq_at(sym_2, 0, "xfn:")) or al_truthy(string_eq_at(sym_2, 0, "xclo:")))
            else None
        )
        if ((prev is None) or al_num_eq(prev, idx)):
            return xal_dup_syms_bin(bin, al_wrap((s0 + slen)), n, idx, obj, (
                map_put(owners, sym_2, idx)
                if (al_truthy(string_eq_at(sym_2, 0, "xfn:")) or al_truthy(string_eq_at(sym_2, 0, "xclo:")))
                else owners
            ), objs)
        elif (not al_truthy(xal_comdat_sym_p(sym_2))):
            return [
                owners,
                ("Link error: symbol " + sym_2 + " is defined by both units " + al_at(objs.get(prev), 0) + " and " + al_at(obj, 0))
            ]
        elif (not al_truthy(xal_comdat_agree_p(sym_2, objs.get(prev), obj))):
            return [
                owners,
                ("Link error: template instance " + sym_2 + " has different capability or uniqueness exports in units " + al_at(objs.get(prev), 0) + " and " + al_at(obj, 0))
            ]
        elif (not al_truthy(xal_comdat_ident_p(sym_2, objs.get(prev), obj))):
            return [
                owners,
                ("Link error: generated symbol " + sym_2 + " differs between " + al_at(objs.get(prev), 0) + " and " + al_at(obj, 0))
            ]
        else:
            return xal_dup_syms_bin(bin, al_wrap((s0 + slen)), n, idx, obj, owners, objs)

# Walks every user object's global text and deferred closure definitions in manifest order (`xal-check-dup-syms`).
def xal_dup_syms_loop(iobjs: list[XalIdxobjpair], owners: XalIntmap, objs: XalIdxvecmap) -> Any:
    if (iobjs is None):
        return None
    else:
        idx = head(head(iobjs))
        obj = tail(head(iobjs))
        if (al_truthy(al_at(obj, 2)) or (not al_truthy(xal_obj_has_local_pfx(al_at(obj, 0))))):
            return xal_dup_syms_loop(tail(iobjs), owners, objs)
        else:
            objs1 = map_put(objs, idx, obj)
            r1 = xal_dup_syms_bin(al_at(obj, 7), 0, al_len(al_at(obj, 7)), idx, obj, owners, objs1)
            r2 = (
                r1
                if al_truthy(al_at(r1, 1))
                else xal_dup_syms_bin(al_at(obj, 15), 0, al_len(al_at(obj, 15)), idx, obj, al_at(r1, 0), objs1)
            )
            if al_truthy(al_at(r2, 1)):
                return al_at(r2, 1)
            else:
                return xal_dup_syms_loop(tail(iobjs), al_at(r2, 0), objs1)

# Rejects a function or closure symbol two user units both define, except a COMDAT `__xat_` duplicate whose
# exports agree; the layout passes then keep its first definition (`xal-reg-defs-loop`, `xal-scan-xclo-defs-loop`).
# Returns an error string or nil.
def xal_check_dup_syms(iobjs: list[XalIdxobjpair]) -> Any:
    return xal_dup_syms_loop(iobjs, {}, {})

# Capability mask of an `S` stub's trailing capability spec (the form before its `nil` body), or 0.
def xal_stub_cap_mask(stub) -> int:
    n = (xal_list_len(stub) if al_truthy(xal_xif_proper_list_p(stub)) else 0)
    c = (nth(al_wrap((n - 2)), stub) if (n >= 5) else None)
    if al_truthy(xal_tgen_bang_p(c)):
        return xal_cap_tok_mask(string_downcase(str(c)))
    elif (pairp(c) and al_truthy(xal_tgen_cap_spec_p(c))):
        return xal_stub_cap_list_mask(c, 0)
    else:
        return 0

# Sum of the masks of a list of `!cap` symbols.
def xal_stub_cap_list_mask(cs, acc: int) -> int:
    if (cs is None):
        return acc
    else:
        return xal_stub_cap_list_mask(tail(cs), (acc | xal_cap_tok_mask(string_downcase(str(head(cs))))))

# Seeds the capability masks of the Wave-T9C impl helpers (`__xat_impl_*`) from their `S` stubs. No source scan sees a
# lowered impl name, so without this a caller's extern for an effectful impl method carries mask 0 and either fails
# the link-time CAP_EXPORT equality or misses the caller's compile-time capability check.
def xal_xif_seed_impl_caps(names: XalStrlist, smap: XalVecmap, cmap: XalIntmap) -> XalIntmap:
    if (names is None):
        return cmap
    else:
        nm = head(names)
        return xal_xif_seed_impl_caps(tail(names), smap, (
            (
                lambda r:
                    (
                        lambda st:
                            (
                                lambda cm:
                                    (map_put(cmap, nm, cm) if (cm > 0) else cmap)
                            )((0 if (st is None) else xal_stub_cap_mask(st)))
                    )((head(al_at(r, 1)) if (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1))) else None))
            )(try_parse_lisp(al_at(smap.get(nm), 2)))
            if (al_truthy(string_eq_at(nm, 0, "__xat_impl_")) and (not (nm in cmap)))
            else cmap
        ))

# Stdlib-override set `acc` plus every XIF1 signature name that user units `i..n-1` publish over a stdlib export. A
# generated struct, ADT or newtype helper (`get-or` of `(newtype Get i64 or)`) overrides the stdlib function at link
# time like a top-level `def`, but only the `def` reaches the source scan's override set.
def xal_sig_stdlib_overrides(i: int, n: int, imap: XalIdxvecmap, std: XalIntmap, acc: XalStrset) -> XalStrset:
    if (i >= n):
        return acc
    else:
        return xal_sig_stdlib_overrides(al_wrap((i + 1)), n, imap, std, xal_sig_overrides_of(al_at(imap.get(i), 2), std, acc))

# One unit's signature loop of `xal-sig-stdlib-overrides`.
def xal_sig_overrides_of(sigs: XalVeclist, std: XalIntmap, acc: XalStrset) -> XalStrset:
    if (sigs is None):
        return acc
    else:
        low = string_downcase(al_at(head(sigs), 0))
        return xal_sig_overrides_of(tail(sigs), std, (map_put(acc, low, True) if (low in std) else acc))

# Gives each signature of `smap` that overrides a stdlib function without a scanned `def` (in `ovr`, not in `sovr`) its
# own arity and drops the stdlib's unique, capability and borrow masks, as `xal-merge-top-ord-bin` does for a `def`,
# so a caller's extern for such a helper is checked against the helper it links to, not the stdlib function.
def xal_sig_override_sigs(names: XalStrlist, smap: XalVecmap, ovr: XalStrset, sovr: XalStrset, gmap: XalIntmap, umap: XalIntmap, cmap: XalIntmap):
    if (names is None):
        return (gmap, umap, cmap)
    else:
        nm = head(names)
        low = string_downcase(nm)
        if ((low in ovr) and (not (low in sovr))):
            return xal_sig_override_sigs(tail(names), smap, ovr, sovr, map_put(gmap, nm, al_at(smap.get(nm), 1)), (map_del(umap, nm) if (nm in umap) else umap), xal_t18c_del_bor((map_del(cmap, nm) if (nm in cmap) else cmap), nm))
        else:
            return xal_sig_override_sigs(tail(names), smap, ovr, sovr, gmap, umap, cmap)

# Read an unsigned 16-bit little-endian integer at byte offset `off` in `bs`.
# local
def xal_coff_u16le(bs: str, off: int) -> int:
    return (al_at(bs, off) | al_wrap((al_at(bs, al_wrap((off + 1))) << 8)))

# Read an unsigned 32-bit little-endian integer at byte offset `off` in `bs`.
# local
def xal_coff_u32le(bs: str, off: int) -> int:
    return ((al_at(bs, off) | al_wrap((al_at(bs, al_wrap((off + 1))) << 8))) | (al_wrap((al_at(bs, al_wrap((off + 2))) << 16)) | al_wrap((al_at(bs, al_wrap((off + 3))) << 24))))

# Encode an unsigned 32-bit big-endian integer as a 4-byte binary string for COFF `.lib` linker member `/`.
# local
def xal_coff_u32be(v: int) -> str:
    return xal_bytes_of([((v >> 24) & 255), ((v >> 16) & 255), ((v >> 8) & 255), (v & 255)])

# Validate a Win64 x86-64 COFF `.obj` header (`IMAGE_FILE_MACHINE_AMD64 == 0x8664` and in-bounds symbol table).
# local
def xal_coff_x64_valid_p(bs: str) -> bool:
    n = al_len(bs)
    if (n < 20):
        return None
    else:
        mach = xal_coff_u16le(bs, 0)
        sym_off = xal_coff_u32le(bs, 8)
        nsyms = xal_coff_u32le(bs, 12)
        return (
            al_bool(al_num_eq(mach, 34404)) and
            (
                al_bool(al_num_eq(sym_off, 0)) or
                (al_bool((sym_off >= 20)) and al_bool((al_wrap((sym_off + al_wrap((nsyms * 18)))) <= n)))
            )
        )

# Scan up to `lim` bytes in `bs` starting at `i` for a NUL terminator.
# local
def xal_coff_nul_end(bs: str, i: int, lim: int) -> int:
    if ((i >= lim) or al_num_eq(al_at(bs, i), 0)):
        return i
    else:
        return xal_coff_nul_end(bs, al_wrap((i + 1)), lim)

# Decode a COFF symbol name at `pos` (8-byte inline short name or `strtab-off + offset` long name).
# local
def xal_coff_sym_name(bs: str, pos: int, strtab_off: int, n: int) -> str:
    if al_num_eq(xal_coff_u32le(bs, pos), 0):
        soff = al_wrap((strtab_off + xal_coff_u32le(bs, al_wrap((pos + 4)))))
        if ((soff < strtab_off) or (soff >= n)):
            return ""
        else:
            return al_sub(bs, soff, xal_coff_nul_end(bs, soff, n))
    else:
        return al_sub(bs, pos, xal_coff_nul_end(bs, pos, al_wrap((pos + 8))))

# Collect all defined external symbol names (`SectionNumber > 0`, `StorageClass == 2`) from a COFF `.obj`.
# local
def xal_coff_ext_syms_loop(bs: str, sym_off: int, nsyms: int, strtab_off: int, n: int, idx: int, acc: XalStrlist) -> XalStrlist:
    if (idx >= nsyms):
        return reverse(acc)
    else:
        pos = al_wrap((sym_off + al_wrap((idx * 18))))
        sec = xal_coff_u16le(bs, al_wrap((pos + 12)))
        sclass = al_at(bs, al_wrap((pos + 16)))
        naux = al_at(bs, al_wrap((pos + 17)))
        next_idx = al_wrap((idx + al_wrap((1 + naux))))
        if ((sec > 0) and (sec < 32768) and al_num_eq(sclass, 2)):
            nm = xal_coff_sym_name(bs, pos, strtab_off, n)
            return xal_coff_ext_syms_loop(bs, sym_off, nsyms, strtab_off, n, next_idx, (cons(nm, acc) if (al_len(nm) > 0) else acc))
        else:
            return xal_coff_ext_syms_loop(bs, sym_off, nsyms, strtab_off, n, next_idx, acc)

# Right-pad `s` with ASCII spaces to exact width `w` (truncating if longer) for `ar` headers.
# local
def xal_coff_sp_pad(s: str, w: int, acc: XalStrlist) -> str:
    n = al_len(s)
    if (n >= w):
        return al_sub(s, 0, w)
    elif al_num_eq(al_wrap((n + xal_list_len(acc))), w):
        return (s + bytes_concat(acc))
    else:
        return xal_coff_sp_pad(s, w, cons(" ", acc))

# Format a 60-byte standard `ar` member header for COFF `.lib` archives.
# local
def xal_coff_ar_hdr(name: str, sz: int, mode: str) -> str:
    return (xal_coff_sp_pad(name, 16, None) + "0           " + "0     " + "0     " + xal_coff_sp_pad(mode, 8, None) + xal_coff_sp_pad(str(sz), 10, None) + "`\n")

# Repeat `u32be(off)` `cnt` times for the COFF `.lib` first-linker member offset table.
# local
def xal_coff_rep_off(off_b: str, cnt: int, acc: XalStrlist) -> str:
    if (cnt <= 0):
        return bytes_concat(acc)
    else:
        return xal_coff_rep_off(off_b, al_wrap((cnt - 1)), cons(off_b, acc))

# Concatenate `syms` as NUL-terminated strings for the COFF `.lib` first-linker member string table.
# local
def xal_coff_nul_join(syms: XalStrlist, acc: XalStrlist) -> str:
    if (syms is None):
        return bytes_concat(reverse(acc))
    else:
        return xal_coff_nul_join(tail(syms), cons(bytes_byte(0), cons(head(syms), acc)))

# Pack a single Win64 COFF `.obj` into a standard COFF `.lib` archive (`!<arch>\n` + `/` linker member + `<name>/`).
# local
def xal_coff_lib_pack(member_name: str, obj_bytes: str) -> str:
    n = al_len(obj_bytes)
    sym_off = xal_coff_u32le(obj_bytes, 8)
    nsyms = xal_coff_u32le(obj_bytes, 12)
    strtab_off = al_wrap((sym_off + al_wrap((nsyms * 18))))
    syms = (
        xal_coff_ext_syms_loop(obj_bytes, sym_off, nsyms, strtab_off, n, 0, None)
        if ((sym_off > 0) and (nsyms > 0))
        else None
    )
    cnt = xal_list_len(syms)
    str_tbl = xal_coff_nul_join(syms, None)
    toc_len = al_wrap((4 + al_wrap((al_wrap((cnt * 4)) + al_len(str_tbl)))))
    toc_pad = ("\n" if al_num_eq((toc_len & 1), 1) else "")
    mem_off = al_wrap((68 + al_wrap((toc_len + al_len(toc_pad)))))
    toc_body = (xal_coff_u32be(cnt) + xal_coff_rep_off(xal_coff_u32be(mem_off), cnt, None) + str_tbl)
    obj_pad = ("\n" if al_num_eq((n & 1), 1) else "")
    return bytes_concat(
        [
            "!<arch>\n",
            xal_coff_ar_hdr("/", toc_len, "0"),
            toc_body,
            toc_pad,
            xal_coff_ar_hdr((member_name + "/"), n, "100644"),
            obj_bytes,
            obj_pad
        ]
    )

# Build `xa-compile-air-obj-cli` argv for iOS (`--lib` enforced), iOS-Sim (`--lib`), or Win64 COFF targets.
# local
def xal_ext_obj_argv(comp_bin: str, target: str, tc_mode: str, in_flag: str, in_val: str, out_obj: str) -> XalStrlist:
    is_ios = (al_equal(target, "aarch64-apple-ios") or al_equal(target, "aarch64-apple-ios-sim"))
    b0 = append(
        [comp_bin, "--call", "xa-compile-air-obj-cli", "--", "--target", target],
        (["--lib", "--out-obj", out_obj] if al_truthy(is_ios) else ["--out-obj", out_obj])
    )
    b1 = (append(b0, ["-O2"]) if al_truthy(xal_o2_mode_p(tc_mode)) else append(b0, ["-O1"]))
    b2 = (append(b1, ["--strict-types"]) if (string_find(tc_mode, "strict", 0) >= 0) else (append(b1, ["--no-typecheck"]) if (string_find(tc_mode, "notc", 0) >= 0) else b1))
    b3 = (append(b2, ["--verify-ir"]) if (string_find(tc_mode, "verify-ir", 0) >= 0) else b2)
    b4 = (
        append(b3, ["--fp-contract=fast"])
        if (string_find(tc_mode, "+fp-contract=fast", 0) >= 0)
        else b3
    )
    lse = (xal_a64_lse_dd_flag(tc_mode) if al_truthy(is_ios) else None)
    dp = (xal_a64_dp_dd_flag(tc_mode) if al_truthy(is_ios) else None)
    b5 = (append(b4, [lse]) if al_truthy(lse) else b4)
    b6 = (append(b5, [dp]) if al_truthy(dp) else b5)
    return append(b6, [in_flag, in_val])

# Compile or reuse the cached iOS Mach-O `.o` or Win64 COFF `.obj` using the verified compiler snapshot and
# TOCTOU-free staged source copies, with key-bound SHA-256 verification and mode-0600 atomic cache publication.
# local
# !caps: (!io !fs !exec !try)
def xal_ext_ensure_obj(target: str, topo_idxs: list[int], fvec: list[Any], ord_hashes: XalStrlist, src_map: Any, compiler: list[Any], tc_mode: str, cache_dir: str):
    is_win = al_equal(target, "x86_64-pc-windows-msvc")
    comp_key = al_at(compiler, 1)
    okey = xal_hash16_multi(cons("ext-obj-v1", cons(comp_key, cons(target, cons(tc_mode, ord_hashes)))))
    pfx = ("coff_" if al_truthy(is_win) else "ios_")
    ext = (".obj" if al_truthy(is_win) else ".o")
    dom = ("COFF-OBJ-V1\n" if al_truthy(is_win) else "IOS-OBJ-V1\n")
    obj_path = xal_path_join(cache_dir, (pfx + okey + ext))
    sha_path = xal_path_join(cache_dir, (pfx + okey + ".sha256"))
    c_obj = xal_read_input(obj_path)
    c_sha = xal_read_input(sha_path)
    valid_c = (
        (xal_coff_x64_valid_p(c_obj) if al_truthy(is_win) else xal_macho_arm64_valid_p(c_obj))
        if stringp(c_obj)
        else None
    )
    hit_p = (
        (stringp(c_sha) and al_equal(xal_sha256_hex((dom + okey + "\n" + c_obj)), c_sha))
        if al_truthy(valid_c)
        else None
    )
    if al_truthy(hit_p):
        return (obj_path, c_obj, True, None)
    else:
        snap0 = al_at(compiler, 0)
        comp_bytes = al_vec_get_or(compiler, 7, None)
        comp_bin = (snap0 if (stringp(snap0) and (al_len(snap0) > 0)) else (xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes) if stringp(comp_bytes) else None))
        if (comp_bin is None):
            return (None, None, None, ("Cannot materialize private compiler snapshot for " + target + " build"))
        else:
            tmp_tag = str(sys_time_ns())
            stage_dir = (obj_path + ".src." + tmp_tag)
            if (not al_truthy(sys_mkdir(stage_dir))):
                return (None, None, None, ("Cannot create private source staging directory: " + stage_dir))
            else:
                staged_paths, serr = xal_macho_stage_srcs(topo_idxs, fvec, src_map, stage_dir, 0, None)
                if al_truthy(serr):
                    xal_macho_unlink_list(staged_paths)
                    xal_rm_empty_stage(stage_dir)
                    return (None, None, None, serr)
                else:
                    tmp_obj = (obj_path + ".tmp." + tmp_tag)
                    single_p = (pairp(staged_paths) and al_bool((tail(staged_paths) is None)))
                    tmp_man = (None if al_truthy(single_p) else (obj_path + ".man." + tmp_tag))
                    _wm = (
                        bytes_write_file(bytes_concat(xal_macho_man_lines(staged_paths, None)), tmp_man, 384)
                        if al_truthy(tmp_man)
                        else None
                    )
                    argv = xal_ext_obj_argv(comp_bin, target, tc_mode, ("--aln-manifest" if al_truthy(tmp_man) else "--file"), (tmp_man if al_truthy(tmp_man) else head(staged_paths)), tmp_obj)
                    ex = sys_exec(argv, "")
                    if al_truthy(tmp_man):
                        sys_unlink(tmp_man)
                    xal_macho_unlink_list(staged_paths)
                    xal_rm_empty_stage(stage_dir)
                    if (not al_num_eq(head(ex), 0)):
                        sys_unlink(tmp_obj)
                        return (None, None, None, (target + " object compile failed: " + nth(2, ex) + head(tail(ex))))
                    else:
                        bs = xal_read_input(tmp_obj)
                        if (not (stringp(bs) and
                            al_truthy((xal_coff_x64_valid_p(bs) if al_truthy(is_win) else xal_macho_arm64_valid_p(bs))))):
                            sys_unlink(tmp_obj)
                            return (None, None, None, ("Invalid object emitted for " + target))
                        else:
                            dig = xal_sha256_hex((dom + okey + "\n" + bs))
                            tmp_sha = (sha_path + ".tmp." + tmp_tag)
                            ch_ok = al_bool(al_num_eq(head(sys_exec(["/bin/chmod", "0600", tmp_obj], "")), 0))
                            pub_ok = (
                                (
                                    (sys_rename(tmp_sha, sha_path) if al_truthy(sys_rename(tmp_obj, obj_path)) else None)
                                    if al_truthy(bytes_write_file(dig, tmp_sha, 384))
                                    else None
                                )
                                if al_truthy(ch_ok)
                                else None
                            )
                            if al_truthy(pub_ok):
                                return (obj_path, bs, None, None)
                            else:
                                xa_try((lambda : sys_unlink(tmp_obj)))
                                xa_try((lambda : sys_unlink(tmp_sha)))
                                return (None, None, None, ("Cannot publish cached object: " + obj_path))

# Build deterministic JSON link plan sidecar for iOS, iOS-Sim, or Win64 cached static libraries.
# local
def xal_ext_link_plan_json(target: str, out_path: str, obj_path: str, parse_hits: int, parse_misses: int, obj_hit: bool) -> str:
    cmd = (["clang", "-arch", "arm64", "-mios-version-min=17.0", "-Wl,-dead_strip", out_path] if al_equal(target, "aarch64-apple-ios") else (["clang", "-arch", "arm64", "-mios-simulator-version-min=17.0", "-Wl,-dead_strip", out_path] if al_equal(target, "aarch64-apple-ios-sim") else [
        "lld-link",
        "/nologo",
        "/subsystem:console",
        out_path,
        "kernel32.lib",
        "ws2_32.lib",
        "bcrypt.lib",
        "libcmt.lib"
    ]))
    return bytes_concat(
        [
            "{\n",
            "  \"target\": ",
            xal_json_str(target),
            ",\n",
            "  \"archive\": ",
            xal_json_str(out_path),
            ",\n",
            "  \"object\": ",
            xal_json_str(obj_path),
            ",\n",
            "  \"link_cmd\": ",
            xal_macho_json_arr(cmd, None),
            ",\n",
            "  \"mod_parse_hits\": ",
            str(parse_hits),
            ",\n",
            "  \"mod_parse_misses\": ",
            str(parse_misses),
            ",\n",
            "  \"obj_hit\": ",
            ("true" if al_truthy(obj_hit) else "false"),
            "\n",
            "}\n"
        ]
    )

# Incremental cached static-library builder for `aarch64-apple-ios`, `aarch64-apple-ios-sim`, and `x86_64-pc-windows-msvc`.
# Emits an 8-byte aligned Apple/BSD `__.SYMDEF SORTED` `.a` (iOS/iOS-sim, `--lib`) or standard COFF `.lib` (Win64).
# !caps: (!io !fs !exec !actors !try)
def xal_build_ext_target_manifest(target: str, manifest_path: str, out_path: str, compiler: list[Any], cache_dir: str, wb_pair: XalIntpair, t_tot0: int):
    nw = (4 if (head(wb_pair) <= 0) else head(wb_pair))
    comp_key = al_at(compiler, 1)
    compiler_label = al_at(compiler, 2)
    key_path = al_vec_get_or(compiler, 5, None)
    staging_dir = al_vec_get_or(compiler, 6, None)
    stage_info = al_vec_get_or(compiler, 8, None)
    pre_upaths = al_vec_get_or(compiler, 9, None)
    tc_mode = al_vec_get_or(compiler, 10, "")
    acr_m = xal_acr_mode_of(tc_mode)
    is_win = al_equal(target, "x86_64-pc-windows-msvc")
    t_scan0 = sys_time_ns()
    if (not al_equal(acr_m, "")):
        return xal_fail_staged(stage_info, ("--acr / --acr-coop is not supported on --target " + target + " in alien-link"))
    else:
        user_paths, merr = ((pre_upaths, None) if al_truthy(pre_upaths) else xal_read_manifest(manifest_path))
        if al_truthy(merr):
            return xal_fail_staged(stage_info, merr)
        else:
            plan_p = (out_path + (".win64-link.json" if al_truthy(is_win) else ".ios-link.json"))
            plan_err = xal_macho_plan_safe_err(
                plan_p,
                cache_dir,
                key_path,
                staging_dir,
                compiler_label,
                manifest_path,
                user_paths
            )
            if al_truthy(plan_err):
                return xal_fail_staged(stage_info, plan_err)
            else:
                fstats, src_map, ferr = xal_hash_all_sources_with_srcs(user_paths, nw)
                if al_truthy(ferr):
                    return xal_fail_staged(stage_info, ferr)
                else:
                    fvec = vec(*fstats)
                    n_user = al_len(fvec)
                    metas, mod_owner, parse_hits, parse_misses = xal_macho_load_metas_loop(0, n_user, fvec, src_map, comp_key, cache_dir, None, {}, 0, 0)
                    scan_ns = al_wrap((sys_time_ns() - t_scan0))
                    t_comp0 = sys_time_ns()
                    topo_idxs = xal_macho_topo_all(0, n_user, metas, mod_owner, {}, None)
                    ord_hashes = xal_macho_idx_field(topo_idxs, fvec, 4, None)
                    obj_path, obj_bytes, obj_hit, oerr = xal_ext_ensure_obj(target, topo_idxs, fvec, ord_hashes, src_map, compiler, tc_mode, cache_dir)
                    if al_truthy(oerr):
                        return xal_fail_staged(stage_info, oerr)
                    else:
                        comp_ns = al_wrap((sys_time_ns() - t_comp0))
                        t_lnk0 = sys_time_ns()
                        ar_bytes = (
                            xal_coff_lib_pack("app.obj", obj_bytes)
                            if al_truthy(is_win)
                            else xal_bsd_ar_pack("app.o", obj_bytes)
                        )
                        plan_json = xal_ext_link_plan_json(target, out_path, obj_path, parse_hits, parse_misses, obj_hit)
                        link_err = xal_macho_publish_pair(out_path, ar_bytes, plan_p, plan_json, stage_info)
                        if al_truthy(link_err):
                            return xal_fail_staged(stage_info, link_err)
                        else:
                            lnk_ns = al_wrap((sys_time_ns() - t_lnk0))
                            tot_ns = al_wrap((sys_time_ns() - t_tot0))
                            out_bs = al_or(xal_read_input(out_path), lambda: "")
                            out_sz = al_len(out_bs)
                            xal_cleanup_stage_info(stage_info)
                            return ([
                                out_path,
                                manifest_path,
                                compiler_label,
                                cache_dir,
                                n_user,
                                n_user,
                                None,
                                parse_hits,
                                parse_misses,
                                parse_hits,
                                parse_misses,
                                obj_hit,
                                None,
                                al_wrap((al_wrap((scan_ns + 50000)) // 100000)),
                                al_wrap((al_wrap((comp_ns + 50000)) // 100000)),
                                0,
                                al_wrap((al_wrap((lnk_ns + 50000)) // 100000)),
                                al_wrap((al_wrap((tot_ns + 50000)) // 100000)),
                                out_sz,
                                al_len(obj_bytes),
                                0,
                                0,
                                0,
                                0,
                                0,
                                target,
                                plan_p
                            ], None)

# True when `tc-mode` carries the `-g` / `--debug-info` (`+dbg`) flag.
def xal_dbg_mode_p(tc_mode: str) -> bool:
    return al_bool((string_find(tc_mode, "+dbg", 0) >= 0))

# Convert one lowercase/uppercase hex ASCII byte to 0..15, or -1 if invalid.
# local
def xal_dbg_hex_val(c: int) -> int:
    if ((c >= 48) and (c <= 57)):
        return al_wrap((c - 48))
    elif ((c >= 97) and (c <= 102)):
        return al_wrap((c - 87))
    elif ((c >= 65) and (c <= 70)):
        return al_wrap((c - 55))
    else:
        return -1

# Decode a hex-encoded byte string `s` from `i` to `n`.
# local
def xal_dbg_hex_decode(s: str, i: int, n: int, acc: XalStrlist) -> str:
    if (al_wrap((i + 1)) >= n):
        return bytes_concat(reverse(acc))
    else:
        hi = xal_dbg_hex_val(al_at(s, i))
        lo = xal_dbg_hex_val(al_at(s, al_wrap((i + 1))))
        if ((hi < 0) or (lo < 0)):
            return bytes_concat(reverse(acc))
        else:
            return xal_dbg_hex_decode(s, al_wrap((i + 2)), n, cons(bytes_byte((al_wrap((hi << 4)) | lo)), acc))

# Extract all `+dmap:<hex>` `--debug-prefix-map` `(old . new)` pairs from `tc-mode` in CLI order.
# local
def xal_dbg_extract_maps(tc_mode: str, pos: int, acc: list[XalStrpair]) -> list[XalStrpair]:
    hit = string_find(tc_mode, "+dmap:", pos)
    if (hit < 0):
        return reverse(acc)
    else:
        hs = al_wrap((hit + 6))
        nxt = string_find(tc_mode, "+", hs)
        he = (al_len(tc_mode) if (nxt < 0) else nxt)
        raw = xal_dbg_hex_decode(al_sub(tc_mode, hs, he), 0, al_wrap((he - hs)), None)
        eqp = string_find(raw, "=", 0)
        acc2 = (
            cons(cons(al_sub(raw, 0, eqp), al_sub(raw, al_wrap((eqp + 1)), al_len(raw))), acc)
            if (eqp > 0)
            else acc
        )
        return xal_dbg_extract_maps(tc_mode, he, acc2)

# Format `s` as an Alien double-quoted string literal escaping `\`, `"`, `\n`, `\r`, `\t` and dropping raw controls.
# local
def xal_dbg_lisp_str_loop(s: str, i: int, n: int, acc: XalStrlist) -> str:
    if (i >= n):
        return ("\"" + bytes_concat(reverse(acc)) + "\"")
    else:
        c = al_at(s, i)
        return xal_dbg_lisp_str_loop(s, al_wrap((i + 1)), n, (cons("\\\\", acc) if al_num_eq(c, 92) else (cons("\\\"", acc) if al_num_eq(c, 34) else (cons("\\n", acc) if al_num_eq(c, 10) else (cons("\\r", acc) if al_num_eq(c, 13) else (cons("\\t", acc) if al_num_eq(c, 9) else (acc if ((c < 32) or al_num_eq(c, 127)) else cons(bytes_byte(c), acc))))))))

# Format a list of strings as an Alien string list literal `("a" "b" ...)`.
# local
def xal_dbg_lisp_slist(xs: XalStrlist, acc: XalStrlist) -> str:
    if (xs is None):
        return ("(" + bytes_concat(reverse(acc)) + ")")
    else:
        return xal_dbg_lisp_slist(tail(xs), cons(
            (("" if (acc is None) else " ") + xal_dbg_lisp_str_loop(head(xs), 0, al_len(head(xs)), None)),
            acc
        ))

# Format a list of `(old . new)` pairs as an Alien alist literal `(("old" . "new") ...)`.
# local
def xal_dbg_lisp_plist(ps: list[XalStrpair], acc: XalStrlist) -> str:
    if (ps is None):
        return ("(" + bytes_concat(reverse(acc)) + ")")
    else:
        p = head(ps)
        return xal_dbg_lisp_plist(tail(ps), cons(
            (("" if (acc is None) else " ") + "(" + xal_dbg_lisp_str_loop(head(p), 0, al_len(head(p)), None) + " . " + xal_dbg_lisp_str_loop(tail(p), 0, al_len(tail(p)), None) + ")"),
            acc
        ))

# Resolve the current working directory via `pwd`, falling back to `"/"`.
# local
# !caps: (!exec !try)
def xal_dbg_cwd() -> str:
    r = sys_exec(["pwd"], "")
    o = head(tail(r))
    if (al_num_eq(head(r), 0) and (al_len(o) > 1)):
        return al_sub(o, 0, al_wrap((al_len(o) - 1)))
    else:
        return "/"

# Make relative paths absolute against `cwd` while preserving manifest order.
# local
def xal_dbg_abs_paths(cwd: str, ps: XalStrlist, acc: XalStrlist) -> XalStrlist:
    if (ps is None):
        return reverse(acc)
    else:
        p = head(ps)
        ap = (p if ((al_len(p) > 0) and al_num_eq(al_at(p, 0), 47)) else xal_path_join(cwd, p))
        return xal_dbg_abs_paths(cwd, tail(ps), cons(ap, acc))

# Collect source hashes from `fvec` in manifest order `0..n-1`.
# local
def xal_dbg_ordered_hashes(fvec: list[Any], i: int, n: int, acc: XalStrlist) -> XalStrlist:
    if (i >= n):
        return reverse(acc)
    else:
        return xal_dbg_ordered_hashes(fvec, al_wrap((i + 1)), n, cons(al_at(al_at(fvec, i), 4), acc))

# True when `bs` begins with a valid 64-byte ELF header (`\x7fELF`).
# local
def xal_dbg_elf_valid_p(bs: Any) -> bool:
    return (
        stringp(bs) and
        (
            al_bool((al_len(bs) >= 64)) and
            (
                al_bool(al_num_eq(al_at(bs, 0), 127)) and
                (
                    al_bool(al_num_eq(al_at(bs, 1), 69)) and
                    (al_bool(al_num_eq(al_at(bs, 2), 76)) and al_bool(al_num_eq(al_at(bs, 3), 70)))
                )
            )
        )
    )

# Build compiler argv for Linux ELF64 `-g` build using the verified compiler snapshot, placing compiler-side flags after `--`.
# local
def xal_dbg_compile_argv(comp_bin: str, target: str, tc_mode: str, man_path: str, out_elf: str, dbg_spec: str) -> XalStrlist:
    is_a64 = al_equal(target, "aarch64-linux")
    o2 = xal_o2_mode_p(tc_mode)
    acr = xal_acr_mode_of(tc_mode)
    vir = xal_verify_ir_mode_p(tc_mode)
    plus = string_find(tc_mode, "+", 0)
    tcm = (tc_mode if (plus < 0) else al_sub(tc_mode, 0, plus))
    entry = (("xa-acr-compile-a64-elf-opts" if al_truthy(is_a64) else "xa-acr-compile-elf-opts") if (not al_equal(acr, "")) else ("xa-compile-air-elf-verified" if al_truthy(vir) else ("xa-compile-air-a64-elf-dbg" if al_truthy(is_a64) else "xa-compile-air-m4b-elf-dbg")))
    args_s = (("(" + ("t " if al_truthy(o2) else "nil ") + ("nil " if al_equal(acr, "acr-coop") else "t ") + "nil \"all\" nil " + dbg_spec + ")") if (not al_equal(acr, "")) else (("(\"all\" t nil t " + ("t " if al_truthy(o2) else "nil ") + "nil nil " + ("t " if al_truthy(is_a64) else "nil ") + dbg_spec + ")") if al_truthy(vir) else ("(\"all\" t nil t " + ("t " if al_truthy(o2) else "nil ") + "nil nil " + dbg_spec + ")")))
    b0 = [comp_bin, "--call", entry, "--aln-manifest", man_path, "--args", args_s, "--out-elf", out_elf]
    b1 = (append(b0, ["--strict-types"]) if al_equal(tcm, "strict") else (append(b0, ["--no-typecheck"]) if al_equal(tcm, "notc") else b0))
    lse = (xal_a64_lse_dd_flag(tc_mode) if al_truthy(is_a64) else None)
    dp = (xal_a64_dp_dd_flag(tc_mode) if al_truthy(is_a64) else None)
    fpc = al_bool((string_find(tc_mode, "+fp-contract=fast", 0) >= 0))
    extra = append(
        (["--verify-ir"] if al_truthy(vir) else None),
        append(
            (["--fp-contract=fast"] if al_truthy(fpc) else None),
            append(([lse] if al_truthy(lse) else None), ([dp] if al_truthy(dp) else None))
        )
    )
    if al_truthy(extra):
        return append(b1, cons("--", extra))
    else:
        return b1

# Re-verify every manifest source file still matches its pre-compile digest before publishing to the cache.
# local
# !caps: (!fs-ro !try)
def xal_dbg_hashes_match_p(ps: XalStrlist, hs: XalStrlist) -> bool:
    if (ps is None):
        return al_bool((hs is None))
    elif (hs is None):
        return None
    elif (xal_read_matching_source(head(ps), head(hs)) is None):
        return None
    else:
        return xal_dbg_hashes_match_p(tail(ps), tail(hs))

# Read a little-endian unsigned 64-bit integer from `bs` at byte offset `off`.
# local
def xal_dbg_rd_u64_le(bs: str, off: int) -> int:
    return (al_at(bs, off) | (al_wrap((al_at(bs, al_wrap((off + 1))) << 8)) | (al_wrap((al_at(bs, al_wrap((off + 2))) << 16)) | (al_wrap((al_at(bs, al_wrap((off + 3))) << 24)) | (al_wrap((al_at(bs, al_wrap((off + 4))) << 32)) | (al_wrap((al_at(bs, al_wrap((off + 5))) << 40)) | (al_wrap((al_at(bs, al_wrap((off + 6))) << 48)) | al_wrap((al_at(bs, al_wrap((off + 7))) << 56)))))))))

# Encode a 64-bit integer as 8 little-endian bytes.
# local
def xal_dbg_wr_u64_le(v: int) -> str:
    return bytes_concat(
        [
            bytes_byte((v & 255)),
            bytes_byte(((v >> 8) & 255)),
            bytes_byte(((v >> 16) & 255)),
            bytes_byte(((v >> 24) & 255)),
            bytes_byte(((v >> 32) & 255)),
            bytes_byte(((v >> 40) & 255)),
            bytes_byte(((v >> 48) & 255)),
            bytes_byte(((v >> 56) & 255))
        ]
    )

# Expand the RW `PT_LOAD` segment's `p_memsz` by `bss-size - 180224` when `--bss-size > 180224`.
# local
def xal_dbg_patch_bss_size(bs: str, bss_size: int) -> str | None:
    if al_num_eq(bss_size, 180224):
        return bs
    elif ((al_len(bs) < 176) or
        (not al_num_eq(al_at(bs, 120), 1)) or
        (not al_num_eq(al_at(bs, 121), 0)) or
        (not al_num_eq(al_at(bs, 122), 0)) or
        (not al_num_eq(al_at(bs, 123), 0)) or
        (not al_num_eq(al_at(bs, 124), 6)) or
        (not al_num_eq(al_at(bs, 125), 0)) or
        (not al_num_eq(al_at(bs, 126), 0)) or
        (not al_num_eq(al_at(bs, 127), 0))):
        return None
    else:
        old_memsz = xal_dbg_rd_u64_le(bs, 160)
        new_memsz = al_wrap((old_memsz + al_wrap((bss_size - 180224))))
        return bytes_concat([al_sub(bs, 0, 160), xal_dbg_wr_u64_le(new_memsz), al_sub(bs, 168, al_len(bs))])

# Compile or reuse a content-addressed whole-program Linux ELF64 `-g` executable in `cache-dir` with key-bound SHA-256 verification.
# local
# !caps: (!io !fs !exec !try)
def xal_dbg_ensure_elf(target: str, abs_paths: XalStrlist, ord_hashes: XalStrlist, compiler: list[Any], tc_mode: str, bss_size: int, cache_dir: str, cwd: str):
    comp_key = al_at(compiler, 1)
    dkey = xal_hash16_multi(
        cons(
            "elf-dbg-v1",
            cons(
                comp_key,
                cons(target, cons(tc_mode, cons(str(bss_size), cons(cwd, append(abs_paths, ord_hashes)))))
            )
        )
    )
    elf_path = xal_path_join(cache_dir, ("elfdbg_" + dkey + ".elf"))
    sha_path = xal_path_join(cache_dir, ("elfdbg_" + dkey + ".sha256"))
    c_elf = xal_read_input(elf_path)
    c_sha = xal_read_input(sha_path)
    hit_p = (
        (stringp(c_sha) and al_equal(xal_sha256_hex(("ELF-DBG-V1\n" + dkey + "\n" + c_elf)), c_sha))
        if al_truthy(xal_dbg_elf_valid_p(c_elf))
        else None
    )
    if al_truthy(hit_p):
        return (c_elf, True, None)
    else:
        snap0 = al_at(compiler, 0)
        comp_bytes = al_vec_get_or(compiler, 7, None)
        comp_bin = (snap0 if (stringp(snap0) and (al_len(snap0) > 0)) else (xal_ensure_cached_compiler_snap(cache_dir, comp_key, comp_bytes) if stringp(comp_bytes) else None))
        if (comp_bin is None):
            return (None, None, "Cannot materialize private compiler snapshot for -g ELF64 build")
        else:
            tag = str(sys_time_ns())
            tmp_man = (elf_path + ".man." + tag)
            tmp_elf = (elf_path + ".tmp." + tag)
            tmp_sha = (sha_path + ".tmp." + tag)
            pmaps = xal_dbg_extract_maps(tc_mode, 0, None)
            dspec = ("(" + xal_dbg_lisp_str_loop(cwd, 0, al_len(cwd), None) + " " + xal_dbg_lisp_slist(reverse(abs_paths), None) + " () " + xal_dbg_lisp_plist(pmaps, None) + " nil)")
            wm_ok = bytes_write_file(bytes_concat(xal_macho_man_lines(abs_paths, None)), tmp_man, 384)
            if (not al_truthy(wm_ok)):
                xa_try((lambda : sys_unlink(tmp_man)))
                return (None, None, "Cannot write temporary manifest for -g ELF64 build")
            else:
                ex = sys_exec(xal_dbg_compile_argv(comp_bin, target, tc_mode, tmp_man, tmp_elf, dspec), "")
                xa_try((lambda : sys_unlink(tmp_man)))
                if (not al_num_eq(head(ex), 0)):
                    xa_try((lambda : sys_unlink(tmp_elf)))
                    return (None, None, ("-g ELF64 compile failed: " + nth(2, ex) + head(tail(ex))))
                elif (not al_truthy(xal_dbg_hashes_match_p(abs_paths, ord_hashes))):
                    xa_try((lambda : sys_unlink(tmp_elf)))
                    return (None, None, "Source changed during -g ELF64 build")
                else:
                    bs0 = xal_read_input(tmp_elf)
                    if (not al_truthy(xal_dbg_elf_valid_p(bs0))):
                        xa_try((lambda : sys_unlink(tmp_elf)))
                        return (None, None, "Invalid ELF64 binary emitted for -g build")
                    else:
                        bs = xal_dbg_patch_bss_size(bs0, bss_size)
                        if (bs is None):
                            xa_try((lambda : sys_unlink(tmp_elf)))
                            return (None, None, "Cannot patch RW PT_LOAD p_memsz for --bss-size in -g ELF64")
                        else:
                            wrote_p = (True if al_num_eq(bss_size, 180224) else bytes_write_file(bs, tmp_elf, 384))
                            dig = xal_sha256_hex(("ELF-DBG-V1\n" + dkey + "\n" + bs))
                            ch_ok = (
                                al_bool(al_num_eq(head(sys_exec(["/bin/chmod", "0600", tmp_elf], "")), 0))
                                if al_truthy(wrote_p)
                                else None
                            )
                            pub_ok = (
                                (
                                    (sys_rename(tmp_sha, sha_path) if al_truthy(sys_rename(tmp_elf, elf_path)) else None)
                                    if al_truthy(bytes_write_file(dig, tmp_sha, 384))
                                    else None
                                )
                                if al_truthy(ch_ok)
                                else None
                            )
                            if al_truthy(pub_ok):
                                return (bs, None, None)
                            else:
                                xa_try((lambda : sys_unlink(tmp_elf)))
                                xa_try((lambda : sys_unlink(tmp_sha)))
                                return (None, None, ("Cannot publish cached -g ELF64 binary: " + elf_path))

# Whole-program cached Linux ELF64 `-g` builder preserving full DWARF sections across all manifest modules.
# !caps: (!io !fs !exec !actors !try)
def xal_build_linux_dbg_manifest(target: str, manifest_path: str, out_elf: str, compiler: list[Any], cache_dir: str, wb_pair: XalIntpair, t_tot0: int):
    nw = (4 if (head(wb_pair) <= 0) else head(wb_pair))
    bss_size = tail(wb_pair)
    compiler_label = al_at(compiler, 2)
    key_path = al_vec_get_or(compiler, 5, None)
    staging_dir = al_vec_get_or(compiler, 6, None)
    stage_info = al_vec_get_or(compiler, 8, None)
    pre_upaths = al_vec_get_or(compiler, 9, None)
    tc_mode = al_vec_get_or(compiler, 10, "")
    t_scan0 = sys_time_ns()
    plan_path = xal_path_join(cache_dir, xal_plan_file_name_for(target))
    if (bss_size < 180224):
        return xal_fail_staged(stage_info, "--bss-size < 180224 is not supported with -g (minimum runtime BSS is 180224)")
    else:
        return xal_let_chain(
            xal_fail_staged(stage_info),
            (bind_ok(calias(cerr), xal_output_cache_alias(out_elf, cache_dir, key_path, plan_path, staging_dir)))(
                fail_if(calias),
                (
                    lambda user_paths, merr:
                        None
                )(*(((pre_upaths, None) if al_truthy(pre_upaths) else xal_read_manifest(manifest_path)))),
                (
                    lambda alias, alias_err:
                        None
                )(*((
                        xal_output_input_alias(out_elf, cons(compiler_label, cons(manifest_path, user_paths)))
                        if ((not al_truthy(merr)) and (pre_upaths is None))
                        else (None, None)
                    ))),
                fail_if(merr),
                fail_if(alias_err),
                fail_when(alias, ("XAO output aliases a build input: " + alias)),
                bind_ok(fstats(src_map, ferr), xal_hash_all_sources_with_srcs(user_paths, nw))
            ),
            (
                lambda dup_err:
                    (
                        xal_fail_staged(stage_info, dup_err)
                        if stringp(dup_err)
                        else (
                            lambda fvec:
                                (
                                    lambda n_user:
                                        (
                                            lambda cwd:
                                                (
                                                    lambda abs_paths:
                                                        (
                                                            lambda ord_hashes:
                                                                (
                                                                    lambda scan_ns:
                                                                        (
                                                                            lambda t_comp0:
                                                                                (
                                                                                    lambda elf_bytes, hit_p, cerr2:
                                                                                        (
                                                                                            xal_fail_staged(stage_info, cerr2)
                                                                                            if al_truthy(cerr2)
                                                                                            else (
                                                                                                lambda comp_ns:
                                                                                                    (
                                                                                                        lambda t_lnk0:
                                                                                                            (
                                                                                                                xal_fail_staged(stage_info, ("Failed to publish -g ELF64 atomically to " + out_elf))
                                                                                                                if (not al_truthy(xal_publish_elf_with_stage(elf_bytes, out_elf, stage_info)))
                                                                                                                else (
                                                                                                                    lambda lnk_ns:
                                                                                                                        (
                                                                                                                            lambda tot_ns:
                                                                                                                                (
                                                                                                                                    lambda hits:
                                                                                                                                        (
                                                                                                                                            lambda misses:
                                                                                                                                                (xal_cleanup_stage_info(stage_info), ([
                                                                                                                                                    out_elf,
                                                                                                                                                    manifest_path,
                                                                                                                                                    compiler_label,
                                                                                                                                                    cache_dir,
                                                                                                                                                    n_user,
                                                                                                                                                    n_user,
                                                                                                                                                    True,
                                                                                                                                                    hits,
                                                                                                                                                    misses,
                                                                                                                                                    hits,
                                                                                                                                                    misses,
                                                                                                                                                    hit_p,
                                                                                                                                                    True,
                                                                                                                                                    al_wrap((al_wrap((scan_ns + 50000)) // 100000)),
                                                                                                                                                    al_wrap((al_wrap((comp_ns + 50000)) // 100000)),
                                                                                                                                                    0,
                                                                                                                                                    al_wrap((al_wrap((lnk_ns + 50000)) // 100000)),
                                                                                                                                                    al_wrap((al_wrap((tot_ns + 50000)) // 100000)),
                                                                                                                                                    al_len(elf_bytes),
                                                                                                                                                    0,
                                                                                                                                                    0,
                                                                                                                                                    0,
                                                                                                                                                    0,
                                                                                                                                                    0,
                                                                                                                                                    0,
                                                                                                                                                    "linux-dbg-elf",
                                                                                                                                                    target
                                                                                                                                                ], None))[-1]
                                                                                                                                        )((0 if al_truthy(hit_p) else 1))
                                                                                                                                )((1 if al_truthy(hit_p) else 0))
                                                                                                                        )(al_wrap((sys_time_ns() - t_tot0)))
                                                                                                                )(al_wrap((sys_time_ns() - t_lnk0)))
                                                                                                            )
                                                                                                    )(sys_time_ns())
                                                                                            )(al_wrap((sys_time_ns() - t_comp0)))
                                                                                        )
                                                                                )(*(xal_dbg_ensure_elf(target, abs_paths, ord_hashes, compiler, tc_mode, bss_size, cache_dir, cwd)))
                                                                        )(sys_time_ns())
                                                                )(al_wrap((sys_time_ns() - t_scan0)))
                                                        )(xal_dbg_ordered_hashes(fvec, 0, n_user, None))
                                                )(xal_dbg_abs_paths(cwd, user_paths, None))
                                        )(xal_dbg_cwd())
                                )(al_len(fvec))
                        )(vec(*fstats))
                    )
            )(xal_manifest_dup_err_with_srcs(user_paths, nw, src_map))
        )

