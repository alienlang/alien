# [Alien pure view (python) | 13 fns, 0 structs | 1 effectful]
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

# Recognize effect tokens without folding a unique type annotation into an effect argument.
# local
def xaf_t18b_effect_token_p(nd: list[Any]) -> bool:
    name = xaf_sym_low(nd)
    return (
        (
            (
                (
                    lambda base:
                        (
                            al_bool((not al_truthy(member(
                                base,
                                ["vec", "map", "record", "strbuf", "i64-vec", "f64-vec", "f32-vec", "i32-vec", "u8-vec", "unique"]
                            )))) and
                            al_bool((bytes_find_byte(name, 0, 47) < 0))
                        )
                )(al_sub(name, 1, al_len(name)))
                if al_num_eq(al_at(name, 0), 33)
                else None
            )
            if (al_len(name) > 1)
            else None
        )
        if (not (name is None))
        else None
    )

# Detect a direct effect argument or parameter, including a grouped effect list.
# local
def xaf_t18b_effect_arg_p(nd: list[Any]) -> bool:
    return al_or(
        xaf_t18b_effect_token_p(nd),
        lambda: (
            (
                xaf_all_p(al_at(nd, 1), (lambda it: xaf_t18b_effect_token_p(xaf_item_node(it))))
                if pairp(al_at(nd, 1))
                else None
            )
            if al_eq(al_at(nd, 0), sym("list"))
            else None
        )
    )

# Recognize the effect-parameter spelling, distinct from a concrete impl's !cap argument.
# local
def xaf_t18b_effect_param_p(nd: list[Any]) -> bool:
    return (
        al_bool((not al_truthy(xaf_cap_sym_p(xaf_sym_low(nd)))))
        if al_truthy(xaf_t18b_effect_token_p(nd))
        else None
    )

# Identify the new impl prefix independently of the effect arguments in its target.
def xaf_t18b_impl_prefix_p(nd: list[Any]) -> bool:
    return (
        (
            (
                lambda pre, where_it, constraints:
                    (
                        (
                            (
                                True
                                if ((not (where_it is None)) and pairp(constraints))
                                else xaf_any_p(pre, (lambda it: xaf_t18b_effect_param_p(xaf_item_node(it))))
                            )
                            if al_truthy(xaf_all_p(pre, xaf_impl_cons_elem_p))
                            else None
                        )
                        if pairp(pre)
                        else None
                    )
            )(*(xaf_t15_split_where(al_at(nd, 1), None)))
            if pairp(al_at(nd, 1))
            else None
        )
        if al_eq(al_at(nd, 0), sym("list"))
        else None
    )

# Render one header item inline only when doing so preserves every comment and quoted atom.
# local
def xaf_t18b_header_item(src: str, it: list[Any], col: int):
    if ((not (xaf_item_triv(it) is None)) or (al_len(xaf_item_eol(it)) > 0)):
        return None
    else:
        return xaf_t18b_header_node(src, xaf_item_node(it), col)

# Reflow whitespace in a comment-free header, with no line-break budget for effect argument lists.
# local
def xaf_t18b_header_list(src: str, items: list[list[Any]], col: int, acc: list[str]):
    if (items is None):
        return string_join(reverse(acc), " ")
    else:
        part = xaf_t18b_header_item(src, head(items), col)
        if (part is None):
            return None
        else:
            return xaf_t18b_header_list(src, tail(items), al_wrap((col + al_wrap((al_len(part) + 1)))), cons(part, acc))

# Preserve ordinary atom spelling; fall back to the existing emitter for comment-bearing or complex headers.
# local
def xaf_t18b_header_node(src: str, nd: list[Any], col: int):
    if al_eq(al_at(nd, 0), sym("list")):
        if (not (al_at(nd, 2) is None)):
            return None
        else:
            inside = xaf_t18b_header_list(src, al_at(nd, 1), al_wrap((col + 1)), None)
            if (inside is None):
                return None
            else:
                return ("(" + inside + ")")
    else:
        out = xaf_emit_node(src, nd, col)
        if al_truthy(xaf_has_nl(out)):
            return None
        else:
            return out

# Find a direct effect argument or one within a supertrait / :where application.
# local
def xaf_t18b_header_effect_p(nd: list[Any]) -> bool:
    return al_or(
        xaf_t18b_effect_arg_p(nd),
        lambda: (
            xaf_any_p(al_at(nd, 1), (lambda it: xaf_t18b_header_effect_p(xaf_item_node(it))))
            if al_eq(al_at(nd, 0), sym("list"))
            else None
        )
    )

# Flatten an effectful generic header only when width and trivia permit its normal inline layout.
def xaf_t18b_flat_effect_header(src: str, nd: list[Any], col: int):
    if al_truthy(xaf_t18b_header_effect_p(nd)):
        return xaf_t18b_header_node(src, nd, col)
    else:
        return None

# Hand the ordinary emitter the same item whenever comments, not width, need to break the line.
def xaf_t18b_emit_trait_hdr_item(src: str, it: list[Any], col: int) -> str:
    nd = xaf_item_node(it)
    flat = (xaf_t18b_header_item(src, it, col) if al_truthy(xaf_t18b_header_effect_p(nd)) else None)
    if (flat is None):
        return xaf_emit_item_body(src, it, col)
    else:
        return flat

# Force a declaration rebuild only where a comment-free effect header is not already canonical.
def xaf_t18b_trait_hdr_change_p(hdr: list[list[Any]], bound) -> bool:
    src = al_map_get_or(bound, "__xaf_src__", "")
    return (
        xaf_any_p(
            hdr,
            (lambda it: (
                lambda nd:
                    (
                        lambda start:
                            (
                                lambda stop:
                                    (
                                        lambda flat:
                                            (al_bool((not (flat is None))) and al_bool((not al_equal(flat, al_sub(src, start, stop)))))
                                    )((
                                            xaf_t18b_header_item(src, it, xaf_node_col(nd))
                                            if ((start >= 0) and al_truthy(xaf_t18b_header_effect_p(nd)))
                                            else None
                                        ))
                            )(xaf_node_end(nd))
                    )(xaf_node_start(nd))
            )(xaf_item_node(it)))
        )
        if (al_len(src) > 0)
        else None
    )

# Rebuild only the receiver expression of a pack, leaving the effect-bearing trait spec as type syntax.
def xaf_t18b_xform_pack(nd, items, bound, flags):
    if (not al_num_eq(xaf_list_len(items), 3)):
        return (None, nd)
    else:
        receiver = nth(2, items)
        changed, value = xaf_xform_node(xaf_item_node(receiver), bound, flags)
        return xaf_ret_list_if(
            changed,
            [head(items), head(tail(items)), xaf_item_with_node(receiver, value)],
            al_at(nd, 2),
            nd
        )

# Exercise reflow and idempotence for explicit, grouped and constraint-determined effects.
# !caps: (!io !fs !exec)
def xaf_run_wave_t18b_self_tests():
    flags = [True, True, True, True, None, None]
    return xaf_all_pass(
        xaf_st_case(
            "t18b-effect-impl-header-reflow",
            ("(impl (s !e :where (Store s !e)) (Store (Cached s)\n" + "  !e)\n" + "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
            ("(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n" + "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
            flags
        ),
        xaf_st_unchanged(
            "t18b-headers-and-pack",
            ("(trait (Store s !e)\n" + "  (store-get ((x s)) -> str !e))\n" + "(impl (Store Db (!io !fs))\n" + "  (def store-get ((x Db)) -> str (!io !fs) (Db-label x)))\n" + "(def (get-store s !e :where (Store s !e)) ((x s)) -> str !e\n" + "  (store-get x))\n" + "(def wrap ((x Db)) -> (dyn (Store (!io !fs)))\n" + "  (pack-dyn (Store (!io !fs)) x))\n"),
            flags
        ),
        xaf_st_case(
            "t18b-where-effect-arguments-stay-with-constraint",
            ("(def (load s :where (Store s\n" + "  (!io !fs))) ((x s)) -> str\n" + "  (store-get x))\n"),
            ("(def (load s :where (Store s (!io !fs))) ((x s)) -> str\n" + "  (store-get x))\n"),
            flags
        )
    )

