# [Alien pure view (python) | 52 fns, 0 structs | 0 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Converts a validated Alien-S leaf, struct, or field name into its readable Lean 4 definition identifier.
def xal_as_fn_ident(raw: str) -> str:
    r = xal_as_lean_def_ident(raw)
    if al_truthy(head(r)):
        return tail(r)
    else:
        return xal_lean_ident(raw)

# Returns the 2-character lowercase hex escape `_xHH_` for byte `b` in 0..255.
# local
def xal_as_hex_escape(b: int) -> str:
    hex = "0123456789abcdef"
    hi = ((b >> 4) & 15)
    lo = (b & 15)
    return ("_x" + al_sub(hex, hi, al_wrap((hi + 1))) + al_sub(hex, lo, al_wrap((lo + 1))) + "_")

# Tail-recursively encodes each byte of `s` with a prefix-free injective code (`_` -> `_u`, `-` -> `_d`, other -> `_xHH_`).
# local
def xal_as_var_encode_loop(s: str, i: int, n: int, acc: list[str]) -> str:
    if (i >= n):
        return bytes_concat(reverse(acc))
    else:
        c = al_at(s, i)
        if (((c >= 65) and (c <= 90)) or ((c >= 97) and (c <= 122)) or ((c >= 48) and (c <= 57))):
            return xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons(al_sub(s, i, al_wrap((i + 1))), acc))
        elif al_num_eq(c, 95):
            return xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons("_u", acc))
        elif al_num_eq(c, 45):
            return xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons("_d", acc))
        else:
            return xal_as_var_encode_loop(s, al_wrap((i + 1)), n, cons(xal_as_hex_escape(c), acc))

# Injectively encodes an Alien-S parameter or local name under the `v_` prefix, disjoint from `t_*`, keywords, and prelude symbols.
def xal_as_var_base(raw: str) -> str:
    return ("v_" + xal_as_var_encode_loop(raw, 0, al_len(raw), None))

# Returns true if ASCII byte `c` can appear inside a Lean 4 identifier token.
# local
def xal_as_ident_byte_p(c: int) -> bool:
    return (
        (al_bool((c >= 65)) and al_bool((c <= 90))) or
        (
            (al_bool((c >= 97)) and al_bool((c <= 122))) or
            (
                (al_bool((c >= 48)) and al_bool((c <= 57))) or
                (al_bool(al_num_eq(c, 95)) or al_bool(al_num_eq(c, 39)))
            )
        )
    )

# Scans Lean source string `src` outside double-quoted strings for whole-token occurrence of identifier `nm`.
# local
def xal_as_ident_used_loop(nm: str, nlen: int, src: str, slen: int, i: int, in_str: bool) -> bool:
    if (i >= slen):
        return None
    else:
        c = al_at(src, i)
        if al_truthy(in_str):
            if al_num_eq(c, 92):
                return xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 2)), True)
            elif al_num_eq(c, 34):
                return xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), None)
            else:
                return xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), True)
        elif al_num_eq(c, 34):
            return xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), True)
        elif ((al_wrap((i + nlen)) <= slen) and
            al_truthy(string_eq_at(src, i, nm)) and
            (al_num_eq(i, 0) or (not al_truthy(xal_as_ident_byte_p(al_at(src, al_wrap((i - 1))))))) and
            (al_num_eq(al_wrap((i + nlen)), slen) or
                (not al_truthy(xal_as_ident_byte_p(al_at(src, al_wrap((i + nlen)))))))):
            return True
        else:
            return xal_as_ident_used_loop(nm, nlen, src, slen, al_wrap((i + 1)), None)

# Returns true when Lean identifier `nm` is referenced outside string literals in `src`.
def xal_as_ident_used_p(nm: str, src: str) -> bool:
    if (al_num_eq(al_len(nm), 0) or al_equal(nm, "_")):
        return None
    else:
        return xal_as_ident_used_loop(nm, al_len(nm), src, al_len(src), 0, None)

# Returns `nm` if used in `body`, else `"_"` so `lean -DwarningAsError=true` emits zero unused-variable warnings.
def xal_as_blank_unused(nm: str, body: str) -> str:
    if al_truthy(xal_as_ident_used_p(nm, body)):
        return nm
    else:
        return "_"

# Formats a right-nested Lean type tuple from a list of type strings (`Unit` when empty).
def xal_as_tuple_type(tys: list[str]) -> str:
    if (tys is None):
        return "Unit"
    elif (tail(tys) is None):
        return head(tys)
    else:
        return (head(tys) + " × (" + xal_as_tuple_type(tail(tys)) + ")")

# Formats a right-nested Lean value or pattern tuple from a list of element strings (`()` when empty).
def xal_as_tuple_val(vs: list[str]) -> str:
    if (vs is None):
        return "()"
    elif (tail(vs) is None):
        return head(vs)
    else:
        return ("(" + head(vs) + ", " + xal_as_tuple_val(tail(vs)) + ")")

# Formats a right-nested Lean pattern tuple blanking any variable unused in `body`.
def xal_as_tuple_pat(vs: list[str], body: str) -> str:
    if (vs is None):
        return "_"
    elif (tail(vs) is None):
        return xal_as_blank_unused(head(vs), body)
    else:
        return ("(" + xal_as_blank_unused(head(vs), body) + ", " + xal_as_tuple_pat(tail(vs), body) + ")")

# Maps `mslots` `(slot-key . 'slice|'io)` to their Lean type strings.
def xal_as_mslots_types(mslots: list[tuple[str, str]], acc: list[str]) -> list[str]:
    if (mslots is None):
        return reverse(acc)
    else:
        return xal_as_mslots_types(tail(mslots), cons(("IoEnv σ" if al_eq(tail(head(mslots)), sym("io")) else "Slice"), acc))

# Packs current live Lean variable names for `mslots` from `live` map into a `MutState` tuple expression.
def xal_as_pack_ms(mslots: list[tuple[str, str]], live: dict[str, str]) -> str:
    return xal_as_tuple_val(xal_as_live_vars(mslots, live, None))

# Collects current live Lean variable names for `mslots` in slot order.
def xal_as_live_vars(mslots: list[tuple[str, str]], live: dict[str, str], acc: list[str]) -> list[str]:
    if (mslots is None):
        return reverse(acc)
    else:
        return xal_as_live_vars(tail(mslots), live, cons(live.get(head(head(mslots))), acc))

# Allocates a fresh SSA temporary strictly under the disjoint `t_<n>` prefix, returning `(cons fresh-name est')`.
def xal_as_fresh_var(_pfx: str, est: list[Any]) -> tuple[str, list[Any]]:
    id = al_at(est, 0)
    nm = ("t_" + str(id))
    return cons(
        nm,
        [
            al_wrap((id + 1)),
            al_at(est, 1),
            al_at(est, 2),
            al_at(est, 3),
            al_at(est, 4),
            al_at(est, 5),
            al_at(est, 6)
        ]
    )

# Allocates a fresh lexical variable id `lid`, returning `(cons lid est')`.
def xal_as_fresh_lid(est: list[Any]) -> tuple[int, list[Any]]:
    lid = al_at(est, 1)
    return cons(
        lid,
        [
            al_at(est, 0),
            al_wrap((lid + 1)),
            al_at(est, 2),
            al_at(est, 3),
            al_at(est, 4),
            al_at(est, 5),
            al_at(est, 6)
        ]
    )

# Updates `est`'s `live` map for one mutable state slot `key -> new-var`.
def xal_as_set_live(est: list[Any], key: str, v: str) -> list[Any]:
    return [
        al_at(est, 0),
        al_at(est, 1),
        al_at(est, 2),
        al_at(est, 3),
        map_put(al_at(est, 4), key, v),
        al_at(est, 5),
        al_at(est, 6)
    ]

# Replaces `est`'s `live` map completely.
def xal_as_replace_live(est: list[Any], nlive: dict[str, str]) -> list[Any]:
    return [al_at(est, 0), al_at(est, 1), al_at(est, 2), al_at(est, 3), nlive, al_at(est, 5), al_at(est, 6)]

# Replaces `est`'s `scope` map while keeping all updated `vals`, `live`, counters, and `loop-defs`.
def xal_as_replace_scope(est: list[Any], nscope: dict[str, int]) -> list[Any]:
    return [al_at(est, 0), al_at(est, 1), nscope, al_at(est, 3), al_at(est, 4), al_at(est, 5), al_at(est, 6)]

# Updates `est`'s `vals` map for lexical id `lid -> new-var`.
def xal_as_set_val(est: list[Any], lid: int, v: str) -> list[Any]:
    return [
        al_at(est, 0),
        al_at(est, 1),
        al_at(est, 2),
        map_put(al_at(est, 3), lid, v),
        al_at(est, 4),
        al_at(est, 5),
        al_at(est, 6)
    ]

# Binds a new lexical scalar variable `src-nm -> (fresh lid -> lv)` in `est`.
def xal_as_bind_scalar(est: list[Any], src_nm: str, lv: str) -> list[Any]:
    r = xal_as_fresh_lid(est)
    lid = head(r)
    e1 = tail(r)
    return [
        al_at(e1, 0),
        al_at(e1, 1),
        map_put(al_at(e1, 2), src_nm, lid),
        map_put(al_at(e1, 3), lid, lv),
        al_at(e1, 4),
        al_at(e1, 5),
        al_at(e1, 6)
    ]

# Allocates fresh Lean variable names for every slot in `slots`, returning `(vec vars-list new-live est')`.
def xal_as_fresh_slots(slots: list[tuple[str, str]], live: dict[str, str], est: list[Any], acc: list[str]) -> list[Any]:
    if (slots is None):
        return [reverse(acc), live, est]
    else:
        sl = head(slots)
        k = head(sl)
        pfx = ("io" if al_eq(tail(sl), sym("io")) else xal_as_var_base(k))
        fv = xal_as_fresh_var(pfx, est)
        return xal_as_fresh_slots(tail(slots), map_put(live, k, head(fv)), tail(fv), cons(head(fv), acc))

# Advances index `i` past a maximal contiguous run of Lean identifier bytes in `src`.
# local
def xal_as_scan_ident_end(src: str, slen: int, i: int) -> int:
    if ((i < slen) and al_truthy(xal_as_ident_byte_p(al_at(src, i)))):
        return xal_as_scan_ident_end(src, slen, al_wrap((i + 1)))
    else:
        return i

# Collects all whole-token Lean identifiers occurring outside double-quoted strings in `src` into `acc`.
# local
def xal_as_collect_idents_loop(src: str, slen: int, i: int, in_str: bool, acc: dict[str, bool]) -> dict[str, bool]:
    if (i >= slen):
        return acc
    else:
        c = al_at(src, i)
        if al_truthy(in_str):
            if al_num_eq(c, 92):
                return xal_as_collect_idents_loop(src, slen, al_wrap((i + 2)), True, acc)
            elif al_num_eq(c, 34):
                return xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), None, acc)
            else:
                return xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), True, acc)
        elif al_num_eq(c, 34):
            return xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), True, acc)
        elif al_truthy(xal_as_ident_byte_p(c)):
            j = xal_as_scan_ident_end(src, slen, al_wrap((i + 1)))
            tok = al_sub(src, i, j)
            acc2 = (acc if (tok in acc) else map_put(acc, tok, True))
            return xal_as_collect_idents_loop(src, slen, j, None, acc2)
        else:
            return xal_as_collect_idents_loop(src, slen, al_wrap((i + 1)), None, acc)

# Returns `nm` when present in `used`, else `"_"` to suppress unused-variable warnings.
# local
def xal_as_blank_from_set(nm: str, used: dict[str, bool]) -> str:
    if ((al_len(nm) > 0) and (not al_equal(nm, "_")) and (nm in used)):
        return nm
    else:
        return "_"

# Appends `n` closing parentheses onto `sb`.
# local
# !unique: sb: !strbuf, -> !strbuf
def xal_as_push_rparens(sb: Strbuf, n: int) -> Strbuf:
    if (n <= 0):
        return sb
    else:
        return xal_as_push_rparens(strbuf_push_byte_bang(sb, 41), al_wrap((n - 1)))

# Tail-recursively formats a right-nested Lean tuple pattern into `sb`, blanking names absent from `used`.
# local
# !unique: sb: !strbuf
def xal_as_tuple_pat_sb(vs: list[str], used: dict[str, bool], opens: int, sb: Strbuf) -> str:
    if (tail(vs) is None):
        sb1: Strbuf = strbuf_push_str_bang(sb, xal_as_blank_from_set(head(vs), used))  # !unique
        sb2: Strbuf = xal_as_push_rparens(sb1, opens)  # !unique
        return strbuf_to_str(sb2)
    else:
        sb1: Strbuf = strbuf_push_byte_bang(sb, 40)  # !unique
        sb2: Strbuf = strbuf_push_str_bang(sb1, xal_as_blank_from_set(head(vs), used))  # !unique
        sb3: Strbuf = strbuf_push_str_bang(sb2, ", ")  # !unique
        return xal_as_tuple_pat_sb(tail(vs), used, al_wrap((opens + 1)), sb3)

# Formats a right-nested Lean pattern tuple blanking any variable absent from `used`.
# local
def xal_as_tuple_pat_set(vs: list[str], used: dict[str, bool]) -> str:
    if (vs is None):
        return "_"
    elif (tail(vs) is None):
        return xal_as_blank_from_set(head(vs), used)
    else:
        return xal_as_tuple_pat_sb(vs, used, 0, strbuf_new(64))

# Appends `n` ASCII space bytes onto `sb` in 64-byte chunks.
# local
# !unique: sb: !strbuf, -> !strbuf
def xal_as_push_spaces(sb: Strbuf, n: int) -> Strbuf:
    sp64 = "                                                                "
    if (n <= 0):
        return sb
    elif (n >= 64):
        return xal_as_push_spaces(strbuf_push_str_bang(sb, sp64), al_wrap((n - 64)))
    else:
        return strbuf_push_slice_bang(sb, sp64, 0, n)

# Tail-recursively appends `s[i..n)` into `sb`, inserting `sp` spaces after every internal newline.
# local
# !unique: sb: !strbuf, -> !strbuf
def xal_as_push_indented_loop(sb: Strbuf, s: str, i: int, n: int, sp: int) -> Strbuf:
    hit = bytes_find_byte(s, i, 10)
    if ((hit < 0) or al_num_eq(al_wrap((hit + 1)), n)):
        return strbuf_push_slice_bang(sb, s, i, n)
    else:
        sb1: Strbuf = strbuf_push_slice_bang(sb, s, i, al_wrap((hit + 1)))  # !unique
        sb2: Strbuf = xal_as_push_spaces(sb1, sp)  # !unique
        return xal_as_push_indented_loop(sb2, s, al_wrap((hit + 1)), n, sp)

# Appends `s` into `sb` with `sp` leading spaces on its first line and after every internal newline.
# local
# !unique: sb: !strbuf, -> !strbuf
def xal_as_push_indented(sb: Strbuf, s: str, sp: int) -> Strbuf:
    if (sp <= 0):
        return strbuf_push_str_bang(sb, s)
    else:
        return xal_as_push_indented_loop(xal_as_push_spaces(sb, sp), s, 0, al_len(s), sp)

# Tail-recursively appends `s[i..n)` into `sb`, inserting `pad` after every internal newline.
# local
# !unique: sb: !strbuf
def xal_as_indent_sb(sb: Strbuf, s: str, i: int, n: int, pad: str) -> str:
    hit = bytes_find_byte(s, i, 10)
    if ((hit < 0) or al_num_eq(al_wrap((hit + 1)), n)):
        return strbuf_to_str(strbuf_push_slice_bang(sb, s, i, n))
    else:
        sb1: Strbuf = strbuf_push_slice_bang(sb, s, i, al_wrap((hit + 1)))  # !unique
        sb2: Strbuf = strbuf_push_str_bang(sb1, pad)  # !unique
        return xal_as_indent_sb(sb2, s, al_wrap((hit + 1)), n, pad)

# Formats an indented block by prefixing `pad` to every line of `s`.
def xal_as_indent(s: str, pad: str) -> str:
    n = al_len(s)
    return xal_as_indent_sb(strbuf_push_str_bang(strbuf_new(al_wrap((n + al_len(pad)))), pad), s, 0, n, pad)

# Builds `(cons header-str adds-indent-p)` for one step against the live `used` identifier set, or `(cons "" nil)` for unknown tags.
# local
def xal_as_step_header(st: list[Any], used: dict[str, bool]) -> tuple[str, bool]:
    tag = al_at(st, 0)
    if al_eq(tag, sym("let-val")):
        return cons(
            ("let " + xal_as_blank_from_set(al_at(st, 1), used) + " : " + al_at(st, 2) + " := " + al_at(st, 3) + "\n"),
            None
        )
    elif al_eq(tag, sym("let-tuple")):
        return cons(("let " + xal_as_tuple_pat_set(al_at(st, 1), used) + " := " + al_at(st, 2) + "\n"), None)
    elif al_eq(tag, sym("opt-val")):
        return cons(
            ("match " + al_at(st, 2) + " with\n" + "| none => SRes.trap " + al_at(st, 3) + "\n" + "| some " + xal_as_blank_from_set(al_at(st, 1), used) + " =>\n"),
            True
        )
    elif al_eq(tag, sym("opt-pair")):
        return cons(
            ("match " + al_at(st, 3) + " with\n" + "| none => SRes.trap " + al_at(st, 4) + "\n" + "| some (" + xal_as_blank_from_set(al_at(st, 1), used) + ", " + xal_as_blank_from_set(al_at(st, 2), used) + ") =>\n"),
            True
        )
    elif al_eq(tag, sym("sres-sub")):
        return cons(
            ("match " + al_at(st, 3) + " with\n" + "| SRes.trap ms_t => SRes.trap ms_t\n" + "| SRes.outOfFuel ms_o => SRes.outOfFuel ms_o\n" + "| SRes.ok " + xal_as_blank_from_set(al_at(st, 1), used) + " " + xal_as_tuple_pat_set(al_at(st, 2), used) + " =>\n"),
            True
        )
    elif al_eq(tag, sym("sres-call")):
        return cons(
            ("match " + al_at(st, 1) + " with\n" + "| SRes.trap " + al_at(st, 3) + " => SRes.trap " + al_at(st, 4) + "\n" + "| SRes.outOfFuel " + al_at(st, 5) + " => SRes.outOfFuel " + al_at(st, 6) + "\n" + "| SRes.ok " + xal_as_blank_from_set(al_at(st, 2), used) + " " + xal_as_tuple_pat_set(al_at(st, 7), used) + " =>\n"),
            True
        )
    else:
        return cons("", None)

# Resolves innermost-first `steps` into outermost-first `(header . adds-indent-p)` items while accumulating used identifiers.
# local
def xal_as_resolve_steps(steps: list[list[Any]], used: dict[str, bool], acc: list[tuple[str, bool]]) -> list[tuple[str, bool]]:
    if (steps is None):
        return acc
    else:
        item = xal_as_step_header(head(steps), used)
        hdr = head(item)
        if al_num_eq(al_len(hdr), 0):
            return xal_as_resolve_steps(tail(steps), used, acc)
        else:
            return xal_as_resolve_steps(tail(steps), xal_as_collect_idents_loop(hdr, al_len(hdr), 0, None, used), cons(item, acc))

# Emits outermost-first step headers and final `body` into `sb` directly at each line's exact indentation depth.
# local
# !unique: sb: !strbuf
def xal_as_emit_steps_sb(items: list[tuple[str, bool]], depth: int, body: str, sb: Strbuf) -> str:
    if (items is None):
        if al_num_eq(al_len(body), 0):
            return strbuf_to_str(sb)
        else:
            return strbuf_to_str(xal_as_push_indented(sb, body, al_wrap((depth * 2))))
    else:
        it = head(items)
        sb1: Strbuf = xal_as_push_indented(sb, head(it), al_wrap((depth * 2)))  # !unique
        nd = (al_wrap((depth + 1)) if al_truthy(tail(it)) else depth)
        return xal_as_emit_steps_sb(tail(items), nd, body, sb1)

# Wraps accumulated expression steps (stored innermost-first in `steps`) around continuation `body`.
def xal_as_wrap_steps(steps: list[list[Any]], body: str) -> str:
    if (steps is None):
        return body
    else:
        used = xal_as_collect_idents_loop(body, al_len(body), 0, None, {})
        items = xal_as_resolve_steps(steps, used, None)
        if (items is None):
            return body
        else:
            return xal_as_emit_steps_sb(items, 0, body, strbuf_new(al_wrap((al_len(body) + 256))))

# Returns true when an expression has zero traps, zero MutState reads/writes, and zero calls (pure Lean term).
def xal_as_expr_pure_p(x: Any) -> bool:
    if (numberp(x) or symbolp(x)):
        return True
    elif (not (pairp(x) and al_truthy(xal_proper_list_p(x)) and symbolp(head(x)))):
        return None
    else:
        op = head(x)
        if (al_eq(op, sym("len")) or al_eq(op, sym("sizeof")) or al_eq(op, sym("offsetof"))):
            return True
        elif (al_eq(op, sym("+")) or
            al_eq(op, sym("-")) or
            al_eq(op, sym("*")) or
            al_eq(op, sym("umulh")) or
            al_eq(op, sym("mulh")) or
            al_eq(op, sym("bit-and")) or
            al_eq(op, sym("bit-or")) or
            al_eq(op, sym("bit-xor")) or
            al_eq(op, sym("shl")) or
            al_eq(op, sym("shr")) or
            al_eq(op, sym("sar")) or
            al_eq(op, sym("=")) or
            al_eq(op, sym("!=")) or
            al_eq(op, sym("<")) or
            al_eq(op, sym("<=")) or
            al_eq(op, sym(">")) or
            al_eq(op, sym(">=")) or
            al_eq(op, sym("u<")) or
            al_eq(op, sym("u<=")) or
            al_eq(op, sym("u>")) or
            al_eq(op, sym("u>=")) or
            al_eq(op, sym("ctz")) or
            al_eq(op, sym("clz")) or
            al_eq(op, sym("popcnt")) or
            al_eq(op, sym("popcnt-swar")) or
            al_eq(op, sym("bswap64")) or
            al_eq(op, sym("neg")) or
            al_eq(op, sym("bit-not")) or
            al_eq(op, sym("and")) or
            al_eq(op, sym("or")) or
            al_eq(op, sym("not")) or
            al_eq(op, sym("if"))):
            return xal_list_all_p(xal_as_expr_pure_p, tail(x))
        else:
            return None

# Resolves the current Lean variable name for slice parameter `snm` (live snapshot if mutable, else ro param).
def xal_as_slice_cur_var(snm: str, ectx: list[Any], est: list[Any]) -> str:
    live = al_at(est, 4)
    if (snm in live):
        return live.get(snm)
    else:
        return (al_at(ectx, 8)).get(snm)

# Emits a signed 64-bit integer literal (fixnum or BigInt in -2^63..2^63-1) as `sWord <n>`.
def xal_as_emit_lit(n: Any) -> str:
    if (n < 0):
        return ("(sWord (" + str(n) + "))")
    else:
        return ("(sWord " + str(n) + ")")

# Emits a binary ALU, shift, or comparison expression over already-emitted Lean operand strings `a` and `b`.
# local
def xal_as_fmt_binop(op: str, a: str, b: str) -> str:
    if al_eq(op, sym("+")):
        return ("(" + a + " + " + b + ")")
    elif al_eq(op, sym("-")):
        return ("(" + a + " - " + b + ")")
    elif al_eq(op, sym("*")):
        return ("(" + a + " * " + b + ")")
    elif al_eq(op, sym("umulh")):
        return ("(sUmulh " + a + " " + b + ")")
    elif al_eq(op, sym("mulh")):
        return ("(sMulh " + a + " " + b + ")")
    elif al_eq(op, sym("bit-and")):
        return ("(" + a + " &&& " + b + ")")
    elif al_eq(op, sym("bit-or")):
        return ("(" + a + " ||| " + b + ")")
    elif al_eq(op, sym("bit-xor")):
        return ("(" + a + " ^^^ " + b + ")")
    elif al_eq(op, sym("shl")):
        return ("(sShl " + a + " " + b + ")")
    elif al_eq(op, sym("shr")):
        return ("(sShr " + a + " " + b + ")")
    elif al_eq(op, sym("sar")):
        return ("(sSar " + a + " " + b + ")")
    elif al_eq(op, sym("=")):
        return ("(" + a + " == " + b + ")")
    elif al_eq(op, sym("!=")):
        return ("(" + a + " != " + b + ")")
    elif al_eq(op, sym("<")):
        return ("(BitVec.slt " + a + " " + b + ")")
    elif al_eq(op, sym("<=")):
        return ("(BitVec.sle " + a + " " + b + ")")
    elif al_eq(op, sym(">")):
        return ("(BitVec.slt " + b + " " + a + ")")
    elif al_eq(op, sym(">=")):
        return ("(BitVec.sle " + b + " " + a + ")")
    elif al_eq(op, sym("u<")):
        return ("(BitVec.ult " + a + " " + b + ")")
    elif al_eq(op, sym("u<=")):
        return ("(BitVec.ule " + a + " " + b + ")")
    elif al_eq(op, sym("u>")):
        return ("(BitVec.ult " + b + " " + a + ")")
    elif al_eq(op, sym("u>=")):
        return ("(BitVec.ule " + b + " " + a + ")")
    else:
        return ("(" + a + " + " + b + ")")

# Emits a unary ALU expression over already-emitted Lean operand string `a`.
# local
def xal_as_fmt_unop(op: str, a: str) -> str:
    if al_eq(op, sym("ctz")):
        return ("(sCtz " + a + ")")
    elif al_eq(op, sym("clz")):
        return ("(sClz " + a + ")")
    elif al_eq(op, sym("popcnt")):
        return ("(sPopcnt " + a + ")")
    elif al_eq(op, sym("popcnt-swar")):
        return ("(sPopcntSwar " + a + ")")
    elif al_eq(op, sym("bswap64")):
        return ("(sBswap64 " + a + ")")
    elif al_eq(op, sym("neg")):
        return ("(-" + a + ")")
    elif al_eq(op, sym("bit-not")):
        return ("(~~~" + a + ")")
    else:
        return a

# Emits a pure short-circuit `and` / `or` list directly as Lean `&&` / `||`.
# local
def xal_as_emit_pure_logic(op: str, xs: list[Any], ectx: list[Any], est: list[Any]) -> str:
    sep = (" && " if al_eq(op, sym("and")) else " || ")
    parts = xal_as_emit_pure_list(xs, ectx, est, None)
    if (tail(parts) is None):
        return head(parts)
    else:
        return ("(" + xal_join(parts, sep) + ")")

# Emits a list of guaranteed-pure expressions into Lean strings.
# local
def xal_as_emit_pure_list(xs: list[Any], ectx: list[Any], est: list[Any], acc: list[str]) -> list[str]:
    if (xs is None):
        return reverse(acc)
    else:
        r = xal_as_emit_expr(head(xs), ectx, est, None)
        return xal_as_emit_pure_list(tail(xs), ectx, est, cons(al_at(r, 0), acc))

# Emits an effectful or trapping `and`/`or` chain as an `SRes Bool MutState` expression preserving LHS mutations.
# local
def xal_as_emit_logic_sres(op: str, xs: list[Any], ectx: list[Any], est: list[Any]) -> tuple[str, list[Any]]:
    r = xal_as_emit_expr(head(xs), ectx, est, None)
    v = al_at(r, 0)
    e1 = al_at(r, 1)
    st1 = al_at(r, 2)
    ms1 = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
    if (tail(xs) is None):
        return cons(xal_as_wrap_steps(st1, ("SRes.ok " + v + " " + ms1)), e1)
    else:
        rest_r = xal_as_emit_logic_sres(op, tail(xs), ectx, e1)
        rest_s = head(rest_r)
        e2 = tail(rest_r)
        branch = (
            ("if !(" + v + ") then\n  SRes.ok false " + ms1 + "\nelse\n" + xal_as_indent(rest_s, "  "))
            if al_eq(op, sym("and"))
            else ("if " + v + " then\n  SRes.ok true " + ms1 + "\nelse\n" + xal_as_indent(rest_s, "  "))
        )
        return cons(xal_as_wrap_steps(st1, branch), e2)

# Emits an effectful or trapping expression-position `(if c a b)` as `SRes Word MutState`.
# local
def xal_as_emit_if_expr_sres(c: Any, a: Any, b: Any, ectx: list[Any], est: list[Any]) -> tuple[str, list[Any]]:
    rc = xal_as_emit_expr(c, ectx, est, None)
    cv = al_at(rc, 0)
    e1 = al_at(rc, 1)
    stc = al_at(rc, 2)
    ra = xal_as_emit_expr(a, ectx, e1, None)
    ea = al_at(ra, 1)
    sa = xal_as_wrap_steps(al_at(ra, 2), ("SRes.ok " + al_at(ra, 0) + " " + xal_as_pack_ms(al_at(ectx, 5), al_at(ea, 4))))
    e1b = [al_at(ea, 0), al_at(ea, 1), al_at(e1, 2), al_at(e1, 3), al_at(e1, 4), al_at(ea, 5), al_at(ea, 6)]
    rb = xal_as_emit_expr(b, ectx, e1b, None)
    eb = al_at(rb, 1)
    sb = xal_as_wrap_steps(al_at(rb, 2), ("SRes.ok " + al_at(rb, 0) + " " + xal_as_pack_ms(al_at(ectx, 5), al_at(eb, 4))))
    body = ("if " + cv + " then\n" + xal_as_indent(sa, "  ") + "\nelse\n" + xal_as_indent(sb, "  "))
    return cons(xal_as_wrap_steps(stc, body), eb)

# Emits a `call-leaf` argument list left-to-right, evaluating scalar args and resolving live slice snapshots.
# local
def xal_as_emit_call_args(args: list[Any], cparams: list[list[Any]], ectx: list[Any], est: list[Any], steps: list[list[Any]], a_strs: list[str], sl_map: dict[str, str]) -> list[Any]:
    if (args is None):
        return [reverse(a_strs), sl_map, est, steps]
    else:
        a = head(args)
        cp = head(cparams)
        pnm = al_at(cp, 0)
        pk = al_at(cp, 1)
        if al_eq(pk, sym("i64")):
            r = xal_as_emit_expr(a, ectx, est, steps)
            return xal_as_emit_call_args(tail(args), tail(cparams), ectx, al_at(r, 1), al_at(r, 2), cons(al_at(r, 0), a_strs), sl_map)
        else:
            snm = symbol_to_string(a)
            svar = xal_as_slice_cur_var(snm, ectx, est)
            return xal_as_emit_call_args(tail(args), tail(cparams), ectx, est, steps, cons(svar, a_strs), map_put(sl_map, pnm, snm))

# Maps callee MutState slots to caller slot keys `(caller-key . 'slice|'io)` for exact 3-way writeback.
# local
def xal_as_map_callee_slots(cms: list[tuple[str, str]], sl_map: dict[str, str], acc: list[tuple[str, str]]) -> list[tuple[str, str]]:
    if (cms is None):
        return reverse(acc)
    else:
        sl = head(cms)
        k = head(sl)
        kind = tail(sl)
        ck = ("io" if al_eq(kind, sym("io")) else sl_map.get(k))
        return xal_as_map_callee_slots(tail(cms), sl_map, cons(cons(ck, kind), acc))

# Emits `(call-leaf callee arg...)` with exact `mut->ro` snapshot passing and 3-way `ok`/`trap`/`outOfFuel` writeback.
# local
def xal_as_emit_call_leaf(x: list[Any], ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> list[Any]:
    cnm = symbol_to_string(nth(1, x))
    cal = (al_at(ectx, 2)).get(cnm)
    cparams = al_at(cal, 1)
    cio = al_at(cal, 4)
    cms = al_at(cal, 6)
    ar = xal_as_emit_call_args(tail(tail(x)), cparams, ectx, est, steps, None, {})
    a_strs = al_at(ar, 0)
    sl_map = al_at(ar, 1)
    e1 = al_at(ar, 2)
    st1 = al_at(ar, 3)
    live_before = al_at(e1, 4)
    full_args = (xal_append_fast(a_strs, ["oracle", live_before.get("io")]) if al_truthy(cio) else a_strs)
    cal_ref = (al_at(ectx, 9) + "." + xal_as_fn_ident(cnm))
    call_expr = (cal_ref if (full_args is None) else (cal_ref + " " + xal_join(full_args, " ")))
    mapped = xal_as_map_callee_slots(cms, sl_map, None)
    rv = xal_as_fresh_var("rv", e1)
    tr = xal_as_fresh_slots(mapped, live_before, tail(rv), None)
    of = xal_as_fresh_slots(mapped, live_before, al_at(tr, 2), None)
    ok = xal_as_fresh_slots(mapped, live_before, al_at(of, 2), None)
    tpat = ("_" if (al_at(tr, 0) is None) else xal_as_tuple_val(al_at(tr, 0)))
    tms = xal_as_pack_ms(al_at(ectx, 5), al_at(tr, 1))
    opat = ("_" if (al_at(of, 0) is None) else xal_as_tuple_val(al_at(of, 0)))
    oms = xal_as_pack_ms(al_at(ectx, 5), al_at(of, 1))
    e2 = xal_as_replace_live(al_at(ok, 2), al_at(ok, 1))
    step = [sym("sres-call"), call_expr, head(rv), tpat, tms, opat, oms, al_at(ok, 0)]
    return [head(rv), e2, cons(step, st1)]

# Emits a single-value ISA expression (`a64-mrs`, `x64-in8/16/32`, `x64-rdmsr`, `x64-rdtsc`) stepping `IoEnv`.
# local
def xal_as_emit_isa_expr(x: list[Any], op: str, ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> list[Any]:
    r_op = ((
        lambda si:
            (lambda sr: [("(IoOp.a64Mrs \"" + sr + "\")"), est, steps])(("" if (si is None) else head(si)))
    )(xal_as_sysreg_info(symbol_to_string(nth(1, x)))) if al_eq(op, sym("a64-mrs")) else (["IoOp.x64Rdtsc", est, steps] if al_eq(op, sym("x64-rdtsc")) else (
        lambda ra:
            (
                lambda av:
                    (
                        lambda ops:
                            [ops, al_at(ra, 1), al_at(ra, 2)]
                    )((("(IoOp.x64In 1 " + av + ")") if al_eq(op, sym("x64-in8")) else (("(IoOp.x64In 2 " + av + ")") if al_eq(op, sym("x64-in16")) else (("(IoOp.x64In 4 " + av + ")") if al_eq(op, sym("x64-in32")) else ("(IoOp.x64Rdmsr " + av + ")")))))
            )(al_at(ra, 0))
    )(xal_as_emit_expr(nth(1, x), ectx, est, steps))))
    e1 = al_at(r_op, 1)
    st1 = al_at(r_op, 2)
    io_cur = (al_at(e1, 4)).get("io")
    rv = xal_as_fresh_var("isa", e1)
    nio = xal_as_fresh_var("io", tail(rv))
    e2 = xal_as_set_live(tail(nio), "io", head(nio))
    rhs = ("sIsaWord oracle " + al_at(r_op, 0) + " " + io_cur)
    step = [sym("let-tuple"), [head(rv), head(nio)], rhs]
    return [head(rv), e2, cons(step, st1)]

# Emits RAM/struct/MMIO/atomic load or RMW expressions, threading MutState left-to-right.
# local
def xal_as_emit_mem_expr(x: list[Any], op: str, ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> list[Any]:
    if al_eq(op, sym("len")):
        return [(xal_as_slice_cur_var(symbol_to_string(nth(1, x)), ectx, est) + ".len"), est, steps]
    elif (al_eq(op, sym("at")) or
        al_eq(op, sym("at-unchecked")) or
        al_eq(op, sym("load-u16")) or
        al_eq(op, sym("load-u32")) or
        al_eq(op, sym("load-u64"))):
        w = (1 if (al_eq(op, sym("at")) or al_eq(op, sym("at-unchecked"))) else (2 if al_eq(op, sym("load-u16")) else (4 if al_eq(op, sym("load-u32")) else 8)))
        snm = symbol_to_string(nth(1, x))
        ri = xal_as_emit_expr(nth(2, x), ectx, est, steps)
        e1 = al_at(ri, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        rv = xal_as_fresh_var("ld", e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        step = [sym("opt-val"), head(rv), ("Slice.load " + str(w) + " " + svar + " " + al_at(ri, 0)), ms]
        return [head(rv), tail(rv), cons(step, al_at(ri, 2))]
    elif al_eq(op, sym("field-get")):
        srec = (al_at(ectx, 1)).get(symbol_to_string(nth(1, x)))
        frec = (al_at(srec, 5)).get(symbol_to_string(nth(2, x)))
        snm = symbol_to_string(nth(3, x))
        ri = xal_as_emit_expr(nth(4, x), ectx, est, steps)
        e1 = al_at(ri, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        rv = xal_as_fresh_var("fld", e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        expr = ("Slice.fieldLoad " + str(al_at(frec, 1)) + " " + str(al_at(frec, 2)) + " " + svar + " " + al_at(ri, 0))
        step = [sym("opt-val"), head(rv), expr, ms]
        return [head(rv), tail(rv), cons(step, al_at(ri, 2))]
    elif (al_eq(op, sym("mmio-load-u8")) or
        al_eq(op, sym("mmio-load-u16")) or
        al_eq(op, sym("mmio-load-u32")) or
        al_eq(op, sym("mmio-load-u64"))):
        w = (1 if al_eq(op, sym("mmio-load-u8")) else (2 if al_eq(op, sym("mmio-load-u16")) else (4 if al_eq(op, sym("mmio-load-u32")) else 8)))
        snm = symbol_to_string(nth(1, x))
        ri = xal_as_emit_expr(nth(2, x), ectx, est, steps)
        e1 = al_at(ri, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        rv = xal_as_fresh_var("mv", e1)
        if al_equal(al_at(ectx, 3), "trace"):
            nio = xal_as_fresh_var("io", tail(rv))
            io_cur = (al_at(e1, 4)).get("io")
            expr = ("Slice.mmioLoad " + str(w) + " oracle " + svar + " " + al_at(ri, 0) + " " + io_cur)
            e2 = xal_as_set_live(tail(nio), "io", head(nio))
            step = [sym("opt-pair"), head(rv), head(nio), expr, ms]
            return [head(rv), e2, cons(step, al_at(ri, 2))]
        else:
            step = [sym("opt-val"), head(rv), ("Slice.mmioLoadRam " + str(w) + " " + svar + " " + al_at(ri, 0)), ms]
            return [head(rv), tail(rv), cons(step, al_at(ri, 2))]
    elif al_eq(op, sym("atomic-load-acq-u64")):
        snm = symbol_to_string(nth(1, x))
        ri = xal_as_emit_expr(nth(2, x), ectx, est, steps)
        e1 = al_at(ri, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        rv = xal_as_fresh_var("al", e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        step = [sym("opt-val"), head(rv), ("Slice.atomicLoadAcq " + svar + " " + al_at(ri, 0)), ms]
        return [head(rv), tail(rv), cons(step, al_at(ri, 2))]
    elif al_eq(op, sym("atomic-xadd-u64!")):
        snm = symbol_to_string(nth(1, x))
        ri = xal_as_emit_expr(nth(2, x), ectx, est, steps)
        rd = xal_as_emit_expr(nth(3, x), ectx, al_at(ri, 1), al_at(ri, 2))
        e1 = al_at(rd, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        rv = xal_as_fresh_var("ax", e1)
        ns = xal_as_fresh_var(xal_as_var_base(snm), tail(rv))
        e2 = xal_as_set_live(tail(ns), snm, head(ns))
        step = [
            sym("opt-pair"),
            head(rv),
            head(ns),
            ("Slice.atomicXadd " + svar + " " + al_at(ri, 0) + " " + al_at(rd, 0)),
            ms
        ]
        return [head(rv), e2, cons(step, al_at(rd, 2))]
    else:
        snm = symbol_to_string(nth(1, x))
        ri = xal_as_emit_expr(nth(2, x), ectx, est, steps)
        re = xal_as_emit_expr(nth(3, x), ectx, al_at(ri, 1), al_at(ri, 2))
        rd = xal_as_emit_expr(nth(4, x), ectx, al_at(re, 1), al_at(re, 2))
        e1 = al_at(rd, 1)
        svar = xal_as_slice_cur_var(snm, ectx, e1)
        ms = xal_as_pack_ms(al_at(ectx, 5), al_at(e1, 4))
        rv = xal_as_fresh_var("ac", e1)
        ns = xal_as_fresh_var(xal_as_var_base(snm), tail(rv))
        e2 = xal_as_set_live(tail(ns), snm, head(ns))
        expr = ("Slice.atomicCas " + svar + " " + al_at(ri, 0) + " " + al_at(re, 0) + " " + al_at(rd, 0))
        step = [sym("opt-pair"), head(rv), head(ns), expr, ms]
        return [head(rv), e2, cons(step, al_at(rd, 2))]

# Emits any Typed Alien-S expression left-to-right, returning `(vec val-str est' steps-rev)`.
def xal_as_emit_expr(x: Any, ectx: list[Any], est: list[Any], steps: list[list[Any]]) -> list[Any]:
    if numberp(x):
        return [xal_as_emit_lit(x), est, steps]
    elif symbolp(x):
        lid = (al_at(est, 2)).get(symbol_to_string(x))
        return [(al_at(est, 3)).get(lid), est, steps]
    else:
        op = head(x)
        if (al_eq(op, sym("and")) or al_eq(op, sym("or"))):
            if al_truthy(xal_as_expr_pure_p(x)):
                return [xal_as_emit_pure_logic(op, tail(x), ectx, est), est, steps]
            else:
                sr = xal_as_emit_logic_sres(op, tail(x), ectx, est)
                rv = xal_as_fresh_var("b", tail(sr))
                fs = xal_as_fresh_slots(al_at(ectx, 5), al_at(tail(rv), 4), tail(rv), None)
                e2 = xal_as_replace_live(al_at(fs, 2), al_at(fs, 1))
                step = [sym("sres-sub"), head(rv), al_at(fs, 0), ("(" + head(sr) + ")")]
                return [head(rv), e2, cons(step, steps)]
        elif al_eq(op, sym("not")):
            r = xal_as_emit_expr(nth(1, x), ectx, est, steps)
            return [("(!(" + al_at(r, 0) + "))"), al_at(r, 1), al_at(r, 2)]
        elif al_eq(op, sym("if")):
            if al_truthy(xal_as_expr_pure_p(x)):
                rc = xal_as_emit_expr(nth(1, x), ectx, est, None)
                ra = xal_as_emit_expr(nth(2, x), ectx, est, None)
                rb = xal_as_emit_expr(nth(3, x), ectx, est, None)
                return [("(if " + al_at(rc, 0) + " then " + al_at(ra, 0) + " else " + al_at(rb, 0) + ")"), est, steps]
            else:
                sr = xal_as_emit_if_expr_sres(nth(1, x), nth(2, x), nth(3, x), ectx, est)
                rv = xal_as_fresh_var("iv", tail(sr))
                fs = xal_as_fresh_slots(al_at(ectx, 5), al_at(tail(rv), 4), tail(rv), None)
                e2 = xal_as_replace_live(al_at(fs, 2), al_at(fs, 1))
                step = [sym("sres-sub"), head(rv), al_at(fs, 0), ("(" + head(sr) + ")")]
                return [head(rv), e2, cons(step, steps)]
        elif (al_eq(op, sym("+")) or
            al_eq(op, sym("-")) or
            al_eq(op, sym("*")) or
            al_eq(op, sym("umulh")) or
            al_eq(op, sym("mulh")) or
            al_eq(op, sym("bit-and")) or
            al_eq(op, sym("bit-or")) or
            al_eq(op, sym("bit-xor")) or
            al_eq(op, sym("shl")) or
            al_eq(op, sym("shr")) or
            al_eq(op, sym("sar")) or
            al_eq(op, sym("=")) or
            al_eq(op, sym("!=")) or
            al_eq(op, sym("<")) or
            al_eq(op, sym("<=")) or
            al_eq(op, sym(">")) or
            al_eq(op, sym(">=")) or
            al_eq(op, sym("u<")) or
            al_eq(op, sym("u<=")) or
            al_eq(op, sym("u>")) or
            al_eq(op, sym("u>="))):
            r1 = xal_as_emit_expr(nth(1, x), ectx, est, steps)
            r2 = xal_as_emit_expr(nth(2, x), ectx, al_at(r1, 1), al_at(r1, 2))
            return [xal_as_fmt_binop(op, al_at(r1, 0), al_at(r2, 0)), al_at(r2, 1), al_at(r2, 2)]
        elif (al_eq(op, sym("ctz")) or
            al_eq(op, sym("clz")) or
            al_eq(op, sym("popcnt")) or
            al_eq(op, sym("popcnt-swar")) or
            al_eq(op, sym("bswap64")) or
            al_eq(op, sym("neg")) or
            al_eq(op, sym("bit-not"))):
            r1 = xal_as_emit_expr(nth(1, x), ectx, est, steps)
            return [xal_as_fmt_unop(op, al_at(r1, 0)), al_at(r1, 1), al_at(r1, 2)]
        elif al_eq(op, sym("sizeof")):
            return [xal_as_emit_lit(al_at((al_at(ectx, 1)).get(symbol_to_string(nth(1, x))), 1)), est, steps]
        elif al_eq(op, sym("offsetof")):
            srec = (al_at(ectx, 1)).get(symbol_to_string(nth(1, x)))
            frec = (al_at(srec, 5)).get(symbol_to_string(nth(2, x)))
            return [xal_as_emit_lit(al_at(frec, 1)), est, steps]
        elif al_eq(op, sym("call-leaf")):
            return xal_as_emit_call_leaf(x, ectx, est, steps)
        elif (not (xal_as_isa_info(op) is None)):
            return xal_as_emit_isa_expr(x, op, ectx, est, steps)
        else:
            return xal_as_emit_mem_expr(x, op, ectx, est, steps)

