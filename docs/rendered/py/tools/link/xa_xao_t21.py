# [Alien pure view (python) | 55 fns, 0 structs | 2 effectful]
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

# Recognizes parameterized `vec` heads (bare, `!` unique, `&` borrowed) whose 3-element form carries a length slot.
def xal_t21_vec_head_p(hs: str) -> bool:
    return (al_equal(hs, "vec") or (al_equal(hs, "!vec") or al_equal(hs, "&vec")))

# Recognizes the five packed length-indexed vector heads in bare, `!` unique, and `&` borrowed spellings.
def xal_t21_lenvec_head_p(hs: str) -> bool:
    return (
        al_equal(hs, "f64-vec") or
        (
            al_equal(hs, "i64-vec") or
            (
                al_equal(hs, "f32-vec") or
                (
                    al_equal(hs, "i32-vec") or
                    (
                        al_equal(hs, "u8-vec") or
                        (
                            al_equal(hs, "!f64-vec") or
                            (
                                al_equal(hs, "!i64-vec") or
                                (
                                    al_equal(hs, "!f32-vec") or
                                    (
                                        al_equal(hs, "!i32-vec") or
                                        (
                                            al_equal(hs, "!u8-vec") or
                                            (
                                                al_equal(hs, "&f64-vec") or
                                                (
                                                    al_equal(hs, "&i64-vec") or
                                                    (al_equal(hs, "&f32-vec") or (al_equal(hs, "&i32-vec") or al_equal(hs, "&u8-vec")))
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

# True for an exact integer literal (non-float number).
def xal_t21_int_lit_p(x) -> bool:
    return (numberp(x) and al_bool((not f64p(x))))

# Checks signed integer bounds `[-lim, lim]` without overflowing on arbitrary input.
def xal_t21_in_bound_p(x, lim: int) -> bool:
    return (
        (al_bool((x >= (0 - lim))) and al_bool((x <= lim)))
        if al_truthy(xal_t21_int_lit_p(x))
        else None
    )

# Builtin and numeric type names excluded from symbolic length parameter names (mirrors `xa-prim-type-name-p`).
def xal_t21_prim_type_p(s: str) -> bool:
    return xal_t15_member_p(
        s,
        [
            "any",
            "t",
            "nil",
            "_",
            "i64",
            "int",
            "fixnum",
            "f64",
            "float",
            "bool",
            "boolean",
            "str",
            "string",
            "sym",
            "symbol",
            "slice",
            "strbuf",
            "f64-vec",
            "i64-vec",
            "f32-vec",
            "i32-vec",
            "u8-vec",
            "vec",
            "vector",
            "pvec",
            "map",
            "pid",
            "pair",
            "list",
            "fn",
            "function",
            "values",
            "struct",
            "data",
            "type",
            "module",
            "import",
            "?",
            "tuple",
            "future",
            "or",
            "record",
            "dyn",
            "num",
            "number"
        ]
    )

# Lowercased name of a valid symbolic length parameter, or nil (mirrors `xa-vecn-len-sym-name`).
def xal_t21_len_sym_name(x) -> str | None:
    if (not symbolp(x)):
        return None
    else:
        s = string_downcase(str(x))
        if al_num_eq(al_len(s), 0):
            return None
        elif al_num_eq(al_at(s, 0), 33):
            return None
        elif al_truthy(xal_t21_prim_type_p(s)):
            return None
        else:
            return s

# Inserts `(v . c)` into sorted canonical term list `ts`, merging equal keys and enforcing the 2^30 work bound.
def xal_t21_insert(v: str, c, ts, acc):
    if al_equal(c, 0):
        return cons(True, append(reverse(acc), ts))
    elif (ts is None):
        return cons(True, reverse(cons(cons(v, c), acc)))
    else:
        e = head(ts)
        if al_truthy(xal_t18_str_lt_p(v, head(e))):
            return cons(True, append(reverse(cons(cons(v, c), acc)), ts))
        elif al_truthy(xal_t18_str_lt_p(head(e), v)):
            return xal_t21_insert(v, c, tail(ts), cons(e, acc))
        else:
            n = (c + tail(e))
            if (not al_truthy(xal_t21_in_bound_p(n, 1073741824))):
                return None
            elif al_equal(n, 0):
                return cons(True, append(reverse(acc), tail(ts)))
            else:
                return cons(True, append(reverse(cons(cons(v, n), acc)), tail(ts)))

# Folds a list of `(var . coeff)` terms into canonical sorted list `ts`, returning `(cons t ts)` or nil on overflow.
def xal_t21_insert_all(xs, ts):
    if (xs is None):
        return cons(True, ts)
    else:
        e = head(xs)
        r = (
            xal_t21_insert(head(e), tail(e), ts, None)
            if al_truthy(xal_t21_in_bound_p(tail(e), 1073741824))
            else None
        )
        if (r is None):
            return None
        else:
            return xal_t21_insert_all(tail(xs), tail(r))

# Scales a canonical term list by exact integer `k` within the 2^30 work bound.
def xal_t21_scale_terms(ts, k, acc):
    if (ts is None):
        return cons(True, reverse(acc))
    else:
        n = (k * tail(head(ts)))
        if al_truthy(xal_t21_in_bound_p(n, 1073741824)):
            return xal_t21_scale_terms(tail(ts), k, (acc if al_equal(n, 0) else cons(cons(head(head(ts)), n), acc)))
        else:
            return None

# Adds two work forms `(c0 terms)` within the 2^30 intermediate bound and 16-term work cap.
def xal_t21_work_add(a, b):
    if (al_truthy(a) and al_truthy(b)):
        c = (head(a) + head(b))
        r = xal_t21_insert_all(nth(1, b), nth(1, a))
        if (al_truthy(r) and
            al_truthy(xal_t21_in_bound_p(c, 1073741824)) and
            (xal_list_len(tail(r)) <= 16)):
            return [c, tail(r)]
        else:
            return None
    else:
        return None

# Scales one work form by exact integer `k` within the 2^30 work bound.
def xal_t21_work_scale(a, k):
    if (al_truthy(a) and al_truthy(xal_t21_in_bound_p(k, 1073741824))):
        c = (head(a) * k)
        r = xal_t21_scale_terms(nth(1, a), k, None)
        if (al_truthy(r) and al_truthy(xal_t21_in_bound_p(c, 1073741824))):
            return [c, tail(r)]
        else:
            return None
    else:
        return None

# Checks that every final canonical coefficient lies within `[-lim, lim]`.
def xal_t21_coeffs_in_bound_p(ts, lim: int) -> bool:
    if (ts is None):
        return True
    elif al_truthy(xal_t21_in_bound_p(tail(head(ts)), lim)):
        return xal_t21_coeffs_in_bound_p(tail(ts), lim)
    else:
        return None

# Pushes child operands of a length application onto the parser budget worklist at `depth`.
def xal_t21_push_nodes(xs, depth: int, acc):
    if (xs is None):
        return acc
    else:
        return xal_t21_push_nodes(tail(xs), depth, cons(cons(head(xs), depth), acc))

# Enforces parse budgets (<= 32 nodes, depth <= 8, <= 8 distinct source vars, non-negative literals unless `signed`).
def xal_t21_scan(pending, count: int, names: XalStrset, signed: bool) -> bool:
    if (pending is None):
        return al_bool((xal_list_len(map_keys(names)) <= 8))
    elif ((count >= 32) or (tail(head(pending)) > 8)):
        return None
    else:
        node = head(head(pending))
        depth = tail(head(pending))
        rem = tail(pending)
        if pairp(node):
            if al_truthy(xal_xif_proper_list_p(node)):
                return xal_t21_scan(xal_t21_push_nodes(tail(node), al_wrap((depth + 1)), rem), al_wrap((count + 1)), names, signed)
            else:
                return None
        elif (al_truthy(xal_t21_int_lit_p(node)) and (not al_truthy(signed)) and (node < 0)):
            return None
        else:
            nm = xal_t21_len_sym_name(node)
            return xal_t21_scan(rem, al_wrap((count + 1)), (map_put(names, nm, True) if al_truthy(nm) else names), signed)

# Evaluates a bounded linear length expression into `(c0 terms)` or nil when malformed or over budget.
def xal_t21_parse_work(x, signed: bool):
    nm = xal_t21_len_sym_name(x)
    if al_truthy(xal_t21_in_bound_p(x, 1048576)):
        return [x, None]
    elif al_truthy(xal_t21_int_lit_p(x)):
        return None
    elif al_truthy(nm):
        return [0, [cons(nm, 1)]]
    elif (pairp(x) and
        al_truthy(xal_xif_proper_list_p(x)) and
        symbolp(head(x)) and
        (not (head(x) is None))):
        return xal_t21_parse_op(x, signed)
    else:
        return None

# Folds a validated `+` operand list left to right within work bounds.
def xal_t21_parse_sum(xs, w, signed: bool):
    if ((xs is None) or (w is None)):
        return w
    else:
        return xal_t21_parse_sum(tail(xs), xal_t21_work_add(w, xal_t21_parse_work(head(xs), signed)), signed)

# Validates and folds one `+` (2..8 args), `-` (2 args), or `*` (2 args, one literal multiplier) application.
def xal_t21_parse_op(x, signed: bool):
    op = str(head(x))
    xs = tail(x)
    n = xal_list_len(xs)
    if al_equal(op, "+"):
        if ((n >= 2) and (n <= 8)):
            return xal_t21_parse_sum(xs, [0, None], signed)
        else:
            return None
    elif al_equal(op, "-"):
        if al_num_eq(n, 2):
            return xal_t21_work_add(xal_t21_parse_work(head(xs), signed), xal_t21_work_scale(xal_t21_parse_work(nth(1, xs), signed), -1))
        else:
            return None
    elif al_equal(op, "*"):
        if (not al_num_eq(n, 2)):
            return None
        elif al_truthy(xal_t21_in_bound_p(head(xs), 1048576)):
            if (al_truthy(signed) or (head(xs) >= 0)):
                return xal_t21_work_scale(xal_t21_parse_work(nth(1, xs), signed), head(xs))
            else:
                return None
        elif al_truthy(xal_t21_in_bound_p(nth(1, xs), 1048576)):
            if (al_truthy(signed) or (nth(1, xs) >= 0)):
                return xal_t21_work_scale(xal_t21_parse_work(head(xs), signed), nth(1, xs))
            else:
                return None
        else:
            return None
    else:
        return None

# Validates a compound linear length AST against the grammar, parse/work/canonical bounds, and non-negative constants.
def xal_t21_vlin_ok_p(expr, signed: bool) -> bool:
    if (not al_truthy(xal_t21_scan([cons(expr, 1)], 0, {}, signed))):
        return None
    else:
        w = xal_t21_parse_work(expr, signed)
        return (
            (
                (
                    (
                        signed
                        if al_truthy(signed)
                        else (al_bool((not (nth(1, w) is None))) or al_bool((head(w) >= 0)))
                    )
                    if al_truthy(xal_t21_coeffs_in_bound_p(nth(1, w), 1048576))
                    else None
                )
                if al_truthy(xal_t21_in_bound_p(head(w), 1048576))
                else None
            )
            if (not (w is None))
            else None
        )

# True when `x` is a length-indexed vector type `(vec T L)` / `(!vec T L)` / `(&vec T L)` or packed `(f64-vec L)` etc.
def xal_t21_vec_form_p(x) -> bool:
    if (pairp(x) and
        al_truthy(xal_xif_proper_list_p(x)) and
        symbolp(head(x)) and
        (not (head(x) is None))):
        hs = string_downcase(str(head(x)))
        n = xal_list_len(x)
        return al_or(
            (al_bool(al_num_eq(n, 3)) if al_truthy(xal_t21_vec_head_p(hs)) else None),
            lambda: (al_bool(al_num_eq(n, 2)) if al_truthy(xal_t21_lenvec_head_p(hs)) else None)
        )
    else:
        return None

# Length slot of a validated `xal-t21-vec-form-p` vector type.
def xal_t21_vec_len_of(x):
    if al_num_eq(xal_list_len(x), 3):
        return nth(2, x)
    else:
        return nth(1, x)

# Validates the length slot of a length-indexed vector type (bounded literal, valid length var, or linear expression).
def xal_t21_vec_type_ok_p(x) -> bool:
    l = xal_t21_vec_len_of(x)
    if al_truthy(xal_t21_int_lit_p(l)):
        return (al_bool((l >= 0)) and al_bool((l <= 1048576)))
    elif symbolp(l):
        return al_bool((not (xal_t21_len_sym_name(l) is None)))
    elif pairp(l):
        return xal_t21_vlin_ok_p(l, None)
    else:
        return None

# Pushes the element type of a 3-element `(vec T L)` form onto `rem` for nested stub validation.
def xal_t21_vec_push_types(x, rem):
    if al_num_eq(xal_list_len(x), 3):
        return cons(nth(1, x), rem)
    else:
        return rem

# Enforces C9 on record items in XIF1 stubs: no direct record field may carry a compound length vector type.
def xal_t21_rec_fields_ok_p(items) -> bool:
    if (not pairp(items)):
        return True
    elif (symbolp(head(items)) and
        (not (head(items) is None)) and
        al_equal(string_downcase(str(head(items))), "&open")):
        return True
    else:
        it = head(items)
        fty = (None if (not (pairp(it) and pairp(tail(it)))) else (nth(2, it) if pairp(tail(tail(it))) else nth(1, it)))
        if (al_truthy(xal_t21_vec_form_p(fty)) and pairp(xal_t21_vec_len_of(fty))):
            return None
        else:
            return xal_t21_rec_fields_ok_p(tail(items))

# Canonical XIF1 feature marker string for Wave-T21.
def xal_t21_marker_str() -> str:
    return "(__xa_xif_feat \"t21\")"

# Validates and reports whether a descriptor string carries an internal `#L:` compound length suffix.
def xal_t21_desc_str_p(s: str) -> bool:
    idx = string_find(s, "#L:", 0)
    if (idx < 0):
        return None
    else:
        r = try_parse_lisp(al_sub(s, al_wrap((idx + 3)), al_len(s)))
        return (
            (
                (xal_t21_vlin_ok_p(head(al_at(r, 1)), True) if (tail(al_at(r, 1)) is None) else None)
                if pairp(al_at(r, 1))
                else None
            )
            if al_eq(al_at(r, 0), sym("ok"))
            else None
        )

# Walks a type worklist, returning true when any Pillar C compound length or `#L:` descriptor appears.
def xal_t21_types_need_p(stk, n: int) -> bool:
    if (stk is None):
        return None
    elif (n > 100000):
        raise RuntimeError("XIF1: length feature scan exceeds the type budget")
    elif stringp(head(stk)):
        if (string_find(head(stk), "#L:", 0) >= 0):
            return True
        else:
            return xal_t21_types_need_p(tail(stk), al_wrap((n + 1)))
    elif (not (pairp(head(stk)) and al_truthy(xal_xif_proper_list_p(head(stk))))):
        return xal_t21_types_need_p(tail(stk), al_wrap((n + 1)))
    elif (not (symbolp(head(head(stk))) and (not (head(head(stk)) is None)))):
        return xal_t21_types_need_p(xal_xif_push_elems(head(stk), tail(stk)), al_wrap((n + 1)))
    else:
        x = head(stk)
        rem = tail(stk)
        hs = string_downcase(str(head(x)))
        if al_equal(hs, "quote"):
            return xal_t21_types_need_p(rem, al_wrap((n + 1)))
        elif al_truthy(xal_t21_vec_form_p(x)):
            if pairp(xal_t21_vec_len_of(x)):
                return True
            else:
                return xal_t21_types_need_p(xal_t21_vec_push_types(x, rem), al_wrap((n + 1)))
        elif (al_equal(hs, "record") or al_equal(hs, "!record") or al_equal(hs, "&record")):
            return xal_t21_types_need_p(xal_xif_rec_push_types(tail(x), rem), al_wrap((n + 1)))
        elif (al_equal(hs, "fn") and pairp(tail(x)) and pairp(tail(tail(x)))):
            rem1 = cons(nth(2, x), rem)
            return xal_t21_types_need_p((append(nth(1, x), rem1) if al_truthy(xal_xif_proper_list_p(nth(1, x))) else rem1), al_wrap((n + 1)))
        elif (al_equal(hs, "dyn") and pairp(tail(x)) and pairp(nth(1, x))):
            return xal_t21_types_need_p(xal_t18_dyn_push_types(x, rem), al_wrap((n + 1)))
        else:
            return xal_t21_types_need_p(xal_xif_push_elems(tail(x), rem), al_wrap((n + 1)))

# Collects `:where` constraint type arguments from a generic `def` header tail onto `acc`.
def xal_t21_where_types(xs, acc):
    if (not pairp(xs)):
        return acc
    elif (symbolp(head(xs)) and
        (not (head(xs) is None)) and
        al_equal(string_downcase(str(head(xs))), ":where")):
        return append(tail(xs), acc)
    else:
        return xal_t21_where_types(tail(xs), acc)

# Extracts declared parameter types, return type, and `:where` constraint types from one `def`/`defun` form.
def xal_t21_def_types(f, acc):
    if (not (pairp(f) and pairp(tail(f)) and pairp(tail(tail(f))))):
        return acc
    else:
        hdr = nth(1, f)
        a1 = (xal_t21_where_types(tail(hdr), acc) if pairp(hdr) else acc)
        a2 = xal_xif_stub_param_types(nth(2, f), a1)
        tail_2 = tail(tail(tail(f)))
        if (pairp(tail_2) and
            symbolp(head(tail_2)) and
            al_equal(str(head(tail_2)), "->") and
            pairp(tail(tail_2))):
            return cons(nth(1, tail_2), a2)
        else:
            return a2

# Collects parameter and return types from `__xa_trait_meta` / `__xa_trait_meta2` method tuples.
def xal_t21_tmethods_types(ms, acc):
    if (not pairp(ms)):
        return acc
    else:
        m = head(ms)
        return xal_t21_tmethods_types(tail(ms), (
            xal_xif_stub_param_types(nth(1, m), cons(nth(2, m), acc))
            if (pairp(m) and pairp(tail(m)) and pairp(tail(tail(m))))
            else acc
        ))

# Collects associated-type RHS types from `__xa_impl_meta2` bindings.
def xal_t21_binds_types(bs, acc):
    if (not pairp(bs)):
        return acc
    else:
        return xal_t21_binds_types(tail(bs), (cons(nth(1, head(bs)), acc) if (pairp(head(bs)) and pairp(tail(head(bs)))) else acc))

# Collects descriptor codes and raw field types from `__xa_data_meta` variants.
def xal_t21_data_types(vmeta, rawvars, acc):
    if pairp(vmeta):
        v = head(vmeta)
        return xal_t21_data_types(tail(vmeta), rawvars, (append(nth(3, v), acc) if (pairp(v) and (xal_list_len(v) >= 4) and pairp(nth(3, v))) else acc))
    elif pairp(rawvars):
        v = head(rawvars)
        return xal_t21_data_types(None, tail(rawvars), (append(tail(v), acc) if (pairp(v) and pairp(tail(v))) else acc))
    else:
        return acc

# Collects signature types from a template's `def` forms and `links` stubs.
def xal_t21_defs_links_types(defs, links, acc):
    if pairp(defs):
        return xal_t21_defs_links_types(tail(defs), links, xal_t21_def_types(head(defs), acc))
    elif pairp(links):
        e = head(links)
        return xal_t21_defs_links_types(None, tail(links), (
            xal_t21_def_types(nth(5, e), acc)
            if (pairp(e) and (xal_list_len(e) >= 6) and pairp(nth(5, e)))
            else acc
        ))
    else:
        return acc

# Extracts the type-position worklist of a parsed XIF1 metadata record `f`.
def xal_t21_meta_form_types(f):
    h = string_downcase(str(head(f)))
    ml = xal_list_len(f)
    if al_equal(h, "__xa_type_meta"):
        a0 = ([nth(4, f)] if (ml >= 5) else None)
        if (al_num_eq(ml, 6) and
            pairp(nth(5, f)) and
            symbolp(head(nth(5, f))) and
            al_equal(string_downcase(str(head(nth(5, f)))), "ctr") and
            pairp(tail(nth(5, f)))):
            return cons(nth(1, nth(5, f)), a0)
        else:
            return a0
    elif al_equal(h, "__xa_struct_meta"):
        a0 = (nth(3, f) if ((ml >= 4) and pairp(nth(3, f))) else None)
        if ((ml >= 6) and pairp(nth(5, f))):
            return append(nth(5, f), a0)
        else:
            return a0
    elif al_equal(h, "__xa_data_meta"):
        return xal_t21_data_types((nth(3, f) if (ml >= 4) else None), (nth(6, f) if (ml >= 7) else None), None)
    elif (al_equal(h, "__xa_trait_meta") or al_equal(h, "__xa_trait_meta2")):
        if (ml >= 5):
            return xal_t21_tmethods_types(nth(4, f), None)
        else:
            return None
    elif al_equal(h, "__xa_impl_meta2"):
        if (ml >= 6):
            return xal_t21_binds_types(nth(5, f), None)
        else:
            return None
    elif al_equal(h, "__xa_tgen_meta"):
        return xal_t21_defs_links_types(([nth(3, f)] if (ml >= 4) else None), (nth(4, f) if (ml >= 5) else None), None)
    elif al_equal(h, "__xa_pimpl_meta"):
        return xal_t21_defs_links_types((nth(6, f) if (ml >= 7) else None), (nth(7, f) if (ml >= 8) else None), None)
    elif al_equal(h, "__xa_tdef_meta"):
        return xal_t21_defs_links_types(([nth(4, f)] if (ml >= 5) else None), (nth(5, f) if (ml >= 6) else None), None)
    else:
        return None

# True when one XIF1 `M` metadata text requires the `t21` marker (compound length or `#L:` descriptor).
def xal_t21_meta_needs_marker_p(m: str) -> bool:
    if ((string_find(m, "vec", 0) < 0) and (string_find(m, "#L:", 0) < 0)):
        return None
    else:
        r = try_parse_lisp(m)
        if (not (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and pairp(head(al_at(r, 1))))):
            return None
        else:
            return xal_t21_types_need_p(xal_t21_meta_form_types(head(al_at(r, 1))), 0)

# True when one XIF1 `S` stub text requires the `t21` marker (compound length in parameter, return, or `:where` types).
def xal_t21_stub_needs_marker_p(stub: str) -> bool:
    if (string_find(stub, "vec", 0) < 0):
        return None
    else:
        r = try_parse_lisp(stub)
        if (not (al_eq(al_at(r, 0), sym("ok")) and pairp(al_at(r, 1)) and pairp(head(al_at(r, 1))))):
            return None
        else:
            return xal_t21_types_need_p(xal_t21_def_types(head(al_at(r, 1)), None), 0)

# Scans an interface's metadata list for any record requiring the `t21` marker.
def xal_t21_metas_need_marker_p(ms: XalStrlist) -> bool:
    if (ms is None):
        return None
    elif al_truthy(xal_t21_meta_needs_marker_p(head(ms))):
        return True
    else:
        return xal_t21_metas_need_marker_p(tail(ms))

# Scans an interface's parsed signature vector list for any stub requiring the `t21` marker.
def xal_t21_sigs_need_marker_p(sigs: XalVeclist) -> bool:
    if (sigs is None):
        return None
    elif al_truthy(xal_t21_stub_needs_marker_p(al_at(head(sigs), 2))):
        return True
    else:
        return xal_t21_sigs_need_marker_p(tail(sigs))

# Validates every compound length and `#L:` descriptor string in a metadata type worklist.
def xal_t21_types_valid_p(stk, n: int) -> bool:
    if (stk is None):
        return True
    elif (n > 100000):
        return None
    elif stringp(head(stk)):
        if (string_find(head(stk), "#L:", 0) >= 0):
            return (
                xal_t21_types_valid_p(tail(stk), al_wrap((n + 1)))
                if al_truthy(xal_t21_desc_str_p(head(stk)))
                else None
            )
        else:
            return xal_t21_types_valid_p(tail(stk), al_wrap((n + 1)))
    elif (not (pairp(head(stk)) and al_truthy(xal_xif_proper_list_p(head(stk))))):
        return xal_t21_types_valid_p(tail(stk), al_wrap((n + 1)))
    elif (not (symbolp(head(head(stk))) and (not (head(head(stk)) is None)))):
        return xal_t21_types_valid_p(xal_xif_push_elems(head(stk), tail(stk)), al_wrap((n + 1)))
    else:
        x = head(stk)
        rem = tail(stk)
        hs = string_downcase(str(head(x)))
        if al_equal(hs, "quote"):
            return xal_t21_types_valid_p(rem, al_wrap((n + 1)))
        elif al_truthy(xal_t21_vec_form_p(x)):
            return (
                xal_t21_types_valid_p(xal_t21_vec_push_types(x, rem), al_wrap((n + 1)))
                if al_truthy(xal_t21_vec_type_ok_p(x))
                else None
            )
        elif (al_equal(hs, "record") or al_equal(hs, "!record") or al_equal(hs, "&record")):
            return (
                xal_t21_types_valid_p(xal_xif_rec_push_types(tail(x), rem), al_wrap((n + 1)))
                if al_truthy(xal_t21_rec_fields_ok_p(tail(x)))
                else None
            )
        elif (al_equal(hs, "fn") and pairp(tail(x)) and pairp(tail(tail(x)))):
            rem1 = cons(nth(2, x), rem)
            return xal_t21_types_valid_p((append(nth(1, x), rem1) if al_truthy(xal_xif_proper_list_p(nth(1, x))) else rem1), al_wrap((n + 1)))
        elif (al_equal(hs, "dyn") and pairp(tail(x)) and pairp(nth(1, x))):
            return xal_t21_types_valid_p(xal_t18_dyn_push_types(x, rem), al_wrap((n + 1)))
        else:
            return xal_t21_types_valid_p(xal_xif_push_elems(tail(x), rem), al_wrap((n + 1)))

# Validates Pillar C compound lengths and `#L:` descriptors across every metadata text in `ms`.
def xal_t21_metas_vlin_ok_p(ms: XalStrlist) -> bool:
    if (ms is None):
        return True
    elif ((string_find(head(ms), "vec", 0) < 0) and (string_find(head(ms), "#L:", 0) < 0)):
        return xal_t21_metas_vlin_ok_p(tail(ms))
    else:
        r = try_parse_lisp(head(ms))
        return (
            (
                (
                    (
                        xal_t21_metas_vlin_ok_p(tail(ms))
                        if al_truthy(xal_t21_types_valid_p(xal_t21_meta_form_types(head(al_at(r, 1))), 0))
                        else None
                    )
                    if pairp(head(al_at(r, 1)))
                    else None
                )
                if pairp(al_at(r, 1))
                else None
            )
            if al_eq(al_at(r, 0), sym("ok"))
            else None
        )

# Interface-level Wave-T21 gate: validates Pillar C metadata grammar and enforces `(__xa_xif_feat "t21")` when needed.
def xal_t21_iface_ok_p(metas: XalStrlist, sigs: XalVeclist) -> bool:
    return (
        (
            True
            if al_truthy(xal_t15_member_p(xal_t21_marker_str(), metas))
            else al_bool((not (al_truthy(xal_t21_metas_need_marker_p(metas)) or al_truthy(xal_t21_sigs_need_marker_p(sigs)))))
        )
        if al_truthy(xal_t21_metas_vlin_ok_p(metas))
        else None
    )

# Classifies one producer interface record: `2` (has `t21` marker), `1` (valid without `t21`), or `-1` (missing `t21`).
def xal_t21_producer_status(rec: list[Any]) -> int:
    metas = al_at(rec, 1)
    sigs = al_at(rec, 2)
    if al_truthy(xal_t15_member_p(xal_t21_marker_str(), metas)):
        return 2
    elif (al_truthy(xal_t21_metas_need_marker_p(metas)) or al_truthy(xal_t21_sigs_need_marker_p(sigs))):
        return -1
    else:
        return 1

# Builds the per-producer Wave-T21 status cache (`idx -> 1|2|-1`) stored in `ictx` slot 6.
def xal_t21_status_map(imap: XalIdxvecmap, ks: XalIntlist, acc: XalIdxintmap) -> XalIdxintmap:
    if (ks is None):
        return acc
    else:
        u = head(ks)
        rec = imap.get(u)
        return xal_t21_status_map(imap, tail(ks), map_put(acc, u, (xal_t21_producer_status(rec) if al_truthy(rec) else 1)))

# Formats the exact Section 7.1 missing-marker diagnostic for producer unit `u`.
def xal_t21_missing_err(u: int) -> str:
    return ("cross-unit interface of " + str(u) + " uses Wave-T21 records without the t21 marker")

# Validates producer `u` directly against `imap` before flattening metadata, raising on a missing `t21` marker.
def xal_t21_chk_producer(u: int, imap: XalIdxvecmap) -> bool:
    rec = imap.get(u)
    if (al_truthy(rec) and al_num_eq(xal_t21_producer_status(rec), -1)):
        raise RuntimeError(xal_t21_missing_err(u))
    else:
        return True

# Validates producer `u` using the cached status map in `ictx` slot 6 (or `imap`), raising on a missing `t21` marker.
def xal_t21_chk_producer_ctx(u: int, ictx: list[Any]) -> bool:
    stmap = al_vec_get_or(ictx, 6, None)
    if (stmap is None):
        return xal_t21_chk_producer(u, al_at(ictx, 0))
    elif al_num_eq(al_map_get_or(stmap, u, 1), -1):
        raise RuntimeError(xal_t21_missing_err(u))
    else:
        return True

# True when producer `u`'s interface carries `(__xa_xif_feat "t21")`.
def xal_t21_producer_has_marker_p(u: int, ictx: list[Any]) -> bool:
    stmap = al_vec_get_or(ictx, 6, None)
    if (stmap is None):
        rec = (al_at(ictx, 0)).get(u)
        return (xal_t15_member_p(xal_t21_marker_str(), al_at(rec, 1)) if (not (rec is None)) else None)
    else:
        return al_bool(al_num_eq(al_map_get_or(stmap, u, 1), 2))

# Partitions sorted signature names by their producing unit index, adding every signature producer to `pset`.
def xal_t21_group_sigs(snames: XalStrlist, smap: XalVecmap, pset: XalIdxset, psigs: dict[int, XalStrlist]):
    if (snames is None):
        return cons(pset, psigs)
    else:
        nm = head(snames)
        rec = smap.get(nm)
        u = al_at(rec, 0)
        return xal_t21_group_sigs(tail(snames), smap, map_put(pset, u, True), map_put(psigs, u, cons(nm, al_map_get_or(psigs, u, None))))

# Emits `(xif-unit <idx> <t21-p>)` followed by that producer's metadata and sorted signatures for each producer in `pids`.
def xal_t21_emit_groups(pids: XalIntlist, mset: XalIdxset, psigs: dict[int, XalStrlist], ictx: list[Any], acc: XalStrlist) -> XalStrlist:
    if (pids is None):
        return acc
    else:
        u = head(pids)
        _chk = xal_t21_chk_producer_ctx(u, ictx)
        imap = al_at(ictx, 0)
        smap = al_at(ictx, 2)
        um_rev = (xal_xif_meta_items_one(al_at(imap.get(u), 1), None) if (u in mset) else None)
        us_rev = xal_xif_sig_items(reverse(al_map_get_or(psigs, u, None)), smap, None)
        if ((um_rev is None) and (us_rev is None)):
            return xal_t21_emit_groups(tail(pids), mset, psigs, ictx, acc)
        else:
            hdr = ("(xif-unit " + str(u) + (" t)\n" if al_truthy(xal_t21_producer_has_marker_p(u, ictx)) else " nil)\n"))
            return xal_t21_emit_groups(tail(pids), mset, psigs, ictx, append(us_rev, append(um_rev, cons(hdr, acc))))

# Shared producer-grouped serializer for `xal-xif-meta-text-for` (phase-2 metadata imports; pins stay outside groups).
def xal_t21_meta_text_for(mods: XalIdxset, ictx: list[Any]) -> str:
    pids = xal_xif_sort_fx(map_keys(mods))
    items = (None if (pids is None) else xal_t21_emit_groups(pids, mods, {}, ictx, None))
    if (items is None):
        return ""
    else:
        return bytes_concat(cons("(", append(reverse(items), [")\n"])))

# Shared producer-grouped serializer for `xal-xif-text-of` (both metadata and signatures grouped per producer; `xif-ustd` outside).
def xal_t21_text_of(mods: XalIdxset, snames: XalStrlist, u_items: XalStrlist, ictx: list[Any]) -> str:
    sg = xal_t21_group_sigs(snames, al_at(ictx, 2), mods, {})
    pids = xal_xif_sort_fx(map_keys(head(sg)))
    g_items = (None if (pids is None) else xal_t21_emit_groups(pids, mods, tail(sg), ictx, None))
    if ((g_items is None) and (u_items is None)):
        return ""
    else:
        return bytes_concat(cons("(", append(reverse(g_items), append(reverse(u_items), [")\n"]))))

# Verifies linear-length grammar, budgets, canonical bounds, record C9 rejection, and `t21` marker validation.
def xal_t21_st_grammar() -> str | None:
    ok_stubs = [
        "(def (f n) ((v (vec i64 (+ 1 n)))) -> (vec i64 (+ 1 n)) nil)",
        "(def (f m n) ((a (vec i64 m)) (b (vec i64 n))) -> (vec i64 (- (+ m n) 1)) nil)",
        "(def (f n) ((v (f64-vec (* 1048576 n)))) -> (f64-vec (- (+ 1048576 n) 1048576)) nil)",
        "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f (+ g h))))) -> i64 nil)",
        "(def (f n) ((a (&vec i64 (+ 1 n))) (b (!i64-vec (+ 1 (* 2 n))))) -> (i64-vec (- 0 n)) nil)"
    ]
    bad_stubs = [
        "(def (f m n) ((v (vec i64 (* m n)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (/ n 2)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (- 1 2)))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (+ -1 n)))) -> i64 nil)",
        "(def (f n) ((v (f64-vec (* 1048576 (* 2 n))))) -> i64 nil)",
        "(def (f a b c d e f g h) ((v (vec i64 (+ 1 a b c d e f g h)))) -> i64 nil)",
        "(def (f a b c d e f g h i) ((v (vec i64 (+ a b c d e f g (+ h i))))) -> i64 nil)",
        "(def (f n) ((v (vec i64 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 (+ 1 n))))))))))) -> i64 nil)",
        "(def (f n) ((r (record (:v (vec i64 (+ 1 n)))))) -> i64 nil)"
    ]
    if (not (al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t21\")")) and
        (not al_truthy(xal_xif_valid_meta_p("(__xa_xif_feat \"t99\")"))) and
        (xal_xif_meta_dup_key("(__xa_xif_feat \"t21\")") is None))):
        return "Self-test failed: Wave-T21 feature marker validation or dup key"
    elif (not al_truthy(xal_t21_st_all_stubs_p(ok_stubs, True))):
        return "Self-test failed: XIF1 rejected a valid Pillar C linear-length stub"
    elif (not al_truthy(xal_t21_st_all_stubs_p(bad_stubs, None))):
        return "Self-test failed: XIF1 accepted an invalid Pillar C linear-length stub"
    else:
        return None

# Checks that every stub in `xs` matches expected validity `want`.
def xal_t21_st_all_stubs_p(xs: XalStrlist, want: bool) -> bool:
    if (xs is None):
        return True
    elif al_eq(xal_xif_valid_stub_p("f", head(xs)), want):
        return xal_t21_st_all_stubs_p(tail(xs), want)
    else:
        return None

# True when an `xa-try` result trapped with an error message containing `needle`.
def xal_t21_st_err_has_p(res, needle: str) -> bool:
    return (
        al_bool((not al_eq(al_at(res, 0), sym("ok")))) and
        (stringp(al_at(res, 1)) and al_bool((string_find(al_at(res, 1), needle, 0) >= 0)))
    )

# Verifies `xal-xif-parse`, per-producer selection/flattening checks, `xif-unit` grouping, and pins outside groups.
# !caps: !try
def xal_t21_st_provenance() -> str | None:
    st_t21 = "(def (grow n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)"
    st_plain = "(def (idv n) ((v (f64-vec n))) -> (f64-vec n) nil)"
    m_t21 = "(__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (+ 1 n)))"
    m_t21_feat = xal_t21_marker_str()
    xif_ok = bytes_concat(["XIF1\nT\nM ", m_t21_feat, "\nS grow 1 ", st_t21, "\n"])
    xif_no_s = bytes_concat(["XIF1\nT\nS grow 1 ", st_t21, "\n"])
    xif_no_m = bytes_concat(["XIF1\nT vplus\nM ", m_t21, "\n"])
    xif_bad_m = bytes_concat(
        [
            "XIF1\nT vplus\nM ",
            m_t21_feat,
            "\nM (__xa_type_meta \"vplus\" 1 (\"n\") (f64-vec (* 1048576 (* 2 n))))\n"
        ]
    )
    r_a = [None, [m_t21_feat], [["grow", 1, st_t21]]]
    r_b_bad = [None, None, [["grow2", 1, "(def (grow2 n) ((v (f64-vec n))) -> (f64-vec (+ 1 n)) nil)"]]]
    r_b_ok = [None, None, [["idv", 1, st_plain]]]
    r_m_ok = [["vplus"], [m_t21_feat, m_t21], None]
    r_m_bad = [["vplus"], [m_t21], None]
    imap_ab = map_put(map_put(map_put({}, 0, r_a), 1, r_b_ok), 2, [None, None, None])
    imap_ba = map_put(map_put(map_put({}, 0, r_b_ok), 1, r_a), 2, [None, None, None])
    imap_bad_ab = map_put(map_put(map_put({}, 0, r_a), 1, r_b_bad), 2, [None, None, None])
    imap_bad_ba = map_put(map_put(map_put({}, 0, r_b_bad), 1, r_a), 2, [None, None, None])
    imap_m_ok = map_put(map_put({}, 0, r_m_ok), 1, [None, None, None])
    imap_m_bad = map_put(map_put({}, 0, r_m_bad), 1, [None, None, None])
    ictx_ab = xal_xif_context(imap_ab, 3, map_put({}, "vec-get-or", True))
    ictx_ba = xal_xif_context(imap_ba, 3, map_put({}, "vec-get-or", True))
    ictx_bad_ab = xal_xif_context(imap_bad_ab, 3, {})
    ictx_bad_ba = xal_xif_context(imap_bad_ba, 3, {})
    ictx_m_ok = xal_xif_context(imap_m_ok, 2, {})
    ictx_m_bad = xal_xif_context(imap_m_bad, 2, {})
    cbin = bytes_concat([bytes_u32(4), "grow", bytes_u32(3), "idv", bytes_u32(10), "vec-get-or"])
    cbin_bad = bytes_concat([bytes_u32(4), "grow", bytes_u32(5), "grow2"])
    cbin_m = bytes_concat([bytes_u32(5), "vplus"])
    txt_ab = xal_xif_text_for(2, cbin, "", "", ictx_ab)
    txt_ba = xal_xif_text_for(2, cbin, "", "", ictx_ba)
    mtxt_ok = xal_xif_items_with_pins(
        xal_xif_meta_text_for(1, cbin_m, "", "", ictx_m_ok),
        "(xif-meta (__xa_data_base \"d\" 1000))"
    )
    want = "uses Wave-T21 records without the t21 marker"
    err_bad_ab = xa_try((lambda : xal_xif_text_for(2, cbin_bad, "", "", ictx_bad_ab)))
    err_bad_ba = xa_try((lambda : xal_xif_text_for(2, cbin_bad, "", "", ictx_bad_ba)))
    err_m_bad = xa_try((lambda : xal_xif_meta_text_for(1, cbin_m, "", "", ictx_m_bad)))
    err_mi_bad = xa_try((lambda : xal_xif_meta_items([0], imap_m_bad, None)))
    err_sel_bad = xa_try((lambda : xal_xif_add_sig("grow2", 2, ictx_bad_ab, {})))
    if al_truthy(xal_err_of(xal_xif_parse(xif_ok))):
        return "Self-test failed: XIF1 rejected valid Pillar C interface with t21 marker"
    elif (not (al_truthy(xal_err_of(xal_xif_parse(xif_no_s))) and
        al_truthy(xal_err_of(xal_xif_parse(xif_no_m))) and
        al_truthy(xal_err_of(xal_xif_parse(xif_bad_m))))):
        return "Self-test failed: XIF1 accepted missing t21 marker or malformed Pillar C metadata"
    elif ((string_find(txt_ab, "(xif-unit 0 t)\n(xif-sig \"grow\" 1 ", 0) < 0) or
        (string_find(txt_ab, "(xif-unit 1 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) or
        (string_find(txt_ab, "(xif-ustd \"vec-get-or\")", 0) < 0) or
        (string_find(txt_ba, "(xif-unit 0 nil)\n(xif-sig \"idv\" 1 ", 0) < 0) or
        (string_find(txt_ba, "(xif-unit 1 t)\n(xif-sig \"grow\" 1 ", 0) < 0)):
        return "Self-test failed: producer-grouped xif-unit serialization mismatch in AB/BA order"
    elif ((string_find(mtxt_ok, "(xif-unit 0 t)\n", 0) < 0) or
        (string_find(mtxt_ok, "(xif-meta (__xa_data_base \"d\" 1000)))", 0) < 0)):
        return "Self-test failed: phase-2 xal-xif-meta-text-for missing xif-unit boundary or trailing pin"
    elif (not (al_truthy(xal_t21_st_err_has_p(err_bad_ab, want)) and
        al_truthy(xal_t21_st_err_has_p(err_bad_ba, want)) and
        al_truthy(xal_t21_st_err_has_p(err_m_bad, want)) and
        al_truthy(xal_t21_st_err_has_p(err_mi_bad, want)) and
        al_truthy(xal_t21_st_err_has_p(err_sel_bad, want)))):
        return "Self-test failed: missing per-producer t21 marker was not rejected before selection/flattening"
    else:
        return None

# Runs all Wave-T21 Pillar C linker self-tests, returning the first failure message or nil.
# !caps: !try
def xal_run_self_test_t21() -> str | None:
    return al_or(
        xal_t21_st_grammar(),
        lambda: al_or(
            xal_t21_st_provenance(),
            lambda: (
                lambda r:
                    (
                        None
                        if (al_eq(al_at(r, 0), sym("err")) and
                            (string_find(str(al_at(r, 1)), "exceeds the type budget", 0) >= 0))
                        else "T21 XIF type walk must fail closed on budget exhaustion"
                    )
            )(xa_try((lambda : xal_t21_types_need_p([[sym("vec"), sym("i64"), [sym("+"), sym("n"), 1]]], 100001))))
        )
    )

