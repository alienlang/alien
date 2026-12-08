# [Alien pure view (python) | 118 fns, 0 structs | 0 effectful]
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
def al_len(v):  # len: strings are byte strings (UTF-8 length), vectors/lists by element count
    return len(v.encode("utf-8", "surrogateescape")) if isinstance(v, str) else len(v)
def al_vec_ref(v, i): return v[i]  # negative i counts from the end; out of range is an error
def al_wrap(x): return ((x + (1 << 60)) & ((1 << 61) - 1)) - (1 << 60)  # fixnum ops wrap at 61 bits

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

# Parses an S-expression refinement fact (fix, kind, tag, range, len-of, len-is, len-class, etc.) with domain validation.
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
        elif ((al_equal(hd, "len-is") or al_equal(hd, "len-class")) and al_equal(n, 2)):
            f = [hd, (nth(1, form) if al_equal(hd, "len-is") else xa_air_ident_str(nth(1, form)))]
            if al_truthy(xa_air_fact_valid_p(f)):
                return xa_air_ok(f)
            else:
                return xa_air_err(("air-parse: invalid " + (hd + " in fact")))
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
            True
            if al_equal(hd, "facts")
            else (
                True
                if al_equal(hd, "src")
                else (
                    True
                    if al_equal(hd, "ord")
                    else (
                        True
                        if al_equal(hd, "reuse")
                        else (
                            True
                            if al_equal(hd, "cap")
                            else (
                                True
                                if al_equal(hd, "eff")
                                else (True if al_equal(hd, "attr") else xa_air_reserved_clause_p(hd))
                            )
                        )
                    )
                )
            )
        )
    else:
        return None

# Wave-13 internal trailing clauses: only the compiler creates them in memory, so parsed input must not carry them.
def xa_air_reserved_clause_p(hd) -> bool:
    return (
        al_equal(hd, "wproof") or
        (
            al_equal(hd, "wproof-body") or
            (
                al_equal(hd, "abi") or
                (al_equal(hd, "fma3") or (al_equal(hd, "f16c") or al_equal(hd, "fpre")))
            )
        )
    )

# Wave-13 internal function attributes (`wproof-body`, `fpre`, `h-final`), rejected in parsed input as atoms and as
# list heads since `xa-air-v-has-tag-p` matches both shapes.
def xa_air_reserved_fn_attr_p(x) -> bool:
    k = (xa_air_ident_str(head(x)) if (pairp(x) and al_truthy(xa_air_proper_list_p(x))) else (xa_air_ident_str(x) if (symbolp(x) or stringp(x)) else None))
    return (al_equal(k, "h-final") or (al_equal(k, "wproof-body") or al_equal(k, "fpre")))

# Rejects (attr k v) keys that have dedicated first-class clause syntax.
def xa_air_reserved_attr_key_p(k):
    return (
        True
        if al_equal(k, "ord")
        else (
            True
            if al_equal(k, "reuse")
            else (
                True
                if al_equal(k, "cap")
                else (
                    True
                    if al_equal(k, "eff")
                    else (
                        True
                        if al_equal(k, "facts")
                        else (True if al_equal(k, "src") else xa_air_reserved_clause_p(k))
                    )
                )
            )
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
            if al_truthy(xa_air_reserved_clause_p(hd)):
                return xa_air_err(xa_cat3("air-parse: reserved (", hd, " ...) clause"))
            elif al_equal(hd, "facts"):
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
                        al_equal(op, "l.store.vol") or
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
        if al_truthy(xa_air_reserved_fn_attr_p(x)):
            return xa_air_err(xa_cat3("air-parse: reserved (", xa_air_ident_str((head(x) if pairp(x) else x)), " ...) clause"))
        elif (pairp(x) and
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
                                return xa_air_ok(
                                    xa_air_mk_fn(
                                        fname,
                                        tail(pr),
                                        tail(rr),
                                        nth(0, ai),
                                        nth(1, ai),
                                        xa_air_list_to_vec(nth(0, bi)),
                                        nth(1, bi),
                                        nth(2, bi),
                                        nth(3, bi),
                                        nth(2, ai)
                                    )
                                )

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

# Renders an atomic or structured AIR refinement fact (kind, tag, range, len-of, len-is, len-class) to canonical text.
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
        elif al_equal(hd, "len-is"):
            return ("(len-is " + (number_to_string(nth(1, f)) + ")"))
        elif al_equal(hd, "len-class"):
            return ("(len-class " + (xa_air_sym_repr(nth(1, f)) + ")"))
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

