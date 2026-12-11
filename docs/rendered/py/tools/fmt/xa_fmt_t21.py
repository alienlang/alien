# [Alien pure view (python) | 16 fns, 0 structs | 1 effectful]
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
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# Recognize the six Pillar C vector builtins as core symbols safe under opaque imports (not pure-duplicable).
def xaf_t21_vec_builtin_p(s: str) -> bool:
    return (
        al_equal(s, "vec-append") or
        (
            al_equal(s, "vec-push") or
            (
                al_equal(s, "vec-sub") or
                (al_equal(s, "vec-take") or (al_equal(s, "vec-drop") or al_equal(s, "vec-tail")))
            )
        )
    )

# Recognize polymorphic two-argument length-indexed vector type heads (`vec`, `!vec`, `&vec`, `pvec`).
def xaf_t21_poly_vec_head_p(hn: str) -> bool:
    return (
        al_equal(hn, "vec") or
        (al_equal(hn, "!vec") or (al_equal(hn, "&vec") or al_equal(hn, "pvec")))
    )

# Recognize specialized one-argument length-indexed packed vector type heads across plain, `!`, and `&` forms.
def xaf_t21_packed_vec_head_p(hn: str) -> bool:
    return (
        al_equal(hn, "i64-vec") or
        (
            al_equal(hn, "!i64-vec") or
            (
                al_equal(hn, "&i64-vec") or
                (
                    al_equal(hn, "f64-vec") or
                    (
                        al_equal(hn, "!f64-vec") or
                        (
                            al_equal(hn, "&f64-vec") or
                            (
                                al_equal(hn, "f32-vec") or
                                (
                                    al_equal(hn, "!f32-vec") or
                                    (
                                        al_equal(hn, "&f32-vec") or
                                        (
                                            al_equal(hn, "i32-vec") or
                                            (
                                                al_equal(hn, "!i32-vec") or
                                                (
                                                    al_equal(hn, "&i32-vec") or
                                                    (al_equal(hn, "u8-vec") or (al_equal(hn, "!u8-vec") or al_equal(hn, "&u8-vec")))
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

# Recognize any length-indexed vector type constructor head.
def xaf_t21_vecn_head_p(hn: str) -> bool:
    return al_or(xaf_t21_poly_vec_head_p(hn), lambda: xaf_t21_packed_vec_head_p(hn))

# Recognize a linear length arithmetic operator head (`+`, `-`, `*`).
# local
def xaf_t21_len_op_p(hn: str) -> bool:
    return (al_equal(hn, "+") or (al_equal(hn, "-") or al_equal(hn, "*")))

# Check whether a CST node is a syntactically well-shaped compound length expression (`+`, `-`, `*` tree).
def xaf_t21_len_expr_node_p(nd: list[Any]) -> bool:
    return (
        (
            lambda items:
                (
                    (
                        (
                            (
                                lambda hn:
                                    (
                                        (
                                            xaf_all_p(
                                                tail(items),
                                                (lambda it: (
                                                    lambda cnd:
                                                        (True if al_eq(al_at(cnd, 0), sym("atom")) else xaf_t21_len_expr_node_p(cnd))
                                                )(xaf_item_node(it)))
                                            )
                                            if al_truthy(xaf_t21_len_op_p(hn))
                                            else None
                                        )
                                        if (not (hn is None))
                                        else None
                                    )
                            )(xaf_sym_low(xaf_item_node(head(items))))
                            if pairp(tail(tail(items)))
                            else None
                        )
                        if pairp(tail(items))
                        else None
                    )
                    if pairp(items)
                    else None
                )
        )(al_at(nd, 1))
        if al_eq(al_at(nd, 0), sym("list"))
        else None
    )

# Check whether a compound length CST node is completely free of leading, inline, or trailing comments.
# local
def xaf_t21_len_cmt_free_p(nd: list[Any]) -> bool:
    if al_eq(al_at(nd, 0), sym("atom")):
        return True
    elif al_eq(al_at(nd, 0), sym("list")):
        return (
            xaf_all_p(
                al_at(nd, 1),
                (lambda it: (
                    xaf_t21_len_cmt_free_p(xaf_item_node(it))
                    if (not al_truthy(xaf_item_has_cmts_p(it)))
                    else None
                ))
            )
            if (xaf_strip_blank_triv(al_at(nd, 2), None) is None)
            else None
        )
    else:
        return None

# Render a comment-free CST item inside a compound length expression onto a single line.
# local
def xaf_t21_flat_len_item(src: str, it: list[Any], col: int):
    if al_truthy(xaf_item_has_cmts_p(it)):
        return None
    else:
        return xaf_t21_flat_len_node(src, xaf_item_node(it), col)

# Join rendered child items of a comment-free compound length list with single spaces.
# local
def xaf_t21_flat_len_list(src: str, items: list[list[Any]], col: int, acc: list[str]):
    if (items is None):
        return string_join(reverse(acc), " ")
    else:
        part = xaf_t21_flat_len_item(src, head(items), col)
        if (part is None):
            return None
        else:
            return xaf_t21_flat_len_list(src, tail(items), al_wrap((col + al_wrap((al_len(part) + 1)))), cons(part, acc))

# Render a comment-free compound length CST node as a single line, or nil if comments or newlines block it.
def xaf_t21_flat_len_node(src: str, nd: list[Any], col: int):
    if al_eq(al_at(nd, 0), sym("list")):
        if (not (xaf_strip_blank_triv(al_at(nd, 2), None) is None)):
            return None
        else:
            inside = xaf_t21_flat_len_list(src, al_at(nd, 1), al_wrap((col + 1)), None)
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

# Rebuild a comment-free compound length CST tree with `'t21-len` tags so the emitter always keeps it on one line.
# local
def xaf_t21_tag_len_items(items: list[list[Any]], acc):
    if (items is None):
        return reverse(acc)
    else:
        it = head(items)
        cnd = xaf_item_node(it)
        nnd = (xaf_t21_tag_len_node(cnd) if al_eq(al_at(cnd, 0), sym("list")) else cnd)
        return xaf_t21_tag_len_items(tail(items), cons(xaf_mk_item(None, nnd, ""), acc))

# Construct a synthetic `'t21-len`-tagged CST list node for a comment-free compound length expression.
# local
def xaf_t21_tag_len_node(nd: list[Any]) -> list[Any]:
    return [sym("list"), xaf_t21_tag_len_items(al_at(nd, 1), None), None, -1, -1, -1, sym("t21-len")]

# Normalize a compound length slot onto one line when comment-free and not already canonical; preserve comments.
def xaf_t21_xform_len_node(nd: list[Any], src):
    if ((not al_truthy(xaf_t21_len_expr_node_p(nd))) or (not al_truthy(xaf_t21_len_cmt_free_p(nd)))):
        return (None, nd)
    else:
        st = xaf_node_start(nd)
        if ((st < 0) or (src is None)):
            return (None, nd)
        else:
            flat = xaf_t21_flat_len_node(src, nd, xaf_node_col(nd))
            orig = al_sub(src, st, xaf_node_end(nd))
            if ((not (flat is None)) and (not al_equal(flat, orig))):
                return (True, xaf_t21_tag_len_node(nd))
            else:
                return (None, nd)

# Construct a rebuilt vector type node tagged `'t21-len` when comment-free so `(vec T (+ ...))` stays on one line.
# local
def xaf_t21_ret_vecn_if(chg: bool, items: list[list[Any]], trail, orig: list[Any]):
    if (not al_truthy(chg)):
        return (None, orig)
    elif ((xaf_strip_blank_triv(trail, None) is None) and
        al_truthy(xaf_all_p(items, (lambda it: al_bool((not al_truthy(xaf_item_has_cmts_p(it)))))))):
        return (True, [sym("list"), items, None, -1, -1, -1, sym("t21-len")])
    else:
        return (True, xaf_mk_list_node(items, trail))

# Transform a length-indexed vector type node, formatting its element type (if any) and keeping compound lengths on one line.
def xaf_t21_xform_vecn_type(nd: list[Any], items: list[list[Any]], bound, flags, src):
    hd_it = head(items)
    hn = xaf_sym_low(xaf_item_node(hd_it))
    args = tail(items)
    argc = xaf_list_len(args)
    if (al_truthy(xaf_t21_poly_vec_head_p(hn)) and al_num_eq(argc, 2)):
        e_it = head(args)
        l_it = head(tail(args))
        echg, e2 = xaf_xform_type_node(xaf_item_node(e_it), bound, flags)
        lchg, l2 = xaf_t21_xform_len_node(xaf_item_node(l_it), src)
        return xaf_t21_ret_vecn_if((echg if al_truthy(echg) else lchg), [hd_it, xaf_item_with_node(e_it, e2), xaf_item_with_node(l_it, l2)], al_at(nd, 2), nd)
    elif (al_truthy(xaf_t21_packed_vec_head_p(hn)) and al_num_eq(argc, 1)):
        l_it = head(args)
        lchg, l2 = xaf_t21_xform_len_node(xaf_item_node(l_it), src)
        return xaf_t21_ret_vecn_if(lchg, [hd_it, xaf_item_with_node(l_it, l2)], al_at(nd, 2), nd)
    elif (al_truthy(xaf_t21_poly_vec_head_p(hn)) and al_num_eq(argc, 1)):
        e_it = head(args)
        echg, e2 = xaf_xform_type_node(xaf_item_node(e_it), bound, flags)
        return xaf_ret_list_if(echg, [hd_it, xaf_item_with_node(e_it, e2)], al_at(nd, 2), nd)
    else:
        return (None, nd)

# Exercise one-line compound length reflow, idempotence, comment preservation, refinement disambiguation, and builtin safety.
# !caps: (!io !fs !exec)
def xaf_run_wave_t21_self_tests():
    all = [True, True, True, True, None, None]
    fold = [True, True, True, True, True, None]
    return xaf_all_pass(
        xaf_st_case(
            "t21c-compound-len-reflow-one-line",
            ("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N)))\n" + "  -> (vec i64 (+\n" + "               M\n" + "               N))\n" + "  (vec-append a b))\n" + "(def (tail-f N) ((v (f64-vec (+\n" + "                               (* 2 N)\n" + "                               1)))) -> (f64-vec (-\n" + "                                                   (* 2 N)\n" + "                                                   0))\n" + "  (vec-tail v))\n"),
            ("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n" + "  (vec-append a b))\n" + "(def (tail-f N) ((v (f64-vec (+ (* 2 N) 1)))) -> (f64-vec (- (* 2 N) 0))\n" + "  (vec-tail v))\n"),
            all
        ),
        xaf_st_case(
            "t21c-long-compound-len-stays-one-line",
            ("(def (wide-concat a b c d e f g h) ((xs (vec i64 (+ 1 (* 2 a) b c d e f (+ g\n" + "                                                                          h)))))\n" + "  -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n" + "  xs)\n"),
            ("(def (wide-concat a b c d e f g h) ((xs\n" + "                                      (vec i64 (+ 1 (* 2 a) b c d e f (+ g h))))) -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n" + "  xs)\n"),
            all
        ),
        xaf_st_unchanged(
            "t21c-all-families-and-disambig-idempotent",
            ("(def (six M N)\n" + "  ((a (vec i64 (+ M N))) (b (!i64-vec (- (+ M N) 1))) (c (&f64-vec (* 2 N)))\n" + "   (d (f32-vec (+ M (+ M 1)))) (e (!i32-vec (* N 3))) (f (&u8-vec (+ 1 M))))\n" + "  -> (? (vec i64 (+ M N)))\n" + "  (vec-append a (vec-push (vec-take a M) 1)))\n" + "(def (nine a b c d e f g h) ((v (vec i64 (+ 1 (+ a b c d e f g h)))))\n" + "  -> (vec i64 (+ 1 (+ a b c d e f g h)))\n" + "  v)\n" + "(def (bor-len M N) ((v (&vec i64 (+ M N)))) -> (vec i64 (- (+ M N) 1))\n" + "  (vec-tail v))\n"),
            all
        ),
        xaf_st_cmt_ok(
            "t21c-compound-len-comments-preserved",
            ("(def (f M N)\n" + "  ((v (vec i64 (+ M ; left\n" + "                  N)))) ; right\n" + "  -> (vec i64 (+ M N))\n" + "  (let ((x (vec-take v M)))\n" + "    (let ((y (vec-drop v M)))\n" + "      (vec-append x y))))\n"),
            all
        ),
        xaf_st_case(
            "t21c-body-letstar-and-builtins-preserved",
            ("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" + "  (let ((x (vec-sub a 0 M)))\n" + "    (let ((y (vec-sub b 0 N)))\n" + "      (vec-append x y))))\n"),
            ("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n" + "  (let* ((x (vec-sub a 0 M))\n" + "         (y (vec-sub b 0 N)))\n" + "    (vec-append x y)))\n"),
            all
        ),
        xaf_st_unchanged(
            "t21c-fold-macros-does-not-duplicate-vec-push",
            ("(defmacro dup2 (x) `(list ,x ,x))\n" + "(def f ((v (vec i64))) -> (list (vec i64))\n" + "  (list (vec-push v 1) (vec-push v 1)))\n"),
            fold
        ),
        xaf_st_thread_typing(
            "t21c-compound-uniq-and-bor-no-thread",
            all,
            "(import ext)\n",
            ("(def (f-uniq M N) ((v (!vec i64 (+ M N)))) -> (!vec i64 (+ M N))")("v", "a", "b", True),
            ("(def (f-bor M N) ((v (&f64-vec (+ M N)))) -> (f64-vec (+ M N))")("v", "a", "b", True)
        )
    )

