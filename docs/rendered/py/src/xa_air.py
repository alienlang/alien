# [Alien pure view (python) | 546 fns, 0 structs | 0 effectful]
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
def al_div(a, b):  # integers: floored division; floats: IEEE 754 division; mixing int and float is an error
    if type(a) is int and type(b) is int: return a // b
    if type(a) is float and type(b) is float:
        if b == 0.0:
            if a == 0.0 or a != a: return float("nan")
            return float("-inf") if ((a < 0.0) != (str(b) == "-0.0")) else float("inf")
        return a / b
    raise TypeError("Cannot mix integer and float operands")
def al_at(v, i):  # at: string -> byte code; negative i counts from the end (out of range raises as for vec; a list `at` yields nil)
    if v is None: return None
    return v.encode("utf-8", "surrogateescape")[i] if isinstance(v, str) else v[i]
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_sub(s, i, j):  # sub: byte-string slice; bytes that are not valid UTF-8 are kept as surrogate escapes
    if not isinstance(s, str): return s[i:j]
    return s.encode("utf-8", "surrogateescape")[i:j].decode("utf-8", "surrogateescape")
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

# List of AIR identifiers, names, tokens, or verifier diagnostic messages.
type XaAirStrList = list[str]

# List of AIR integer block IDs or indices.
type XaAirIntList = list[int]

# String-to-string AIR lookup map alias.
type XaAirStrMap = dict[str, str]

# String-to-integer AIR index map alias (e.g., block-name to block-ID maps).
type XaAirIdMap = dict[str, int]

# String membership set alias for AIR passes.
type XaAirSet = dict[str, bool]

# Integer membership set alias for AIR CFG and verifier passes.
type XaAirIntSet = dict[int, bool]

# Pair of fixnum integers for AIR bounds and counts.
type XaAirIntPair = tuple[int, int]

# Tagged AIR parse/verify result pair: `(t . val)` on success, `(nil . msg)` on error.
type XaAirRes = tuple[Any, Any]

# Checked unary mapping function type for AIR list transformers.
type XaAirMapper[A, B] = Callable[[A], B]

# Wraps a successful AIR parse or verification result in a (t . value) pair.
def xa_air_ok(v) -> XaAirRes:
    return cons(True, v)

# Constructs a tagged AIR error result (nil . msg) for uniform failure propagation.
def xa_air_err(msg) -> XaAirRes:
    return cons(None, msg)

# Tests whether an AIR result pair represents an error (car is nil).
def xa_air_err_p(res: XaAirRes) -> bool:
    return al_bool((head(res) is None))

# Converts a Lisp list into a fixed-length vector, handling the empty-list case. Lists of up to 16 elements build the
# vector with one direct `vec` call: `apply` on the variadic `vec` walks the list twice and allocates twice.
def xa_air_list_to_vec(xs: list[Any]) -> list[Any]:
    if (xs is None):
        return []
    else:
        t1 = tail(xs)
        if (t1 is None):
            return [head(xs)]
        else:
            t2 = tail(t1)
            if (t2 is None):
                return [head(xs), head(t1)]
            else:
                t3 = tail(t2)
                if (t3 is None):
                    return [head(xs), head(t1), head(t2)]
                else:
                    t4 = tail(t3)
                    if (t4 is None):
                        return [head(xs), head(t1), head(t2), head(t3)]
                    else:
                        t5 = tail(t4)
                        if (t5 is None):
                            return [head(xs), head(t1), head(t2), head(t3), head(t4)]
                        else:
                            t6 = tail(t5)
                            if (t6 is None):
                                return [head(xs), head(t1), head(t2), head(t3), head(t4), head(t5)]
                            else:
                                t7 = tail(t6)
                                if (t7 is None):
                                    return [head(xs), head(t1), head(t2), head(t3), head(t4), head(t5), head(t6)]
                                elif (tail(t7) is None):
                                    return [head(xs), head(t1), head(t2), head(t3), head(t4), head(t5), head(t6), head(t7)]
                                else:
                                    return xa_air_list_to_vec_long(xs, tail(t7))

# xa-air-list-to-vec for a list of more than 8 elements (`t8`: the cell of its ninth): one direct `vec` call up to 16
# elements, `apply` beyond.
def xa_air_list_to_vec_long(xs: list[Any], t8) -> list[Any]:
    c1 = tail(xs)
    c2 = tail(c1)
    c3 = tail(c2)
    c4 = tail(c3)
    c5 = tail(c4)
    c6 = tail(c5)
    c7 = tail(c6)
    t9 = tail(t8)
    if (t9 is None):
        return [head(xs), head(c1), head(c2), head(c3), head(c4), head(c5), head(c6), head(c7), head(t8)]
    else:
        t10 = tail(t9)
        if (t10 is None):
            return [head(xs), head(c1), head(c2), head(c3), head(c4), head(c5), head(c6), head(c7), head(t8), head(t9)]
        else:
            t11 = tail(t10)
            if (t11 is None):
                return [
                    head(xs),
                    head(c1),
                    head(c2),
                    head(c3),
                    head(c4),
                    head(c5),
                    head(c6),
                    head(c7),
                    head(t8),
                    head(t9),
                    head(t10)
                ]
            else:
                t12 = tail(t11)
                if (t12 is None):
                    return [
                        head(xs),
                        head(c1),
                        head(c2),
                        head(c3),
                        head(c4),
                        head(c5),
                        head(c6),
                        head(c7),
                        head(t8),
                        head(t9),
                        head(t10),
                        head(t11)
                    ]
                else:
                    t13 = tail(t12)
                    if (t13 is None):
                        return [
                            head(xs),
                            head(c1),
                            head(c2),
                            head(c3),
                            head(c4),
                            head(c5),
                            head(c6),
                            head(c7),
                            head(t8),
                            head(t9),
                            head(t10),
                            head(t11),
                            head(t12)
                        ]
                    else:
                        t14 = tail(t13)
                        if (t14 is None):
                            return [
                                head(xs),
                                head(c1),
                                head(c2),
                                head(c3),
                                head(c4),
                                head(c5),
                                head(c6),
                                head(c7),
                                head(t8),
                                head(t9),
                                head(t10),
                                head(t11),
                                head(t12),
                                head(t13)
                            ]
                        else:
                            t15 = tail(t14)
                            if (t15 is None):
                                return [
                                    head(xs),
                                    head(c1),
                                    head(c2),
                                    head(c3),
                                    head(c4),
                                    head(c5),
                                    head(c6),
                                    head(c7),
                                    head(t8),
                                    head(t9),
                                    head(t10),
                                    head(t11),
                                    head(t12),
                                    head(t13),
                                    head(t14)
                                ]
                            elif (tail(t15) is None):
                                return [
                                    head(xs),
                                    head(c1),
                                    head(c2),
                                    head(c3),
                                    head(c4),
                                    head(c5),
                                    head(c6),
                                    head(c7),
                                    head(t8),
                                    head(t9),
                                    head(t10),
                                    head(t11),
                                    head(t12),
                                    head(t13),
                                    head(t14),
                                    head(t15)
                                ]
                            else:
                                return vec(*xs)

# Tail-recursively maps a unary function over a list into an accumulator, preserving order.
def xa_air_map_list_loop[A, B](f: XaAirMapper[A, B], xs: list[A], acc: list[B]) -> list[B]:
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_map_list_loop(f, tail(xs), cons(f(head(xs)), acc))

# Validates that an S-expression is nil-terminated rather than an improper dotted pair.
def xa_air_proper_list_p(xs) -> bool:
    if (xs is None):
        return True
    elif pairp(xs):
        return xa_air_proper_list_p(tail(xs))
    else:
        return None

# Normalizes a non-empty symbol or string into an AIR identifier string (downcasing strings).
def xa_air_ident_str(x):
    if symbolp(x):
        s = symbol_to_string(x)
        if (al_len(s) > 0):
            return s
        else:
            return None
    elif stringp(x):
        if (al_len(x) > 0):
            return string_downcase(x)
        else:
            return None
    else:
        return None

# Extracts a valid SSA value identifier, rejecting empty names and the reserved boolean t.
def xa_air_val_ident_str(x):
    s = xa_air_ident_str(x)
    if ((s is None) or al_equal(s, "t")):
        return None
    else:
        return s

# Formats a symbol name for canonical AIR printing, bar-escaping nil and t so they round-trip.
def xa_air_sym_repr(s) -> str:
    if (not stringp(s)):
        return xa_std_format_sexp(s)
    else:
        low = string_downcase(s)
        if (al_equal(low, "nil") or al_equal(low, "t")):
            return xa_std_sym_bar_esc(s, 0, al_len(s), ["|"])
        else:
            return xa_std_sym_repr(s)

# Tests whether an ASCII byte code is a valid hexadecimal digit (0-9, a-f, A-F).
def xa_air_hex_char_p(c: int) -> bool:
    return (
        (al_bool((c >= 48)) and al_bool((c <= 57))) or
        ((al_bool((c >= 97)) and al_bool((c <= 102))) or (al_bool((c >= 65)) and al_bool((c <= 70))))
    )

# Tail-recursively checks that all remaining characters from the given index are hex digits.
def xa_air_hex_digits_loop(s: str, i: int, n: int) -> bool:
    if (i >= n):
        return True
    elif al_truthy(xa_air_hex_char_p(al_at(s, i))):
        return xa_air_hex_digits_loop(s, al_wrap((i + 1)), n)
    else:
        return None

# Recognizes #x... / #X... hexadecimal float bit-pattern immediates of 1 to 16 digits.
def xa_air_hex_imm_p(s: str) -> bool:
    n = al_len(s)
    if ((n < 3) or (n > 18)):
        return None
    else:
        c0 = al_at(s, 0)
        c1 = al_at(s, 1)
        if (al_num_eq(c0, 35) and (al_num_eq(c1, 120) or al_num_eq(c1, 88))):
            return xa_air_hex_digits_loop(s, 2, n)
        else:
            return None

# Tail-recursively accumulates string tokens separated by single spaces in reverse order.
def xa_air_join_sp_loop(xs: XaAirStrList, acc: XaAirStrList) -> str:
    if (xs is None):
        return xa_join_rev(acc)
    else:
        nxt = tail(xs)
        if (nxt is None):
            return xa_join_rev(cons(head(xs), acc))
        else:
            return xa_air_join_sp_loop(nxt, cons(" ", cons(head(xs), acc)))

# Joins a list of string tokens with single spaces for canonical AIR rendering.
def xa_air_join_sp(xs: XaAirStrList) -> str:
    if (xs is None):
        return ""
    else:
        return xa_air_join_sp_loop(xs, None)

# Module: (list 'air-mod name data funcs attrs)
def xa_air_mk_mod(name, data, funcs, attrs):
    return [sym("air-mod"), name, data, funcs, attrs]

# Extracts the module name string from an air-mod record.
def xa_air_mod_name(m):
    return nth(1, m)

# Extracts the list of static data definitions from an air-mod record.
def xa_air_mod_data(m):
    return nth(2, m)

# Extracts the list of air-fn function records from an air-mod record.
def xa_air_mod_funcs(m):
    return nth(3, m)

# Extracts the module-level attribute list from an air-mod record.
def xa_air_mod_attrs(m):
    return nth(3, (tail(m) if pairp(m) else None))

# Function: (list 'air-fn name params rets effects caps blocks valtbl valord blkidx attrs)
def xa_air_mk_fn(name, params, rets, effects, caps, blocks, valtbl, valord, blkidx, attrs):
    return [sym("air-fn"), name, params, rets, effects, caps, blocks, valtbl, valord, blkidx, attrs]

# Extracts the function symbol name from an air-fn record.
def xa_air_fn_name(f):
    return nth(1, f)

# Extracts the parameter specification list from an air-fn record.
def xa_air_fn_params(f):
    return nth(2, f)

# Extracts the declared return type list from an air-fn record.
def xa_air_fn_rets(f):
    return nth(3, f)

# Extracts the declared effect bitmask from an air-fn record.
def xa_air_fn_effects(f):
    return nth(3, (tail(f) if pairp(f) else None))

# Extracts the declared capability bitmask from an air-fn record.
def xa_air_fn_caps(f):
    t1 = (tail(f) if pairp(f) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    return nth(3, t2)

# Extracts the ordered list of air-blk basic blocks from an air-fn record.
def xa_air_fn_blocks(f):
    t1 = (tail(f) if pairp(f) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    return nth(3, t3)

# Extracts the SSA value table mapping names to type and definition metadata.
def xa_air_fn_valtbl(f):
    t1 = (tail(f) if pairp(f) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    t4 = (tail(t3) if pairp(t3) else None)
    return nth(3, t4)

# Extracts the canonical definition-order list of SSA value names in a function.
def xa_air_fn_valord(f):
    t1 = (tail(f) if pairp(f) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    t4 = (tail(t3) if pairp(t3) else None)
    t5 = (tail(t4) if pairp(t4) else None)
    return nth(3, t5)

# Extracts the block-name-to-index map used for fast CFG target lookups.
def xa_air_fn_blkidx(f):
    t1 = (tail(f) if pairp(f) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    t4 = (tail(t3) if pairp(t3) else None)
    t5 = (tail(t4) if pairp(t4) else None)
    t6 = (tail(t5) if pairp(t5) else None)
    return nth(3, t6)

# Extracts the function-level attribute list from an air-fn record.
def xa_air_fn_attrs(f):
    t1 = (tail(f) if pairp(f) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    t4 = (tail(t3) if pairp(t3) else None)
    t5 = (tail(t4) if pairp(t4) else None)
    t6 = (tail(t5) if pairp(t5) else None)
    t7 = (tail(t6) if pairp(t6) else None)
    return nth(3, t7)

# Block: (list 'air-blk id name params insts term attrs). Share the immutable empty attribute tail.
def xa_air_mk_blk(id, name, params, insts, term, attrs):
    return cons(
        sym("air-blk"),
        cons(
            id,
            cons(name, cons(params, cons(insts, cons(term, ([None] if (attrs is None) else [attrs])))))
        )
    )

# Extracts the numeric block index from an air-blk record.
def xa_air_blk_id(b):
    return nth(1, b)

# Extracts the label string from an air-blk record.
def xa_air_blk_name(b):
    return nth(2, b)

# Extracts the block-argument (SSA phi) parameter list from an air-blk record.
def xa_air_blk_params(b):
    return nth(3, b)

# Extracts the sequential air-inst instruction list from an air-blk record.
def xa_air_blk_insts(b):
    return nth(3, (tail(b) if pairp(b) else None))

# Extracts the terminating air-term record that ends a basic block.
def xa_air_blk_term(b):
    t1 = (tail(b) if pairp(b) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    return nth(3, t2)

# Extracts the block-level attribute list from an air-blk record.
def xa_air_blk_attrs(b):
    t1 = (tail(b) if pairp(b) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    return nth(3, t3)

# Inst: (list 'air-inst dsts op args facts src attrs). Reuse absent metadata tails.
def xa_air_mk_inst(dsts, op, args, facts, src, attrs):
    tail_2 = ([facts, src, attrs] if (not (attrs is None)) else (cons(facts, cons(src, [None])) if (not (src is None)) else (cons(facts, [None, None]) if (not (facts is None)) else [None, None, None])))
    return cons(sym("air-inst"), cons(dsts, cons(op, cons(args, tail_2))))

# Extracts the list of (name type) SSA destinations defined by an instruction.
def xa_air_inst_dsts(ins):
    return nth(1, ins)

# Extracts the operation mnemonic string from an air-inst record.
def xa_air_inst_op(ins):
    return nth(2, ins)

# Extracts the parsed operand list from an air-inst record.
def xa_air_inst_args(ins):
    return nth(3, ins)

# Extracts the refinement facts attached to an instruction's result.
def xa_air_inst_facts(ins):
    return nth(3, (tail(ins) if pairp(ins) else None))

# Extracts the optional source-location span tag from an air-inst record.
def xa_air_inst_src(ins):
    t1 = (tail(ins) if pairp(ins) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    return nth(3, t2)

# Extracts the trailing (key value) attribute alist from an air-inst record.
def xa_air_inst_attrs(ins):
    t1 = (tail(ins) if pairp(ins) else None)
    t2 = (tail(t1) if pairp(t1) else None)
    t3 = (tail(t2) if pairp(t2) else None)
    return nth(3, t3)

# Term: (list 'air-term op args src attrs). Reuse absent metadata tails.
def xa_air_mk_term(op, args, src, attrs):
    tail_2 = ([src, attrs] if (not (attrs is None)) else (cons(src, [None]) if (not (src is None)) else [None, None]))
    return cons(sym("air-term"), cons(op, cons(args, tail_2)))

# Extracts the terminator mnemonic string from an air-term record.
def xa_air_term_op(tm):
    return nth(1, tm)

# Extracts the parsed operand and branch-target list from an air-term record.
def xa_air_term_args(tm):
    return nth(2, tm)

# Extracts the optional source-location span tag from an air-term record.
def xa_air_term_src(tm):
    return nth(3, tm)

# Extracts the trailing (key value) attribute alist from an air-term record.
def xa_air_term_attrs(tm):
    return nth(3, (tail(tm) if pairp(tm) else None))

# Maximum object byte size (32 KiB) eligible for young-generation nursery allocation.
def xa_air_young_max() -> int:
    return 32768

# Maps each AIR scalar type name to its byte width (0 for b1, -1 if unknown).
def xa_air_scalar_type_bytes(ty: str) -> int:
    if al_equal(ty, "val"):
        return 8
    elif al_equal(ty, "i64"):
        return 8
    elif al_equal(ty, "f64"):
        return 8
    elif al_equal(ty, "ptr"):
        return 8
    elif al_equal(ty, "i32"):
        return 4
    elif al_equal(ty, "f32"):
        return 4
    elif al_equal(ty, "i16"):
        return 2
    elif al_equal(ty, "i8"):
        return 1
    elif al_equal(ty, "b1"):
        return 0
    else:
        return -1

# Tests whether a scalar type is a valid SIMD vector lane element (i8..i64, f32, f64).
def xa_air_vec_elem_type_p(ty: str) -> bool:
    return (
        al_equal(ty, "i64") or
        (
            al_equal(ty, "i32") or
            (al_equal(ty, "i16") or (al_equal(ty, "i8") or (al_equal(ty, "f64") or al_equal(ty, "f32"))))
        )
    )

# Validates that an AIR type is a known scalar or a (vec elem lanes) with 1..65536 lanes.
def xa_air_type_valid_p(ty) -> bool:
    if stringp(ty):
        return al_bool((xa_air_scalar_type_bytes(ty) >= 0))
    elif (pairp(ty) and
        al_equal(head(ty), sym("vec")) and
        pairp(tail(ty)) and
        pairp(tail(tail(ty))) and
        (tail(tail(tail(ty))) is None)):
        elem = nth(1, ty)
        lanes = nth(2, ty)
        return (
            (
                (numberp(lanes) and (al_bool((lanes >= 1)) and al_bool((lanes <= 65536))))
                if al_truthy(xa_air_vec_elem_type_p(elem))
                else None
            )
            if stringp(elem)
            else None
        )
    else:
        return None

# Checks structural equality between two normalized AIR scalar or vector types.
def xa_air_type_eq_p(t1, t2) -> bool:
    if (stringp(t1) and stringp(t2)):
        return al_equal(t1, t2)
    elif (pairp(t1) and pairp(t2) and al_equal(head(t1), sym("vec")) and al_equal(head(t2), sym("vec"))):
        return (al_equal(nth(1, t1), nth(1, t2)) and al_equal(nth(2, t1), nth(2, t2)))
    else:
        return None

# Computes the total storage size in bytes for a scalar or SIMD vector AIR type.
def xa_air_type_bytes(ty) -> int:
    if stringp(ty):
        b = xa_air_scalar_type_bytes(ty)
        if (b >= 0):
            return b
        else:
            return 0
    elif (pairp(ty) and
        al_equal(head(ty), sym("vec")) and
        pairp(tail(ty)) and
        pairp(tail(tail(ty))) and
        (tail(tail(tail(ty))) is None)):
        eb = (xa_air_scalar_type_bytes(nth(1, ty)) if stringp(nth(1, ty)) else -1)
        lanes = nth(2, ty)
        if ((eb > 0) and numberp(lanes) and (lanes >= 1) and (lanes <= 65536)):
            return (eb * lanes)
        else:
            return 0
    else:
        return 0

# Maps a canonical AIR effect name (read..noreturn) to its single-bit mask value.
def xa_air_eff_bit(name: str) -> int:
    if al_equal(name, "read"):
        return 1
    elif al_equal(name, "write"):
        return 2
    elif al_equal(name, "alloc"):
        return 4
    elif al_equal(name, "move"):
        return 8
    elif al_equal(name, "hp"):
        return 16
    elif al_equal(name, "trap"):
        return 32
    elif al_equal(name, "div"):
        return 64
    elif al_equal(name, "sync"):
        return 128
    elif al_equal(name, "noreturn"):
        return 256
    else:
        return 0

# Decodes a 9-bit effect bitmask into its canonical ordered list of effect names.
def xa_air_eff_names(mask) -> XaAirStrList:
    if ((not numberp(mask)) or (mask < 0) or (mask > 511)):
        return None
    else:
        e8 = (["noreturn"] if (not al_equal((mask & 256), 0)) else None)
        e7 = (cons("sync", e8) if (not al_equal((mask & 128), 0)) else e8)
        e6 = (cons("div", e7) if (not al_equal((mask & 64), 0)) else e7)
        e5 = (cons("trap", e6) if (not al_equal((mask & 32), 0)) else e6)
        e4 = (cons("hp", e5) if (not al_equal((mask & 16), 0)) else e5)
        e3 = (cons("move", e4) if (not al_equal((mask & 8), 0)) else e4)
        e2 = (cons("alloc", e3) if (not al_equal((mask & 4), 0)) else e3)
        e1 = (cons("write", e2) if (not al_equal((mask & 2), 0)) else e2)
        if (not al_equal((mask & 1), 0)):
            return cons("read", e1)
        else:
            return e1

# Maps a capability name (io, fs-ro, fs-rw, fs, net, ..., ffi) to its bitmask value.
def xa_air_cap_bit(name: str) -> int:
    if al_equal(name, "io"):
        return 1
    elif al_equal(name, "fs-ro"):
        return 2
    elif al_equal(name, "fs-rw"):
        return 4
    elif al_equal(name, "fs"):
        return 6
    elif al_equal(name, "net"):
        return 8
    elif al_equal(name, "exec"):
        return 16
    elif al_equal(name, "actors"):
        return 32
    elif al_equal(name, "jit"):
        return 64
    elif al_equal(name, "try"):
        return 128
    elif al_equal(name, "dyn"):
        return 256
    elif al_equal(name, "ffi"):
        return 512
    elif al_equal(name, "io+ffi"):
        return 513
    elif al_equal(name, "io+fs-ro"):
        return 3
    elif al_equal(name, "io+fs-rw"):
        return 5
    else:
        return 0

# Decodes a 10-bit capability bitmask (0..1023) into its canonical ordered list of capability names.
def xa_air_cap_names(mask) -> XaAirStrList:
    if ((not numberp(mask)) or (mask < 0) or (mask > 1023)):
        return None
    else:
        c9 = (["ffi"] if (not al_equal((mask & 512), 0)) else None)
        c8 = (cons("dyn", c9) if (not al_equal((mask & 256), 0)) else c9)
        c7 = (cons("try", c8) if (not al_equal((mask & 128), 0)) else c8)
        c6 = (cons("jit", c7) if (not al_equal((mask & 64), 0)) else c7)
        c5 = (cons("actors", c6) if (not al_equal((mask & 32), 0)) else c6)
        c4 = (cons("exec", c5) if (not al_equal((mask & 16), 0)) else c5)
        c3 = (cons("net", c4) if (not al_equal((mask & 8), 0)) else c4)
        c2 = (cons("fs-rw", c3) if (not al_equal((mask & 4), 0)) else c3)
        c1 = (cons("fs-ro", c2) if (not al_equal((mask & 2), 0)) else c2)
        if (not al_equal((mask & 1), 0)):
            return cons("io", c1)
        else:
            return c1

# Checks whether required capabilities are permitted, treating fs-rw as implying fs-ro.
def xa_air_cap_allowed_p(req, allowed) -> bool:
    if ((not numberp(req)) or
        (not numberp(allowed)) or
        (req < 0) or
        (req > 1023) or
        (allowed < 0) or
        (allowed > 1023)):
        return None
    else:
        eff = ((allowed | 2) if (not al_equal((allowed & 4), 0)) else allowed)
        return al_equal((req & eff), req)

# Named target capability-deny bitmasks derived directly from canonical capability bits (io=1..ffi=512).
def xa_tgt_cap_deny_ios() -> int:
    return (xa_air_cap_bit("exec") | xa_air_cap_bit("jit"))

# Return the Windows x64 denied capability bitmask (!jit until W^X JIT support is added).
def xa_tgt_cap_deny_win64() -> int:
    return xa_air_cap_bit("jit")

# Return the Android NDK denied capability bitmask (!exec | !jit): app sandboxes forbid exec and W^X JIT pages, while
# actors run on Bionic pthreads (stock OS-thread actors and the --acr epoll green-actor runtime).
def xa_tgt_cap_deny_android() -> int:
    return (xa_air_cap_bit("exec") | xa_air_cap_bit("jit"))

# Reject capabilities without a runtime implementation on browser wasm32.
def xa_tgt_cap_deny_wasm_unknown() -> int:
    return (xa_air_cap_bit("try") | (xa_air_cap_bit("fs-ro") | (xa_air_cap_bit("fs-rw") | (xa_air_cap_bit("net") | (xa_air_cap_bit("exec") | (xa_air_cap_bit("actors") | xa_air_cap_bit("jit")))))))

# WASI implements stdio and clocks but not filesystem access or xa-try, so use the same deny mask.
def xa_tgt_cap_deny_wasm_wasi() -> int:
    return xa_tgt_cap_deny_wasm_unknown()

# Lookup canonical target descriptor (name isa os obj-fmt sym-pfx macho-plat caps-deny impl-chain) or nil.
def xa_tgt_lookup(raw_name):
    if (not stringp(raw_name)):
        return None
    else:
        s = string_downcase(raw_name)
        if (al_equal(s, "x86-64-linux") or al_equal(s, "x86_64-linux") or al_equal(s, "x86-64")):
            return [
                "x86-64-linux",
                "x86-64",
                "linux",
                "elf64",
                "",
                0,
                0,
                ["x86-64-linux", "linux-glibc", "linux", "linux-kernel", "x86-64", "portable"]
            ]
        elif (al_equal(s, "aarch64-linux") or al_equal(s, "arm64-linux") or al_equal(s, "aarch64")):
            return [
                "aarch64-linux",
                "aarch64",
                "linux",
                "elf64",
                "",
                0,
                0,
                ["aarch64-linux", "linux-glibc", "linux", "linux-kernel", "aarch64", "portable"]
            ]
        elif (al_equal(s, "aarch64-apple-darwin") or
            al_equal(s, "arm64-apple-darwin") or
            al_equal(s, "arm64-macos")):
            return [
                "aarch64-apple-darwin",
                "aarch64",
                "darwin",
                "macho64",
                "_",
                1,
                0,
                ["aarch64-apple-darwin", "darwin", "apple", "aarch64", "portable"]
            ]
        elif (al_equal(s, "aarch64-apple-ios") or al_equal(s, "arm64-ios")):
            return [
                "aarch64-apple-ios",
                "aarch64",
                "ios",
                "macho64",
                "_",
                2,
                xa_tgt_cap_deny_ios(),
                ["aarch64-apple-ios", "ios", "apple", "aarch64", "portable"]
            ]
        elif (al_equal(s, "aarch64-apple-ios-sim") or al_equal(s, "arm64-ios-sim")):
            return [
                "aarch64-apple-ios-sim",
                "aarch64",
                "ios-sim",
                "macho64",
                "_",
                7,
                xa_tgt_cap_deny_ios(),
                ["aarch64-apple-ios-sim", "ios-sim", "ios", "apple", "aarch64", "portable"]
            ]
        elif (al_equal(s, "aarch64-linux-android") or
            al_equal(s, "arm64-android") or
            al_equal(s, "android-arm64")):
            return [
                "aarch64-linux-android",
                "aarch64",
                "android",
                "elf64",
                "",
                0,
                xa_tgt_cap_deny_android(),
                ["aarch64-linux-android", "android", "linux-kernel", "aarch64", "portable"]
            ]
        elif (al_equal(s, "x86-64-linux-android") or
            al_equal(s, "x86_64-linux-android") or
            al_equal(s, "android-x64")):
            return [
                "x86-64-linux-android",
                "x86-64",
                "android",
                "elf64",
                "",
                0,
                xa_tgt_cap_deny_android(),
                ["x86-64-linux-android", "android", "linux-kernel", "x86-64", "portable"]
            ]
        elif (al_equal(s, "x86-64-pc-windows-msvc") or
            al_equal(s, "x86_64-pc-windows-msvc") or
            al_equal(s, "x86-64-windows") or
            al_equal(s, "win64")):
            return [
                "x86-64-pc-windows-msvc",
                "x86-64",
                "windows",
                "coff64",
                "",
                0,
                xa_tgt_cap_deny_win64(),
                ["x86-64-pc-windows-msvc", "windows", "x86-64", "portable"]
            ]
        elif (al_equal(s, "wasm32-unknown-unknown") or al_equal(s, "wasm32") or al_equal(s, "wasm32-web")):
            return [
                "wasm32-unknown-unknown",
                "wasm32",
                "wasm",
                "wasm32",
                "",
                0,
                xa_tgt_cap_deny_wasm_unknown(),
                ["wasm32-unknown-unknown", "wasm32", "portable"]
            ]
        elif (al_equal(s, "wasm32-wasi") or al_equal(s, "wasm32-wasip1")):
            return [
                "wasm32-wasi",
                "wasm32",
                "wasi",
                "wasm32",
                "",
                0,
                xa_tgt_cap_deny_wasm_wasi(),
                ["wasm32-wasi", "wasi", "wasm32", "portable"]
            ]
        else:
            return None

# Return the canonical triple name string of a target descriptor.
def xa_tgt_name(td):
    return nth(0, td)

# Return the ISA string ("x86-64", "aarch64", or "wasm32") of a target descriptor.
def xa_tgt_isa(td):
    return nth(1, td)

# Return the OS string ("linux", "darwin", "ios", "ios-sim", "android", "windows", "wasm", or "wasi").
def xa_tgt_os(td):
    return nth(2, td)

# Return the object format string ("elf64", "macho64", "coff64", or "wasm32") of a target descriptor.
def xa_tgt_obj_fmt(td):
    return nth(3, td)

# Return the C symbol prefix string ("" on Linux/Android/Win64/Wasm32, "_" on Apple).
def xa_tgt_sym_pfx(td):
    return nth(4, td)

# Return the Mach-O LC_BUILD_VERSION platform ID (0 non-Apple, 1 macOS, 2 iOS, 7 iOS-sim).
def xa_tgt_macho_plat(td):
    return nth(5, td)

# Return the bitmask of capabilities denied at compile time on this target.
def xa_tgt_caps_deny(td):
    return nth(6, td)

# Return the ordered (impl ...) fallback key chain for this target descriptor.
def xa_tgt_impl_chain(td):
    return nth(7, td)

# Return true when target descriptor represents any Apple OS (macOS, iOS, or iOS Simulator).
def xa_tgt_apple_p(td):
    return al_equal(nth(3, td), "macho64")

# Return true when target descriptor represents macOS (aarch64-apple-darwin).
def xa_tgt_darwin_p(td):
    return al_equal(nth(2, td), "darwin")

# Return true when target descriptor represents iOS device or iOS Simulator.
def xa_tgt_ios_p(td):
    return (al_equal(nth(2, td), "ios") or al_equal(nth(2, td), "ios-sim"))

# Return true when target descriptor represents pure GNU/static Linux (x86-64 or AArch64).
def xa_tgt_linux_p(td):
    return al_equal(nth(2, td), "linux")

# Return true when target descriptor represents Android NDK (aarch64 or x86-64).
def xa_tgt_android_p(td):
    return al_equal(nth(2, td), "android")

# Return true when target descriptor uses the Linux kernel ABI (Linux or Android).
def xa_tgt_linux_kernel_p(td):
    return al_or(xa_tgt_linux_p(td), lambda: xa_tgt_android_p(td))

# Return true when target descriptor represents Windows x64.
def xa_tgt_windows_p(td):
    return al_equal(nth(2, td), "windows")

# Return true when target descriptor uses the Windows x64 ABI.
def xa_tgt_win64_abi_p(td):
    return (xa_tgt_windows_p(td) if al_truthy(xa_tgt_x64_p(td)) else None)

# Return true when x86-64 target pins r15 as TC instead of gs: (Windows x64 and x86-64 Android).
def xa_tgt_tc_r15_p(td):
    return al_or(
        xa_tgt_win64_abi_p(td),
        lambda: (xa_tgt_android_p(td) if al_truthy(xa_tgt_x64_p(td)) else None)
    )

# Return true when target descriptor uses the WebAssembly 32-bit ISA.
def xa_tgt_wasm_p(td):
    return al_equal(nth(1, td), "wasm32")

# Return true when target descriptor represents WASI Preview 1 (wasm32-wasi).
def xa_tgt_wasi_p(td):
    return al_equal(nth(2, td), "wasi")

# Return true when target descriptor emits ELF64 relocatable objects.
def xa_tgt_elf_p(td):
    return al_equal(nth(3, td), "elf64")

# Return true when target descriptor emits PE/COFF x86-64 relocatable objects.
def xa_tgt_coff_p(td):
    return al_equal(nth(3, td), "coff64")

# Return true when target descriptor uses the x86-64 ISA.
def xa_tgt_x64_p(td):
    return al_equal(nth(1, td), "x86-64")

# Return true when target descriptor uses the AArch64 ISA.
def xa_tgt_a64_p(td):
    return al_equal(nth(1, td), "aarch64")

# Validates that a trap reason name belongs to the fixed set of AIR runtime traps.
def xa_air_trap_valid_p(name: str) -> bool:
    return (
        al_equal(name, "type") or
        (
            al_equal(name, "pair") or
            (
                al_equal(name, "int") or
                (
                    al_equal(name, "i64") or
                    (
                        al_equal(name, "bounds") or
                        (
                            al_equal(name, "div0") or
                            (
                                al_equal(name, "arity") or
                                (
                                    al_equal(name, "overflow") or
                                    (
                                        al_equal(name, "cap") or
                                        (
                                            al_equal(name, "stack") or
                                            (al_equal(name, "fuel") or (al_equal(name, "oom") or al_equal(name, "user")))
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

# Validates that an atomic memory ordering is one of rlx, acq, rel, acqrel, or sc.
def xa_air_ord_valid_p(name) -> bool:
    return (
        al_equal(name, "rlx") or
        (
            al_equal(name, "acq") or
            (al_equal(name, "rel") or (al_equal(name, "acqrel") or al_equal(name, "sc")))
        )
    )

# Returns (list kind-num tag min-off max-off var-size-p) or nil
def xa_air_kind_info_lo(name):
    if al_equal(name, "bigint"):
        return [48, 6, -6, -1, True]
    elif al_equal(name, "cell"):
        return [40, 5, -5, 3, None]
    elif al_equal(name, "closure"):
        return [32, 4, -4, -1, True]
    elif al_equal(name, "f32-vec"):
        return [88, 5, -5, -1, True]
    elif al_equal(name, "f64"):
        return [216, 5, -5, 3, None]
    elif al_equal(name, "f64-vec"):
        return [56, 5, -5, -1, True]
    elif al_equal(name, "future"):
        return [176, 5, -5, 11, None]
    elif al_equal(name, "hnode"):
        return [232, 5, -5, -1, True]
    elif al_equal(name, "i32-vec"):
        return [184, 5, -5, -1, True]
    elif al_equal(name, "i64-vec"):
        return [136, 5, -5, -1, True]
    elif al_equal(name, "map"):
        return [168, 5, -5, 11, None]
    else:
        return None

# Upper lookup partition (pair..vec) mapping heap header kinds to (kind-num tag min-off max-off var-size-p).
def xa_air_kind_info_hi(name):
    if al_equal(name, "pair"):
        return [8, 1, -1, 15, None]
    elif al_equal(name, "pid"):
        return [72, 5, -5, 3, None]
    elif al_equal(name, "raw-f64-struct"):
        return [120, 5, -5, -1, True]
    elif al_equal(name, "raw-i64-struct"):
        return [152, 5, -5, -1, True]
    elif al_equal(name, "slice"):
        return [200, 5, -5, 19, None]
    elif al_equal(name, "strbuf"):
        return [208, 5, -5, -1, True]
    elif al_equal(name, "string"):
        return [16, 2, -2, -1, True]
    elif al_equal(name, "symbol"):
        return [24, 3, -3, 21, None]
    elif al_equal(name, "u8-vec"):
        return [248, 5, -5, -1, True]
    elif al_equal(name, "vec"):
        return [104, 5, -5, -1, True]
    else:
        return None

# Dispatches heap object header kind metadata lookup across the split alphabetical tables.
def xa_air_kind_info(name):
    if ((not stringp(name)) or al_num_eq(al_len(name), 0)):
        return None
    elif (al_at(name, 0) < 112):
        return xa_air_kind_info_lo(name)
    else:
        return xa_air_kind_info_hi(name)

# Returns (list off scanned-p) or nil
def xa_air_tc_slot_info_lo(name):
    if al_equal(name, "arena-base"):
        return [65488, None]
    elif al_equal(name, "arena-depth"):
        return [65496, None]
    elif al_equal(name, "arena-stack"):
        return [63424, None]
    elif al_equal(name, "base"):
        return [0, None]
    elif al_equal(name, "caps-mask"):
        return [496, None]
    elif al_equal(name, "catch-records"):
        return [8704, None]
    elif al_equal(name, "catch-top"):
        return [208, None]
    elif al_equal(name, "efw"):
        return [66560, None]
    elif al_equal(name, "equal-depth"):
        return [440, None]
    elif al_equal(name, "errbuf"):
        return [65536, None]
    elif al_equal(name, "extra-argc"):
        return [200, None]
    elif al_equal(name, "extra-args"):
        return [512, True]
    elif al_equal(name, "ffi-cleanup-top"):
        return [70064, None]
    elif al_equal(name, "ffi-depth"):
        return [70040, None]
    elif al_equal(name, "ffi-host-gs"):
        return [70032, None]
    elif al_equal(name, "ffi-last-err"):
        return [70048, None]
    elif al_equal(name, "ffi-saved-fp"):
        return [70056, None]
    elif al_equal(name, "ffi-saved-hl"):
        return [70024, None]
    elif al_equal(name, "ffi-saved-hp"):
        return [70016, None]
    elif al_equal(name, "ffi-tramp-prev"):
        return [70072, None]
    elif al_equal(name, "fmt-depth"):
        return [448, None]
    elif al_equal(name, "gc-bytes-alloc"):
        return [160, None]
    elif al_equal(name, "gc-bytes-live"):
        return [168, None]
    elif al_equal(name, "gc-major-cnt"):
        return [152, None]
    elif al_equal(name, "gc-minor-cnt"):
        return [144, None]
    else:
        return None

# Middle lookup partition (is-major..old-start) mapping TC slot names to (offset scanned-p).
def xa_air_tc_slot_info_mid(name):
    if al_equal(name, "is-major"):
        return [96, None]
    elif al_equal(name, "jit-chain"):
        return [400, True]
    elif al_equal(name, "jit-roots"):
        return [280, True]
    elif al_equal(name, "mv-count"):
        return [216, None]
    elif al_equal(name, "mv-marker"):
        return [224, None]
    elif al_equal(name, "mv-roots"):
        return [232, True]
    elif al_equal(name, "non-main"):
        return [272, None]
    elif al_equal(name, "nursery-end"):
        return [24, None]
    elif al_equal(name, "nursery-size"):
        return [32, None]
    elif al_equal(name, "nursery-start"):
        return [16, None]
    elif al_equal(name, "old-alt-end"):
        return [72, None]
    elif al_equal(name, "old-alt-start"):
        return [64, None]
    elif al_equal(name, "old-bump"):
        return [56, None]
    elif al_equal(name, "old-end"):
        return [48, None]
    elif al_equal(name, "old-start"):
        return [40, None]
    else:
        return None

# Upper lookup partition (remset-buf..weak-sym-head) mapping TC slot names to (offset scanned-p).
def xa_air_tc_slot_info_hi(name):
    if al_equal(name, "remset-buf"):
        return [120, None]
    elif al_equal(name, "remset-cap"):
        return [136, None]
    elif al_equal(name, "remset-count"):
        return [128, None]
    elif al_equal(name, "root-stash"):
        return [65480, True]
    elif al_equal(name, "sandbox"):
        return [320, None]
    elif al_equal(name, "sb-stack-limit"):
        return [65472, None]
    elif al_equal(name, "semi-size"):
        return [80, None]
    elif al_equal(name, "stack-limit"):
        return [504, None]
    elif al_equal(name, "thread-kind"):
        return [8, None]
    elif al_equal(name, "weak-sym-dirty"):
        return [112, None]
    elif al_equal(name, "weak-sym-head"):
        return [104, None]
    else:
        return None

# Dispatches thread-context (TC) slot metadata lookup by first character across three partitions.
def xa_air_tc_slot_info(name):
    if ((not stringp(name)) or al_num_eq(al_len(name), 0)):
        return None
    else:
        c0 = al_at(name, 0)
        if (c0 < 105):
            return xa_air_tc_slot_info_lo(name)
        elif (c0 < 114):
            return xa_air_tc_slot_info_mid(name)
        else:
            return xa_air_tc_slot_info_hi(name)

# Identifies the small set of TC slots accessible to non-privileged AIR code (extra-args and mv slots).
def xa_air_tc_slot_public_p(slot):
    return (
        al_equal(slot, "extra-args") or
        (
            al_equal(slot, "mv-roots") or
            (al_equal(slot, "extra-argc") or (al_equal(slot, "mv-count") or al_equal(slot, "mv-marker")))
        )
    )

# Returns the 64-bit word count of a named TC slot for bounds-checking indexed TC accesses.
def xa_air_tc_slot_qwords(slot):
    if al_equal(slot, "mv-roots"):
        return 4
    elif al_equal(slot, "extra-args"):
        return 1024
    elif al_equal(slot, "jit-roots"):
        return 2
    elif al_equal(slot, "sandbox"):
        return 10
    elif al_equal(slot, "catch-records"):
        return 6836
    elif al_equal(slot, "arena-stack"):
        return 256
    elif al_equal(slot, "errbuf"):
        return 128
    elif al_equal(slot, "efw"):
        return 8
    elif (not (xa_air_tc_slot_info(slot) is None)):
        return 1
    else:
        return 0

# Validates an atomic or structured AIR refinement fact (fix, kind, tag, range, len-of, etc.).
def xa_air_fact_valid_p(f):
    if stringp(f):
        return (
            al_equal(f, "fix") or
            (
                al_equal(f, "nonzero") or
                (
                    al_equal(f, "immutable") or
                    (al_equal(f, "unique") or (al_equal(f, "young") or al_equal(f, "noescape")))
                )
            )
        )
    elif (pairp(f) and al_truthy(xa_air_proper_list_p(f))):
        hd = head(f)
        n = xa_list_len(f)
        if (al_equal(hd, "kind") and al_equal(n, 2)):
            return (stringp(nth(1, f)) and al_bool((not (xa_air_kind_info(nth(1, f)) is None))))
        elif (al_equal(hd, "tag") and al_equal(n, 2)):
            tg = nth(1, f)
            return (numberp(tg) and (al_bool((tg >= 0)) and al_bool((tg <= 7))))
        elif (al_equal(hd, "range") and al_equal(n, 3)):
            lo = nth(1, f)
            hi = nth(2, f)
            return (numberp(lo) and (numberp(hi) and al_bool((lo <= hi))))
        elif (al_equal(hd, "len-of") and al_equal(n, 2)):
            return (stringp(nth(1, f)) and al_bool((al_len(nth(1, f)) > 0)))
        else:
            return None
    else:
        return None

# Tests whether a valid AIR fact is dynamically checkable at runtime vs. static ownership metadata.
def xa_air_fact_dyn_p(f):
    if (not al_truthy(xa_air_fact_valid_p(f))):
        return None
    elif stringp(f):
        return (al_equal(f, "fix") or al_equal(f, "nonzero"))
    else:
        return True

# Operation metadata table for AIR-H fixnum arithmetic, bitwise, and comparison ops (h.fx.*).
def xa_air_op_info_h_fx(op):
    if al_equal(op, "h.fx.add"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.sub"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.mul"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.div"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.mod"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.and"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.or"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.xor"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.shl"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.shr"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.eq"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.lt"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.le"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.gt"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.fx.ge"):
        return ["h", "op", 2, 2, 32, 0]
    else:
        return None

# Operation metadata table for AIR-H h.c* ops (constants, checks, pairs, closures, catches, cases).
def xa_air_op_info_h_c(op):
    if al_equal(op, "h.const"):
        return ["h", "op", 1, 1, 0, 0]
    elif al_equal(op, "h.check"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.cons"):
        return ["h", "op", 2, 2, 28, 17]
    elif al_equal(op, "h.car"):
        return ["h", "op", 1, 1, 33, 16]
    elif al_equal(op, "h.cdr"):
        return ["h", "op", 1, 1, 33, 16]
    elif al_equal(op, "h.clo.new"):
        return ["h", "op", 1, -1, 28, 17]
    elif al_equal(op, "h.catch.enter"):
        return ["h", "op", 1, 1, 56, 128]
    elif al_equal(op, "h.catch.exit"):
        return ["h", "op", 0, -1, 24, 273]
    elif al_equal(op, "h.catch-ret"):
        return ["h", "term", 0, -1, 280, 17]
    elif al_equal(op, "h.case"):
        return ["h", "op", 2, -1, 32, 0]
    else:
        return None

# Operation metadata table for AIR-H h.a*..h.m* ops (generic arithmetic, arenas, f64 box, maps, mv-call).
def xa_air_op_info_h_am(op):
    if al_equal(op, "h.add"):
        return ["h", "op", 2, 2, 60, 17]
    elif al_equal(op, "h.arena.enter"):
        return ["h", "op", 0, 0, 48, 32]
    elif al_equal(op, "h.arena.exit"):
        return ["h", "op", 1, -1, 60, 65]
    elif al_equal(op, "h.div"):
        return ["h", "op", 2, 2, 60, 17]
    elif al_equal(op, "h.eq"):
        return ["h", "op", 2, 2, 0, 0]
    elif al_equal(op, "h.equal"):
        return ["h", "op", 2, 2, 1, 16]
    elif al_equal(op, "h.f64.box"):
        return ["h", "op", 1, 1, 28, 17]
    elif al_equal(op, "h.f64.unbox"):
        return ["h", "op", 1, 1, 32, 0]
    elif al_equal(op, "h.fuel"):
        return ["h", "op", 0, 1, 32, 16]
    elif al_equal(op, "h.ge"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.gt"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.is"):
        return ["h", "op", 2, 2, 0, 0]
    elif al_equal(op, "h.le"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.lt"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.mul"):
        return ["h", "op", 2, 2, 60, 17]
    elif al_equal(op, "h.mod"):
        return ["h", "op", 2, 2, 60, 17]
    elif al_equal(op, "h.map.get"):
        return ["h", "op", 2, 2, 33, 16]
    elif al_equal(op, "h.map.put"):
        return ["h", "op", 3, 3, 60, 17]
    elif al_equal(op, "h.map.put.reuse"):
        return ["h", "op", 3, 3, 62, 19]
    elif al_equal(op, "h.mv.call"):
        return ["h", "op", 1, -1, 127, 17]
    else:
        return None

# Operation metadata table for AIR-H h.n*..h.z* ops (predicates, refinement, strings, structs, vectors).
def xa_air_op_info_h_nz(op):
    if al_equal(op, "h.null?"):
        return ["h", "op", 1, 1, 0, 0]
    elif al_equal(op, "h.num.eq"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.ne"):
        return ["h", "op", 2, 2, 0, 0]
    elif al_equal(op, "h.refine"):
        return ["h", "op", 2, 2, 0, 4]
    elif al_equal(op, "h.rev.reuse"):
        return ["h", "op", 1, 2, 62, 19]
    elif al_equal(op, "h.sub"):
        return ["h", "op", 2, 2, 60, 17]
    elif al_equal(op, "h.str.len"):
        return ["h", "op", 1, 1, 32, 0]
    elif al_equal(op, "h.str.byte"):
        return ["h", "op", 2, 2, 32, 0]
    elif al_equal(op, "h.str.cat"):
        return ["h", "op", 2, -1, 60, 17]
    elif al_equal(op, "h.struct.new"):
        return ["h", "op", 1, -1, 60, 17]
    elif al_equal(op, "h.struct.get"):
        return ["h", "op", 2, 3, 32, 0]
    elif al_equal(op, "h.vec.new"):
        return ["h", "op", 0, -1, 60, 17]
    elif al_equal(op, "h.vec.ref"):
        return ["h", "op", 2, 2, 33, 16]
    elif al_equal(op, "h.vec.len"):
        return ["h", "op", 1, 1, 32, 0]
    elif al_equal(op, "h.vec.set"):
        return ["h", "op", 3, 3, 60, 17]
    elif al_equal(op, "h.vec.set.reuse"):
        return ["h", "op", 3, 3, 62, 19]
    else:
        return None

# Dispatches AIR-H operation descriptor lookup by prefix character to keep Stage-0 cond chains shallow.
def xa_air_op_info_h(op):
    if ((al_len(op) < 3) or (not al_num_eq(al_at(op, 1), 46))):
        return None
    else:
        c2 = al_at(op, 2)
        if al_num_eq(c2, 99):
            return xa_air_op_info_h_c(op)
        elif al_num_eq(c2, 102):
            if ((al_len(op) >= 4) and al_num_eq(al_at(op, 3), 120)):
                return xa_air_op_info_h_fx(op)
            else:
                return xa_air_op_info_h_am(op)
        elif (c2 <= 109):
            return xa_air_op_info_h_am(op)
        else:
            return xa_air_op_info_h_nz(op)

# Operation metadata table for AIR-L l.a*..l.e* ops (integer arithmetic, alloc, bitcasts, CAS, casts).
def xa_air_op_info_l_ae(op):
    if al_equal(op, "l.add"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.add.ovf"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.add.c"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.and"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.alloc"):
        return ["l", "op", 2, 2, 28, 17]
    elif al_equal(op, "l.alloc.fill"):
        return ["l", "op", 3, 3, 28, 17]
    elif al_equal(op, "l.addr"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.alloca"):
        return ["l", "op", 1, 1, 0, 1024]
    elif al_equal(op, "l.bitcast"):
        return ["l", "op", 1, 2, 0, 0]
    elif al_equal(op, "l.bswap"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.cas"):
        return ["l", "op", 5, 5, 131, 24]
    elif al_equal(op, "l.clz"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.ctz"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.cycles"):
        return ["l", "op", 0, 0, 129, 528]
    elif al_equal(op, "l.clo.self"):
        return ["l", "op", 0, 0, 0, 0]
    elif al_equal(op, "l.cpu.has"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.cvt.i64.f64"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.cvt.f64.i64"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.cvt.f32.f64"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.cvt.f64.f32"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.eq"):
        return ["l", "op", 2, 2, 0, 0]
    else:
        return None

# Operation metadata table for AIR-L l.f*..l.l* ops (floats, fences, heap/frame pointers, loads).
def xa_air_op_info_l_fl(op):
    if al_equal(op, "l.fadd"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.fsub"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.fmul"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.fdiv"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.fsqrt"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.fma"):
        return ["l", "op", 3, 3, 0, 0]
    elif al_equal(op, "l.fcmp"):
        return ["l", "op", 2, 3, 0, 0]
    elif al_equal(op, "l.fence"):
        return ["l", "op", 0, 1, 128, 24]
    elif al_equal(op, "l.fp.get"):
        return ["l", "op", 0, 0, 1, 1040]
    elif al_equal(op, "l.fix.word"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.ge"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.gt"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.hp.get"):
        return ["l", "op", 0, 0, 1, 1040]
    elif al_equal(op, "l.hp.set"):
        return ["l", "op", 1, 1, 16, 1040]
    elif al_equal(op, "l.hl.get"):
        return ["l", "op", 0, 0, 1, 1040]
    elif al_equal(op, "l.hl.set"):
        return ["l", "op", 1, 1, 16, 1040]
    elif al_equal(op, "l.i64.to.ptr"):
        return ["l", "op", 1, 1, 0, 1024]
    elif al_equal(op, "l.icache.flush"):
        return ["l", "op", 2, 2, 128, 1024]
    elif al_equal(op, "l.le"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.lt"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.load"):
        return ["l", "op", 3, 3, 1, 16]
    elif al_equal(op, "l.load.imm"):
        return ["l", "op", 3, 3, 0, 0]
    elif al_equal(op, "l.load.vol"):
        return ["l", "op", 3, 3, 129, 528]
    elif al_equal(op, "l.loadx"):
        return ["l", "op", 4, 5, 1, 16]
    elif al_equal(op, "l.load.acq"):
        return ["l", "op", 3, 3, 129, 24]
    elif al_equal(op, "l.load.sc"):
        return ["l", "op", 3, 3, 129, 24]
    else:
        return None

# Operation metadata table for AIR-L l.m*..l.p* ops (memcpy/memset, multiply, bitwise, raw pointer math).
def xa_air_op_info_l_mp(op):
    if al_equal(op, "l.memcpy"):
        return ["l", "op", 3, 3, 3, 16]
    elif al_equal(op, "l.memset"):
        return ["l", "op", 3, 3, 2, 16]
    elif al_equal(op, "l.mul"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.mul.ovf"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.mulh"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.ne"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.neg"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.not"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.or"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.popcnt"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.ptr.to.i64"):
        return ["l", "op", 1, 1, 0, 1024]
    elif al_equal(op, "l.ptr.add"):
        return ["l", "op", 2, 2, 0, 1024]
    else:
        return None

# Operation metadata table for AIR-L l.r*..l.s* ops (shifts, signed div/rem, select, stores, syscalls).
def xa_air_op_info_l_rs(op):
    if al_equal(op, "l.rotr32"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.sar"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.sdiv"):
        return ["l", "op", 2, 2, 32, 0]
    elif al_equal(op, "l.select"):
        return ["l", "op", 3, 3, 0, 0]
    elif al_equal(op, "l.sext"):
        return ["l", "op", 1, 2, 0, 0]
    elif al_equal(op, "l.shl"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.shr"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.spin-hint"):
        return ["l", "op", 0, 0, 128, 24]
    elif al_equal(op, "l.srem"):
        return ["l", "op", 2, 2, 32, 0]
    elif al_equal(op, "l.store"):
        return ["l", "op", 4, 4, 2, 16]
    elif al_equal(op, "l.storex"):
        return ["l", "op", 5, 6, 2, 16]
    elif al_equal(op, "l.store.wb"):
        return ["l", "op", 3, 4, 2, 16]
    elif al_equal(op, "l.store.rel"):
        return ["l", "op", 4, 4, 130, 24]
    elif al_equal(op, "l.store.sc"):
        return ["l", "op", 4, 4, 130, 24]
    elif al_equal(op, "l.sub"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.sub.ovf"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.sub.c"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.sym.addr"):
        return ["l", "op", 1, 1, 0, 1024]
    elif al_equal(op, "l.sys"):
        return ["l", "op", 1, 7, 227, 16]
    else:
        return None

# Operation metadata table for AIR-L l.t*..l.z* ops (tagging, TC access, unsigned div/rem, atomics, casts).
def xa_air_op_info_l_tz(op):
    if al_equal(op, "l.tag"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.tc.load"):
        return ["l", "op", 1, 3, 1, 16]
    elif al_equal(op, "l.tc.store"):
        return ["l", "op", 2, 4, 2, 16]
    elif al_equal(op, "l.trunc"):
        return ["l", "op", 1, 2, 0, 0]
    elif al_equal(op, "l.udiv"):
        return ["l", "op", 2, 2, 32, 0]
    elif al_equal(op, "l.uge"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.ugt"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.ule"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.ult"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.umulh"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.urem"):
        return ["l", "op", 2, 2, 32, 0]
    elif al_equal(op, "l.val.bits"):
        return ["l", "op", 1, 1, 0, 0]
    elif al_equal(op, "l.val.from.i64"):
        return ["l", "op", 1, 1, 0, 1024]
    elif al_equal(op, "l.xadd"):
        return ["l", "op", 4, 4, 131, 24]
    elif al_equal(op, "l.xchg"):
        return ["l", "op", 4, 4, 131, 24]
    elif al_equal(op, "l.xor"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "l.zext"):
        return ["l", "op", 1, 2, 0, 0]
    else:
        return None

# Dispatches AIR-L operation descriptor lookup across the five alphabetical sub-tables.
def xa_air_op_info_l(op):
    if ((al_len(op) < 3) or (not al_num_eq(al_at(op, 1), 46))):
        return None
    else:
        c2 = al_at(op, 2)
        if (c2 <= 101):
            return xa_air_op_info_l_ae(op)
        elif (c2 <= 108):
            return xa_air_op_info_l_fl(op)
        elif (c2 <= 112):
            return xa_air_op_info_l_mp(op)
        elif (c2 <= 115):
            return xa_air_op_info_l_rs(op)
        else:
            return xa_air_op_info_l_tz(op)

# Operation metadata table for AIR-L SIMD vector ops (v.*). `v.widen` widens the low lanes of a vector to
# double-width lanes (f32 -> f64 exactly, i32 -> i64 sign-extended); `v.or` is the lane-wise bitwise OR; `v.extract` reads lane k (scalar type) or the k-th narrower sub-vector (vector type);
# `v.zeroupper` marks the end of a 256-bit region (x86-64 `vzeroupper`, a no-op elsewhere).
def xa_air_op_info_v(op):
    if al_equal(op, "v.load"):
        return ["l", "op", 3, 3, 1, 16]
    elif al_equal(op, "v.store"):
        return ["l", "op", 4, 4, 2, 16]
    elif al_equal(op, "v.add"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "v.mul"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "v.or"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "v.fma"):
        return ["l", "op", 3, 3, 0, 0]
    elif al_equal(op, "v.broadcast"):
        return ["l", "op", 1, 2, 0, 0]
    elif al_equal(op, "v.cmpeq"):
        return ["l", "op", 2, 2, 0, 0]
    elif al_equal(op, "v.movemask"):
        return ["l", "op", 1, 2, 0, 0]
    elif al_equal(op, "v.reduce"):
        return ["l", "op", 1, 3, 0, 0]
    elif al_equal(op, "v.widen"):
        return ["l", "op", 1, 2, 0, 0]
    elif al_equal(op, "v.extract"):
        return ["l", "op", 3, 3, 0, 0]
    elif al_equal(op, "v.zeroupper"):
        return ["l", "op", 0, 0, 128, 0]
    else:
        return None

# Operation metadata table for direct, unboxed, closure, runtime, and external C call instructions.
def xa_air_op_info_call(op):
    if al_equal(op, "call"):
        return ["both", "op", 1, -1, 127, 17]
    elif al_equal(op, "call.u"):
        return ["both", "op", 1, -1, 127, 17]
    elif al_equal(op, "call.clo"):
        return ["both", "op", 1, -1, 127, 17]
    elif al_equal(op, "call.rt"):
        return ["both", "op", 1, -1, 127, 17]
    elif al_equal(op, "call.ext"):
        return ["l", "op", 2, -1, 127, 1041]
    elif al_equal(op, "call.ext.raw"):
        return ["l", "op", 2, -1, 35, 1040]
    else:
        return None

# Operation metadata table for all AIR block terminators (jump, br, switch, ret, tailcalls, trap, etc.).
def xa_air_op_info_term(op):
    if al_equal(op, "jump"):
        return ["both", "term", 1, -1, 0, 0]
    elif al_equal(op, "br"):
        return ["both", "term", 3, 3, 0, 0]
    elif al_equal(op, "switch"):
        return ["both", "term", 2, -1, 0, 0]
    elif al_equal(op, "ret"):
        return ["both", "term", 0, -1, 0, 0]
    elif al_equal(op, "tailcall"):
        return ["both", "term", 1, -1, 127, 16]
    elif al_equal(op, "tailcall.u"):
        return ["both", "term", 1, -1, 127, 16]
    elif al_equal(op, "tailcall.clo"):
        return ["both", "term", 1, -1, 127, 16]
    elif al_equal(op, "tailcall.rt"):
        return ["both", "term", 1, -1, 127, 16]
    elif al_equal(op, "h.catch-ret"):
        return ["h", "term", 0, -1, 280, 17]
    elif al_equal(op, "trap"):
        return ["both", "term", 1, -1, 288, 16]
    elif al_equal(op, "unreachable"):
        return ["both", "term", 0, 0, 256, 0]
    else:
        return None

# Top-level operation table lookup returning (level cat min-args max-args eff-mask flags) for any opcode.
def xa_air_op_info(op):
    if ((not stringp(op)) or al_num_eq(al_len(op), 0)):
        return None
    else:
        c0 = al_at(op, 0)
        if al_num_eq(c0, 104):
            return xa_air_op_info_h(op)
        elif al_num_eq(c0, 108):
            return xa_air_op_info_l(op)
        elif al_num_eq(c0, 118):
            return xa_air_op_info_v(op)
        elif al_num_eq(c0, 99):
            return xa_air_op_info_call(op)
        else:
            return xa_air_op_info_term(op)

# Parses an S-expression scalar or (v/vec elem lanes) vector type into canonical AIR representation.
def xa_air_parse_type(form):
    if symbolp(form):
        s = symbol_to_string(form)
        if al_truthy(xa_air_type_valid_p(s)):
            return xa_air_ok(s)
        else:
            return xa_air_err(("air-parse: invalid type " + s))
    elif stringp(form):
        if al_truthy(xa_air_type_valid_p(form)):
            return xa_air_ok(form)
        else:
            return xa_air_err(("air-parse: invalid type " + form))
    elif (pairp(form) and al_truthy(xa_air_proper_list_p(form)) and al_equal(xa_list_len(form), 3)):
        hd = xa_air_ident_str(head(form))
        el = xa_air_ident_str(nth(1, form))
        lanes = nth(2, form)
        if ((al_equal(hd, "v") or al_equal(hd, "vec")) and stringp(el)):
            vty = [sym("vec"), el, lanes]
            if al_truthy(xa_air_type_valid_p(vty)):
                return xa_air_ok(vty)
            else:
                return xa_air_err("air-parse: invalid vector type")
        else:
            return xa_air_err("air-parse: invalid type form")
    else:
        return xa_air_err("air-parse: invalid type form")

# Parses an S-expression refinement fact (fix, kind, tag, range, len-of, etc.) with domain validation.
def xa_air_parse_fact(form):
    if symbolp(form):
        s = symbol_to_string(form)
        if al_truthy(xa_air_fact_valid_p(s)):
            return xa_air_ok(s)
        else:
            return xa_air_err(("air-parse: invalid fact " + s))
    elif stringp(form):
        if al_truthy(xa_air_fact_valid_p(form)):
            return xa_air_ok(form)
        else:
            return xa_air_err(("air-parse: invalid fact " + form))
    elif (pairp(form) and al_truthy(xa_air_proper_list_p(form))):
        hd = xa_air_ident_str(head(form))
        n = xa_list_len(form)
        if (al_equal(hd, "kind") and al_equal(n, 2)):
            k = xa_air_ident_str(nth(1, form))
            if (stringp(k) and (not (xa_air_kind_info(k) is None))):
                return xa_air_ok(["kind", k])
            else:
                return xa_air_err("air-parse: invalid kind in fact")
        elif (al_equal(hd, "tag") and al_equal(n, 2)):
            tg = nth(1, form)
            if (numberp(tg) and (tg >= 0) and (tg <= 7)):
                return xa_air_ok(["tag", tg])
            else:
                return xa_air_err("air-parse: invalid tag in fact")
        elif (al_equal(hd, "range") and al_equal(n, 3)):
            lo = nth(1, form)
            hi = nth(2, form)
            if (numberp(lo) and numberp(hi) and (lo <= hi)):
                return xa_air_ok(["range", lo, hi])
            else:
                return xa_air_err("air-parse: invalid range in fact")
        elif (al_equal(hd, "len-of") and al_equal(n, 2)):
            vn = xa_air_val_ident_str(nth(1, form))
            if stringp(vn):
                return xa_air_ok(["len-of", vn])
            else:
                return xa_air_err("air-parse: invalid len-of in fact")
        else:
            return xa_air_err("air-parse: invalid fact form")
    else:
        return xa_air_err("air-parse: invalid fact form")

# Tail-recursively parses a list of refinement facts, short-circuiting on the first error.
def xa_air_parse_facts_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        fr = xa_air_parse_fact(head(xs))
        if al_truthy(xa_air_err_p(fr)):
            return fr
        else:
            return xa_air_parse_facts_loop(tail(xs), cons(tail(fr), acc))

# Parses a function or block parameter (bare name defaulting to val, or typed with optional facts).
def xa_air_parse_param(form):
    if symbolp(form):
        nm = xa_air_val_ident_str(form)
        if (nm is None):
            return xa_air_err("air-parse: invalid param name")
        else:
            return xa_air_ok([nm, "val", None])
    elif (pairp(form) and al_truthy(xa_air_proper_list_p(form)) and (xa_list_len(form) >= 2)):
        nm = xa_air_val_ident_str(head(form))
        if (nm is None):
            return xa_air_err("air-parse: param name must be non-empty symbol or string (not t)")
        else:
            tr = xa_air_parse_type(nth(1, form))
            if al_truthy(xa_air_err_p(tr)):
                return tr
            else:
                rest = tail(tail(form))
                if (rest is None):
                    return xa_air_ok([nm, tail(tr), None])
                elif (tail(rest) is None):
                    f1 = head(rest)
                    if (f1 is None):
                        return xa_air_ok([nm, tail(tr), None])
                    else:
                        sfr = xa_air_parse_fact(f1)
                        if (not al_truthy(xa_air_err_p(sfr))):
                            return xa_air_ok([nm, tail(tr), [tail(sfr)]])
                        elif (pairp(f1) and al_truthy(xa_air_proper_list_p(f1))):
                            lfr = xa_air_parse_facts_loop(f1, None)
                            if al_truthy(xa_air_err_p(lfr)):
                                return lfr
                            else:
                                return xa_air_ok([nm, tail(tr), tail(lfr)])
                        else:
                            return sfr
                else:
                    fr = xa_air_parse_facts_loop(rest, None)
                    if al_truthy(xa_air_err_p(fr)):
                        return fr
                    else:
                        return xa_air_ok([nm, tail(tr), tail(fr)])
    else:
        return xa_air_err("air-parse: malformed parameter")

# Tail-recursively parses a parameter list into canonical (name type facts) entries.
def xa_air_parse_params_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        pr = xa_air_parse_param(head(xs))
        if al_truthy(xa_air_err_p(pr)):
            return pr
        else:
            return xa_air_parse_params_loop(tail(xs), cons(tail(pr), acc))

# Rejects duplicate SSA value names within a parameter list using a balanced string map.
def xa_air_check_dup_params_loop(ps, seen):
    if (ps is None):
        return xa_air_ok(True)
    else:
        nm = nth(0, head(ps))
        if al_truthy(xa_sb_has_p(nm, seen)):
            return xa_air_err(("air-parse: duplicate SSA value " + nm))
        else:
            return xa_air_check_dup_params_loop(tail(ps), xa_sb_put(nm, True, seen))

# Tail-recursively parses a function's return type signature list.
def xa_air_parse_rets_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        tr = xa_air_parse_type(head(xs))
        if al_truthy(xa_air_err_p(tr)):
            return tr
        else:
            return xa_air_parse_rets_loop(tail(xs), cons(tail(tr), acc))

# Folds a list of effect names or integer masks into a validated 9-bit effect bitmask.
def xa_air_parse_effs_loop(xs, mask):
    if (xs is None):
        return xa_air_ok(mask)
    else:
        x = head(xs)
        if numberp(x):
            if ((x >= 0) and (x <= 511)):
                return xa_air_parse_effs_loop(tail(xs), (mask | x))
            else:
                return xa_air_err("air-parse: effect mask out of range 0..511")
        else:
            s = xa_air_ident_str(x)
            if (s is None):
                return xa_air_err("air-parse: invalid effect entry")
            else:
                b = xa_air_eff_bit(s)
                if al_equal(b, 0):
                    return xa_air_err(("air-parse: unknown effect " + s))
                else:
                    return xa_air_parse_effs_loop(tail(xs), (mask | b))

# Folds a list of capability names or integer masks into a validated 10-bit capability bitmask (0..1023).
def xa_air_parse_caps_loop(xs, mask):
    if (xs is None):
        return xa_air_ok(mask)
    else:
        x = head(xs)
        if numberp(x):
            if ((x >= 0) and (x <= 1023)):
                return xa_air_parse_caps_loop(tail(xs), (mask | x))
            else:
                return xa_air_err("air-parse: cap mask out of range 0..1023")
        else:
            s = xa_air_ident_str(x)
            if (s is None):
                return xa_air_err("air-parse: invalid cap entry")
            else:
                b = xa_air_cap_bit(s)
                if al_equal(b, 0):
                    return xa_air_err(("air-parse: unknown cap " + s))
                else:
                    return xa_air_parse_caps_loop(tail(xs), (mask | b))

# Canonicalizes textual special floating-point literals (inf, +inf, -inf, nan).
def xa_air_special_float_str(s):
    low = string_downcase(s)
    if (al_equal(low, "inf") or al_equal(low, "+inf")):
        return "inf"
    elif al_equal(low, "-inf"):
        return "-inf"
    elif al_equal(low, "nan"):
        return "nan"
    else:
        return None

# Parses an (f ...) float immediate payload, accepting numbers, hex bit patterns, and special floats.
def xa_air_parse_operand_f(v):
    if f64p(v):
        return xa_air_ok([sym("imm-f"), f64_to_str(v)])
    elif numberp(v):
        return xa_air_ok([sym("imm-f"), f64_to_str(f64(v))])
    elif symbolp(v):
        s = symbol_to_string(v)
        if al_truthy(xa_air_hex_imm_p(s)):
            return xa_air_ok([sym("imm-f"), s])
        else:
            sp = xa_air_special_float_str(s)
            if stringp(sp):
                return xa_air_ok([sym("imm-f"), sp])
            else:
                return xa_air_err(("air-parse: invalid (f ...) float literal " + s))
    elif stringp(v):
        if al_truthy(xa_air_hex_imm_p(v)):
            return xa_air_ok([sym("imm-f"), v])
        elif al_truthy(xa_std_fl_lit_p(v)):
            return xa_air_ok([sym("imm-f"), f64_to_str(f64(v))])
        else:
            sp = xa_air_special_float_str(v)
            if stringp(sp):
                return xa_air_ok([sym("imm-f"), sp])
            else:
                return xa_air_err(("air-parse: invalid (f ...) float literal " + v))
    else:
        return xa_air_err("air-parse: invalid (f ...) operand")

# Parses a non-block-ref AIR operand (literals, SSA vars, and tagged immediate forms).
def xa_air_parse_simple_operand(form):
    if (form is None):
        return xa_air_ok([sym("imm-nil")])
    elif al_equal(form, True):
        return xa_air_ok([sym("imm-t")])
    elif symbolp(form):
        s = symbol_to_string(form)
        if (al_len(s) > 0):
            return xa_air_ok([sym("var"), s])
        else:
            return xa_air_err("air-parse: empty var name")
    elif numberp(form):
        return xa_air_ok([sym("imm-i"), form])
    elif f64p(form):
        return xa_air_ok([sym("imm-f"), f64_to_str(form)])
    elif stringp(form):
        return xa_air_ok([sym("imm-str"), form])
    elif (pairp(form) and al_truthy(xa_air_proper_list_p(form))):
        hd = xa_air_ident_str(head(form))
        n = xa_list_len(form)
        if (al_equal(hd, "i") and al_equal(n, 2) and numberp(nth(1, form))):
            return xa_air_ok([sym("imm-i"), nth(1, form)])
        elif (al_equal(hd, "f") and al_equal(n, 2)):
            return xa_air_parse_operand_f(nth(1, form))
        elif (al_equal(hd, "sym") and al_equal(n, 2)):
            v = nth(1, form)
            if symbolp(v):
                return xa_air_ok([sym("imm-sym"), symbol_to_string(v)])
            elif stringp(v):
                return xa_air_ok([sym("imm-sym"), string_downcase(v)])
            else:
                return xa_air_err("air-parse: invalid (sym ...) operand")
        elif (al_equal(hd, "str") and al_equal(n, 2) and stringp(nth(1, form))):
            return xa_air_ok([sym("imm-str"), nth(1, form)])
        elif (al_equal(hd, "data") and al_equal(n, 2)):
            lbl = xa_air_ident_str(nth(1, form))
            if (lbl is None):
                return xa_air_err("air-parse: invalid (data ...) operand")
            else:
                return xa_air_ok([sym("imm-data"), lbl])
        elif (al_equal(hd, "type") and al_equal(n, 2)):
            tr = xa_air_parse_type(nth(1, form))
            if al_truthy(xa_air_err_p(tr)):
                return tr
            else:
                return xa_air_ok([sym("imm-type"), tail(tr)])
        elif (al_equal(hd, "kind") and al_equal(n, 2)):
            k = xa_air_ident_str(nth(1, form))
            if al_truthy(xa_air_guard_kind_p(k)):
                return xa_air_ok([sym("imm-kind"), k])
            else:
                return xa_air_err("air-parse: unknown kind in (kind ...)")
        elif (al_equal(hd, "fact") and al_equal(n, 2)):
            fr = xa_air_parse_fact(nth(1, form))
            if al_truthy(xa_air_err_p(fr)):
                return fr
            else:
                return xa_air_ok([sym("imm-fact"), tail(fr)])
        elif al_equal(hd, "blk"):
            return xa_air_err("air-parse: nested (blk ...) not allowed inside block-ref args")
        elif (al_equal(hd, "v") or al_equal(hd, "vec")):
            tr = xa_air_parse_type(form)
            if al_truthy(xa_air_err_p(tr)):
                return tr
            else:
                return xa_air_ok([sym("imm-type"), tail(tr)])
        else:
            return xa_air_err("air-parse: malformed operand form")
    else:
        return xa_air_err("air-parse: malformed operand")

# Tail-recursively parses the argument operands passed to a block target reference.
def xa_air_parse_blk_ref_args(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        or1 = xa_air_parse_simple_operand(head(xs))
        if al_truthy(xa_air_err_p(or1)):
            return or1
        else:
            return xa_air_parse_blk_ref_args(tail(xs), cons(tail(or1), acc))

# Parses a block jump target as either a bare label or (label arg...) carrying block arguments.
def xa_air_parse_blk_ref(form):
    if (symbolp(form) or stringp(form)):
        bn = xa_air_ident_str(form)
        if (bn is None):
            return xa_air_err("air-parse: block ref name must be non-empty symbol or string")
        else:
            return xa_air_ok([sym("blk-ref"), bn, None])
    elif (pairp(form) and al_truthy(xa_air_proper_list_p(form))):
        bn = xa_air_ident_str(head(form))
        if (bn is None):
            return xa_air_err("air-parse: block ref name must be non-empty symbol or string")
        else:
            ar = xa_air_parse_blk_ref_args(tail(form), None)
            if al_truthy(xa_air_err_p(ar)):
                return ar
            else:
                return xa_air_ok([sym("blk-ref"), bn, tail(ar)])
    else:
        return xa_air_err("air-parse: malformed block ref")

# Parses any instruction operand, routing (blk ...) forms to block-ref parsing and others to simple operands.
def xa_air_parse_operand(form):
    if (pairp(form) and
        al_truthy(xa_air_proper_list_p(form)) and
        (xa_list_len(form) >= 2) and
        al_equal(xa_air_ident_str(head(form)), "blk")):
        return xa_air_parse_blk_ref(tail(form))
    else:
        return xa_air_parse_simple_operand(form)

# Tests whether an S-expression is a trailing metadata clause (facts, src, ord, reuse, cap, eff, attr).
def xa_air_clause_head_p(x):
    if (pairp(x) and al_truthy(xa_air_proper_list_p(x))):
        hd = xa_air_ident_str(head(x))
        return (
            al_equal(hd, "facts") or
            (
                al_equal(hd, "src") or
                (
                    al_equal(hd, "ord") or
                    (
                        al_equal(hd, "reuse") or
                        (al_equal(hd, "cap") or (al_equal(hd, "eff") or al_equal(hd, "attr")))
                    )
                )
            )
        )
    else:
        return None

# Rejects (attr k v) keys that have dedicated first-class clause syntax.
def xa_air_reserved_attr_key_p(k):
    return (
        al_equal(k, "ord") or
        (
            al_equal(k, "reuse") or
            (al_equal(k, "cap") or (al_equal(k, "eff") or (al_equal(k, "facts") or al_equal(k, "src"))))
        )
    )

# Checks whether an attribute alist already contains a key to detect duplicate clauses.
def xa_air_attr_has_key_p(attrs, k):
    if (attrs is None):
        return None
    elif al_equal(nth(0, head(attrs)), k):
        return True
    else:
        return xa_air_attr_has_key_p(tail(attrs), k)

# Strips trailing metadata clauses off a reversed raw argument list, separating operands from clauses.
def xa_air_split_tail_clauses_loop(rev_xs, clauses):
    if (pairp(rev_xs) and al_truthy(xa_air_clause_head_p(head(rev_xs)))):
        return xa_air_split_tail_clauses_loop(tail(rev_xs), cons(head(rev_xs), clauses))
    else:
        return cons(reverse(rev_xs), clauses)

# Parses trailing instruction/terminator clauses into (facts src attrs), enforcing uniqueness and domains.
def xa_air_parse_clauses_loop(xs, facts, src, attrs):
    if (xs is None):
        return xa_air_ok([facts, src, reverse(attrs)])
    else:
        cl = head(xs)
        if (not (pairp(cl) and al_truthy(xa_air_proper_list_p(cl)))):
            return xa_air_err("air-parse: malformed trailing clause")
        else:
            hd = xa_air_ident_str(head(cl))
            n = xa_list_len(cl)
            if al_equal(hd, "facts"):
                fr = xa_air_parse_facts_loop(tail(cl), None)
                if al_truthy(xa_air_err_p(fr)):
                    return fr
                else:
                    return xa_air_parse_clauses_loop(tail(xs), xa_append_fast(facts, tail(fr)), src, attrs)
            elif (al_equal(hd, "src") and al_equal(n, 2)):
                v = nth(1, cl)
                if ((v is None) or (numberp(v) and (v >= 0) and (v <= 2305843009213693951))):
                    return xa_air_parse_clauses_loop(tail(xs), facts, v, attrs)
                else:
                    return xa_air_err("air-parse: (src ...) expects non-negative fixnum or nil")
            elif (al_equal(hd, "ord") and al_equal(n, 2)):
                o = xa_air_ident_str(nth(1, cl))
                if ((not stringp(o)) or (not al_truthy(xa_air_ord_valid_p(o)))):
                    return xa_air_err("air-parse: invalid (ord ...) clause")
                elif al_truthy(xa_air_attr_has_key_p(attrs, "ord")):
                    return xa_air_err("air-parse: duplicate (ord ...) clause")
                else:
                    return xa_air_parse_clauses_loop(tail(xs), facts, src, cons(["ord", o], attrs))
            elif (al_equal(hd, "reuse") and (n <= 2)):
                rv = (nth(1, cl) if al_num_eq(n, 2) else True)
                if ((not (rv is None)) and (not al_equal(rv, True))):
                    return xa_air_err("air-parse: (reuse ...) expects boolean or no args")
                elif al_truthy(xa_air_attr_has_key_p(attrs, "reuse")):
                    return xa_air_err("air-parse: duplicate (reuse ...) clause")
                else:
                    return xa_air_parse_clauses_loop(tail(xs), facts, src, cons(["reuse", (None if (rv is None) else True)], attrs))
            elif (al_equal(hd, "cap") and al_equal(n, 2)):
                cp = xa_air_ident_str(nth(1, cl))
                if ((not stringp(cp)) or al_equal(xa_air_cap_bit(cp), 0)):
                    return xa_air_err(("air-parse: invalid (cap ...) clause " + (cp if stringp(cp) else "")))
                elif al_truthy(xa_air_attr_has_key_p(attrs, "cap")):
                    return xa_air_err("air-parse: duplicate (cap ...) clause")
                else:
                    return xa_air_parse_clauses_loop(tail(xs), facts, src, cons(["cap", cp], attrs))
            elif (al_equal(hd, "eff") and (n >= 2)):
                if al_truthy(xa_air_attr_has_key_p(attrs, "eff")):
                    return xa_air_err("air-parse: duplicate (eff ...) clause")
                else:
                    er = xa_air_parse_effs_loop(tail(cl), 0)
                    if al_truthy(xa_air_err_p(er)):
                        return er
                    else:
                        return xa_air_parse_clauses_loop(tail(xs), facts, src, cons(["eff", tail(er)], attrs))
            elif (al_equal(hd, "attr") and al_equal(n, 3)):
                ak = xa_air_ident_str(nth(1, cl))
                if (not stringp(ak)):
                    return xa_air_err("air-parse: invalid (attr ...) key")
                elif al_truthy(xa_air_reserved_attr_key_p(ak)):
                    return xa_air_err(("air-parse: reserved attr key " + ak))
                else:
                    return xa_air_parse_clauses_loop(tail(xs), facts, src, cons([ak, nth(2, cl)], attrs))
            else:
                return xa_air_err(("air-parse: invalid or unknown clause " + (hd if stringp(hd) else "")))

# Tail-recursively parses a homogeneous list of general AIR operands.
def xa_air_parse_op_list_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        or1 = xa_air_parse_operand(head(xs))
        if al_truthy(xa_air_err_p(or1)):
            return or1
        else:
            return xa_air_parse_op_list_loop(tail(xs), cons(tail(or1), acc))

# Identifies memory and atomic ops whose first argument is a type token rather than a regular operand.
def xa_air_op_takes_type0_p(op):
    return (
        al_equal(op, "l.load") or
        (
            al_equal(op, "l.load.imm") or
            (
                al_equal(op, "l.load.vol") or
                (
                    al_equal(op, "l.store") or
                    (
                        al_equal(op, "l.loadx") or
                        (
                            al_equal(op, "l.storex") or
                            (
                                al_equal(op, "l.load.acq") or
                                (
                                    al_equal(op, "l.load.sc") or
                                    (
                                        al_equal(op, "l.store.rel") or
                                        (
                                            al_equal(op, "l.store.sc") or
                                            (
                                                al_equal(op, "l.cas") or
                                                (
                                                    al_equal(op, "l.xchg") or
                                                    (al_equal(op, "l.xadd") or (al_equal(op, "v.load") or al_equal(op, "v.store")))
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

# Identifies call, trap, syscall, and symbol ops whose first argument is a bare symbol name.
def xa_air_op_takes_sym0_p(op):
    return (
        al_equal(op, "call") or
        (
            al_equal(op, "call.u") or
            (
                al_equal(op, "call.rt") or
                (
                    al_equal(op, "call.ext") or
                    (
                        al_equal(op, "call.ext.raw") or
                        (
                            al_equal(op, "tailcall") or
                            (
                                al_equal(op, "tailcall.u") or
                                (
                                    al_equal(op, "tailcall.rt") or
                                    (
                                        al_equal(op, "h.clo.new") or
                                        (
                                            al_equal(op, "l.cpu.has") or
                                            (al_equal(op, "l.sys") or (al_equal(op, "l.sym.addr") or al_equal(op, "trap")))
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

# Identifies guard ops (h.is, h.check) whose first argument is a runtime kind tag.
def xa_air_op_takes_kind0_p(op):
    return (al_equal(op, "h.is") or al_equal(op, "h.check"))

# Tests whether a raw argument parses as an explicit (type ...) form or a bare AIR type name.
def xa_air_type_form_p(x):
    return al_or(
        (
            (al_equal(xa_air_ident_str(head(x)), "type") if al_truthy(xa_air_proper_list_p(x)) else None)
            if pairp(x)
            else None
        ),
        lambda: al_bool((not al_truthy(xa_air_err_p(xa_air_parse_type(x)))))
    )

# Parses a leading type argument, accepting either bare type syntax or explicit (type ...).
def xa_air_parse_type_arg0(a0):
    if (pairp(a0) and
        al_truthy(xa_air_proper_list_p(a0)) and
        al_equal(xa_air_ident_str(head(a0)), "type")):
        return xa_air_parse_simple_operand(a0)
    else:
        tr = xa_air_parse_type(a0)
        if al_truthy(xa_air_err_p(tr)):
            return tr
        else:
            return xa_air_ok([sym("imm-type"), tail(tr)])

# Parses a leading symbol argument, promoting bare symbols or strings to (imm-sym ...) immediates.
def xa_air_parse_sym_arg0(a0):
    if (symbolp(a0) and (not al_equal(a0, True))):
        s = symbol_to_string(a0)
        if (al_len(s) > 0):
            return xa_air_ok([sym("imm-sym"), s])
        else:
            return xa_air_err("air-parse: empty symbol arg")
    elif stringp(a0):
        if (al_len(a0) > 0):
            return xa_air_ok([sym("imm-sym"), a0])
        else:
            return xa_air_err("air-parse: empty string arg")
    else:
        return xa_air_parse_operand(a0)

# Checks whether a string is a valid runtime guard kind (header kinds plus fix, nil, number, and list).
def xa_air_guard_kind_p(k):
    return (
        stringp(k) and
        (
            al_bool((not al_equal(k, "t"))) and
            (
                al_equal(k, "fix") or
                (
                    al_equal(k, "nil") or
                    (al_equal(k, "number") or (al_equal(k, "list") or al_bool((not (xa_air_kind_info(k) is None)))))
                )
            )
        )
    )

# Parses a leading kind argument for h.is/h.check, accepting bare names or (kind ...).
def xa_air_parse_kind_arg0(a0):
    if (pairp(a0) and
        al_truthy(xa_air_proper_list_p(a0)) and
        al_equal(xa_air_ident_str(head(a0)), "kind")):
        return xa_air_parse_simple_operand(a0)
    else:
        k = xa_air_ident_str(a0)
        if al_truthy(xa_air_guard_kind_p(k)):
            return xa_air_ok([sym("imm-kind"), k])
        else:
            return xa_air_err(("air-parse: unknown kind " + (k if stringp(k) else "")))

# Parses the refinement fact argument of h.refine, accepting bare fact syntax or (fact ...).
def xa_air_parse_fact_arg(a1):
    if (pairp(a1) and
        al_truthy(xa_air_proper_list_p(a1)) and
        al_equal(xa_air_ident_str(head(a1)), "fact")):
        return xa_air_parse_simple_operand(a1)
    else:
        fr = xa_air_parse_fact(a1)
        if al_truthy(xa_air_err_p(fr)):
            return fr
        else:
            return xa_air_ok([sym("imm-fact"), tail(fr)])

# Parses a switch or h.case arm key (integer, symbol, string, (i ...), or (sym ...)).
def xa_air_parse_sw_key(k):
    if numberp(k):
        return xa_air_ok(k)
    elif symbolp(k):
        s = symbol_to_string(k)
        if (al_len(s) > 0):
            return xa_air_ok(s)
        else:
            return xa_air_err("air-parse: empty switch key")
    elif stringp(k):
        if (al_len(k) > 0):
            return xa_air_ok(k)
        else:
            return xa_air_err("air-parse: empty switch key")
    elif (pairp(k) and
        al_truthy(xa_air_proper_list_p(k)) and
        al_equal(xa_air_ident_str(head(k)), "sym") and
        al_equal(xa_list_len(k), 2)):
        s = xa_air_ident_str(nth(1, k))
        if stringp(s):
            return xa_air_ok(s)
        else:
            return xa_air_err("air-parse: invalid switch key")
    elif (pairp(k) and
        al_truthy(xa_air_proper_list_p(k)) and
        al_equal(xa_air_ident_str(head(k)), "i") and
        al_equal(xa_list_len(k), 2) and
        numberp(nth(1, k))):
        return xa_air_ok(nth(1, k))
    else:
        return xa_air_err("air-parse: invalid switch key")

# Parses a single (key target) branch arm into a (sw-arm key blk-ref) record.
def xa_air_parse_sw_arm(arm):
    if (not (pairp(arm) and al_truthy(xa_air_proper_list_p(arm)) and al_equal(xa_list_len(arm), 2))):
        return xa_air_err("air-parse: malformed switch arm")
    else:
        kr = xa_air_parse_sw_key(head(arm))
        if al_truthy(xa_air_err_p(kr)):
            return kr
        else:
            br1 = xa_air_parse_blk_ref(nth(1, arm))
            if al_truthy(xa_air_err_p(br1)):
                return br1
            else:
                return xa_air_ok([sym("sw-arm"), tail(kr), tail(br1)])

# Tail-recursively parses a list of switch arms into sw-arm records.
def xa_air_parse_sw_arms_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        ar = xa_air_parse_sw_arm(head(xs))
        if al_truthy(xa_air_err_p(ar)):
            return ar
        else:
            return xa_air_parse_sw_arms_loop(tail(xs), cons(tail(ar), acc))

# Checks whether an element has the 2-item proper-list shape of a grouped switch arm.
def xa_air_grouped_sw_arm_elem_p(a):
    return (
        (al_equal(xa_list_len(a), 2) if al_truthy(xa_air_proper_list_p(a)) else None)
        if pairp(a)
        else None
    )

# Verifies that every entry in a candidate grouped switch-arm list has valid 2-item arm shape.
def xa_air_all_sw_arms_p(xs):
    if (xs is None):
        return True
    elif al_truthy(xa_air_grouped_sw_arm_elem_p(head(xs))):
        return xa_air_all_sw_arms_p(tail(xs))
    else:
        return None

# Distinguishes grouped ((k blk) ...) switch syntax from flat arm lists or tagged (i/sym ...) operands.
def xa_air_grouped_sw_arms_p(r1):
    if (r1 is None):
        return True
    elif (pairp(r1) and al_truthy(xa_air_proper_list_p(r1)) and al_truthy(xa_air_all_sw_arms_p(r1))):
        a0 = head(r1)
        hd = xa_air_ident_str(head(a0))
        return ((al_bool((not al_equal(hd, "i"))) and al_bool((not al_equal(hd, "sym")))) or pairp(nth(1, a0)))
    else:
        return None

# Recognizes a (default target) clause in switch and h.case forms.
def xa_air_default_clause_p(x):
    return (
        (
            (al_equal(xa_list_len(x), 2) and al_equal(xa_air_ident_str(head(x)), "default"))
            if al_truthy(xa_air_proper_list_p(x))
            else None
        )
        if pairp(x)
        else None
    )

# Identifies S-expression heads that denote tagged AIR operands rather than h.case dispatch arms.
def xa_air_operand_tag_hd_p(hd):
    return (
        al_equal(hd, "i") or
        (
            al_equal(hd, "f") or
            (
                al_equal(hd, "sym") or
                (
                    al_equal(hd, "str") or
                    (
                        al_equal(hd, "data") or
                        (
                            al_equal(hd, "type") or
                            (al_equal(hd, "kind") or (al_equal(hd, "fact") or al_equal(hd, "blk")))
                        )
                    )
                )
            )
        )
    )

# Parses flat h.case arguments, disambiguating (default ...), tagged operands, and (key target) arms.
def xa_air_parse_hcase_flat_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        x = head(xs)
        if (pairp(x) and al_truthy(xa_air_proper_list_p(x)) and al_equal(xa_list_len(x), 2)):
            hd = xa_air_ident_str(head(x))
            x1 = nth(1, x)
            if al_equal(hd, "default"):
                dr = xa_air_parse_blk_ref(x1)
                if al_truthy(xa_air_err_p(dr)):
                    return dr
                else:
                    return xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(dr), acc))
            elif (al_truthy(xa_air_operand_tag_hd_p(hd)) and (not pairp(x1))):
                or1 = xa_air_parse_operand(x)
                if al_truthy(xa_air_err_p(or1)):
                    return or1
                else:
                    return xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(or1), acc))
            else:
                ar = xa_air_parse_sw_arm(x)
                if al_truthy(xa_air_err_p(ar)):
                    return ar
                else:
                    return xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(ar), acc))
        else:
            or1 = xa_air_parse_operand(x)
            if al_truthy(xa_air_err_p(or1)):
                return or1
            else:
                return xa_air_parse_hcase_flat_loop(tail(xs), cons(tail(or1), acc))

# Parses h.case arms and optional default target in either grouped or flat textual syntax.
def xa_air_parse_hcase_tail(rest):
    if (rest is None):
        return xa_air_ok(None)
    else:
        r1 = head(rest)
        tail_2 = tail(rest)
        if (al_truthy(xa_air_grouped_sw_arms_p(r1)) and
            ((tail_2 is None) or al_truthy(xa_air_default_clause_p(head(tail_2))))):
            ar = xa_air_parse_sw_arms_loop(r1, None)
            if al_truthy(xa_air_err_p(ar)):
                return ar
            elif (tail_2 is None):
                return xa_air_ok(tail(ar))
            else:
                dr = xa_air_parse_blk_ref(nth(1, head(tail_2)))
                rr = xa_air_parse_op_list_loop(tail(tail_2), None)
                if al_truthy(xa_air_err_p(dr)):
                    return dr
                elif al_truthy(xa_air_err_p(rr)):
                    return rr
                else:
                    return xa_air_ok(xa_append_fast(tail(ar), cons(tail(dr), tail(rr))))
        else:
            return xa_air_parse_hcase_flat_loop(rest, None)

# Parses a leading type argument followed by standard operands for typed memory and cast ops.
def xa_air_parse_typed0_and_rest(a0, rest):
    r0 = xa_air_parse_type_arg0(a0)
    if al_truthy(xa_air_err_p(r0)):
        return r0
    else:
        rr = xa_air_parse_op_list_loop(rest, None)
        if al_truthy(xa_air_err_p(rr)):
            return rr
        else:
            return xa_air_ok(cons(tail(r0), tail(rr)))

# Parses a leading symbol argument followed by standard operands for calls, traps, and intrinsics.
def xa_air_parse_sym0_and_rest(a0, rest):
    r0 = xa_air_parse_sym_arg0(a0)
    if al_truthy(xa_air_err_p(r0)):
        return r0
    else:
        rr = xa_air_parse_op_list_loop(rest, None)
        if al_truthy(xa_air_err_p(rr)):
            return rr
        else:
            return xa_air_ok(cons(tail(r0), tail(rr)))

# Parses l.tc.load/l.tc.store arguments, handling the optional leading type before the TC slot name.
def xa_air_parse_tc_args(op, a0, rest, n):
    if ((al_equal(op, "l.tc.load") and (al_equal(n, 2) or al_equal(n, 3))) or
        (al_equal(op, "l.tc.store") and (al_equal(n, 3) or al_equal(n, 4)))):
        if al_truthy(xa_air_type_form_p(a0)):
            r0 = xa_air_parse_type_arg0(a0)
            r1 = xa_air_parse_sym_arg0(head(rest))
            rr = xa_air_parse_op_list_loop(tail(rest), None)
            if al_truthy(xa_air_err_p(r0)):
                return r0
            elif al_truthy(xa_air_err_p(r1)):
                return r1
            elif al_truthy(xa_air_err_p(rr)):
                return rr
            else:
                return xa_air_ok(cons(tail(r0), cons(tail(r1), tail(rr))))
        else:
            return xa_air_parse_sym0_and_rest(a0, rest)
    else:
        return xa_air_parse_sym0_and_rest(a0, rest)

# Identifies conversion and broadcast ops that accept an optional leading target-type argument.
def xa_air_parse_opt_width_op_p(op):
    return (
        al_equal(op, "l.zext") or
        (
            al_equal(op, "l.sext") or
            (
                al_equal(op, "l.trunc") or
                (
                    al_equal(op, "l.bitcast") or
                    (
                        al_equal(op, "v.broadcast") or
                        (al_equal(op, "v.movemask") or (al_equal(op, "v.widen") or al_equal(op, "v.extract")))
                    )
                )
            )
        )
    )

# Dispatches op-specific argument parsing so bare types, symbols, kinds, facts, and h.case arms normalize cleanly.
def xa_air_parse_op_args(op, raw_args):
    if (raw_args is None):
        return xa_air_ok(None)
    else:
        a0 = head(raw_args)
        rest = tail(raw_args)
        n = xa_list_len(raw_args)
        if al_truthy(xa_air_op_takes_type0_p(op)):
            return xa_air_parse_typed0_and_rest(a0, rest)
        elif (al_equal(op, "l.tc.load") or al_equal(op, "l.tc.store")):
            return xa_air_parse_tc_args(op, a0, rest, n)
        elif (al_equal(op, "l.store.wb") and al_equal(n, 4) and al_truthy(xa_air_type_form_p(a0))):
            return xa_air_parse_typed0_and_rest(a0, rest)
        elif (al_truthy(xa_air_parse_opt_width_op_p(op)) and
            al_equal(n, 2) and
            al_truthy(xa_air_type_form_p(a0))):
            return xa_air_parse_typed0_and_rest(a0, rest)
        elif al_truthy(xa_air_op_takes_sym0_p(op)):
            return xa_air_parse_sym0_and_rest(a0, rest)
        elif al_truthy(xa_air_op_takes_kind0_p(op)):
            r0 = xa_air_parse_kind_arg0(a0)
            if al_truthy(xa_air_err_p(r0)):
                return r0
            else:
                rr = xa_air_parse_op_list_loop(rest, None)
                if al_truthy(xa_air_err_p(rr)):
                    return rr
                else:
                    return xa_air_ok(cons(tail(r0), tail(rr)))
        elif (al_equal(op, "h.refine") and al_equal(n, 2)):
            r0 = xa_air_parse_operand(a0)
            if al_truthy(xa_air_err_p(r0)):
                return r0
            else:
                r1 = xa_air_parse_fact_arg(nth(1, raw_args))
                if al_truthy(xa_air_err_p(r1)):
                    return r1
                else:
                    return xa_air_ok([tail(r0), tail(r1)])
        elif (al_equal(op, "h.catch.enter") and al_equal(n, 1)):
            br1 = (
                xa_air_parse_blk_ref(tail(a0))
                if (pairp(a0) and
                    al_truthy(xa_air_proper_list_p(a0)) and
                    al_equal(xa_air_ident_str(head(a0)), "blk"))
                else xa_air_parse_blk_ref(a0)
            )
            if al_truthy(xa_air_err_p(br1)):
                return br1
            else:
                return xa_air_ok([tail(br1)])
        elif (al_equal(op, "l.fcmp") and
            al_equal(n, 3) and
            (symbolp(a0) or
                stringp(a0) or
                (pairp(a0) and
                    al_truthy(xa_air_proper_list_p(a0)) and
                    al_equal(xa_air_ident_str(head(a0)), "sym")))):
            return xa_air_parse_sym0_and_rest(a0, rest)
        elif (al_equal(op, "v.reduce") and
            (al_equal(n, 2) or al_equal(n, 3)) and
            (symbolp(a0) or
                stringp(a0) or
                (pairp(a0) and
                    al_truthy(xa_air_proper_list_p(a0)) and
                    al_equal(xa_air_ident_str(head(a0)), "sym")))):
            return xa_air_parse_sym0_and_rest(a0, rest)
        elif (al_equal(op, "l.fence") and al_equal(n, 1) and symbolp(a0)):
            s = xa_air_ident_str(a0)
            if (s is None):
                return xa_air_err("air-parse: empty fence ordering")
            else:
                return xa_air_ok([[sym("imm-sym"), s]])
        elif al_equal(op, "h.struct.new"):
            k0 = xa_air_ident_str(a0)
            if (stringp(k0) and (not (xa_air_kind_info(k0) is None))):
                rr = xa_air_parse_op_list_loop(rest, None)
                if al_truthy(xa_air_err_p(rr)):
                    return rr
                else:
                    return xa_air_ok(cons([sym("imm-kind"), k0], tail(rr)))
            else:
                return xa_air_parse_op_list_loop(raw_args, None)
        elif (al_equal(op, "h.struct.get") and al_equal(n, 3)):
            k0 = xa_air_ident_str(a0)
            if (stringp(k0) and (not (xa_air_kind_info(k0) is None))):
                rr = xa_air_parse_op_list_loop(rest, None)
                if al_truthy(xa_air_err_p(rr)):
                    return rr
                else:
                    return xa_air_ok(cons([sym("imm-kind"), k0], tail(rr)))
            else:
                return xa_air_parse_op_list_loop(raw_args, None)
        elif al_equal(op, "h.case"):
            r0 = xa_air_parse_operand(a0)
            if al_truthy(xa_air_err_p(r0)):
                return r0
            else:
                rr = xa_air_parse_hcase_tail(rest)
                if al_truthy(xa_air_err_p(rr)):
                    return rr
                else:
                    return xa_air_ok(cons(tail(r0), tail(rr)))
        else:
            return xa_air_parse_op_list_loop(raw_args, None)

# Parses a single SSA destination as either a bare name (defaulting to val) or (name type).
def xa_air_parse_dst_spec(spec):
    if symbolp(spec):
        nm = xa_air_val_ident_str(spec)
        if (nm is None):
            return xa_air_err("air-parse: invalid dst name")
        else:
            return xa_air_ok([nm, "val"])
    elif stringp(spec):
        nm = xa_air_val_ident_str(spec)
        if (nm is None):
            return xa_air_err("air-parse: invalid dst name")
        else:
            return xa_air_ok([nm, "val"])
    elif (pairp(spec) and al_truthy(xa_air_proper_list_p(spec)) and al_equal(xa_list_len(spec), 2)):
        nm = xa_air_val_ident_str(head(spec))
        if (nm is None):
            return xa_air_err("air-parse: dst name must be non-empty symbol or string (not t)")
        else:
            tr = xa_air_parse_type(nth(1, spec))
            if al_truthy(xa_air_err_p(tr)):
                return tr
            else:
                return xa_air_ok([nm, tail(tr)])
    else:
        return xa_air_err("air-parse: malformed dst spec")

# Tail-recursively parses a multi-destination list for instructions returning multiple SSA values.
def xa_air_parse_dsts_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        dr = xa_air_parse_dst_spec(head(xs))
        if al_truthy(xa_air_err_p(dr)):
            return dr
        else:
            return xa_air_parse_dsts_loop(tail(xs), cons(tail(dr), acc))

# Disambiguates a single typed destination (v i64) from a 2-element list of untyped destinations.
def xa_air_single_typed_dst_p(dst_form):
    if (pairp(dst_form) and
        al_truthy(xa_air_proper_list_p(dst_form)) and
        al_equal(xa_list_len(dst_form), 2)):
        nm = head(dst_form)
        ty = nth(1, dst_form)
        return (
            al_bool((not (xa_air_val_ident_str(nm) is None))) and
            al_bool((not al_truthy(xa_air_err_p(xa_air_parse_type(ty)))))
        )
    else:
        return None

# Parses the destination clause of (= dst ...) for bare, single-typed, or multi-value bindings.
def xa_air_parse_dsts(dst_form):
    if (dst_form is None):
        return xa_air_ok(None)
    elif symbolp(dst_form):
        nm = xa_air_val_ident_str(dst_form)
        if (nm is None):
            return xa_air_err("air-parse: invalid dst name")
        else:
            return xa_air_ok([[nm, "val"]])
    elif al_truthy(xa_air_single_typed_dst_p(dst_form)):
        tr = xa_air_parse_type(nth(1, dst_form))
        return xa_air_ok([[xa_air_val_ident_str(head(dst_form)), tail(tr)]])
    elif (pairp(dst_form) and al_truthy(xa_air_proper_list_p(dst_form))):
        return xa_air_parse_dsts_loop(dst_form, None)
    else:
        return xa_air_err("air-parse: malformed dst list")

# Parses a single AIR instruction in either (= dst (op ...)) or void (op ...) form with trailing clauses.
def xa_air_parse_inst(form):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)))):
        return xa_air_err("air-parse: malformed instruction")
    else:
        hd = xa_air_ident_str(head(form))
        if al_equal(hd, "="):
            if (xa_list_len(form) < 3):
                return xa_air_err("air-parse: (= dst (op ...)) requires dst and op form")
            else:
                dr = xa_air_parse_dsts(nth(1, form))
                opform = nth(2, form)
                clauses = tail(tail(tail(form)))
                if al_truthy(xa_air_err_p(dr)):
                    return dr
                elif (tail(dr) is None):
                    return xa_air_err("air-parse: = requires at least one destination")
                elif (not (pairp(opform) and al_truthy(xa_air_proper_list_p(opform)))):
                    return xa_air_err("air-parse: expected (op args...) in =")
                else:
                    op = xa_air_ident_str(head(opform))
                    if (op is None):
                        return xa_air_err("air-parse: op must be non-empty symbol or string")
                    else:
                        ar = xa_air_parse_op_args(op, tail(opform))
                        cr = xa_air_parse_clauses_loop(clauses, None, None, None)
                        if al_truthy(xa_air_err_p(ar)):
                            return ar
                        elif al_truthy(xa_air_err_p(cr)):
                            return cr
                        else:
                            cinfo = tail(cr)
                            return xa_air_ok(xa_air_mk_inst(tail(dr), op, tail(ar), nth(0, cinfo), nth(1, cinfo), nth(2, cinfo)))
        else:
            split = xa_air_split_tail_clauses_loop(reverse(tail(form)), None)
            raw_args = head(split)
            clauses = tail(split)
            if (hd is None):
                return xa_air_err("air-parse: op must be non-empty symbol or string")
            else:
                ar = xa_air_parse_op_args(hd, raw_args)
                cr = xa_air_parse_clauses_loop(clauses, None, None, None)
                if al_truthy(xa_air_err_p(ar)):
                    return ar
                elif al_truthy(xa_air_err_p(cr)):
                    return cr
                else:
                    cinfo = tail(cr)
                    return xa_air_ok(xa_air_mk_inst(None, hd, tail(ar), nth(0, cinfo), nth(1, cinfo), nth(2, cinfo)))

# Parses a jump terminator supporting both (jump (blk args...)) and shorthand (jump blk args...).
def xa_air_parse_jump_term(raw_args):
    if (raw_args is None):
        return xa_air_err("air-parse: jump requires target block")
    elif (al_equal(xa_list_len(raw_args), 1) and pairp(head(raw_args))):
        br1 = xa_air_parse_blk_ref(head(raw_args))
        if al_truthy(xa_air_err_p(br1)):
            return br1
        else:
            return xa_air_ok([tail(br1)])
    else:
        bn = xa_air_ident_str(head(raw_args))
        if (bn is None):
            return xa_air_err("air-parse: jump target must be block name")
        else:
            ar = xa_air_parse_blk_ref_args(tail(raw_args), None)
            if al_truthy(xa_air_err_p(ar)):
                return ar
            else:
                return xa_air_ok([[sym("blk-ref"), bn, tail(ar)]])

# Parses a conditional br terminator's condition operand and true/false block references.
def xa_air_parse_br_term(raw_args):
    if (not al_equal(xa_list_len(raw_args), 3)):
        return xa_air_err("air-parse: br requires cond and 2 branch targets")
    else:
        cnd = xa_air_parse_operand(nth(0, raw_args))
        b1 = xa_air_parse_blk_ref(nth(1, raw_args))
        b2 = xa_air_parse_blk_ref(nth(2, raw_args))
        if al_truthy(xa_air_err_p(cnd)):
            return cnd
        elif al_truthy(xa_air_err_p(b1)):
            return b1
        elif al_truthy(xa_air_err_p(b2)):
            return b2
        else:
            return xa_air_ok([tail(cnd), tail(b1), tail(b2)])

# Splits flat switch arguments at the (default ...) clause into arms, default, and trailing clauses.
def xa_air_split_switch_flat(xs, acc):
    if (xs is None):
        return xa_air_err("air-parse: switch missing (default ...) clause")
    elif al_truthy(xa_air_default_clause_p(head(xs))):
        return xa_air_ok([reverse(acc), head(xs), tail(xs)])
    else:
        return xa_air_split_switch_flat(tail(xs), cons(head(xs), acc))

# Parses a switch terminator in grouped or flat arm syntax along with its default target and clauses.
def xa_air_parse_switch_term(raw_args):
    if (xa_list_len(raw_args) < 2):
        return xa_air_err("air-parse: switch requires value, arms, and default")
    else:
        vr = xa_air_parse_operand(head(raw_args))
        rest = tail(raw_args)
        if al_truthy(xa_air_err_p(vr)):
            return vr
        else:
            r1 = head(rest)
            if (al_truthy(xa_air_grouped_sw_arms_p(r1)) and
                (xa_list_len(rest) >= 2) and
                al_truthy(xa_air_default_clause_p(nth(1, rest)))):
                ar = xa_air_parse_sw_arms_loop(r1, None)
                dr = xa_air_parse_blk_ref(nth(1, nth(1, rest)))
                cr = xa_air_parse_clauses_loop(tail(tail(rest)), None, None, None)
                if al_truthy(xa_air_err_p(ar)):
                    return ar
                elif al_truthy(xa_air_err_p(dr)):
                    return dr
                elif al_truthy(xa_air_err_p(cr)):
                    return cr
                else:
                    return xa_air_ok([cons(tail(vr), xa_append_fast(tail(ar), [tail(dr)])), tail(cr)])
            else:
                sr = xa_air_split_switch_flat(rest, None)
                if al_truthy(xa_air_err_p(sr)):
                    return sr
                else:
                    sinfo = tail(sr)
                    ar = xa_air_parse_sw_arms_loop(nth(0, sinfo), None)
                    dr = xa_air_parse_blk_ref(nth(1, nth(1, sinfo)))
                    cr = xa_air_parse_clauses_loop(nth(2, sinfo), None, None, None)
                    if al_truthy(xa_air_err_p(ar)):
                        return ar
                    elif al_truthy(xa_air_err_p(dr)):
                        return dr
                    elif al_truthy(xa_air_err_p(cr)):
                        return cr
                    else:
                        return xa_air_ok([cons(tail(vr), xa_append_fast(tail(ar), [tail(dr)])), tail(cr)])

# Validates that a parsed terminator carries no (facts ...) clause and constructs the air-term record.
def xa_air_finish_term(op, args, ci):
    if (not (nth(0, ci) is None)):
        return xa_air_err("air-parse: terminators cannot have (facts ...) clause")
    else:
        return xa_air_ok(xa_air_mk_term(op, args, nth(1, ci), nth(2, ci)))

# Parses a basic block's final terminator form (br, switch, jump, ret, tailcall, trap, unreachable, h.catch-ret).
def xa_air_parse_term(form):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)))):
        return xa_air_err("air-parse: malformed terminator")
    else:
        op = xa_air_ident_str(head(form))
        if (op is None):
            return xa_air_err("air-parse: terminator op must be symbol or string")
        elif al_equal(op, "="):
            return xa_air_err("air-parse: block cannot end with = instruction")
        elif al_equal(op, "br"):
            raw = tail(form)
            if (xa_list_len(raw) < 3):
                return xa_air_err("air-parse: br requires cond and 2 targets")
            else:
                fixed = [nth(0, raw), nth(1, raw), nth(2, raw)]
                clauses = tail(tail(tail(raw)))
                brr = xa_air_parse_br_term(fixed)
                cr = xa_air_parse_clauses_loop(clauses, None, None, None)
                if al_truthy(xa_air_err_p(brr)):
                    return brr
                elif al_truthy(xa_air_err_p(cr)):
                    return cr
                else:
                    return xa_air_finish_term(op, tail(brr), tail(cr))
        elif al_equal(op, "switch"):
            swr = xa_air_parse_switch_term(tail(form))
            if al_truthy(xa_air_err_p(swr)):
                return swr
            else:
                swi = tail(swr)
                return xa_air_finish_term(op, nth(0, swi), nth(1, swi))
        elif al_equal(op, "jump"):
            raw = tail(form)
            if (raw is None):
                return xa_air_err("air-parse: jump requires target block")
            else:
                split = xa_air_split_tail_clauses_loop(reverse(tail(raw)), None)
                raw_args = cons(head(raw), head(split))
                clauses = tail(split)
                ar = xa_air_parse_jump_term(raw_args)
                cr = xa_air_parse_clauses_loop(clauses, None, None, None)
                if al_truthy(xa_air_err_p(ar)):
                    return ar
                elif al_truthy(xa_air_err_p(cr)):
                    return cr
                else:
                    return xa_air_finish_term(op, tail(ar), tail(cr))
        else:
            split = xa_air_split_tail_clauses_loop(reverse(tail(form)), None)
            raw_args = head(split)
            clauses = tail(split)
            ar = xa_air_parse_op_args(op, raw_args)
            cr = xa_air_parse_clauses_loop(clauses, None, None, None)
            if al_truthy(xa_air_err_p(ar)):
                return ar
            elif al_truthy(xa_air_err_p(cr)):
                return cr
            else:
                return xa_air_finish_term(op, tail(ar), tail(cr))

# Tests whether an opcode mnemonic names a block terminator rather than an ordinary instruction.
def xa_air_term_op_p(op):
    info = xa_air_op_info_term(op)
    return al_bool((not (info is None)))

# Tail-recursively parses a list of non-empty symbol or string attribute tags.
def xa_air_parse_str_attrs_loop(xs, acc):
    if (xs is None):
        return xa_air_ok(reverse(acc))
    else:
        s = xa_air_ident_str(head(xs))
        if stringp(s):
            return xa_air_parse_str_attrs_loop(tail(xs), cons(s, acc))
        else:
            return xa_air_err("air-parse: attr must be non-empty symbol or string")

# Parses a block's body forms into sequential instructions and requires the final form to be a terminator.
def xa_air_parse_blk_insts_loop(xs, acc):
    if (xs is None):
        return xa_air_err("air-parse: block missing terminator")
    elif (tail(xs) is None):
        lastf = head(xs)
        if (not (pairp(lastf) and al_truthy(xa_air_proper_list_p(lastf)))):
            return xa_air_err("air-parse: malformed block terminator")
        else:
            hd = xa_air_ident_str(head(lastf))
            if al_equal(hd, "="):
                return xa_air_err("air-parse: block cannot end with = instruction")
            elif (stringp(hd) and (not al_truthy(xa_air_term_op_p(hd))) and (not (xa_air_op_info(hd) is None))):
                return xa_air_err(("air-parse: block missing terminator after " + hd))
            else:
                tr = xa_air_parse_term(lastf)
                if al_truthy(xa_air_err_p(tr)):
                    return tr
                else:
                    return xa_air_ok(cons(reverse(acc), tail(tr)))
    else:
        ir = xa_air_parse_inst(head(xs))
        if al_truthy(xa_air_err_p(ir)):
            return ir
        else:
            return xa_air_parse_blk_insts_loop(tail(xs), cons(tail(ir), acc))

# Parses a (block name (params...) [(attrs ...)] insts... term) form into an air-blk record.
def xa_air_parse_block(form, blk_id):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)) and (xa_list_len(form) >= 4))):
        return xa_air_err("air-parse: malformed block form")
    else:
        hd = xa_air_ident_str(head(form))
        bname = xa_air_ident_str(nth(1, form))
        pforms = nth(2, form)
        rest = tail(tail(tail(form)))
        if (not al_equal(hd, "block")):
            return xa_air_err("air-parse: expected (block ...)")
        elif (bname is None):
            return xa_air_err("air-parse: block name must be non-empty symbol or string")
        elif (not al_truthy(xa_air_proper_list_p(pforms))):
            return xa_air_err("air-parse: block params must be a proper list")
        else:
            pr = xa_air_parse_params_loop(pforms, None)
            if al_truthy(xa_air_err_p(pr)):
                return pr
            else:
                has_attrs = (
                    (
                        (
                            al_equal(xa_air_ident_str(head(head(rest))), "attrs")
                            if al_truthy(xa_air_proper_list_p(head(rest)))
                            else None
                        )
                        if pairp(head(rest))
                        else None
                    )
                    if pairp(rest)
                    else None
                )
                ar = (
                    xa_air_parse_str_attrs_loop(tail(head(rest)), None)
                    if al_truthy(has_attrs)
                    else xa_air_ok(None)
                )
                body = (tail(rest) if al_truthy(has_attrs) else rest)
                if al_truthy(xa_air_err_p(ar)):
                    return ar
                else:
                    br1 = xa_air_parse_blk_insts_loop(body, None)
                    if al_truthy(xa_air_err_p(br1)):
                        return br1
                    else:
                        ilist = head(tail(br1))
                        term = tail(tail(br1))
                        return xa_air_ok(xa_air_mk_blk(blk_id, bname, tail(pr), xa_air_list_to_vec(ilist), term, tail(ar)))

# Registers block parameter SSA bindings into the function value table, rejecting duplicate names.
def xa_air_reg_params_valtbl(params, blk_id, valtbl, valord_rev, vid):
    if (params is None):
        return xa_air_ok([valtbl, valord_rev, vid])
    else:
        p = head(params)
        pname = nth(0, p)
        pty = nth(1, p)
        pfacts = nth(2, p)
        if al_truthy(xa_sb_has_p(pname, valtbl)):
            return xa_air_err(("air-parse: duplicate SSA value " + pname))
        else:
            return xa_air_reg_params_valtbl(tail(params), blk_id, xa_sb_put(pname, [vid, pty, pfacts, blk_id, -1, "param"], valtbl), cons(pname, valord_rev), al_wrap((vid + 1)))

# Registers an instruction's SSA destination bindings into the value table, rejecting duplicate names.
def xa_air_reg_dsts_valtbl(dsts, op, facts, blk_id, idx, valtbl, valord_rev, vid):
    if (dsts is None):
        return xa_air_ok([valtbl, valord_rev, vid])
    else:
        d = head(dsts)
        dname = nth(0, d)
        dty = nth(1, d)
        if al_truthy(xa_sb_has_p(dname, valtbl)):
            return xa_air_err(("air-parse: duplicate SSA value " + dname))
        else:
            return xa_air_reg_dsts_valtbl(tail(dsts), op, facts, blk_id, idx, xa_sb_put(dname, [vid, dty, facts, blk_id, idx, op], valtbl), cons(dname, valord_rev), al_wrap((vid + 1)))

# Walks all instructions in a block to populate the function's SSA value table and definition order.
def xa_air_reg_insts_valtbl(insts, i, n, blk_id, valtbl, valord_rev, vid):
    if (i >= n):
        return xa_air_ok([valtbl, valord_rev, vid])
    else:
        ins = al_vec_ref(insts, i)
        dsts = xa_air_inst_dsts(ins)
        op = xa_air_inst_op(ins)
        facts = xa_air_inst_facts(ins)
        str_2 = xa_air_reg_dsts_valtbl(dsts, op, facts, blk_id, i, valtbl, valord_rev, vid)
        if al_truthy(xa_air_err_p(str_2)):
            return str_2
        else:
            st = tail(str_2)
            return xa_air_reg_insts_valtbl(insts, al_wrap((i + 1)), n, blk_id, nth(0, st), nth(1, st), nth(2, st))

# Parses all blocks in a function while building its value table, definition order, and block-name index.
def xa_air_parse_blocks_loop(bforms, blk_id, blk_acc, valtbl, valord_rev, vid, blkidx):
    if (bforms is None):
        return xa_air_ok([reverse(blk_acc), valtbl, reverse(valord_rev), blkidx])
    else:
        br1 = xa_air_parse_block(head(bforms), blk_id)
        if al_truthy(xa_air_err_p(br1)):
            return br1
        else:
            blk = tail(br1)
            bname = xa_air_blk_name(blk)
            nblkidx = (xa_sb_put(bname, blk_id, blkidx) if (not al_truthy(xa_sb_has_p(bname, blkidx))) else blkidx)
            stpr = xa_air_reg_params_valtbl(xa_air_blk_params(blk), blk_id, valtbl, valord_rev, vid)
            if al_truthy(xa_air_err_p(stpr)):
                return stpr
            else:
                stp = tail(stpr)
                insts = xa_air_blk_insts(blk)
                stir = xa_air_reg_insts_valtbl(insts, 0, al_len(insts), blk_id, nth(0, stp), nth(1, stp), nth(2, stp))
                if al_truthy(xa_air_err_p(stir)):
                    return stir
                else:
                    sti = tail(stir)
                    return xa_air_parse_blocks_loop(tail(bforms), al_wrap((blk_id + 1)), cons(blk, blk_acc), nth(0, sti), nth(1, sti), nth(2, sti), nblkidx)

# Validates that an (entry ...) function attribute lists at least one valid exported alias.
def xa_air_entry_attr_valid_p(xs):
    return (xa_air_entry_aliases_ok_p(xs) if pairp(xs) else None)

# Checks that every entry-point alias in an (entry ...) attribute is a non-empty string or non-t symbol.
def xa_air_entry_aliases_ok_p(xs):
    if (xs is None):
        return True
    else:
        a = head(xs)
        if ((stringp(a) and (al_len(a) > 0)) or
            (symbolp(a) and (not al_equal(a, True)) and (al_len(symbol_to_string(a)) > 0))):
            return xa_air_entry_aliases_ok_p(tail(xs))
        else:
            return None

# Parses a function's (attrs ...) clause, folding effects/caps bitmasks and preserving extra attributes.
def xa_air_parse_fn_attrs_loop(xs, effs, caps, attrs):
    if (xs is None):
        return xa_air_ok([effs, caps, reverse(attrs)])
    else:
        x = head(xs)
        if (pairp(x) and
            al_truthy(xa_air_proper_list_p(x)) and
            al_equal(xa_air_ident_str(head(x)), "effects")):
            er = xa_air_parse_effs_loop(tail(x), effs)
            if al_truthy(xa_air_err_p(er)):
                return er
            else:
                return xa_air_parse_fn_attrs_loop(tail(xs), tail(er), caps, attrs)
        elif (pairp(x) and
            al_truthy(xa_air_proper_list_p(x)) and
            al_equal(xa_air_ident_str(head(x)), "caps")):
            cr = xa_air_parse_caps_loop(tail(x), caps)
            if al_truthy(xa_air_err_p(cr)):
                return cr
            else:
                return xa_air_parse_fn_attrs_loop(tail(xs), effs, tail(cr), attrs)
        elif (pairp(x) and
            al_truthy(xa_air_proper_list_p(x)) and
            al_equal(xa_air_ident_str(head(x)), "entry")):
            if al_truthy(xa_air_entry_attr_valid_p(tail(x))):
                return xa_air_parse_fn_attrs_loop(tail(xs), effs, caps, cons(cons(sym("entry"), tail(x)), attrs))
            else:
                return xa_air_err("air-parse: (entry ...) requires non-empty string or symbol aliases")
        elif (symbolp(x) or stringp(x)):
            s = xa_air_ident_str(x)
            if stringp(s):
                return xa_air_parse_fn_attrs_loop(tail(xs), effs, caps, cons(s, attrs))
            else:
                return xa_air_err("air-parse: empty function attr")
        elif (pairp(x) and al_truthy(xa_air_proper_list_p(x))):
            return xa_air_parse_fn_attrs_loop(tail(xs), effs, caps, cons(x, attrs))
        else:
            return xa_air_err("air-parse: invalid function attr")

# Parses a (func name (params) [-> (rets)] [(attrs ...)] blocks...) form into an air-fn record.
def xa_air_parse_func(form):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)) and (xa_list_len(form) >= 4))):
        return xa_air_err("air-parse: malformed func form")
    else:
        hd = xa_air_ident_str(head(form))
        fname = xa_air_ident_str(nth(1, form))
        pforms = nth(2, form)
        after_p = tail(tail(tail(form)))
        if (not al_equal(hd, "func")):
            return xa_air_err("air-parse: expected (func ...)")
        elif (fname is None):
            return xa_air_err("air-parse: func name must be non-empty symbol or string")
        elif (not al_truthy(xa_air_proper_list_p(pforms))):
            return xa_air_err("air-parse: func params must be a proper list")
        else:
            pr = xa_air_parse_params_loop(pforms, None)
            if al_truthy(xa_air_err_p(pr)):
                return pr
            else:
                dpr = xa_air_check_dup_params_loop(tail(pr), None)
                if al_truthy(xa_air_err_p(dpr)):
                    return dpr
                else:
                    has_arrow = (pairp(after_p) and al_equal(xa_air_ident_str(head(after_p)), "->"))
                    rr = (
                        (
                            xa_air_parse_rets_loop(nth(1, after_p), None)
                            if (pairp(tail(after_p)) and al_truthy(xa_air_proper_list_p(nth(1, after_p))))
                            else xa_air_err("air-parse: -> must be followed by proper return type list")
                        )
                        if al_truthy(has_arrow)
                        else xa_air_ok(None)
                    )
                    body0 = (tail(tail(after_p)) if al_truthy(has_arrow) else after_p)
                    if al_truthy(xa_air_err_p(rr)):
                        return rr
                    else:
                        has_attrs = (
                            (
                                (
                                    al_equal(xa_air_ident_str(head(head(body0))), "attrs")
                                    if al_truthy(xa_air_proper_list_p(head(body0)))
                                    else None
                                )
                                if pairp(head(body0))
                                else None
                            )
                            if pairp(body0)
                            else None
                        )
                        ar = (
                            xa_air_parse_fn_attrs_loop(tail(head(body0)), 0, 0, None)
                            if al_truthy(has_attrs)
                            else xa_air_ok([0, 0, None])
                        )
                        bforms = (tail(body0) if al_truthy(has_attrs) else body0)
                        if al_truthy(xa_air_err_p(ar)):
                            return ar
                        elif (bforms is None):
                            return xa_air_err("air-parse: func requires at least one block")
                        else:
                            br1 = xa_air_parse_blocks_loop(bforms, 0, None, None, None, 0, None)
                            if al_truthy(xa_air_err_p(br1)):
                                return br1
                            else:
                                ai = tail(ar)
                                bi = tail(br1)
                                return xa_air_ok(xa_air_mk_fn(fname, tail(pr), tail(rr), nth(0, ai), nth(1, ai), xa_air_list_to_vec(nth(0, bi)), nth(1, bi), nth(2, bi), nth(3, bi), nth(2, ai)))

# Tests whether a value is a non-float integer in the unsigned byte range 0..255.
def xa_air_v_byte_int_p(x):
    return (numberp(x) and (al_bool((not f64p(x))) and (al_bool((x >= 0)) and al_bool((x <= 255)))))

# Validates that a proper list contains only unsigned byte integers (0..255) for static data payloads.
def xa_air_v_byte_list_ok_p(xs):
    if (xs is None):
        return True
    elif pairp(xs):
        if al_truthy(xa_air_v_byte_int_p(head(xs))):
            return xa_air_v_byte_list_ok_p(tail(xs))
        else:
            return None
    else:
        return None

# Tail-recursively verifies that every element of a vector is an unsigned byte (0..255).
def xa_air_v_byte_vec_ok_loop(v, i, n):
    if (i >= n):
        return True
    elif al_truthy(xa_air_v_byte_int_p(al_vec_ref(v, i))):
        return xa_air_v_byte_vec_ok_loop(v, al_wrap((i + 1)), n)
    else:
        return None

# Tests whether a value is a vector of valid unsigned bytes (0..255).
def xa_air_v_byte_vec_ok_p(v):
    return (xa_air_v_byte_vec_ok_loop(v, 0, al_len(v)) if vecp(v) else None)

# Validates static (data ...) payload shapes for bytes (string/byte-list/byte-vec) and raw (plus integers).
def xa_air_v_data_payload_ok_p(kind, payload):
    if al_equal(kind, "bytes"):
        return (
            True
            if stringp(payload)
            else al_or(xa_air_v_byte_list_ok_p(payload), lambda: xa_air_v_byte_vec_ok_p(payload))
        )
    elif al_equal(kind, "raw"):
        return (
            True
            if (numberp(payload) and (not f64p(payload)))
            else (
                True
                if stringp(payload)
                else al_or(xa_air_v_byte_list_ok_p(payload), lambda: xa_air_v_byte_vec_ok_p(payload))
            )
        )
    else:
        return True

# Checks whether a static data kind is a known heap header kind, bytes, or raw.
def xa_air_data_kind_valid_p(k):
    return (al_bool((not (xa_air_kind_info(k) is None))) or (al_equal(k, "bytes") or al_equal(k, "raw")))

# Parses a module-level (data label kind payload) declaration after validating its kind and payload.
def xa_air_parse_data(form):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)) and al_equal(xa_list_len(form), 4))):
        return xa_air_err("air-parse: (data LABEL KIND PAYLOAD) expects 3 arguments")
    else:
        lbl = xa_air_ident_str(nth(1, form))
        kind = xa_air_ident_str(nth(2, form))
        payload = nth(3, form)
        if ((not stringp(lbl)) or (not stringp(kind))):
            return xa_air_err("air-parse: data label and kind must be non-empty symbols or strings")
        elif (not al_truthy(xa_air_data_kind_valid_p(kind))):
            return xa_air_err(("air-parse: invalid data kind " + kind))
        elif (not al_truthy(xa_air_v_data_payload_ok_p(kind, payload))):
            return xa_air_err(xa_cat4("air-parse: invalid ", kind, " data payload on ", lbl))
        else:
            return xa_air_ok([lbl, kind, payload])

# Partitions top-level module body forms into (attrs ...), (data ...), and (func ...) lists.
def xa_air_parse_mod_items(items, data_acc, fn_acc, attr_acc):
    if (items is None):
        return xa_air_ok([reverse(data_acc), reverse(fn_acc), reverse(attr_acc)])
    else:
        it = head(items)
        if (not (pairp(it) and al_truthy(xa_air_proper_list_p(it)))):
            return xa_air_err("air-parse: malformed module item")
        else:
            hd = xa_air_ident_str(head(it))
            if al_equal(hd, "attrs"):
                ar = xa_air_parse_str_attrs_loop(tail(it), None)
                if al_truthy(xa_air_err_p(ar)):
                    return ar
                else:
                    return xa_air_parse_mod_items(tail(items), data_acc, fn_acc, xa_rev_prepend(tail(ar), attr_acc))
            elif al_equal(hd, "data"):
                dr = xa_air_parse_data(it)
                if al_truthy(xa_air_err_p(dr)):
                    return dr
                else:
                    return xa_air_parse_mod_items(tail(items), cons(tail(dr), data_acc), fn_acc, attr_acc)
            elif al_equal(hd, "func"):
                fr = xa_air_parse_func(it)
                if al_truthy(xa_air_err_p(fr)):
                    return fr
                else:
                    return xa_air_parse_mod_items(tail(items), data_acc, cons(tail(fr), fn_acc), attr_acc)
            else:
                return xa_air_err(("air-parse: unknown module item " + (hd if stringp(hd) else "")))

# Parses an (air-module name ...) S-expression into a complete air-mod record.
def xa_air_parse_mod(form):
    if (not (pairp(form) and al_truthy(xa_air_proper_list_p(form)) and (xa_list_len(form) >= 2))):
        return xa_air_err("air-parse: expected (air-module NAME ...)")
    else:
        hd = xa_air_ident_str(head(form))
        mname = xa_air_ident_str(nth(1, form))
        if (not al_equal(hd, "air-module")):
            return xa_air_err("air-parse: expected air-module")
        elif (mname is None):
            return xa_air_err("air-parse: module name must be non-empty symbol or string")
        else:
            ir = xa_air_parse_mod_items(tail(tail(form)), None, None, None)
            if al_truthy(xa_air_err_p(ir)):
                return ir
            else:
                info = tail(ir)
                return xa_air_ok(xa_air_mk_mod(mname, nth(0, info), nth(1, info), nth(2, info)))

# Reads textual AIR source via xa-std-parse-lisp and parses its single top-level air-module.
def xa_air_parse_str(src):
    if (not stringp(src)):
        return xa_air_err("air-parse: expected string source")
    else:
        forms = xa_std_parse_lisp(src)
        if (forms is None):
            return xa_air_err("air-parse: empty input")
        elif (not al_truthy(xa_air_proper_list_p(forms))):
            return xa_air_err("air-parse: malformed top-level forms")
        elif pairp(tail(forms)):
            return xa_air_err("air-parse: expected single air-module form")
        else:
            return xa_air_parse_mod(head(forms))

# Renders a normalized scalar or SIMD vector AIR type to its canonical S-expression string.
def xa_air_fmt_type(ty) -> str:
    if stringp(ty):
        return xa_air_sym_repr(ty)
    elif (pairp(ty) and al_equal(head(ty), sym("vec"))):
        return xa_cat5("(v ", xa_air_sym_repr(nth(1, ty)), " ", number_to_string(nth(2, ty)), ")")
    else:
        return "val"

# Renders an atomic or structured AIR refinement fact (kind, tag, range, len-of) to canonical text.
def xa_air_fmt_fact(f) -> str:
    if stringp(f):
        return xa_air_sym_repr(f)
    elif pairp(f):
        hd = head(f)
        if al_equal(hd, "kind"):
            return ("(kind " + (xa_air_sym_repr(nth(1, f)) + ")"))
        elif al_equal(hd, "tag"):
            return ("(tag " + (number_to_string(nth(1, f)) + ")"))
        elif al_equal(hd, "range"):
            return xa_cat5("(range ", number_to_string(nth(1, f)), " ", number_to_string(nth(2, f)), ")")
        elif al_equal(hd, "len-of"):
            return ("(len-of " + (xa_air_sym_repr(nth(1, f)) + ")"))
        else:
            return xa_std_format_sexp(f)
    else:
        return xa_std_format_sexp(f)

# Tail-recursively formats a list of refinement facts into printable strings.
def xa_air_fmt_facts_loop(fs: list[Any], acc: XaAirStrList) -> XaAirStrList:
    return xa_air_map_list_loop(xa_air_fmt_fact, fs, acc)

# Formats a function or block parameter as (name type) or (name type (facts...)).
def xa_air_fmt_param(p: list[Any]) -> str:
    nm = xa_air_sym_repr(nth(0, p))
    ty = xa_air_fmt_type(nth(1, p))
    fs = nth(2, p)
    if (fs is None):
        return xa_cat5("(", nm, " ", ty, ")")
    else:
        return xa_cat5("(", nm, " ", ty, xa_cat3(" (", xa_air_join_sp(xa_air_fmt_facts_loop(fs, None)), "))"))

# Formats a parameter list as a parenthesized, space-separated sequence.
def xa_air_fmt_params_loop(ps: list[Any], acc: XaAirStrList) -> str:
    if (ps is None):
        return xa_cat3("(", xa_air_join_sp(reverse(acc)), ")")
    else:
        return xa_air_fmt_params_loop(tail(ps), cons(xa_air_fmt_param(head(ps)), acc))

# Formats a function's return type list as a parenthesized, space-separated sequence.
def xa_air_fmt_rets_loop(rs: list[Any], acc: XaAirStrList) -> str:
    if (rs is None):
        return xa_cat3("(", xa_air_join_sp(reverse(acc)), ")")
    else:
        return xa_air_fmt_rets_loop(tail(rs), cons(xa_air_fmt_type(head(rs)), acc))

# Renders a float immediate as (f literal) for hex/numeric literals or (f "str") for special values.
def xa_air_fmt_imm_f(s: str) -> str:
    if (al_truthy(xa_air_hex_imm_p(s)) or al_truthy(xa_std_fl_lit_p(s))):
        return xa_cat3("(f ", s, ")")
    else:
        return xa_cat3("(f ", xa_std_escape_str(s), ")")

# Renders a non-block-ref AIR operand (SSA var or tagged immediate) into canonical syntax.
def xa_air_fmt_simple_operand(opnd) -> str:
    if (not pairp(opnd)):
        return xa_std_format_sexp(opnd)
    else:
        tag = head(opnd)
        if al_equal(tag, sym("var")):
            return xa_air_sym_repr(nth(1, opnd))
        elif al_equal(tag, sym("imm-i")):
            return xa_cat3("(i ", number_to_string(nth(1, opnd)), ")")
        elif al_equal(tag, sym("imm-f")):
            return xa_air_fmt_imm_f(nth(1, opnd))
        elif al_equal(tag, sym("imm-nil")):
            return "nil"
        elif al_equal(tag, sym("imm-t")):
            return "t"
        elif al_equal(tag, sym("imm-sym")):
            return xa_cat3("(sym ", xa_air_sym_repr(nth(1, opnd)), ")")
        elif al_equal(tag, sym("imm-str")):
            return xa_cat3("(str ", xa_std_escape_str(nth(1, opnd)), ")")
        elif al_equal(tag, sym("imm-data")):
            return xa_cat3("(data ", xa_air_sym_repr(nth(1, opnd)), ")")
        elif al_equal(tag, sym("imm-type")):
            return xa_cat3("(type ", xa_air_fmt_type(nth(1, opnd)), ")")
        elif al_equal(tag, sym("imm-kind")):
            return xa_cat3("(kind ", xa_air_sym_repr(nth(1, opnd)), ")")
        elif al_equal(tag, sym("imm-fact")):
            return xa_cat3("(fact ", xa_air_fmt_fact(nth(1, opnd)), ")")
        elif al_equal(tag, sym("blk-ref")):
            raise RuntimeError("air-print: nested blk-ref not allowed in block-ref args")
        else:
            return xa_std_format_sexp(opnd)

# Tail-recursively formats a list of simple operands into canonical text fragments.
def xa_air_fmt_simple_op_list_loop(xs: list[Any], acc: XaAirStrList) -> XaAirStrList:
    return xa_air_map_list_loop(xa_air_fmt_simple_operand, xs, acc)

# Renders a block reference as a parenthesized (label args...) form (used in switch and h.case arms).
def xa_air_fmt_blk_ref_list(br1: list[Any]) -> str:
    bn = xa_air_sym_repr(nth(1, br1))
    args = nth(2, br1)
    if (args is None):
        return xa_cat3("(", bn, ")")
    else:
        return xa_cat4("(", bn, " ", (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(args, None)) + ")"))

# Renders a br target as bare label when nullary or (label args...) when passing block arguments.
def xa_air_fmt_blk_ref_br(br1: list[Any]) -> str:
    bn = xa_air_sym_repr(nth(1, br1))
    args = nth(2, br1)
    if (args is None):
        return bn
    else:
        return xa_cat4("(", bn, " ", (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(args, None)) + ")"))

# Renders a switch arm key as a decimal integer or canonical AIR symbol.
def xa_air_fmt_sw_key(k) -> str:
    if numberp(k):
        return number_to_string(k)
    else:
        return xa_air_sym_repr(k)

# Renders a (sw-arm key blk-ref) entry as (key (label args...)).
def xa_air_fmt_sw_arm(arm: list[Any]) -> str:
    k = xa_air_fmt_sw_key(nth(1, arm))
    br1 = xa_air_fmt_blk_ref_list(nth(2, arm))
    return xa_cat5("(", k, " ", br1, ")")

# Renders any instruction operand, including (blk label args...) references and sw-arm entries.
def xa_air_fmt_operand(opnd) -> str:
    if (not pairp(opnd)):
        return xa_std_format_sexp(opnd)
    else:
        tag = head(opnd)
        if al_equal(tag, sym("blk-ref")):
            bn = xa_air_sym_repr(nth(1, opnd))
            args = nth(2, opnd)
            if (args is None):
                return xa_cat3("(blk ", bn, ")")
            else:
                return xa_cat3("(blk ", bn, (" " + (xa_air_join_sp(xa_air_fmt_simple_op_list_loop(args, None)) + ")")))
        elif al_equal(tag, sym("sw-arm")):
            return xa_air_fmt_sw_arm(opnd)
        else:
            return xa_air_fmt_simple_operand(opnd)

# Tail-recursively formats a list of general AIR operands into canonical strings.
def xa_air_fmt_op_list_loop(xs: list[Any], acc: XaAirStrList) -> XaAirStrList:
    return xa_air_map_list_loop(xa_air_fmt_operand, xs, acc)

# Renders an attribute entry as its dedicated clause (ord/reuse/cap/eff) or generic (attr k v).
def xa_air_fmt_attr(kv):
    if (not (pairp(kv) and pairp(tail(kv)))):
        return xa_cat3("(attr unknown ", xa_std_format_sexp(kv), ")")
    else:
        k = nth(0, kv)
        v = nth(1, kv)
        if al_equal(k, "ord"):
            return xa_cat3("(ord ", (xa_air_sym_repr(v) if stringp(v) else xa_std_format_sexp(v)), ")")
        elif al_equal(k, "reuse"):
            if (v is None):
                return "(reuse nil)"
            else:
                return "(reuse t)"
        elif al_equal(k, "cap"):
            return xa_cat3("(cap ", (xa_air_sym_repr(v) if stringp(v) else xa_std_format_sexp(v)), ")")
        elif al_equal(k, "eff"):
            if numberp(v):
                names = xa_air_eff_names(v)
                if (names is None):
                    return "(eff 0)"
                else:
                    return xa_cat3("(eff ", xa_air_join_sp(names), ")")
            else:
                return xa_cat3("(eff ", (xa_air_sym_repr(v) if stringp(v) else xa_std_format_sexp(v)), ")")
        else:
            return xa_cat5(
                "(attr ",
                (xa_air_sym_repr(k) if stringp(k) else xa_std_format_sexp(k)),
                " ",
                xa_std_format_sexp(v),
                ")"
            )

# Tail-recursively formats an instruction or terminator attribute list into trailing clause strings.
def xa_air_fmt_attrs_clauses(attrs, acc):
    if (attrs is None):
        return reverse(acc)
    else:
        return xa_air_fmt_attrs_clauses(tail(attrs), cons(xa_air_fmt_attr(head(attrs)), acc))

# Assembles trailing (facts ...), (src ...), and attribute clauses for canonical printing.
def xa_air_fmt_tail_clauses(facts, src, attrs):
    c1 = (
        None
        if (facts is None)
        else [xa_cat3("(facts ", xa_air_join_sp(xa_air_fmt_facts_loop(facts, None)), ")")]
    )
    c2 = (c1 if (src is None) else xa_append_fast(c1, [xa_cat3("(src ", number_to_string(src), ")")]))
    c3 = (c2 if (attrs is None) else xa_append_fast(c2, xa_air_fmt_attrs_clauses(attrs, None)))
    return c3

# Formats a single SSA destination binding as (name type).
def xa_air_fmt_dst(d):
    return xa_cat5("(", xa_air_sym_repr(nth(0, d)), " ", xa_air_fmt_type(nth(1, d)), ")")

# Formats a multi-value SSA destination list as ((v1 t1) (v2 t2) ...).
def xa_air_fmt_dsts_loop(ds, acc):
    if (ds is None):
        return xa_cat3("(", xa_air_join_sp(reverse(acc)), ")")
    else:
        return xa_air_fmt_dsts_loop(tail(ds), cons(xa_air_fmt_dst(head(ds)), acc))

# Formats an instruction's destination list, omitting outer parens for single-result bindings.
def xa_air_fmt_dsts(ds):
    if (tail(ds) is None):
        return xa_air_fmt_dst(head(ds))
    else:
        return xa_air_fmt_dsts_loop(ds, None)

# Separates h.case arguments into formatted arms, the optional default block ref, and trailing operands.
def xa_air_split_hcase_args(xs, arms_acc, def_blk, extra_acc):
    if (xs is None):
        return [reverse(arms_acc), def_blk, reverse(extra_acc)]
    else:
        x = head(xs)
        if (pairp(x) and al_equal(head(x), sym("sw-arm")) and (def_blk is None) and (extra_acc is None)):
            return xa_air_split_hcase_args(tail(xs), cons(xa_air_fmt_sw_arm(x), arms_acc), def_blk, extra_acc)
        elif (pairp(x) and al_equal(head(x), sym("blk-ref")) and (def_blk is None) and (extra_acc is None)):
            return xa_air_split_hcase_args(tail(xs), arms_acc, x, extra_acc)
        else:
            return xa_air_split_hcase_args(tail(xs), arms_acc, def_blk, cons(xa_air_fmt_operand(x), extra_acc))

# Formats h.case into its canonical grouped-arms and (default ...) token sequence.
def xa_air_fmt_hcase_parts(args):
    if (args is None):
        return ["h.case"]
    else:
        vstr = xa_air_fmt_operand(head(args))
        hc = xa_air_split_hcase_args(tail(args), None, None, None)
        arms = nth(0, hc)
        def_blk = nth(1, hc)
        extras = nth(2, hc)
        arms_str = xa_cat3("(", xa_air_join_sp(arms), ")")
        p1 = ["h.case", vstr, arms_str]
        p2 = (
            p1
            if (def_blk is None)
            else xa_append_fast(p1, [xa_cat3("(default ", xa_air_fmt_blk_ref_list(def_blk), ")")])
        )
        return xa_append_fast(p2, extras)

# Renders the (op args...) RHS expression of an assignment instruction, special-casing h.case.
def xa_air_fmt_call_str(op, args):
    if al_equal(op, "h.case"):
        return xa_cat3("(", xa_air_join_sp(xa_air_fmt_hcase_parts(args)), ")")
    else:
        sop = xa_air_sym_repr(op)
        if (args is None):
            return xa_cat3("(", sop, ")")
        else:
            return xa_cat5("(", sop, " ", xa_air_join_sp(xa_air_fmt_op_list_loop(args, None)), ")")

# Renders a single AIR instruction line (assignment or void form) with 6-space indentation and clauses.
def xa_air_fmt_inst(ins):
    dsts = xa_air_inst_dsts(ins)
    op = xa_air_inst_op(ins)
    args = xa_air_inst_args(ins)
    facts = xa_air_inst_facts(ins)
    src = xa_air_inst_src(ins)
    attrs = xa_air_inst_attrs(ins)
    clauses = xa_air_fmt_tail_clauses(facts, src, attrs)
    if (dsts is None):
        base_parts = (
            xa_air_fmt_hcase_parts(args)
            if al_equal(op, "h.case")
            else cons(xa_air_sym_repr(op), xa_air_fmt_op_list_loop(args, None))
        )
        parts = xa_append_fast(base_parts, clauses)
        return xa_cat3("      (", xa_air_join_sp(parts), ")")
    else:
        dstr = xa_air_fmt_dsts(dsts)
        cstr = xa_air_fmt_call_str(op, args)
        if (clauses is None):
            return xa_cat5("      (= ", dstr, " ", cstr, ")")
        else:
            return xa_cat5("      (= ", dstr, (" " + cstr), (" " + xa_air_join_sp(clauses)), ")")

# Splits a switch terminator's argument tail into formatted arms and the final default block ref.
def xa_air_fmt_switch_arms(xs, arms_acc):
    if (xs is None):
        return cons(reverse(arms_acc), None)
    elif (tail(xs) is None):
        return cons(reverse(arms_acc), head(xs))
    else:
        return xa_air_fmt_switch_arms(tail(xs), cons(xa_air_fmt_sw_arm(head(xs)), arms_acc))

# Renders a block's terminator line with canonical syntax for jump, br, switch, and general terminators.
def xa_air_fmt_term(tm):
    op = xa_air_term_op(tm)
    args = xa_air_term_args(tm)
    src = xa_air_term_src(tm)
    attrs = xa_air_term_attrs(tm)
    clauses = xa_air_fmt_tail_clauses(None, src, attrs)
    core = ((
        lambda br1:
            (
                lambda bn:
                    (lambda bargs: cons("jump", cons(bn, xa_air_fmt_simple_op_list_loop(bargs, None))))(nth(2, br1))
            )(xa_air_sym_repr(nth(1, br1)))
    )(head(args)) if (al_equal(op, "jump") and
        pairp(args) and
        pairp(head(args)) and
        al_equal(head(head(args)), sym("blk-ref"))) else ([
        "br",
        xa_air_fmt_operand(nth(0, args)),
        xa_air_fmt_blk_ref_br(nth(1, args)),
        xa_air_fmt_blk_ref_br(nth(2, args))
    ] if (al_equal(op, "br") and al_equal(xa_list_len(args), 3)) else ((
        lambda vstr:
            (
                lambda sa:
                    (
                        lambda arms_str:
                            (
                                lambda def_str:
                                    ["switch", vstr, arms_str, def_str]
                            )(xa_cat3("(default ", xa_air_fmt_blk_ref_list(tail(sa)), ")"))
                    )(xa_cat3("(", xa_air_join_sp(head(sa)), ")"))
            )(xa_air_fmt_switch_arms(tail(args), None))
    )(xa_air_fmt_operand(head(args))) if (al_equal(op, "switch") and (xa_list_len(args) >= 2)) else cons(xa_air_sym_repr(op), xa_air_fmt_op_list_loop(args, None)))))
    return xa_cat3("      (", xa_air_join_sp(xa_append_fast(core, clauses)), ")")

# Tail-recursively formats a list of attribute symbol names using canonical escaping.
def xa_air_fmt_sym_list(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        return xa_air_fmt_sym_list(tail(xs), cons(xa_air_sym_repr(head(xs)), acc))

# Appends all formatted instructions of a basic block onto a reversed string accumulator.
def xa_air_fmt_blk_insts(insts, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_fmt_blk_insts(insts, al_wrap((i + 1)), n, cons("\n", cons(xa_air_fmt_inst(al_vec_ref(insts, i)), acc)))

# Appends a formatted (block ...) form (header, attrs, instructions, terminator) onto a reversed accumulator.
def xa_air_fmt_block(blk, acc):
    bname = xa_air_sym_repr(xa_air_blk_name(blk))
    pstr = xa_air_fmt_params_loop(xa_air_blk_params(blk), None)
    attrs = xa_air_blk_attrs(blk)
    insts = xa_air_blk_insts(blk)
    term = xa_air_blk_term(blk)
    acc1 = cons("\n", cons(xa_cat4("    (block ", bname, " ", pstr), acc))
    acc2 = (
        acc1
        if (attrs is None)
        else cons(
            "\n",
            cons(xa_cat3("      (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(attrs, None)), ")"), acc1)
        )
    )
    acc3 = xa_air_fmt_blk_insts(insts, 0, al_len(insts), acc2)
    acc4 = cons(")", cons(xa_air_fmt_term(term), acc3))
    return acc4

# Appends all formatted basic blocks of a function onto a reversed string accumulator.
def xa_air_fmt_fn_blocks(blocks, i, n, acc):
    if (i >= n):
        return acc
    else:
        return xa_air_fmt_fn_blocks(blocks, al_wrap((i + 1)), n, xa_air_fmt_block(al_vec_ref(blocks, i), cons("\n", acc)))

# Formats non-effects/non-caps function attributes for inclusion in a function's (attrs ...) clause.
def xa_air_fmt_fn_extra_attrs(xs, acc):
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        return xa_air_fmt_fn_extra_attrs(tail(xs), cons((xa_air_sym_repr(x) if stringp(x) else xa_std_format_sexp(x)), acc))

# Collects formatted (effects ...), (caps ...), and extra attribute entries for a function header.
def xa_air_fmt_fn_attrs(fn):
    effs = xa_air_fn_effects(fn)
    caps = xa_air_fn_caps(fn)
    extra = xa_air_fn_attrs(fn)
    p1 = (
        None
        if al_equal(effs, 0)
        else [xa_cat3("(effects ", xa_air_join_sp(xa_air_eff_names(effs)), ")")]
    )
    p2 = (
        p1
        if al_equal(caps, 0)
        else xa_append_fast(p1, [xa_cat3("(caps ", xa_air_join_sp(xa_air_cap_names(caps)), ")")])
    )
    p3 = (p2 if (extra is None) else xa_append_fast(p2, xa_air_fmt_fn_extra_attrs(extra, None)))
    return p3

# Appends a complete formatted (func ...) definition onto a reversed string accumulator.
def xa_air_fmt_fn_into(fn, acc):
    fname = xa_air_sym_repr(xa_air_fn_name(fn))
    pstr = xa_air_fmt_params_loop(xa_air_fn_params(fn), None)
    rstr = xa_air_fmt_rets_loop(xa_air_fn_rets(fn), None)
    fattrs = xa_air_fmt_fn_attrs(fn)
    blocks = xa_air_fn_blocks(fn)
    hdr = xa_cat5("  (func ", fname, " ", pstr, (" -> " + rstr))
    acc1 = cons(hdr, acc)
    __th_1 = (
        acc1
        if (fattrs is None)
        else cons(xa_cat3("    (attrs ", xa_air_join_sp(fattrs), ")"), cons("\n", acc1))
    )
    __th_2 = xa_air_fmt_fn_blocks(blocks, 0, al_len(blocks), __th_1)
    return cons(")", __th_2)

# Renders a single air-fn record to a canonical S-expression string.
def xa_air_print_fn(fn):
    return xa_join_rev(xa_air_fmt_fn_into(fn, None))

# Appends all formatted (data ...) declarations of a module onto a reversed string accumulator.
def xa_air_fmt_mod_data(ds, acc):
    if (ds is None):
        return acc
    else:
        d = head(ds)
        line = xa_cat5(
            "  (data ",
            xa_air_sym_repr(nth(0, d)),
            " ",
            xa_air_sym_repr(nth(1, d)),
            (" " + (xa_std_format_sexp(nth(2, d)) + ")"))
        )
        return xa_air_fmt_mod_data(tail(ds), cons(line, cons("\n", acc)))

# Appends all formatted (func ...) definitions of a module onto a reversed string accumulator.
def xa_air_fmt_mod_funcs(fns, acc):
    if (fns is None):
        return acc
    else:
        return xa_air_fmt_mod_funcs(tail(fns), xa_air_fmt_fn_into(head(fns), cons("\n", acc)))

# Renders a complete air-mod record to a canonical round-trippable S-expression string.
def xa_air_print_mod(mod):
    mname = xa_air_sym_repr(xa_air_mod_name(mod))
    attrs = xa_air_mod_attrs(mod)
    data = xa_air_mod_data(mod)
    funcs = xa_air_mod_funcs(mod)
    acc0 = [("(air-module " + mname)]
    __th_1 = (
        acc0
        if (attrs is None)
        else cons(xa_cat3("  (attrs ", xa_air_join_sp(xa_air_fmt_sym_list(attrs, None)), ")"), cons("\n", acc0))
    )
    __th_2 = xa_air_fmt_mod_data(data, __th_1)
    __th_3 = xa_air_fmt_mod_funcs(funcs, __th_2)
    __th_4 = cons(")", __th_3)
    return xa_join_rev(__th_4)

# Formats a verifier diagnostic prefixed with [AIR verify], function name, optional block, and src span.
def xa_air_v_err_fmt(fn_name, blk_name, src, msg: str) -> str:
    p0 = ("[AIR verify] " + str(fn_name))
    p1 = (p0 if (blk_name is None) else xa_cat4(p0, " (", str(blk_name), ")"))
    p2 = (p1 if (src is None) else xa_cat4(p1, " (src ", str(src), ")"))
    return xa_cat3(p2, ": ", msg)

# Prepends a formatted AIR verifier diagnostic message to the accumulated error list.
def xa_air_v_push_err(errs: XaAirStrList, fn_name, blk_name, src, msg: str) -> XaAirStrList:
    return cons(xa_air_v_err_fmt(fn_name, blk_name, src, msg), errs)

# Returns the number of basic blocks whether stored as a vector or a plain list.
def xa_air_v_nblks(blocks) -> int:
    if vecp(blocks):
        return al_len(blocks)
    else:
        return xa_list_len(blocks)

# Indexes the i-th basic block in the compiler's vector representation or in a list fixture.
def xa_air_v_blk_at(blocks, i: int):
    if pairp(blocks):
        return nth(i, blocks)
    elif (blocks is None):
        return None
    else:
        return al_vec_ref(blocks, i)

# Returns the instruction count of a block whether stored as a vector or a list.
def xa_air_v_ninsts(insts) -> int:
    if vecp(insts):
        return al_len(insts)
    else:
        return xa_list_len(insts)

# Indexes the i-th instruction in the compiler's vector representation or in a list fixture.
def xa_air_v_inst_at(insts, i: int):
    if pairp(insts):
        return nth(i, insts)
    elif (insts is None):
        return None
    else:
        return al_vec_ref(insts, i)

# Safely extracts the SSA name from a (name type [facts]) parameter entry.
def xa_air_v_param_name(p):
    if pairp(p):
        return head(p)
    else:
        return None

# Safely extracts the AIR type from a parameter entry.
def xa_air_v_param_type(p):
    if (pairp(p) and pairp(tail(p))):
        return nth(1, p)
    else:
        return None

# Safely extracts the refinement fact list from a parameter entry.
def xa_air_v_param_facts(p):
    if (pairp(p) and pairp(tail(p)) and pairp(tail(tail(p)))):
        return nth(2, p)
    else:
        return None

# Safely extracts the SSA variable name from a (name type) instruction destination.
def xa_air_v_dst_name(d):
    if pairp(d):
        return head(d)
    else:
        return None

# Safely extracts the AIR type from a (name type) instruction destination.
def xa_air_v_dst_type(d):
    if (pairp(d) and pairp(tail(d))):
        return nth(1, d)
    else:
        return None

# Safely extracts the leading tag symbol (var, imm-i, blk-ref, etc.) from a parsed operand.
def xa_air_v_op_tag(op):
    if pairp(op):
        return head(op)
    else:
        return None

# Reads the first payload field, returning nil on a short or malformed operand.
def xa_air_v_op_arg1(op):
    return nth(1, op)

# Reads the second payload field, returning nil on a short or malformed operand.
def xa_air_v_op_arg2(op):
    return nth(2, op)

# Linearly tests whether a value is equal to any element of a list.
def xa_air_v_in_list_p[A](x: A, xs: list[A]) -> bool:
    if (xs is None):
        return None
    elif al_equal(x, head(xs)):
        return True
    else:
        return xa_air_v_in_list_p(x, tail(xs))

# Tail-recursively deduplicates a list of integer block IDs while preserving first-seen order.
def xa_air_v_dedup_ints_loop(xs: XaAirIntList, seen, acc: XaAirIntList) -> XaAirIntList:
    if (xs is None):
        return reverse(acc)
    else:
        x = head(xs)
        if (not al_truthy(xa_sb_has_p(x, seen))):
            return xa_air_v_dedup_ints_loop(tail(xs), xa_sb_put(x, True, seen), cons(x, acc))
        else:
            return xa_air_v_dedup_ints_loop(tail(xs), seen, acc)

# Removes duplicate integer IDs from a list while preserving order.
def xa_air_v_dedup_ints(xs: XaAirIntList) -> XaAirIntList:
    return xa_air_v_dedup_ints_loop(xs, None, None)

# Tests bare tags and pair heads without formatting the whole pair for a normal tag key.
def xa_air_v_has_tag_p(items: list[Any], key: str) -> bool:
    if (items is None):
        return None
    else:
        it = head(items)
        if al_truthy((
            (
                True
                if al_equal(str(head(it)), key)
                else (
                    al_equal(str(it), key)
                    if al_truthy(al_or(string_eq_at(key, 0, "("), lambda: string_eq_at(key, 0, "'")))
                    else None
                )
            )
            if pairp(it)
            else al_equal(str(it), key)
        )):
            return True
        else:
            return xa_air_v_has_tag_p(tail(items), key)

# Looks up a (key val) pair in an attribute or fact list, returning (t . val) or nil.
def xa_air_v_get_tag_val(items: list[Any], key: str):
    if (items is None):
        return None
    else:
        it = head(items)
        tail_2 = (tail(it) if pairp(it) else None)
        if (pairp(tail_2) and al_equal(str(head(it)), key)):
            return cons(True, head(tail_2))
        else:
            return xa_air_v_get_tag_val(tail(items), key)

# Counts how many (key ...) pair entries in a list match a given tag name.
def xa_air_v_count_tag(items: list[Any], key: str, acc: int) -> int:
    if (items is None):
        return acc
    else:
        it = head(items)
        if (pairp(it) and al_equal(str(head(it)), key)):
            return xa_air_v_count_tag(tail(items), key, al_wrap((acc + 1)))
        else:
            return xa_air_v_count_tag(tail(items), key, acc)

# Tests whether an attribute list contains a given attribute key.
def xa_air_v_has_attr_p(attrs: list[Any], key: str) -> bool:
    return xa_air_v_has_tag_p(attrs, key)

# Retrieves the value associated with a key in an attribute list as (t . val) or nil.
def xa_air_v_get_attr(attrs: list[Any], key: str):
    return xa_air_v_get_tag_val(attrs, key)

# Tests whether a refinement fact list contains a given fact name.
def xa_air_v_has_fact_p(facts: list[Any], fname: str) -> bool:
    return xa_air_v_has_tag_p(facts, fname)

# Retrieves the payload of a structured refinement fact as (t . val) or nil.
def xa_air_v_get_fact(facts: list[Any], fname: str):
    return xa_air_v_get_tag_val(facts, fname)

# Removes a key from a map-backed verifier set, treating nil as the empty set.
def xa_air_v_set_del(k, m):
    if (m is None):
        return None
    else:
        return map_del(m, k)

# Removes all block parameter SSA names from a map set (killing block-entry definitions).
def xa_air_v_set_del_params(params, m):
    if (params is None):
        return m
    else:
        return xa_air_v_set_del_params(tail(params), xa_air_v_set_del(xa_air_v_param_name(head(params)), m))

# Removes all instruction destination SSA names from a map set (killing instruction definitions).
def xa_air_v_set_del_dsts(dsts, m):
    if (dsts is None):
        return m
    else:
        return xa_air_v_set_del_dsts(tail(dsts), xa_air_v_set_del(xa_air_v_dst_name(head(dsts)), m))

# Merges keys from the first map into an accumulator map during verifier set union.
def xa_air_v_set_union_loop(keys, m1, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        h = xa_sb_get(k, m1)
        if (h is None):
            return xa_air_v_set_union_loop(tail(keys), m1, acc)
        else:
            return xa_air_v_set_union_loop(tail(keys), m1, xa_sb_put(k, tail(h), acc))

# Inserts only keys absent from the accumulator map so first-map values win on union.
def xa_air_v_set_union_missing_loop(keys, m2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        if al_truthy(xa_sb_has_p(k, acc)):
            return xa_air_v_set_union_missing_loop(tail(keys), m2, acc)
        else:
            h = xa_sb_get(k, m2)
            if (h is None):
                return xa_air_v_set_union_missing_loop(tail(keys), m2, acc)
            else:
                return xa_air_v_set_union_missing_loop(tail(keys), m2, xa_sb_put(k, tail(h), acc))

# Computes the union of two map-backed verifier sets, scanning the smaller map for speed.
def xa_air_v_set_union(m1, m2, ordered_keys):
    if ((m1 is None) or al_num_eq(al_len(m1), 0)):
        if (m2 is None):
            return {}
        else:
            return m2
    elif ((m2 is None) or al_num_eq(al_len(m2), 0)):
        return m1
    elif (al_len(m1) <= al_len(m2)):
        return xa_air_v_set_union_loop(map_keys(m1), m1, m2)
    else:
        return xa_air_v_set_union_missing_loop(map_keys(m2), m2, m1)

# Retains keys present in both maps while keeping values from the first map.
def xa_air_v_set_inter_loop(keys, m1, m2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        h1 = xa_sb_get(k, m1)
        if ((not (h1 is None)) and al_truthy(xa_sb_has_p(k, m2))):
            return xa_air_v_set_inter_loop(tail(keys), m1, m2, xa_sb_put(k, tail(h1), acc))
        else:
            return xa_air_v_set_inter_loop(tail(keys), m1, m2, acc)

# Computes the intersection of two map-backed verifier sets by scanning the smaller map.
def xa_air_v_set_inter(m1, m2, ordered_keys):
    if ((m1 is None) or al_num_eq(al_len(m1), 0)):
        return {}
    elif ((m2 is None) or al_num_eq(al_len(m2), 0)):
        return {}
    elif (al_len(m1) <= al_len(m2)):
        return xa_air_v_set_inter_loop(map_keys(m1), m1, m2, {})
    else:
        return xa_air_v_set_inter_loop(map_keys(m2), m1, m2, {})

# Checks whether every key present in the first map also exists in the second.
def xa_air_v_set_subset_loop(keys, m1, m2):
    if (keys is None):
        return True
    else:
        k = head(keys)
        if (al_truthy(xa_sb_has_p(k, m1)) and (not al_truthy(xa_sb_has_p(k, m2)))):
            return None
        else:
            return xa_air_v_set_subset_loop(tail(keys), m1, m2)

# Tests set equality between two map-backed sets via cardinality and key containment.
def xa_air_v_set_eq_p(m1, m2, ordered_keys):
    n1 = (0 if (m1 is None) else al_len(m1))
    n2 = (0 if (m2 is None) else al_len(m2))
    if (not al_num_eq(n1, n2)):
        return None
    elif al_num_eq(n1, 0):
        return True
    else:
        return xa_air_v_set_subset_loop(map_keys(m1), m1, m2)

# True when `new`, the xa-air-v-set-union of the set `old` (nil for empty) with another set, has more members than
# `old`: a union contains `old`, so equal sizes mean equal sets and no key scan is needed.
def xa_air_v_set_grew_p(old, new):
    return al_bool((not al_num_eq((0 if (old is None) else al_len(old)), (0 if (new is None) else al_len(new)))))

# Pushes a block ID onto a dataflow worklist if not already queued, updating the membership map.
def xa_air_v_wl_push(b, wl, in_wl):
    if (not al_truthy(xa_sb_has_p(b, in_wl))):
        return cons(cons(b, wl), xa_sb_put(b, True, in_wl))
    else:
        return cons(wl, in_wl)

# Enqueues a list of block IDs onto a deduplicated dataflow worklist.
def xa_air_v_wl_push_list(bs, wl, in_wl):
    if (bs is None):
        return cons(wl, in_wl)
    else:
        p = xa_air_v_wl_push(head(bs), wl, in_wl)
        return xa_air_v_wl_push_list(tail(bs), head(p), tail(p))

# Initializes a deduplicated dataflow worklist and membership map from an ordered block list.
def xa_air_v_wl_init_loop(bs, wl, in_wl):
    if (bs is None):
        return cons(reverse(wl), in_wl)
    else:
        b = head(bs)
        if (not al_truthy(xa_sb_has_p(b, in_wl))):
            return xa_air_v_wl_init_loop(tail(bs), cons(b, wl), xa_sb_put(b, True, in_wl))
        else:
            return xa_air_v_wl_init_loop(tail(bs), wl, in_wl)

# Records unique SSA destination names of an instruction into a seen-set and ordered list.
def xa_air_v_collect_all_vars_dsts(dsts, seen, acc):
    if (dsts is None):
        return cons(seen, acc)
    else:
        nm = xa_air_v_dst_name(head(dsts))
        if (not al_truthy(xa_sb_has_p(nm, seen))):
            return xa_air_v_collect_all_vars_dsts(tail(dsts), xa_sb_put(nm, True, seen), cons(nm, acc))
        else:
            return xa_air_v_collect_all_vars_dsts(tail(dsts), seen, acc)

# Records unique SSA parameter names into a seen-set and ordered list.
def xa_air_v_collect_all_vars_params(params, seen, acc):
    if (params is None):
        return cons(seen, acc)
    else:
        nm = xa_air_v_param_name(head(params))
        if (not al_truthy(xa_sb_has_p(nm, seen))):
            return xa_air_v_collect_all_vars_params(tail(params), xa_sb_put(nm, True, seen), cons(nm, acc))
        else:
            return xa_air_v_collect_all_vars_params(tail(params), seen, acc)

# Collects unique SSA variable names defined across a block's instruction array.
def xa_air_v_collect_all_vars_insts(insts, i, n, seen, acc):
    if (i >= n):
        return cons(seen, acc)
    else:
        inst = xa_air_v_inst_at(insts, i)
        res = xa_air_v_collect_all_vars_dsts(xa_air_inst_dsts(inst), seen, acc)
        return xa_air_v_collect_all_vars_insts(insts, al_wrap((i + 1)), n, head(res), tail(res))

# Collects all SSA variable names defined across every block when valord is not pre-populated.
def xa_air_v_collect_all_vars_blks(blocks, b, nb, seen, acc):
    if (b >= nb):
        return reverse(acc)
    else:
        blk = xa_air_v_blk_at(blocks, b)
        r1 = xa_air_v_collect_all_vars_params(xa_air_blk_params(blk), seen, acc)
        insts = xa_air_blk_insts(blk)
        r2 = xa_air_v_collect_all_vars_insts(insts, 0, xa_air_v_ninsts(insts), head(r1), tail(r1))
        return xa_air_v_collect_all_vars_blks(blocks, al_wrap((b + 1)), nb, head(r2), tail(r2))

# Returns the function's canonical SSA variable order, scanning blocks if valord is absent.
def xa_air_v_ordered_vars(fn):
    vo = xa_air_fn_valord(fn)
    if (not (vo is None)):
        return vo
    else:
        blocks = xa_air_fn_blocks(fn)
        return xa_air_v_collect_all_vars_blks(blocks, 0, xa_air_v_nblks(blocks), None, None)

# Looks up an SSA variable's metadata tuple (vid ty facts blk idx op) in valtbl (nil when absent or without a table).
def xa_air_v_val_entry(vname, valtbl):
    if (valtbl is None):
        return None
    else:
        return valtbl.get(vname)

# Looks up an SSA variable's declared AIR type from valtbl; nth already handles an absent entry.
def xa_air_v_val_type(vname, valtbl):
    return nth(1, (None if (valtbl is None) else valtbl.get(vname)))

# Looks up an SSA variable's declared refinement facts from valtbl.
def xa_air_v_val_facts(vname, valtbl):
    return nth(2, (None if (valtbl is None) else valtbl.get(vname)))

# Infers an operand's AIR type from valtbl for SSA vars or from immediate literal tags.
def xa_air_v_op_type(op, valtbl):
    tag = xa_air_v_op_tag(op)
    if al_eq(tag, sym("var")):
        return xa_air_v_val_type(xa_air_v_op_arg1(op), valtbl)
    elif al_eq(tag, sym("imm-i")):
        return "i64"
    elif al_eq(tag, sym("imm-f")):
        return "f64"
    elif al_eq(tag, sym("imm-nil")):
        return "val"
    elif al_eq(tag, sym("imm-t")):
        return "val"
    elif al_eq(tag, sym("imm-sym")):
        return "val"
    elif al_eq(tag, sym("imm-str")):
        return "val"
    elif al_eq(tag, sym("imm-data")):
        return "val"
    else:
        return None

# Tests whether a non-nil AIR type equals a given scalar type name.
def xa_air_v_type_is_p(ty, name):
    return (al_bool((not (ty is None))) and al_equal(str(ty), name))

# Checks whether a static data kind represents a tagged heap `val` constant.
def xa_air_v_data_kind_val_p(kind):
    return (
        al_equal(kind, "string") or
        (
            al_equal(kind, "bytes") or
            (
                al_equal(kind, "symbol") or
                (
                    al_equal(kind, "bigint") or
                    (
                        al_equal(kind, "u8-vec") or
                        (
                            al_equal(kind, "i32-vec") or
                            (
                                al_equal(kind, "i64-vec") or
                                (al_equal(kind, "pair") or (al_equal(kind, "vec") or al_equal(kind, "map")))
                            )
                        )
                    )
                )
            )
        )
    )

# Checks whether an operand evaluates to a tagged `val`, resolving `imm-data` via the module data-kind map.
def xa_air_v_op_is_val_p(op, valtbl, data_map):
    if al_eq(xa_air_v_op_tag(op), sym("imm-data")):
        kind = xa_sb_get_val(xa_air_v_op_arg1(op), data_map)
        return xa_air_v_data_kind_val_p(kind)
    else:
        return xa_air_v_type_is_p(xa_air_v_op_type(op, valtbl), "val")

# Tests whether a type is one of the unboxed raw integer types (i8, i16, i32, i64).
def xa_air_v_raw_int_type_p(ty):
    s = (ty if stringp(ty) else (str(ty) if symbolp(ty) else ""))
    return (al_equal(s, "i64") or (al_equal(s, "i32") or (al_equal(s, "i16") or al_equal(s, "i8"))))

# Tests whether a type is an unboxed scalar float type (f32 or f64).
def xa_air_v_float_type_p(ty):
    s = (ty if stringp(ty) else (str(ty) if symbolp(ty) else ""))
    return (al_equal(s, "f64") or al_equal(s, "f32"))

# Tests whether a type is a structured (vec elem lanes) SIMD vector type.
def xa_air_v_vec_type_p(ty):
    return (pairp(ty) and (al_equal(head(ty), sym("vec")) and (pairp(tail(ty)) and pairp(tail(tail(ty))))))

# Whether a `v.extract` sub-vector result is 4, 8 or 16 bytes (the part sizes both backends move as one unit).
def xa_air_v_extract_part_bytes_ok_p(vty):
    ety = str(nth(1, vty))
    eb = (1 if (al_equal(ety, "i8") or al_equal(ety, "u8")) else (2 if al_equal(ety, "i16") else (4 if (al_equal(ety, "i32") or al_equal(ety, "f32")) else 8)))
    nb = (eb * nth(2, vty))
    return (al_bool(al_num_eq(nb, 4)) or (al_bool(al_num_eq(nb, 8)) or al_bool(al_num_eq(nb, 16))))

# Tests whether a type belongs to the FP/SIMD register class (scalar float or vector).
def xa_air_v_fp_type_p(ty):
    return al_or(xa_air_v_float_type_p(ty), lambda: xa_air_v_vec_type_p(ty))

# Enforces the ABI limit of at most 8 GPR-class and 8 FP-class multi-value returns.
def xa_air_v_check_mv_counts(gcnt, fcnt, ctx, fn_name, blk_name, src, errs):
    e1 = (
        xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(ctx, " exceeds max 8 GPR-class return values (got ", str(gcnt), ")"))
        if (gcnt > 8)
        else errs
    )
    if (fcnt > 8):
        return xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4(ctx, " exceeds max 8 FP-class return values (got ", str(fcnt), ")"))
    else:
        return e1

# Tallies GPR-class vs. FP-class return slots across a function's return type signature.
def xa_air_v_count_mv_types(tys, gcnt, fcnt):
    if (tys is None):
        return cons(gcnt, fcnt)
    elif al_truthy(xa_air_v_fp_type_p(head(tys))):
        return xa_air_v_count_mv_types(tail(tys), gcnt, al_wrap((fcnt + 1)))
    else:
        return xa_air_v_count_mv_types(tail(tys), al_wrap((gcnt + 1)), fcnt)

# Tallies GPR-class vs. FP-class return slots across the operands of a ret terminator.
def xa_air_v_count_mv_ops(ops, valtbl, gcnt, fcnt):
    if (ops is None):
        return cons(gcnt, fcnt)
    else:
        ty = xa_air_v_op_type(head(ops), valtbl)
        if al_truthy(xa_air_v_fp_type_p(ty)):
            return xa_air_v_count_mv_ops(tail(ops), valtbl, gcnt, al_wrap((fcnt + 1)))
        else:
            return xa_air_v_count_mv_ops(tail(ops), valtbl, al_wrap((gcnt + 1)), fcnt)

# Tallies GPR-class vs. FP-class return slots across the destinations of a multi-value call.
def xa_air_v_count_mv_dsts(dsts, gcnt, fcnt):
    if (dsts is None):
        return cons(gcnt, fcnt)
    else:
        ty = xa_air_v_dst_type(head(dsts))
        if al_truthy(xa_air_v_fp_type_p(ty)):
            return xa_air_v_count_mv_dsts(tail(dsts), gcnt, al_wrap((fcnt + 1)))
        else:
            return xa_air_v_count_mv_dsts(tail(dsts), al_wrap((gcnt + 1)), fcnt)

# Counts overflow qwords spilled into TC extra-args beyond 6 GPR and 8 XMM parameter registers.
def xa_air_v_extra_qwords_params(params, gidx, fidx, eidx):
    if (params is None):
        return eidx
    else:
        ty = xa_air_v_param_type(head(params))
        if al_truthy(xa_air_v_vec_type_p(ty)):
            if (fidx < 8):
                return xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), eidx)
            else:
                return xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), al_wrap((eidx + 2)))
        elif al_truthy(xa_air_v_float_type_p(ty)):
            if (fidx < 8):
                return xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), eidx)
            else:
                return xa_air_v_extra_qwords_params(tail(params), gidx, al_wrap((fidx + 1)), al_wrap((eidx + 1)))
        elif (gidx < 6):
            return xa_air_v_extra_qwords_params(tail(params), al_wrap((gidx + 1)), fidx, eidx)
        else:
            return xa_air_v_extra_qwords_params(tail(params), al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)))

# Counts overflow qwords needed in TC extra-args for a call site's argument operands.
def xa_air_v_extra_qwords_ops(ops, valtbl, gidx, fidx, eidx):
    if (ops is None):
        return eidx
    else:
        ty = xa_air_v_op_type(head(ops), valtbl)
        if al_truthy(xa_air_v_vec_type_p(ty)):
            if (fidx < 8):
                return xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), eidx)
            else:
                return xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), al_wrap((eidx + 2)))
        elif al_truthy(xa_air_v_float_type_p(ty)):
            if (fidx < 8):
                return xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), eidx)
            else:
                return xa_air_v_extra_qwords_ops(tail(ops), valtbl, gidx, al_wrap((fidx + 1)), al_wrap((eidx + 1)))
        elif (gidx < 6):
            return xa_air_v_extra_qwords_ops(tail(ops), valtbl, al_wrap((gidx + 1)), fidx, eidx)
        else:
            return xa_air_v_extra_qwords_ops(tail(ops), valtbl, al_wrap((gidx + 1)), fidx, al_wrap((eidx + 1)))

# Verifies that overflow call arguments fit within the 1024-qword TC extra-args buffer.
def xa_air_v_check_extra_args(eidx, ctx, fn_name, blk_name, src, errs):
    if (eidx > 1024):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, (ctx + ": Too many call arguments (max 1030; extra-args exceeds 1024 qwords)"))
    else:
        return errs

# Extracts all referenced SSA variable names from operands, descending into blk-ref and sw-arm args.
def xa_air_v_collect_vars_wl(wl, acc):
    if (wl is None):
        return reverse(acc)
    else:
        op = head(wl)
        rem = tail(wl)
        tag = xa_air_v_op_tag(op)
        if al_eq(tag, sym("var")):
            return xa_air_v_collect_vars_wl(rem, cons(xa_air_v_op_arg1(op), acc))
        elif al_eq(tag, sym("blk-ref")):
            return xa_air_v_collect_vars_wl(xa_append_fast(xa_air_v_op_arg2(op), rem), acc)
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(op)
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")):
                return xa_air_v_collect_vars_wl(xa_append_fast(xa_air_v_op_arg2(bref), rem), acc)
            else:
                return xa_air_v_collect_vars_wl(rem, acc)
        else:
            return xa_air_v_collect_vars_wl(rem, acc)

# Returns all SSA variable names read by an instruction's operands.
def xa_air_v_inst_vars(inst):
    return xa_air_v_collect_vars_wl(xa_air_inst_args(inst), None)

# Returns all SSA variable names read by a block terminator's operands and branch arguments.
def xa_air_v_term_vars(term):
    return xa_air_v_collect_vars_wl(xa_air_term_args(term), None)

# Extracts the flags bitmask (field 5) from an xa-air-op-info descriptor.
def xa_air_v_op_flags(info):
    if pairp(info):
        t5 = tail(tail(tail(tail(tail(info)))))
        if pairp(t5):
            return head(t5)
        else:
            return 0
    else:
        return 0

# Extracts the default effect bitmask (field 4) from an xa-air-op-info descriptor.
def xa_air_v_op_eff(info):
    if pairp(info):
        t4 = tail(tail(tail(tail(info))))
        if pairp(t4):
            return head(t4)
        else:
            return 0
    else:
        return 0

# Extracts an optional extra capability tag (field 6) from an op descriptor if present.
def xa_air_v_op_extra_cap(info):
    if pairp(info):
        t5 = tail(tail(tail(tail(tail(info)))))
        if (pairp(t5) and pairp(tail(t5))):
            return head(tail(t5))
        else:
            return None
    else:
        return None

# Extracts the target function or runtime symbol name from the leading argument of a call op.
def xa_air_v_callee_name(args):
    if (args is None):
        return None
    else:
        a0 = head(args)
        tag = xa_air_v_op_tag(a0)
        if (al_eq(tag, sym("imm-sym")) or al_eq(tag, sym("imm-str"))):
            return str(xa_air_v_op_arg1(a0))
        elif stringp(a0):
            return a0
        elif symbolp(a0):
            return str(a0)
        else:
            return None

# Tests whether an opcode is a direct function call or tailcall (call, call.u, tailcall, tailcall.u).
def xa_air_v_call_op_p(opstr):
    return (
        al_equal(opstr, "call") or
        (al_equal(opstr, "call.u") or (al_equal(opstr, "tailcall") or al_equal(opstr, "tailcall.u")))
    )

# Tests whether an instruction opcode is any non-tail call (call, call.u, call.clo, call.rt, call.ext, call.ext.raw, h.mv.call).
def xa_air_v_any_call_op_p(opstr):
    return (
        al_equal(opstr, "call") or
        (
            al_equal(opstr, "call.u") or
            (
                al_equal(opstr, "call.clo") or
                (
                    al_equal(opstr, "call.rt") or
                    (
                        al_equal(opstr, "call.ext") or
                        (al_equal(opstr, "call.ext.raw") or al_equal(opstr, "h.mv.call"))
                    )
                )
            )
        )
    )

# Tests whether a terminator opcode is any tailcall variant.
def xa_air_v_tailcall_op_p(opstr):
    return (
        al_equal(opstr, "tailcall") or
        (
            al_equal(opstr, "tailcall.u") or
            (al_equal(opstr, "tailcall.clo") or al_equal(opstr, "tailcall.rt"))
        )
    )

# Extracts and ORs numeric (eff ...)/(effects ...) override masks from an instruction's attributes.
def xa_air_v_attr_eff_mask(attrs, acc, found_p):
    if (attrs is None):
        return cons(found_p, acc)
    else:
        a = head(attrs)
        if (pairp(a) and
            (al_equal(str(head(a)), "eff") or al_equal(str(head(a)), "effects")) and
            pairp(tail(a))):
            v = nth(1, a)
            if numberp(v):
                return xa_air_v_attr_eff_mask(tail(attrs), (acc | v), True)
            else:
                return xa_air_v_attr_eff_mask(tail(attrs), acc, found_p)
        else:
            return xa_air_v_attr_eff_mask(tail(attrs), acc, found_p)

# Shares the safepoint rules with callers that have already decoded the opcode flags.
def xa_air_v_safepoint_op_p(inst, opstr, flags, fn_map, priv_p):
    if (al_equal(opstr, "call") or al_equal(opstr, "call.u")):
        cname = xa_air_v_callee_name(xa_air_inst_args(inst))
        callee = (None if (cname is None) else xa_sb_get_val(cname, fn_map))
        if (callee is None):
            return True
        else:
            ceff = xa_air_fn_effects(callee)
            return (
                (
                    True
                    if (not al_num_eq((ceff & 28), 0))
                    else xa_air_v_has_attr_p(xa_air_inst_attrs(inst), "safepoint")
                )
                if (not (ceff is None))
                else None
            )
    elif (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call")):
        return True
    elif al_equal(opstr, "call.ext"):
        return True
    elif al_equal(opstr, "call.ext.raw"):
        return None
    elif al_equal(opstr, "call.rt"):
        if (priv_p is None):
            return True
        else:
            attrs = xa_air_inst_attrs(inst)
            ng = xa_air_v_get_attr(attrs, "nogc")
            return al_bool((not ((not (ng is None)) and
                (not (tail(ng) is None)) and
                al_num_eq((tail(xa_air_v_attr_eff_mask(attrs, 0, None)) & 28), 0) and
                (xa_air_v_has_attr_p(attrs, "safepoint") is None))))
    elif (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")):
        return True
    else:
        return (al_bool((not al_num_eq((flags & 65), 0))) or al_equal(opstr, "h.arena.exit"))

# Determines whether an instruction can trigger GC, honoring callee effects and privileged nogc attrs.
def xa_air_v_is_safepoint_p(inst, fn_map, priv_p):
    op = xa_air_inst_op(inst)
    return xa_air_v_safepoint_op_p(inst, str(op), xa_air_v_op_flags(xa_air_op_info(op)), fn_map, priv_p)

# Determines whether the opcode or its attributes consume a unique operand in place.
def xa_air_v_consuming_op_p(opstr, flags, attrs):
    return (
        True
        if (not al_num_eq((flags & 2), 0))
        else (
            True
            if al_equal(opstr, "h.vec.set.reuse")
            else (
                True
                if al_equal(opstr, "h.map.put.reuse")
                else (
                    True
                    if al_equal(opstr, "h.rev.reuse")
                    else (
                        (
                            lambda rattr:
                                (
                                    True
                                    if ((not (rattr is None)) and (not (tail(rattr) is None)))
                                    else al_or(xa_air_v_in_list_p("reuse", attrs), lambda: xa_air_v_in_list_p(sym("reuse"), attrs))
                                )
                        )(xa_air_v_get_attr(attrs, "reuse"))
                        if (not (attrs is None))
                        else None
                    )
                )
            )
        )
    )

# Determines whether an instruction consumes a unique operand in place (reuse flag, op, or attr).
def xa_air_v_is_consuming_p(inst):
    op = xa_air_inst_op(inst)
    return xa_air_v_consuming_op_p(str(op), xa_air_v_op_flags(xa_air_op_info(op)), xa_air_inst_attrs(inst))

# For an SSA value defined by h.refine, returns (parent-var . refined-fact) for refinement-chain walks.
def xa_air_v_refine_info(vname, valtbl, blocks):
    ve = xa_air_v_val_entry(vname, valtbl)
    if (ve is None):
        return None
    else:
        def_op = str(nth(5, ve))
        def_blk = nth(3, ve)
        def_idx = nth(4, ve)
        if (al_equal(def_op, "h.refine") and (def_blk >= 0) and (def_idx >= 0)):
            blk = xa_air_v_blk_at(blocks, def_blk)
            inst = xa_air_v_inst_at(xa_air_blk_insts(blk), def_idx)
            args = xa_air_inst_args(inst)
            p_op = (head(args) if pairp(args) else None)
            f_op = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
            pname = (xa_air_v_op_arg1(p_op) if al_eq(xa_air_v_op_tag(p_op), sym("var")) else None)
            rfact = (xa_air_v_op_arg1(f_op) if al_eq(xa_air_v_op_tag(f_op), sym("imm-fact")) else None)
            return cons(pname, rfact)
        else:
            return None

# Walks an SSA value's h.refine chain (up to 64 steps, cycle-guarded) to fetch a structured fact by key.
def xa_air_v_chain_get_fact_loop(vname, key, valtbl, blocks, visited, steps):
    if ((vname is None) or (steps >= 64) or al_truthy(xa_sb_has_p(vname, visited))):
        return None
    else:
        vf = xa_air_v_val_facts(vname, valtbl)
        h0 = xa_air_v_get_fact(vf, key)
        if (not (h0 is None)):
            return h0
        else:
            ri = xa_air_v_refine_info(vname, valtbl, blocks)
            if (ri is None):
                return None
            else:
                rf = tail(ri)
                h1 = (None if (rf is None) else xa_air_v_get_fact([rf], key))
                if (not (h1 is None)):
                    return h1
                else:
                    return xa_air_v_chain_get_fact_loop(head(ri), key, valtbl, blocks, xa_sb_put(vname, True, visited), al_wrap((steps + 1)))

# Walks an SSA value's h.refine chain to test whether a named refinement fact holds on it or an ancestor.
def xa_air_v_chain_has_fact_loop(vname, key, valtbl, blocks, visited, steps):
    if ((vname is None) or (steps >= 64) or al_truthy(xa_sb_has_p(vname, visited))):
        return None
    else:
        vf = xa_air_v_val_facts(vname, valtbl)
        if al_truthy(xa_air_v_has_fact_p(vf, key)):
            return True
        else:
            ri = xa_air_v_refine_info(vname, valtbl, blocks)
            if (ri is None):
                return None
            else:
                rf = tail(ri)
                if ((not (rf is None)) and al_truthy(xa_air_v_has_fact_p([rf], key))):
                    return True
                else:
                    return xa_air_v_chain_has_fact_loop(head(ri), key, valtbl, blocks, xa_sb_put(vname, True, visited), al_wrap((steps + 1)))

# Follows h.refine parents to test whether an SSA value originates from h.const or static imm-data.
def xa_air_v_val_const_origin_loop(vname, valtbl, blocks, visited, steps):
    if ((vname is None) or (steps >= 64) or al_truthy(xa_sb_has_p(vname, visited))):
        return None
    else:
        ve = xa_air_v_val_entry(vname, valtbl)
        if (ve is None):
            return None
        else:
            def_op = str(nth(5, ve))
            if (al_equal(def_op, "h.const") or al_equal(def_op, "imm-data")):
                return True
            elif al_equal(def_op, "h.refine"):
                ri = xa_air_v_refine_info(vname, valtbl, blocks)
                if (ri is None):
                    return None
                else:
                    return xa_air_v_val_const_origin_loop(head(ri), valtbl, blocks, xa_sb_put(vname, True, visited), al_wrap((steps + 1)))
            else:
                return None

# Checks whether an SSA value is guaranteed immutable via an immutable fact or constant/static-data origin.
def xa_air_v_val_immutable_p(vname, valtbl, blocks):
    return al_or(
        xa_air_v_chain_has_fact_loop(vname, "immutable", valtbl, blocks, {}, 0),
        lambda: xa_air_v_val_const_origin_loop(vname, valtbl, blocks, {}, 0)
    )

# Walks h.refine links back to the underlying root SSA value for aliasing and ownership tracking.
def xa_air_v_refine_root(vname, valtbl, blocks, visited, steps):
    if ((vname is None) or (steps >= 64) or al_truthy(xa_sb_has_p(vname, visited))):
        return vname
    else:
        ri = xa_air_v_refine_info(vname, valtbl, blocks)
        if ((ri is None) or (head(ri) is None)):
            return vname
        else:
            return xa_air_v_refine_root(head(ri), valtbl, blocks, xa_sb_put(vname, True, visited), al_wrap((steps + 1)))

# Tests whether an instruction's operand list contains any static imm-data reference.
def xa_air_v_has_imm_data_arg_p(args):
    if (args is None):
        return None
    elif al_eq(xa_air_v_op_tag(head(args)), sym("imm-data")):
        return True
    else:
        return xa_air_v_has_imm_data_arg_p(tail(args))

# Validates every refinement fact in a list against xa-air-fact-valid-p, recording verifier errors.
def xa_air_v_check_facts_list(facts, fn_name, blk_name, src, ctx, errs):
    if (facts is None):
        return errs
    else:
        f = head(facts)
        if al_truthy(xa_air_fact_valid_p(f)):
            return xa_air_v_check_facts_list(tail(facts), fn_name, blk_name, src, ctx, errs)
        else:
            return xa_air_v_check_facts_list(tail(facts), fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Invalid fact ", format_sexp(f), " on ", ctx)))

# Validates function parameter uniqueness, types, and facts, rejecting imported young or unique facts.
def xa_air_v_check_fn_params(params, seen, fn_name, errs):
    if (params is None):
        return errs
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        ty = xa_air_v_param_type(p)
        facts = xa_air_v_param_facts(p)
        e0 = (
            errs
            if (not al_truthy(xa_sb_has_p(nm, seen)))
            else xa_air_v_push_err(errs, fn_name, None, None, ("Duplicate function param " + str(nm)))
        )
        e1 = (
            e0
            if al_truthy(xa_air_type_valid_p(ty))
            else xa_air_v_push_err(e0, fn_name, None, None, xa_cat4("Invalid type on function param ", str(nm), ": ", format_sexp(ty)))
        )
        e2 = xa_air_v_check_facts_list(facts, fn_name, None, None, ("function param " + str(nm)), e1)
        e3 = (
            xa_air_v_push_err(e2, fn_name, None, None, ("Function param " + (str(nm) + " cannot carry imported young fact")))
            if al_truthy(xa_air_v_has_fact_p(facts, "young"))
            else e2
        )
        e4 = (
            xa_air_v_push_err(e3, fn_name, None, None, ("Function param " + (str(nm) + " cannot carry imported unique fact")))
            if al_truthy(xa_air_v_has_fact_p(facts, "unique"))
            else e3
        )
        return xa_air_v_check_fn_params(tail(params), xa_sb_put(nm, True, seen), fn_name, e4)

# Validates that every declared return type in a function signature is a well-formed AIR type.
def xa_air_v_check_fn_rets(rets, idx, fn_name, errs):
    if (rets is None):
        return errs
    else:
        ty = head(rets)
        e1 = (
            errs
            if al_truthy(xa_air_type_valid_p(ty))
            else xa_air_v_push_err(errs, fn_name, None, None, xa_cat4("Invalid return type #", str(idx), ": ", format_sexp(ty)))
        )
        return xa_air_v_check_fn_rets(tail(rets), al_wrap((idx + 1)), fn_name, e1)

# Checks whether every refinement fact in the first list is structurally present in the second.
def xa_air_v_fact_set_eq_loop(fs, other):
    if (fs is None):
        return True
    elif al_truthy(xa_air_v_in_list_p(head(fs), other)):
        return xa_air_v_fact_set_eq_loop(tail(fs), other)
    else:
        return None

# Tests order-independent set equality between two refinement fact lists.
def xa_air_v_facts_eq_p(f1, f2):
    return (xa_air_v_fact_set_eq_loop(f2, f1) if al_truthy(xa_air_v_fact_set_eq_loop(f1, f2)) else None)

# Verifies that the entry block's parameters match the function signature in count, names, types, and facts.
def xa_air_v_check_entry_params_loop(fparams, eparams, idx, fn_name, blk_name, errs):
    if ((fparams is None) and (eparams is None)):
        return errs
    elif ((fparams is None) or (eparams is None)):
        return xa_air_v_push_err(errs, fn_name, blk_name, None, "Entry block parameter count does not match function parameter count")
    else:
        fp = head(fparams)
        ep = head(eparams)
        fnm = xa_air_v_param_name(fp)
        fty = xa_air_v_param_type(fp)
        ffacts = xa_air_v_param_facts(fp)
        enm = xa_air_v_param_name(ep)
        ety = xa_air_v_param_type(ep)
        efacts = xa_air_v_param_facts(ep)
        e1 = (
            errs
            if al_equal(fnm, enm)
            else xa_air_v_push_err(errs, fn_name, blk_name, None, xa_cat4(
                "Entry block param #",
                str(idx),
                " name ",
                xa_cat3(str(enm), " does not match function param ", str(fnm))
            ))
        )
        e2 = (
            e1
            if (al_truthy(xa_air_type_valid_p(fty)) and
                al_truthy(xa_air_type_valid_p(ety)) and
                al_truthy(xa_air_type_eq_p(fty, ety)))
            else xa_air_v_push_err(e1, fn_name, blk_name, None, xa_cat4(
                "Entry block param ",
                str(enm),
                " type ",
                xa_cat3(format_sexp(ety), " does not match function param type ", format_sexp(fty))
            ))
        )
        e3 = (
            e2
            if al_truthy(xa_air_v_facts_eq_p(ffacts, efacts))
            else xa_air_v_push_err(e2, fn_name, blk_name, None, ("Entry block param " + (str(enm) + " facts do not match function param facts")))
        )
        return xa_air_v_check_entry_params_loop(tail(fparams), tail(eparams), al_wrap((idx + 1)), fn_name, blk_name, e3)

# Verifies that every valtbl entry has a valid type, valid facts, and a live defining site in the CFG.
def xa_air_v_check_valtbl_entries(vnames, valtbl, seen_defs, fn_name, errs):
    if (vnames is None):
        return errs
    else:
        vn = head(vnames)
        e = xa_air_v_val_entry(vn, valtbl)
        if (e is None):
            return xa_air_v_check_valtbl_entries(tail(vnames), valtbl, seen_defs, fn_name, xa_air_v_push_err(errs, fn_name, None, None, ("Missing valtbl entry for " + str(vn))))
        else:
            ty = nth(1, e)
            facts = nth(2, e)
            e1 = (
                errs
                if al_truthy(xa_air_type_valid_p(ty))
                else xa_air_v_push_err(errs, fn_name, None, None, xa_cat4("Invalid valtbl type for ", str(vn), ": ", format_sexp(ty)))
            )
            e2 = xa_air_v_check_facts_list(facts, fn_name, None, None, ("value " + str(vn)), e1)
            e3 = (
                xa_air_v_push_err(e2, fn_name, None, None, ("Orphan valtbl entry without defining site: " + str(vn)))
                if (not al_truthy(xa_sb_has_p(vn, seen_defs)))
                else e2
            )
            return xa_air_v_check_valtbl_entries(tail(vnames), valtbl, seen_defs, fn_name, e3)

# Checks block-argument arity and type compatibility along a CFG edge into a target block.
def xa_air_v_check_edge_args(arg_ops, bparams, idx, bname, blocks, blkidx, valtbl, fn_name, blk_name, src, errs):
    if ((arg_ops is None) and (bparams is None)):
        return errs
    elif ((arg_ops is None) or (bparams is None)):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
            "Block-param arity mismatch on edge to block ",
            str(bname),
            xa_cat3(" (got ", str(al_wrap((idx + xa_list_len(arg_ops)))), ", expected "),
            (str(al_wrap((idx + xa_list_len(bparams)))) + ")")
        ))
    else:
        aop = head(arg_ops)
        bp = head(bparams)
        pty = xa_air_v_param_type(bp)
        aty = xa_air_v_op_type(aop, valtbl)
        e1 = (
            (
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                    "Invalid operand on edge to ",
                    str(bname),
                    (" param " + str(xa_air_v_param_name(bp))),
                    (" for expected type " + format_sexp(pty))
                ))
                if ((aty is None) and (not al_eq(xa_air_v_op_tag(aop), sym("var"))))
                else errs
            )
            if ((aty is None) or
                (pty is None) or
                (not al_truthy(xa_air_type_valid_p(pty))) or
                al_truthy(xa_air_type_eq_p(aty, pty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                "Block-param type mismatch on edge to ",
                str(bname),
                xa_cat3(" param ", str(xa_air_v_param_name(bp)), ": expected "),
                xa_cat3(format_sexp(pty), ", got ", format_sexp(aty))
            ))
        )
        return xa_air_v_check_edge_args(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), bname, blocks, blkidx, valtbl, fn_name, blk_name, src, e1)

# Tests whether every parameter of a block has type val (required for omitted-arg catch handlers).
def xa_air_v_all_val_params_p(bparams):
    if (bparams is None):
        return True
    elif al_equal(xa_air_v_param_type(head(bparams)), "val"):
        return xa_air_v_all_val_params_p(tail(bparams))
    else:
        return None

# Verifies that a block reference names an existing block and satisfies handler or normal edge-arg rules.
def xa_air_v_check_blkref(bname, arg_ops, blocks, blkidx, valtbl, fn_name, blk_name, src, allow_handler_omit_p, errs):
    tid = xa_sb_get_val(bname, blkidx)
    if (tid is None):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, ("Unknown target block " + str(bname)))
    else:
        tblk = xa_air_v_blk_at(blocks, tid)
        bparams = xa_air_blk_params(tblk)
        is_hnd = xa_air_v_has_attr_p(xa_air_blk_attrs(tblk), "handler")
        if al_truthy(allow_handler_omit_p):
            if (not al_truthy(is_hnd)):
                return xa_air_v_push_err(errs, fn_name, blk_name, src, ("h.catch.enter target block must carry (attrs handler): " + str(bname)))
            elif ((arg_ops is None) and al_truthy(xa_air_v_all_val_params_p(bparams))):
                return errs
            else:
                return xa_air_v_check_edge_args(arg_ops, bparams, 0, bname, blocks, blkidx, valtbl, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_edge_args(arg_ops, bparams, 0, bname, blocks, blkidx, valtbl, fn_name, blk_name, src, errs)

# Recursively validates all operands in an instruction or terminator (vars, types, facts, data, block refs).
def xa_air_v_check_op_list(ops, blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs):
    if (ops is None):
        return errs
    else:
        op = head(ops)
        tag = xa_air_v_op_tag(op)
        if al_eq(tag, sym("var")):
            vn = xa_air_v_op_arg1(op)
            if (not al_truthy(xa_sb_has_p(vn, valtbl))):
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Undefined variable " + str(vn))))
            else:
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
        elif al_eq(tag, sym("imm-type")):
            ty = xa_air_v_op_arg1(op)
            if (xa_air_type_valid_p(ty) is None):
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Invalid imm-type " + format_sexp(ty))))
            else:
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
        elif al_eq(tag, sym("imm-fact")):
            f = xa_air_v_op_arg1(op)
            if (xa_air_fact_valid_p(f) is None):
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Invalid imm-fact " + format_sexp(f))))
            else:
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
        elif al_eq(tag, sym("imm-data")):
            lbl = str(xa_air_v_op_arg1(op))
            if (not al_truthy(xa_sb_has_p(lbl, data_map))):
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Unknown data label " + lbl)))
            else:
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)
        elif al_eq(tag, sym("blk-ref")):
            bname = xa_air_v_op_arg1(op)
            arg_ops = xa_air_v_op_arg2(op)
            e1 = xa_air_v_check_blkref(bname, arg_ops, blocks, blkidx, valtbl, fn_name, blk_name, src, allow_handler_omit_p, errs)
            return xa_air_v_check_op_list(xa_append_fast(arg_ops, tail(ops)), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, e1)
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(op)
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")):
                bname = xa_air_v_op_arg1(bref)
                arg_ops = xa_air_v_op_arg2(bref)
                e1 = xa_air_v_check_blkref(bname, arg_ops, blocks, blkidx, valtbl, fn_name, blk_name, src, None, errs)
                return xa_air_v_check_op_list(xa_append_fast(arg_ops, tail(ops)), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, e1)
            else:
                return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, xa_air_v_push_err(errs, fn_name, blk_name, src, "Invalid sw-arm target (expected blk-ref)"))
        else:
            return xa_air_v_check_op_list(tail(ops), blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, allow_handler_omit_p, errs)

# Lists AIR opcodes that allocate or tag fresh storage eligible to introduce a unique fact.
def xa_air_v_unique_alloc_op_p(opstr):
    return (
        al_equal(opstr, "h.cons") or
        (
            al_equal(opstr, "h.vec.new") or
            (
                al_equal(opstr, "h.vec.set") or
                (
                    al_equal(opstr, "h.vec.set.reuse") or
                    (
                        al_equal(opstr, "h.map.put") or
                        (
                            al_equal(opstr, "h.map.put.reuse") or
                            (
                                al_equal(opstr, "h.rev.reuse") or
                                (
                                    al_equal(opstr, "h.str.cat") or
                                    (
                                        al_equal(opstr, "h.struct.new") or
                                        (
                                            al_equal(opstr, "h.clo.new") or
                                            (
                                                al_equal(opstr, "h.f64.box") or
                                                (al_equal(opstr, "l.alloc") or (al_equal(opstr, "l.alloc.fill") or al_equal(opstr, "l.tag")))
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

# Fresh-allocating runtime calls (results never alias an input)
def xa_air_v_unique_alloc_rt_p(cname):
    return (
        al_equal(cname, "rt_b_map_put") or
        (
            al_equal(cname, "rt_b_vec_set") or
            (
                al_equal(cname, "rt_b_vec") or
                (
                    al_equal(cname, "rt_str_append2") or
                    (al_equal(cname, "rt_b_string_append") or al_equal(cname, "rt_f64_box"))
                )
            )
        )
    )

# In-place FBIP runtime calls: may only produce unique when marked consuming (reuse)
def xa_air_v_fbip_rt_p(cname):
    return (
        al_equal(cname, "rt_fbip_map_put") or
        (al_equal(cname, "rt_fbip_vec_set") or al_equal(cname, "rt_fbip_reverse"))
    )

# Tests whether an instruction's attributes mark it as in-place consuming via (reuse t) or reuse.
def xa_air_v_reuse_attr_p(attrs):
    rattr = xa_air_v_get_attr(attrs, "reuse")
    return (
        True
        if ((not (rattr is None)) and (not (tail(rattr) is None)))
        else al_or(xa_air_v_in_list_p("reuse", attrs), lambda: xa_air_v_in_list_p(sym("reuse"), attrs))
    )

# Checks whether an instruction (AIR op or fresh/FBIP call.rt) may legally produce a unique result.
def xa_air_v_unique_alloc_inst_p(opstr, args, attrs):
    return al_or(
        xa_air_v_unique_alloc_op_p(opstr),
        lambda: (
            (
                lambda cn:
                    (
                        al_or(
                            xa_air_v_unique_alloc_rt_p(cn),
                            lambda: (xa_air_v_reuse_attr_p(attrs) if al_truthy(xa_air_v_fbip_rt_p(cn)) else None)
                        )
                        if stringp(cn)
                        else None
                    )
            )(xa_air_v_callee_name(args))
            if al_equal(opstr, "call.rt")
            else None
        )
    )

# Verifies that the defining site of a unique-annotated SSA value is a legal fresh or consuming allocation.
def xa_air_v_unique_def_ok_p(e, blocks):
    def_op = str(nth(5, e))
    if al_truthy(xa_air_v_unique_alloc_op_p(def_op)):
        return True
    elif (al_equal(def_op, "call.rt") and (not (blocks is None))):
        b = nth(3, e)
        i = nth(4, e)
        if ((b >= 0) and (b < xa_air_v_nblks(blocks))):
            insts = xa_air_blk_insts(xa_air_v_blk_at(blocks, b))
            if ((i >= 0) and (i < xa_air_v_ninsts(insts))):
                ins = xa_air_v_inst_at(insts, i)
                return xa_air_v_unique_alloc_inst_p(def_op, xa_air_inst_args(ins), xa_air_inst_attrs(ins))
            else:
                return None
        else:
            return None
    else:
        return None

# Audits valtbl entries to reject illegal unique facts on constants, entry params, h.refine, or non-alloc ops.
def xa_air_v_check_unique_const_valtbl_blks(vnames, valtbl, blocks, fn_name, errs):
    if (vnames is None):
        return errs
    else:
        vn = head(vnames)
        e = xa_air_v_val_entry(vn, valtbl)
        if (e is None):
            return xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)
        else:
            facts = nth(2, e)
            def_op = str(nth(5, e))
            if al_truthy(xa_air_v_has_fact_p(facts, "unique")):
                if (al_equal(def_op, "h.const") or al_equal(def_op, "imm-data") or al_equal(def_op, "h.refine")):
                    return xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, xa_air_v_push_err(errs, fn_name, None, None, xa_cat3("Illegal unique fact on ", def_op, (" value " + str(vn)))))
                elif al_equal(def_op, "param"):
                    if (nth(3, e) <= 0):
                        return xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, xa_air_v_push_err(errs, fn_name, None, None, ("Illegal unique fact on param value " + str(vn))))
                    else:
                        return xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)
                elif (not al_truthy(xa_air_v_unique_def_ok_p(e, blocks))):
                    return xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, xa_air_v_push_err(errs, fn_name, None, None, xa_cat3("Illegal unique fact on non-allocating op ", def_op, (" value " + str(vn)))))
                else:
                    return xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)
            else:
                return xa_air_v_check_unique_const_valtbl_blks(tail(vnames), valtbl, blocks, fn_name, errs)

# Convenience wrapper invoking xa-air-v-check-unique-const-valtbl-blks without block lookup.
def xa_air_v_check_unique_const_valtbl(vnames, valtbl, fn_name, errs):
    return xa_air_v_check_unique_const_valtbl_blks(vnames, valtbl, None, fn_name, errs)

# Identifies fixed-offset AIR-L memory and atomic instructions subject to constant-offset bounds checking.
def xa_air_v_mem_op_p(opstr):
    return (
        al_equal(opstr, "l.load") or
        (
            al_equal(opstr, "l.load.imm") or
            (
                al_equal(opstr, "l.load.vol") or
                (
                    al_equal(opstr, "l.store") or
                    (
                        al_equal(opstr, "l.store.wb") or
                        (
                            al_equal(opstr, "v.load") or
                            (
                                al_equal(opstr, "v.store") or
                                (
                                    al_equal(opstr, "l.load.acq") or
                                    (
                                        al_equal(opstr, "l.load.sc") or
                                        (
                                            al_equal(opstr, "l.store.rel") or
                                            (
                                                al_equal(opstr, "l.store.sc") or
                                                (al_equal(opstr, "l.cas") or (al_equal(opstr, "l.xchg") or al_equal(opstr, "l.xadd")))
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

# Normalizes memory instruction operands into (imm-type base offset val) with or without a leading type.
def xa_air_v_mem_operands(args):
    if (args is None):
        return [None, None, None, None]
    elif al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")):
        return [
            xa_air_v_op_arg1(head(args)),
            (nth(1, args) if pairp(tail(args)) else None),
            (nth(2, args) if pairp(tail(tail(args))) else None),
            (nth(3, args) if pairp(tail(tail(tail(args)))) else None)
        ]
    else:
        return [
            None,
            head(args),
            (nth(1, args) if pairp(tail(args)) else None),
            (nth(2, args) if pairp(tail(tail(args))) else None)
        ]

# Resolves the heap-layout window governing a constant-offset access on a val base: the nearest `kind`
# refinement, or only the header word of a tag-N object when a `tag` refinement contradicts that kind. Facts that
# disagree describe a path no value takes, and the one access the compiler emits there is a union member guard
# reading the header of a tag-5 object it statically knows as a string, so every other offset fails closed and a
# contradicting non-pointer tag (0 or 7) admits none. Returns `(name tag min-off max-off var-size-p)`, or nil when
# no layout is known.
def xa_air_v_offset_window(bname, valtbl, blocks):
    kf = xa_air_v_chain_get_fact_loop(bname, "kind", valtbl, blocks, {}, 0)
    if (kf is None):
        return None
    else:
        kname = tail(kf)
        kinfo = xa_air_kind_info(kname)
        if (kinfo is None):
            return None
        else:
            tf = xa_air_v_chain_get_fact_loop(bname, "tag", valtbl, blocks, {}, 0)
            tg = (None if (tf is None) else tail(tf))
            if ((not numberp(tg)) or al_num_eq(tg, nth(1, kinfo))):
                return [kname, nth(1, kinfo), nth(2, kinfo), nth(3, kinfo), nth(4, kinfo)]
            elif ((tg >= 1) and (tg <= 6)):
                return [(kname + (" refined to tag " + str(tg))), tg, (0 - tg), (0 - tg), None]
            else:
                return [(kname + (" refined to non-pointer tag " + str(tg))), tg, 0, -8, None]

# Verifies constant byte offsets against known heap object kind bounds (min-off..max-off) and access width.
def xa_air_v_check_const_offset(opstr, args, valtbl, blocks, fn_name, blk_name, src, errs):
    if (xa_air_v_mem_op_p(opstr) is None):
        return errs
    else:
        mops = xa_air_v_mem_operands(args)
        mty = nth(0, mops)
        base_op = nth(1, mops)
        off_op = nth(2, mops)
        if (al_eq(xa_air_v_op_tag(base_op), sym("var")) and al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))):
            bname = xa_air_v_op_arg1(base_op)
            bty = xa_air_v_val_type(bname, valtbl)
            off = xa_air_v_op_arg1(off_op)
            win = xa_air_v_offset_window(bname, valtbl, blocks)
            if (win is None):
                return errs
            else:
                kname = nth(0, win)
                tag = nth(1, win)
                min_off = nth(2, win)
                max_off = nth(3, win)
                var_p = nth(4, win)
                tb = (8 if (mty is None) else xa_air_type_bytes(mty))
                w = (tb if (tb > 0) else 8)
                lo = ((min_off + tag) if al_truthy(xa_air_v_type_is_p(bty, "ptr")) else min_off)
                hi_end = (((max_off + tag) + 8) if al_truthy(xa_air_v_type_is_p(bty, "ptr")) else (max_off + 8))
                if ((off < lo) or ((var_p is None) and ((off + w) > hi_end))):
                    return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                        "Constant offset ",
                        str(off),
                        " (width ",
                        str(w),
                        xa_cat5(") out of bounds for kind ", str(kname), " [", str(lo), (".." + (str((hi_end - w)) + "]")))
                    ))
                else:
                    return errs
        else:
            return errs

# Extracts the thread-context slot name string from a symbol, string, or kind immediate operand.
def xa_air_v_tc_slot_name(slot_op):
    stag = xa_air_v_op_tag(slot_op)
    if (al_eq(stag, sym("imm-sym")) or al_eq(stag, sym("imm-str")) or al_eq(stag, sym("imm-kind"))):
        return str(xa_air_v_op_arg1(slot_op))
    elif (stringp(slot_op) or symbolp(slot_op)):
        return str(slot_op)
    else:
        return None

# Validates an indexed TC slot access (i64 index, array-sized slot, bounds check, privileged dynamic index).
def xa_air_v_check_tc_idx(idx_op, opstr, sname, qwords, priv_p, valtbl, fn_name, blk_name, src, errs):
    ity = xa_air_v_op_type(idx_op, valtbl)
    e0 = (
        errs
        if al_truthy(xa_air_v_type_is_p(ity, "i64"))
        else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " index must have type i64"))
    )
    if al_num_eq(qwords, 1):
        return xa_air_v_push_err(e0, fn_name, blk_name, src, (opstr + (" indexed form not allowed on scalar slot " + sname)))
    elif al_eq(xa_air_v_op_tag(idx_op), sym("imm-i")):
        k = xa_air_v_op_arg1(idx_op)
        if ((k < 0) or (k >= qwords)):
            return xa_air_v_push_err(e0, fn_name, blk_name, src, xa_cat4(opstr, " index out of bounds for TC slot ", sname, (": " + str(k))))
        else:
            return e0
    elif (priv_p is None):
        return xa_air_v_push_err(e0, fn_name, blk_name, src, (opstr + " dynamic TC index requires privileged module"))
    else:
        return e0

# Loads that copy a memory word into their destination (plain, indexed, ordered, TC, and atomic old-value reads).
def xa_air_v_ptr_mem_load_op_p(opstr):
    return (
        al_equal(opstr, "l.load") or
        (
            al_equal(opstr, "l.load.imm") or
            (
                al_equal(opstr, "l.load.vol") or
                (
                    al_equal(opstr, "l.load.acq") or
                    (
                        al_equal(opstr, "l.load.sc") or
                        (
                            al_equal(opstr, "l.loadx") or
                            (
                                al_equal(opstr, "l.tc.load") or
                                (al_equal(opstr, "l.cas") or (al_equal(opstr, "l.xchg") or al_equal(opstr, "l.xadd")))
                            )
                        )
                    )
                )
            )
        )
    )

# Stores and atomics whose last operand is the word written to memory (plain, indexed, ordered, and TC stores).
def xa_air_v_ptr_mem_store_op_p(opstr):
    return (
        al_equal(opstr, "l.store") or
        (
            al_equal(opstr, "l.storex") or
            (
                al_equal(opstr, "l.store.rel") or
                (
                    al_equal(opstr, "l.store.sc") or
                    (
                        al_equal(opstr, "l.tc.store") or
                        (al_equal(opstr, "l.cas") or (al_equal(opstr, "l.xchg") or al_equal(opstr, "l.xadd")))
                    )
                )
            )
        )
    )

# Returns the last operand of an operand list (the value a store or atomic writes), or nil when empty.
def xa_air_v_last_arg(args):
    if (not pairp(args)):
        return None
    elif (tail(args) is None):
        return head(args)
    else:
        return xa_air_v_last_arg(tail(args))

# True when any instruction destination is declared with type `ptr`.
def xa_air_v_any_ptr_dst_p(dsts):
    if (dsts is None):
        return None
    elif al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "ptr")):
        return True
    else:
        return xa_air_v_any_ptr_dst_p(tail(dsts))

# Rejects a raw `ptr` moved through memory (a `(type ptr)` access, a ptr loaded into a dst, or a ptr operand stored)
# outside privileged modules: Rule P1 sees only SSA values there (mirrors alien-ir-verify; lowering never emits one).
def xa_air_v_check_ptr_mem(opstr, args, dsts, valtbl, priv_p, fn_name, blk_name, src, errs):
    if (al_truthy(priv_p) or
        (not (al_truthy(xa_air_v_ptr_mem_load_op_p(opstr)) or al_truthy(xa_air_v_ptr_mem_store_op_p(opstr))))):
        return errs
    else:
        mty = (
            xa_air_v_op_arg1(head(args))
            if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            else None
        )
        ld_ptr = (xa_air_v_any_ptr_dst_p(dsts) if al_truthy(xa_air_v_ptr_mem_load_op_p(opstr)) else None)
        st_ptr = (
            xa_air_v_type_is_p(xa_air_v_op_type(xa_air_v_last_arg(args), valtbl), "ptr")
            if al_truthy(xa_air_v_ptr_mem_store_op_p(opstr))
            else None
        )
        if (al_truthy(xa_air_v_type_is_p(mty, "ptr")) or al_truthy(ld_ptr) or al_truthy(st_ptr)):
            return xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " moves a raw ptr through memory, which requires a privileged module (Rule P1 cannot track it)"))
        else:
            return errs

# Verifies l.tc.load/l.tc.store slot existence, privilege level, GC-scanned val typing, and index bounds.
# Sandboxed builtin fast paths may read the sandbox mode, but only privileged code can write it.
def xa_air_v_check_tc_op(opstr, args, dsts, valtbl, priv_p, fn_name, blk_name, src, errs):
    if (not (al_equal(opstr, "l.tc.load") or al_equal(opstr, "l.tc.store"))):
        return errs
    else:
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        slot_op = (head(rem) if pairp(rem) else None)
        sname = xa_air_v_tc_slot_name(slot_op)
        sinfo = (None if (sname is None) else xa_air_tc_slot_info(sname))
        if (sinfo is None):
            return xa_air_v_push_err(errs, fn_name, blk_name, src, ("Unknown or invalid TC slot in " + (opstr + (": " + format_sexp(slot_op)))))
        else:
            scanned_p = nth(1, sinfo)
            qwords = xa_air_tc_slot_qwords(sname)
            nrem = xa_list_len(rem)
            read_sandbox_p = (
                (
                    (
                        (xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "i64") if pairp(dsts) else None)
                        if al_num_eq(nrem, 1)
                        else None
                    )
                    if al_equal(opstr, "l.tc.load")
                    else None
                )
                if al_equal(sname, "sandbox")
                else None
            )
            ep = (
                xa_air_v_push_err(errs, fn_name, blk_name, src, ("l.tc.load/store on privileged TC slot requires privileged module: " + sname))
                if ((priv_p is None) and (xa_air_tc_slot_public_p(sname) is None) and (read_sandbox_p is None))
                else errs
            )
            if al_equal(opstr, "l.tc.load"):
                e1 = (
                    ep
                    if al_equal(xa_list_len(dsts), 1)
                    else xa_air_v_push_err(ep, fn_name, blk_name, src, "l.tc.load must have 1 dst")
                )
                e2 = (
                    (
                        lambda dty:
                            (
                                lambda ea:
                                    (
                                        xa_air_v_push_err(ea, fn_name, blk_name, src, ("GC-scanned TC slot " + (sname + " requires val dst")))
                                        if (al_truthy(scanned_p) and (xa_air_v_type_is_p(dty, "val") is None))
                                        else ea
                                    )
                            )((
                                    e1
                                    if ((mty is None) or al_truthy(xa_air_type_eq_p(dty, mty)))
                                    else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.tc.load dst type mismatches imm-type")
                                ))
                    )(xa_air_v_dst_type(head(dsts)))
                    if pairp(dsts)
                    else e1
                )
                if al_num_eq(nrem, 1):
                    return e2
                elif al_num_eq(nrem, 2):
                    return xa_air_v_check_tc_idx(nth(1, rem), opstr, sname, qwords, priv_p, valtbl, fn_name, blk_name, src, e2)
                else:
                    return xa_air_v_push_err(e2, fn_name, blk_name, src, "Malformed l.tc.load operands")
            else:
                e0 = (
                    ep
                    if (dsts is None)
                    else xa_air_v_push_err(ep, fn_name, blk_name, src, "l.tc.store cannot have dsts")
                )
                if al_num_eq(nrem, 2):
                    val_op = nth(1, rem)
                    vty = xa_air_v_op_type(val_op, valtbl)
                    e1 = (
                        e0
                        if ((mty is None) or ((not (vty is None)) and al_truthy(xa_air_type_eq_p(vty, mty))))
                        else xa_air_v_push_err(e0, fn_name, blk_name, src, "l.tc.store value type mismatches imm-type")
                    )
                    if (al_truthy(scanned_p) and ((vty is None) or (xa_air_v_type_is_p(vty, "val") is None))):
                        return xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4("Cannot store non-val type ", format_sexp(vty), " into GC-scanned TC slot ", sname))
                    else:
                        return e1
                elif al_num_eq(nrem, 3):
                    idx_op = nth(1, rem)
                    val_op = nth(2, rem)
                    vty = xa_air_v_op_type(val_op, valtbl)
                    e1 = xa_air_v_check_tc_idx(idx_op, opstr, sname, qwords, priv_p, valtbl, fn_name, blk_name, src, e0)
                    e2 = (
                        e1
                        if ((mty is None) or ((not (vty is None)) and al_truthy(xa_air_type_eq_p(vty, mty))))
                        else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.tc.store value type mismatches imm-type")
                    )
                    if (al_truthy(scanned_p) and ((vty is None) or (xa_air_v_type_is_p(vty, "val") is None))):
                        return xa_air_v_push_err(e2, fn_name, blk_name, src, xa_cat4("Cannot store non-val type ", format_sexp(vty), " into GC-scanned TC slot ", sname))
                    else:
                        return e2
                else:
                    return xa_air_v_push_err(e0, fn_name, blk_name, src, "Malformed l.tc.store operands")

# Rejects memory orderings that are semantically illegal for a specific atomic load, store, or fence op.
def xa_air_v_atomic_ord_bad_p(opstr, ostr):
    if al_equal(opstr, "l.load.acq"):
        return (
            al_equal(ostr, "rel") or
            (
                al_equal(ostr, "release") or
                (
                    al_equal(ostr, "acqrel") or
                    (al_equal(ostr, "acq_rel") or (al_equal(ostr, "rlx") or al_equal(ostr, "relaxed")))
                )
            )
        )
    elif al_equal(opstr, "l.load.sc"):
        return (
            al_equal(ostr, "rel") or
            (
                al_equal(ostr, "release") or
                (
                    al_equal(ostr, "acqrel") or
                    (
                        al_equal(ostr, "acq_rel") or
                        (
                            al_equal(ostr, "acq") or
                            (al_equal(ostr, "acquire") or (al_equal(ostr, "rlx") or al_equal(ostr, "relaxed")))
                        )
                    )
                )
            )
        )
    elif al_equal(opstr, "l.store.rel"):
        return (
            al_equal(ostr, "acq") or
            (
                al_equal(ostr, "acquire") or
                (
                    al_equal(ostr, "acqrel") or
                    (al_equal(ostr, "acq_rel") or (al_equal(ostr, "rlx") or al_equal(ostr, "relaxed")))
                )
            )
        )
    elif al_equal(opstr, "l.store.sc"):
        return (
            al_equal(ostr, "acq") or
            (
                al_equal(ostr, "acquire") or
                (
                    al_equal(ostr, "acqrel") or
                    (
                        al_equal(ostr, "acq_rel") or
                        (
                            al_equal(ostr, "rel") or
                            (al_equal(ostr, "release") or (al_equal(ostr, "rlx") or al_equal(ostr, "relaxed")))
                        )
                    )
                )
            )
        )
    elif al_equal(opstr, "l.fence"):
        return (al_equal(ostr, "rlx") or al_equal(ostr, "relaxed"))
    else:
        return None

# Extracts the byte-offset operand from an atomic memory instruction's remaining arguments.
def xa_air_v_atomic_off_op(opstr, rem):
    n = xa_list_len(rem)
    if (al_equal(opstr, "l.load.acq") or al_equal(opstr, "l.load.sc")):
        if (n >= 2):
            return nth(1, rem)
        else:
            return None
    elif (al_equal(opstr, "l.store.rel") or
        al_equal(opstr, "l.store.sc") or
        al_equal(opstr, "l.xchg") or
        al_equal(opstr, "l.xadd")):
        if (n >= 3):
            return nth(1, rem)
        else:
            return None
    elif al_equal(opstr, "l.cas"):
        if (n >= 4):
            return nth(1, rem)
        else:
            return None
    else:
        return None

# Identifies atomic RMW and fence ops (l.cas, l.xchg, l.xadd, l.fence) requiring an explicit (ord ...) clause.
def xa_air_v_atomic_needs_ord_p(opstr):
    return (
        al_equal(opstr, "l.cas") or
        (al_equal(opstr, "l.xchg") or (al_equal(opstr, "l.xadd") or al_equal(opstr, "l.fence")))
    )

# Resolves the 3-bit runtime pointer tag for a val base from its tag or kind refinement chain.
def xa_air_v_val_tag_num(bname, valtbl, blocks):
    th = xa_air_v_chain_get_fact_loop(bname, "tag", valtbl, blocks, {}, 0)
    if (not (th is None)):
        return tail(th)
    else:
        kh = xa_air_v_chain_get_fact_loop(bname, "kind", valtbl, blocks, {}, 0)
        if (kh is None):
            return None
        else:
            ki = xa_air_kind_info(tail(kh))
            if (ki is None):
                return None
            else:
                return nth(1, ki)

# Verifies atomic ordering clauses and natural alignment of constant offsets (accounting for tagged val pointers).
def xa_air_v_check_atomic(opstr, flags, args, attrs, valtbl, blocks, fn_name, blk_name, src, errs):
    if al_num_eq((flags & 8), 0):
        return errs
    else:
        ord_cnt = al_wrap((xa_air_v_count_tag(attrs, "ord", 0) + xa_air_v_count_tag(attrs, "ordering", 0)))
        e0 = (
            xa_air_v_push_err(errs, fn_name, blk_name, src, ("Duplicate ord attribute on atomic op " + opstr))
            if (ord_cnt > 1)
            else errs
        )
        oa1 = xa_air_v_get_attr(attrs, "ord")
        oa2 = (xa_air_v_get_attr(attrs, "ordering") if (oa1 is None) else oa1)
        oa = (
            cons(True, xa_air_v_op_arg1(head(args)))
            if ((oa2 is None) and
                al_equal(opstr, "l.fence") and
                pairp(args) and
                (al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")) or
                    al_eq(xa_air_v_op_tag(head(args)), sym("imm-str"))))
            else oa2
        )
        e1 = ((
            xa_air_v_push_err(e0, fn_name, blk_name, src, ("Atomic op " + (opstr + " requires explicit ordering (ord ...)")))
            if al_truthy(xa_air_v_atomic_needs_ord_p(opstr))
            else e0
        ) if (oa is None) else (
            lambda ord:
                (xa_air_v_push_err(e0, fn_name, blk_name, src, ("Invalid atomic ordering " + format_sexp(ord))) if (xa_air_ord_valid_p(ord) is None) else (xa_air_v_push_err(e0, fn_name, blk_name, src, xa_cat4("Illegal ordering ", str(ord), " for atomic op ", opstr)) if al_truthy(xa_air_v_atomic_ord_bad_p(opstr, str(ord))) else e0))
        )(tail(oa)))
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        tb = (8 if (mty is None) else xa_air_type_bytes(mty))
        align = (tb if (tb > 0) else 8)
        rem = (tail(args) if al_truthy(has_ty) else args)
        base_op = (head(rem) if pairp(rem) else None)
        off_op = xa_air_v_atomic_off_op(opstr, rem)
        if (al_eq(xa_air_v_op_tag(base_op), sym("var")) and al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))):
            bname = xa_air_v_op_arg1(base_op)
            bty = xa_air_v_val_type(bname, valtbl)
            off = xa_air_v_op_arg1(off_op)
            if al_truthy(xa_air_v_type_is_p(bty, "ptr")):
                if (not al_num_eq((off % align), 0)):
                    return xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat5("Misaligned atomic offset ", str(off), " (align ", str(align), (") on ptr in " + opstr)))
                else:
                    return e1
            elif al_truthy(xa_air_v_type_is_p(bty, "val")):
                tg = xa_air_v_val_tag_num(bname, valtbl, blocks)
                if (tg is None):
                    return xa_air_v_push_err(e1, fn_name, blk_name, src, ("Atomic op on val base without known tag/kind in " + opstr))
                elif (not al_num_eq(((off + tg) % align), 0)):
                    return xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat5(
                        "Misaligned atomic offset ",
                        str(off),
                        " (tag ",
                        str(tg),
                        (", align " + (str(align) + (") on val in " + opstr)))
                    ))
                else:
                    return e1
            else:
                return e1
        else:
            return e1

# Verifies that every operand in a list has the exact expected AIR type.
def xa_air_v_check_all_args_type(args, expected, valtbl, fn_name, blk_name, src, opstr, errs):
    if (args is None):
        return errs
    else:
        aty = xa_air_v_op_type(head(args), valtbl)
        if ((not (aty is None)) and al_truthy(xa_air_type_eq_p(aty, expected))):
            return xa_air_v_check_all_args_type(tail(args), expected, valtbl, fn_name, blk_name, src, opstr, errs)
        else:
            return xa_air_v_check_all_args_type(tail(args), expected, valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(opstr, " expects arg of type ", format_sexp(expected), ", got ", format_sexp(aty))))

# Verifies that every operand in a list has an unboxed raw integer type (i8..i64).
def xa_air_v_check_all_args_raw_int(args, valtbl, fn_name, blk_name, src, opstr, errs):
    if (args is None):
        return errs
    else:
        aty = xa_air_v_op_type(head(args), valtbl)
        if ((not (aty is None)) and al_truthy(xa_air_v_raw_int_type_p(aty))):
            return xa_air_v_check_all_args_raw_int(tail(args), valtbl, fn_name, blk_name, src, opstr, errs)
        else:
            return xa_air_v_check_all_args_raw_int(tail(args), valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " expects raw integer arg, got ", format_sexp(aty), "")))

# Verifies that every operand in a list has a raw integer or ptr type for low-level comparisons.
def xa_air_v_check_all_args_int_or_ptr(args, valtbl, fn_name, blk_name, src, opstr, errs):
    if (args is None):
        return errs
    else:
        aty = xa_air_v_op_type(head(args), valtbl)
        if ((not (aty is None)) and
            (al_truthy(xa_air_v_raw_int_type_p(aty)) or al_truthy(xa_air_v_type_is_p(aty, "ptr")))):
            return xa_air_v_check_all_args_int_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, errs)
        else:
            return xa_air_v_check_all_args_int_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " expects raw integer or ptr arg, got ", format_sexp(aty), "")))

# Checks direct call argument count and types against the callee function's declared parameters.
def xa_air_v_check_call_sig_args(cargs, fparams, idx, cname, valtbl, fn_name, blk_name, src, opstr, errs):
    if ((cargs is None) and (fparams is None)):
        return errs
    elif ((cargs is None) or (fparams is None)):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " arity mismatch"))
    else:
        aty = xa_air_v_op_type(head(cargs), valtbl)
        pty = xa_air_v_param_type(head(fparams))
        e1 = (
            errs
            if ((not (aty is None)) and (not (pty is None)) and al_truthy(xa_air_type_eq_p(aty, pty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                opstr,
                " to ",
                cname,
                " arg #",
                xa_cat3(str(idx), " type mismatch: expected ", format_sexp(pty))
            ))
        )
        return xa_air_v_check_call_sig_args(tail(cargs), tail(fparams), al_wrap((idx + 1)), cname, valtbl, fn_name, blk_name, src, opstr, e1)

# Checks direct call destination count and types against the callee function's declared return types.
def xa_air_v_check_call_sig_rets(dsts, frets, idx, cname, fn_name, blk_name, src, opstr, errs):
    if ((dsts is None) and (frets is None)):
        return errs
    elif ((dsts is None) or (frets is None)):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " return arity mismatch"))
    else:
        dty = xa_air_v_dst_type(head(dsts))
        rty = head(frets)
        e1 = (
            errs
            if ((not (dty is None)) and (not (rty is None)) and al_truthy(xa_air_type_eq_p(dty, rty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                opstr,
                " to ",
                cname,
                " ret #",
                xa_cat3(str(idx), " type mismatch: expected ", format_sexp(rty))
            ))
        )
        return xa_air_v_check_call_sig_rets(tail(dsts), tail(frets), al_wrap((idx + 1)), cname, fn_name, blk_name, src, opstr, e1)

# Verifies that a tail-callee's return type list matches the enclosing caller's return signature.
def xa_air_v_check_type_lists_match(t1, t2, idx, cname, fn_name, blk_name, src, opstr, errs):
    if ((t1 is None) and (t2 is None)):
        return errs
    elif ((t1 is None) or (t2 is None)):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " return arity does not match caller"))
    else:
        e1 = (
            errs
            if al_truthy(xa_air_type_eq_p(head(t1), head(t2)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(opstr, " to ", cname, " ret #", (str(idx) + " does not match caller return type")))
        )
        return xa_air_v_check_type_lists_match(tail(t1), tail(t2), al_wrap((idx + 1)), cname, fn_name, blk_name, src, opstr, e1)

# Verifies that syscall arguments passed to l.sys are all i64 or ptr.
def xa_air_v_check_all_args_i64_or_ptr(args, valtbl, fn_name, blk_name, src, opstr, errs):
    if (args is None):
        return errs
    else:
        aty = xa_air_v_op_type(head(args), valtbl)
        if ((not (aty is None)) and
            (al_truthy(xa_air_v_type_is_p(aty, "i64")) or al_truthy(xa_air_v_type_is_p(aty, "ptr")))):
            return xa_air_v_check_all_args_i64_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, errs)
        else:
            return xa_air_v_check_all_args_i64_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " expects i64 or ptr arg, got ", format_sexp(aty), "")))

# Whitelists the supported Linux x86-64 syscall names permitted in l.sys instructions.
def xa_air_v_known_sys_p(sname):
    return (
        al_equal(sname, "read") or
        (
            al_equal(sname, "write") or
            (
                al_equal(sname, "open") or
                (
                    al_equal(sname, "close") or
                    (
                        al_equal(sname, "stat") or
                        (
                            al_equal(sname, "fstat") or
                            (
                                al_equal(sname, "lstat") or
                                (
                                    al_equal(sname, "poll") or
                                    (
                                        al_equal(sname, "lseek") or
                                        (
                                            al_equal(sname, "mmap") or
                                            (
                                                al_equal(sname, "mprotect") or
                                                (
                                                    al_equal(sname, "munmap") or
                                                    (
                                                        al_equal(sname, "madvise") or
                                                        (
                                                            al_equal(sname, "brk") or
                                                            (
                                                                al_equal(sname, "rt_sigaction") or
                                                                (
                                                                    al_equal(sname, "ioctl") or
                                                                    (
                                                                        al_equal(sname, "pread64") or
                                                                        (
                                                                            al_equal(sname, "pwrite64") or
                                                                            (
                                                                                al_equal(sname, "pipe") or
                                                                                (
                                                                                    al_equal(sname, "sched_yield") or
                                                                                    (
                                                                                        al_equal(sname, "dup") or
                                                                                        (
                                                                                            al_equal(sname, "dup2") or
                                                                                            (
                                                                                                al_equal(sname, "nanosleep") or
                                                                                                (
                                                                                                    al_equal(sname, "getpid") or
                                                                                                    (
                                                                                                        al_equal(sname, "socket") or
                                                                                                        (
                                                                                                            al_equal(sname, "connect") or
                                                                                                            (
                                                                                                                al_equal(sname, "accept") or
                                                                                                                (
                                                                                                                    al_equal(sname, "sendto") or
                                                                                                                    (
                                                                                                                        al_equal(sname, "recvfrom") or
                                                                                                                        (
                                                                                                                            al_equal(sname, "shutdown") or
                                                                                                                            (
                                                                                                                                al_equal(sname, "bind") or
                                                                                                                                (
                                                                                                                                    al_equal(sname, "listen") or
                                                                                                                                    (
                                                                                                                                        al_equal(sname, "setsockopt") or
                                                                                                                                        (
                                                                                                                                            al_equal(sname, "getsockopt") or
                                                                                                                                            (
                                                                                                                                                al_equal(sname, "clone") or
                                                                                                                                                (
                                                                                                                                                    al_equal(sname, "fork") or
                                                                                                                                                    (
                                                                                                                                                        al_equal(sname, "execve") or
                                                                                                                                                        (
                                                                                                                                                            al_equal(sname, "exit") or
                                                                                                                                                            (
                                                                                                                                                                al_equal(sname, "wait4") or
                                                                                                                                                                (
                                                                                                                                                                    al_equal(sname, "waitid") or
                                                                                                                                                                    (
                                                                                                                                                                        al_equal(sname, "kill") or
                                                                                                                                                                        (
                                                                                                                                                                            al_equal(sname, "setpgid") or
                                                                                                                                                                            (
                                                                                                                                                                                al_equal(sname, "fcntl") or
                                                                                                                                                                                (
                                                                                                                                                                                    al_equal(sname, "flock") or
                                                                                                                                                                                    (
                                                                                                                                                                                        al_equal(sname, "fsync") or
                                                                                                                                                                                        (
                                                                                                                                                                                            al_equal(sname, "fdatasync") or
                                                                                                                                                                                            (
                                                                                                                                                                                                al_equal(sname, "ftruncate") or
                                                                                                                                                                                                (
                                                                                                                                                                                                    al_equal(sname, "getcwd") or
                                                                                                                                                                                                    (
                                                                                                                                                                                                        al_equal(sname, "chdir") or
                                                                                                                                                                                                        (
                                                                                                                                                                                                            al_equal(sname, "rename") or
                                                                                                                                                                                                            (
                                                                                                                                                                                                                al_equal(sname, "mkdir") or
                                                                                                                                                                                                                (
                                                                                                                                                                                                                    al_equal(sname, "rmdir") or
                                                                                                                                                                                                                    (
                                                                                                                                                                                                                        al_equal(sname, "unlink") or
                                                                                                                                                                                                                        (
                                                                                                                                                                                                                            al_equal(sname, "readlink") or
                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                al_equal(sname, "chmod") or
                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                    al_equal(sname, "umask") or
                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                        al_equal(sname, "getrlimit") or
                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                            al_equal(sname, "getuid") or
                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                al_equal(sname, "getgid") or
                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                    al_equal(sname, "geteuid") or
                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                        al_equal(sname, "getegid") or
                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                            al_equal(sname, "getppid") or
                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                al_equal(sname, "arch_prctl") or
                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                    al_equal(sname, "gettid") or
                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                        al_equal(sname, "futex") or
                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                            al_equal(sname, "getdents64") or
                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                al_equal(sname, "clock_gettime") or
                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                    al_equal(sname, "exit_group") or
                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                        al_equal(sname, "openat") or
                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                            al_equal(sname, "mkdirat") or
                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                al_equal(sname, "newfstatat") or
                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                    al_equal(sname, "unlinkat") or
                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                        al_equal(sname, "readlinkat") or
                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                            al_equal(sname, "renameat") or
                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                al_equal(sname, "fchmodat") or
                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                    al_equal(sname, "ppoll") or
                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                        al_equal(sname, "dup3") or
                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                            al_equal(sname, "pipe2") or
                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                al_equal(sname, "renameat2") or
                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                    al_equal(sname, "getrandom") or
                                                                                                                                                                                                                                                                                                                                    (
                                                                                                                                                                                                                                                                                                                                        al_equal(sname, "statx") or
                                                                                                                                                                                                                                                                                                                                        (
                                                                                                                                                                                                                                                                                                                                            al_equal(sname, "prctl") or
                                                                                                                                                                                                                                                                                                                                            (
                                                                                                                                                                                                                                                                                                                                                al_equal(sname, "accept4") or
                                                                                                                                                                                                                                                                                                                                                (
                                                                                                                                                                                                                                                                                                                                                    al_equal(sname, "prlimit64") or
                                                                                                                                                                                                                                                                                                                                                    (al_equal(sname, "seccomp") or (al_equal(sname, "close_range") or al_equal(sname, "fchmod")))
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

# Checks whether an operand refers to static imm-data or an immutable SSA value.
def xa_air_v_op_immutable_p(op, valtbl, blocks):
    return (
        True
        if al_eq(xa_air_v_op_tag(op), sym("imm-data"))
        else (
            xa_air_v_val_immutable_p(xa_air_v_op_arg1(op), valtbl, blocks)
            if al_eq(xa_air_v_op_tag(op), sym("var"))
            else None
        )
    )

# Performs per-opcode operand, destination, immutability, and call-signature type checks across AIR instructions.
def xa_air_v_check_inst_typing(inst, valtbl, blocks, data_map, fn_map, priv_p, fn_name, blk_name, errs):
    opstr = str(xa_air_inst_op(inst))
    args = xa_air_inst_args(inst)
    dsts = xa_air_inst_dsts(inst)
    src = xa_air_inst_src(inst)
    ndsts = xa_list_len(dsts)
    d0ty = (xa_air_v_dst_type(head(dsts)) if pairp(dsts) else None)
    if (al_equal(opstr, "l.load") or
        al_equal(opstr, "l.load.imm") or
        al_equal(opstr, "l.load.vol") or
        al_equal(opstr, "l.load.acq") or
        al_equal(opstr, "l.load.sc")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        base_op = (head(rem) if pairp(rem) else None)
        off_op = (nth(1, rem) if (pairp(rem) and pairp(tail(rem))) else None)
        bty = xa_air_v_op_type(base_op, valtbl)
        oty = xa_air_v_op_type(off_op, valtbl)
        e1 = (
            errs
            if al_num_eq(ndsts, 1)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " requires 1 dst"))
        )
        e2 = (
            e1
            if ((mty is None) or (d0ty is None) or al_truthy(xa_air_type_eq_p(d0ty, mty)))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " dst type mismatches imm-type"))
        )
        e3 = (
            e2
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, (opstr + " base must be val or ptr"))
        )
        e4 = (
            e3
            if ((not (oty is None)) and al_truthy(xa_air_v_type_is_p(oty, "i64")))
            else xa_air_v_push_err(e3, fn_name, blk_name, src, (opstr + " offset must be i64"))
        )
        if al_equal(opstr, "l.load.imm"):
            if (al_eq(xa_air_v_op_tag(base_op), sym("var")) and
                al_truthy(xa_air_v_val_immutable_p(xa_air_v_op_arg1(base_op), valtbl, blocks))):
                return e4
            elif al_eq(xa_air_v_op_tag(base_op), sym("imm-data")):
                return e4
            else:
                return xa_air_v_push_err(e4, fn_name, blk_name, src, "l.load.imm requires immutable or constant base")
        else:
            return e4
    elif al_equal(opstr, "l.loadx"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        bty = (xa_air_v_op_type(head(rem), valtbl) if pairp(rem) else None)
        ity = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        e1 = (
            errs
            if al_num_eq(ndsts, 1)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.loadx requires 1 dst")
        )
        e2 = (
            e1
            if ((mty is None) or (d0ty is None) or al_truthy(xa_air_type_eq_p(d0ty, mty)))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.loadx dst type mismatches imm-type")
        )
        e3 = (
            e2
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, "l.loadx base must be val or ptr")
        )
        if ((not (ity is None)) and al_truthy(xa_air_v_type_is_p(ity, "i64"))):
            return e3
        else:
            return xa_air_v_push_err(e3, fn_name, blk_name, src, "l.loadx index must be i64")
    elif (al_equal(opstr, "l.store") or al_equal(opstr, "l.store.rel") or al_equal(opstr, "l.store.sc")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        bty = (xa_air_v_op_type(head(rem), valtbl) if pairp(rem) else None)
        oty = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        vop = (nth(2, rem) if (pairp(rem) and pairp(tail(tail(rem)))) else None)
        vty = xa_air_v_op_type(vop, valtbl)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " cannot have dsts"))
        )
        e2 = (
            e1
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " base must be val or ptr"))
        )
        e3 = (
            e2
            if ((not (oty is None)) and al_truthy(xa_air_v_type_is_p(oty, "i64")))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, (opstr + " offset must be i64"))
        )
        e4 = (
            e3
            if ((not (vty is None)) and ((mty is None) or al_truthy(xa_air_type_eq_p(vty, mty))))
            else xa_air_v_push_err(e3, fn_name, blk_name, src, (opstr + " stored value mismatches imm-type"))
        )
        if (al_truthy(xa_air_v_type_is_p(mty, "val")) and
            (not al_truthy(xa_air_v_op_is_val_p(vop, valtbl, data_map)))):
            return xa_air_v_push_err(e4, fn_name, blk_name, src, (opstr + " val store requires tagged val operand"))
        else:
            return e4
    elif al_equal(opstr, "l.storex"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        bty = (xa_air_v_op_type(head(rem), valtbl) if pairp(rem) else None)
        ity = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        vop = (head(reverse(rem)) if pairp(rem) else None)
        vty = xa_air_v_op_type(vop, valtbl)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.storex cannot have dsts")
        )
        e2 = (
            e1
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.storex base must be val or ptr")
        )
        e3 = (
            e2
            if ((not (ity is None)) and al_truthy(xa_air_v_type_is_p(ity, "i64")))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, "l.storex index must be i64")
        )
        e4 = (
            e3
            if ((not (vty is None)) and ((mty is None) or al_truthy(xa_air_type_eq_p(vty, mty))))
            else xa_air_v_push_err(e3, fn_name, blk_name, src, "l.storex stored value mismatches imm-type")
        )
        if (al_truthy(xa_air_v_type_is_p(mty, "val")) and
            (not al_truthy(xa_air_v_op_is_val_p(vop, valtbl, data_map)))):
            return xa_air_v_push_err(e4, fn_name, blk_name, src, "l.storex val store requires tagged val operand")
        else:
            return e4
    elif al_equal(opstr, "l.store.wb"):
        mops = xa_air_v_mem_operands(args)
        mty = nth(0, mops)
        base_op = nth(1, mops)
        off_op = nth(2, mops)
        val_op = nth(3, mops)
        bty = xa_air_v_op_type(base_op, valtbl)
        oty = xa_air_v_op_type(off_op, valtbl)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.store.wb cannot have dsts")
        )
        e2 = (
            e1
            if ((mty is None) or al_truthy(xa_air_v_type_is_p(mty, "val")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.store.wb imm-type must be val")
        )
        e3 = (
            e2
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, "l.store.wb base must be val or ptr")
        )
        e4 = (
            e3
            if ((not (oty is None)) and al_truthy(xa_air_v_type_is_p(oty, "i64")))
            else xa_air_v_push_err(e3, fn_name, blk_name, src, "l.store.wb offset must be i64")
        )
        e5 = (
            e4
            if al_truthy(xa_air_v_op_is_val_p(val_op, valtbl, data_map))
            else xa_air_v_push_err(e4, fn_name, blk_name, src, "l.store.wb value must have tagged val type")
        )
        if (al_eq(xa_air_v_op_tag(base_op), sym("imm-data")) or
            (al_eq(xa_air_v_op_tag(base_op), sym("var")) and
                al_truthy(xa_air_v_val_immutable_p(xa_air_v_op_arg1(base_op), valtbl, blocks)))):
            return xa_air_v_push_err(e5, fn_name, blk_name, src, "l.store.wb illegal on immutable or constant base")
        else:
            return e5
    elif al_equal(opstr, "l.bitcast"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        src_op = ((nth(1, args) if pairp(tail(args)) else None) if al_truthy(has_ty) else head(args))
        sty = xa_air_v_op_type(src_op, valtbl)
        e1 = (
            errs
            if al_num_eq(ndsts, 1)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.bitcast requires 1 dst")
        )
        e2 = (
            e1
            if ((mty is None) or (d0ty is None) or al_truthy(xa_air_type_eq_p(d0ty, mty)))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.bitcast dst type mismatches imm-type")
        )
        bad_d = (
            True
            if (d0ty is None)
            else al_or(
                xa_air_v_type_is_p(d0ty, "val"),
                lambda: al_or(
                    xa_air_v_type_is_p(d0ty, "ptr"),
                    lambda: al_or(xa_air_v_type_is_p(d0ty, "b1"), lambda: xa_air_v_vec_type_p(d0ty))
                )
            )
        )
        bad_s = (
            True
            if (sty is None)
            else al_or(
                xa_air_v_type_is_p(sty, "val"),
                lambda: al_or(
                    xa_air_v_type_is_p(sty, "ptr"),
                    lambda: al_or(xa_air_v_type_is_p(sty, "b1"), lambda: xa_air_v_vec_type_p(sty))
                )
            )
        )
        if (al_truthy(bad_d) or
            al_truthy(bad_s) or
            (not al_num_eq(xa_air_type_bytes(d0ty), xa_air_type_bytes(sty)))):
            return xa_air_v_push_err(e2, fn_name, blk_name, src, xa_cat4("Illegal l.bitcast between ", format_sexp(sty), " and ", format_sexp(d0ty)))
        else:
            return e2
    elif al_equal(opstr, "l.val.bits"):
        vty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "i64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.val.bits must produce 1 i64 dst")
        )
        if ((not (vty is None)) and al_truthy(xa_air_v_type_is_p(vty, "val"))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.val.bits arg0 must have type val")
    elif al_equal(opstr, "l.fix.word"):
        wty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.fix.word must produce 1 val dst")
        )
        if ((not (wty is None)) and al_truthy(xa_air_v_type_is_p(wty, "i64"))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.fix.word arg0 must have type i64")
    elif (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")):
        nty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        hty = (xa_air_v_op_type(nth(1, args), valtbl) if (pairp(args) and pairp(tail(args))) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "ptr")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 ptr dst"))
        )
        e2 = (
            e1
            if ((not (nty is None)) and al_truthy(xa_air_v_type_is_p(nty, "i64")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " size must be i64"))
        )
        e3 = (
            e2
            if ((not (hty is None)) and al_truthy(xa_air_v_type_is_p(hty, "i64")))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, (opstr + " header must be i64"))
        )
        if al_equal(opstr, "l.alloc.fill"):
            fty = (xa_air_v_op_type(nth(2, args), valtbl) if (pairp(args) and pairp(tail(tail(args)))) else None)
            if ((fty is None) or
                al_truthy(xa_air_v_vec_type_p(fty)) or
                al_truthy(xa_air_v_type_is_p(fty, "ptr"))):
                return xa_air_v_push_err(e3, fn_name, blk_name, src, "l.alloc.fill fill operand must be a non-ptr scalar or val")
            else:
                return e3
        else:
            return e3
    elif al_equal(opstr, "l.tag"):
        pty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        t_op = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.tag must produce 1 val dst")
        )
        e2 = (
            e1
            if ((not (pty is None)) and al_truthy(xa_air_v_type_is_p(pty, "ptr")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.tag arg0 must have type ptr")
        )
        if al_eq(xa_air_v_op_tag(t_op), sym("imm-i")):
            tg = xa_air_v_op_arg1(t_op)
            if ((tg >= 1) and (tg <= 6)):
                return e2
            else:
                return xa_air_v_push_err(e2, fn_name, blk_name, src, ("l.tag immediate tag must be in 1..6, got " + str(tg)))
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, "l.tag arg1 must be imm-i in 1..6")
    elif al_equal(opstr, "l.addr"):
        vty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "ptr")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.addr must produce 1 ptr dst")
        )
        if ((not (vty is None)) and al_truthy(xa_air_v_type_is_p(vty, "val"))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.addr arg0 must have type val")
    elif (al_equal(opstr, "l.add") or
        al_equal(opstr, "l.sub") or
        al_equal(opstr, "l.mul") or
        al_equal(opstr, "l.and") or
        al_equal(opstr, "l.or") or
        al_equal(opstr, "l.xor") or
        al_equal(opstr, "l.shl") or
        al_equal(opstr, "l.shr") or
        al_equal(opstr, "l.sar") or
        al_equal(opstr, "l.sdiv") or
        al_equal(opstr, "l.udiv") or
        al_equal(opstr, "l.srem") or
        al_equal(opstr, "l.urem") or
        al_equal(opstr, "l.mulh") or
        al_equal(opstr, "l.umulh") or
        al_equal(opstr, "l.not") or
        al_equal(opstr, "l.neg") or
        al_equal(opstr, "l.popcnt") or
        al_equal(opstr, "l.clz") or
        al_equal(opstr, "l.ctz") or
        al_equal(opstr, "l.bswap") or
        al_equal(opstr, "l.rotr32")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_raw_int_type_p(d0ty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 raw integer dst"))
        )
        return xa_air_v_check_all_args_raw_int(args, valtbl, fn_name, blk_name, src, opstr, e1)
    elif (al_equal(opstr, "l.zext") or al_equal(opstr, "l.sext") or al_equal(opstr, "l.trunc")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        src_op = ((nth(1, args) if pairp(tail(args)) else None) if al_truthy(has_ty) else head(args))
        sty = xa_air_v_op_type(src_op, valtbl)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_raw_int_type_p(d0ty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 raw integer dst"))
        )
        e2 = (
            e1
            if ((mty is None) or (d0ty is None) or al_truthy(xa_air_type_eq_p(d0ty, mty)))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " dst type mismatches imm-type"))
        )
        if ((not (sty is None)) and
            (al_truthy(xa_air_v_raw_int_type_p(sty)) or
                (al_equal(opstr, "l.zext") and al_truthy(xa_air_v_type_is_p(sty, "b1"))))):
            return e2
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, (opstr + " invalid source type " + format_sexp(sty)))
    elif (al_equal(opstr, "l.add.ovf") or
        al_equal(opstr, "l.sub.ovf") or
        al_equal(opstr, "l.mul.ovf") or
        al_equal(opstr, "l.add.c") or
        al_equal(opstr, "l.sub.c")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 2) and
                al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(nth(0, dsts)), "i64")) and
                al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(nth(1, dsts)), "b1")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must have dsts (i64 b1)"))
        )
        return xa_air_v_check_all_args_type(args, "i64", valtbl, fn_name, blk_name, src, opstr, e1)
    elif (al_equal(opstr, "l.eq") or
        al_equal(opstr, "l.ne") or
        al_equal(opstr, "l.lt") or
        al_equal(opstr, "l.le") or
        al_equal(opstr, "l.gt") or
        al_equal(opstr, "l.ge") or
        al_equal(opstr, "l.ult") or
        al_equal(opstr, "l.ule") or
        al_equal(opstr, "l.ugt") or
        al_equal(opstr, "l.uge")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "b1")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 b1 dst"))
        )
        return xa_air_v_check_all_args_int_or_ptr(args, valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "l.fcmp"):
        rem = (tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym"))) else args)
        a0ty = (xa_air_v_op_type(nth(0, rem), valtbl) if pairp(rem) else None)
        a1ty = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "b1")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.fcmp must produce 1 b1 dst")
        )
        if (al_truthy(xa_air_v_float_type_p(a0ty)) and
            al_truthy(xa_air_v_float_type_p(a1ty)) and
            al_truthy(xa_air_type_eq_p(a0ty, a1ty))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.fcmp expects matching float operands")
    elif al_equal(opstr, "l.select"):
        cty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        t1 = (xa_air_v_op_type(nth(1, args), valtbl) if (pairp(args) and pairp(tail(args))) else None)
        t2 = (xa_air_v_op_type(nth(2, args), valtbl) if (pairp(args) and pairp(tail(tail(args)))) else None)
        e1 = (
            errs
            if al_num_eq(ndsts, 1)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.select requires 1 dst")
        )
        e2 = (
            e1
            if ((not (cty is None)) and al_truthy(xa_air_v_type_is_p(cty, "b1")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.select cond must be b1")
        )
        if ((not (d0ty is None)) and
            (not (t1 is None)) and
            (not (t2 is None)) and
            al_truthy(xa_air_type_eq_p(d0ty, t1)) and
            al_truthy(xa_air_type_eq_p(d0ty, t2))):
            return e2
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, "l.select arm types must match dst type")
    elif (al_equal(opstr, "l.fadd") or
        al_equal(opstr, "l.fsub") or
        al_equal(opstr, "l.fmul") or
        al_equal(opstr, "l.fdiv") or
        al_equal(opstr, "l.fsqrt") or
        al_equal(opstr, "l.fma")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_float_type_p(d0ty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 float dst"))
        )
        return xa_air_v_check_all_args_type(args, d0ty, valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "l.cvt.i64.f64"):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "i64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.i64.f64 must produce i64")
        )
        return xa_air_v_check_all_args_type(args, "f64", valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "l.cvt.f64.i64"):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "f64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.f64.i64 must produce f64")
        )
        return xa_air_v_check_all_args_type(args, "i64", valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "l.cvt.f32.f64"):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "f32")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.f32.f64 must produce f32")
        )
        return xa_air_v_check_all_args_type(args, "f64", valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "l.cvt.f64.f32"):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "f64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cvt.f64.f32 must produce f64")
        )
        return xa_air_v_check_all_args_type(args, "f32", valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "l.cas"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        bty = (xa_air_v_op_type(nth(0, rem), valtbl) if pairp(rem) else None)
        oty = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        oldty = (xa_air_v_op_type(nth(2, rem), valtbl) if (pairp(rem) and pairp(tail(tail(rem)))) else None)
        newty = (
            xa_air_v_op_type(nth(3, rem), valtbl)
            if (pairp(rem) and pairp(tail(tail(tail(rem)))))
            else None
        )
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) or al_num_eq(ndsts, 2))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.cas must have 1 or 2 dsts")
        )
        e2 = (
            e1
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.cas base must be val or ptr")
        )
        e3 = (
            e2
            if ((not (oty is None)) and al_truthy(xa_air_v_type_is_p(oty, "i64")))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, "l.cas offset must be i64")
        )
        if ((not (mty is None)) and
            (not (oldty is None)) and
            (not (newty is None)) and
            al_truthy(xa_air_type_eq_p(oldty, mty)) and
            al_truthy(xa_air_type_eq_p(newty, mty))):
            return e3
        else:
            return xa_air_v_push_err(e3, fn_name, blk_name, src, "l.cas old/new types must match imm-type")
    elif (al_equal(opstr, "l.xchg") or al_equal(opstr, "l.xadd")):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        bty = (xa_air_v_op_type(nth(0, rem), valtbl) if pairp(rem) else None)
        oty = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        vty = (xa_air_v_op_type(nth(2, rem), valtbl) if (pairp(rem) and pairp(tail(tail(rem)))) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and ((mty is None) or al_truthy(xa_air_type_eq_p(d0ty, mty))))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " dst must match imm-type"))
        )
        e2 = (
            e1
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " base must be val or ptr"))
        )
        e3 = (
            e2
            if ((not (oty is None)) and al_truthy(xa_air_v_type_is_p(oty, "i64")))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, (opstr + " offset must be i64"))
        )
        if ((not (vty is None)) and ((mty is None) or al_truthy(xa_air_type_eq_p(vty, mty)))):
            return e3
        else:
            return xa_air_v_push_err(e3, fn_name, blk_name, src, (opstr + " value must match imm-type"))
    elif al_equal(opstr, "h.refine"):
        a0 = (nth(0, args) if pairp(args) else None)
        a1 = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
        a0ty = xa_air_v_op_type(a0, valtbl)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and (not (a0ty is None)) and al_truthy(xa_air_type_eq_p(d0ty, a0ty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "h.refine dst type must match input type")
        )
        if (al_eq(xa_air_v_op_tag(a1), sym("imm-fact")) and
            al_truthy(xa_air_fact_dyn_p(xa_air_v_op_arg1(a1)))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "h.refine fact must be dynamically checkable (unique/young/immutable/noescape forbidden)")
    elif al_equal(opstr, "h.f64.unbox"):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "f64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "h.f64.unbox must produce f64")
        )
        return xa_air_v_check_all_args_type(args, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "h.f64.box"):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "h.f64.box must produce val")
        )
        return xa_air_v_check_all_args_type(args, "f64", valtbl, fn_name, blk_name, src, opstr, e1)
    elif (al_equal(opstr, "h.is") or
        al_equal(opstr, "h.null?") or
        al_equal(opstr, "h.fx.eq") or
        al_equal(opstr, "h.fx.lt") or
        al_equal(opstr, "h.fx.le") or
        al_equal(opstr, "h.fx.gt") or
        al_equal(opstr, "h.fx.ge") or
        al_equal(opstr, "h.num.eq") or
        al_equal(opstr, "h.lt") or
        al_equal(opstr, "h.le") or
        al_equal(opstr, "h.gt") or
        al_equal(opstr, "h.ge") or
        al_equal(opstr, "h.eq") or
        al_equal(opstr, "h.ne") or
        al_equal(opstr, "h.equal")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "b1")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce b1"))
        )
        vargs = (
            tail(args)
            if (al_equal(opstr, "h.is") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind")))
            else args
        )
        return xa_air_v_check_all_args_type(vargs, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "h.const"):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "h.const must produce 1 val dst")
        )
        a0 = (head(args) if pairp(args) else None)
        if ((priv_p is None) and al_eq(xa_air_v_op_tag(a0), sym("imm-data"))):
            dk = xa_sb_get_val(xa_air_v_op_arg1(a0), data_map)
            if (al_truthy(xa_air_v_data_kind_val_p(dk)) or al_equal(dk, "f64")):
                return e1
            else:
                return xa_air_v_push_err(e1, fn_name, blk_name, src, ("h.const cannot load non-val data kind " + str(dk)))
        else:
            return e1
    elif (al_equal(opstr, "h.check") or
        al_equal(opstr, "h.add") or
        al_equal(opstr, "h.sub") or
        al_equal(opstr, "h.mul") or
        al_equal(opstr, "h.div") or
        al_equal(opstr, "h.mod") or
        al_equal(opstr, "h.fx.add") or
        al_equal(opstr, "h.fx.sub") or
        al_equal(opstr, "h.fx.mul") or
        al_equal(opstr, "h.fx.div") or
        al_equal(opstr, "h.fx.mod") or
        al_equal(opstr, "h.fx.and") or
        al_equal(opstr, "h.fx.or") or
        al_equal(opstr, "h.fx.xor") or
        al_equal(opstr, "h.fx.shl") or
        al_equal(opstr, "h.fx.shr") or
        al_equal(opstr, "h.cons") or
        al_equal(opstr, "h.car") or
        al_equal(opstr, "h.cdr") or
        al_equal(opstr, "h.vec.new") or
        al_equal(opstr, "h.vec.len") or
        al_equal(opstr, "h.str.len") or
        al_equal(opstr, "h.str.cat") or
        al_equal(opstr, "h.map.get") or
        al_equal(opstr, "h.map.put") or
        al_equal(opstr, "h.map.put.reuse") or
        al_equal(opstr, "h.rev.reuse")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 val dst"))
        )
        vargs = (
            tail(args)
            if (al_equal(opstr, "h.check") and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-kind")))
            else args
        )
        return xa_air_v_check_all_args_type(vargs, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    elif (al_equal(opstr, "h.vec.ref") or
        al_equal(opstr, "h.vec.set") or
        al_equal(opstr, "h.vec.set.reuse") or
        al_equal(opstr, "h.str.byte")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 val dst"))
        )
        a0ty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        a1ty = (xa_air_v_op_type(nth(1, args), valtbl) if (pairp(args) and pairp(tail(args))) else None)
        e2 = (
            e1
            if ((not (a0ty is None)) and al_truthy(xa_air_v_type_is_p(a0ty, "val")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " arg0 must be val"))
        )
        e3 = (
            e2
            if ((not (a1ty is None)) and
                (al_truthy(xa_air_v_type_is_p(a1ty, "val")) or al_truthy(xa_air_v_type_is_p(a1ty, "i64"))))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, (opstr + " index must be val or i64"))
        )
        if (al_equal(opstr, "h.vec.set") or al_equal(opstr, "h.vec.set.reuse")):
            a2ty = (xa_air_v_op_type(nth(2, args), valtbl) if (pairp(args) and pairp(tail(tail(args)))) else None)
            if ((not (a2ty is None)) and al_truthy(xa_air_v_type_is_p(a2ty, "val"))):
                return e3
            else:
                return xa_air_v_push_err(e3, fn_name, blk_name, src, (opstr + " elem must be val"))
        else:
            return e3
    elif al_equal(opstr, "h.arena.exit"):
        e1 = (
            errs
            if al_num_eq(ndsts, xa_list_len(args))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "h.arena.exit dst count must equal arg count")
        )
        return xa_air_v_check_all_args_type(args, "val", valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "v.load"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        bty = (xa_air_v_op_type(nth(0, rem), valtbl) if pairp(rem) else None)
        oty = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_vec_type_p(d0ty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "v.load must produce vec dst")
        )
        e2 = (
            e1
            if ((mty is None) or (d0ty is None) or al_truthy(xa_air_type_eq_p(d0ty, mty)))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "v.load dst mismatches imm-type")
        )
        e3 = (
            e2
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, "v.load base must be val or ptr")
        )
        if ((not (oty is None)) and al_truthy(xa_air_v_type_is_p(oty, "i64"))):
            return e3
        else:
            return xa_air_v_push_err(e3, fn_name, blk_name, src, "v.load offset must be i64")
    elif al_equal(opstr, "v.store"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        bty = (xa_air_v_op_type(nth(0, rem), valtbl) if pairp(rem) else None)
        oty = (xa_air_v_op_type(nth(1, rem), valtbl) if (pairp(rem) and pairp(tail(rem))) else None)
        vty = (xa_air_v_op_type(nth(2, rem), valtbl) if (pairp(rem) and pairp(tail(tail(rem)))) else None)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "v.store cannot have dsts")
        )
        e2 = (
            e1
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "val")) or al_truthy(xa_air_v_type_is_p(bty, "ptr"))))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "v.store base must be val or ptr")
        )
        e3 = (
            e2
            if ((not (oty is None)) and al_truthy(xa_air_v_type_is_p(oty, "i64")))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, "v.store offset must be i64")
        )
        if (al_truthy(xa_air_v_vec_type_p(vty)) and
            ((mty is None) or al_truthy(xa_air_type_eq_p(vty, mty)))):
            return e3
        else:
            return xa_air_v_push_err(e3, fn_name, blk_name, src, "v.store value must be vec matching imm-type")
    elif (al_equal(opstr, "v.add") or
        al_equal(opstr, "v.mul") or
        al_equal(opstr, "v.fma") or
        al_equal(opstr, "v.cmpeq") or
        al_equal(opstr, "v.or")):
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_vec_type_p(d0ty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce vec dst"))
        )
        return xa_air_v_check_all_args_type(args, d0ty, valtbl, fn_name, blk_name, src, opstr, e1)
    elif al_equal(opstr, "v.broadcast"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        src_op = ((nth(1, args) if pairp(tail(args)) else None) if al_truthy(has_ty) else head(args))
        sty = xa_air_v_op_type(src_op, valtbl)
        ety = (nth(1, d0ty) if al_truthy(xa_air_v_vec_type_p(d0ty)) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_vec_type_p(d0ty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "v.broadcast must produce vec dst")
        )
        if ((not (ety is None)) and
            (not (sty is None)) and
            (al_truthy(xa_air_type_eq_p(sty, ety)) or
                (al_truthy(xa_air_v_type_is_p(sty, "i64")) and
                    (al_equal(ety, "i8") or al_equal(ety, "i16") or al_equal(ety, "i32"))) or
                (al_equal(ety, "f32") and al_eq(xa_air_v_op_tag(src_op), sym("imm-f"))))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "v.broadcast arg must match vec element type")
    elif al_equal(opstr, "v.widen"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        src_op = (head(rem) if pairp(rem) else None)
        sty = xa_air_v_op_type(src_op, valtbl)
        pair_ok = (
            (
                (
                    (
                        (al_equal(nth(1, sty), "f32") and al_equal(nth(1, d0ty), "f64")) or
                        (al_equal(nth(1, sty), "i32") and al_equal(nth(1, d0ty), "i64"))
                    ) and
                    al_bool((nth(2, sty) >= nth(2, d0ty)))
                )
                if al_truthy(xa_air_v_vec_type_p(d0ty))
                else None
            )
            if al_truthy(xa_air_v_vec_type_p(sty))
            else None
        )
        e0 = (
            errs
            if (pairp(rem) and (tail(rem) is None))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "v.widen expects exactly 1 vector operand")
        )
        e1 = (
            e0
            if al_num_eq(ndsts, 1)
            else xa_air_v_push_err(e0, fn_name, blk_name, src, "v.widen must produce one vec dst")
        )
        e2 = (
            e1
            if ((mty is None) or (d0ty is None) or al_truthy(xa_air_type_eq_p(d0ty, mty)))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "v.widen dst mismatches imm-type")
        )
        if al_truthy(pair_ok):
            return e2
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, "v.widen needs (vec f32 M)->(vec f64 N) or (vec i32 M)->(vec i64 N), M >= N")
    elif al_equal(opstr, "v.extract"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        src_op = (head(rem) if pairp(rem) else None)
        k_op = (nth(1, rem) if (pairp(rem) and pairp(tail(rem))) else None)
        sty = xa_air_v_op_type(src_op, valtbl)
        k = (
            xa_air_v_op_arg1(k_op)
            if ((not (k_op is None)) and al_eq(xa_air_v_op_tag(k_op), sym("imm-i")))
            else -1
        )
        e0 = (
            errs
            if (al_truthy(has_ty) and
                al_num_eq(ndsts, 1) and
                (not (d0ty is None)) and
                al_truthy(xa_air_type_eq_p(d0ty, mty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "v.extract needs one dst of its imm-type")
        )
        e1 = (
            e0
            if (pairp(rem) and pairp(tail(rem)) and (tail(tail(rem)) is None) and (k >= 0))
            else xa_air_v_push_err(e0, fn_name, blk_name, src, "v.extract expects a vector and an immediate index")
        )
        if (not al_truthy(xa_air_v_vec_type_p(sty))):
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "v.extract arg must be vec")
        elif al_truthy(xa_air_v_vec_type_p(d0ty)):
            if (al_equal(nth(1, d0ty), nth(1, sty)) and
                (al_wrap((nth(2, d0ty) * al_wrap((k + 1)))) <= nth(2, sty)) and
                al_truthy(xa_air_v_extract_part_bytes_ok_p(d0ty))):
                return e1
            else:
                return xa_air_v_push_err(e1, fn_name, blk_name, src, "v.extract sub-vector out of range, element mismatch, or not 4, 8 or 16 bytes")
        elif ((not (d0ty is None)) and al_truthy(xa_air_type_eq_p(d0ty, nth(1, sty))) and (k < nth(2, sty))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "v.extract lane out of range or element mismatch")
    elif al_equal(opstr, "v.zeroupper"):
        if (al_num_eq(ndsts, 0) and (args is None)):
            return errs
        else:
            return xa_air_v_push_err(errs, fn_name, blk_name, src, "v.zeroupper takes no operands and no dsts")
    elif al_equal(opstr, "v.movemask"):
        has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
        rem = (tail(args) if al_truthy(has_ty) else args)
        src_op = (head(rem) if pairp(rem) else None)
        sty = xa_air_v_op_type(src_op, valtbl)
        e0 = (
            errs
            if (pairp(rem) and (tail(rem) is None))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "v.movemask expects exactly 1 vector operand")
        )
        e1 = (
            e0
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "i64")))
            else xa_air_v_push_err(e0, fn_name, blk_name, src, "v.movemask must produce i64 dst")
        )
        e2 = (
            e1
            if ((mty is None) or (sty is None) or al_truthy(xa_air_type_eq_p(sty, mty)))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "v.movemask arg mismatches imm-type")
        )
        if al_truthy(xa_air_v_vec_type_p(sty)):
            return e2
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, "v.movemask arg must be vec")
    elif al_equal(opstr, "v.reduce"):
        has_rop = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
        rop = (string_downcase(xa_air_v_op_arg1(head(args))) if al_truthy(has_rop) else "add")
        rem0 = (tail(args) if al_truthy(has_rop) else args)
        has_ty = (pairp(rem0) and al_eq(xa_air_v_op_tag(head(rem0)), sym("imm-type")))
        mty = (xa_air_v_op_arg1(head(rem0)) if al_truthy(has_ty) else None)
        rem = (tail(rem0) if al_truthy(has_ty) else rem0)
        src_op = (head(rem) if pairp(rem) else None)
        sty = xa_air_v_op_type(src_op, valtbl)
        e0 = (
            errs
            if (pairp(rem) and (tail(rem) is None))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "v.reduce expects exactly 1 vector operand")
        )
        e1 = (
            e0
            if ((mty is None) or (sty is None) or al_truthy(xa_air_type_eq_p(sty, mty)))
            else xa_air_v_push_err(e0, fn_name, blk_name, src, "v.reduce arg mismatches imm-type")
        )
        ety = (nth(1, sty) if al_truthy(xa_air_v_vec_type_p(sty)) else None)
        rop_ok = (True if (al_equal(rop, "add") or al_equal(rop, "mul") or al_equal(rop, "min") or al_equal(rop, "max")) else (al_bool((not al_truthy(xa_air_v_float_type_p(ety)))) if (al_equal(rop, "and") or al_equal(rop, "or") or al_equal(rop, "xor")) else None))
        e2 = (
            e1
            if ((ety is None) or al_truthy(rop_ok))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4("v.reduce invalid reduction op ", rop, " for element type ", str(ety)))
        )
        if (al_num_eq(ndsts, 1) and
            al_truthy(xa_air_v_vec_type_p(sty)) and
            al_truthy(xa_air_type_eq_p(d0ty, ety))):
            return e2
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, "v.reduce dst must match vec element type")
    elif al_equal(opstr, "l.clo.self"):
        if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val"))):
            return errs
        else:
            return xa_air_v_push_err(errs, fn_name, blk_name, src, "l.clo.self must produce 1 val dst")
    elif al_equal(opstr, "l.ptr.to.i64"):
        pty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "i64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.ptr.to.i64 must produce 1 i64 dst")
        )
        if ((not (pty is None)) and al_truthy(xa_air_v_type_is_p(pty, "ptr"))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.ptr.to.i64 arg0 must have type ptr")
    elif al_equal(opstr, "l.i64.to.ptr"):
        ity = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "ptr")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.i64.to.ptr must produce 1 ptr dst")
        )
        if ((not (ity is None)) and al_truthy(xa_air_v_type_is_p(ity, "i64"))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.i64.to.ptr arg0 must have type i64")
    elif al_equal(opstr, "l.ptr.add"):
        pty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        ity = (xa_air_v_op_type(nth(1, args), valtbl) if (pairp(args) and pairp(tail(args))) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "ptr")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.ptr.add must produce 1 ptr dst")
        )
        e2 = (
            e1
            if ((not (pty is None)) and al_truthy(xa_air_v_type_is_p(pty, "ptr")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.ptr.add arg0 must have type ptr")
        )
        if ((not (ity is None)) and al_truthy(xa_air_v_type_is_p(ity, "i64"))):
            return e2
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, "l.ptr.add arg1 must have type i64")
    elif al_equal(opstr, "l.val.from.i64"):
        wty = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "val")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.val.from.i64 must produce 1 val dst")
        )
        if ((not (wty is None)) and al_truthy(xa_air_v_type_is_p(wty, "i64"))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.val.from.i64 arg0 must have type i64")
    elif (al_equal(opstr, "l.hp.get") or al_equal(opstr, "l.hl.get") or al_equal(opstr, "l.fp.get")):
        if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "i64"))):
            return errs
        else:
            return xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " must produce 1 i64 dst"))
    elif (al_equal(opstr, "l.hp.set") or al_equal(opstr, "l.hl.set")):
        ity = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " cannot have dsts"))
        )
        if ((not (ity is None)) and al_truthy(xa_air_v_type_is_p(ity, "i64"))):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " arg0 must have type i64"))
    elif al_equal(opstr, "l.sym.addr"):
        a0 = (nth(0, args) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "i64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.sym.addr must produce 1 i64 dst")
        )
        if al_eq(xa_air_v_op_tag(a0), sym("imm-sym")):
            return e1
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.sym.addr arg0 must be (sym LABEL)")
    elif al_equal(opstr, "l.alloca"):
        a0 = (nth(0, args) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "ptr")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.alloca must produce 1 ptr dst")
        )
        if al_eq(xa_air_v_op_tag(a0), sym("imm-i")):
            n = xa_air_v_op_arg1(a0)
            if (numberp(n) and (not f64p(n)) and (n >= 1) and (n <= 65536)):
                return e1
            else:
                return xa_air_v_push_err(e1, fn_name, blk_name, src, ("l.alloca size must be in 1..65536, got " + str(n)))
        else:
            return xa_air_v_push_err(e1, fn_name, blk_name, src, "l.alloca arg0 must be (i N) in 1..65536")
    elif al_equal(opstr, "l.icache.flush"):
        t0 = (xa_air_v_op_type(nth(0, args), valtbl) if pairp(args) else None)
        t1 = (xa_air_v_op_type(nth(1, args), valtbl) if (pairp(args) and pairp(tail(args))) else None)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.icache.flush cannot have dsts")
        )
        e2 = (
            e1
            if ((not (t0 is None)) and al_truthy(xa_air_v_type_is_p(t0, "i64")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.icache.flush arg0 must have type i64")
        )
        if ((not (t1 is None)) and al_truthy(xa_air_v_type_is_p(t1, "i64"))):
            return e2
        else:
            return xa_air_v_push_err(e2, fn_name, blk_name, src, "l.icache.flush arg1 must have type i64")
    elif al_equal(opstr, "l.sys"):
        a0 = (nth(0, args) if pairp(args) else None)
        e1 = (
            errs
            if (al_num_eq(ndsts, 1) and al_truthy(xa_air_v_type_is_p(d0ty, "i64")))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.sys must produce 1 i64 dst")
        )
        e2 = (xa_air_v_push_err(e1, fn_name, blk_name, src, "l.sys arg0 must be syscall symbol") if (not al_eq(xa_air_v_op_tag(a0), sym("imm-sym"))) else (xa_air_v_push_err(e1, fn_name, blk_name, src, ("Unknown syscall name in l.sys: " + str(xa_air_v_op_arg1(a0)))) if (not al_truthy(xa_air_v_known_sys_p(str(xa_air_v_op_arg1(a0))))) else e1))
        if pairp(args):
            return xa_air_v_check_all_args_i64_or_ptr(tail(args), valtbl, fn_name, blk_name, src, opstr, e2)
        else:
            return e2
    elif al_equal(opstr, "l.memcpy"):
        dst_op = (nth(0, args) if pairp(args) else None)
        src_op = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
        dty = xa_air_v_op_type(dst_op, valtbl)
        sty = xa_air_v_op_type(src_op, valtbl)
        nty = (xa_air_v_op_type(nth(2, args), valtbl) if (pairp(args) and pairp(tail(tail(args)))) else None)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.memcpy cannot have dsts")
        )
        e2 = (
            e1
            if ((not (dty is None)) and al_truthy(xa_air_v_type_is_p(dty, "ptr")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.memcpy dst must be ptr")
        )
        e2b = (
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.memcpy dst cannot be immutable or constant")
            if al_truthy(xa_air_v_op_immutable_p(dst_op, valtbl, blocks))
            else e2
        )
        e3 = (
            e2b
            if ((not (sty is None)) and al_truthy(xa_air_v_type_is_p(sty, "ptr")))
            else xa_air_v_push_err(e2b, fn_name, blk_name, src, "l.memcpy src must be ptr")
        )
        if ((not (nty is None)) and al_truthy(xa_air_v_type_is_p(nty, "i64"))):
            return e3
        else:
            return xa_air_v_push_err(e3, fn_name, blk_name, src, "l.memcpy size must be i64")
    elif al_equal(opstr, "l.memset"):
        dst_op = (nth(0, args) if pairp(args) else None)
        dty = xa_air_v_op_type(dst_op, valtbl)
        bty = (xa_air_v_op_type(nth(1, args), valtbl) if (pairp(args) and pairp(tail(args))) else None)
        nty = (xa_air_v_op_type(nth(2, args), valtbl) if (pairp(args) and pairp(tail(tail(args)))) else None)
        e1 = (
            errs
            if al_num_eq(ndsts, 0)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, "l.memset cannot have dsts")
        )
        e2 = (
            e1
            if ((not (dty is None)) and al_truthy(xa_air_v_type_is_p(dty, "ptr")))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, "l.memset dst must be ptr")
        )
        e2b = (
            xa_air_v_push_err(e2, fn_name, blk_name, src, "l.memset dst cannot be immutable or constant")
            if al_truthy(xa_air_v_op_immutable_p(dst_op, valtbl, blocks))
            else e2
        )
        e3 = (
            e2b
            if ((not (bty is None)) and
                (al_truthy(xa_air_v_type_is_p(bty, "i64")) or al_truthy(xa_air_v_type_is_p(bty, "i8"))))
            else xa_air_v_push_err(e2b, fn_name, blk_name, src, "l.memset byte must be i64 or i8")
        )
        if ((not (nty is None)) and al_truthy(xa_air_v_type_is_p(nty, "i64"))):
            return e3
        else:
            return xa_air_v_push_err(e3, fn_name, blk_name, src, "l.memset size must be i64")
    elif al_truthy(xa_air_v_any_call_op_p(opstr)):
        if (al_equal(opstr, "call.ext") or al_equal(opstr, "call.ext.raw")):
            return xa_air_v_check_inst_types_call_ext_hook(opstr, args, dsts, valtbl, fn_name, blk_name, src, errs)
        else:
            mvc = xa_air_v_count_mv_dsts(dsts, 0, 0)
            e0 = xa_air_v_check_mv_counts(head(mvc), tail(mvc), (opstr + " result"), fn_name, blk_name, src, errs)
            xargs = ((
                tail(tail(args))
                if (al_equal(xa_air_v_callee_name(args), "rt_b_funcall") and pairp(args) and pairp(tail(args)))
                else None
            ) if al_equal(opstr, "call.rt") else (tail(args) if pairp(args) else None))
            exqw = (0 if (xargs is None) else xa_air_v_extra_qwords_ops(xargs, valtbl, 0, 0, 0))
            e1 = xa_air_v_check_extra_args(exqw, opstr, fn_name, blk_name, src, e0)
            if (al_equal(opstr, "call") or al_equal(opstr, "call.u")):
                cname = xa_air_v_callee_name(args)
                callee = (None if (cname is None) else xa_sb_get_val(cname, fn_map))
                if (callee is None):
                    return e1
                else:
                    e2 = xa_air_v_check_call_sig_args(tail(args), xa_air_fn_params(callee), 0, cname, valtbl, fn_name, blk_name, src, opstr, e1)
                    return xa_air_v_check_call_sig_rets(dsts, xa_air_fn_rets(callee), 0, cname, fn_name, blk_name, src, opstr, e2)
            else:
                return e1
    else:
        return errs

# Validate that every argument of call.ext/call.ext.raw is a raw machine scalar (never val), and variadic tail args are promoted (i64/ptr/f64).
def xa_air_v_check_ext_args(cargs, idx, nfixed, valtbl, fn_name, blk_name, src, opstr, errs):
    if (cargs is None):
        return errs
    else:
        a = head(cargs)
        aty = xa_air_v_op_type(a, valtbl)
        raw_ok = (
            al_or(
                xa_air_v_type_is_p(aty, "i64"),
                lambda: al_or(
                    xa_air_v_type_is_p(aty, "ptr"),
                    lambda: al_or(xa_air_v_type_is_p(aty, "f64"), lambda: xa_air_v_type_is_p(aty, "f32"))
                )
            )
            if (not (aty is None))
            else None
        )
        e1 = (
            errs
            if al_truthy(raw_ok)
            else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " arg must be raw i64/ptr/f64/f32 (never val)"))
        )
        e2 = (
            xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " variadic arg must be promoted (i64/ptr/f64, not f32)"))
            if ((nfixed > 0) and
                (idx >= nfixed) and
                (not (aty is None)) and
                al_truthy(xa_air_v_type_is_p(aty, "f32")))
            else e1
        )
        return xa_air_v_check_ext_args(tail(cargs), al_wrap((idx + 1)), nfixed, valtbl, fn_name, blk_name, src, opstr, e2)

# Validate call.ext / call.ext.raw metadata (sym name, non-negative i nfixed), raw args, and optional single raw return.
def xa_air_v_check_ext_call(args, dsts, valtbl, fn_name, blk_name, src, opstr, errs):
    a0 = (head(args) if pairp(args) else None)
    a1 = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
    e0 = (
        errs
        if ((not (a0 is None)) and al_eq(xa_air_v_op_tag(a0), sym("imm-sym")))
        else xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " arg0 must be (sym C_NAME)"))
    )
    nf_ok = (
        al_bool((not (a1 is None))) and
        (
            al_eq(xa_air_v_op_tag(a1), sym("imm-i")) and
            (numberp(xa_air_v_op_arg1(a1)) and al_bool((xa_air_v_op_arg1(a1) >= 0)))
        )
    )
    nfixed = (xa_air_v_op_arg1(a1) if al_truthy(nf_ok) else 0)
    e1 = (
        e0
        if al_truthy(nf_ok)
        else xa_air_v_push_err(e0, fn_name, blk_name, src, (opstr + " arg1 must be non-negative (i nfixed)"))
    )
    e2 = (xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " supports at most 1 return value")) if (pairp(dsts) and pairp(tail(dsts))) else ((
        lambda rty:
            (
                e1
                if (al_truthy(xa_air_v_type_is_p(rty, "i64")) or
                    al_truthy(xa_air_v_type_is_p(rty, "ptr")) or
                    al_truthy(xa_air_v_type_is_p(rty, "f64")) or
                    al_truthy(xa_air_v_type_is_p(rty, "f32")))
                else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " return must be raw i64/ptr/f64/f32 (never val)"))
            )
    )(xa_air_v_dst_type(head(dsts))) if pairp(dsts) else e1))
    cargs = (tail(tail(args)) if (pairp(args) and pairp(tail(args))) else None)
    return xa_air_v_check_ext_args(cargs, 0, nfixed, valtbl, fn_name, blk_name, src, opstr, e2)

# Verifies instruction operand/result types across arithmetic, memory, control, and call operations.
def xa_air_v_check_inst_types_call_ext_hook(opstr, args, dsts, valtbl, fn_name, blk_name, src, errs):
    if (al_equal(opstr, "call.ext") or al_equal(opstr, "call.ext.raw")):
        return xa_air_v_check_ext_call(args, dsts, valtbl, fn_name, blk_name, src, opstr, errs)
    else:
        return errs

# Verifies ret operand count and types against the function's return signature (honoring var-results).
def xa_air_v_check_ret_types(targs, rets, var_results, idx, fn_name, blk_name, src, valtbl, errs):
    if ((targs is None) and (al_truthy(var_results) or (rets is None))):
        return errs
    elif ((targs is None) or (rets is None)):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, "Return operand count does not match function signature")
    else:
        aty = xa_air_v_op_type(head(targs), valtbl)
        rty = head(rets)
        e1 = (
            (
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Invalid ret operand #", str(idx), " for expected type ", format_sexp(rty)))
                if ((aty is None) and (not al_eq(xa_air_v_op_tag(head(targs)), sym("var"))))
                else errs
            )
            if ((aty is None) or
                (rty is None) or
                (not al_truthy(xa_air_type_valid_p(rty))) or
                al_truthy(xa_air_type_eq_p(aty, rty)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                "Return type mismatch at #",
                str(idx),
                ": expected ",
                xa_cat3(format_sexp(rty), ", got ", format_sexp(aty))
            ))
        )
        return xa_air_v_check_ret_types(tail(targs), tail(rets), var_results, al_wrap((idx + 1)), fn_name, blk_name, src, valtbl, e1)

# Verifies that a trap terminator supplies a recognized AIR runtime trap kind.
def xa_air_v_check_trap_term(targs, fn_name, blk_name, src, errs):
    if (targs is None):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, "trap terminator missing kind operand")
    else:
        a0 = head(targs)
        tag = xa_air_v_op_tag(a0)
        k = (xa_air_v_op_arg1(a0) if (al_eq(tag, sym("imm-kind")) or al_eq(tag, sym("imm-sym")) or al_eq(tag, sym("imm-str"))) else (str(a0) if (stringp(a0) or symbolp(a0)) else None))
        if ((k is None) or (xa_air_trap_valid_p(k) is None)):
            return xa_air_v_push_err(errs, fn_name, blk_name, src, ("Invalid trap kind " + format_sexp(a0)))
        else:
            return errs

# Verifies that a switch terminator has unique arm keys and ends with a default blk-ref.
def xa_air_v_check_switch_arms(rest, seen_keys, fn_name, blk_name, src, errs):
    if (rest is None):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, "switch missing default blk-ref")
    elif (tail(rest) is None):
        if al_eq(xa_air_v_op_tag(head(rest)), sym("blk-ref")):
            return errs
        else:
            return xa_air_v_push_err(errs, fn_name, blk_name, src, "switch final arg must be default blk-ref")
    else:
        a = head(rest)
        if (not al_eq(xa_air_v_op_tag(a), sym("sw-arm"))):
            return xa_air_v_push_err(errs, fn_name, blk_name, src, "switch arm must be sw-arm")
        else:
            k = xa_air_v_op_arg1(a)
            if al_truthy(xa_sb_has_p(k, seen_keys)):
                return xa_air_v_check_switch_arms(tail(rest), seen_keys, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Duplicate switch arm key " + format_sexp(k))))
            else:
                return xa_air_v_check_switch_arms(tail(rest), xa_sb_put(k, True, seen_keys), fn_name, blk_name, src, errs)

# Computes a feature bitmask (ptr, young, unique) over a parameter list to gate optional verifier passes.
def xa_air_v_params_feat_mask(params, valtbl, mask):
    if (params is None):
        return mask
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        ty = xa_air_v_param_type(p)
        facts = xa_air_v_param_facts(p)
        vty = xa_air_v_val_type(nm, valtbl)
        vfacts = xa_air_v_val_facts(nm, valtbl)
        b2 = (
            2
            if (al_truthy(xa_air_v_type_is_p(ty, "ptr")) or al_truthy(xa_air_v_type_is_p(vty, "ptr")))
            else 0
        )
        b4 = (
            4
            if (al_truthy(xa_air_v_has_fact_p(facts, "young")) or
                al_truthy(xa_air_v_has_fact_p(vfacts, "young")))
            else 0
        )
        b16 = (
            16
            if (al_truthy(xa_air_v_has_fact_p(facts, "unique")) or
                al_truthy(xa_air_v_has_fact_p(vfacts, "unique")))
            else 0
        )
        return xa_air_v_params_feat_mask(tail(params), valtbl, (mask | ((b2 | b4) | b16)))

# Validates block parameters for SSA uniqueness, valid types/facts, valtbl consistency, and entry unique bans.
def xa_air_v_reg_check_blk_params(params, b, valtbl, seen_defs, fmask, fn_name, blk_name, errs):
    if (params is None):
        return [seen_defs, errs, fmask]
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        ty = xa_air_v_param_type(p)
        facts = xa_air_v_param_facts(p)
        e0 = (
            errs
            if (not al_truthy(xa_sb_has_p(nm, seen_defs)))
            else xa_air_v_push_err(errs, fn_name, blk_name, None, ("Duplicate SSA definition of " + str(nm)))
        )
        ns = (
            xa_sb_put(nm, [ty, b, -1], seen_defs)
            if (not al_truthy(xa_sb_has_p(nm, seen_defs)))
            else seen_defs
        )
        e1 = (
            e0
            if al_truthy(xa_air_type_valid_p(ty))
            else xa_air_v_push_err(e0, fn_name, blk_name, None, xa_cat4("Invalid block param type on ", str(nm), ": ", format_sexp(ty)))
        )
        e2 = xa_air_v_check_facts_list(facts, fn_name, blk_name, None, ("block param " + str(nm)), e1)
        ve = xa_air_v_val_entry(nm, valtbl)
        e2u = (
            xa_air_v_push_err(e2, fn_name, blk_name, None, ("Entry block param " + (str(nm) + " cannot carry imported unique fact")))
            if (al_num_eq(b, 0) and
                (al_truthy(xa_air_v_has_fact_p(facts, "unique")) or
                    ((not (ve is None)) and al_truthy(xa_air_v_has_fact_p(nth(2, ve), "unique")))))
            else e2
        )
        e3 = (xa_air_v_push_err(e2u, fn_name, blk_name, None, ("Block param missing from valtbl: " + str(nm))) if (ve is None) else (e2u if (((not al_truthy(xa_air_type_valid_p(ty))) or
                (not al_truthy(xa_air_type_valid_p(nth(1, ve)))) or
                al_truthy(xa_air_type_eq_p(ty, nth(1, ve)))) and
            al_num_eq(nth(3, ve), b) and
            ((nth(4, ve) < 0) or al_equal(str(nth(5, ve)), "param"))) else xa_air_v_push_err(e2u, fn_name, blk_name, None, ("valtbl metadata mismatch for block param " + str(nm)))))
        b2 = (
            2
            if (al_truthy(xa_air_v_type_is_p(ty, "ptr")) or
                ((not (ve is None)) and al_truthy(xa_air_v_type_is_p(nth(1, ve), "ptr"))))
            else 0
        )
        b4 = (
            4
            if (al_truthy(xa_air_v_has_fact_p(facts, "young")) or
                ((not (ve is None)) and al_truthy(xa_air_v_has_fact_p(nth(2, ve), "young"))))
            else 0
        )
        b16 = (
            16
            if (al_truthy(xa_air_v_has_fact_p(facts, "unique")) or
                ((not (ve is None)) and al_truthy(xa_air_v_has_fact_p(nth(2, ve), "unique"))))
            else 0
        )
        nmask = (fmask | ((b2 | b4) | b16))
        return xa_air_v_reg_check_blk_params(tail(params), b, valtbl, ns, nmask, fn_name, blk_name, e3)

# Validates instruction destinations for SSA uniqueness, valid types, valtbl consistency, and feature flags.
def xa_air_v_reg_check_dsts(dsts, b, i, valtbl, seen_defs, fmask, fn_name, blk_name, src, errs):
    if (dsts is None):
        return [seen_defs, errs, fmask]
    else:
        d = head(dsts)
        nm = xa_air_v_dst_name(d)
        ty = xa_air_v_dst_type(d)
        e0 = (
            errs
            if (not al_truthy(xa_sb_has_p(nm, seen_defs)))
            else xa_air_v_push_err(errs, fn_name, blk_name, src, ("Duplicate SSA definition of " + str(nm)))
        )
        ns = (
            xa_sb_put(nm, [ty, b, i], seen_defs)
            if (not al_truthy(xa_sb_has_p(nm, seen_defs)))
            else seen_defs
        )
        e1 = (
            e0
            if al_truthy(xa_air_type_valid_p(ty))
            else xa_air_v_push_err(e0, fn_name, blk_name, src, xa_cat4("Invalid dst type on ", str(nm), ": ", format_sexp(ty)))
        )
        ve = xa_air_v_val_entry(nm, valtbl)
        e2 = (xa_air_v_push_err(e1, fn_name, blk_name, src, ("Dst variable missing from valtbl: " + str(nm))) if (ve is None) else (e1 if (((not al_truthy(xa_air_type_valid_p(ty))) or
                (not al_truthy(xa_air_type_valid_p(nth(1, ve)))) or
                al_truthy(xa_air_type_eq_p(ty, nth(1, ve)))) and
            al_num_eq(nth(3, ve), b) and
            al_num_eq(nth(4, ve), i)) else xa_air_v_push_err(e1, fn_name, blk_name, src, ("valtbl metadata mismatch for dst " + str(nm)))))
        b2 = (
            2
            if (al_truthy(xa_air_v_type_is_p(ty, "ptr")) or
                ((not (ve is None)) and al_truthy(xa_air_v_type_is_p(nth(1, ve), "ptr"))))
            else 0
        )
        b4 = (4 if ((not (ve is None)) and al_truthy(xa_air_v_has_fact_p(nth(2, ve), "young"))) else 0)
        b16 = (16 if ((not (ve is None)) and al_truthy(xa_air_v_has_fact_p(nth(2, ve), "unique"))) else 0)
        nmask = (fmask | ((b2 | b4) | b16))
        return xa_air_v_reg_check_dsts(tail(dsts), b, i, valtbl, ns, nmask, fn_name, blk_name, src, e2)

# Rejects unique facts attached to destinations of h.const, h.refine, or imm-data operations.
def xa_air_v_check_unique_const_dsts(dsts, valtbl, fn_name, blk_name, src, errs):
    if (dsts is None):
        return errs
    else:
        nm = xa_air_v_dst_name(head(dsts))
        facts = xa_air_v_val_facts(nm, valtbl)
        if al_truthy(xa_air_v_has_fact_p(facts, "unique")):
            return xa_air_v_check_unique_const_dsts(tail(dsts), valtbl, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Illegal unique fact on constant/refined value " + str(nm))))
        else:
            return xa_air_v_check_unique_const_dsts(tail(dsts), valtbl, fn_name, blk_name, src, errs)

# Rejects unique facts attached to destinations of non-allocating instructions.
def xa_air_v_check_unique_nonalloc_dsts(dsts, opstr, valtbl, fn_name, blk_name, src, errs):
    if (dsts is None):
        return errs
    else:
        nm = xa_air_v_dst_name(head(dsts))
        facts = xa_air_v_val_facts(nm, valtbl)
        if al_truthy(xa_air_v_has_fact_p(facts, "unique")):
            return xa_air_v_check_unique_nonalloc_dsts(tail(dsts), opstr, valtbl, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Illegal unique fact on non-allocating op ", opstr, " value ", str(nm))))
        else:
            return xa_air_v_check_unique_nonalloc_dsts(tail(dsts), opstr, valtbl, fn_name, blk_name, src, errs)

# Walks a block's instructions checking op validity, arity, prefix pinning, unique, TC, offsets, atomics, and typing.
def xa_air_v_check_insts_struct(insts, i, n, b, seen_non_refine, blocks, blkidx, valtbl, data_map, fn_map, seen_defs, fmask, fn_name, blk_name, priv_p, errs):
    if (i >= n):
        return [seen_defs, errs, fmask]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        facts = xa_air_inst_facts(inst)
        attrs = xa_air_inst_attrs(inst)
        src = xa_air_inst_src(inst)
        info = xa_air_op_info(op)
        nargs = xa_list_len(args)
        e1 = (
            xa_air_v_push_err(errs, fn_name, blk_name, src, ("Unknown instruction op " + opstr))
            if (info is None)
            else (
                lambda catstr:
                    (
                        lambda min_a:
                            (
                                lambda max_a:
                                    (
                                        lambda ea:
                                            (
                                                lambda eb:
                                                    eb
                                            )((
                                                    ea
                                                    if ((nargs >= min_a) and ((max_a is None) or (max_a < 0) or (nargs <= max_a)))
                                                    else xa_air_v_push_err(ea, fn_name, blk_name, src, xa_cat5(
                                                        "Arg count mismatch for ",
                                                        opstr,
                                                        ": got ",
                                                        str(nargs),
                                                        xa_cat5(", expected [", str(min_a), "..", str(max_a), "]")
                                                    ))
                                                ))
                                    )((
                                            errs
                                            if al_equal(catstr, "op")
                                            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Expected op category \"op\" for ", opstr, ", got ", catstr))
                                        ))
                            )(nth(3, info))
                    )(nth(2, info))
            )(str(nth(1, info)))
        )
        flags = xa_air_v_op_flags(info)
        is_refine = (al_equal(opstr, "h.refine") or al_bool((not al_num_eq((flags & 4), 0))))
        e2 = (
            xa_air_v_push_err(e1, fn_name, blk_name, src, ("Pinned op " + opstr + " must appear only in the leading prefix of block"))
            if (al_truthy(is_refine) and al_truthy(seen_non_refine))
            else e1
        )
        next_non_refine = (seen_non_refine if al_truthy(is_refine) else True)
        dres = xa_air_v_reg_check_dsts(dsts, b, i, valtbl, seen_defs, fmask, fn_name, blk_name, src, e2)
        ns = nth(0, dres)
        e3 = nth(1, dres)
        fmask1 = nth(2, dres)
        is_catch_ent = (al_bool((not al_num_eq((flags & 128), 0))) or al_equal(opstr, "h.catch.enter"))
        b32 = (32 if al_truthy(is_catch_ent) else 0)
        b64 = (64 if ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")) else 0)
        b1 = (
            1
            if ((not al_num_eq((flags & 96), 0)) or
                al_equal(opstr, "h.arena.enter") or
                al_equal(opstr, "h.arena.exit"))
            else 0
        )
        is_ptr_op = (
            al_equal(opstr, "l.alloc") or
            (al_equal(opstr, "l.alloc.fill") or (al_equal(opstr, "l.addr") or al_equal(opstr, "l.tag")))
        )
        b2 = (2 if al_truthy(is_ptr_op) else 0)
        b4 = (
            4
            if (al_truthy(is_ptr_op) or
                al_truthy(xa_air_v_wb_op_p(opstr)) or
                al_truthy(xa_air_v_has_fact_p(facts, "young")) or
                (al_equal(opstr, "h.refine") and al_truthy(xa_air_v_args_have_young_fact_p(args))))
            else 0
        )
        b8 = (8 if al_truthy(xa_air_v_consuming_op_p(opstr, flags, attrs)) else 0)
        unique_fact_p = xa_air_v_has_fact_p(facts, "unique")
        b16 = (16 if al_truthy(unique_fact_p) else 0)
        nmask = (fmask1 | ((b1 | b2) | ((b4 | b8) | (b16 | (b32 | b64)))))
        e4a = (
            e3
            if (facts is None)
            else xa_air_v_check_facts_list(facts, fn_name, blk_name, src, ("inst " + opstr), e3)
        )
        e4 = (
            e4a
            if (xa_air_v_get_attr(attrs, "ret-guard") is None)
            else xa_air_v_push_err(e4a, fn_name, blk_name, src, ("ret-guard attribute is only valid on tailcall terminators, not " + opstr))
        )
        e5 = xa_air_v_check_op_list(args, blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, is_catch_ent, e4)
        e6 = ((
            lambda ea:
                (
                    xa_air_v_push_err(ea, fn_name, blk_name, src, ("Illegal unique fact on " + opstr))
                    if al_truthy(unique_fact_p)
                    else ea
                )
        )(xa_air_v_check_unique_const_dsts(dsts, valtbl, fn_name, blk_name, src, e5)) if (al_equal(opstr, "h.const") or
            al_equal(opstr, "h.refine") or
            (al_truthy(xa_air_v_has_imm_data_arg_p(args)) and
                (al_equal(opstr, "l.addr") or al_equal(opstr, "l.tag") or al_equal(opstr, "l.copy")))) else ((
            lambda ea:
                (
                    xa_air_v_push_err(ea, fn_name, blk_name, src, ("Illegal unique fact on non-allocating op " + opstr))
                    if al_truthy(unique_fact_p)
                    else ea
                )
        )(xa_air_v_check_unique_nonalloc_dsts(dsts, opstr, valtbl, fn_name, blk_name, src, e5)) if (not al_truthy(xa_air_v_unique_alloc_inst_p(opstr, args, attrs))) else e5))
        __th_1 = (
            (
                e6
                if (al_num_eq(nargs, 1) and al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")))
                else xa_air_v_push_err(e6, fn_name, blk_name, src, "h.catch.enter requires exactly 1 (blk HANDLER) argument")
            )
            if al_truthy(is_catch_ent)
            else e6
        )
        __th_2 = xa_air_v_check_tc_op(opstr, args, dsts, valtbl, priv_p, fn_name, blk_name, src, __th_1)
        __th_3 = xa_air_v_check_ptr_mem(opstr, args, dsts, valtbl, priv_p, fn_name, blk_name, src, __th_2)
        __th_4 = xa_air_v_check_const_offset(opstr, args, valtbl, blocks, fn_name, blk_name, src, __th_3)
        __th_5 = xa_air_v_check_atomic(opstr, flags, args, attrs, valtbl, blocks, fn_name, blk_name, src, __th_4)
        __th_6 = xa_air_v_check_inst_typing(inst, valtbl, blocks, data_map, fn_map, priv_p, fn_name, blk_name, __th_5)
        return xa_air_v_check_insts_struct(insts, al_wrap((i + 1)), n, b, next_non_refine, blocks, blkidx, valtbl, data_map, fn_map, ns, nmask, fn_name, blk_name, priv_p, __th_6)

# Returns true when every element of a return/parameter type list is tagged `val`.
def xa_air_v_all_val_types_p(ts):
    if (ts is None):
        return True
    elif al_truthy(xa_air_v_type_is_p(head(ts), "val")):
        return xa_air_v_all_val_types_p(tail(ts))
    else:
        return None

# Validates a tailcall `(attr ret-guard <kind>)` descriptor against the supported runtime guard codes.
def xa_air_v_ret_guard_kind_valid_p(k):
    return (
        stringp(k) and
        (
            al_equal(k, "any") or
            (
                al_equal(k, "fix") or
                (
                    al_equal(k, "f64") or
                    (
                        al_equal(k, "string") or
                        (
                            al_equal(k, "symbol") or
                            (
                                al_equal(k, "pair") or
                                (
                                    al_equal(k, "list") or
                                    (
                                        al_equal(k, "vec") or
                                        (
                                            al_equal(k, "map") or
                                            (
                                                al_equal(k, "closure") or
                                                (
                                                    al_equal(k, "slice") or
                                                    (
                                                        al_equal(k, "strbuf") or
                                                        (
                                                            al_equal(k, "pid") or
                                                            (
                                                                al_equal(k, "i64-vec") or
                                                                (
                                                                    al_equal(k, "f64-vec") or
                                                                    (
                                                                        al_equal(k, "f32-vec") or
                                                                        (
                                                                            al_equal(k, "i32-vec") or
                                                                            (
                                                                                al_equal(k, "u8-vec") or
                                                                                (
                                                                                    al_equal(k, "number") or
                                                                                    (
                                                                                        al_equal(k, "bigint") or
                                                                                        (al_equal(k, "future") or (al_equal(k, "raw-f64-struct") or al_equal(k, "raw-i64-struct")))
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
                            )
                        )
                    )
                )
            )
        )
    )

# Verifies that a `tailcall.rt` target with `(attr ret-guard ...)` returns tagged `val` results.
def xa_air_v_rt_returns_val_p(cname, fn_map):
    callee = (None if (cname is None) else xa_sb_get_val(cname, fn_map))
    if (not (callee is None)):
        return xa_air_v_all_val_types_p(xa_air_fn_rets(callee))
    elif (not stringp(cname)):
        return None
    elif (al_equal(cname, "rt_call_clo") or al_equal(cname, "rt_call_clo_vec")):
        return True
    elif ((al_len(cname) >= 5) and al_equal(al_sub(cname, 0, 5), "rt_b_")):
        return True
    else:
        return None

# Verifies a block's terminator opcode, arity, operands, ret/catch-ret ABI limits, br/switch/trap, and tailcall sigs.
def xa_air_v_check_term_struct(term, blocks, blkidx, valtbl, data_map, fn_map, fn_rets, fn_name, blk_name, errs):
    if (term is None):
        return xa_air_v_push_err(errs, fn_name, blk_name, None, "Block is missing a terminator")
    else:
        op = xa_air_term_op(term)
        opstr = str(op)
        args = xa_air_term_args(term)
        src = xa_air_term_src(term)
        info = xa_air_op_info(op)
        nargs = xa_list_len(args)
        e1 = (
            xa_air_v_push_err(errs, fn_name, blk_name, src, ("Unknown terminator op " + opstr))
            if (info is None)
            else (
                lambda catstr:
                    (
                        lambda min_a:
                            (
                                lambda max_a:
                                    (
                                        lambda ea:
                                            (
                                                lambda eb:
                                                    eb
                                            )((
                                                    ea
                                                    if ((nargs >= min_a) and ((max_a is None) or (max_a < 0) or (nargs <= max_a)))
                                                    else xa_air_v_push_err(ea, fn_name, blk_name, src, xa_cat5(
                                                        "Terminator arg count mismatch for ",
                                                        opstr,
                                                        ": got ",
                                                        str(nargs),
                                                        xa_cat5(", expected [", str(min_a), "..", str(max_a), "]")
                                                    ))
                                                ))
                                    )((
                                            errs
                                            if al_equal(catstr, "term")
                                            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Expected term category \"term\" for ", opstr, ", got ", catstr))
                                        ))
                            )(nth(3, info))
                    )(nth(2, info))
            )(str(nth(1, info)))
        )
        e2a = xa_air_v_check_op_list(args, blocks, blkidx, valtbl, data_map, fn_name, blk_name, src, None, e1)
        e2 = (
            xa_air_v_push_err(e2a, fn_name, blk_name, src, ("ret-guard attribute is only valid on tailcall terminators, not " + opstr))
            if ((not al_truthy(xa_air_v_tailcall_op_p(opstr))) and
                (not (xa_air_v_get_attr(xa_air_term_attrs(term), "ret-guard") is None)))
            else e2a
        )
        e3 = ((
            lambda mvc:
                (
                    lambda ea:
                        xa_air_v_check_ret_types(args, fn_rets, xa_air_v_has_attr_p(xa_air_fn_attrs(xa_sb_get_val(fn_name, fn_map)), "var-results"), 0, fn_name, blk_name, src, valtbl, ea)
                )(xa_air_v_check_mv_counts(head(mvc), tail(mvc), "ret", fn_name, blk_name, src, e2))
        )(xa_air_v_count_mv_ops(args, valtbl, 0, 0)) if al_equal(opstr, "ret") else ((
            lambda mvc:
                (
                    lambda ea:
                        (
                            xa_air_v_push_err(ea, fn_name, blk_name, src, "h.catch-ret does not support FP/SIMD operands")
                            if (tail(mvc) > 0)
                            else ea
                        )
                )(xa_air_v_check_mv_counts(head(mvc), 0, "h.catch-ret", fn_name, blk_name, src, e2))
        )(xa_air_v_count_mv_ops(args, valtbl, 0, 0)) if al_equal(opstr, "h.catch-ret") else ((
            e2
            if (al_num_eq(nargs, 1) and al_eq(xa_air_v_op_tag(head(args)), sym("blk-ref")))
            else xa_air_v_push_err(e2, fn_name, blk_name, src, "jump requires single blk-ref argument")
        ) if al_equal(opstr, "jump") else ((
            lambda ea:
                (
                    ea
                    if (al_num_eq(nargs, 3) and
                        al_eq(xa_air_v_op_tag(nth(1, args)), sym("blk-ref")) and
                        al_eq(xa_air_v_op_tag(nth(2, args)), sym("blk-ref")))
                    else xa_air_v_push_err(ea, fn_name, blk_name, src, "br requires two blk-ref targets")
                )
        )((
                (
                    lambda cty:
                        (
                            e2
                            if ((not (cty is None)) and al_truthy(xa_air_v_type_is_p(cty, "b1")))
                            else xa_air_v_push_err(e2, fn_name, blk_name, src, ("br condition must have type b1, got " + format_sexp(cty)))
                        )
                )(xa_air_v_op_type(head(args), valtbl))
                if al_num_eq(nargs, 3)
                else e2
            )) if al_equal(opstr, "br") else ((
            (
                lambda sty:
                    (
                        lambda ea:
                            xa_air_v_check_switch_arms(tail(args), {}, fn_name, blk_name, src, ea)
                    )((
                            e2
                            if ((not (sty is None)) and
                                (al_truthy(xa_air_v_type_is_p(sty, "val")) or al_truthy(xa_air_v_raw_int_type_p(sty))))
                            else xa_air_v_push_err(e2, fn_name, blk_name, src, ("switch scrutinee must be val or raw integer, got " + format_sexp(sty)))
                        ))
            )(xa_air_v_op_type(head(args), valtbl))
            if pairp(args)
            else e2
        ) if al_equal(opstr, "switch") else (xa_air_v_check_trap_term(args, fn_name, blk_name, src, e2) if al_equal(opstr, "trap") else ((
            lambda xargs:
                (
                    lambda exqw:
                        (
                            lambda ea0:
                                (
                                    lambda rg_a:
                                        (
                                            lambda ea:
                                                ((
                                                    lambda cname:
                                                        (
                                                            lambda callee:
                                                                (
                                                                    ea
                                                                    if (callee is None)
                                                                    else (
                                                                        lambda eb:
                                                                            (
                                                                                (
                                                                                    eb
                                                                                    if al_truthy(xa_air_v_all_val_types_p(xa_air_fn_rets(callee)))
                                                                                    else xa_air_v_push_err(eb, fn_name, blk_name, src, xa_cat4(opstr, " to ", cname, " ret-guard callee must return val results"))
                                                                                )
                                                                                if (not (rg_a is None))
                                                                                else (
                                                                                    lambda cre_ts:
                                                                                        (
                                                                                            eb
                                                                                            if (al_truthy(xa_air_v_all_val_types_p(cre_ts)) and
                                                                                                al_truthy(xa_air_v_all_val_types_p(fn_rets)) and
                                                                                                (xa_list_len(cre_ts) <= xa_list_len(fn_rets)))
                                                                                            else xa_air_v_check_type_lists_match(cre_ts, fn_rets, 0, cname, fn_name, blk_name, src, opstr, eb)
                                                                                        )
                                                                                )(xa_air_fn_rets(callee))
                                                                            )
                                                                    )(xa_air_v_check_call_sig_args(tail(args), xa_air_fn_params(callee), 0, cname, valtbl, fn_name, blk_name, src, opstr, ea))
                                                                )
                                                        )((None if (cname is None) else xa_sb_get_val(cname, fn_map)))
                                                )(xa_air_v_callee_name(args)) if (al_equal(opstr, "tailcall") or al_equal(opstr, "tailcall.u")) else ((
                                                    lambda cname:
                                                        (
                                                            ea
                                                            if al_truthy(xa_air_v_rt_returns_val_p(cname, fn_map))
                                                            else xa_air_v_push_err(ea, fn_name, blk_name, src, ("tailcall.rt ret-guard target must return tagged val: " + str(cname)))
                                                        )
                                                )(xa_air_v_callee_name(args)) if (al_equal(opstr, "tailcall.rt") and (not (rg_a is None))) else ea))
                                        )((
                                                ea0
                                                if (rg_a is None)
                                                else (
                                                    lambda rk:
                                                        (
                                                            lambda cur_fn:
                                                                (
                                                                    lambda vr_p:
                                                                        (xa_air_v_push_err(ea0, fn_name, blk_name, src, ("Invalid ret-guard kind on " + opstr)) if (not al_truthy(xa_air_v_ret_guard_kind_valid_p(rk))) else (xa_air_v_push_err(ea0, fn_name, blk_name, src, (opstr + " ret-guard requires single val return signature")) if (al_truthy(vr_p) or
                                                                            (not (pairp(fn_rets) and
                                                                                (tail(fn_rets) is None) and
                                                                                al_truthy(xa_air_v_type_is_p(head(fn_rets), "val"))))) else ea0))
                                                                )((None if (cur_fn is None) else xa_air_v_has_attr_p(xa_air_fn_attrs(cur_fn), "var-results")))
                                                        )(xa_sb_get_val(fn_name, fn_map))
                                                )(tail(rg_a))
                                            ))
                                )(xa_air_v_get_attr(xa_air_term_attrs(term), "ret-guard"))
                        )(xa_air_v_check_extra_args(exqw, opstr, fn_name, blk_name, src, e2))
                )((0 if (xargs is None) else xa_air_v_extra_qwords_ops(xargs, valtbl, 0, 0, 0)))
        )(((
                tail(tail(args))
                if (al_equal(xa_air_v_callee_name(args), "rt_b_funcall") and pairp(args) and pairp(tail(args)))
                else None
            ) if al_equal(opstr, "tailcall.rt") else (tail(args) if pairp(args) else None))) if al_truthy(xa_air_v_tailcall_op_p(opstr)) else e2)))))))
        return e3

# Iterates over all basic blocks to verify blkidx consistency, block params, instructions, and terminators.
def xa_air_v_check_blks_struct(blocks, b, nb, blkidx, valtbl, data_map, fn_map, fn_rets, seen_defs, fmask, fn_name, priv_p, errs):
    if (b >= nb):
        return [seen_defs, errs, fmask]
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        bid0 = xa_sb_get_val(bname, blkidx)
        e1 = (
            xa_air_v_push_err(errs, fn_name, bname, None, "Block index mismatch in blkidx")
            if ((bid0 is None) or (not al_num_eq(bid0, b)))
            else errs
        )
        pres = xa_air_v_reg_check_blk_params(xa_air_blk_params(blk), b, valtbl, seen_defs, fmask, fn_name, bname, e1)
        ns1 = nth(0, pres)
        e2 = nth(1, pres)
        fm1 = nth(2, pres)
        ires = xa_air_v_check_insts_struct(insts, 0, xa_air_v_ninsts(insts), b, None, blocks, blkidx, valtbl, data_map, fn_map, ns1, fm1, fn_name, bname, priv_p, e2)
        ns2 = nth(0, ires)
        fm2 = nth(2, ires)
        __th_1 = ires
        __th_2 = nth(1, __th_1)
        __th_3 = xa_air_v_check_term_struct(xa_air_blk_term(blk), blocks, blkidx, valtbl, data_map, fn_map, fn_rets, fn_name, bname, __th_2)
        return xa_air_v_check_blks_struct(blocks, al_wrap((b + 1)), nb, blkidx, valtbl, data_map, fn_map, fn_rets, ns2, fm2, fn_name, priv_p, __th_3)

# Extracts outgoing CFG edges (target-bid arg-ops nil) from a terminator's blk-ref and sw-arm arguments.
def xa_air_v_term_edges_loop(args, blkidx, acc):
    if (args is None):
        return reverse(acc)
    else:
        a = head(args)
        tag = xa_air_v_op_tag(a)
        if al_eq(tag, sym("blk-ref")):
            bid = xa_sb_get_val(xa_air_v_op_arg1(a), blkidx)
            if (bid is None):
                return xa_air_v_term_edges_loop(tail(args), blkidx, acc)
            else:
                return xa_air_v_term_edges_loop(tail(args), blkidx, cons([bid, xa_air_v_op_arg2(a), None], acc))
        elif al_eq(tag, sym("sw-arm")):
            bref = xa_air_v_op_arg2(a)
            if al_eq(xa_air_v_op_tag(bref), sym("blk-ref")):
                bid = xa_sb_get_val(xa_air_v_op_arg1(bref), blkidx)
                if (bid is None):
                    return xa_air_v_term_edges_loop(tail(args), blkidx, acc)
                else:
                    return xa_air_v_term_edges_loop(tail(args), blkidx, cons([bid, xa_air_v_op_arg2(bref), None], acc))
            else:
                return xa_air_v_term_edges_loop(tail(args), blkidx, acc)
        else:
            return xa_air_v_term_edges_loop(tail(args), blkidx, acc)

# Extracts exception handler CFG edges (target-bid arg-ops t) from h.catch.enter arguments.
def xa_air_v_inst_handler_edges_args(args, blkidx, acc):
    if (args is None):
        return acc
    else:
        a = head(args)
        if al_eq(xa_air_v_op_tag(a), sym("blk-ref")):
            bid = xa_sb_get_val(xa_air_v_op_arg1(a), blkidx)
            if (bid is None):
                return xa_air_v_inst_handler_edges_args(tail(args), blkidx, acc)
            else:
                return xa_air_v_inst_handler_edges_args(tail(args), blkidx, cons([bid, xa_air_v_op_arg2(a), True], acc))
        else:
            return xa_air_v_inst_handler_edges_args(tail(args), blkidx, acc)

# Scans for the sole catch-enter opcode, collecting handler CFG edges and target IDs.
def xa_air_v_catch_edges_insts(insts, i, n, blkidx, acc, targets_m):
    if (i >= n):
        return cons(reverse(acc), targets_m)
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        if al_equal((op if stringp(op) else str(op)), "h.catch.enter"):
            hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None)
            ntm = (xa_sb_put(head(head(hes)), True, targets_m) if pairp(hes) else targets_m)
            return xa_air_v_catch_edges_insts(insts, al_wrap((i + 1)), n, blkidx, xa_rev_prepend(hes, acc), ntm)
        else:
            return xa_air_v_catch_edges_insts(insts, al_wrap((i + 1)), n, blkidx, acc, targets_m)

# Projects an edge list to unique successors in first-seen order, without a map for ordinary branches.
def xa_air_v_edges_to_succs(edges, acc):
    if (edges is None):
        return xa_air_v_dedup_ints(reverse(acc))
    elif ((acc is None) and (tail(edges) is None)):
        return [head(head(edges))]
    elif ((acc is None) and (tail(tail(edges)) is None)):
        first = head(head(edges))
        second = head(head(tail(edges)))
        if al_num_eq(first, second):
            return [first]
        else:
            return [first, second]
    else:
        return xa_air_v_edges_to_succs(tail(edges), cons(head(head(edges)), acc))

# Records a source block as a predecessor of each target block in the CFG predecessor map.
def xa_air_v_add_preds(from_b, tos, preds_map):
    if (tos is None):
        return preds_map
    else:
        to_b = head(tos)
        cur = xa_sb_get_val(to_b, preds_map)
        return xa_air_v_add_preds(from_b, tail(tos), xa_sb_put(to_b, cons(from_b, cur), preds_map))

# Records outgoing edges (from-b arg-ops handler-p) into each target block's incoming-edge list.
def xa_air_v_add_in_edges(from_b, edges, in_edges_map):
    if (edges is None):
        return in_edges_map
    else:
        ed = head(edges)
        to_b = head(ed)
        arg_ops = nth(1, ed)
        handler_p = nth(2, ed)
        cur = xa_sb_get_val(to_b, in_edges_map)
        return xa_air_v_add_in_edges(from_b, tail(edges), xa_sb_put(to_b, cons([from_b, arg_ops, handler_p], cur), in_edges_map))

# Reverses accumulated predecessor or incoming-edge lists across all blocks to restore block order.
def xa_air_v_rev_map_lists(b, nb, m):
    if (b >= nb):
        return m
    else:
        xs = xa_sb_get_val(b, m)
        if ((xs is None) or (tail(xs) is None)):
            return xa_air_v_rev_map_lists(al_wrap((b + 1)), nb, m)
        else:
            return xa_air_v_rev_map_lists(al_wrap((b + 1)), nb, xa_sb_put(b, reverse(xs), m))

# Builds the full CFG representation (edges, succs, preds, in-edges, handler-targets) across all blocks.
# A fresh build can prepend from the last block down; incremental callers retain the original accumulation order.
def xa_air_v_build_cfg_loop(blocks, b, nb, blkidx, edges_m, succs_m, preds_m, in_edges_m, htargets_m):
    if (al_num_eq(b, 0) and
        mapp(edges_m) and
        mapp(succs_m) and
        mapp(preds_m) and
        mapp(in_edges_m) and
        mapp(htargets_m) and
        al_num_eq(al_len(edges_m), 0) and
        al_num_eq(al_len(succs_m), 0) and
        al_num_eq(al_len(preds_m), 0) and
        al_num_eq(al_len(in_edges_m), 0) and
        al_num_eq(al_len(htargets_m), 0)):
        return xa_air_v_build_cfg_desc(blocks, al_wrap((nb - 1)), blkidx, edges_m, succs_m, preds_m, in_edges_m, htargets_m, True)
    else:
        return xa_air_v_build_cfg_opts(blocks, b, nb, blkidx, edges_m, succs_m, preds_m, in_edges_m, htargets_m, True)

# Build fresh predecessor and incoming-edge tables directly in canonical order. Reverse just a source's
# edges when it has more than one: duplicate-target switch arms and handler edges must keep their order.
# local
def xa_air_v_build_cfg_desc(blocks, b, blkidx, edges_m, succs_m, preds_m, in_edges_m, htargets_m, catch_p):
    if (b < 0):
        return [edges_m, succs_m, preds_m, in_edges_m, htargets_m]
    else:
        blk = xa_air_v_blk_at(blocks, b)
        term = xa_air_blk_term(blk)
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        cres = (
            (
                lambda insts:
                    xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, htargets_m)
            )(xa_air_blk_insts(blk))
            if al_truthy(catch_p)
            else None
        )
        alledges = (tedges if (cres is None) else xa_append_fast(tedges, head(cres)))
        succs = xa_air_v_edges_to_succs(alledges, None)
        incoming = (reverse(alledges) if (pairp(alledges) and pairp(tail(alledges))) else alledges)
        return xa_air_v_build_cfg_desc(blocks, al_wrap((b - 1)), blkidx, xa_sb_put(b, alledges, edges_m), xa_sb_put(b, succs, succs_m), xa_air_v_add_preds(b, succs, preds_m), xa_air_v_add_in_edges(b, incoming, in_edges_m), (htargets_m if (cres is None) else tail(cres)), catch_p)

# Shares the CFG construction path while eliding the catch-edge rescan for a known catch-free function.
def xa_air_v_build_cfg_opts(blocks, b, nb, blkidx, edges_m, succs_m, preds_m, in_edges_m, htargets_m, catch_p):
    if (b >= nb):
        return [
            edges_m,
            succs_m,
            xa_air_v_rev_map_lists(0, nb, preds_m),
            xa_air_v_rev_map_lists(0, nb, in_edges_m),
            htargets_m
        ]
    else:
        blk = xa_air_v_blk_at(blocks, b)
        term = xa_air_blk_term(blk)
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        cres = (
            (
                lambda insts:
                    xa_air_v_catch_edges_insts(insts, 0, xa_air_v_ninsts(insts), blkidx, None, htargets_m)
            )(xa_air_blk_insts(blk))
            if al_truthy(catch_p)
            else None
        )
        alledges = (tedges if (cres is None) else xa_append_fast(tedges, head(cres)))
        succs = xa_air_v_edges_to_succs(alledges, None)
        return xa_air_v_build_cfg_opts(blocks, al_wrap((b + 1)), nb, blkidx, xa_sb_put(b, alledges, edges_m), xa_sb_put(b, succs, succs_m), xa_air_v_add_preds(b, succs, preds_m), xa_air_v_add_in_edges(b, alledges, in_edges_m), (htargets_m if (cres is None) else tail(cres)), catch_p)

# Iterative DFS computing reverse postorder (RPO) over reachable CFG blocks from the entry block.
def xa_air_v_dfs_rpo_loop(stk, visited, post, succs_m):
    if (stk is None):
        return post
    else:
        top = head(stk)
        return xa_air_v_dfs_rpo_cursor(head(top), tail(top), tail(stk), visited, post, succs_m)

# Keep the current DFS frame in arguments. Only descent saves a frame; already-visited edges
# advance their cursor without allocating, preserving the original successor and RPO order.
# local
def xa_air_v_dfs_rpo_cursor(b, rem_s, parents, visited, post, succs_m):
    if (rem_s is None):
        next = cons(b, post)
        if (parents is None):
            return next
        else:
            top = head(parents)
            return xa_air_v_dfs_rpo_cursor(head(top), tail(top), tail(parents), visited, next, succs_m)
    else:
        s = head(rem_s)
        rest = tail(rem_s)
        if al_truthy(xa_sb_has_p(s, visited)):
            return xa_air_v_dfs_rpo_cursor(b, rest, parents, visited, post, succs_m)
        else:
            return xa_air_v_dfs_rpo_cursor(s, xa_sb_get_val(s, succs_m), cons(cons(b, rest), parents), xa_sb_put(s, True, visited), post, succs_m)

# Maps each reachable block ID to its 0-based RPO index for Cooper-Harvey-Kennedy dominator computation.
def xa_air_v_build_rpo_num(rpo, idx, m):
    if (rpo is None):
        return m
    else:
        return xa_air_v_build_rpo_num(tail(rpo), al_wrap((idx + 1)), xa_sb_put(head(rpo), idx, m))

# Walks a dominator-tree finger upward along idom links until its RPO index is at or before the target.
def xa_air_v_chk_up(f, target, idom, rpo_num):
    rf = xa_sb_get_val(f, rpo_num)
    rt = xa_sb_get_val(target, rpo_num)
    if (rf > rt):
        return xa_air_v_chk_up(xa_sb_get_val(f, idom), target, idom, rpo_num)
    else:
        return f

# Computes the nearest common dominator of two blocks using the Cooper-Harvey-Kennedy two-finger algorithm.
def xa_air_v_chk_intersect(b1, b2, idom, rpo_num):
    if al_num_eq(b1, b2):
        return b1
    else:
        f1 = xa_air_v_chk_up(b1, b2, idom, rpo_num)
        f2 = xa_air_v_chk_up(b2, f1, idom, rpo_num)
        return xa_air_v_chk_intersect(f1, f2, idom, rpo_num)

# Finds the first predecessor of a block that already has a computed idom entry.
def xa_air_v_chk_first_pred(preds, idom):
    if (preds is None):
        return None
    elif (not al_truthy(xa_sb_has_p(head(preds), idom))):
        return xa_air_v_chk_first_pred(tail(preds), idom)
    else:
        return cons(head(preds), tail(preds))

# Intersects all processed predecessors' dominator chains to compute a block's new immediate dominator.
def xa_air_v_chk_merge_preds(preds, cur_idom, idom, rpo_num):
    if (preds is None):
        return cur_idom
    else:
        p = head(preds)
        if (not al_truthy(xa_sb_has_p(p, idom))):
            return xa_air_v_chk_merge_preds(tail(preds), cur_idom, idom, rpo_num)
        else:
            return xa_air_v_chk_merge_preds(tail(preds), xa_air_v_chk_intersect(p, cur_idom, idom, rpo_num), idom, rpo_num)

# Runs one iterative Cooper-Harvey-Kennedy pass over RPO blocks, returning updated idom map and changed flag.
def xa_air_v_chk_pass(rpo, preds_m, idom, rpo_num, changed):
    if (rpo is None):
        return cons(idom, changed)
    else:
        b = head(rpo)
        if al_num_eq(b, 0):
            return xa_air_v_chk_pass(tail(rpo), preds_m, idom, rpo_num, changed)
        else:
            ps = xa_sb_get_val(b, preds_m)
            fp = xa_air_v_chk_first_pred(ps, idom)
            if (fp is None):
                return xa_air_v_chk_pass(tail(rpo), preds_m, idom, rpo_num, changed)
            else:
                new_id = xa_air_v_chk_merge_preds(tail(fp), head(fp), idom, rpo_num)
                old_id = xa_sb_get_val(b, idom)
                if ((old_id is None) or (not al_num_eq(old_id, new_id))):
                    return xa_air_v_chk_pass(tail(rpo), preds_m, xa_sb_put(b, new_id, idom), rpo_num, True)
                else:
                    return xa_air_v_chk_pass(tail(rpo), preds_m, idom, rpo_num, changed)

# Iterates CHK dominator passes until convergence to produce the exact immediate-dominator tree.
def xa_air_v_compute_idom_loop(rpo, preds_m, idom, rpo_num):
    res = xa_air_v_chk_pass(rpo, preds_m, idom, rpo_num, None)
    if (tail(res) is None):
        return head(res)
    else:
        return xa_air_v_compute_idom_loop(rpo, preds_m, head(res), rpo_num)

# Tests whether block a dominates block b by walking idom links toward the entry block.
def xa_air_v_dom_p(a, b, idom):
    if al_num_eq(a, b):
        return True
    elif al_num_eq(b, 0):
        return None
    else:
        p = xa_sb_get_val(b, idom)
        if (p is None):
            return None
        elif al_num_eq(p, b):
            return None
        else:
            return xa_air_v_dom_p(a, p, idom)

# Verifies that every SSA variable used at (b, idx) is strictly dominated by its defining site.
def xa_air_v_check_var_dom(vars, b, idx, reachable_p, valtbl, idom, fn_name, blk_name, src, errs):
    if (vars is None):
        return errs
    else:
        vn = head(vars)
        ve = xa_air_v_val_entry(vn, valtbl)
        if (ve is None):
            return xa_air_v_check_var_dom(tail(vars), b, idx, reachable_p, valtbl, idom, fn_name, blk_name, src, errs)
        else:
            def_blk = nth(3, ve)
            def_idx = nth(4, ve)
            def_op = str(nth(5, ve))
            ok = ((al_bool((def_idx < 0)) or (al_bool((def_idx < idx)) or al_equal(def_op, "param"))) if al_num_eq(def_blk, b) else (True if (reachable_p is None) else xa_air_v_dom_p(def_blk, b, idom)))
            if al_truthy(ok):
                return xa_air_v_check_var_dom(tail(vars), b, idx, reachable_p, valtbl, idom, fn_name, blk_name, src, errs)
            else:
                return xa_air_v_check_var_dom(tail(vars), b, idx, reachable_p, valtbl, idom, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                    "SSA dominance violation: use of ",
                    str(vn),
                    " (defined in blk ",
                    str(def_blk),
                    xa_cat3(" idx ", str(def_idx), ") not dominated")
                )))

# Checks SSA dominance for all operand uses across a block's instruction sequence.
def xa_air_v_check_dom_insts(insts, i, n, b, reachable_p, valtbl, idom, fn_name, blk_name, errs):
    if (i >= n):
        return errs
    else:
        inst = xa_air_v_inst_at(insts, i)
        vars = xa_air_v_inst_vars(inst)
        e1 = xa_air_v_check_var_dom(vars, b, i, reachable_p, valtbl, idom, fn_name, blk_name, xa_air_inst_src(inst), errs)
        return xa_air_v_check_dom_insts(insts, al_wrap((i + 1)), n, b, reachable_p, valtbl, idom, fn_name, blk_name, e1)

# Checks SSA dominance across all blocks and rejects orphan handler blocks untargeted by reachable h.catch.enter.
def xa_air_v_check_dom_blks(blocks, b, nb, rpo_num, valtbl, idom, htargets_m, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        n = xa_air_v_ninsts(insts)
        reachable_p = xa_sb_has_p(b, rpo_num)
        is_h = xa_air_v_has_attr_p(xa_air_blk_attrs(blk), "handler")
        e0 = (
            xa_air_v_push_err(errs, fn_name, bname, None, "Orphan handler block not targeted by any reachable h.catch.enter")
            if (al_truthy(is_h) and ((reachable_p is None) or (not al_truthy(xa_sb_has_p(b, htargets_m)))))
            else errs
        )
        e1 = xa_air_v_check_dom_insts(insts, 0, n, b, reachable_p, valtbl, idom, fn_name, bname, e0)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else xa_air_v_check_var_dom(xa_air_v_term_vars(term), b, n, reachable_p, valtbl, idom, fn_name, bname, xa_air_term_src(term), e1)
        )
        return xa_air_v_check_dom_blks(blocks, al_wrap((b + 1)), nb, rpo_num, valtbl, idom, htargets_m, fn_name, e2)

# Enforces that edges into a unique block param pass a single-use, non-constant unique variable.
def xa_air_v_check_unique_edge_params(arg_ops, bparams, idx, valtbl, blocks, uses_m, fn_name, blk_name, errs):
    if ((arg_ops is None) or (bparams is None)):
        return errs
    else:
        bp = head(bparams)
        aop = head(arg_ops)
        bfacts = xa_air_v_param_facts(bp)
        bname = xa_air_v_param_name(bp)
        is_u = al_or(
            xa_air_v_has_fact_p(bfacts, "unique"),
            lambda: xa_air_v_has_fact_p(xa_air_v_val_facts(bname, valtbl), "unique")
        )
        if (is_u is None):
            return xa_air_v_check_unique_edge_params(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), valtbl, blocks, uses_m, fn_name, blk_name, errs)
        elif (al_eq(xa_air_v_op_tag(aop), sym("var")) and
            al_truthy((
                lambda anm:
                    (
                        al_bool((xa_air_v_val_const_origin_loop(anm, valtbl, blocks, {}, 0) is None))
                        if al_truthy(xa_air_v_has_fact_p(xa_air_v_val_facts(anm, valtbl), "unique"))
                        else None
                    )
            )(xa_air_v_op_arg1(aop)))):
            anm = xa_air_v_op_arg1(aop)
            aroot = xa_air_v_refine_root(anm, valtbl, blocks, {}, 0)
            uc = (lambda u: (0 if (u is None) else u))(xa_sb_get_val(aroot, uses_m))
            e1 = (
                xa_air_v_push_err(errs, fn_name, blk_name, None, ("Block param " + (str(bname) + (" carries unique fact but edge arg " + (str(anm) + " has multiple uses")))))
                if (uc > 1)
                else errs
            )
            return xa_air_v_check_unique_edge_params(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), valtbl, blocks, uses_m, fn_name, blk_name, e1)
        else:
            return xa_air_v_check_unique_edge_params(tail(arg_ops), tail(bparams), al_wrap((idx + 1)), valtbl, blocks, uses_m, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, None, ("Block param " + (str(bname) + " carries unique fact but edge passes non-unique or constant arg"))))

# Checks all incoming CFG edges to a block against its unique block parameters.
def xa_air_v_check_unique_edges_loop(in_edges, bparams, valtbl, blocks, uses_m, fn_name, blk_name, errs):
    if (in_edges is None):
        return errs
    else:
        ed = head(in_edges)
        return xa_air_v_check_unique_edges_loop(tail(in_edges), bparams, valtbl, blocks, uses_m, fn_name, blk_name, xa_air_v_check_unique_edge_params(nth(1, ed), bparams, 0, valtbl, blocks, uses_m, fn_name, blk_name, errs))

# Audits unique block-parameter ownership transfer across all non-entry blocks using root use counts.
def xa_air_v_check_unique_blks_uses(blocks, b, nb, in_edges_m, valtbl, uses_m, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        bparams = xa_air_blk_params(blk)
        ies = xa_sb_get_val(b, in_edges_m)
        e1 = (
            errs
            if (al_num_eq(b, 0) or (ies is None))
            else xa_air_v_check_unique_edges_loop(ies, bparams, valtbl, blocks, uses_m, fn_name, bname, errs)
        )
        return xa_air_v_check_unique_blks_uses(blocks, al_wrap((b + 1)), nb, in_edges_m, valtbl, uses_m, fn_name, e1)

# Convenience wrapper invoking xa-air-v-check-unique-blks-uses with an empty use-count map.
def xa_air_v_check_unique_blks(blocks, b, nb, in_edges_m, valtbl, fn_name, errs):
    return xa_air_v_check_unique_blks_uses(blocks, b, nb, in_edges_m, valtbl, {}, fn_name, errs)

# Counts the number of active arena frames currently nested on a LIFO region stack.
def xa_air_v_stack_arena_depth(rstk, acc):
    if (rstk is None):
        return acc
    elif al_eq(head(rstk), sym("arena")):
        return xa_air_v_stack_arena_depth(tail(rstk), al_wrap((acc + 1)))
    else:
        return xa_air_v_stack_arena_depth(tail(rstk), acc)

# Returns the innermost active (catch hid blk idx) frame on a LIFO region stack, or nil.
def xa_air_v_stack_catch_frame(rstk):
    if (rstk is None):
        return None
    elif (pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch"))):
        return head(rstk)
    else:
        return xa_air_v_stack_catch_frame(tail(rstk))

# Returns the arena nesting depth strictly below the innermost active catch frame on `rstk`.
def xa_air_v_stack_catch_arena_depth(rstk):
    if (rstk is None):
        return 0
    elif (pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch"))):
        return xa_air_v_stack_arena_depth(tail(rstk), 0)
    else:
        return xa_air_v_stack_catch_arena_depth(tail(rstk))

# Rejects handler uses of SSA values defined in the same block at or after the h.catch.enter site.
def xa_air_v_check_late_catch_vars(vars, ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs):
    if (vars is None):
        return errs
    else:
        vn = head(vars)
        ve = xa_air_v_val_entry(vn, valtbl)
        if (ve is None):
            return xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs)
        else:
            def_blk = nth(3, ve)
            def_idx = nth(4, ve)
            if (al_num_eq(def_blk, ce_blk) and (def_idx >= ce_idx)):
                return xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Catch handler uses value " + (str(vn) + " defined after h.catch.enter"))))
            else:
                return xa_air_v_check_late_catch_vars(tail(vars), ce_blk, ce_idx, valtbl, fn_name, blk_name, src, errs)

# Audits all instruction and terminator uses in a handler block for post-h.catch.enter definitions.
def xa_air_v_check_late_handler_blk(hblk, ce_blk, ce_idx, valtbl, fn_name, errs):
    bname = xa_air_blk_name(hblk)
    insts = xa_air_blk_insts(hblk)
    n = xa_air_v_ninsts(insts)
    e1 = xa_air_v_check_late_handler_insts(insts, 0, n, ce_blk, ce_idx, valtbl, fn_name, bname, errs)
    term = xa_air_blk_term(hblk)
    if (term is None):
        return e1
    else:
        return xa_air_v_check_late_catch_vars(xa_air_v_term_vars(term), ce_blk, ce_idx, valtbl, fn_name, bname, xa_air_term_src(term), e1)

# Checks all instructions in a handler-reachable block for illegal late-catch variable uses.
def xa_air_v_check_late_handler_insts(insts, i, n, ce_blk, ce_idx, valtbl, fn_name, blk_name, errs):
    if (i >= n):
        return errs
    else:
        inst = xa_air_v_inst_at(insts, i)
        return xa_air_v_check_late_handler_insts(insts, al_wrap((i + 1)), n, ce_blk, ce_idx, valtbl, fn_name, blk_name, xa_air_v_check_late_catch_vars(xa_air_v_inst_vars(inst), ce_blk, ce_idx, valtbl, fn_name, blk_name, xa_air_inst_src(inst), errs))

# Enqueues unvisited successor blocks onto a traversal worklist while updating the visited set.
def xa_air_v_push_unvisited(succs, wl, visited):
    if (succs is None):
        return cons(wl, visited)
    else:
        s = head(succs)
        if al_truthy(xa_sb_has_p(s, visited)):
            return xa_air_v_push_unvisited(tail(succs), wl, visited)
        else:
            return xa_air_v_push_unvisited(tail(succs), cons(s, wl), xa_sb_put(s, True, visited))

# Worklist traversal checking all blocks reachable from a catch handler for post-h.catch.enter uses.
def xa_air_v_check_late_handler_wl(wl, visited, ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, errs):
    if (wl is None):
        return errs
    else:
        bid = head(wl)
        rem = tail(wl)
        blk = xa_air_v_blk_at(blocks, bid)
        e1 = xa_air_v_check_late_handler_blk(blk, ce_blk, ce_idx, valtbl, fn_name, errs)
        succs = xa_sb_get_val(bid, succs_m)
        pr = xa_air_v_push_unvisited(succs, rem, visited)
        return xa_air_v_check_late_handler_wl(head(pr), tail(pr), ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, e1)

# Initiates handler reachability checking (excluding re-entry to the catch block) for late variable uses.
def xa_air_v_check_late_handler_reach(hid, ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, errs):
    if al_num_eq(hid, ce_blk):
        return errs
    else:
        vis = xa_sb_put(hid, True, xa_sb_put(ce_blk, True, {}))
        return xa_air_v_check_late_handler_wl([hid], vis, ce_blk, ce_idx, blocks, succs_m, valtbl, fn_name, errs)

# Abstractly executes catch/arena enter and exit ops on the LIFO region stack, flagging non-LIFO mismatches.
def xa_air_v_step_region_insts(insts, i, n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets):
    if (i >= n):
        return [rstk, errs, reverse(handler_targets)]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        src = xa_air_inst_src(inst)
        if ((not al_num_eq((flags & 128), 0)) or al_equal(opstr, "h.catch.enter")):
            hes = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None)
            hid = (head(head(hes)) if pairp(hes) else None)
            e1 = (errs if (hid is None) else (xa_air_v_check_late_handler_blk(xa_air_v_blk_at(blocks, hid), b, i, valtbl, fn_name, errs) if (succs_m is None) else xa_air_v_check_late_handler_reach(hid, b, i, blocks, succs_m, valtbl, fn_name, errs)))
            nht = (handler_targets if (hid is None) else cons([hid, rstk], handler_targets))
            nr = cons([sym("catch"), hid, b, i], rstk)
            return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, nr, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, e1, nht)
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            if ((rstk is None) or (not (pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch"))))):
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, src, "h.catch.exit without matching active catch frame (non-LIFO)"), handler_targets)
            else:
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, tail(rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, cons(sym("arena"), rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            if ((rstk is None) or (not al_eq(head(rstk), sym("arena")))):
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, src, "h.arena.exit without matching active arena frame (non-LIFO)"), handler_targets)
            else:
                return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, tail(rstk), blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)
        else:
            return xa_air_v_step_region_insts(insts, al_wrap((i + 1)), n, b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, blk_name, errs, handler_targets)

# Propagates an exit region stack to successor blocks and flags stack mismatches at CFG merge points.
def xa_air_v_prop_rstack_targets(targets, rstk, blocks, rstack_m, wl, in_wl, fn_name, src, errs):
    if (targets is None):
        return [rstack_m, wl, in_wl, errs]
    else:
        tb = head(targets)
        rh = xa_sb_get(tb, rstack_m)
        if (rh is None):
            wp = xa_air_v_wl_push(tb, wl, in_wl)
            return xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, xa_sb_put(tb, rstk, rstack_m), head(wp), tail(wp), fn_name, src, errs)
        elif al_equal(tail(rh), rstk):
            return xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, rstack_m, wl, in_wl, fn_name, src, errs)
        else:
            tbname = xa_air_blk_name(xa_air_v_blk_at(blocks, tb))
            return xa_air_v_prop_rstack_targets(tail(targets), rstk, blocks, rstack_m, wl, in_wl, fn_name, src, xa_air_v_push_err(errs, fn_name, tbname, src, ("Region stack mismatch at merge block " + str(tbname))))

# Propagates the pre-catch region stack to each h.catch.enter handler target.
def xa_air_v_prop_rstack_handlers(hlist, blocks, rstack_m, wl, in_wl, fn_name, errs):
    if (hlist is None):
        return [rstack_m, wl, in_wl, errs]
    else:
        h = head(hlist)
        res = xa_air_v_prop_rstack_targets([head(h)], nth(1, h), blocks, rstack_m, wl, in_wl, fn_name, None, errs)
        return xa_air_v_prop_rstack_handlers(tail(hlist), blocks, head(res), nth(1, res), nth(2, res), fn_name, nth(3, res))

# Worklist pass verifying consistent LIFO catch/arena stacks across reachable blocks and empty stacks on exit.
def xa_air_v_region_depth_loop(wl, in_wl, blocks, blkidx, succs_m, valtbl, rstack_m, fn_name, errs):
    if (wl is None):
        return cons(rstack_m, errs)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = tail(rh)
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        sres = xa_air_v_step_region_insts(insts, 0, xa_air_v_ninsts(insts), b, rstk, blocks, blkidx, succs_m, valtbl, fn_name, bname, errs, None)
        orstk = head(sres)
        e1 = nth(1, sres)
        htargets = nth(2, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else (
                lambda top, tsrc:
                    ((
                        e1
                        if (orstk is None)
                        else xa_air_v_push_err(e1, fn_name, bname, tsrc, "ret with non-empty catch/arena region stack")
                    ) if al_equal(top, "ret") else ((
                        e1
                        if (orstk is None)
                        else xa_air_v_push_err(e1, fn_name, bname, tsrc, (top + " illegal inside catch/arena region"))
                    ) if al_truthy(xa_air_v_tailcall_op_p(top)) else e1))
            )(str(xa_air_term_op(term)), xa_air_term_src(term))
        )
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        tsuccs = xa_air_v_edges_to_succs(tedges, None)
        pres1 = xa_air_v_prop_rstack_targets(tsuccs, orstk, blocks, rstack_m, rem_wl, rem_iwl, fn_name, (None if (term is None) else xa_air_term_src(term)), e2)
        pres2 = xa_air_v_prop_rstack_handlers(htargets, blocks, head(pres1), nth(1, pres1), nth(2, pres1), fn_name, nth(3, pres1))
        return xa_air_v_region_depth_loop(nth(1, pres2), nth(2, pres2), blocks, blkidx, succs_m, valtbl, head(pres2), fn_name, nth(3, pres2))

# Moves arena-allocated SSA values deeper than the new arena depth from live avals into the killed set.
def xa_air_v_kill_arena_above(vnames, avals, killed, new_ad):
    if (vnames is None):
        return cons(avals, killed)
    else:
        vn = head(vnames)
        ad = xa_sb_get_val(vn, avals)
        if ((not (ad is None)) and (ad > new_ad)):
            return xa_air_v_kill_arena_above(tail(vnames), xa_air_v_set_del(vn, avals), xa_sb_put(vn, True, killed), new_ad)
        else:
            return xa_air_v_kill_arena_above(tail(vnames), avals, killed, new_ad)

# Records newly defined val destinations at the current arena depth and clears them from the killed set.
def xa_air_v_add_arena_dsts(dsts, ad, avals, killed):
    if (dsts is None):
        return cons(avals, killed)
    else:
        d = head(dsts)
        nm = xa_air_v_dst_name(d)
        ty = xa_air_v_dst_type(d)
        k2 = xa_air_v_set_del(nm, killed)
        a2 = (xa_sb_put(nm, ad, avals) if ((ad > 0) and al_truthy(xa_air_v_type_is_p(ty, "val"))) else avals)
        return xa_air_v_add_arena_dsts(tail(dsts), ad, a2, k2)

# Reports verifier errors whenever an instruction or terminator references an arena val killed by h.arena.exit.
def xa_air_v_check_killed_vars(vars, killed, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (not al_truthy(xa_sb_has_p(vn, killed))):
            return xa_air_v_check_killed_vars(tail(vars), killed, emit_p, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_killed_vars(tail(vars), killed, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Use of killed arena val " + (str(vn) + " after h.arena.exit"))))

# Steps arena-lifetime tracking across a block, killing values on h.arena.exit and collecting handler snapshots.
def xa_air_v_step_arena_insts(insts, i, n, rstk, avals, killed, ordered_vars, blkidx, emit_p, fn_name, blk_name, errs, handler_outs):
    if (i >= n):
        return [rstk, avals, killed, errs, handler_outs]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        ad = xa_air_v_stack_arena_depth(rstk, 0)
        e1 = xa_air_v_check_killed_vars(xa_air_v_inst_vars(inst), killed, emit_p, fn_name, blk_name, src, errs)
        cf = xa_air_v_stack_catch_frame(rstk)
        nh1 = (
            (
                lambda hid:
                    (
                        lambda h_ad:
                            (
                                lambda akeys:
                                    (
                                        lambda kres:
                                            cons([[[hid, None, True]], head(kres), tail(kres)], handler_outs)
                                    )(xa_air_v_kill_arena_above(akeys, avals, killed, h_ad))
                            )((None if ((avals is None) or al_num_eq(al_len(avals), 0)) else map_keys(avals)))
                    )(xa_air_v_stack_catch_arena_depth(rstk))
            )(nth(1, cf))
            if ((not (cf is None)) and (not (nth(1, cf) is None)) and al_truthy(xa_air_v_any_call_op_p(opstr)))
            else handler_outs
        )
        if ((not al_num_eq((flags & 128), 0)) or al_equal(opstr, "h.catch.enter")):
            hedges = xa_air_v_inst_handler_edges_args(xa_air_inst_args(inst), blkidx, None)
            akeys = (None if ((avals is None) or al_num_eq(al_len(avals), 0)) else map_keys(avals))
            res = xa_air_v_kill_arena_above(akeys, avals, killed, ad)
            hout = [hedges, head(res), tail(res)]
            dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed)
            hid = (head(head(hedges)) if pairp(hedges) else None)
            nr = cons([sym("catch"), hid, 0, 0], rstk)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, cons(hout, nh1))
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            nr = (
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            )
            nad = xa_air_v_stack_arena_depth(nr, 0)
            dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            nr = cons(sym("arena"), rstk)
            nad = al_wrap((ad + 1))
            dk = xa_air_v_add_arena_dsts(dsts, nad, avals, killed)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            nr = (tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk)
            nad = xa_air_v_stack_arena_depth(nr, 0)
            akeys = (None if ((avals is None) or al_num_eq(al_len(avals), 0)) else map_keys(avals))
            kres = xa_air_v_kill_arena_above(akeys, avals, killed, nad)
            dk = xa_air_v_add_arena_dsts(dsts, nad, head(kres), tail(kres))
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, nr, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)
        else:
            dk = xa_air_v_add_arena_dsts(dsts, ad, avals, killed)
            return xa_air_v_step_arena_insts(insts, al_wrap((i + 1)), n, rstk, head(dk), tail(dk), ordered_vars, blkidx, emit_p, fn_name, blk_name, e1, nh1)

# Joins two arena-depth maps at a merge point by taking the maximum (deepest) arena depth per value.
def xa_air_v_merge_arena_vals_loop(keys, m1, m2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        v1 = xa_sb_get_val(k, m1)
        v2 = xa_sb_get_val(k, m2)
        if ((v1 is None) and (v2 is None)):
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, acc)
        elif (v1 is None):
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v2, acc))
        elif (v2 is None):
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v1, acc))
        else:
            v = (v1 if (v1 >= v2) else v2)
            return xa_air_v_merge_arena_vals_loop(tail(keys), m1, m2, xa_sb_put(k, v, acc))

# Checks key-by-key depth equality between two arena-value depth maps of equal size.
def xa_air_v_arena_vals_eq_loop(keys, m1, m2):
    if (keys is None):
        return True
    else:
        k = head(keys)
        v1 = xa_sb_get_val(k, m1)
        v2 = xa_sb_get_val(k, m2)
        if ((v1 is None) and (v2 is None)):
            return xa_air_v_arena_vals_eq_loop(tail(keys), m1, m2)
        elif ((v1 is None) or (v2 is None)):
            return None
        elif al_num_eq(v1, v2):
            return xa_air_v_arena_vals_eq_loop(tail(keys), m1, m2)
        else:
            return None

# Tests whether two arena-value depth maps are identical for dataflow fixpoint convergence.
def xa_air_v_arena_vals_eq_p(m1, m2, ordered_vars):
    n1 = (0 if (m1 is None) else al_len(m1))
    n2 = (0 if (m2 is None) else al_len(m2))
    if (not al_num_eq(n1, n2)):
        return None
    elif al_num_eq(n1, 0):
        return True
    else:
        return xa_air_v_arena_vals_eq_loop(map_keys(m1), m1, m2)

# Transfers arena-depth and killed status from edge arguments to a successor block's parameters.
def xa_air_v_arena_edge_params(arg_ops, params, tb_ad, aout, kout, aacc, kacc):
    if ((arg_ops is None) or (params is None)):
        return cons(aacc, kacc)
    else:
        aop = head(arg_ops)
        bp = head(params)
        bnm = xa_air_v_param_name(bp)
        bty = xa_air_v_param_type(bp)
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            anm = xa_air_v_op_arg1(aop)
            k2 = (kacc if (not al_truthy(xa_sb_has_p(anm, kout))) else xa_sb_put(bnm, True, kacc))
            ad = xa_sb_get_val(anm, aout)
            a2 = (
                xa_sb_put(bnm, ad, aacc)
                if (al_truthy(xa_air_v_type_is_p(bty, "val")) and (not (ad is None)))
                else aacc
            )
            return xa_air_v_arena_edge_params(tail(arg_ops), tail(params), tb_ad, aout, kout, a2, k2)
        else:
            return xa_air_v_arena_edge_params(tail(arg_ops), tail(params), tb_ad, aout, kout, aacc, kacc)

# Propagates arena-value and killed sets across outgoing CFG edges, enqueuing successors on changes.
def xa_air_v_prop_arena_edges(edges, aout, kout, blocks, rstack_m, ain_m, kin_m, wl, in_wl, ordered_vars):
    if (edges is None):
        return [ain_m, kin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tblk = xa_air_v_blk_at(blocks, tb)
        tparams = xa_air_blk_params(tblk)
        rh = xa_sb_get(tb, rstack_m)
        tb_ad = (0 if (rh is None) else xa_air_v_stack_arena_depth(tail(rh), 0))
        aclean = xa_air_v_set_del_params(tparams, aout)
        kclean = xa_air_v_set_del_params(tparams, kout)
        ep = xa_air_v_arena_edge_params(arg_ops, tparams, tb_ad, aout, kout, aclean, kclean)
        edge_a = head(ep)
        edge_k = tail(ep)
        old_ah = xa_sb_get(tb, ain_m)
        old_kh = xa_sb_get(tb, kin_m)
        seen_p = al_bool((not (old_ah is None)))
        new_a = (edge_a if (seen_p is None) else (edge_a if ((tail(old_ah) is None) or al_num_eq(al_len(tail(old_ah)), 0)) else (tail(old_ah) if ((edge_a is None) or al_num_eq(al_len(edge_a), 0)) else xa_air_v_merge_arena_vals_loop(map_keys(edge_a), tail(old_ah), edge_a, tail(old_ah)))))
        new_k = (edge_k if (seen_p is None) else xa_air_v_set_union(tail(old_kh), edge_k, ordered_vars))
        changed = (
            True
            if (seen_p is None)
            else (
                True
                if (not al_truthy(xa_air_v_arena_vals_eq_p(tail(old_ah), new_a, ordered_vars)))
                else xa_air_v_set_grew_p(tail(old_kh), new_k)
            )
        )
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_prop_arena_edges(tail(edges), aout, kout, blocks, rstack_m, xa_sb_put(tb, new_a, ain_m), xa_sb_put(tb, new_k, kin_m), head(wp), tail(wp), ordered_vars)

# Propagates mid-block catch/call arena snapshots to handler targets during arena dataflow.
def xa_air_v_prop_arena_handlers(houts, blocks, rstack_m, ain_m, kin_m, wl, in_wl, ordered_vars):
    if (houts is None):
        return [ain_m, kin_m, wl, in_wl]
    else:
        ho = head(houts)
        res = xa_air_v_prop_arena_edges(head(ho), nth(1, ho), nth(2, ho), blocks, rstack_m, ain_m, kin_m, wl, in_wl, ordered_vars)
        return xa_air_v_prop_arena_handlers(tail(houts), blocks, rstack_m, head(res), nth(1, res), nth(2, res), nth(3, res), ordered_vars)

# Forward fixpoint dataflow computing may-be-arena-allocated and may-be-killed value sets across blocks.
def xa_air_v_arena_df_loop(wl, in_wl, blocks, blkidx, rstack_m, ain_m, kin_m, ordered_vars):
    if (wl is None):
        return cons(ain_m, kin_m)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        if (rh is None):
            return xa_air_v_arena_df_loop(rem_wl, rem_iwl, blocks, blkidx, rstack_m, ain_m, kin_m, ordered_vars)
        else:
            rstk = tail(rh)
            blk = xa_air_v_blk_at(blocks, b)
            insts = xa_air_blk_insts(blk)
            ai = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, ain_m))
            ki = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, kin_m))
            sres = xa_air_v_step_arena_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ai, ki, ordered_vars, blkidx, None, None, None, None, None)
            orstk = head(sres)
            aout = nth(1, sres)
            kout = nth(2, sres)
            houts0 = nth(4, sres)
            term = xa_air_blk_term(blk)
            cf = xa_air_v_stack_catch_frame(orstk)
            houts = (
                (
                    lambda hid:
                        (
                            lambda h_ad:
                                (
                                    lambda akeys:
                                        (
                                            lambda kres:
                                                cons([[[hid, None, True]], head(kres), tail(kres)], houts0)
                                        )(xa_air_v_kill_arena_above(akeys, aout, kout, h_ad))
                                )((None if ((aout is None) or al_num_eq(al_len(aout), 0)) else map_keys(aout)))
                        )(xa_air_v_stack_catch_arena_depth(orstk))
                )(nth(1, cf))
                if ((not (term is None)) and
                    (not (cf is None)) and
                    (not (nth(1, cf) is None)) and
                    al_equal(str(xa_air_term_op(term)), "h.catch-ret"))
                else houts0
            )
            tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
            p1 = xa_air_v_prop_arena_edges(tedges, aout, kout, blocks, rstack_m, ain_m, kin_m, rem_wl, rem_iwl, ordered_vars)
            p2 = xa_air_v_prop_arena_handlers(houts, blocks, rstack_m, head(p1), nth(1, p1), nth(2, p1), nth(3, p1), ordered_vars)
            return xa_air_v_arena_df_loop(nth(2, p2), nth(3, p2), blocks, blkidx, rstack_m, head(p2), nth(1, p2), ordered_vars)

# Emits final use-after-h.arena.exit diagnostics across all blocks using the converged arena dataflow result.
def xa_air_v_arena_emit_blks(blocks, b, nb, rstack_m, ain_m, kin_m, ordered_vars, blkidx, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        ai = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, ain_m))
        ki = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, kin_m))
        sres = xa_air_v_step_arena_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ai, ki, ordered_vars, blkidx, True, fn_name, bname, errs, None)
        kout = nth(2, sres)
        e1 = nth(3, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else xa_air_v_check_killed_vars(xa_air_v_term_vars(term), kout, True, fn_name, bname, xa_air_term_src(term), e1)
        )
        return xa_air_v_arena_emit_blks(blocks, al_wrap((b + 1)), nb, rstack_m, ain_m, kin_m, ordered_vars, blkidx, fn_name, e2)

# Checks unreachable blocks in isolation for non-LIFO region ops and ret/tailcall with open regions.
def xa_air_v_check_unreach_regions(blocks, b, nb, rstack_m, blkidx, succs_m, valtbl, fn_name, errs):
    if (b >= nb):
        return errs
    elif al_truthy(xa_sb_has_p(b, rstack_m)):
        return xa_air_v_check_unreach_regions(blocks, al_wrap((b + 1)), nb, rstack_m, blkidx, succs_m, valtbl, fn_name, errs)
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        sres = xa_air_v_step_region_insts(insts, 0, xa_air_v_ninsts(insts), b, None, blocks, blkidx, succs_m, valtbl, fn_name, bname, errs, None)
        orstk = head(sres)
        e1 = nth(1, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else (
                lambda top, tsrc:
                    (xa_air_v_push_err(e1, fn_name, bname, tsrc, "ret with non-empty catch/arena region stack") if (al_equal(top, "ret") and (not (orstk is None))) else (xa_air_v_push_err(e1, fn_name, bname, tsrc, (top + " illegal inside catch/arena region")) if (al_truthy(xa_air_v_tailcall_op_p(top)) and (not (orstk is None))) else e1))
            )(str(xa_air_term_op(term)), xa_air_term_src(term))
        )
        return xa_air_v_check_unreach_regions(blocks, al_wrap((b + 1)), nb, rstack_m, blkidx, succs_m, valtbl, fn_name, e2)

# Orchestrates LIFO catch/arena stack verification and (when arena ops exist) arena lifetime kill checking.
def xa_air_v_check_regions_cfg(fn, ordered_vars, check_arena_p, succs_m, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    dres = xa_air_v_region_depth_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, succs_m, valtbl, xa_sb_put(0, None, {}), fn_name, errs)
    rstack_m = head(dres)
    e1 = tail(dres)
    e2 = xa_air_v_check_unreach_regions(blocks, 0, nb, rstack_m, blkidx, succs_m, valtbl, fn_name, e1)
    if (check_arena_p is None):
        return cons(rstack_m, e2)
    else:
        ares = xa_air_v_arena_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, {}, {}), xa_sb_put(0, {}, {}), ordered_vars)
        return cons(
            rstack_m,
            xa_air_v_arena_emit_blks(blocks, 0, nb, rstack_m, head(ares), tail(ares), ordered_vars, blkidx, fn_name, e2)
        )

# Builds the CFG and runs region verification with optional arena-kill checking.
def xa_air_v_check_regions_ext(fn, ordered_vars, check_arena_p, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    cfg = xa_air_v_build_cfg_loop(blocks, 0, nb, blkidx, {}, {}, {}, {}, {})
    return xa_air_v_check_regions_cfg(fn, ordered_vars, check_arena_p, nth(1, cfg), errs)

# Runs full catch/arena region and arena-kill verification on a function.
def xa_air_v_check_regions(fn, ordered_vars, errs):
    return xa_air_v_check_regions_ext(fn, ordered_vars, True, errs)

# Tests whether any var operand in an argument list is present in a taint or tracking map.
def xa_air_v_args_any_in_map_p(args, m):
    if (args is None):
        return None
    else:
        a = head(args)
        if (al_eq(xa_air_v_op_tag(a), sym("var")) and al_truthy(xa_sb_has_p(xa_air_v_op_arg1(a), m))):
            return True
        else:
            return xa_air_v_args_any_in_map_p(tail(args), m)

# Tests whether an instruction introduces or propagates a raw heap ptr (l.addr/l.alloc or tainted ptr input).
def xa_air_v_inst_defines_heap_ptr_p(inst, hptrs):
    dsts = xa_air_inst_dsts(inst)
    opstr = str(xa_air_inst_op(inst))
    if (dsts is None):
        return None
    elif (al_equal(opstr, "l.addr") or al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")):
        return True
    elif al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(head(dsts)), "ptr")):
        return xa_air_v_args_any_in_map_p(xa_air_inst_args(inst), hptrs)
    else:
        return None

# Scans a block's instructions to taint newly defined heap-derived ptr SSA values.
def xa_air_v_heap_ptr_insts(insts, i, n, m, changed):
    if (i >= n):
        return cons(m, changed)
    else:
        inst = xa_air_v_inst_at(insts, i)
        dsts = xa_air_inst_dsts(inst)
        if (pairp(dsts) and al_truthy(xa_air_v_inst_defines_heap_ptr_p(inst, m))):
            dnm = xa_air_v_dst_name(head(dsts))
            if (not al_truthy(xa_sb_has_p(dnm, m))):
                return xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, xa_sb_put(dnm, True, m), True)
            else:
                return xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, m, changed)
        else:
            return xa_air_v_heap_ptr_insts(insts, al_wrap((i + 1)), n, m, changed)

# Propagates heap-pointer taint from CFG edge arguments into successor block parameters.
def xa_air_v_heap_ptr_edge_params(arg_ops, params, hptrs, changed):
    if ((arg_ops is None) or (params is None)):
        return cons(hptrs, changed)
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) and
            al_truthy(xa_sb_has_p(xa_air_v_op_arg1(aop), hptrs)) and
            (not al_truthy(xa_sb_has_p(pname, hptrs)))):
            return xa_air_v_heap_ptr_edge_params(tail(arg_ops), tail(params), xa_sb_put(pname, True, hptrs), True)
        else:
            return xa_air_v_heap_ptr_edge_params(tail(arg_ops), tail(params), hptrs, changed)

# Propagates heap-pointer taint along all outgoing CFG edges of a block.
def xa_air_v_heap_ptr_prop_edges(edges, blocks, hptrs, changed):
    if (edges is None):
        return cons(hptrs, changed)
    else:
        ed = head(edges)
        tb = head(ed)
        tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb))
        res = xa_air_v_heap_ptr_edge_params(nth(1, ed), tparams, hptrs, changed)
        return xa_air_v_heap_ptr_prop_edges(tail(edges), blocks, head(res), tail(res))

# Iterates heap-pointer taint propagation over all blocks and edges until fixpoint.
def xa_air_v_heap_ptr_fixpoint(blocks, b, nb, edges_m, hptrs, changed):
    if (b >= nb):
        if (changed is None):
            return hptrs
        else:
            return xa_air_v_heap_ptr_fixpoint(blocks, 0, nb, edges_m, hptrs, None)
    else:
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        r1 = xa_air_v_heap_ptr_insts(insts, 0, xa_air_v_ninsts(insts), hptrs, changed)
        edges = xa_sb_get_val(b, edges_m)
        r2 = xa_air_v_heap_ptr_prop_edges(edges, blocks, head(r1), tail(r1))
        return xa_air_v_heap_ptr_fixpoint(blocks, al_wrap((b + 1)), nb, edges_m, head(r2), tail(r2))

# Computes the set of all SSA ptr values that may point into the GC-managed heap.
def xa_air_v_compute_heap_ptrs(blocks, edges_m):
    return xa_air_v_heap_ptr_fixpoint(blocks, 0, xa_air_v_nblks(blocks), edges_m, {}, None)

# Lists low-level store/atomic opcodes that bypass the GC write barrier and require a young base for val stores.
def xa_air_v_wb_op_p(opstr):
    return (
        al_equal(opstr, "l.store") or
        (
            al_equal(opstr, "l.storex") or
            (
                al_equal(opstr, "l.store.rel") or
                (
                    al_equal(opstr, "l.store.sc") or
                    (al_equal(opstr, "l.cas") or (al_equal(opstr, "l.xchg") or al_equal(opstr, "v.store")))
                )
            )
        )
    )

# Extracts the stored value operand(s) from a barrier-less store, l.xchg, or l.cas instruction.
def xa_air_v_wb_val_ops(opstr, args):
    has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
    rem = (tail(args) if al_truthy(has_ty) else args)
    if (al_equal(opstr, "l.store") or
        al_equal(opstr, "l.store.rel") or
        al_equal(opstr, "l.store.sc") or
        al_equal(opstr, "l.xchg")):
        if (pairp(rem) and pairp(tail(tail(rem)))):
            return [nth(2, rem)]
        else:
            return None
    elif al_equal(opstr, "l.cas"):
        if (pairp(rem) and pairp(tail(tail(tail(rem))))):
            return [nth(2, rem), nth(3, rem)]
        else:
            return None
    elif (al_equal(opstr, "l.storex") or al_equal(opstr, "v.store")):
        if pairp(rem):
            return [head(reverse(rem))]
        else:
            return None
    else:
        return None

# Tests whether any operand in a list has GC-managed val type.
def xa_air_v_any_op_is_val_p(ops, valtbl):
    if (ops is None):
        return None
    elif al_truthy(xa_air_v_type_is_p(xa_air_v_op_type(head(ops), valtbl), "val")):
        return True
    else:
        return xa_air_v_any_op_is_val_p(tail(ops), valtbl)

# Rejects barrier-less val stores into a val or heap-ptr base not provably young (requiring l.store.wb).
def xa_air_v_check_wb_inst(inst, valtbl, hptrs, yset, emit_p, fn_name, blk_name, errs):
    if (emit_p is None):
        return errs
    else:
        opstr = str(xa_air_inst_op(inst))
        if (xa_air_v_wb_op_p(opstr) is None):
            return errs
        else:
            args = xa_air_inst_args(inst)
            has_ty = (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type")))
            mty = (xa_air_v_op_arg1(head(args)) if al_truthy(has_ty) else None)
            rem = (tail(args) if al_truthy(has_ty) else args)
            base_op = (head(rem) if pairp(rem) else None)
            val_ops = xa_air_v_wb_val_ops(opstr, args)
            is_val_store = al_or(xa_air_v_type_is_p(mty, "val"), lambda: xa_air_v_any_op_is_val_p(val_ops, valtbl))
            if ((is_val_store is None) or (not al_eq(xa_air_v_op_tag(base_op), sym("var")))):
                return errs
            else:
                bname = xa_air_v_op_arg1(base_op)
                bty = xa_air_v_val_type(bname, valtbl)
                needs_young = al_or(xa_air_v_type_is_p(bty, "val"), lambda: xa_sb_has_p(bname, hptrs))
                if (al_truthy(needs_young) and (not al_truthy(xa_sb_has_p(bname, yset)))):
                    return xa_air_v_push_err(errs, fn_name, blk_name, xa_air_inst_src(inst), xa_cat4("Plain ", opstr, " of val into non-young base ", (str(bname) + " (requires l.store.wb)")))
                else:
                    return errs

# Tests whether an h.refine operand list attempts to assert the young fact.
def xa_air_v_args_have_young_fact_p(args):
    if (args is None):
        return None
    else:
        a = head(args)
        if (al_eq(xa_air_v_op_tag(a), sym("imm-fact")) and al_equal(str(xa_air_v_op_arg1(a)), "young")):
            return True
        else:
            return xa_air_v_args_have_young_fact_p(tail(args))

# Rejects destinations carrying a young fact not backed by the verifier's recomputed young set.
def xa_air_v_check_young_dsts(dsts, opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (dsts is None)):
        return errs
    else:
        dname = xa_air_v_dst_name(head(dsts))
        vfacts = xa_air_v_val_facts(dname, valtbl)
        has_y = al_or(
            xa_air_v_has_fact_p(vfacts, "young"),
            lambda: al_or(
                xa_air_v_has_fact_p(inst_facts, "young"),
                lambda: (xa_air_v_args_have_young_fact_p(args) if al_equal(opstr, "h.refine") else None)
            )
        )
        if (al_truthy(has_y) and (not al_truthy(xa_sb_has_p(dname, yset)))):
            return xa_air_v_check_young_dsts(tail(dsts), opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Value " + (str(dname) + " carries young fact but is not provably young"))))
        else:
            return xa_air_v_check_young_dsts(tail(dsts), opstr, args, valtbl, inst_facts, yset, emit_p, fn_name, blk_name, src, errs)

# Recomputes provably young values through a block, killing at safepoints/arenas and birthing on small l.alloc.
def xa_air_v_step_young_insts(insts, i, n, yset, valtbl, hptrs, fn_map, priv_p, emit_p, fn_name, blk_name, errs):
    if (i >= n):
        return cons(yset, errs)
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        ifacts = xa_air_inst_facts(inst)
        src = xa_air_inst_src(inst)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        e1 = (
            errs
            if al_truthy(priv_p)
            else xa_air_v_check_wb_inst(inst, valtbl, hptrs, yset, emit_p, fn_name, blk_name, errs)
        )
        kills_y = al_or(
            xa_air_v_safepoint_op_p(inst, opstr, flags, fn_map, priv_p),
            lambda: (
                al_bool((not al_num_eq((flags & 96), 0))) or
                (al_equal(opstr, "h.arena.enter") or al_equal(opstr, "h.arena.exit"))
            )
        )
        y1 = ({} if al_truthy(kills_y) else yset)
        y2 = ((
            (
                lambda sz:
                    (
                        xa_sb_put(xa_air_v_dst_name(head(dsts)), True, y1)
                        if ((sz > 0) and (sz <= xa_air_young_max()) and al_num_eq((sz % 8), 0))
                        else y1
                    )
            )(xa_air_v_op_arg1(head(args)))
            if (pairp(dsts) and pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-i")))
            else y1
        ) if (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")) else ((
            xa_sb_put(xa_air_v_dst_name(head(dsts)), True, y1)
            if (pairp(dsts) and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("var")) and
                al_truthy(xa_sb_has_p(xa_air_v_op_arg1(head(args)), y1)))
            else y1
        ) if al_equal(opstr, "l.tag") else xa_air_v_set_del_dsts(dsts, y1)))
        e2 = xa_air_v_check_young_dsts(dsts, opstr, args, valtbl, ifacts, y2, emit_p, fn_name, blk_name, src, e1)
        return xa_air_v_step_young_insts(insts, al_wrap((i + 1)), n, y2, valtbl, hptrs, fn_map, priv_p, emit_p, fn_name, blk_name, e2)

# Propagates provably young membership from CFG edge arguments to successor block parameters.
def xa_air_v_young_edge_params(arg_ops, params, yout, m):
    if ((arg_ops is None) or (params is None)):
        return m
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) and
            al_truthy(xa_sb_has_p(xa_air_v_op_arg1(aop), yout))):
            return xa_air_v_young_edge_params(tail(arg_ops), tail(params), yout, xa_sb_put(pname, True, m))
        else:
            return xa_air_v_young_edge_params(tail(arg_ops), tail(params), yout, m)

# Computes the must-be-young set at block entry by intersecting incoming edges (emptying on handler edges).
def xa_air_v_young_meet_in(in_edges, bparams, yout_m, ordered_vars, acc, has_any):
    if (in_edges is None):
        if al_truthy(has_any):
            return acc
        else:
            return {}
    else:
        ed = head(in_edges)
        pred = head(ed)
        arg_ops = nth(1, ed)
        handler_p = nth(2, ed)
        ph = xa_sb_get(pred, yout_m)
        if (ph is None):
            return xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, acc, has_any)
        elif al_truthy(handler_p):
            return {}
        else:
            py = tail(ph)
            clean_py = xa_air_v_set_del_params(bparams, py)
            edge_y = xa_air_v_young_edge_params(arg_ops, bparams, py, clean_py)
            if (has_any is None):
                return xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, edge_y, True)
            else:
                return xa_air_v_young_meet_in(tail(in_edges), bparams, yout_m, ordered_vars, xa_air_v_set_inter(acc, edge_y, ordered_vars), True)

# Tests whether a block's instruction sequence contains any non-tail call instruction.
def xa_air_v_blk_has_catch_call_p(insts, i, n):
    if (i >= n):
        return None
    else:
        opstr = str(xa_air_inst_op(xa_air_v_inst_at(insts, i)))
        if al_truthy(xa_air_v_any_call_op_p(opstr)):
            return True
        else:
            return xa_air_v_blk_has_catch_call_p(insts, al_wrap((i + 1)), n)

# Forward must-analysis worklist computing provably young entry and exit sets across reachable blocks.
def xa_air_v_young_df_loop(wl, in_wl, blocks, succs_m, in_edges_m, yin_m, yout_m, valtbl, hptrs, fn_map, priv_p, ordered_vars):
    if (wl is None):
        return cons(yin_m, yout_m)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        blk = xa_air_v_blk_at(blocks, b)
        bparams = xa_air_blk_params(blk)
        new_yin = (
            {}
            if al_num_eq(b, 0)
            else (
                lambda ies:
                    xa_air_v_young_meet_in(ies, bparams, yout_m, ordered_vars, None, None)
            )(xa_sb_get_val(b, in_edges_m))
        )
        old_yin_h = xa_sb_get(b, yin_m)
        old_yout_h = xa_sb_get(b, yout_m)
        need_run = (
            al_bool((old_yout_h is None)) or
            (
                al_bool((old_yin_h is None)) or
                al_bool((not al_truthy(xa_air_v_set_eq_p(tail(old_yin_h), new_yin, ordered_vars))))
            )
        )
        if (need_run is None):
            return xa_air_v_young_df_loop(rem_wl, rem_iwl, blocks, succs_m, in_edges_m, yin_m, yout_m, valtbl, hptrs, fn_map, priv_p, ordered_vars)
        else:
            insts = xa_air_blk_insts(blk)
            sres = xa_air_v_step_young_insts(insts, 0, xa_air_v_ninsts(insts), new_yin, valtbl, hptrs, fn_map, priv_p, None, None, None, None)
            new_yout = head(sres)
            succs = xa_sb_get_val(b, succs_m)
            wp = (
                xa_air_v_wl_push_list(succs, rem_wl, rem_iwl)
                if ((old_yout_h is None) or
                    (not al_truthy(xa_air_v_set_eq_p(tail(old_yout_h), new_yout, ordered_vars))))
                else cons(rem_wl, rem_iwl)
            )
            return xa_air_v_young_df_loop(head(wp), tail(wp), blocks, succs_m, in_edges_m, xa_sb_put(b, new_yin, yin_m), xa_sb_put(b, new_yout, yout_m), valtbl, hptrs, fn_map, priv_p, ordered_vars)

# Rejects block parameters carrying a young fact that does not hold on all incoming paths.
def xa_air_v_check_young_blk_params(params, yin, valtbl, fn_name, blk_name, errs):
    if (params is None):
        return errs
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        pfacts = xa_air_v_param_facts(p)
        vfacts = xa_air_v_val_facts(nm, valtbl)
        has_y = al_or(xa_air_v_has_fact_p(pfacts, "young"), lambda: xa_air_v_has_fact_p(vfacts, "young"))
        if (al_truthy(has_y) and (not al_truthy(xa_sb_has_p(nm, yin)))):
            return xa_air_v_check_young_blk_params(tail(params), yin, valtbl, fn_name, blk_name, xa_air_v_push_err(errs, fn_name, blk_name, None, ("Parameter " + (str(nm) + " carries young fact but is not provably young on all paths"))))
        else:
            return xa_air_v_check_young_blk_params(tail(params), yin, valtbl, fn_name, blk_name, errs)

# Emits young-fact and write-barrier violations across all blocks using converged young entry sets.
def xa_air_v_young_emit_blks(blocks, b, nb, rpo_num, yin_m, valtbl, hptrs, fn_map, priv_p, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        yin = (
            {}
            if (not al_truthy(xa_sb_has_p(b, rpo_num)))
            else (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, yin_m))
        )
        e1 = xa_air_v_check_young_blk_params(xa_air_blk_params(blk), yin, valtbl, fn_name, bname, errs)
        insts = xa_air_blk_insts(blk)
        sres = xa_air_v_step_young_insts(insts, 0, xa_air_v_ninsts(insts), yin, valtbl, hptrs, fn_map, priv_p, True, fn_name, bname, e1)
        return xa_air_v_young_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, yin_m, valtbl, hptrs, fn_map, priv_p, fn_name, tail(sres))

# Runs the young recomputation dataflow pass and checks young facts and write-barrier invariants.
def xa_air_v_check_young_and_wb(fn, rpo, rpo_num, succs_m, in_edges_m, hptrs, fn_map, priv_p, ordered_vars, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    winit = xa_air_v_wl_init_loop(rpo, None, {})
    dfres = xa_air_v_young_df_loop(head(winit), tail(winit), blocks, succs_m, in_edges_m, {}, {}, valtbl, hptrs, fn_map, priv_p, ordered_vars)
    return xa_air_v_young_emit_blks(blocks, 0, nb, rpo_num, head(dfres), valtbl, hptrs, fn_map, priv_p, fn_name, errs)

# Reports Rule P1 violations when an instruction or terminator reads a raw ptr poisoned by a safepoint.
def xa_air_v_check_p1_vars(vars, poisoned, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (not al_truthy(xa_sb_has_p(vn, poisoned))):
            return xa_air_v_check_p1_vars(tail(vars), poisoned, emit_p, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_p1_vars(tail(vars), poisoned, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Rule P1 violation: ptr " + (str(vn) + " used after a safepoint"))))

# Reports Rule P1 violations when a live heap ptr is passed to a safepointing external or closure call.
def xa_air_v_check_p1_call_ptrs(vars, defd, emit_p, opstr, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (not al_truthy(xa_sb_has_p(vn, defd))):
            return xa_air_v_check_p1_call_ptrs(tail(vars), defd, emit_p, opstr, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_p1_call_ptrs(tail(vars), defd, emit_p, opstr, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Rule P1 violation: live heap ptr ", str(vn), " passed to safepointing ", opstr)))

# Marks all currently live ptr variables in defd as poisoned upon crossing a GC safepoint.
def xa_air_v_poison_all(keys, defd, poisoned):
    if (keys is None):
        return poisoned
    else:
        k = head(keys)
        if (not al_truthy(xa_sb_has_p(k, defd))):
            return xa_air_v_poison_all(tail(keys), defd, poisoned)
        else:
            return xa_air_v_poison_all(tail(keys), defd, xa_sb_put(k, True, poisoned))

# Records newly defined ptr-typed instruction destinations into the live defd set.
def xa_air_v_add_ptr_dsts(dsts, defd):
    if (dsts is None):
        return defd
    else:
        d = head(dsts)
        nd = (
            xa_sb_put(xa_air_v_dst_name(d), True, defd)
            if al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr"))
            else defd
        )
        return xa_air_v_add_ptr_dsts(tail(dsts), nd)

# Propagates safepoint poisoning to ptr destinations derived from already-poisoned operands.
def xa_air_v_poison_ptr_dsts(dsts, poisoned):
    if (dsts is None):
        return poisoned
    else:
        d = head(dsts)
        np = (
            xa_sb_put(xa_air_v_dst_name(d), True, poisoned)
            if al_truthy(xa_air_v_type_is_p(xa_air_v_dst_type(d), "ptr"))
            else poisoned
        )
        return xa_air_v_poison_ptr_dsts(tail(dsts), np)

# Rule P1 pseudo-root standing for every memory word that may hold a stored raw ptr: a safepoint poisons it like a
# live SSA ptr, and a ptr reloaded from memory afterwards inherits that poison ("(mem)" is never an AIR SSA name).
def xa_air_v_p1_mem_key():
    return "(mem)"

# True when a store or atomic writes a live SSA ptr (a member of `defd`) into memory.
def xa_air_v_p1_stores_ptr_p(opstr, args, defd):
    return (
        (
            lambda v:
                (xa_sb_has_p(xa_air_v_op_arg1(v), defd) if al_eq(xa_air_v_op_tag(v), sym("var")) else None)
        )(xa_air_v_last_arg(args))
        if al_truthy(xa_air_v_ptr_mem_store_op_p(opstr))
        else None
    )

# Abstractly executes Rule P1 across a block, poisoning raw ptrs at safepoints and snapshotting catch edges.
def xa_air_v_step_p1_insts(insts, i, n, rstk, defd, poisoned, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, errs, handler_states):
    if (i >= n):
        return [rstk, defd, poisoned, errs, handler_states]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        ivars = xa_air_v_inst_vars(inst)
        e1 = xa_air_v_check_p1_vars(ivars, poisoned, emit_p, fn_name, blk_name, src, errs)
        sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p)
        is_call = xa_air_v_any_call_op_p(opstr)
        callee_known = (
            (
                lambda cn:
                    (xa_sb_has_p(cn, fn_map) if (not (cn is None)) else None)
            )(xa_air_v_callee_name(args))
            if (al_equal(opstr, "call") or al_equal(opstr, "call.u"))
            else None
        )
        e2 = (
            xa_air_v_check_p1_call_ptrs(ivars, defd, emit_p, opstr, fn_name, blk_name, src, e1)
            if (al_truthy(sp_p) and al_truthy(is_call) and (callee_known is None))
            else e1
        )
        p1 = (
            (
                poisoned
                if ((defd is None) or al_num_eq(al_len(defd), 0))
                else xa_air_v_poison_all(map_keys(defd), defd, poisoned)
            )
            if al_truthy(sp_p)
            else poisoned
        )
        p2 = xa_air_v_set_del_dsts(dsts, p1)
        defd_base = ({} if al_truthy(sp_p) else defd)
        d0 = xa_air_v_add_ptr_dsts(dsts, defd_base)
        d1 = (
            xa_sb_put(xa_air_v_p1_mem_key(), True, d0)
            if al_truthy(xa_air_v_p1_stores_ptr_p(opstr, args, defd))
            else d0
        )
        p3 = (
            xa_air_v_poison_ptr_dsts(dsts, p2)
            if (al_truthy(xa_air_v_args_any_in_map_p(args, poisoned)) or
                (al_truthy(xa_air_v_ptr_mem_load_op_p(opstr)) and
                    al_truthy(xa_sb_has_p(xa_air_v_p1_mem_key(), poisoned))))
            else p2
        )
        cf = xa_air_v_stack_catch_frame(rstk)
        is_ce = (al_bool((not al_num_eq((flags & 128), 0))) or al_equal(opstr, "h.catch.enter"))
        need_hs = (
            is_ce
            if al_truthy(is_ce)
            else ((is_call if (not (nth(1, cf) is None)) else None) if (not (cf is None)) else None)
        )
        p3_catch = (
            (
                p3
                if ((d1 is None) or al_num_eq(al_len(d1), 0))
                else xa_air_v_poison_all(map_keys(d1), d1, p3)
            )
            if al_truthy(need_hs)
            else p3
        )
        hs1 = (
            (lambda hid: cons([[[hid, None, True]], d1, p3_catch], handler_states))(nth(1, cf))
            if ((not (cf is None)) and (not (nth(1, cf) is None)) and al_truthy(is_call))
            else handler_states
        )
        if al_truthy(is_ce):
            hes = xa_air_v_inst_handler_edges_args(args, blkidx, None)
            hid = (head(head(hes)) if pairp(hes) else None)
            hs2 = cons([hes, d1, p3_catch], hs1)
            nr = cons([sym("catch"), hid, 0, 0], rstk)
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs2)
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            nr = (
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            )
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, cons(sym("arena"), rstk), d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            nr = (tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk)
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, nr, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)
        else:
            return xa_air_v_step_p1_insts(insts, al_wrap((i + 1)), n, rstk, d1, p3, fn_map, priv_p, ordered_vars, blkidx, emit_p, fn_name, blk_name, e2, hs1)

# Transfers live and poisoned ptr status from CFG edge arguments to successor block parameters.
def xa_air_v_p1_edge_params(arg_ops, params, dout, pout, dacc, pacc):
    if ((arg_ops is None) or (params is None)):
        return cons(dacc, pacc)
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            anm = xa_air_v_op_arg1(aop)
            d2 = (dacc if (not al_truthy(xa_sb_has_p(anm, dout))) else xa_sb_put(pname, True, dacc))
            p2 = (pacc if (not al_truthy(xa_sb_has_p(anm, pout))) else xa_sb_put(pname, True, pacc))
            return xa_air_v_p1_edge_params(tail(arg_ops), tail(params), dout, pout, d2, p2)
        else:
            return xa_air_v_p1_edge_params(tail(arg_ops), tail(params), dout, pout, dacc, pacc)

# Propagates Rule P1 defd and poisoned sets along outgoing CFG edges, enqueuing successors on growth.
def xa_air_v_p1_prop_edges(edges, dout, pout, blocks, din_m, pin_m, wl, in_wl, ordered_vars):
    if (edges is None):
        return [din_m, pin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tblk = xa_air_v_blk_at(blocks, tb)
        tparams = xa_air_blk_params(tblk)
        dclean = xa_air_v_set_del_params(tparams, dout)
        pclean = xa_air_v_set_del_params(tparams, pout)
        ep = xa_air_v_p1_edge_params(arg_ops, tparams, dout, pout, dclean, pclean)
        edge_d = head(ep)
        edge_p = tail(ep)
        old_dh = xa_sb_get(tb, din_m)
        old_ph = xa_sb_get(tb, pin_m)
        seen_p = al_bool((not (old_dh is None)))
        new_d = (edge_d if (seen_p is None) else xa_air_v_set_union(tail(old_dh), edge_d, ordered_vars))
        new_p = (edge_p if (seen_p is None) else xa_air_v_set_union(tail(old_ph), edge_p, ordered_vars))
        changed = (
            True
            if (seen_p is None)
            else al_or(
                xa_air_v_set_grew_p(tail(old_dh), new_d),
                lambda: xa_air_v_set_grew_p(tail(old_ph), new_p)
            )
        )
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_p1_prop_edges(tail(edges), dout, pout, blocks, xa_sb_put(tb, new_d, din_m), xa_sb_put(tb, new_p, pin_m), head(wp), tail(wp), ordered_vars)

# Propagates mid-block catch/call Rule P1 states (with live ptrs poisoned) to handler targets.
def xa_air_v_p1_prop_handlers(hstates, blkidx, blocks, din_m, pin_m, wl, in_wl, ordered_vars):
    if (hstates is None):
        return [din_m, pin_m, wl, in_wl]
    else:
        hs = head(hstates)
        raw = head(hs)
        hedges = (
            raw
            if (pairp(raw) and pairp(head(raw)) and numberp(head(head(raw))))
            else xa_air_v_inst_handler_edges_args(raw, blkidx, None)
        )
        res = xa_air_v_p1_prop_edges(hedges, nth(1, hs), nth(2, hs), blocks, din_m, pin_m, wl, in_wl, ordered_vars)
        return xa_air_v_p1_prop_handlers(tail(hstates), blkidx, blocks, head(res), nth(1, res), nth(2, res), nth(3, res), ordered_vars)

# Forward fixpoint dataflow computing live and safepoint-poisoned ptr sets across reachable blocks.
def xa_air_v_p1_df_loop(wl, in_wl, blocks, blkidx, rstack_m, din_m, pin_m, fn_map, priv_p, ordered_vars):
    if (wl is None):
        return cons(din_m, pin_m)
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        di = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, din_m))
        pi = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, pin_m))
        sres = xa_air_v_step_p1_insts(insts, 0, xa_air_v_ninsts(insts), rstk, di, pi, fn_map, priv_p, ordered_vars, blkidx, None, None, None, None, None)
        orstk = head(sres)
        dout = nth(1, sres)
        pout = nth(2, sres)
        hstates0 = nth(4, sres)
        term = xa_air_blk_term(blk)
        cf = xa_air_v_stack_catch_frame(orstk)
        hstates = (
            (
                lambda dkeys:
                    cons([[[nth(1, cf), None, True]], dout, xa_air_v_poison_all(dkeys, dout, pout)], hstates0)
            )((None if ((dout is None) or al_num_eq(al_len(dout), 0)) else map_keys(dout)))
            if ((not (term is None)) and
                (not (cf is None)) and
                (not (nth(1, cf) is None)) and
                al_equal(str(xa_air_term_op(term)), "h.catch-ret"))
            else hstates0
        )
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        r1 = xa_air_v_p1_prop_edges(tedges, dout, pout, blocks, din_m, pin_m, rem_wl, rem_iwl, ordered_vars)
        r2 = xa_air_v_p1_prop_handlers(hstates, blkidx, blocks, head(r1), nth(1, r1), nth(2, r1), nth(3, r1), ordered_vars)
        return xa_air_v_p1_df_loop(nth(2, r2), nth(3, r2), blocks, blkidx, rstack_m, head(r2), nth(1, r2), fn_map, priv_p, ordered_vars)

# Determines whether a tailcall terminator may trigger GC, honoring callee effects and privileged nogc.
def xa_air_v_tailcall_safepoint_p(term, fn_map, priv_p):
    opstr = str(xa_air_term_op(term))
    args = xa_air_term_args(term)
    attrs = xa_air_term_attrs(term)
    if (al_equal(opstr, "tailcall") or al_equal(opstr, "tailcall.u")):
        cname = xa_air_v_callee_name(args)
        if (cname is None):
            return True
        else:
            callee = xa_sb_get_val(cname, fn_map)
            if (callee is None):
                return True
            else:
                ceff = xa_air_fn_effects(callee)
                if (ceff is None):
                    return None
                else:
                    return al_bool((not al_num_eq((ceff & 28), 0)))
    elif al_equal(opstr, "tailcall.clo"):
        return True
    elif al_equal(opstr, "tailcall.rt"):
        ng = xa_air_v_get_attr(attrs, "nogc")
        aeres = xa_air_v_attr_eff_mask(attrs, 0, None)
        if (al_truthy(priv_p) and
            (not (ng is None)) and
            (not (tail(ng) is None)) and
            al_num_eq((tail(aeres) & 28), 0)):
            return None
        else:
            return True
    else:
        return None

# Emits final Rule P1 diagnostics for instructions and terminators across all blocks.
def xa_air_v_p1_emit_blks(blocks, b, nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        reach = xa_sb_has_p(b, rpo_num)
        di = ((lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, din_m)) if al_truthy(reach) else {})
        pi = ((lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, pin_m)) if al_truthy(reach) else {})
        sres = xa_air_v_step_p1_insts(insts, 0, xa_air_v_ninsts(insts), rstk, di, pi, fn_map, priv_p, ordered_vars, blkidx, True, fn_name, bname, errs, None)
        dout = nth(1, sres)
        pout = nth(2, sres)
        e1 = nth(3, sres)
        term = xa_air_blk_term(blk)
        if (term is None):
            return xa_air_v_p1_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, e1)
        else:
            tvars = xa_air_v_term_vars(term)
            e2 = xa_air_v_check_p1_vars(tvars, pout, True, fn_name, bname, xa_air_term_src(term), e1)
            tc_op = str(xa_air_term_op(term))
            tc_known = (
                (
                    lambda cn:
                        (xa_sb_has_p(cn, fn_map) if (not (cn is None)) else None)
                )(xa_air_v_callee_name(xa_air_term_args(term)))
                if (al_equal(tc_op, "tailcall") or al_equal(tc_op, "tailcall.u"))
                else None
            )
            e3 = (
                xa_air_v_check_p1_call_ptrs(tvars, dout, True, tc_op, fn_name, bname, xa_air_term_src(term), e2)
                if ((tc_known is None) and al_truthy(xa_air_v_tailcall_safepoint_p(term, fn_map, priv_p)))
                else e2
            )
            return xa_air_v_p1_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, din_m, pin_m, blkidx, fn_map, priv_p, ordered_vars, fn_name, e3)

# Maps a numeric heap header kind byte (8, 16, 24, 32, 48, or default) to its 3-bit runtime pointer tag.
def xa_air_v_hdr_kind_tag(kind):
    if al_num_eq(kind, 8):
        return 1
    elif al_num_eq(kind, 16):
        return 2
    elif al_num_eq(kind, 24):
        return 3
    elif al_num_eq(kind, 32):
        return 4
    elif al_num_eq(kind, 48):
        return 6
    else:
        return 5

# Validates that an allocation header's low kind byte matches a defined heap object kind.
def xa_air_v_hdr_kind_valid_p(kind):
    return (
        al_bool(al_num_eq(kind, 8)) or
        (
            al_bool(al_num_eq(kind, 16)) or
            (
                al_bool(al_num_eq(kind, 24)) or
                (
                    al_bool(al_num_eq(kind, 32)) or
                    (
                        al_bool(al_num_eq(kind, 40)) or
                        (
                            al_bool(al_num_eq(kind, 48)) or
                            (
                                al_bool(al_num_eq(kind, 56)) or
                                (
                                    al_bool(al_num_eq(kind, 72)) or
                                    (
                                        al_bool(al_num_eq(kind, 88)) or
                                        (
                                            al_bool(al_num_eq(kind, 104)) or
                                            (
                                                al_bool(al_num_eq(kind, 120)) or
                                                (
                                                    al_bool(al_num_eq(kind, 136)) or
                                                    (
                                                        al_bool(al_num_eq(kind, 152)) or
                                                        (
                                                            al_bool(al_num_eq(kind, 168)) or
                                                            (
                                                                al_bool(al_num_eq(kind, 176)) or
                                                                (
                                                                    al_bool(al_num_eq(kind, 184)) or
                                                                    (
                                                                        al_bool(al_num_eq(kind, 200)) or
                                                                        (
                                                                            al_bool(al_num_eq(kind, 216)) or
                                                                            (
                                                                                al_bool(al_num_eq(kind, 208)) or
                                                                                (al_bool(al_num_eq(kind, 232)) or al_bool(al_num_eq(kind, 248)))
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
                    )
                )
            )
        )
    )

# Identifies heap object header kinds that contain at least one GC-traced `val` field.
def xa_air_v_hdr_kind_has_val_p(kind):
    return (
        al_bool(al_num_eq(kind, 8)) or
        (
            al_bool(al_num_eq(kind, 24)) or
            (
                al_bool(al_num_eq(kind, 32)) or
                (
                    al_bool(al_num_eq(kind, 40)) or
                    (
                        al_bool(al_num_eq(kind, 104)) or
                        (
                            al_bool(al_num_eq(kind, 120)) or
                            (
                                al_bool(al_num_eq(kind, 152)) or
                                (
                                    al_bool(al_num_eq(kind, 168)) or
                                    (
                                        al_bool(al_num_eq(kind, 176)) or
                                        (al_bool(al_num_eq(kind, 200)) or al_bool(al_num_eq(kind, 232)))
                                    )
                                )
                            )
                        )
                    )
                )
            )
        )
    )

# Validates that an allocation byte size satisfies the exact or minimum size rule for a heap header kind.
def xa_air_v_hdr_kind_size_ok_p(kind, sz):
    if al_num_eq(kind, 8):
        return al_bool(al_num_eq(sz, 24))
    elif (al_num_eq(kind, 40) or al_num_eq(kind, 72) or al_num_eq(kind, 216)):
        return al_bool(al_num_eq(sz, 16))
    elif (al_num_eq(kind, 168) or al_num_eq(kind, 176)):
        return al_bool(al_num_eq(sz, 24))
    elif (al_num_eq(kind, 24) or al_num_eq(kind, 200)):
        return al_bool(al_num_eq(sz, 32))
    elif al_num_eq(kind, 48):
        return al_bool((sz >= 24))
    elif al_num_eq(kind, 32):
        return al_bool((sz >= 40))
    elif al_num_eq(kind, 208):
        return al_bool((sz >= 56))
    elif (al_num_eq(kind, 16) or
        al_num_eq(kind, 56) or
        al_num_eq(kind, 88) or
        al_num_eq(kind, 104) or
        al_num_eq(kind, 120) or
        al_num_eq(kind, 136) or
        al_num_eq(kind, 152) or
        al_num_eq(kind, 184) or
        al_num_eq(kind, 232) or
        al_num_eq(kind, 248)):
        return al_bool((sz >= 16))
    else:
        return None

# Identifies internal runtime header kinds whose allocation is restricted to privileged modules.
def xa_air_v_hdr_kind_priv_alloc_p(kind):
    return (
        al_bool(al_num_eq(kind, 24)) or
        (
            al_bool(al_num_eq(kind, 32)) or
            (
                al_bool(al_num_eq(kind, 168)) or
                (
                    al_bool(al_num_eq(kind, 176)) or
                    (
                        al_bool(al_num_eq(kind, 200)) or
                        (al_bool(al_num_eq(kind, 208)) or al_bool(al_num_eq(kind, 232)))
                    )
                )
            )
        )
    )

# Identifies header kinds with non-`val` payload fields that cannot be initialized solely via `l.alloc.fill`.
def xa_air_v_hdr_kind_no_fill_p(kind):
    return al_or(
        xa_air_v_hdr_kind_priv_alloc_p(kind),
        lambda: (al_bool(al_num_eq(kind, 120)) or al_bool(al_num_eq(kind, 152)))
    )

# Checks whether a byte range `[off, off + width)` overlaps any GC-traced `val` field for a header kind and size.
def xa_air_v_hdr_range_hits_val_p(kind, hsz, off, width):
    end = (off + width)
    if al_num_eq(kind, 8):
        return (al_bool((off < 24)) and al_bool((end > 8)))
    elif (al_num_eq(kind, 24) or
        al_num_eq(kind, 40) or
        al_num_eq(kind, 120) or
        al_num_eq(kind, 152) or
        al_num_eq(kind, 176) or
        al_num_eq(kind, 200)):
        return (al_bool((off < 16)) and al_bool((end > 8)))
    elif al_num_eq(kind, 168):
        return (al_bool((off < 24)) and al_bool((end > 16)))
    elif al_num_eq(kind, 32):
        return (al_bool((off < hsz)) and al_bool((end > 32)))
    elif (al_num_eq(kind, 104) or al_num_eq(kind, 232)):
        return (al_bool((off < hsz)) and al_bool((end > 16)))
    else:
        return None

# Extracts the destination base-pointer operand from bulk, indexed, vector, or atomic write ops, or nil.
def xa_air_v_write_base_op(opstr, args):
    if (al_equal(opstr, "l.memset") or al_equal(opstr, "l.memcpy")):
        if pairp(args):
            return head(args)
        else:
            return None
    elif (al_equal(opstr, "l.storex") or
        al_equal(opstr, "v.store") or
        al_equal(opstr, "l.cas") or
        al_equal(opstr, "l.xadd") or
        al_equal(opstr, "l.xchg")):
        rem = (tail(args) if (pairp(args) and al_eq(xa_air_v_op_tag(head(args)), sym("imm-type"))) else args)
        if pairp(rem):
            return head(rem)
        else:
            return None
    else:
        return None

# Generates an 8-byte-stepped list of field byte offsets up to a size limit for init checking.
def xa_air_v_seq_offs(off, lim, acc):
    if (off >= lim):
        return reverse(acc)
    else:
        return xa_air_v_seq_offs(al_wrap((off + 8)), lim, cons(off, acc))

# Computes required val field offsets to initialize before l.tag (or fill-only for large variable objects).
def xa_air_v_req_init_offsets(hdr):
    if ((hdr is None) or (not numberp(hdr)) or (hdr < 0) or (not al_num_eq((hdr % 8), 0))):
        return None
    else:
        kind = (hdr % 256)
        sz = al_div((hdr - (hdr % 256)), 256)
        if al_num_eq(kind, 8):
            return [8, 16]
        elif al_num_eq(kind, 24):
            return [8]
        elif al_num_eq(kind, 40):
            return [8]
        elif al_num_eq(kind, 120):
            return [8]
        elif al_num_eq(kind, 152):
            return [8]
        elif al_num_eq(kind, 168):
            return [16]
        elif al_num_eq(kind, 176):
            return [8]
        elif al_num_eq(kind, 200):
            return [8]
        elif al_num_eq(kind, 32):
            if (sz > 4096):
                return [sym("fill-only")]
            elif (sz >= 40):
                return xa_air_v_seq_offs(32, sz, None)
            else:
                return None
        elif (al_num_eq(kind, 104) or al_num_eq(kind, 232)):
            if (sz > 4096):
                return [sym("fill-only")]
            elif (sz >= 24):
                return xa_air_v_seq_offs(16, sz, None)
            else:
                return None
        else:
            return None

# Verifies that every required val field offset of an l.alloc pointer was initialized before l.tag.
def xa_air_v_check_req_offs(req, wmap, any_p, pname, fn_name, blk_name, src, errs):
    if (al_truthy(any_p) or (req is None)):
        return errs
    elif al_eq(head(req), sym("fill-only")):
        return xa_air_v_push_err(errs, fn_name, blk_name, src, ("Large variable-size val allocation " + (str(pname) + " requires l.alloc.fill before l.tag")))
    else:
        off = head(req)
        if (not al_truthy(xa_sb_has_p(off, wmap))):
            return xa_air_v_check_req_offs(tail(req), wmap, any_p, pname, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                "l.alloc ptr ",
                str(pname),
                " missing val l.store init at offset ",
                xa_cat3(str(off), " before l.tag", "")
            )))
        else:
            return xa_air_v_check_req_offs(tail(req), wmap, any_p, pname, fn_name, blk_name, src, errs)

# Emits diagnostics for any l.alloc pointers left untagged at a safepoint, catch edge, or exit.
def xa_air_v_emit_untagged_errs(keys, untagged, msg_sfx, fn_name, blk_name, src, errs):
    if (keys is None):
        return errs
    else:
        k = head(keys)
        if (not al_truthy(xa_sb_has_p(k, untagged))):
            return xa_air_v_emit_untagged_errs(tail(keys), untagged, msg_sfx, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_emit_untagged_errs(tail(keys), untagged, msg_sfx, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat3("l.alloc result ", str(k), msg_sfx)))

# Validates constant l.alloc/l.alloc.fill size alignment, header kind validity, and header/size agreement.
def xa_air_v_check_alloc_imm_args(opstr, args, valtbl, data_map, priv_p, fn_name, blk_name, src, errs):
    a0 = (nth(0, args) if pairp(args) else None)
    a1 = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
    a2 = (nth(2, args) if (pairp(args) and pairp(tail(args)) and pairp(tail(tail(args)))) else None)
    is_fill = al_equal(opstr, "l.alloc.fill")
    fill_val_p = (xa_air_v_op_is_val_p(a2, valtbl, data_map) if al_truthy(is_fill) else None)
    has_sz = al_eq(xa_air_v_op_tag(a0), sym("imm-i"))
    sz = (xa_air_v_op_arg1(a0) if al_truthy(has_sz) else None)
    e1 = (
        xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " constant size must be >= 8 and 8-byte aligned"))
        if (al_truthy(has_sz) and ((sz < 8) or (not al_num_eq((sz % 8), 0))))
        else errs
    )
    has_hdr = al_eq(xa_air_v_op_tag(a1), sym("imm-i"))
    hdr = (xa_air_v_op_arg1(a1) if al_truthy(has_hdr) else None)
    if (has_hdr is None):
        if (priv_p is None):
            return xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " requires constant header in unprivileged mode"))
        else:
            return e1
    elif ((hdr < 0) or (not al_num_eq((hdr % 8), 0))):
        return xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + " constant header must be >= 0 and multiple of 8"))
    else:
        kind = (hdr % 256)
        hsz = al_div((hdr - kind), 256)
        ea = (
            e1
            if al_truthy(xa_air_v_hdr_kind_valid_p(kind))
            else xa_air_v_push_err(e1, fn_name, blk_name, src, (opstr + (" unknown header kind " + str(kind))))
        )
        ea2 = (
            xa_air_v_push_err(ea, fn_name, blk_name, src, xa_cat4(opstr, " header kind ", str(kind), (" invalid size " + str(hsz))))
            if (al_truthy(xa_air_v_hdr_kind_valid_p(kind)) and
                (not al_truthy(xa_air_v_hdr_kind_size_ok_p(kind, hsz))))
            else ea
        )
        eb = (xa_air_v_push_err(ea2, fn_name, blk_name, src, xa_cat4(opstr, " header size ", str(hsz), (" does not match alloc size " + str(sz)))) if (al_truthy(has_sz) and (not al_num_eq(hsz, sz))) else (xa_air_v_push_err(ea2, fn_name, blk_name, src, (opstr + " with constant header requires matching constant size")) if ((has_sz is None) and (priv_p is None)) else ea2))
        ec = (xa_air_v_push_err(eb, fn_name, blk_name, src, xa_cat4(opstr, " on header kind ", str(kind), " requires privileged module")) if ((priv_p is None) and al_truthy(xa_air_v_hdr_kind_priv_alloc_p(kind))) else (xa_air_v_push_err(eb, fn_name, blk_name, src, ("l.alloc.fill not allowed on mixed-layout header kind " + str(kind))) if ((priv_p is None) and al_truthy(is_fill) and al_truthy(xa_air_v_hdr_kind_no_fill_p(kind))) else eb))
        if (al_truthy(is_fill) and
            (not al_truthy(fill_val_p)) and
            (al_truthy(xa_air_v_hdr_kind_has_val_p(kind)) or (not (xa_air_v_req_init_offsets(hdr) is None)))):
            return xa_air_v_push_err(ec, fn_name, blk_name, src, ("l.alloc.fill on GC-scanned header kind " + (str(kind) + " requires tagged val fill operand")))
        elif ((priv_p is None) and
            al_truthy(is_fill) and
            al_truthy(fill_val_p) and
            (not al_truthy(xa_air_v_hdr_kind_has_val_p(kind)))):
            return xa_air_v_push_err(ec, fn_name, blk_name, src, ("l.alloc.fill with tagged val fill not allowed on raw header kind " + str(kind)))
        else:
            return ec

# Validates writes to an untagged unprivileged allocation before `l.tag`, blocking header/OOB/raw-into-val stores.
def xa_air_v_check_untagged_store(opstr, args, st, valtbl, data_map, priv_p, fn_name, blk_name, src, emit_p, errs):
    mops = xa_air_v_mem_operands(args)
    mty = nth(0, mops)
    off_op = nth(2, mops)
    val_op = nth(3, mops)
    vty = xa_air_v_op_type(val_op, valtbl)
    val_store_ok = (
        xa_air_v_op_is_val_p(val_op, valtbl, data_map)
        if al_truthy((
            True
            if al_equal(opstr, "l.store.wb")
            else (True if (mty is None) else xa_air_v_type_is_p(mty, "val"))
        ))
        else None
    )
    hdr = head(st)
    wmap = nth(1, st)
    pref = nth(2, st)
    has_hdr = (numberp(hdr) and (al_bool((hdr >= 0)) and al_bool(al_num_eq((hdr % 8), 0))))
    kind = ((hdr % 256) if al_truthy(has_hdr) else -1)
    hsz = (al_div((hdr - kind), 256) if al_truthy(has_hdr) else 0)
    tb = (xa_air_type_bytes(mty) if (not (mty is None)) else (xa_air_type_bytes(vty) if (not (vty is None)) else 8))
    sw = (tb if (tb > 0) else 8)
    if (not al_eq(xa_air_v_op_tag(off_op), sym("imm-i"))):
        e1 = (
            xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " to untagged l.alloc ptr requires constant offset"))
            if (al_truthy(emit_p) and (priv_p is None))
            else errs
        )
        return cons(st, e1)
    else:
        off = xa_air_v_op_arg1(off_op)
        if ((priv_p is None) and al_truthy(has_hdr) and ((off < 8) or ((off + sw) > hsz))):
            e1 = (
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(opstr, " to untagged l.alloc ptr offset ", str(off), " out of payload bounds"))
                if al_truthy(emit_p)
                else errs
            )
            return cons(st, e1)
        elif (al_truthy(has_hdr) and al_truthy(xa_air_v_hdr_range_hits_val_p(kind, hsz, off, sw))):
            if (al_truthy(val_store_ok) and al_num_eq(sw, 8) and al_num_eq((off % 8), 0)):
                return cons([hdr, xa_sb_put(off, True, wmap), pref], errs)
            else:
                e1 = (
                    xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4(
                        opstr,
                        " non-val or unaligned write to GC-scanned offset ",
                        str(off),
                        " of untagged l.alloc ptr"
                    ))
                    if (al_truthy(emit_p) and (priv_p is None))
                    else errs
                )
                return cons([hdr, xa_air_v_set_del(off, wmap), pref], e1)
        elif ((priv_p is None) and al_truthy(has_hdr) and al_num_eq(kind, 104) and (off < 16)):
            if (al_num_eq(off, 8) and
                al_num_eq(sw, 8) and
                al_truthy(xa_air_v_type_is_p(vty, "i64")) and
                al_eq(xa_air_v_op_tag(val_op), sym("imm-i")) and
                (xa_air_v_op_arg1(val_op) >= 0) and
                (xa_air_v_op_arg1(val_op) <= al_div((hsz - 16), 8))):
                return cons([hdr, xa_sb_put(sym("vec-len-ok"), True, wmap), pref], errs)
            else:
                e1 = (
                    xa_air_v_push_err(errs, fn_name, blk_name, src, (opstr + " to untagged vec length at offset 8 must be constant i64 in 0..(sz-16)/8"))
                    if al_truthy(emit_p)
                    else errs
                )
                return cons([hdr, xa_air_v_set_del(sym("vec-len-ok"), wmap), pref], e1)
        elif al_truthy(val_store_ok):
            return cons([hdr, xa_sb_put(off, True, wmap), pref], errs)
        else:
            return cons(st, errs)

# Steps through one block tracking untagged `l.alloc` pointers and checking pre-`l.tag` init and safepoint safety.
def xa_air_v_step_alloc_insts(insts, i, n, rstk, untagged, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, errs):
    if (i >= n):
        return [rstk, untagged, errs]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        sp_p = xa_air_v_is_safepoint_p(inst, fn_map, priv_p)
        if (al_equal(opstr, "l.alloc") or al_equal(opstr, "l.alloc.fill")):
            e0 = (
                xa_air_v_check_alloc_imm_args(opstr, args, valtbl, data_map, priv_p, fn_name, blk_name, src, errs)
                if al_truthy(emit_p)
                else errs
            )
            e1 = (
                xa_air_v_emit_untagged_errs(ordered_vars, untagged, " not tagged with l.tag before safepoint", fn_name, blk_name, src, e0)
                if (al_truthy(emit_p) and (al_len(untagged) > 0))
                else e0
            )
            u1 = ({} if al_truthy(sp_p) else untagged)
            hdr = (
                xa_air_v_op_arg1(nth(1, args))
                if (pairp(args) and pairp(tail(args)) and al_eq(xa_air_v_op_tag(nth(1, args)), sym("imm-i")))
                else None
            )
            prefilled = (
                (
                    (
                        (xa_air_v_op_is_val_p(nth(2, args), valtbl, data_map) if pairp(tail(tail(args))) else None)
                        if pairp(tail(args))
                        else None
                    )
                    if pairp(args)
                    else None
                )
                if al_equal(opstr, "l.alloc.fill")
                else None
            )
            u2 = (xa_sb_put(xa_air_v_dst_name(head(dsts)), [hdr, {}, prefilled], u1) if pairp(dsts) else u1)
            return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u2, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)
        elif (al_equal(opstr, "l.store") or
            al_equal(opstr, "l.store.rel") or
            al_equal(opstr, "l.store.sc") or
            al_equal(opstr, "l.store.wb")):
            mops = xa_air_v_mem_operands(args)
            base_op = nth(1, mops)
            bnm = (xa_air_v_op_arg1(base_op) if al_eq(xa_air_v_op_tag(base_op), sym("var")) else None)
            st = (None if (bnm is None) else xa_sb_get_val(bnm, untagged))
            if (st is None):
                return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, untagged, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, errs)
            else:
                sr = xa_air_v_check_untagged_store(opstr, args, st, valtbl, data_map, priv_p, fn_name, blk_name, src, emit_p, errs)
                u1 = xa_sb_put(bnm, head(sr), untagged)
                return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, tail(sr))
        elif al_equal(opstr, "l.tag"):
            p_op = (head(args) if pairp(args) else None)
            t_op = (nth(1, args) if (pairp(args) and pairp(tail(args))) else None)
            pname = (xa_air_v_op_arg1(p_op) if al_eq(xa_air_v_op_tag(p_op), sym("var")) else None)
            st = (None if (pname is None) else xa_sb_get_val(pname, untagged))
            e1 = (
                errs
                if ((emit_p is None) or (st is None))
                else (
                    lambda hdr:
                        (
                            lambda e_tag:
                                (
                                    lambda e_vlen:
                                        (
                                            lambda req:
                                                xa_air_v_check_req_offs(req, nth(1, st), nth(2, st), pname, fn_name, blk_name, src, e_vlen)
                                        )((None if al_truthy(nth(2, st)) else xa_air_v_req_init_offsets(hdr)))
                                )((
                                        xa_air_v_push_err(e_tag, fn_name, blk_name, src, ("vec allocation " + (str(pname) + " missing valid i64 length store at offset 8 before l.tag")))
                                        if ((priv_p is None) and
                                            numberp(hdr) and
                                            (hdr >= 0) and
                                            al_num_eq((hdr % 8), 0) and
                                            al_num_eq((hdr % 256), 104) and
                                            (not al_truthy(xa_sb_has_p(sym("vec-len-ok"), nth(1, st)))))
                                        else e_tag
                                    ))
                        )((
                                (
                                    lambda kind:
                                        (
                                            lambda exp_tg:
                                                (
                                                    lambda got_tg:
                                                        (
                                                            errs
                                                            if al_num_eq(got_tg, exp_tg)
                                                            else xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat5(
                                                                "l.tag tag ",
                                                                str(got_tg),
                                                                " does not match header kind ",
                                                                str(kind),
                                                                (" (expected " + (str(exp_tg) + ")"))
                                                            ))
                                                        )
                                                )(xa_air_v_op_arg1(t_op))
                                        )(xa_air_v_hdr_kind_tag(kind))
                                )((hdr % 256))
                                if (numberp(hdr) and
                                    (hdr >= 0) and
                                    al_num_eq((hdr % 8), 0) and
                                    al_eq(xa_air_v_op_tag(t_op), sym("imm-i")))
                                else errs
                            ))
                )(head(st))
            )
            u1 = (untagged if (pname is None) else xa_air_v_set_del(pname, untagged))
            return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, rstk, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)
        else:
            wbase = (xa_air_v_write_base_op(opstr, args) if (al_truthy(emit_p) and (priv_p is None)) else None)
            e0 = (
                xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat3("Illegal ", opstr, " on untagged l.alloc ptr before l.tag"))
                if ((not (wbase is None)) and
                    al_eq(xa_air_v_op_tag(wbase), sym("var")) and
                    al_truthy(xa_sb_has_p(xa_air_v_op_arg1(wbase), untagged)))
                else errs
            )
            is_ce = (al_bool((not al_num_eq((flags & 128), 0))) or al_equal(opstr, "h.catch.enter"))
            in_catch = al_bool((not (xa_air_v_stack_catch_frame(rstk) is None)))
            is_catch_call = (xa_air_v_any_call_op_p(opstr) if al_truthy(in_catch) else None)
            e1 = (
                xa_air_v_emit_untagged_errs(ordered_vars, untagged, (
                    " not tagged with l.tag before catch handler edge"
                    if (al_truthy(is_ce) or al_truthy(is_catch_call))
                    else " not tagged with l.tag before safepoint"
                ), fn_name, blk_name, src, e0)
                if (al_truthy(emit_p) and
                    (al_truthy(sp_p) or al_truthy(is_ce) or al_truthy(is_catch_call)) and
                    (al_len(untagged) > 0))
                else e0
            )
            nr = (cons([sym("catch"), None, 0, 0], rstk) if al_truthy(is_ce) else ((
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            ) if ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")) else (cons(sym("arena"), rstk) if ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")) else ((tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk) if ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")) else rstk))))
            u1 = ({} if al_truthy(sp_p) else xa_air_v_set_del_dsts(dsts, untagged))
            return xa_air_v_step_alloc_insts(insts, al_wrap((i + 1)), n, nr, u1, valtbl, data_map, fn_map, priv_p, ordered_vars, emit_p, fn_name, blk_name, e1)

# Intersects two initialized-offset maps so only offsets written on all incoming paths stay proven.
def xa_air_v_alloc_merge_wmap_loop(offs, w1, w2, acc):
    if (offs is None):
        return acc
    else:
        off = head(offs)
        if (al_truthy(xa_sb_has_p(off, w1)) and al_truthy(xa_sb_has_p(off, w2))):
            return xa_air_v_alloc_merge_wmap_loop(tail(offs), w1, w2, xa_sb_put(off, True, acc))
        else:
            return xa_air_v_alloc_merge_wmap_loop(tail(offs), w1, w2, acc)

# Tests equality between two initialized-offset sets for allocation dataflow convergence.
def xa_air_v_alloc_wmap_eq_p(w1, w2):
    n1 = al_len(w1)
    n2 = al_len(w2)
    if (not al_num_eq(n1, n2)):
        return None
    elif al_num_eq(n1, 0):
        return True
    else:
        return al_bool(al_num_eq(al_len(xa_air_v_alloc_merge_wmap_loop(map_keys(w1), w1, w2, {})), n1))

# Merges two (hdr wmap prefilled) tracking records for the same untagged allocation at a CFG join.
def xa_air_v_alloc_merge_one(st1, st2):
    hdr = (head(st1) if al_equal(head(st1), head(st2)) else None)
    w1 = nth(1, st1)
    w2 = nth(1, st2)
    w = xa_air_v_alloc_merge_wmap_loop(map_keys(w1), w1, w2, {})
    anyp = (nth(2, st2) if al_truthy(nth(2, st1)) else None)
    return [hdr, w, anyp]

# Joins two untagged-allocation maps at a merge point, combining records for shared pointers.
def xa_air_v_alloc_merge_loop(keys, u1, u2, acc):
    if (keys is None):
        return acc
    else:
        k = head(keys)
        s1 = xa_sb_get_val(k, u1)
        s2 = xa_sb_get_val(k, u2)
        if ((s1 is None) and (s2 is None)):
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, acc)
        elif (s1 is None):
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, s2, acc))
        elif (s2 is None):
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, s1, acc))
        else:
            return xa_air_v_alloc_merge_loop(tail(keys), u1, u2, xa_sb_put(k, xa_air_v_alloc_merge_one(s1, s2), acc))

# Checks key-by-key equality between two untagged-allocation tracking maps of equal size.
def xa_air_v_alloc_eq_loop(keys, u1, u2):
    if (keys is None):
        return True
    else:
        k = head(keys)
        s1 = xa_sb_get_val(k, u1)
        s2 = xa_sb_get_val(k, u2)
        if ((s1 is None) and (s2 is None)):
            return xa_air_v_alloc_eq_loop(tail(keys), u1, u2)
        elif ((s1 is None) or (s2 is None)):
            return None
        else:
            if (al_equal(head(s1), head(s2)) and
                al_equal(nth(2, s1), nth(2, s2)) and
                al_truthy(xa_air_v_alloc_wmap_eq_p(nth(1, s1), nth(1, s2)))):
                return xa_air_v_alloc_eq_loop(tail(keys), u1, u2)
            else:
                return None

# Tests whether two untagged-allocation maps are identical for fixpoint termination.
def xa_air_v_alloc_eq_p(u1, u2, ordered_vars):
    n1 = (0 if (u1 is None) else al_len(u1))
    n2 = (0 if (u2 is None) else al_len(u2))
    if (not al_num_eq(n1, n2)):
        return None
    elif al_num_eq(n1, 0):
        return True
    else:
        return xa_air_v_alloc_eq_loop(map_keys(u1), u1, u2)

# Transfers untagged-allocation tracking state from CFG edge arguments into successor block parameters.
def xa_air_v_alloc_edge_params(arg_ops, params, uout, acc):
    if ((arg_ops is None) or (params is None)):
        return acc
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if al_eq(xa_air_v_op_tag(aop), sym("var")):
            st = xa_sb_get_val(xa_air_v_op_arg1(aop), uout)
            if (st is None):
                return xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, acc)
            else:
                return xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, xa_sb_put(pname, st, acc))
        else:
            return xa_air_v_alloc_edge_params(tail(arg_ops), tail(params), uout, acc)

# Propagates untagged-allocation tracking across outgoing CFG edges, enqueuing successors on changes.
def xa_air_v_alloc_prop_edges(edges, uout, blocks, uin_m, wl, in_wl, ordered_vars):
    if (edges is None):
        return [uin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb))
        uclean = xa_air_v_set_del_params(tparams, uout)
        edge_u = xa_air_v_alloc_edge_params(arg_ops, tparams, uout, uclean)
        old_h = xa_sb_get(tb, uin_m)
        new_u = (edge_u if (old_h is None) else (edge_u if ((tail(old_h) is None) or al_num_eq(al_len(tail(old_h)), 0)) else (tail(old_h) if ((edge_u is None) or al_num_eq(al_len(edge_u), 0)) else xa_air_v_alloc_merge_loop(map_keys(edge_u), tail(old_h), edge_u, tail(old_h)))))
        changed = (
            al_bool((old_h is None)) or
            al_bool((not al_truthy(xa_air_v_alloc_eq_p(tail(old_h), new_u, ordered_vars))))
        )
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_alloc_prop_edges(tail(edges), uout, blocks, xa_sb_put(tb, new_u, uin_m), head(wp), tail(wp), ordered_vars)

# Forward fixpoint dataflow tracking untagged l.alloc pointers and initialized offsets across blocks.
def xa_air_v_alloc_df_loop(wl, in_wl, blocks, blkidx, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars):
    if (wl is None):
        return uin_m
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        ui = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, uin_m))
        sres = xa_air_v_step_alloc_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ui, valtbl, data_map, fn_map, priv_p, ordered_vars, None, None, None, None)
        uout = nth(1, sres)
        term = xa_air_blk_term(blk)
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        r1 = xa_air_v_alloc_prop_edges(tedges, uout, blocks, uin_m, rem_wl, rem_iwl, ordered_vars)
        return xa_air_v_alloc_df_loop(nth(1, r1), nth(2, r1), blocks, blkidx, rstack_m, head(r1), valtbl, data_map, fn_map, priv_p, ordered_vars)

# Identifies function-exiting terminators (ret, trap, h.catch-ret, tailcalls) where untagged allocs are forbidden.
def xa_air_v_alloc_exit_term_p(top):
    return (
        True
        if al_equal(top, "ret")
        else (
            True
            if al_equal(top, "trap")
            else (True if al_equal(top, "h.catch-ret") else xa_air_v_tailcall_op_p(top))
        )
    )

# Emits final allocation-initialization and untagged-pointer diagnostics across all blocks.
def xa_air_v_alloc_emit_blks(blocks, b, nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        ui = (
            {}
            if (not al_truthy(xa_sb_has_p(b, rpo_num)))
            else (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, uin_m))
        )
        sres = xa_air_v_step_alloc_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ui, valtbl, data_map, fn_map, priv_p, ordered_vars, True, fn_name, bname, errs)
        uout = nth(1, sres)
        e1 = nth(2, sres)
        term = xa_air_blk_term(blk)
        if ((not (term is None)) and
            al_truthy(xa_air_v_alloc_exit_term_p(str(xa_air_term_op(term)))) and
            (al_len(uout) > 0)):
            return xa_air_v_alloc_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, xa_air_v_emit_untagged_errs(ordered_vars, uout, (" not tagged with l.tag before " + str(xa_air_term_op(term))), fn_name, bname, xa_air_term_src(term), e1))
        else:
            return xa_air_v_alloc_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, e1)

# Seeds the entry block's Rule P1 live-pointer set with any ptr-typed function or entry-block parameters.
def xa_air_v_seed_ptr_params(params, valtbl, acc):
    if (params is None):
        return acc
    else:
        p = head(params)
        nm = xa_air_v_param_name(p)
        ty = xa_air_v_param_type(p)
        vty = xa_air_v_val_type(nm, valtbl)
        nacc = (
            xa_sb_put(nm, True, acc)
            if (al_truthy(xa_air_v_type_is_p(ty, "ptr")) or al_truthy(xa_air_v_type_is_p(vty, "ptr")))
            else acc
        )
        return xa_air_v_seed_ptr_params(tail(params), valtbl, nacc)

# Runs Rule P1 safepoint checking and/or l.alloc -> init -> l.tag verification as gated by flags.
def xa_air_v_check_p1_and_alloc_ext(fn, rpo_num, rstack_m, data_map, fn_map, priv_p, ordered_vars, do_p1, do_alloc, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    e1 = (
        errs
        if (do_p1 is None)
        else (
            lambda p1_b0_in0:
                (
                    lambda p1_b0_in:
                        (
                            lambda p1res:
                                xa_air_v_p1_emit_blks(blocks, 0, nb, rpo_num, rstack_m, head(p1res), tail(p1res), blkidx, fn_map, priv_p, ordered_vars, fn_name, errs)
                        )(xa_air_v_p1_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, p1_b0_in, {}), xa_sb_put(0, {}, {}), fn_map, priv_p, ordered_vars))
                )((
                        xa_air_v_seed_ptr_params(xa_air_blk_params(xa_air_v_blk_at(blocks, 0)), valtbl, p1_b0_in0)
                        if (nb > 0)
                        else p1_b0_in0
                    ))
        )(xa_air_v_seed_ptr_params(xa_air_fn_params(fn), valtbl, {}))
    )
    if (do_alloc is None):
        return e1
    else:
        uin_m = xa_air_v_alloc_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, {}, {}), valtbl, data_map, fn_map, priv_p, ordered_vars)
        return xa_air_v_alloc_emit_blks(blocks, 0, nb, rpo_num, rstack_m, uin_m, valtbl, data_map, fn_map, priv_p, ordered_vars, fn_name, e1)

# Runs both Rule P1 and allocation-lifecycle verification unconditionally on a function.
def xa_air_v_check_p1_and_alloc(fn, rpo_num, rstack_m, fn_map, priv_p, ordered_vars, errs):
    return xa_air_v_check_p1_and_alloc_ext(fn, rpo_num, rstack_m, {}, fn_map, priv_p, ordered_vars, True, True, errs)

# Tests whether an SSA variable or its h.refine root has been consumed by an in-place reuse op.
def xa_air_v_var_consumed_p(vn, consumed, valtbl, blocks):
    root = xa_air_v_refine_root(vn, valtbl, blocks, {}, 0)
    return al_or(xa_sb_has_p(vn, consumed), lambda: xa_sb_has_p(root, consumed))

# Emits diagnostics when an instruction or terminator reads a value already consumed by a reuse op.
def xa_air_v_check_consumed_vars(vars, consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs):
    if ((emit_p is None) or (vars is None)):
        return errs
    else:
        vn = head(vars)
        if (xa_air_v_var_consumed_p(vn, consumed, valtbl, blocks) is None):
            return xa_air_v_check_consumed_vars(tail(vars), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs)
        else:
            return xa_air_v_check_consumed_vars(tail(vars), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Use of consumed value " + (str(vn) + " after reuse op"))))

# Increments root SSA use counts for each variable operand after resolving through h.refine chains.
def xa_air_v_inc_use_vars(vars, valtbl, blocks, uses_m):
    if (vars is None):
        return uses_m
    else:
        root = xa_air_v_refine_root(head(vars), valtbl, blocks, {}, 0)
        cur = xa_sb_get_val(root, uses_m)
        nuses = xa_sb_put(root, (1 if (cur is None) else al_wrap((cur + 1))), uses_m)
        return xa_air_v_inc_use_vars(tail(vars), valtbl, blocks, nuses)

# Tallies non-h.refine root SSA uses across all instructions in a block for single-use uniqueness checks.
def xa_air_v_count_uses_insts(insts, i, n, valtbl, blocks, uses_m):
    if (i >= n):
        return uses_m
    else:
        inst = xa_air_v_inst_at(insts, i)
        opstr = str(xa_air_inst_op(inst))
        nuses = (
            uses_m
            if al_equal(opstr, "h.refine")
            else xa_air_v_inc_use_vars(xa_air_v_inst_vars(inst), valtbl, blocks, uses_m)
        )
        return xa_air_v_count_uses_insts(insts, al_wrap((i + 1)), n, valtbl, blocks, nuses)

# Computes total root SSA use counts across all blocks' instructions and terminators in a function.
def xa_air_v_count_fn_uses(blocks, b, nb, valtbl, uses_m):
    if (b >= nb):
        return uses_m
    else:
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        u1 = xa_air_v_count_uses_insts(insts, 0, xa_air_v_ninsts(insts), valtbl, blocks, uses_m)
        term = xa_air_blk_term(blk)
        u2 = (u1 if (term is None) else xa_air_v_inc_use_vars(xa_air_v_term_vars(term), valtbl, blocks, u1))
        return xa_air_v_count_fn_uses(blocks, al_wrap((b + 1)), nb, valtbl, u2)

# Verifies consuming reuse ops (unique non-constant single-use operand, no same-inst reuse) and tracks consumed roots.
def xa_air_v_step_consume_insts(insts, i, n, rstk, consumed, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, errs, houts):
    if (i >= n):
        return [rstk, consumed, errs, houts]
    else:
        inst = xa_air_v_inst_at(insts, i)
        op = xa_air_inst_op(inst)
        opstr = str(op)
        flags = xa_air_v_op_flags(xa_air_op_info(op))
        args = xa_air_inst_args(inst)
        dsts = xa_air_inst_dsts(inst)
        src = xa_air_inst_src(inst)
        e1 = xa_air_v_check_consumed_vars(xa_air_v_inst_vars(inst), consumed, valtbl, blocks, emit_p, fn_name, blk_name, src, errs)
        is_cons = xa_air_v_is_consuming_p(inst)
        cargs = (
            tail(args)
            if ((al_equal(opstr, "call.rt") or
                    al_equal(opstr, "tailcall.rt") or
                    al_equal(opstr, "call") or
                    al_equal(opstr, "call.u") or
                    al_equal(opstr, "tailcall")) and
                pairp(args) and
                al_eq(xa_air_v_op_tag(head(args)), sym("imm-sym")))
            else args
        )
        e2 = (
            (
                (
                    lambda xnm:
                        (
                            lambda ea:
                                (
                                    lambda rest_vars:
                                        (
                                            lambda eb:
                                                (
                                                    lambda root:
                                                        (
                                                            lambda uc:
                                                                (
                                                                    xa_air_v_push_err(eb, fn_name, blk_name, src, ("Consuming reuse op requires single-use unique operand on " + (str(xnm) + (" (uses=" + (str(uc) + ")")))))
                                                                    if (uc > 1)
                                                                    else eb
                                                                )
                                                        )((lambda u: (0 if (u is None) else u))(xa_sb_get_val(root, uses_m)))
                                                )(xa_air_v_refine_root(xnm, valtbl, blocks, {}, 0))
                                        )((
                                                xa_air_v_push_err(ea, fn_name, blk_name, src, ("Consumed value " + (str(xnm) + " reused in same instruction args")))
                                                if al_truthy(xa_air_v_in_list_p(xnm, rest_vars))
                                                else ea
                                            ))
                                )(xa_air_v_collect_vars_wl(tail(cargs), None))
                        )((
                                e1
                                if (al_truthy(xa_air_v_chain_has_fact_loop(xnm, "unique", valtbl, blocks, {}, 0)) and
                                    (xa_air_v_val_const_origin_loop(xnm, valtbl, blocks, {}, 0) is None))
                                else xa_air_v_push_err(e1, fn_name, blk_name, src, ("Consuming reuse op requires unique non-constant operand on " + str(xnm)))
                            ))
                )(xa_air_v_op_arg1(head(cargs)))
                if (pairp(cargs) and al_eq(xa_air_v_op_tag(head(cargs)), sym("var")))
                else xa_air_v_push_err(e1, fn_name, blk_name, src, "Consuming reuse op requires var as first operand")
            )
            if (al_truthy(emit_p) and al_truthy(is_cons))
            else e1
        )
        c1 = xa_air_v_set_del_dsts(dsts, consumed)
        c2 = (
            (
                lambda xnm:
                    (
                        lambda root:
                            xa_sb_put(root, True, xa_sb_put(xnm, True, c1))
                    )(xa_air_v_refine_root(xnm, valtbl, blocks, {}, 0))
            )(xa_air_v_op_arg1(head(cargs)))
            if (al_truthy(is_cons) and pairp(cargs) and al_eq(xa_air_v_op_tag(head(cargs)), sym("var")))
            else c1
        )
        cf = xa_air_v_stack_catch_frame(rstk)
        nh1 = (
            cons([[[nth(1, cf), None, True]], c2], houts)
            if ((not (cf is None)) and (not (nth(1, cf) is None)) and al_truthy(xa_air_v_any_call_op_p(opstr)))
            else houts
        )
        if ((not al_num_eq((flags & 128), 0)) or al_equal(opstr, "h.catch.enter")):
            hes = xa_air_v_inst_handler_edges_args(args, blkidx, None)
            hid = (head(head(hes)) if pairp(hes) else None)
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, cons([sym("catch"), hid, 0, 0], rstk), c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, cons([hes, c2], nh1))
        elif ((not al_num_eq((flags & 256), 0)) or al_equal(opstr, "h.catch.exit")):
            nr = (
                tail(rstk)
                if (pairp(rstk) and pairp(head(rstk)) and al_eq(head(head(rstk)), sym("catch")))
                else rstk
            )
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, nr, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        elif ((not al_num_eq((flags & 32), 0)) or al_equal(opstr, "h.arena.enter")):
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, cons(sym("arena"), rstk), c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        elif ((not al_num_eq((flags & 64), 0)) or al_equal(opstr, "h.arena.exit")):
            nr = (tail(rstk) if (pairp(rstk) and al_eq(head(rstk), sym("arena"))) else rstk)
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, nr, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)
        else:
            return xa_air_v_step_consume_insts(insts, al_wrap((i + 1)), n, rstk, c2, valtbl, blocks, blkidx, uses_m, emit_p, fn_name, blk_name, e2, nh1)

# Propagates consumed-value status from CFG edge arguments to successor block parameters.
def xa_air_v_consume_edge_params(arg_ops, params, cout, valtbl, blocks, acc):
    if ((arg_ops is None) or (params is None)):
        return acc
    else:
        aop = head(arg_ops)
        pname = xa_air_v_param_name(head(params))
        if (al_eq(xa_air_v_op_tag(aop), sym("var")) and
            al_truthy(xa_air_v_var_consumed_p(xa_air_v_op_arg1(aop), cout, valtbl, blocks))):
            return xa_air_v_consume_edge_params(tail(arg_ops), tail(params), cout, valtbl, blocks, xa_sb_put(pname, True, acc))
        else:
            return xa_air_v_consume_edge_params(tail(arg_ops), tail(params), cout, valtbl, blocks, acc)

# Propagates the may-be-consumed value set along outgoing CFG edges, enqueuing successors on growth.
def xa_air_v_consume_prop(edges, cout, blocks, cin_m, wl, in_wl, valtbl, ordered_vars):
    if (edges is None):
        return [cin_m, wl, in_wl]
    else:
        ed = head(edges)
        tb = head(ed)
        arg_ops = nth(1, ed)
        tparams = xa_air_blk_params(xa_air_v_blk_at(blocks, tb))
        cclean = xa_air_v_set_del_params(tparams, cout)
        edge_c = xa_air_v_consume_edge_params(arg_ops, tparams, cout, valtbl, blocks, cclean)
        old_h = xa_sb_get(tb, cin_m)
        new_c = (edge_c if (old_h is None) else xa_air_v_set_union(tail(old_h), edge_c, ordered_vars))
        changed = (True if (old_h is None) else xa_air_v_set_grew_p(tail(old_h), new_c))
        wp = (xa_air_v_wl_push(tb, wl, in_wl) if al_truthy(changed) else cons(wl, in_wl))
        return xa_air_v_consume_prop(tail(edges), cout, blocks, xa_sb_put(tb, new_c, cin_m), head(wp), tail(wp), valtbl, ordered_vars)

# Propagates mid-block consumed sets to catch handler targets along exception edges.
def xa_air_v_consume_prop_handlers(houts, blocks, cin_m, wl, in_wl, valtbl, ordered_vars):
    if (houts is None):
        return [cin_m, wl, in_wl]
    else:
        ho = head(houts)
        res = xa_air_v_consume_prop(head(ho), nth(1, ho), blocks, cin_m, wl, in_wl, valtbl, ordered_vars)
        return xa_air_v_consume_prop_handlers(tail(houts), blocks, head(res), nth(1, res), nth(2, res), valtbl, ordered_vars)

# Forward fixpoint dataflow computing may-be-consumed SSA values across all reachable blocks.
def xa_air_v_consume_df_loop(wl, in_wl, blocks, blkidx, rstack_m, cin_m, valtbl, ordered_vars):
    if (wl is None):
        return cin_m
    else:
        b = head(wl)
        rem_wl = tail(wl)
        rem_iwl = xa_air_v_set_del(b, in_wl)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        blk = xa_air_v_blk_at(blocks, b)
        insts = xa_air_blk_insts(blk)
        ci = (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, cin_m))
        sres = xa_air_v_step_consume_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ci, valtbl, blocks, blkidx, None, None, None, None, None, None)
        orstk = head(sres)
        cout = nth(1, sres)
        houts0 = nth(3, sres)
        term = xa_air_blk_term(blk)
        cf = xa_air_v_stack_catch_frame(orstk)
        houts = (
            cons([[[nth(1, cf), None, True]], cout], houts0)
            if ((not (term is None)) and
                (not (cf is None)) and
                (not (nth(1, cf) is None)) and
                al_equal(str(xa_air_term_op(term)), "h.catch-ret"))
            else houts0
        )
        tedges = (None if (term is None) else xa_air_v_term_edges_loop(xa_air_term_args(term), blkidx, None))
        p1 = xa_air_v_consume_prop(tedges, cout, blocks, cin_m, rem_wl, rem_iwl, valtbl, ordered_vars)
        p2 = xa_air_v_consume_prop_handlers(houts, blocks, head(p1), nth(1, p1), nth(2, p1), valtbl, ordered_vars)
        return xa_air_v_consume_df_loop(nth(1, p2), nth(2, p2), blocks, blkidx, rstack_m, head(p2), valtbl, ordered_vars)

# Emits final use-after-consume and reuse-precondition diagnostics across all blocks.
def xa_air_v_consume_emit_blks(blocks, b, nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, errs):
    if (b >= nb):
        return errs
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        rh = xa_sb_get(b, rstack_m)
        rstk = (None if (rh is None) else tail(rh))
        ci = (
            {}
            if (not al_truthy(xa_sb_has_p(b, rpo_num)))
            else (lambda h: ({} if (h is None) else tail(h)))(xa_sb_get(b, cin_m))
        )
        sres = xa_air_v_step_consume_insts(insts, 0, xa_air_v_ninsts(insts), rstk, ci, valtbl, blocks, blkidx, uses_m, True, fn_name, bname, errs, None)
        cout = nth(1, sres)
        e1 = nth(2, sres)
        term = xa_air_blk_term(blk)
        e2 = (
            e1
            if (term is None)
            else xa_air_v_check_consumed_vars(xa_air_v_term_vars(term), cout, valtbl, blocks, True, fn_name, bname, xa_air_term_src(term), e1)
        )
        return xa_air_v_consume_emit_blks(blocks, al_wrap((b + 1)), nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, e2)

# Runs consume-on-reuse dataflow and error emission using a precomputed root use-count map.
def xa_air_v_check_consume_uses(fn, rpo_num, rstack_m, ordered_vars, uses_m, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    blkidx = xa_air_fn_blkidx(fn)
    valtbl = xa_air_fn_valtbl(fn)
    fn_name = xa_air_fn_name(fn)
    cin_m = xa_air_v_consume_df_loop([0], xa_sb_put(0, True, {}), blocks, blkidx, rstack_m, xa_sb_put(0, {}, {}), valtbl, ordered_vars)
    return xa_air_v_consume_emit_blks(blocks, 0, nb, rpo_num, rstack_m, cin_m, valtbl, blkidx, uses_m, fn_name, errs)

# Counts root SSA uses and runs full consume-on-reuse verification on a function.
def xa_air_v_check_consume(fn, rpo_num, rstack_m, ordered_vars, errs):
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(fn)
    uses_m = xa_air_v_count_fn_uses(blocks, 0, nb, valtbl, {})
    return xa_air_v_check_consume_uses(fn, rpo_num, rstack_m, ordered_vars, uses_m, errs)

# Converts a list of capability names or bitmasks into a combined mask, reporting unknown capabilities.
def xa_air_v_caps_to_mask(caps, acc, fn_name, blk_name, src, errs):
    if (caps is None):
        return cons(acc, errs)
    else:
        c = head(caps)
        if numberp(c):
            return xa_air_v_caps_to_mask(tail(caps), (acc | c), fn_name, blk_name, src, errs)
        else:
            b = xa_air_cap_bit(str(c))
            if (numberp(b) and (not al_num_eq(b, 0))):
                return xa_air_v_caps_to_mask(tail(caps), (acc | b), fn_name, blk_name, src, errs)
            else:
                return xa_air_v_caps_to_mask(tail(caps), acc, fn_name, blk_name, src, xa_air_v_push_err(errs, fn_name, blk_name, src, ("Unknown capability " + str(c))))

# Verifies each required capability in a list against a function's allowed capability set.
def xa_air_v_check_req_cap_list(reqs, allowed, fn_name, blk_name, src, ctx, errs):
    if (reqs is None):
        return errs
    else:
        r = head(reqs)
        if numberp(r):
            if (al_num_eq(r, 0) or al_truthy(xa_air_cap_allowed_p(r, allowed))):
                return xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, errs)
            else:
                return xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", str(r))))
        elif al_num_eq(xa_air_cap_bit(str(r)), 0):
            return xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Unknown capability ", str(r), " in ", ctx)))
        elif al_truthy(xa_air_cap_allowed_p(str(r), allowed)):
            return xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, errs)
        else:
            return xa_air_v_check_req_cap_list(tail(reqs), allowed, fn_name, blk_name, src, ctx, xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", str(r))))

# Checks whether a single capability, list, or bitmask is permitted by a function's declared capabilities.
def xa_air_v_check_cap_allowed(req, allowed, fn_name, blk_name, src, ctx, errs):
    if ((req is None) or al_equal(req, 0)):
        return errs
    elif numberp(allowed):
        if numberp(req):
            if (al_num_eq(req, 0) or al_truthy(xa_air_cap_allowed_p(req, allowed))):
                return errs
            else:
                return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", format_sexp(req)))
        elif pairp(req):
            mr = xa_air_v_caps_to_mask(req, 0, fn_name, blk_name, src, errs)
            rmask = head(mr)
            e1 = tail(mr)
            if (al_num_eq(rmask, 0) or al_truthy(xa_air_cap_allowed_p(rmask, allowed))):
                return e1
            else:
                return xa_air_v_push_err(e1, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", format_sexp(req)))
        else:
            rmask = xa_air_cap_bit(str(req))
            if ((rmask is None) or al_num_eq(rmask, 0)):
                return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Unknown capability ", str(req), " in ", ctx))
            elif al_truthy(xa_air_cap_allowed_p(rmask, allowed)):
                return errs
            else:
                return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", str(req)))
    elif pairp(req):
        return xa_air_v_check_req_cap_list(req, allowed, fn_name, blk_name, src, ctx, errs)
    else:
        if al_num_eq(xa_air_cap_bit(str(req)), 0):
            return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Unknown capability ", str(req), " in ", ctx))
        elif al_truthy(xa_air_cap_allowed_p(str(req), allowed)):
            return errs
        else:
            return xa_air_v_push_err(errs, fn_name, blk_name, src, xa_cat4("Capability violation in ", ctx, ": requires ", str(req)))

# Validates (cap ...) and (caps ...) instruction/terminator attributes against the function's capabilities.
def xa_air_v_check_attr_caps(attrs, allowed, fn_name, blk_name, src, opstr, errs, has_cap):
    if (attrs is None):
        return cons(has_cap, errs)
    else:
        a = head(attrs)
        if (pairp(a) and al_equal(str(head(a)), "cap") and pairp(tail(a))):
            e1 = xa_air_v_check_cap_allowed(nth(1, a), allowed, fn_name, blk_name, src, opstr, errs)
            return xa_air_v_check_attr_caps(tail(attrs), allowed, fn_name, blk_name, src, opstr, e1, True)
        elif (pairp(a) and al_equal(str(head(a)), "caps")):
            e1 = xa_air_v_check_cap_allowed(tail(a), allowed, fn_name, blk_name, src, opstr, errs)
            return xa_air_v_check_attr_caps(tail(attrs), allowed, fn_name, blk_name, src, opstr, e1, (has_cap if al_truthy(has_cap) else al_bool((not (tail(a) is None)))))
        else:
            return xa_air_v_check_attr_caps(tail(attrs), allowed, fn_name, blk_name, src, opstr, errs, has_cap)

# Checks privilege/capability constraints for one op or terminator and accumulates its effect bitmask.
def xa_air_v_check_op_caps_eff(op, args, attrs, src, priv_p, fn_caps, fn_map, fn_name, blk_name, used_eff, errs):
    opstr = str(op)
    info = xa_air_op_info(op)
    op_eff = xa_air_v_op_eff(info)
    op_flags = xa_air_v_op_flags(info)
    aeres = xa_air_v_attr_eff_mask(attrs, 0, None)
    has_attr_eff = head(aeres)
    attr_eff = tail(aeres)
    extra_cap = xa_air_v_op_extra_cap(info)
    ffi_i2p_p = (
        (
            lambda ca:
                (al_bool((not (ca is None))) and al_equal(str(tail(ca)), "ffi"))
        )(xa_air_v_get_attr(attrs, "cap"))
        if al_equal(opstr, "l.i64.to.ptr")
        else None
    )
    e0 = (
        xa_air_v_push_err(errs, fn_name, blk_name, src, ("Privileged op " + (opstr + " requires privileged module")))
        if ((priv_p is None) and (ffi_i2p_p is None) and (not al_num_eq((op_flags & 1024), 0)))
        else errs
    )
    e1 = (
        e0
        if al_truthy(priv_p)
        else (
            lambda ea:
                (
                    lambda cr:
                        (
                            lambda has_cap:
                                (
                                    lambda eb:
                                        (
                                            lambda ec:
                                                ((
                                                    lambda pa:
                                                        (
                                                            ec
                                                            if ((not (pa is None)) and (not (tail(pa) is None)))
                                                            else xa_air_v_check_cap_allowed("dyn", fn_caps, fn_name, blk_name, src, opstr, ec)
                                                        )
                                                )(xa_air_v_get_attr(attrs, "pure")) if (al_equal(opstr, "call.clo") or al_equal(opstr, "tailcall.clo") or al_equal(opstr, "h.mv.call")) else ((
                                                    lambda cname:
                                                        (
                                                            lambda ch:
                                                                (
                                                                    ec
                                                                    if (ch is None)
                                                                    else xa_air_v_check_cap_allowed(xa_air_fn_caps(xa_sb_get_val(cname, fn_map)), fn_caps, fn_name, blk_name, src, xa_cat3(opstr, " ", cname), ec)
                                                                )
                                                        )((None if (cname is None) else xa_sb_has_p(cname, fn_map)))
                                                )(xa_air_v_callee_name(args)) if al_equal(opstr, "h.clo.new") else ec))
                                        )((
                                                xa_air_v_push_err(eb, fn_name, blk_name, src, "l.sys requires explicit (cap ...) attribute in non-privileged module")
                                                if (al_equal(opstr, "l.sys") and (has_cap is None))
                                                else eb
                                            ))
                                )(tail(cr))
                        )(head(cr))
                )(xa_air_v_check_attr_caps(attrs, fn_caps, fn_name, blk_name, src, opstr, ea, None))
        )(xa_air_v_check_cap_allowed(extra_cap, fn_caps, fn_name, blk_name, src, opstr, e0))
    )
    rg_a = xa_air_v_get_attr(attrs, "ret-guard")
    rg_trap = (32 if ((not (rg_a is None)) and (not al_equal(tail(rg_a), "any"))) else 0)
    if al_truthy(xa_air_v_call_op_p(opstr)):
        cname = xa_air_v_callee_name(args)
        is_nontail = (al_equal(opstr, "call") or al_equal(opstr, "call.u"))
        call_trap = ((32 if al_truthy(is_nontail) else 0) | rg_trap)
        callee = (None if (cname is None) else xa_sb_get_val(cname, fn_map))
        rec_div = (64 if al_equal(cname, fn_name) else 0)
        if (callee is None):
            return cons((((used_eff | op_eff) | attr_eff) | call_trap), e1)
        else:
            ceff = (lambda ce: (0 if (ce is None) else ce))(xa_air_fn_effects(callee))
            u2 = ((((used_eff | ceff) | attr_eff) | call_trap) | rec_div)
            e2 = (
                e1
                if al_truthy(priv_p)
                else xa_air_v_check_cap_allowed(xa_air_fn_caps(callee), fn_caps, fn_name, blk_name, src, xa_cat3(opstr, " ", cname), e1)
            )
            return cons(u2, e2)
    elif (al_equal(opstr, "call.rt") or al_equal(opstr, "tailcall.rt")):
        call_trap = ((32 if al_equal(opstr, "call.rt") else 0) | rg_trap)
        u1 = (
            ((used_eff | attr_eff) | call_trap)
            if (al_truthy(priv_p) and al_truthy(has_attr_eff))
            else (((used_eff | op_eff) | attr_eff) | call_trap)
        )
        return cons(u1, e1)
    elif (al_equal(opstr, "call.clo") or al_equal(opstr, "h.mv.call")):
        return cons((((used_eff | op_eff) | attr_eff) | 32), e1)
    else:
        return cons((((used_eff | op_eff) | attr_eff) | rg_trap), e1)

# Accumulates effect masks and checks privilege/capability rules across all instructions in a block.
def xa_air_v_caps_eff_insts(insts, i, n, priv_p, fn_caps, fn_map, fn_name, blk_name, used_eff, errs):
    if (i >= n):
        return cons(used_eff, errs)
    else:
        inst = xa_air_v_inst_at(insts, i)
        res = xa_air_v_check_op_caps_eff(xa_air_inst_op(inst), xa_air_inst_args(inst), xa_air_inst_attrs(inst), xa_air_inst_src(inst), priv_p, fn_caps, fn_map, fn_name, blk_name, used_eff, errs)
        return xa_air_v_caps_eff_insts(insts, al_wrap((i + 1)), n, priv_p, fn_caps, fn_map, fn_name, blk_name, head(res), tail(res))

# Accumulates effect masks and checks privilege/capability rules across all blocks' instructions and terminators.
def xa_air_v_caps_eff_blks(blocks, b, nb, priv_p, fn_caps, fn_map, fn_name, used_eff, errs):
    if (b >= nb):
        return cons(used_eff, errs)
    else:
        blk = xa_air_v_blk_at(blocks, b)
        bname = xa_air_blk_name(blk)
        insts = xa_air_blk_insts(blk)
        r1 = xa_air_v_caps_eff_insts(insts, 0, xa_air_v_ninsts(insts), priv_p, fn_caps, fn_map, fn_name, bname, used_eff, errs)
        term = xa_air_blk_term(blk)
        r2 = (
            r1
            if (term is None)
            else xa_air_v_check_op_caps_eff(xa_air_term_op(term), xa_air_term_args(term), xa_air_term_attrs(term), xa_air_term_src(term), priv_p, fn_caps, fn_map, fn_name, bname, head(r1), tail(r1))
        )
        return xa_air_v_caps_eff_blks(blocks, al_wrap((b + 1)), nb, priv_p, fn_caps, fn_map, fn_name, head(r2), tail(r2))

# Tests whether any successor block has an RPO index <= the predecessor's (indicating a CFG back-edge).
def xa_air_v_has_back_edge_succs(succs, pred_rpo, rpo_num):
    if (succs is None):
        return None
    else:
        srpo = xa_sb_get_val(head(succs), rpo_num)
        if ((not (srpo is None)) and (srpo <= pred_rpo)):
            return True
        else:
            return xa_air_v_has_back_edge_succs(tail(succs), pred_rpo, rpo_num)

# Detects whether a function's reachable CFG contains any loop back-edge (requiring div unless total).
def xa_air_v_has_back_edge_p(rpo, succs_m, rpo_num):
    if (rpo is None):
        return None
    else:
        b = head(rpo)
        brpo = xa_sb_get_val(b, rpo_num)
        succs = xa_sb_get_val(b, succs_m)
        if ((not (succs is None)) and al_truthy(xa_air_v_has_back_edge_succs(succs, brpo, rpo_num))):
            return True
        else:
            return xa_air_v_has_back_edge_p(tail(rpo), succs_m, rpo_num)

# Verifies that declared function effects cover all body, callee, and loop effects and that capability checks hold.
def xa_air_v_check_caps_and_effects(fn, mod_attrs, allow_priv_p, fn_map, rpo, succs_m, rpo_num, errs):
    fn_name = xa_air_fn_name(fn)
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    priv_p = (xa_air_v_has_attr_p(mod_attrs, "privileged") if al_truthy(allow_priv_p) else None)
    fn_caps = xa_air_fn_caps(fn)
    decl_eff = (lambda de: (0 if (de is None) else de))(xa_air_fn_effects(fn))
    res = xa_air_v_caps_eff_blks(blocks, 0, nb, priv_p, fn_caps, fn_map, fn_name, 0, errs)
    loop_div = (
        64
        if ((xa_air_v_has_attr_p(xa_air_fn_attrs(fn), "total") is None) and
            al_truthy(xa_air_v_has_back_edge_p(rpo, succs_m, rpo_num)))
        else 0
    )
    used_eff = (head(res) | loop_div)
    e1 = tail(res)
    if al_num_eq((used_eff & decl_eff), used_eff):
        return e1
    else:
        missing = al_wrap(((used_eff | decl_eff) - decl_eff))
        return xa_air_v_push_err(e1, fn_name, None, None, xa_cat4(
            "Effect summary mismatch: declared mask ",
            str(decl_eff),
            " does not cover used effects ",
            (str(used_eff) + (" (missing bits " + (str(missing) + ")")))
        ))

# Runs the full target-neutral AIR verifier pipeline on one function (structure, SSA, dom, regions, P1, alloc, reuse, caps).
def xa_air_v_verify_fn_opts(fn, mod_attrs, fn_map, data_map, allow_priv_p):
    fn_name = xa_air_fn_name(fn)
    blocks = xa_air_fn_blocks(fn)
    nb = xa_air_v_nblks(blocks)
    valtbl = xa_air_fn_valtbl(fn)
    blkidx = xa_air_fn_blkidx(fn)
    fparams = xa_air_fn_params(fn)
    frets = xa_air_fn_rets(fn)
    ordered_vars = xa_air_v_ordered_vars(fn)
    priv_p = (xa_air_v_has_attr_p(mod_attrs, "privileged") if al_truthy(allow_priv_p) else None)
    fattrs = xa_air_fn_attrs(fn)
    e0 = xa_air_v_check_fn_params(fparams, {}, fn_name, None)
    e0p = xa_air_v_check_extra_args(xa_air_v_extra_qwords_params(fparams, 0, 0, 0), "Function parameters", fn_name, None, None, e0)
    e0a = (
        xa_air_v_push_err(e0p, fn_name, None, None, "Function attr noguard requires privileged module")
        if ((priv_p is None) and al_truthy(xa_air_v_has_attr_p(fattrs, "noguard")))
        else e0p
    )
    e0b = (
        xa_air_v_push_err(e0a, fn_name, None, None, "Function attr entry requires privileged module")
        if ((priv_p is None) and al_truthy(xa_air_v_has_attr_p(fattrs, "entry")))
        else e0a
    )
    e1a = xa_air_v_check_fn_rets(frets, 0, fn_name, e0b)
    rmvc = xa_air_v_count_mv_types(frets, 0, 0)
    e1b = (
        xa_air_v_push_err(e1a, fn_name, None, None, "Function attr var-results requires eight val result slots")
        if (al_truthy(xa_air_v_has_attr_p(fattrs, "var-results")) and
            (not al_equal(frets, ["val", "val", "val", "val", "val", "val", "val", "val"])))
        else e1a
    )
    e1 = xa_air_v_check_mv_counts(head(rmvc), tail(rmvc), "Function return signature", fn_name, None, None, e1b)
    if (nb <= 0):
        errs = reverse(xa_air_v_push_err(e1, fn_name, None, None, "Function has no basic blocks"))
        return [al_bool((errs is None)), errs]
    else:
        blk0 = xa_air_v_blk_at(blocks, 0)
        e2 = xa_air_v_check_entry_params_loop(fparams, xa_air_blk_params(blk0), 0, fn_name, xa_air_blk_name(blk0), e1)
        feat_mask0 = xa_air_v_params_feat_mask(fparams, valtbl, 0)
        sres = xa_air_v_check_blks_struct(blocks, 0, nb, blkidx, valtbl, data_map, fn_map, frets, {}, feat_mask0, fn_name, priv_p, e2)
        seen_defs = nth(0, sres)
        e3 = nth(1, sres)
        feat_mask = nth(2, sres)
        e4 = xa_air_v_check_valtbl_entries(ordered_vars, valtbl, seen_defs, fn_name, e3)
        e5 = xa_air_v_check_unique_const_valtbl_blks(ordered_vars, valtbl, blocks, fn_name, e4)
        cfg = xa_air_v_build_cfg_opts(blocks, 0, nb, blkidx, {}, {}, {}, {}, {}, al_bool((not al_num_eq((feat_mask & 32), 0))))
        edges_m = nth(0, cfg)
        succs_m = nth(1, cfg)
        preds_m = nth(2, cfg)
        in_edges_m = nth(3, cfg)
        htargets_m = nth(4, cfg)
        s0 = xa_sb_get_val(0, succs_m)
        rpo = xa_air_v_dfs_rpo_loop([cons(0, s0)], xa_sb_put(0, True, {}), None, succs_m)
        rpo_num = xa_air_v_build_rpo_num(rpo, 0, {})
        idom = xa_air_v_compute_idom_loop(rpo, preds_m, xa_sb_put(0, 0, {}), rpo_num)
        e6 = xa_air_v_check_dom_blks(blocks, 0, nb, rpo_num, valtbl, idom, htargets_m, fn_name, e5)
        uses_m = (
            xa_air_v_count_fn_uses(blocks, 0, nb, valtbl, {})
            if (not al_num_eq((feat_mask & 24), 0))
            else {}
        )
        e7 = xa_air_v_check_unique_blks_uses(blocks, 0, nb, in_edges_m, valtbl, uses_m, fn_name, e6)
        rres = (
            cons({}, e7)
            if ((e7 is None) and al_num_eq((feat_mask & 97), 0))
            else xa_air_v_check_regions_cfg(fn, ordered_vars, al_bool((not al_num_eq((feat_mask & 1), 0))), succs_m, e7)
        )
        rstack_m = head(rres)
        e8 = tail(rres)
        do_young_wb = (allow_priv_p if al_truthy(allow_priv_p) else al_bool((not al_num_eq((feat_mask & 4), 0))))
        do_p1 = (allow_priv_p if al_truthy(allow_priv_p) else al_bool((not al_num_eq((feat_mask & 2), 0))))
        hptrs = (xa_air_v_compute_heap_ptrs(blocks, edges_m) if al_truthy(do_young_wb) else {})
        e9 = (
            xa_air_v_check_young_and_wb(fn, rpo, rpo_num, succs_m, in_edges_m, hptrs, fn_map, priv_p, ordered_vars, e8)
            if al_truthy(do_young_wb)
            else e8
        )
        e10 = xa_air_v_check_p1_and_alloc_ext(fn, rpo_num, rstack_m, data_map, fn_map, priv_p, ordered_vars, do_p1, do_young_wb, e9)
        e11 = (
            xa_air_v_check_consume_uses(fn, rpo_num, rstack_m, ordered_vars, uses_m, e10)
            if (not al_num_eq((feat_mask & 8), 0))
            else e10
        )
        e12 = xa_air_v_check_caps_and_effects(fn, mod_attrs, allow_priv_p, fn_map, rpo, succs_m, rpo_num, e11)
        errs = reverse(e12)
        return [al_bool((errs is None)), errs]

# Verifies a single AIR function with privileged mode enabled and an empty static data map.
def xa_air_verify_fn(fn, mod_attrs, fn_map):
    return xa_air_v_verify_fn_opts(fn, mod_attrs, fn_map, {}, True)

# Builds the module's static data label map while checking for duplicate labels, valid kinds, and valid payloads.
def xa_air_v_build_data_map_opts(data_list, data_map, priv_p, errs):
    if (data_list is None):
        return cons(data_map, errs)
    else:
        d = head(data_list)
        lbl = str(nth(0, d))
        kind = str(nth(1, d))
        has_pl = (pairp(tail(d)) and pairp(tail(tail(d))))
        payload = (nth(2, d) if al_truthy(has_pl) else None)
        e1 = (
            errs
            if (not al_truthy(xa_sb_has_p(lbl, data_map)))
            else xa_air_v_push_err(errs, "<module>", None, None, ("Duplicate data label " + lbl))
        )
        e2 = (
            e1
            if (al_truthy(xa_air_data_kind_valid_p(kind)) or al_truthy(xa_air_type_valid_p(kind)))
            else xa_air_v_push_err(e1, "<module>", None, None, xa_cat4("Invalid data kind ", kind, " on ", lbl))
        )
        e3 = (
            e2
            if ((has_pl is None) or al_truthy(xa_air_v_data_payload_ok_p(kind, payload)))
            else xa_air_v_push_err(e2, "<module>", None, None, xa_cat4("Invalid ", kind, " data payload on ", lbl))
        )
        e4 = (
            xa_air_v_push_err(e3, "<module>", None, None, ("Raw data section requires privileged module on " + lbl))
            if ((priv_p is None) and al_equal(kind, "raw"))
            else e3
        )
        return xa_air_v_build_data_map_opts(tail(data_list), xa_sb_put(lbl, kind, data_map), priv_p, e4)

# Builds the module static-data kind map with privileged data kinds enabled by default.
def xa_air_v_build_data_map(data_list, data_map, errs):
    return xa_air_v_build_data_map_opts(data_list, data_map, True, errs)

# Builds the module's function lookup table while rejecting duplicate function names.
def xa_air_v_build_fn_map(funcs, fn_map, errs):
    if (funcs is None):
        return cons(fn_map, errs)
    else:
        fn = head(funcs)
        nm = xa_air_fn_name(fn)
        if (not al_truthy(xa_sb_has_p(nm, fn_map))):
            return xa_air_v_build_fn_map(tail(funcs), xa_sb_put(nm, fn, fn_map), errs)
        else:
            return xa_air_v_build_fn_map(tail(funcs), fn_map, xa_air_v_push_err(errs, nm, None, None, "Duplicate function name in module"))

# Identifies runtime-reserved linker labels (_start, rt_gc_entry, xa_init_program) forbidden as entry aliases.
def xa_air_v_reserved_entry_lbl_p(lbl):
    return (al_equal(lbl, "_start") or (al_equal(lbl, "rt_gc_entry") or al_equal(lbl, "xa_init_program")))

# Validates exported (entry ...) alias names against duplicates, function names, and reserved labels.
def xa_air_v_check_entry_names_loop(xs, fn_name, fn_map, seen_aliases, errs):
    if (xs is None):
        return cons(seen_aliases, errs)
    else:
        x = head(xs)
        if (stringp(x) or symbolp(x)):
            anm = (x if stringp(x) else symbol_to_string(x))
            e1 = (
                errs
                if (not al_truthy(xa_sb_has_p(anm, seen_aliases)))
                else xa_air_v_push_err(errs, fn_name, None, None, ("Duplicate entry alias " + anm))
            )
            e2 = (
                e1
                if (not al_truthy(xa_sb_has_p(anm, fn_map)))
                else xa_air_v_push_err(e1, fn_name, None, None, ("Entry alias collides with function name " + anm))
            )
            e3 = (
                e2
                if (xa_air_v_reserved_entry_lbl_p(anm) is None)
                else xa_air_v_push_err(e2, fn_name, None, None, ("Entry alias collides with reserved label " + anm))
            )
            nsa = (
                xa_sb_put(anm, True, seen_aliases)
                if (not al_truthy(xa_sb_has_p(anm, seen_aliases)))
                else seen_aliases
            )
            return xa_air_v_check_entry_names_loop(tail(xs), fn_name, fn_map, nsa, e3)
        elif (pairp(x) and al_truthy(xa_air_proper_list_p(x))):
            return xa_air_v_check_entry_names_loop(xa_append_fast(x, tail(xs)), fn_name, fn_map, seen_aliases, errs)
        else:
            return xa_air_v_check_entry_names_loop(tail(xs), fn_name, fn_map, seen_aliases, errs)

# Scans a function's attribute list to verify all (entry ...) alias declarations.
def xa_air_v_check_fn_entry_aliases(attrs, fn_name, fn_map, seen_aliases, errs):
    if (attrs is None):
        return cons(seen_aliases, errs)
    else:
        it = head(attrs)
        if (pairp(it) and al_equal(string_downcase(str(head(it))), "entry") and pairp(tail(it))):
            res = xa_air_v_check_entry_names_loop(tail(it), fn_name, fn_map, seen_aliases, errs)
            return xa_air_v_check_fn_entry_aliases(tail(attrs), fn_name, fn_map, head(res), tail(res))
        else:
            return xa_air_v_check_fn_entry_aliases(tail(attrs), fn_name, fn_map, seen_aliases, errs)

# Verifies uniqueness and non-collision of (entry ...) aliases across every function in a module.
def xa_air_v_check_all_entry_aliases(funcs, fn_map, seen_aliases, errs):
    if (funcs is None):
        return errs
    else:
        fn = head(funcs)
        res = xa_air_v_check_fn_entry_aliases(xa_air_fn_attrs(fn), xa_air_fn_name(fn), fn_map, seen_aliases, errs)
        return xa_air_v_check_all_entry_aliases(tail(funcs), fn_map, head(res), tail(res))

# Verifies every function in a module sequentially and accumulates all verifier diagnostics.
def xa_air_v_verify_funcs_loop(funcs, mod_attrs, fn_map, data_map, allow_priv_p, acc_errs):
    if (funcs is None):
        return acc_errs
    else:
        res = xa_air_v_verify_fn_opts(head(funcs), mod_attrs, fn_map, data_map, allow_priv_p)
        ferrs = nth(1, res)
        return xa_air_v_verify_funcs_loop(tail(funcs), mod_attrs, fn_map, data_map, allow_priv_p, xa_rev_prepend(ferrs, acc_errs))

# Verifies an AIR module's attributes, static data, entry aliases, and functions with optional privilege allowance.
def xa_air_verify_mod_opts(mod, allow_priv_p):
    funcs = xa_air_mod_funcs(mod)
    mod_attrs = xa_air_mod_attrs(mod)
    data_list = xa_air_mod_data(mod)
    ep = (
        [("[AIR verify] " + (str(xa_air_mod_name(mod)) + ": Module declares privileged attr without allow-privileged-p"))]
        if ((allow_priv_p is None) and al_truthy(xa_air_v_has_attr_p(mod_attrs, "privileged")))
        else None
    )
    mod_priv_p = (xa_air_v_has_attr_p(mod_attrs, "privileged") if al_truthy(allow_priv_p) else None)
    dm_res = xa_air_v_build_data_map_opts(data_list, {}, mod_priv_p, ep)
    data_map = head(dm_res)
    e0 = tail(dm_res)
    fm_res = xa_air_v_build_fn_map(funcs, {}, e0)
    fn_map = head(fm_res)
    e1 = tail(fm_res)
    e1b = xa_air_v_check_all_entry_aliases(funcs, fn_map, {}, e1)
    e2 = xa_air_v_verify_funcs_loop(funcs, mod_attrs, fn_map, data_map, allow_priv_p, e1b)
    errs = reverse(e2)
    return [al_bool((errs is None)), errs]

# Public entry point verifying an unprivileged air-mod record.
def xa_air_verify_mod(mod):
    return xa_air_verify_mod_opts(mod, None)

# Parses and verifies textual AIR source as an unprivileged module.
def xa_air_verify_str(src):
    pr = xa_air_parse_str(src)
    if (head(pr) is None):
        return [None, [tail(pr)]]
    else:
        return xa_air_verify_mod(tail(pr))

# Parses and verifies textual AIR source with privileged module features permitted.
def xa_air_verify_str_priv(src):
    pr = xa_air_parse_str(src)
    if (head(pr) is None):
        return [None, [tail(pr)]]
    else:
        return xa_air_verify_mod_opts(tail(pr), True)

# Self-test helper verifying expected byte offsets and non-scanned flags for M4a privileged TC slots.
def xa_air_m4a_check_tc_slots(slots, errs):
    if (slots is None):
        return errs
    else:
        s = head(slots)
        nm = head(s)
        off = nth(1, s)
        info = xa_air_tc_slot_info(nm)
        e1 = (
            errs
            if (pairp(info) and al_equal(head(info), off) and (nth(1, info) is None))
            else cons(("tc-slot mismatch: " + nm), errs)
        )
        return xa_air_m4a_check_tc_slots(tail(slots), e1)

# Self-test helper asserting that every negative AIR test case parses cleanly but fails verification.
def xa_air_m4a_check_reject_all(cases, priv_opt, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        src = nth(1, c)
        pr = xa_air_parse_str(src)
        e1 = (
            cons((tag + ": parse failed"), errs)
            if (head(pr) is None)
            else (
                lambda vr:
                    (errs if (head(vr) is None) else cons((tag + ": expected reject, got pass"), errs))
            )(xa_air_verify_mod_opts(tail(pr), priv_opt))
        )
        return xa_air_m4a_check_reject_all(tail(cases), priv_opt, e1)

# Self-test helper asserting that every positive AIR test case parses and passes verification cleanly.
def xa_air_m4a_check_pass_all(cases, priv_opt, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        src = nth(1, c)
        pr = xa_air_parse_str(src)
        e1 = (
            cons(xa_cat3(tag, ": parse failed: ", str(tail(pr))), errs)
            if (head(pr) is None)
            else (
                lambda vr:
                    (
                        errs
                        if al_truthy(head(vr))
                        else cons(xa_cat3(tag, ": expected pass, got ", str(nth(1, vr))), errs)
                    )
            )(xa_air_verify_mod_opts(tail(pr), priv_opt))
        )
        return xa_air_m4a_check_pass_all(tail(cases), priv_opt, e1)

# Self-test helper asserting that every malformed AIR test case is rejected by the parser.
def xa_air_m4a_check_parse_reject(cases, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        src = nth(1, c)
        pr = xa_air_parse_str(src)
        e1 = (errs if (head(pr) is None) else cons((tag + ": expected parse reject, got pass"), errs))
        return xa_air_m4a_check_parse_reject(tail(cases), e1)

# True when some verifier error string in `vr-errs` contains `needle`.
def xa_air_m4a_errs_have_p(vr_errs, needle):
    if (not pairp(vr_errs)):
        return None
    elif (stringp(head(vr_errs)) and (string_find(head(vr_errs), needle, 0) >= 0)):
        return True
    else:
        return xa_air_m4a_errs_have_p(tail(vr_errs), needle)

# Self-test helper asserting each `(tag src needle)` case is rejected with an error containing `needle`, so an
# unrelated rejection cannot mask a missing check.
def xa_air_m4a_check_reject_msg(cases, priv_opt, errs):
    if (cases is None):
        return errs
    else:
        c = head(cases)
        tag = head(c)
        pr = xa_air_parse_str(nth(1, c))
        e1 = (
            cons((tag + ": parse failed"), errs)
            if (head(pr) is None)
            else (
                lambda vr:
                    (cons((tag + ": expected reject, got pass"), errs) if al_truthy(head(vr)) else (errs if al_truthy(xa_air_m4a_errs_have_p(nth(1, vr), nth(2, c))) else cons(xa_cat3(tag, ": rejected without the expected error: ", str(nth(1, vr))), errs)))
            )(xa_air_verify_mod_opts(tail(pr), priv_opt))
        )
        return xa_air_m4a_check_reject_msg(tail(cases), priv_opt, e1)

# Raw ptr moved through memory: unprivileged rejects at the access, privileged Rule P1 poisons the reload after a
# safepoint, and a reload before any safepoint (or as a laundered i64) stays legal privileged runtime code.
def xa_air_m4a_ptr_mem_errs(errs):
    helper = "(func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))"
    sig = "(func f ((x val)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) (block entry ((x val)) "
    via_mem = (sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " + "(= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w)))")
    neg_unpriv = [
        [
            "unpriv-ptr-through-memory",
            ("(air-module m " + helper + " " + via_mem + ")"),
            "moves a raw ptr through memory"
        ],
        [
            "unpriv-ptr-loadx",
            ("(air-module m " + sig + "(= (q ptr) (l.loadx (type ptr) x (i 0) (i 8) (i 7))) " + "(= (w i64) (l.load (type i64) q (i 0))) (ret w))))"),
            "l.loadx moves a raw ptr"
        ],
        [
            "unpriv-ptr-storex",
            ("(air-module m " + sig + "(= (p ptr) (l.addr x)) (l.storex (type ptr) x (i 0) (i 8) (i 7) p) (ret (i 0)))))"),
            "l.storex moves a raw ptr"
        ]
    ]
    neg_priv = [
        [
            "p1-ptr-through-memory",
            ("(air-module m (attrs privileged) " + helper + " " + via_mem + ")"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ],
        [
            "p1-ptr-through-memory-join",
            ("(air-module m (attrs privileged) " + helper + " " + "(func f ((x val) (k i64)) -> (i64) (attrs (effects read write alloc move hp trap) (caps)) " + "(block entry ((x val) (k i64)) (= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) " + "(= (c b1) (l.eq k (i 0))) (br c sp nosp)) " + "(block sp () (= (_c val) (call helper x)) (jump j)) (block nosp () (jump j)) " + "(block j () (= (p2 ptr) (l.load (type ptr) x (i 8))) (= (w i64) (l.load (type i64) p2 (i 0))) (ret w))))"),
            "Rule P1 violation: ptr p2 used after a safepoint"
        ]
    ]
    pos_priv = [
        [
            "p1-ptr-memory-before-safepoint",
            ("(air-module m (attrs privileged) " + helper + " " + sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (p2 ptr) (l.load (type ptr) x (i 8))) " + "(= (w i64) (l.load (type i64) p2 (i 0))) (= (_c val) (call helper x)) (ret w))))")
        ],
        [
            "p1-ptr-memory-laundered-i64",
            ("(air-module m (attrs privileged) " + helper + " " + sig + "(= (p ptr) (l.addr x)) (l.store (type ptr) x (i 8) p) (= (_c val) (call helper x)) " + "(= (w i64) (l.load (type i64) x (i 8))) (ret w))))")
        ]
    ]
    return xa_air_m4a_check_pass_all(pos_priv, True, xa_air_m4a_check_reject_msg(neg_priv, True, xa_air_m4a_check_reject_msg(neg_unpriv, None, errs)))

# End-to-end M4a self-test covering privileged ops, round-trip printing, and negative privilege/P1/TC/data/entry cases.
def xa_air_m4a_selftest():
    e0 = xa_air_m4a_check_tc_slots([
        ["thread-kind", 8],
        ["old-alt-start", 64],
        ["old-alt-end", 72],
        ["semi-size", 80],
        ["is-major", 96],
        ["weak-sym-head", 104],
        ["weak-sym-dirty", 112],
        ["gc-minor-cnt", 144],
        ["gc-major-cnt", 152],
        ["gc-bytes-alloc", 160],
        ["gc-bytes-live", 168],
        ["non-main", 272],
        ["equal-depth", 440],
        ["fmt-depth", 448],
        ["errbuf", 65536],
        ["efw", 66560]
    ], None)
    priv_src = "(air-module m4a_priv\n              (attrs privileged)\n              (data d_bytes bytes \"abc\")\n              (data d_bytes_list bytes (65 66 67))\n              (data d_raw raw (1 2 3 4))\n              (data d_str string \"ok\")\n              (func helper ((x val)) -> (val)\n                (attrs (effects alloc move hp) (caps))\n                (block entry ((x val))\n                  (= (c val) (h.cons x x))\n                  (ret c)))\n              (func rt_priv_fn ((x val) (n i64)) -> (val)\n                (attrs (effects read write alloc move hp trap div sync) noguard (entry \"rt_b_not\" \"rt_b_not2\"))\n                (block entry ((x val) (n i64))\n                  (= (hp0 i64) (l.hp.get))\n                  (= (hl0 i64) (l.hl.get))\n                  (= (fp0 i64) (l.fp.get))\n                  (= (sa i64) (l.sym.addr (sym rt_symtab)))\n                  (= (p0 ptr) (l.i64.to.ptr hp0))\n                  (= (p1 ptr) (l.ptr.add p0 (i 8)))\n                  (= (i1 i64) (l.ptr.to.i64 p1))\n                  (l.hp.set hp0)\n                  (l.hl.set hl0)\n                  (l.memcpy p1 p0 (i 8))\n                  (l.memset p1 (i 0) (i 8))\n                  (= (_wr i64) (l.sys write (i 1) p0 (i 8)))\n                  (= (ap ptr) (l.addr x))\n                  (= (ai i64) (l.ptr.to.i64 ap))\n                  (= (_c val) (call helper x))\n                  (= (ap2 ptr) (l.i64.to.ptr ai))\n                  (= (ap3 ptr) (l.ptr.add ap2 (i 8)))\n                  (l.store val ap3 (i 0) x)\n                  (= (abuf ptr) (l.alloca (i 24)))\n                  (l.store i64 abuf (i 0) (i 99))\n                  (= (abuf_i i64) (l.ptr.to.i64 abuf))\n                  (l.icache.flush abuf_i (i 32))\n                  (= (_stx i64) (l.sys statx (i -100) abuf (i 0) (i 0) abuf))\n                  (= (_prc i64) (l.sys prctl (i 15) abuf_i (i 0) (i 0) (i 0)))\n                  (= (_sec i64) (l.sys seccomp (i 0) (i 0) abuf))\n                  (= (_cr i64) (l.sys close_range (i 3) (i 10) (i 0)))\n                  (= (_fc i64) (l.sys fchmod (i 3) (i 420)))\n                  (= (_fca i64) (l.sys fchmodat (i -100) abuf (i 420) (i 0)))\n                  (= (_ac4 i64) (l.sys accept4 (i 3) abuf abuf (i 0)))\n                  (= (_prl i64) (l.sys prlimit64 (i 0) (i 7) abuf abuf))\n                  (= (v0 val) (l.val.from.i64 n))\n                  (= (tc0 i64) (l.tc.load i64 (sym gc-minor-cnt)))\n                  (l.tc.store i64 (sym gc-minor-cnt) tc0)\n                  (l.tc.store i64 (sym old-alt-start) n)\n                  (ret v0))))"
    p1 = xa_air_parse_str(priv_src)
    e1 = (
        cons(("priv-parse: " + str(tail(p1))), e0)
        if (head(p1) is None)
        else (
            lambda s1:
                (
                    lambda p2:
                        (
                            lambda vpriv:
                                (
                                    lambda vunpriv:
                                        (
                                            lambda e_rt:
                                                (
                                                    lambda e_vp:
                                                        (e_vp if (head(vunpriv) is None) else cons("priv-mod unexpectedly passed unpriv verify", e_vp))
                                                )((e_rt if al_truthy(head(vpriv)) else cons(("priv-verify failed: " + str(nth(1, vpriv))), e_rt)))
                                        )((
                                                e0
                                                if (al_truthy(head(p2)) and al_equal(s1, xa_air_print_mod(tail(p2))))
                                                else cons("priv-roundtrip mismatch", e0)
                                            ))
                                )(xa_air_verify_str(s1))
                        )(xa_air_verify_str_priv(s1))
                )(xa_air_parse_str(s1))
        )(xa_air_print_mod(tail(p1)))
    )
    pos_unpriv_tc = xa_air_verify_str("(air-module m_unpriv_tc\n                (func f () -> (val)\n                  (attrs (effects read) (caps))\n                  (block entry ()\n                    (= (v val) (l.tc.load extra-args (i 0)))\n                    (ret v))))")
    e1b = (
        e1
        if al_truthy(head(pos_unpriv_tc))
        else cons(("pos-unpriv-tc failed: " + str(nth(1, pos_unpriv_tc))), e1)
    )
    neg_unpriv = [
        [
            "unpriv-ptr-to-i64",
            "(air-module m (func f ((p ptr)) -> (i64) (attrs (effects) (caps)) (block entry ((p ptr)) (= (r i64) (l.ptr.to.i64 p)) (ret r))))"
        ],
        [
            "unpriv-i64-to-ptr",
            "(air-module m (func f ((n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((n i64)) (= (p ptr) (l.i64.to.ptr n)) (ret p))))"
        ],
        [
            "unpriv-ptr-add",
            "(air-module m (func f ((p ptr) (n i64)) -> (ptr) (attrs (effects) (caps)) (block entry ((p ptr) (n i64)) (= (r ptr) (l.ptr.add p n)) (ret r))))"
        ],
        [
            "unpriv-val-from-i64",
            "(air-module m (func f ((n i64)) -> (val) (attrs (effects) (caps)) (block entry ((n i64)) (= (r val) (l.val.from.i64 n)) (ret r))))"
        ],
        [
            "unpriv-hp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hp.get)) (ret r))))"
        ],
        [
            "unpriv-hp-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hp.set n) (ret n))))"
        ],
        [
            "unpriv-hl-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.hl.get)) (ret r))))"
        ],
        [
            "unpriv-hl-set",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects hp) (caps)) (block entry ((n i64)) (l.hl.set n) (ret n))))"
        ],
        [
            "unpriv-fp-get",
            "(air-module m (func f () -> (i64) (attrs (effects read) (caps)) (block entry () (= (r i64) (l.fp.get)) (ret r))))"
        ],
        [
            "unpriv-sym-addr",
            "(air-module m (func f () -> (i64) (attrs (effects) (caps)) (block entry () (= (r i64) (l.sym.addr (sym rt_symtab))) (ret r))))"
        ],
        [
            "unpriv-noguard",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) noguard (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-entry",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (entry \"bad\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-entry-upper",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects) (\"ENTRY\" \"foo\") (caps)) (block entry ((n i64)) (ret n))))"
        ],
        [
            "unpriv-tc-caps-mask",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store caps-mask n) (ret n))))"
        ],
        [
            "unpriv-tc-sandbox-store",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects write) (caps)) (block entry ((n i64)) (l.tc.store sandbox n) (ret n))))"
        ],
        [
            "unpriv-tc-sandbox-index",
            "(air-module m (func f ((n i64)) -> (i64) (attrs (effects read) (caps)) (block entry ((n i64)) (= (r i64) (l.tc.load sandbox n)) (ret r))))"
        ],
        [
            "unpriv-tc-neg-idx",
            "(air-module m (func f ((v val)) -> (val) (attrs (effects write) (caps)) (block entry ((v val)) (l.tc.store extra-args (i -2) v) (ret v))))"
        ],
        [
            "unpriv-tc-oob-idx",
            "(air-module m (func f () -> (val) (attrs (effects read) (caps)) (block entry () (= (v val) (l.tc.load extra-args (i 1024))) (ret v))))"
        ],
        [
            "unpriv-tc-dyn-idx",
            "(air-module m (func f ((dyn_i i64)) -> (val) (attrs (effects read) (caps)) (block entry ((dyn_i i64)) (= (v val) (l.tc.load extra-args dyn_i)) (ret v))))"
        ],
        [
            "unpriv-alloca",
            "(air-module m (func f () -> (ptr) (attrs (effects) (caps)) (block entry () (= (p ptr) (l.alloca (i 16))) (ret p))))"
        ],
        [
            "unpriv-icache-flush",
            "(air-module m (func f ((a i64) (n i64)) -> (i64) (attrs (effects sync) (caps)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ]
    ]
    e2 = xa_air_m4a_check_reject_all(neg_unpriv, True, e1b)
    neg_priv = [
        [
            "p1-i64-to-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (a i64)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (a i64))\n                      (= (p ptr) (l.i64.to.ptr a))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-ptr-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-ptr-add-param",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.ptr.add p (i 8)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        [
            "p1-load-ptr",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val) (p ptr)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val) (p ptr))\n                      (= (p1 ptr) (l.load ptr p (i 0)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p1 (i 0)))\n                      (ret w))))"
        ],
        [
            "priv-tc-scalar-idx",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((n i64))\n                      (l.tc.store gc-minor-cnt (i 0) n)\n                      (ret n))))"
        ],
        [
            "priv-tc-mv-oob",
            "(air-module m (attrs privileged)\n                  (func f () -> (val)\n                    (attrs (effects read) (caps))\n                    (block entry ()\n                      (= (v val) (l.tc.load val mv-roots (i 4)))\n                      (ret v))))"
        ],
        [
            "bad-sym-addr-imm",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sym.addr (i 42)))\n                      (ret r))))"
        ],
        [
            "bad-ptr-to-i64",
            "(air-module m (attrs privileged)\n                  (func f ((a i64)) -> (i64)\n                    (attrs (effects) (caps))\n                    (block entry ((a i64))\n                      (= (r i64) (l.ptr.to.i64 a))\n                      (ret r))))"
        ],
        [
            "bad-sys-arg-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((x val))\n                      (= (r i64) (l.sys write x))\n                      (ret r))))"
        ],
        [
            "bad-sys-too-many",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64)) -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ((a i64) (b i64) (c i64) (d i64) (e i64) (g i64) (extra i64))\n                      (= (r i64) (l.sys write a b c d e g extra))\n                      (ret r))))"
        ],
        [
            "bad-sys-bogus",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64)\n                    (attrs (effects read write trap div sync) (caps))\n                    (block entry ()\n                      (= (r i64) (l.sys bogus_sys))\n                      (ret r))))"
        ],
        [
            "bad-memcpy-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((p ptr))\n                      (l.memcpy p p p)\n                      (ret (i 0)))))"
        ],
        [
            "bad-memcpy-val",
            "(air-module m (attrs privileged)\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read write) (caps))\n                    (block entry ((x val))\n                      (l.memcpy x x (i 4))\n                      (ret (i 0)))))"
        ],
        [
            "bad-memset-arg",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ((p ptr))\n                      (l.memset p p (i 8))\n                      (ret (i 0)))))"
        ],
        [
            "bad-memset-data",
            "(air-module m (attrs privileged)\n                  (data d string \"abc\")\n                  (func f () -> (i64)\n                    (attrs (effects write) (caps))\n                    (block entry ()\n                      (l.memset (data d) (i 65) (i 4))\n                      (ret (i 0)))))"
        ],
        [
            "dup-entry-alias",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 1))))\n                  (func f2 () -> (i64) (attrs (effects) (entry \"dup\")) (block entry () (ret (i 2)))))"
        ],
        [
            "entry-fn-collision",
            "(air-module m (attrs privileged)\n                  (func foo () -> (i64) (attrs (effects)) (block entry () (ret (i 1))))\n                  (func bar () -> (i64) (attrs (effects) (entry \"foo\")) (block entry () (ret (i 2)))))"
        ],
        [
            "entry-reserved-collision",
            "(air-module m (attrs privileged)\n                  (func f1 () -> (i64) (attrs (effects) (entry \"_start\")) (block entry () (ret (i 1)))))"
        ],
        [
            "bad-alloca-zero",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 0))) (ret p))))"
        ],
        [
            "bad-alloca-too-big",
            "(air-module m (attrs privileged)\n                  (func f () -> (ptr) (attrs (effects)) (block entry () (= (p ptr) (l.alloca (i 99999))) (ret p))))"
        ],
        [
            "bad-alloca-dyn",
            "(air-module m (attrs privileged)\n                  (func f ((n i64)) -> (ptr) (attrs (effects)) (block entry ((n i64)) (= (p ptr) (l.alloca n)) (ret p))))"
        ],
        [
            "bad-alloca-dst-i64",
            "(air-module m (attrs privileged)\n                  (func f () -> (i64) (attrs (effects)) (block entry () (= (p i64) (l.alloca (i 16))) (ret p))))"
        ],
        [
            "bad-icache-arg0-ptr",
            "(air-module m (attrs privileged)\n                  (func f ((p ptr) (n i64)) -> (i64) (attrs (effects sync)) (block entry ((p ptr) (n i64)) (l.icache.flush p n) (ret n))))"
        ],
        [
            "bad-icache-no-sync",
            "(air-module m (attrs privileged)\n                  (func f ((a i64) (n i64)) -> (i64) (attrs (effects)) (block entry ((a i64) (n i64)) (l.icache.flush a n) (ret a))))"
        ],
        [
            "p1-alloca-across-call",
            "(air-module m (attrs privileged)\n                  (func helper ((x val)) -> (val) (attrs (effects alloc move hp) (caps)) (block entry ((x val)) (= (c val) (h.cons x x)) (ret c)))\n                  (func f ((x val)) -> (i64)\n                    (attrs (effects read alloc move hp trap) (caps))\n                    (block entry ((x val))\n                      (= (p ptr) (l.alloca (i 16)))\n                      (= (_c val) (call helper x))\n                      (= (w i64) (l.load i64 p (i 0)))\n                      (ret w))))"
        ]
    ]
    e3 = xa_air_m4a_ptr_mem_errs(xa_air_m4a_check_reject_all(neg_priv, True, e2))
    bad_data_parse = [
        [
            "bad-bytes-int",
            "(air-module m (data b bytes 123) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        [
            "bad-bytes-300",
            "(air-module m (data b bytes (300)) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ],
        [
            "bad-raw-sym",
            "(air-module m (data r raw bad_sym) (func f () -> () (attrs (effects)) (block entry () (ret))))"
        ]
    ]
    e3b = xa_air_m4a_check_parse_reject(bad_data_parse, e3)
    ast_bad_data = xa_air_verify_mod(xa_air_mk_mod("m_bad_data", [["b", "bytes", 123]], None, None))
    e3c = (e3b if (head(ast_bad_data) is None) else cons("ast-bad-data unexpectedly verified", e3b))
    bad_entry = xa_air_parse_str("(air-module m (func f () -> () (attrs (entry)) (block entry () (ret))))")
    e4 = (e3c if (head(bad_entry) is None) else cons("empty (entry) unexpectedly parsed", e3c))
    r1_neg_unpriv = [
        [
            "r1-3a-fill-raw-pair",
            "(air-module t_af\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (i 1)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3a-fill-raw-vec",
            "(air-module t_af_vec\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 65536) (i 16777320) (i 1)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "r1-3b-dyn-sz-const-hdr",
            "(air-module t_af2\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc n (i 6152)))\n                      (l.store.wb (type val) p (i 8) nil)\n                      (l.store.wb (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3b-fill-dyn-sz-const-hdr",
            "(air-module t_af2b\n                  (func f ((n i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((n i64))\n                      (= (p ptr) (l.alloc.fill n (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3c-dyn-hdr-unpriv",
            "(air-module t_af3\n                  (func f ((h i64)) -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ((h i64))\n                      (= (p ptr) (l.alloc (i 24) h))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-7-vmovemask-bad-imm-type",
            "(air-module t_mm_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask (type (vec i32 4)) v))\n                      (ret m))))"
        ],
        [
            "r1-7-vreduce-bad-imm-type",
            "(air-module t_red_bad\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) (type (vec i32 4)) v))\n                      (ret r))))"
        ],
        [
            "rev-c1-fill-raw-data",
            "(air-module e1\n                  (data bad raw 956347510529)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data bad)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c1-fill-f64-data",
            "(air-module e1f\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) (data badf)))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c1-store-f64-data",
            "(air-module e1s\n                  (data badf f64 1.5000000000000002)\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 24) (i 6152)))\n                      (l.store (type val) p (i 8) (data badf))\n                      (l.store (type val) p (i 16) nil)\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c2-small-pair",
            "(air-module e3\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2056) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c2-small-cell",
            "(air-module e3c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 8) (i 2088) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-vec-fill-no-len",
            "(air-module e4\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (big val) (h.const (i 10000)))\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) big))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-vec-fill-oob-len",
            "(air-module e4b\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 3))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-empty-vec-no-len",
            "(air-module e4c\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc (i 16) (i 4200)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-clo-fill",
            "(air-module e5b\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (z val) (h.const (i 0)))\n                      (= (p ptr) (l.alloc.fill (i 40) (i 10272) z))\n                      (= (clo val) (l.tag p (i 4)))\n                      (ret clo))))"
        ],
        [
            "rev-c3-rawstruct-fill",
            "(air-module e5r\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6264) nil))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c4-raw-store-untagged-pair",
            "(air-module e8\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 8) (i 956347510529))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-c4-hdr-store-untagged",
            "(air-module e8h\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (l.store (type i64) p (i 0) (i 0))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "rev-h1-fill-ptr",
            "(air-module e6\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (vp val) (l.tag p (i 1)))\n                      (= (xp ptr) (l.addr vp))\n                      (= (q ptr) (l.alloc.fill (i 32) (i 8328) xp))\n                      (= (vq val) (l.tag q (i 5)))\n                      (ret vq))))"
        ],
        [
            "rev-h2-vreduce-bogus-op",
            "(air-module h2a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym bogus) v))\n                      (ret r))))"
        ],
        [
            "rev-h2-vreduce-two-vecs",
            "(air-module h2b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v1 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (v2 (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce v1 v2))\n                      (ret r))))"
        ],
        [
            "rev-h2-vreduce-float-and",
            "(air-module h2c\n                  (func f ((p ptr)) -> (f64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (vf (vec f64 2)) (v.load (type (vec f64 2)) p (i 0)))\n                      (= (r f64) (v.reduce (sym and) vf))\n                      (ret r))))"
        ],
        [
            "rev-h3-vmovemask-extra-arg",
            "(air-module h3a\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m i64) (v.movemask v (i 999)))\n                      (ret m))))"
        ],
        [
            "rev-h3-vreduce-extra-arg",
            "(air-module h3b\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (sym min) v (i 999)))\n                      (ret r))))"
        ],
        [
            "rev-h3-vreduce-type-extra-arg",
            "(air-module h3c\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce (type (vec i64 2)) v (i 999)))\n                      (ret r))))"
        ]
    ]
    e5 = xa_air_m4a_check_reject_all(r1_neg_unpriv, None, e4)
    r1_pos_unpriv = [
        [
            "r1-3-pos-fill-val-pair",
            "(air-module t_af_ok1\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 24) (i 6152) nil))\n                      (= (v val) (l.tag p (i 1)))\n                      (ret v))))"
        ],
        [
            "r1-3-pos-fill-raw-i64vec",
            "(air-module t_af_ok2\n                  (func f () -> (val)\n                    (attrs (effects alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8328) (i 0)))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-c3-pos-vec-fill-with-len",
            "(air-module t_af_vec_ok\n                  (func f () -> (val)\n                    (attrs (effects write alloc move hp))\n                    (block entry ()\n                      (= (p ptr) (l.alloc.fill (i 32) (i 8296) nil))\n                      (l.store (type i64) p (i 8) (i 2))\n                      (= (v val) (l.tag p (i 5)))\n                      (ret v))))"
        ],
        [
            "rev-h2-pos-vreduce-upper-min",
            "(air-module t_red_upper\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r i64) (v.reduce \"MIN\" v))\n                      (ret r))))"
        ],
        [
            "r1-7-pos-vreduce-sym",
            "(air-module t_red\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (r1 i64) (v.reduce (sym min) v))\n                      (= (r2 i64) (v.reduce (sym add) (type (vec i64 2)) v))\n                      (= (r3 i64) (v.reduce (type (vec i64 2)) v))\n                      (= (r4 i64) (v.reduce v))\n                      (= (s1 i64) (l.add r1 r2))\n                      (= (s2 i64) (l.add r3 r4))\n                      (= (s3 i64) (l.add s1 s2))\n                      (ret s3))))"
        ],
        [
            "r1-7-pos-vmovemask-type",
            "(air-module t_mm\n                  (func f ((p ptr)) -> (i64)\n                    (attrs (effects read))\n                    (block entry ((p ptr))\n                      (= (v (vec i64 2)) (v.load (type (vec i64 2)) p (i 0)))\n                      (= (m1 i64) (v.movemask (type (vec i64 2)) v))\n                      (= (m2 i64) (v.movemask v))\n                      (= (s i64) (l.add m1 m2))\n                      (ret s))))"
        ]
    ]
    e6 = xa_air_m4a_check_pass_all(r1_pos_unpriv, None, e5)
    ow_neg = [
        [
            "rev-ow-pair-tag5-far",
            "(air-module ow1 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 4096))) (ret w))))"
        ],
        [
            "rev-ow-pair-tag5-car",
            "(air-module ow2 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 5)))\n                    (= (w val) (l.load val q (i 7))) (ret w))))"
        ],
        [
            "rev-ow-string-tag5-past-hdr",
            "(air-module ow3 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i 3))) (ret w))))"
        ],
        [
            "rev-ow-pair-tag0-word",
            "(air-module ow4 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 0)))\n                    (= (w i64) (l.load i64 q (i 8))) (ret w))))"
        ]
    ]
    e7 = xa_air_m4a_check_reject_all(ow_neg, None, e6)
    ow_pos = [
        [
            "rev-ow-pos-string-tag5-hdr",
            "(air-module ow5 (func f ((x val)) -> (i64) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind string))) (= (q val) (h.refine p (tag 5)))\n                    (= (w i64) (l.load i64 q (i -5))) (ret w))))"
        ],
        [
            "rev-ow-pos-pair-tag1-cdr",
            "(air-module ow6 (func f ((x val)) -> (val) (attrs (effects read) (caps))\n                  (block entry ((x val)) (= (p val) (h.refine x (kind pair))) (= (q val) (h.refine p (tag 1)))\n                    (= (w val) (l.load val q (i 15))) (ret w))))"
        ]
    ]
    e8 = xa_air_m4a_check_pass_all(ow_pos, None, e7)
    if (e8 is None):
        return [True, "xa-air-m4a-selftest"]
    else:
        return [None, "xa-air-m4a-selftest", reverse(e8)]

